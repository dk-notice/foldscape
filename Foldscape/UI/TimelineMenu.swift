import SwiftUI

/// The Timeline menu: play, the clip's switches, loops and keys, also on the strip
/// (`TimelineRow`). Space plays too (`AppDelegate`), except while typing in a box.
///
/// A value a menu item shows (a title, a checkmark, greyed out) is read in the body, so the menu
/// rebuilds when it changes; a read inside a `Binding`'s closure alone isn't tracked.
struct TimelineMenu: Commands {
    let state: AppState

    var body: some Commands {
        CommandMenu("Timeline") {
            let playing = state.isPlaying, canPlay = state.canPlay
            let canAdd = state.canAddKey, canDelete = state.canDeleteKey, hasKeys = !state.timeline.isEmpty
            let canDuplicate = state.canDuplicateKey, canCloseLoop = state.canCloseLoop, canStretch = state.canStretchKeys
            let canSmoothTangents = state.canSmoothTangents, canInitCurveKeys = state.canInitCurveKeys
            Button(playing ? "Pause" : "Play") { FileMenu.afterEditing { state.togglePlayback() } }
                .keyboardShortcut(.space, modifiers: .option)
                .disabled(!canPlay)
            let loops = state.loops
            Toggle("Loop", isOn: Binding(get: { loops }, set: { state.setLoops($0) }))
            let smooth = state.timeline.cameraPath == .smooth
            Toggle("Smooth Camera Path", isOn: Binding(get: { smooth },
                                                       set: { on in FileMenu.afterEditing { state.setCameraPath(on ? .smooth : .straight) } }))
            let autoKey = state.autoKey
            Toggle("Auto-Key", isOn: Binding(get: { autoKey }, set: { state.autoKey = $0 }))
            let customCamera = state.usesCustomCamera
            Toggle("Custom Camera Preview", isOn: Binding(get: { customCamera },
                                                          set: { on in FileMenu.afterEditing { state.setCustomCamera(on) } }))
            let showEmpty = state.timelineView.showsEmptyLanes
            Toggle("Show Empty Lanes", isOn: Binding(get: { showEmpty }, set: { state.timelineView.showsEmptyLanes = $0 }))
            let showCurves = state.timelineView.showsCurveEditor
            Toggle("Show Curve Editor", isOn: Binding(get: { showCurves }, set: { state.timelineView.showsCurveEditor = $0 }))
            Divider()
            Menu("Quick Loops") {
                ForEach(Timeline.QuickLoop.allCases) { loop in
                    let enabled = state.canApplyQuickLoop(loop)
                    Button(loop.title) { FileMenu.afterEditing { state.applyQuickLoop(loop) } }
                        .disabled(!enabled)
                }
            }
            Button("Close Loop") { FileMenu.afterEditing { state.closeLoop() } }
                .disabled(!canCloseLoop)
            Button("Stretch Keys to Length") { FileMenu.afterEditing { state.stretchKeysToLength() } }
                .disabled(!canStretch)
            Button("Smooth Tangents") { FileMenu.afterEditing { state.smoothTangents() } }
                .disabled(!canSmoothTangents)
            Button("Init Keys [0,1]") { FileMenu.afterEditing { state.initCurveKeys() } }
                .disabled(!canInitCurveKeys)
            Divider()
            Button("Add Key") { FileMenu.afterEditing { state.addKey() } }
                .keyboardShortcut("k", modifiers: [.command, .option])
                .disabled(!canAdd)
            Button("Duplicate Key") { FileMenu.afterEditing { state.duplicateSelectedKey() } }
                .disabled(!canDuplicate)
            Button("Delete Key") {
                FileMenu.afterEditing { state.deleteSelectedKey() }
            }
            .keyboardShortcut(.delete, modifiers: [.command, .option])
            .disabled(!canDelete)
            Divider()
            Button("Previous Key") { FileMenu.afterEditing { state.goToPreviousKey() } }
                .keyboardShortcut("[")
                .disabled(!hasKeys || playing)
            Button("Next Key") { FileMenu.afterEditing { state.goToNextKey() } }
                .keyboardShortcut("]")
                .disabled(!hasKeys || playing)
            Button("Go to Start") { FileMenu.afterEditing { state.goToStart() } }
                .keyboardShortcut(.leftArrow, modifiers: [.command, .option])
                .disabled(playing)
            Button("Go to End") { FileMenu.afterEditing { state.goToEnd() } }
                .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
                .disabled(playing)
        }
    }
}
