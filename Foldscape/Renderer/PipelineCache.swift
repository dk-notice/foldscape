import CryptoKit
import Foundation
import Metal

/// Disk-backed `MTLBinaryArchive` cache for compiled Metal compute pipelines (`renderSample`,
/// `beamPrepass`, `presentImage`, and adaptive-export helpers).
///
/// Keyed by the SHA-256 of the app's bundled `default.metallib`, the GPU name, and the macOS
/// version string so any new build or OS driver update invalidates old archives automatically.
/// Corrupt or incompatible archives are discarded and rebuilt transparently. So is one that has
/// reached its size ceiling: an archive can't drop single entries, and a full one records nothing
/// new, so without a fresh start every combination first used after that would compile from
/// scratch at every launch.
///
/// Uses a read-only `loadedArchive` for lock-free lookups on `@MainActor` and a separate
/// `mutableArchive` owned exclusively by `ioQueue` so background `.utility` additions and disk
/// flushes never block `@MainActor` archive hits.
nonisolated final class PipelineCache: @unchecked Sendable {
    let directory: URL
    let archiveURL: URL
    let cacheKey: String
    let loadedFromDisk: Bool

    private let device: MTLDevice
    /// Immutable archive opened from disk at launch; safe for lock-free concurrent lookups.
    private let loadedArchive: MTLBinaryArchive?
    /// Mutable archive touched exclusively on `ioQueue` for appending misses and serializing.
    private let mutableArchive: MTLBinaryArchive
    private let maxEntriesPerLaunch: Int
    private let maxArchiveBytes: Int
    private let statsLock = NSLock()
    private let ioQueue = DispatchQueue(label: "io.github.dk-notice.Foldscape.pipeline-cache", qos: .utility)
    /// Where `scratchFolder()` is, once worked out. Read and written on `ioQueue` only.
    private var scratchFolderURL: URL?
    private var pendingFlush: DispatchWorkItem?
    private var isDirty = false
    private var addedEntries = 0
    private var currentArchiveBytes: Int
    private var _hits = 0
    private var _misses = 0
    private var terminateObserver: NSObjectProtocol?

    static let defaultMaxEntriesPerLaunch = 512
    /// On-disk size ceiling: past it nothing more is recorded, and the next launch starts a fresh
    /// archive. A backstop against a file that grows for ever, set well above what one build's
    /// use reaches: a `renderSample` kernel takes 0.6 MB plain, about 1 MB with two or three
    /// options and 11 MB with all of them (measured 2026-12-24), and a day of use made 73 MB, past
    /// the 64 MB this was first set to. Every flush writes the whole file, about 4 ms per MB.
    static let defaultMaxArchiveBytes = 512 * 1024 * 1024
    private static let flushDebounceSeconds = 1.0
    private static let filePrefix = "pipelines-"
    private static let fileExtension = "binarchive"

    /// Asked of the file system each time: a URL's own `resourceValues` remembers the size it first read.
    private static func fileSize(_ url: URL) -> Int? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int
    }

    /// Cache directory for normal app runs (`~/Library/Caches/io.github.dk-notice.Foldscape/PipelineCache`).
    /// Returns `nil` under `xcodebuild test` so tests never read or modify the user's cache unless
    /// they explicitly pass an isolated temporary directory.
    static var defaultDirectory: URL? {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return nil }
        return FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appending(path: "io.github.dk-notice.Foldscape/PipelineCache", directoryHint: .isDirectory)
    }

    /// Stable invalidation key tied to the bundled `default.metallib`, GPU device name, and OS version.
    static func defaultCacheKey(device: MTLDevice) -> String? {
        let libraryURL = Bundle.main.url(forResource: "default", withExtension: "metallib")
            ?? Bundle(for: Renderer.self).url(forResource: "default", withExtension: "metallib")
        guard let libraryURL, let metallib = try? Data(contentsOf: libraryURL, options: .mappedIfSafe) else {
            return nil
        }
        var hasher = SHA256()
        hasher.update(data: metallib)
        hasher.update(data: Data([0]))
        hasher.update(data: Data(device.name.utf8))
        hasher.update(data: Data([0]))
        hasher.update(data: Data(ProcessInfo.processInfo.operatingSystemVersionString.utf8))
        hasher.update(data: Data([0]))
        hasher.update(data: Data("v1".utf8))
        return hasher.finalize().prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    init?(device: MTLDevice, directory: URL, cacheKey: String,
          maxEntries: Int = PipelineCache.defaultMaxEntriesPerLaunch,
          maxArchiveBytes: Int = PipelineCache.defaultMaxArchiveBytes) {
        self.device = device
        self.directory = directory
        self.cacheKey = cacheKey
        self.maxEntriesPerLaunch = max(maxEntries, 1)
        self.maxArchiveBytes = max(maxArchiveBytes, 1)
        self.archiveURL = directory.appending(path: "\(Self.filePrefix)\(cacheKey).\(Self.fileExtension)")

        let fileManager = FileManager.default
        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            return nil
        }

        // Remove stale archives from older builds, OS updates, or interrupted temp writes.
        let expectedName = archiveURL.lastPathComponent
        if let names = try? fileManager.contentsOfDirectory(atPath: directory.path) {
            for name in names where name.hasPrefix(Self.filePrefix) && name != expectedName {
                try? fileManager.removeItem(at: directory.appending(path: name))
            }
        }

        // Full: start again, so the combinations in use now get recorded.
        let storedBytes = Self.fileSize(archiveURL) ?? 0
        if storedBytes >= self.maxArchiveBytes { try? fileManager.removeItem(at: archiveURL) }

        let descriptor = MTLBinaryArchiveDescriptor()
        descriptor.url = archiveURL
        if fileManager.fileExists(atPath: archiveURL.path),
           let reader = try? device.makeBinaryArchive(descriptor: descriptor),
           let writer = try? device.makeBinaryArchive(descriptor: descriptor) {
            self.loadedArchive = reader
            self.mutableArchive = writer
            self.loadedFromDisk = true
            self.currentArchiveBytes = storedBytes
        } else {
            // No archive yet, or one that is corrupt or incompatible with the current Metal
            // driver: wipe it and start fresh.
            try? fileManager.removeItem(at: archiveURL)
            descriptor.url = nil
            guard let fresh = try? device.makeBinaryArchive(descriptor: descriptor) else { return nil }
            self.loadedArchive = nil
            self.mutableArchive = fresh
            self.loadedFromDisk = false
            self.currentArchiveBytes = 0
        }

        // Flush any newly compiled pipelines synchronously on clean app exit.
        terminateObserver = NotificationCenter.default.addObserver(
            forName: NSNotification.Name("NSApplicationWillTerminateNotification"),
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.flushNow()
        }
    }

    deinit {
        if let terminateObserver { NotificationCenter.default.removeObserver(terminateObserver) }
        statsLock.withLock {
            pendingFlush?.cancel()
            pendingFlush = nil
        }
    }

    var hits: Int { statsLock.withLock { _hits } }
    var misses: Int { statsLock.withLock { _misses } }

    /// Loads the compiled pipeline from the immutable on-disk archive lock-free when present,
    /// or compiles it normally and records the binary asynchronously into `mutableArchive` on
    /// `ioQueue` with a debounced atomic disk write.
    func makeComputePipelineState(function: MTLFunction) throws -> MTLComputePipelineState {
        if let loadedArchive {
            let lookup = MTLComputePipelineDescriptor()
            lookup.computeFunction = function
            lookup.binaryArchives = [loadedArchive]
            if let hit = try? device.makeComputePipelineState(
                descriptor: lookup,
                options: .failOnBinaryArchiveMiss,
                reflection: nil
            ) {
                statsLock.withLock { _hits += 1 }
                return hit
            }
        }

        let built = try CompileLimit.shared.run { try device.makeComputePipelineState(function: function) }
        statsLock.withLock { _misses += 1 }

        ioQueue.async { [weak self] in
            self?.recordPipelineOnIOQueue(function: function)
        }
        return built
    }

    /// Drains pending archive additions and writes the archive to disk immediately and atomically.
    /// All serialization and file replacement happen serially on `ioQueue`.
    func flushNow() {
        ioQueue.sync {
            flushOnIOQueue()
        }
    }

    private func recordPipelineOnIOQueue(function: MTLFunction) {
        guard addedEntries < maxEntriesPerLaunch, currentArchiveBytes < maxArchiveBytes else { return }
        let descriptor = MTLComputePipelineDescriptor()
        descriptor.computeFunction = function
        // Adding to the archive compiles the kernel again (macOS's shader cache usually answers).
        let added = CompileLimit.shared.run { try? mutableArchive.addComputePipelineFunctions(descriptor: descriptor) }
        guard added != nil else { return }
        addedEntries += 1
        isDirty = true
        scheduleFlushOnIOQueue()
    }

    private func scheduleFlushOnIOQueue() {
        let work = DispatchWorkItem { [weak self] in
            self?.flushOnIOQueue()
        }
        statsLock.withLock {
            pendingFlush?.cancel()
            pendingFlush = work
        }
        ioQueue.asyncAfter(deadline: .now() + Self.flushDebounceSeconds, execute: work)
    }

    private func flushOnIOQueue() {
        statsLock.withLock {
            pendingFlush?.cancel()
            pendingFlush = nil
        }
        guard isDirty else { return }

        // Written in a scratch folder, never inside `directory`: Metal's `serialize(to:)`
        // crashes, without throwing, when the folder it writes into is deleted meanwhile (a
        // cache cleaner, a test's cleanup; reproduced 2026-12-24), and nothing else knows this
        // one. Deleting only the file under it was tried and is harmless.
        let fileManager = FileManager.default
        guard let scratch = scratchFolder(), let writing = ScratchTurn(in: scratch)
        else { return }  // keep `isDirty = true` so a later flush retries
        defer { writing.end() }
        let tempURL = scratch.appending(path: archiveURL.lastPathComponent)
        try? fileManager.removeItem(at: tempURL)  // left by a flush that was cut short
        // Runs before the turn ends. After a move that worked there is nothing to remove; after
        // one that failed (the cache folder is gone) the archive, up to its size ceiling, would
        // otherwise stay in the scratch folder.
        defer { try? fileManager.removeItem(at: tempURL) }
        do {
            try mutableArchive.serialize(to: tempURL)
        } catch {
            return  // as above
        }

        // A cache folder that is gone stays gone (the move throws, and `isDirty` stays set): a
        // test that removed its folder must not find it back. The next launch makes it again.
        do {
            if fileManager.fileExists(atPath: archiveURL.path) {
                _ = try fileManager.replaceItemAt(archiveURL, withItemAt: tempURL)
            } else {
                try fileManager.moveItem(at: tempURL, to: archiveURL)
            }
            isDirty = false
            currentArchiveBytes = Self.fileSize(archiveURL) ?? currentArchiveBytes
        } catch {}
    }

    /// Where this cache folder's flushes write before the archive is moved into place: the
    /// same folder at every flush and every launch, named after the cache folder. Until
    /// 2027-01-01 each flush made a folder with a new name, and macOS keeps a record of every
    /// path an archive was written to (`com.apple.metal/archiveUsage.db` in the app's cache,
    /// 1 MB at most): the new names filled it, after which every write to it logged
    /// `MDB_MAP_FULL` (30 lines in one test run's log).
    /// It is beside the folder macOS offers for replacing a file in `directory`, so on the
    /// cache folder's disk: the move into place is a rename, never a copy.
    private func scratchFolder() -> URL? {
        let fileManager = FileManager.default
        if scratchFolderURL == nil {
            guard let offered = try? fileManager.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                                     appropriateFor: directory, create: true) else { return nil }
            try? fileManager.removeItem(at: offered)
            let name = SHA256.hash(data: Data(directory.standardizedFileURL.path.utf8))
                .prefix(8).map { String(format: "%02x", $0) }.joined()
            scratchFolderURL = offered.deletingLastPathComponent()
                .appending(path: "Foldscape-PipelineCache-\(name)", directoryHint: .isDirectory)
        }
        // Made again at every flush: macOS clears the temporary folder of what goes unused for
        // days, and an app left open that long would otherwise never save its archive again.
        guard let folder = scratchFolderURL,
              (try? fileManager.createDirectory(at: folder, withIntermediateDirectories: true)) != nil else { return nil }
        return folder
    }

    /// One flush's turn in a scratch folder. Two caches can share one (two renderers on one
    /// cache folder, two copies of the app), and two writers of one file would spoil it, so a
    /// flush holds a lock file there while it writes; the next waits its turn, for a few seconds
    /// at most: a flush runs on the main thread when the app quits, and another copy that hangs
    /// mid-flush must not hang this one. Out of time, this flush is skipped like any that
    /// fails. The system drops the lock if the app dies.
    private struct ScratchTurn {
        private let descriptor: Int32

        init?(in folder: URL) {
            descriptor = open(folder.appending(path: "writing.lock").path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
            guard descriptor >= 0 else { return nil }
            let deadline = Date().addingTimeInterval(5)
            while flock(descriptor, LOCK_EX | LOCK_NB) != 0 {
                // Taken by another flush (EWOULDBLOCK) or interrupted (EINTR): try again.
                guard errno == EWOULDBLOCK || errno == EINTR, Date() < deadline else {
                    close(descriptor)
                    return nil
                }
                usleep(20_000)
            }
        }

        func end() {
            flock(descriptor, LOCK_UN)
            close(descriptor)
        }
    }

}
