import Darwin
import Dispatch
import Foundation

/// Watches the user presets folder (`~/Library/Application Support/Foldscape/Presets/`) with a
/// kernel file-system event source (`O_EVTONLY`) so presets added, renamed, or deleted in Finder
/// update the Studio Drawer and Presets menu automatically, even while Foldscape is in the
/// background. Events are debounced (~0.3 s) so bursts of Finder writes coalesce into one reload
/// and half-written files have time to finish. Zero polling; closes its descriptor cleanly via the
/// source's cancel handler.
final class PresetFolderWatcher {
    static let defaultDebounce: Duration = .milliseconds(300)

    let folder: URL
    let debounce: Duration
    private let onChange: @MainActor () -> Void
    nonisolated(unsafe) private var source: (any DispatchSourceFileSystemObject)?
    nonisolated(unsafe) private var pendingChange: DispatchWorkItem?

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
    /// (for example after creating the folder on first preset save).
    func start() {
        guard source == nil else { return }
        let fd = folder.withUnsafeFileSystemRepresentation { path in
            path.map { Darwin.open($0, O_EVTONLY) } ?? -1
        }
        guard fd >= 0 else { return }

        let dispatchSource = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .delete, .rename, .revoke],
            queue: .main
        )
        dispatchSource.setEventHandler { [weak self, weak dispatchSource] in
            guard let self else { return }
            let flags = dispatchSource?.data ?? []
            if !flags.intersection([.delete, .rename, .revoke]).isEmpty {
                self.stopSourceOnly()
                self.start()
            }
            self.scheduleChange()
        }
        dispatchSource.setCancelHandler {
            Darwin.close(fd)
        }
        source = dispatchSource
        dispatchSource.resume()
    }

    func stop() {
        pendingChange?.cancel()
        pendingChange = nil
        stopSourceOnly()
    }

    private func stopSourceOnly() {
        guard let existing = source else { return }
        source = nil
        existing.cancel()
    }

    private func scheduleChange() {
        pendingChange?.cancel()
        let delay = Self.seconds(debounce)
        guard delay > 0 else {
            pendingChange = nil
            onChange()
            return
        }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pendingChange = nil
            self.onChange()
        }
        pendingChange = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private static func seconds(_ duration: Duration) -> Double {
        let (wholeSeconds, attoseconds) = duration.components
        return max(0, Double(wholeSeconds) + Double(attoseconds) / 1e18)
    }

    deinit {
        pendingChange?.cancel()
        source?.cancel()
    }
}
