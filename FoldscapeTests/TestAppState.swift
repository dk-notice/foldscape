import Foundation
import Testing
@testable import Foldscape

// What the suites that edit through `AppState` share: an app state that never reads the user's
// real presets or preferences, and undo grouped the way one mouse event groups it in the app.

nonisolated extension UserDefaults {
    /// A preferences store of a test's own, so tests never read or change real macOS preferences.
    static func ephemeral() -> UserDefaults { MemoryDefaults() }
}

/// Lets other main-actor work run until `condition` holds. Gives up after `seconds` and fails
/// the test, so a wait for something that never comes can't hang the whole run (a bare
/// `while … { await Task.yield() }` did, until 2027-01-01). The limit is long on purpose: in a
/// full run other tests can hold the main thread for many seconds, and it is only a way out.
@discardableResult
func waitByYielding(atMost seconds: Double = 60, until condition: () -> Bool,
                    sourceLocation: SourceLocation = #_sourceLocation) async -> Bool {
    let deadline = ContinuousClock.now + .seconds(seconds)
    while !condition() {
        guard ContinuousClock.now < deadline else {
            Issue.record("still waiting after \(seconds) s", sourceLocation: sourceLocation)
            return false
        }
        await Task.yield()
    }
    return true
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

extension AppState {
    /// Sets the shape's scale as one undo step, "Change Scale": the edit the suites about keys,
    /// undo and unsaved changes make where a user would move a slider. `undoManager` is the
    /// suite's hand-grouped one.
    func setScale(_ scale: Double, asOneEventIn undoManager: UndoManager) {
        var fractal = scene.fractal
        fractal.scale = scale
        undoManager.asOneEvent { set(\.fractal, to: fractal, actionName: "Change Scale") }
    }

    /// A control command's reply, read as a JSON object. Fails the test calling it when the reply
    /// is anything else (an `error: …` line, say).
    func controlJSON(_ command: String, sourceLocation: SourceLocation = #_sourceLocation) async throws -> [String: Any] {
        let reply = await respondToControl(command)
        let object = try JSONSerialization.jsonObject(with: Data(reply.utf8)) as? [String: Any]
        return try #require(object, "\(command) replied \(reply)", sourceLocation: sourceLocation)
    }
}

nonisolated extension PresetLibrary {
    /// Empty preset folders in the temp folder: tests never read the user's real presets.
    static var noPresets: PresetLibrary {
        let folder = FileManager.default.temporaryDirectory.appending(path: "FoldscapeNoPresets")
        return PresetLibrary(builtInFolder: folder, userFolder: folder)
    }
}

nonisolated extension UndoManager {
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

nonisolated extension PaletteLibrary {
    /// A folder that is never made: tests never read the user's real palettes.
    static var noPalettes: PaletteLibrary {
        PaletteLibrary(folder: FileManager.default.temporaryDirectory.appending(path: "FoldscapeNoPalettes"))
    }
}
