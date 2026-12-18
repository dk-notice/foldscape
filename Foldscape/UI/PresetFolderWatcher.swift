import Darwin
import Dispatch
import Foundation

/// Watches the user presets folder (`~/Library/Application Support/Foldscape/Presets/`) with a
/// kernel file-system event source (`O_EVTONLY`) so presets added, renamed, or deleted in Finder
/// update the Studio Drawer and Presets menu immediately, even while Foldscape is in the
/// background. Zero polling; closes its descriptor cleanly via the source's cancel handler.
final class PresetFolderWatcher {
    let folder: URL
    private let onChange: @MainActor () -> Void
    nonisolated(unsafe) private var source: (any DispatchSourceFileSystemObject)?

    init(folder: URL, onChange: @escaping @MainActor () -> Void) {
        self.folder = folder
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
                self.stop()
                self.start()
            }
            self.onChange()
        }
        dispatchSource.setCancelHandler {
            Darwin.close(fd)
        }
        source = dispatchSource
        dispatchSource.resume()
    }

    func stop() {
        guard let existing = source else { return }
        source = nil
        existing.cancel()
    }

    deinit {
        source?.cancel()
    }
}
