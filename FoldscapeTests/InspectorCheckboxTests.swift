import Foundation
import Testing

/// Every inspector checkbox must go through `Inspector.toggleRow`, which sends a half-typed number
/// first (`FileMenu.afterEditing`). Fold twice once made its own `Toggle` and lost that (step 27a).
/// A click can't be driven from a test, so this reads the inspector's source instead: every
/// `Foldscape/UI/Inspector*.swift` file. A checkbox in another file escapes it, so keep the inspector's
/// sections in `Inspector+…` files (toolbar and dialog toggles are viewing choices: no undo, not checked).
struct InspectorCheckboxTests {
    static let uiFolder = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().appending(path: "Foldscape/UI")

    @Test func everyInspectorCheckboxUsesToggleRow() throws {
        let files = try FileManager.default.contentsOfDirectory(at: Self.uiFolder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("Inspector") && $0.pathExtension == "swift" }
        #expect(files.count > 5, "found the inspector's files")
        for file in files {
            let toggles = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "Toggle(").count - 1
            // toggleRow itself, in Inspector.swift, is the only Toggle allowed.
            let allowed = file.lastPathComponent == "Inspector.swift" ? 1 : 0
            #expect(toggles == allowed, "\(file.lastPathComponent) makes its own Toggle: use toggleRow")
        }
    }
}
