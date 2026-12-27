import Foundation
@testable import Foldscape

// What the suites that edit through `AppState` share: an app state that never reads the user's
// real presets or preferences, and undo grouped the way one mouse event groups it in the app.

extension UserDefaults {
    /// An isolated per-test preferences suite so tests never read or pollute real macOS preferences.
    static func ephemeral() -> UserDefaults {
        let name = "io.github.dk-notice.FoldscapeTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }
}

extension AppState {
    /// An app state isolated from real user presets and palettes, real macOS preferences, and Open Recent.
    /// A test about presets passes a library of its own, in the temp folder.
    static func forTests(presetLibrary: PresetLibrary = .noPresets, userDefaults: UserDefaults = .ephemeral()) -> AppState {
        AppState(presetLibrary: presetLibrary, paletteLibrary: .noPalettes, userDefaults: userDefaults,
                 recordsRecentFiles: false)
    }

    /// The same with a hand-grouped undo manager attached (`UndoManager.groupedByHand`).
    static func forTestsWithUndo() -> (AppState, UndoManager) {
        let state = forTests()
        let undoManager = UndoManager.groupedByHand()
        state.undoManager = undoManager
        return (state, undoManager)
    }
}

extension PresetLibrary {
    /// Empty preset folders in the temp folder: tests never read the user's real presets.
    static var noPresets: PresetLibrary {
        let folder = FileManager.default.temporaryDirectory.appending(path: "FoldscapeNoPresets")
        return PresetLibrary(builtInFolder: folder, userFolder: folder)
    }
}

extension UndoManager {
    /// An undo manager that groups only where a test says so (`asOneEvent`). In the app the run
    /// loop groups each mouse event; a test has no events, so it marks them itself.
    static func groupedByHand() -> UndoManager {
        let undoManager = UndoManager()
        undoManager.groupsByEvent = false
        return undoManager
    }

    /// Runs `edit` as one event: one undo step, as the app's run loop would group it.
    func asOneEvent(_ edit: () -> Void) {
        beginUndoGrouping()
        edit()
        endUndoGrouping()
    }
}

extension PaletteLibrary {
    /// A folder that is never made: tests never read the user's real palettes.
    static var noPalettes: PaletteLibrary {
        PaletteLibrary(folder: FileManager.default.temporaryDirectory.appending(path: "FoldscapeNoPalettes"))
    }
}
