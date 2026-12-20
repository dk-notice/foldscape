import Darwin
import Dispatch
import Foundation
import Synchronization

/// Watches the user presets folder (`~/Library/Application Support/Foldscape/Presets/`) with a
/// kernel file-system event source (`O_EVTONLY`) so presets added, renamed, or deleted in Finder
/// update the Studio Drawer and Presets menu automatically, even while Foldscape is in the
/// background. Events are coalesced and debounced (~0.3 s) on a private serial queue and delivered
/// on `@MainActor`, so bursts of Finder writes trigger one reload even when the main thread is
/// busy and half-written files have time to finish. Zero polling; closes its descriptor cleanly
/// via the source's cancel handler.
final class PresetFolderWatcher {
    static let defaultDebounce: Duration = .milliseconds(300)

    let folder: URL
    let debounce: Duration
    private let onChange: @MainActor () -> Void
    private let queue = DispatchQueue(label: "io.github.dk-notice.Foldscape.presetWatcher", qos: .utility)

    /// Mutable watcher state owned exclusively by `queue` (never touched from any other queue),
    /// kept in a separate box so `PresetFolderWatcher` has no retain cycle with GCD closures.
    private nonisolated final class Box: @unchecked Sendable {
        var source: (any DispatchSourceFileSystemObject)?
        var pendingChange: DispatchWorkItem?
        let stopped = Mutex(false)

        func start(folder: URL, queue: DispatchQueue, debounceSeconds: Double,
                   onChange: @escaping @MainActor () -> Void) {
            stopped.withLock { $0 = false }
            attachSource(folder: folder, queue: queue, debounceSeconds: debounceSeconds, onChange: onChange)
        }

        private func attachSource(folder: URL, queue: DispatchQueue, debounceSeconds: Double,
                                  onChange: @escaping @MainActor () -> Void) {
            guard source == nil, !stopped.withLock({ $0 }) else { return }
            let fd = folder.withUnsafeFileSystemRepresentation { path in
                path.map { Darwin.open($0, O_EVTONLY) } ?? -1
            }
            guard fd >= 0 else { return }

            let dispatchSource = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fd,
                eventMask: [.write, .delete, .rename, .revoke],
                queue: queue
            )
            dispatchSource.setEventHandler { [weak self, weak dispatchSource] in
                guard let self, !self.stopped.withLock({ $0 }) else { return }
                let flags = dispatchSource?.data ?? []
                if !flags.intersection([.delete, .rename, .revoke]).isEmpty {
                    self.stopSourceOnly()
                    self.attachSource(folder: folder, queue: queue, debounceSeconds: debounceSeconds, onChange: onChange)
                }
                self.scheduleChange(queue: queue, debounceSeconds: debounceSeconds, onChange: onChange)
            }
            dispatchSource.setCancelHandler {
                Darwin.close(fd)
            }
            source = dispatchSource
            dispatchSource.resume()
        }

        func stop() {
            stopped.withLock { $0 = true }
            pendingChange?.cancel()
            pendingChange = nil
            stopSourceOnly()
        }

        private func stopSourceOnly() {
            guard let existing = source else { return }
            source = nil
            existing.cancel()
        }

        private func scheduleChange(queue: DispatchQueue, debounceSeconds: Double,
                                    onChange: @escaping @MainActor () -> Void) {
            pendingChange?.cancel()
            guard debounceSeconds > 0 else {
                pendingChange = nil
                deliver(onChange)
                return
            }
            let work = DispatchWorkItem { [weak self] in
                guard let self, !self.stopped.withLock({ $0 }) else { return }
                self.pendingChange = nil
                self.deliver(onChange)
            }
            pendingChange = work
            queue.asyncAfter(deadline: .now() + debounceSeconds, execute: work)
        }

        private func deliver(_ onChange: @escaping @MainActor () -> Void) {
            DispatchQueue.main.async { [weak self] in
                guard let self, !self.stopped.withLock({ $0 }) else { return }
                MainActor.assumeIsolated { onChange() }
            }
        }
    }

    private let box = Box()

    init(
        folder: URL,
        debounce: Duration = defaultDebounce,
        onChange: @escaping @MainActor () -> Void
    ) {
        self.folder = folder
        self.debounce = debounce
        self.onChange = onChange
    }

    /// Attaches to `folder` if it exists and isn't already being watched. Safe to call repeatedly
    /// (for example after creating the folder on first preset save). Runs synchronously on the
    /// watcher queue so the kernel descriptor is live before `start()` returns.
    func start() {
        let folder = self.folder
        let debounceSeconds = Self.seconds(debounce)
        let onChange = self.onChange
        let box = self.box
        let queue = self.queue
        queue.sync {
            box.start(folder: folder, queue: queue, debounceSeconds: debounceSeconds, onChange: onChange)
        }
    }

    func stop() {
        let box = self.box
        queue.sync {
            box.stop()
        }
    }

    private static func seconds(_ duration: Duration) -> Double {
        let (wholeSeconds, attoseconds) = duration.components
        return max(0, Double(wholeSeconds) + Double(attoseconds) / 1e18)
    }

    deinit {
        let box = self.box
        box.stopped.withLock { $0 = true }
        queue.async {
            box.stop()
        }
    }
}
