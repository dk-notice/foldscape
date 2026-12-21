import CryptoKit
import Foundation
import Metal

/// Disk-backed `MTLBinaryArchive` cache for compiled Metal compute pipelines (`renderSample`,
/// `beamPrepass`, `presentImage`, and adaptive-export helpers).
///
/// Keyed by the SHA-256 of the app's bundled `default.metallib`, the GPU name, and the macOS
/// version string so any new build or OS driver update invalidates old archives automatically.
/// Corrupt or incompatible archives are discarded and rebuilt transparently.
nonisolated final class PipelineCache: @unchecked Sendable {
    let directory: URL
    let archiveURL: URL
    let cacheKey: String
    let loadedFromDisk: Bool

    private let device: MTLDevice
    private let archive: MTLBinaryArchive
    private let maxEntries: Int
    private let lock = NSLock()
    private let ioQueue = DispatchQueue(label: "io.github.dk-notice.Foldscape.pipeline-cache", qos: .utility)
    private var pendingFlush: DispatchWorkItem?
    private var isDirty = false
    private var addedEntries = 0
    private var _hits = 0
    private var _misses = 0
    private var terminateObserver: NSObjectProtocol?

    static let defaultMaxEntries = 512
    private static let flushDebounceSeconds = 1.0
    private static let filePrefix = "pipelines-"
    private static let fileExtension = "binarchive"

    /// Cache directory for normal app runs (`~/Library/Caches/io.github.dk-notice.Foldscape/PipelineCache`).
    /// Returns `nil` under `xcodebuild test` so tests never read or modify the user's cache unless
    /// they explicitly pass an isolated temporary directory.
    static var defaultDirectory: URL? {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return nil }
        return FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appending(path: "io.github.dk-notice.Foldscape/PipelineCache", directoryHint: .isDirectory)
    }

    /// Stable invalidation key tied to the bundled `default.metallib`, GPU device name, and OS version.
    static func defaultCacheKey(device: MTLDevice, bundle: Bundle = .main) -> String? {
        let libraryURL = bundle.url(forResource: "default", withExtension: "metallib")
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

    init?(device: MTLDevice, directory: URL, cacheKey: String, maxEntries: Int = PipelineCache.defaultMaxEntries) {
        self.device = device
        self.directory = directory
        self.cacheKey = cacheKey
        self.maxEntries = max(maxEntries, 1)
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

        let descriptor = MTLBinaryArchiveDescriptor()
        if fileManager.fileExists(atPath: archiveURL.path) {
            descriptor.url = archiveURL
            if let existing = try? device.makeBinaryArchive(descriptor: descriptor) {
                self.archive = existing
                self.loadedFromDisk = true
            } else {
                // Corrupt or incompatible with the current Metal driver: wipe and start fresh.
                try? fileManager.removeItem(at: archiveURL)
                descriptor.url = nil
                guard let fresh = try? device.makeBinaryArchive(descriptor: descriptor) else { return nil }
                self.archive = fresh
                self.loadedFromDisk = false
            }
        } else {
            guard let fresh = try? device.makeBinaryArchive(descriptor: descriptor) else { return nil }
            self.archive = fresh
            self.loadedFromDisk = false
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
        lock.lock()
        pendingFlush?.cancel()
        pendingFlush = nil
        lock.unlock()
    }

    var hits: Int {
        lock.lock()
        defer { lock.unlock() }
        return _hits
    }

    var misses: Int {
        lock.lock()
        defer { lock.unlock() }
        return _misses
    }

    /// Loads the compiled pipeline from the binary archive when present, or compiles it, records
    /// it into the archive (up to `maxEntries`), and schedules a debounced atomic write to disk.
    func makeComputePipelineState(function: MTLFunction) throws -> MTLComputePipelineState {
        let descriptor = MTLComputePipelineDescriptor()
        descriptor.computeFunction = function
        descriptor.binaryArchives = [archive]

        lock.lock()
        if let cached = try? device.makeComputePipelineState(
            descriptor: descriptor,
            options: .failOnBinaryArchiveMiss,
            reflection: nil
        ) {
            _hits += 1
            lock.unlock()
            return cached
        }

        let built = try device.makeComputePipelineState(
            descriptor: descriptor,
            options: [],
            reflection: nil
        )
        _misses += 1
        if addedEntries < maxEntries {
            if (try? archive.addComputePipelineFunctions(descriptor: descriptor)) != nil {
                addedEntries += 1
                isDirty = true
                scheduleFlushLocked()
            }
        }
        lock.unlock()
        return built
    }

    /// Writes any pending additions to disk immediately and atomically. Safe to call from any thread.
    func flushNow() {
        lock.lock()
        pendingFlush?.cancel()
        pendingFlush = nil
        guard isDirty else {
            lock.unlock()
            return
        }
        isDirty = false
        let tempURL = directory.appending(path: "\(Self.filePrefix)\(cacheKey).\(UUID().uuidString).tmp")
        let serialized: Bool
        do {
            try archive.serialize(to: tempURL)
            serialized = true
        } catch {
            serialized = false
        }
        lock.unlock()

        guard serialized else {
            try? FileManager.default.removeItem(at: tempURL)
            return
        }
        let fileManager = FileManager.default
        do {
            if fileManager.fileExists(atPath: archiveURL.path) {
                _ = try fileManager.replaceItemAt(archiveURL, withItemAt: tempURL)
            } else {
                try fileManager.moveItem(at: tempURL, to: archiveURL)
            }
        } catch {
            try? fileManager.removeItem(at: tempURL)
        }
    }

    private func scheduleFlushLocked() {
        pendingFlush?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.flushNow()
        }
        pendingFlush = work
        ioQueue.asyncAfter(deadline: .now() + Self.flushDebounceSeconds, execute: work)
    }
}
