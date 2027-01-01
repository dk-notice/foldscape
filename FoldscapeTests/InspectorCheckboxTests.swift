import Foundation
import Synchronization
import Testing

/// Every inspector checkbox and button must send a half-typed number before it acts
/// (`FileMenu.afterEditing`): checkboxes by going through `Inspector.toggleRow` or `checkbox`, buttons by
/// calling `afterEditing` first. Fold twice once made its own `Toggle` and lost that (step 27a), and
/// several buttons had forgotten it until `8af14a2`.
/// A click can't be driven from a test, so this reads the inspector's source instead: every
/// `Foldscape/UI/Inspector*.swift` file. A checkbox or button in another file escapes it, so keep the
/// inspector's sections in `Inspector+…` files (toolbar and dialog toggles are viewing choices: no
/// undo, not checked).
/// The last two tests read all of `Foldscape/UI` outside `AppState`, by the name of the method called.
@Suite(.tags(.model))
nonisolated struct InspectorCheckboxTests {
    /// The app's sources, found from this file's own place in the checkout.
    static let appFolder = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().appending(path: "Foldscape")
    static let uiFolder = appFolder.appending(path: "UI")

    static func inspectorFiles() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: uiFolder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("Inspector") && $0.pathExtension == "swift" }
    }

    /// A source file's text, read once for all the tests here (each reads most of `Foldscape/UI`).
    static func text(of file: URL) throws -> String {
        try texts.withLock { texts in
            if let known = texts[file] { return known }
            let text = try String(contentsOf: file, encoding: .utf8)
            texts[file] = text
            return text
        }
    }
    private static let texts = Mutex<[URL: String]>([:])

    @Test func everyInspectorCheckboxUsesToggleRow() throws {
        let files = try Self.inspectorFiles()
        #expect(files.count > 5, "found the inspector's files")
        for file in files {
            let text = try Self.text(of: file)
            // The two are counted apart. Counting "Toggle(" alone, as until 2027-01-01, also
            // counted `ControlToggle(`, so a bare `Toggle(` in InspectorRows.swift passed as the
            // one allowed there.
            let bare = text.matches(of: /\bToggle\(/).count
            #expect(bare == 0, "\(file.lastPathComponent) makes its own Toggle: use toggleRow")
            // `checkbox`, in InspectorRows.swift, is the only `ControlToggle` allowed;
            // `toggleRow` is built on it.
            let registered = text.components(separatedBy: "ControlToggle(").count - 1
            let allowed = file.lastPathComponent == "InspectorRows.swift" ? 1 : 0
            #expect(registered == allowed, "\(file.lastPathComponent) makes its own ControlToggle: use toggleRow")
        }
    }

    /// Buttons that change only what is shown, not the scene, so they have nothing to wait for.
    static let viewingButtonActions = [
        "isExpanded.toggle()",        // InspectorSection.swift: a section's fold arrow
    ]

    @Test func everyInspectorButtonWaitsForTyping() throws {
        // Every inspector button is a `ControlButton` and every menu item a `ControlOption`
        // (`InspectorControlTests.everyInspectorControlRegisters`). The action is the first
        // brace after the name and its other arguments (`action: {` or a trailing `{`), and what
        // it does first is the first thing after that brace, on its line or the next.
        let anyButton = try Regex(#"\bControl(?:Button|Option)\("#)
        let buttonAction = try Regex(#"\bControl(?:Button|Option)\([^{]*\{\s*([^\n]*)"#)
        var buttonsSeen = 0
        for file in try Self.inspectorFiles() {
            let source = try Self.text(of: file)
            let name = file.lastPathComponent
            let actions = source.matches(of: buttonAction).compactMap { $0.output[1].substring.map(String.init) }
            // A button this reading can't follow must not slip through unchecked.
            #expect(actions.count == source.matches(of: anyButton).count,
                    "\(name) has a ControlButton or ControlOption this test can't read")
            for action in actions {
                buttonsSeen += 1
                let waits = action.hasPrefix("FileMenu.afterEditing")
                    || Self.viewingButtonActions.contains { action.hasPrefix($0) }
                #expect(waits, "\(name): a Button acts without FileMenu.afterEditing: \(action)")
            }
        }
        #expect(buttonsSeen > 10, "found the inspector's buttons")
    }

    /// The app's files outside `UI/`: the app itself and its delegate (the menus are in `UI/`).
    static let appFiles = ["FoldscapeApp.swift", "AppDelegate.swift"].map {
        appFolder.appending(path: $0)
    }

    /// Moving the cursor from the window (a key command, a click or drag on the ruler, a key's
    /// right-click menu) must also wait: the half-typed number belongs to the key at the old
    /// cursor, and would otherwise land at the new one. So every place outside `AppState` that
    /// moves the cursor, plays or edits a key from the ruler has `FileMenu.afterEditing` on its
    /// line or the line before. (The strip's Easing picker and Turns box aren't moves: they act
    /// on the key the cursor stays on.)
    @Test func everyCursorMoveAndRulerKeyEditWaitsForTyping() throws {
        let move = try Regex(#"state\.(currentTime\s*[-+]?=[^=]|goTo|togglePlayback\(|deleteKey\(|setEasing\(|setTurns\(|setCameraPath\(|resetCamera\(|frameShape\(|getOut\()"#)
        let files = try FileManager.default.contentsOfDirectory(at: Self.uiFolder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" && !$0.lastPathComponent.hasPrefix("AppState") } + Self.appFiles
        var movesSeen = 0
        for file in files {
            let lines = try Self.text(of: file).components(separatedBy: "\n")
            // (The plain search first: the pattern is slow, and nearly every line fails it here.)
            for (i, line) in lines.enumerated() where line.contains("state.") && line.contains(move) {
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
        let change = try Regex(#"state\.(load|loadSnapshot|fillMixerB|keepMix|swapMixerEnds|shuffleMixerB|sendSnapshotsToMixer|addSnapshotToTimeline|addAllSnapshotsToTimeline|mutate|openVariations|applyVariation|applySymmetry|applyMaterialPreset|applyLightingMood|applyQuickLoop|closeLoop|stretchKeysToLength|smoothTangents|initCurveKeys|resetCurveHandles|addKey|addCurveKey|duplicateKey|duplicateSelectedKey|deleteSelectedKey|addLight|removeLight|flipLight|switchHeadlight|setLightSide|placeLightAtCamera|recallCameraSlot|saveCameraSlot|clearCameraSlot|clearAllCameraSlots|clickCameraSlot|jumpToUndoHistory|saveUnsavedFinalRenderAsPNG)\(|state\.shows(FinalRender|VideoRender)Dialog = true"#)
        let files = try FileManager.default.contentsOfDirectory(at: Self.uiFolder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" && !$0.lastPathComponent.hasPrefix("AppState") } + Self.appFiles
        var changesSeen = 0
        var filesWithChanges = Set<String>()
        for file in files {
            let lines = try Self.text(of: file).components(separatedBy: "\n")
            for (i, line) in lines.enumerated() {
                guard line.contains("state."), let call = line.firstMatch(of: change) else { continue }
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
        let presets = try Self.text(of: Self.uiFolder.appending(path: "PresetsMenu.swift"))
        #expect(presets.components(separatedBy: "FileMenu.afterEditing { choose(preset) }").count == 3,
                "both preset menu buttons wait before choose(_:)")
    }

    static func viewFiles() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: uiFolder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" && !$0.lastPathComponent.hasPrefix("AppState") }
    }

    /// Changing which light, grade channel or camera the number boxes show must wait too: the box
    /// keeps its text while what it is bound to changes, so the number typed for the sun would be
    /// set on light 1. (A picker that sets a scene value changes no other box's target.)
    @Test func everyChangeOfWhatTheBoxesShowWaitsForTyping() throws {
        let selection = try Regex(#"(state\.viewport\.selectedLight|\bgradeChannel)\s*=[^=]|\$gradeChannel|state\.setCustomCamera\("#)
        // The declaration, and two that nothing typed can be waiting for: Reset (its button waits)
        // and Only Animated picking a light that changes in the clip.
        let exempt = ["@State var gradeChannel = ", "state.viewport.selectedLight = .sun", "state.viewport.selectedLight = light"]
        var seen = 0
        for file in try Self.viewFiles() + Self.appFiles {
            let lines = try Self.text(of: file).components(separatedBy: "\n")
            for (i, line) in lines.enumerated() {
                guard line.contains("state.") || line.contains("gradeChannel"),
                      let match = line.firstMatch(of: selection) else { continue }
                if exempt.contains(where: { line.trimmingCharacters(in: .whitespaces).hasPrefix($0) }) { continue }
                seen += 1
                #expect(line[..<match.range.lowerBound].contains("FileMenu.afterEditing {"),
                        "\(file.lastPathComponent):\(i + 1) changes what number boxes show without FileMenu.afterEditing on its line")
            }
        }
        #expect(seen >= 6, "found the light picker, the light ball, the grade channels, both Custom Camera buttons and the menu item")
    }

    /// Switching the inspector's tab takes the old tab's number boxes away before a half-typed
    /// number is sent, so it is lost (the outside review's #24). So every place a view or a menu
    /// switches the tab has `FileMenu.afterEditing` on its line or the few before it (the links
    /// between tabs set a section open first).
    @Test func everyTabSwitchWaitsForTyping() throws {
        var seen = 0
        for file in try Self.viewFiles() + Self.appFiles {
            let lines = try Self.text(of: file).components(separatedBy: "\n")
            for (i, line) in lines.enumerated() where line.contains("state.workspace.inspectorTab = ") {
                seen += 1
                let nearby = lines[max(0, i - 4)...i].joined(separator: "\n")
                #expect(nearby.contains("FileMenu.afterEditing {"),
                        "\(file.lastPathComponent):\(i + 1) switches the inspector tab without FileMenu.afterEditing")
            }
        }
        #expect(seen >= 8, "found the tab bar, the View menu, the four links and the two key selections")
    }

    /// While playing, `state.scene` is still the scene where Play began, until an edit pauses. A value
    /// worked out from it and handed to `state.set` would key those old settings at the paused
    /// moment. So no view passes `set` (or `fillMixerB`, or `state.scene.camera =`) a value that comes from
    /// `state.scene`, directly or through a local of the same function, unless `state.pause()`
    /// comes before the read: use `state.change`.
    @Test func noViewSetsAPartItReadBeforePausing() throws {
        var setsSeen = 0
        for file in try Self.viewFiles() {
            let source = try Self.text(of: file)
            setsSeen += source.components(separatedBy: "state.set(").count - 1
            for line in try Self.staleSets(in: source) {
                Issue.record("\(file.lastPathComponent):\(line) sets a value read from state.scene before pausing: use state.change")
            }
        }
        #expect(setsSeen > 20, "found the edits")
    }

    /// The check itself, on the patterns it is for and on the correct ones.
    @Test func theStaleSetCheckTellsTheTwoApart() throws {
        let stale = [
            "var part = state.scene.fractal\npart.kind = kind\nstate.set(\\.fractal, to: part, actionName: name)",
            "var post = Post()\npost.grain = state.scene.post.grain\nstate.set(\\.post, to: post, actionName: name)",
            "let part = state.scene.material.clamped()\nlet tuned = part.tuned()\nstate.set(\\.material, to: tuned, actionName: name)",
            "state.set(\\.fractal, to: state.scene.fractal.flipped(),\n          actionName: name)",
            "var camera = state.scene.camera\ncamera.yaw = 3\nstate.scene.camera = camera.clamped()",
        ]
        for source in stale { #expect(try Self.staleSets(in: source).count == 1, "\(source)") }
        // A pause covers its own block only: the second button here never pauses.
        let twoButtons = """
            Button {
                state.pause()
                state.set(\\.fractal, to: state.scene.fractal.flipped(), actionName: name)
            }
            Button {
                state.set(\\.fractal, to: state.scene.fractal.flipped(), actionName: name)
            }
            """
        #expect(try Self.staleSets(in: twoButtons) == [6])
        let fine = [
            "state.pause()\nvar camera = state.scene.camera\ncamera.yaw = 3\nstate.scene.camera = camera.clamped()",
            "let fractal = state.scene.fractal\nstate.set(\\.fractal.boxFold, to: $0, actionName: name)",
            "state.change(\\.fractal, actionName: name) { $0.kind = kind }",
            "let part = state.scene.fractal\nfunc other(part: Fractal) {\nstate.set(\\.fractal, to: part, actionName: name)",
        ]
        for source in fine { #expect(try Self.staleSets(in: source).isEmpty, "\(source)") }
    }

    /// The lines (from 1) that hand on a value read from `state.scene` with no pause before the read.
    /// Follows locals from line to line and forgets them at the next `func` or computed property.
    /// A pause counts until its block ends (the first line indented less than it): until
    /// 2027-01-01 it counted to the end of the function or property, so one paused button hid
    /// every later one in the same `body`.
    static func staleSets(in source: String) throws -> [Int] {
        let boundary = try Regex(#"\bfunc \w|^    (private |static |@ViewBuilder )*var \w+: [^=]*\{\s*$"#)
        // `let x = …`, `x = …` or `x.field = …`; not `x == …`.
        let assignment = try Regex(#"^\s*(?:let |var )?(\w+)(?:[.\[][^=]*)?\s*=\s*([^=].*)$"#)
        let handedOn = try Regex(#"state\.set\(.*?\bto: (.*?)(?:, actionName:.*|,)?$|state\.fillMixerB\(.*?from: (.*?)(?:, actionName:.*|,)?$|^\s*state\.scene(?:\.\w+)* = (.*)$"#)
        var fromScene: Set<String> = []
        var hasPaused = false
        var pauseIndent = 0
        var found: [Int] = []
        func isStale(_ text: Substring) -> Bool {
            if text.contains("state.scene") { return !hasPaused }
            // Names on their own: not a field (`.name`) and not a label (`name:`).
            return text.matches(of: #/[\w.]+:?/#).contains { word in
                guard word.output.last != ":", let name = word.output.split(separator: ".", omittingEmptySubsequences: false).first
                else { return false }
                return fromScene.contains(String(name))
            }
        }
        for (i, line) in source.components(separatedBy: "\n").enumerated() {
            if line.contains(boundary) { fromScene = []; hasPaused = false }
            let indent = line.prefix { $0 == " " }.count
            if hasPaused, indent < pauseIndent, !line.allSatisfy({ $0 == " " }) { hasPaused = false }
            if line.contains("state.pause()") { hasPaused = true; pauseIndent = indent }
            if let match = line.firstMatch(of: handedOn) {
                let value = (1...3).lazy.compactMap { match.output[$0].substring }.first ?? ""
                if isStale(value) { found.append(i + 1) }
            } else if let match = line.wholeMatch(of: assignment),
                      let name = match.output[1].substring, let value = match.output[2].substring, isStale(value) {
                fromScene.insert(String(name))
            }
        }
        return found
    }
}
