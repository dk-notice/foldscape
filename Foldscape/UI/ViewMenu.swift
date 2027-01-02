import SwiftUI

/// Foldscape's part of the View menu: the camera commands (⌘0 is the usual "back to the default
/// view" shortcut), the aspect lock, the composition guides, camera slots, navigation preferences, the debug views, Denoise, the panels and
/// the inspector's tabs.
///
/// A value a menu item shows (a title, a checkmark, greyed out) is read in the body, so the menu
/// rebuilds when it changes; a read inside a `Binding`'s closure alone isn't tracked.
struct ViewMenu: Commands {
    let state: AppState

    var body: some Commands {
        CommandGroup(before: .toolbar) {
            Button("Reset Camera") { FileMenu.afterEditing { state.resetCamera() } }
                .keyboardShortcut("0", modifiers: .command)
            // Step 22b. ⌘9 beside ⌘0 (the debug views take ⌘1 to ⌘8).
            Button("Frame Shape") { FileMenu.afterEditing { state.frameShape() } }
                .keyboardShortcut("9", modifiers: .command)
            Button("Get Out") { FileMenu.afterEditing { state.getOut() } }
                .keyboardShortcut("0", modifiers: [.command, .shift])
            // Step 80. In this menu because it reads the picture in view, like the two above;
            // the button is in Post → Tone, beside the Exposure it sets.
            Button("Meter Exposure") { FileMenu.afterEditing { state.meterExposure() } }
                .keyboardShortcut("e", modifiers: .command)
            // Step 74. A viewing choice, like the debug views below: no `afterEditing`, no undo.
            let aspectLock = state.viewport.aspectLock
            Menu("Aspect Ratio") {
                ForEach(AspectLock.Shape.allCases, id: \.self) { shape in
                    Toggle(aspectLock.name(of: shape), isOn: Binding(
                        get: { aspectLock.shape == shape },
                        set: { _ in
                            state.viewport.aspectLock.choose(shape)
                            // Custom's two numbers are typed in the toolbar's popover.
                            if shape == .custom { state.workspace.showsViewportQuality = true }
                        }
                    ))
                }
                Divider()
                Toggle("Portrait", isOn: Binding(
                    get: { aspectLock.isPortrait },
                    set: { state.viewport.aspectLock.isPortrait = $0 }
                ))
                .disabled(!aspectLock.canFlip)
            }
            // Step 76. A viewing choice too. The values are read here, in the body, so the
            // checkmarks follow them.
            let guides = state.viewport.compositionGuides
            let pictureRatio = aspectLock.ratio
            Menu("Guides") {
                // Ticked while something is drawn in this frame, not while something is chosen:
                // a phone's guide chosen in another frame draws nothing here.
                Toggle("Show Guides", isOn: Binding(
                    get: { !guides.drawn(ratio: pictureRatio).isEmpty },
                    set: { state.viewport.compositionGuides.show($0, ratio: pictureRatio) }
                ))
                .keyboardShortcut("g", modifiers: [.command, .option])
                Divider()
                ForEach(CompositionGuides.Guide.allCases, id: \.self) { guide in
                    Toggle(guide.name, isOn: Binding(
                        get: { guides.chosen.contains(guide) },
                        set: { state.viewport.compositionGuides.set(guide, on: $0) }
                    ))
                    // A phone's guide belongs to that phone's frame.
                    .disabled(!CompositionGuides.isOffered(guide, ratio: pictureRatio))
                }
            }
            // Step 83. A viewing choice too: the shown Local light's outline over the picture.
            // Read here, in the body, like the values above, so the checkmark follows it.
            let lightGuideIsOn = state.viewport.lightGuideIsOn
            Toggle("Light Guide", isOn: Binding(
                get: { lightGuideIsOn },
                set: { state.viewport.lightGuideIsOn = $0 }
            ))
            .keyboardShortcut("l", modifiers: [.command, .option])
            let trackpadScrollZooms = state.viewport.trackpadScrollZooms
            let invertMouseScrollZoom = state.viewport.invertMouseScrollZoom
            let cameraSlots = state.cameraSlots
            Menu("Camera Slots") {
                ForEach(0..<CameraSlots.count, id: \.self) { index in
                    Button("Recall Slot \(index + 1)") {
                        FileMenu.afterEditing { state.recallCameraSlot(index) }
                    }
                    .disabled(cameraSlots[index] == nil)
                }
                Divider()
                ForEach(0..<CameraSlots.count, id: \.self) { index in
                    Button("Save Slot \(index + 1)") {
                        FileMenu.afterEditing { state.saveCameraSlot(index) }
                    }
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [.command, .control])
                }
                Divider()
                Button("Clear All Slots") {
                    FileMenu.afterEditing { state.clearAllCameraSlots() }
                }
                .disabled(cameraSlots.isEmpty)
            }
            Menu("Navigation") {
                Toggle("Trackpad Scroll Zooms", isOn: Binding(
                    get: { trackpadScrollZooms },
                    set: { state.viewport.trackpadScrollZooms = $0 }
                ))
                Toggle("Invert Mouse Scroll Zoom", isOn: Binding(
                    get: { invertMouseScrollZoom },
                    set: { state.viewport.invertMouseScrollZoom = $0 }
                ))
            }
            Divider()
            // ⌘1 onwards, in menu order. Toggles show a checkmark on the current view.
            let current = state.viewport.debugView
            ForEach(Array(DebugView.allCases.enumerated()), id: \.offset) { index, view in
                Toggle(view.name, isOn: Binding(
                    get: { current == view },
                    set: { if $0 { state.viewport.debugView = view } }
                ))
                .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
            }
            Divider()
            let denoise = state.viewport.denoise
            Toggle("Denoise", isOn: Binding(get: { denoise }, set: { state.viewport.denoise = $0 }))
                .keyboardShortcut("d", modifiers: .command)
            Divider()
            // The five panels' show/hide items together (step 73-3): the toolbar's Studio, Mix,
            // Edit and Animate pills in their order, then the Pins strip. Each toggles only itself.
            let showsBrowser = state.workspace.showsStudioBrowser
            Button(showsBrowser ? "Hide Studio Drawer" : "Show Studio Drawer") { state.workspace.showsStudioBrowser.toggle() }
                .keyboardShortcut("b", modifiers: [.command, .option])
            Button(state.workspace.showsMixer ? "Hide Mixer" : "Show Mixer") { state.workspace.showsMixer.toggle() }
                .keyboardShortcut("m", modifiers: [.command, .option])
            let showsInspector = state.workspace.showsInspector
            Button(showsInspector ? "Hide Inspector" : "Show Inspector") { state.workspace.showsInspector.toggle() }
                .keyboardShortcut("i", modifiers: [.command, .control])
            Button(state.workspace.showsTimeline ? "Hide Timeline" : "Show Timeline") { state.workspace.showsTimeline.toggle() }
                .keyboardShortcut("t", modifiers: [.command, .control])
            let showsPins = state.workspace.showsPinsStrip
            Button(showsPins ? "Hide Pins Strip" : "Show Pins Strip") { state.workspace.showsPinsStrip.toggle() }
                .keyboardShortcut("p", modifiers: [.command, .option])
            let isCleanCanvas = state.workspace.isCleanCanvas
            Button(isCleanCanvas ? "Exit Clean Canvas" : "Clean Canvas") {
                FileMenu.afterEditing { state.workspace.toggleCleanCanvas() }
            }
            Divider()
            // ⌥⌘1–8, in the tab bar's reading order, like Xcode's inspector tabs; they open the
            // inspector if it's hidden. In a submenu since step 73-3, to shorten the menu; a submenu's
            // items keep their shortcuts.
            let tab = state.workspace.inspectorTab
            Menu("Inspector Tab") {
                ForEach(Array(InspectorTab.allCases.enumerated()), id: \.offset) { index, choice in
                    Toggle(choice.name, isOn: Binding(
                        get: { tab == choice },
                        set: { _ in
                            // After a half-typed number is sent: the old tab's boxes go with the switch.
                            FileMenu.afterEditing {
                                state.workspace.inspectorTab = choice
                                state.workspace.showsInspector = true
                            }
                        }
                    ))
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [.command, .option])
                }
            }
            // Step 40b: also Only Animated in the inspector's footer.
            let onlyAnimated = state.filtersInspector
            Toggle("Show Only Animated Settings", isOn: Binding(get: { onlyAnimated },
                                                                set: { on in FileMenu.afterEditing { state.workspace.showsOnlyAnimated = on } }))
                .disabled(!state.timeline.animatesAnything)
            Divider()
            let followSystem = state.workspace.windowAppearance == .system
            Toggle("Follow System Appearance", isOn: Binding(
                get: { followSystem },
                set: { state.workspace.windowAppearance = $0 ? .system : .darkroom }
            ))
            Divider()
        }
    }
}
