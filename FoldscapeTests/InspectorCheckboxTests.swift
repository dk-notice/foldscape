import Foundation
import Testing

/// Every inspector checkbox and button must send a half-typed number before it acts
/// (`FileMenu.afterEditing`): checkboxes by going through `Inspector.toggleRow`, buttons by
/// calling `afterEditing` first. Fold twice once made its own `Toggle` and lost that (step 27a), and
/// several buttons had forgotten it until `8af14a2`.
/// A click can't be driven from a test, so this reads the inspector's source instead: every
/// `Foldscape/UI/Inspector*.swift` file. A checkbox or button in another file escapes it, so keep the
/// inspector's sections in `Inspector+…` files (toolbar and dialog toggles are viewing choices: no
/// undo, not checked).
/// The last two tests read all of `Foldscape/UI` outside `AppState`, by the name of the method called.
@Suite(.tags(.model))
struct InspectorCheckboxTests {
    static let uiFolder = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().appending(path: "Foldscape/UI")

    static func inspectorFiles() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: uiFolder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("Inspector") && $0.pathExtension == "swift" }
    }

    @Test func everyInspectorCheckboxUsesToggleRow() throws {
        let files = try Self.inspectorFiles()
        #expect(files.count > 5, "found the inspector's files")
        for file in files {
            let toggles = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "Toggle(").count - 1
            // toggleRow itself, in Inspector.swift, is the only Toggle allowed.
            let allowed = file.lastPathComponent == "Inspector.swift" ? 1 : 0
            #expect(toggles == allowed, "\(file.lastPathComponent) makes its own Toggle: use toggleRow")
        }
    }

    /// Buttons that change only what is shown, not the scene, so they have nothing to wait for.
    static let viewingButtonActions = [
        "state.inspectorTab = tab",   // Inspector.swift: the tab buttons
        "isExpanded.toggle()",        // InspectorSection.swift: a section's fold arrow
    ]

    @Test func everyInspectorButtonWaitsForTyping() throws {
        // `Button` then its title on the same line (or none), then the action's opening brace.
        // The word boundary skips helpers such as `materialPresetButton(`.
        let anyButton = try Regex(#"\bButton\s*[({]"#)
        let buttonAction = try Regex(#"\bButton\s*(?:\([^{\n]*\))?\s*\{\s*([^\n]*)"#)
        var buttonsSeen = 0
        for file in try Self.inspectorFiles() {
            let source = try String(contentsOf: file, encoding: .utf8)
            let name = file.lastPathComponent
            let actions = source.matches(of: buttonAction).compactMap { $0.output[1].substring.map(String.init) }
            // A button this reading can't follow (a title over several lines, `Button(action:)`)
            // must not slip through unchecked.
            #expect(actions.count == source.matches(of: anyButton).count,
                    "\(name) has a Button this test can't read: put its title on one line, its action in the trailing { }")
            for action in actions {
                buttonsSeen += 1
                let waits = action.hasPrefix("FileMenu.afterEditing")
                    || Self.viewingButtonActions.contains { action.hasPrefix($0) }
                #expect(waits, "\(name): a Button acts without FileMenu.afterEditing: \(action)")
            }
        }
        #expect(buttonsSeen > 10, "found the inspector's buttons")
    }

    static let appFile = uiFolder.deletingLastPathComponent().appending(path: "FoldscapeApp.swift")

    /// Moving the cursor from the window (a key command, a click or drag on the ruler, a key's
    /// right-click menu) must also wait: the half-typed number belongs to the key at the old
    /// cursor, and would otherwise land at the new one. So every place outside `AppState` that
    /// moves the cursor, plays or edits a key from the ruler has `FileMenu.afterEditing` on its
    /// line or the line before. (The strip's Easing picker and Turns box aren't moves: they act
    /// on the key the cursor stays on.)
    @Test func everyCursorMoveAndRulerKeyEditWaitsForTyping() throws {
        let move = try Regex(#"state\.(currentTime\s*[-+]?=[^=]|goTo|togglePlayback\(|deleteKey\(|setEasing\(|setTurns\(|setCameraPath\(|resetCamera\(|frameShape\(|getOut\()"#)
        let files = try FileManager.default.contentsOfDirectory(at: Self.uiFolder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" && !$0.lastPathComponent.hasPrefix("AppState") } + [Self.appFile]
        var movesSeen = 0
        for file in files {
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")
            for (i, line) in lines.enumerated() where line.contains(move) {
                if line.contains("state.setTurns(whole,") { continue }
                movesSeen += 1
                let waits = line.contains("FileMenu.afterEditing") || (i > 0 && lines[i - 1].contains("FileMenu.afterEditing"))
                #expect(waits, "\(file.lastPathComponent):\(i + 1) moves the cursor or edits a key without FileMenu.afterEditing")
            }
        }
        #expect(movesSeen > 10, "found the cursor moves")
    }

    /// The same for everything else a button or menu item outside `AppState` does to the document
    /// (load a preset or snapshot, fill or keep the mixer, mutate, add or delete a key, a camera
    /// slot, an undo jump) or to start an export (the Render dialogs): a half-typed number must
    /// land first, or the preset is loaded and the typed value written onto it afterwards. Such a
    /// call sits inside a `FileMenu.afterEditing { }` opened at most six lines above it: the nearest
    /// `afterEditing` before the call must still have a brace open there, so a neighbouring
    /// button's doesn't count. A new scene-changing `AppState` method called from a button gets its name added here.
    /// Not listed, because they run at drag or typing rate and have no box to wait for: sliders
    /// and number boxes (`set`, `setMixer`, `retimeKey`, `beginEditDrag`…) and viewport drags.
    @Test func everySceneChangeFromAButtonOrMenuWaitsForTyping() throws {
        let change = try Regex(#"state\.(load|loadSnapshot|fillMixerB|keepMix|swapMixerEnds|shuffleMixerB|sendSnapshotsToMixer|addSnapshotToTimeline|addAllSnapshotsToTimeline|mutate|openVariations|applyVariation|applySymmetry|applyMaterialPreset|applyLightingMood|applyQuickLoop|closeLoop|stretchKeysToLength|smoothTangents|initCurveKeys|resetCurveHandles|addKey|addCurveKey|duplicateKey|duplicateSelectedKey|deleteSelectedKey|addLight|removeLight|flipLight|switchHeadlight|setLightSide|recallCameraSlot|saveCameraSlot|clearCameraSlot|clearAllCameraSlots|clickCameraSlot|jumpToUndoHistory|saveUnsavedFinalRenderAsPNG)\(|state\.shows(FinalRender|VideoRender)Dialog = true"#)
        let files = try FileManager.default.contentsOfDirectory(at: Self.uiFolder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" && !$0.lastPathComponent.hasPrefix("AppState") } + [Self.appFile]
        var changesSeen = 0
        var filesWithChanges = Set<String>()
        for file in files {
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")
            for (i, line) in lines.enumerated() {
                guard let call = line.firstMatch(of: change) else { continue }
                // PresetsMenu's `choose(_:)` holds the load; both of its callers wait.
                if line.contains("state.load(") && i > 0 && lines[i - 1].contains("isn't the user's to overwrite") { continue }
                changesSeen += 1
                filesWithChanges.insert(file.lastPathComponent)
                let before = lines[max(0, i - 6)..<i].joined(separator: "\n") + "\n" + line[..<call.range.lowerBound]
                let waits = before.range(of: "afterEditing", options: .backwards).map { found in
                    let inside = before[found.upperBound...]
                    return inside.count(where: { $0 == "{" }) > inside.count(where: { $0 == "}" })
                } ?? false
                #expect(waits, "\(file.lastPathComponent):\(i + 1) changes the scene or starts an export without FileMenu.afterEditing")
            }
        }
        #expect(changesSeen > 60, "found the scene changes")
        // The places the first version of this check didn't reach.
        for name in ["MixerStrip.swift", "ContentView.swift", "PinsStrip.swift", "StudioBrowser.swift"] {
            #expect(filesWithChanges.contains(name), "\(name) has scene changes this test reads")
        }
        let presets = try String(contentsOf: Self.uiFolder.appending(path: "PresetsMenu.swift"), encoding: .utf8)
        #expect(presets.components(separatedBy: "FileMenu.afterEditing { choose(preset) }").count == 3,
                "both preset menu buttons wait before choose(_:)")
    }
}
