import AppKit
import SwiftUI

/// The docked, drag-resizable panel on the right of the window, in four tabs (`InspectorTab`):
/// every fractal, look and camera value, editable. Scene edits go through `AppState.set` (via
/// `sceneValue` / `numberRow` below), so they can be undone; camera edits write the camera directly
/// (the camera isn't undoable, see `AppState`). Each section is in its own `Inspector+Name.swift`;
/// this file holds the tabs, resize handle and row functions every section uses. The mixer is in
/// the strip under the picture (`MixerStrip`).
struct Inspector: View {
    let state: AppState

    static let defaultWidth: CGFloat = 310
    static let compactMaxWidth: CGFloat = 340
    static let widthRange: ClosedRange<CGFloat> = 280...420

    /// Live drag state kept out of `@Observable` `AppState` so resizing never triggers window-wide
    /// invalidations per pixel. Using `@GestureState` guarantees cancelled drags reset cleanly.
    @GestureState private var dragTranslationWidth: CGFloat?
    @State private var dragStartWidth: CGFloat?
    @State private var isHoveringResizeHandle = false
    @State private var isShowingResizeCursor = false

    /// Effective Inspector width for a remembered user width and compact-window state.
    static func effectiveWidth(userWidth: CGFloat, isCompactWindow: Bool) -> CGFloat {
        let base = userWidth.clamped(to: widthRange)
        return isCompactWindow ? min(base, compactMaxWidth) : base
    }

    /// Leading-edge drag: pulling left (`translation < 0`) widens the right-hand Inspector.
    static func draggedWidth(from start: CGFloat, translation: CGFloat,
                             isCompactWindow: Bool = false) -> CGFloat {
        let upper = isCompactWindow ? compactMaxWidth : widthRange.upperBound
        return (start - translation).clamped(to: widthRange.lowerBound...upper)
    }

    private var shownWidth: CGFloat {
        let settled = Self.effectiveWidth(userWidth: state.workspace.inspectorWidth, isCompactWindow: state.workspace.isCompactWindow)
        guard let delta = dragTranslationWidth else { return settled }
        return Self.draggedWidth(from: dragStartWidth ?? settled, translation: delta,
                                 isCompactWindow: state.workspace.isCompactWindow)
    }

    // Which sections are open: a viewing choice, remembered across launches, not in scene files.
    // The busy or optional ones (placement, cutout, 4D slice, fold planes, box & sphere,
    // transforms, fog, ground) start closed; optional sections auto-expand when switched on.
    @AppStorage("section.placement") var showsPlacement = false
    @AppStorage("section.fractal") var showsFractal = true
    @AppStorage("section.baseShape") var showsBaseShape = true
    @AppStorage("section.cutout") var showsCutout = false
    @AppStorage("section.slice4D") var showsSlice4D = false
    @AppStorage("section.foldPlanes") var showsFoldPlanes = false
    @AppStorage("section.foldPlaneList") var showsFoldPlaneList = false
    @AppStorage("section.schedule") var showsSchedule = false
    @AppStorage("section.spaceWarp") var showsSpaceWarp = false
    @AppStorage("section.boxAndSphereFolds") var showsBoxAndSphereFolds = false
    @AppStorage("section.preTransform") var showsPreTransform = false
    @AppStorage("section.postTransform") var showsPostTransform = false
    @AppStorage("section.material") var showsColour = true  // the key from before step 34a split it
    @AppStorage("section.finish") var showsFinish = true
    @AppStorage("section.finishDrivers") var showsFinishDrivers = false
    @AppStorage("section.finishAdvanced") var showsFinishAdvanced = false
    @AppStorage("section.cutFace") var showsCutFace = false
    @AppStorage("section.lighting") var showsLighting = true
    @AppStorage("section.lightAngles") var showsLightAngles = false
    @AppStorage("section.sky") var showsSky = true
    @AppStorage("section.fog") var showsFog = false
    @AppStorage("section.ground") var showsGround = false
    @AppStorage("section.post") var showsPost = true
    @AppStorage("section.postCurve") var showsPostCurve = false
    @AppStorage("section.camera") var showsCamera = true
    @AppStorage("section.cameraCoordinates") var showsCameraCoordinates = false
    @AppStorage("section.lens") var showsLens = true
    /// Which channel the post section's lift / gamma / gain sliders edit.
    @State var gradeChannel = GradeChannel.all
    /// Which channel the post section's 5-point tone curve edits.
    @State var curveChannel = GradeChannel.all
    /// Gradient popovers and photo-drop highlight in `Inspector+Colour.swift`.
    @State var showsPalettes = false
    @State var showsGradientTune = false
    @State var isDroppingPhoto = false
    /// Each key's changed paths, for the marks (`SettingMark`): worked out again only for keys
    /// that changed, since the inspector redraws at drag rate.
    @State private var changeCache = KeyChangeCache()

    var body: some View {
        let marks = marks, filters = state.filtersInspector
        // The tracks something changes in, for the tabs' dots and an empty tab's line.
        let animatedTracks = Set(marks.animated.compactMap(TrackSetting.track(of:)))
        HStack(spacing: 0) {
            resizeHandle
                .zIndex(1)
            VStack(spacing: 0) {
                tabBar(animatedTracks: animatedTracks)
                    .environment(\.controlRegister, state.controlRegister)
                Divider()
                ScrollView {
                    // Xcode's inspector look: labels right-aligned in a left column, controls on the right.
                    VStack(alignment: .leading, spacing: 8) {
                        if filters, animatedTracks.isDisjoint(with: state.workspace.inspectorTab.tracks) {
                            Text("Nothing on this tab changes in the clip.")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .padding(.top, 8)
                        }
                        switch state.workspace.inspectorTab {
                        case .shape:
                            if !filters { mutateBar(for: .shape) }
                            fractalSection
                            baseShapeSection
                            cutoutSection
                            slice4DSection
                            foldPlanesSection
                            hybridScheduleSection
                            spaceWarpSection
                            boxAndSphereFoldsSection
                            transformSection("Pre-transform", \.preTransform, isExpanded: $showsPreTransform)
                            transformSection("Post-transform", \.postTransform, isExpanded: $showsPostTransform)
                            placementSection
                        case .surface:
                            if !filters { mutateBar(for: .surface) }
                            colourSection
                            finishSection
                            cutFaceSection
                        case .light:
                            if !filters { mutateBar(for: .light) }
                            lightsSection
                            skySection
                            fogSection
                            groundSection
                        case .camera:
                            cameraSection
                            lensSection
                            // Exposure, vignette, grain and fringes are camera and film effects.
                            postSection
                        }
                    }
                    .labeledContentStyle(InspectorRow())
                    .environment(\.settingMarks, marks)
                    .environment(\.filtersInspector, filters)
                    .environment(\.hidesUnmarkedRows, filters)
                    .environment(\.controlRegister, state.controlRegister)
                    .environment(\.controlIsInRows, true)
                    .coordinateSpace(.named(ControlRegister.rowsSpace))
                    .environment(state)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                    .frame(width: shownWidth, alignment: .leading)
                }
                .frame(width: shownWidth)
            }
            .frame(width: shownWidth)
            .clipped()
            .background(.bar)
        }
        .onChange(of: dragTranslationWidth == nil) { _, ended in
            if ended { dragStartWidth = nil }
            syncResizeCursor()
        }
        .onDisappear {
            isHoveringResizeHandle = false
            dragStartWidth = nil
            if isShowingResizeCursor {
                isShowingResizeCursor = false
                NSCursor.pop()
            }
        }
    }

    private func syncResizeCursor() {
        let wantsCursor = isHoveringResizeHandle || dragTranslationWidth != nil
        guard wantsCursor != isShowingResizeCursor else { return }
        isShowingResizeCursor = wantsCursor
        if wantsCursor {
            NSCursor.resizeLeftRight.push()
        } else {
            NSCursor.pop()
        }
    }

    private var resizeHandle: some View {
        Divider()
            .overlay {
                Color.clear
                    .frame(width: 7)
                    .contentShape(.rect)
                    .onHover { hovering in
                        isHoveringResizeHandle = hovering
                        syncResizeCursor()
                    }
                    .gesture(
                        DragGesture(minimumDistance: 1, coordinateSpace: .global)
                            .updating($dragTranslationWidth) { value, translation, _ in
                                translation = value.translation.width
                            }
                            .onChanged { _ in
                                if dragStartWidth == nil {
                                    dragStartWidth = Self.effectiveWidth(
                                        userWidth: state.workspace.inspectorWidth,
                                        isCompactWindow: state.workspace.isCompactWindow
                                    )
                                }
                                syncResizeCursor()
                            }
                            .onEnded { value in
                                let start = dragStartWidth ?? Self.effectiveWidth(
                                    userWidth: state.workspace.inspectorWidth,
                                    isCompactWindow: state.workspace.isCompactWindow
                                )
                                state.workspace.inspectorWidth = Self.draggedWidth(
                                    from: start,
                                    translation: value.translation.width,
                                    isCompactWindow: state.workspace.isCompactWindow
                                )
                                dragStartWidth = nil
                                syncResizeCursor()
                            }
                    )
                    .onTapGesture(count: 2) {
                        state.workspace.inspectorWidth = Self.defaultWidth
                    }
                    .help("Drag to resize the Inspector. Double-click to reset width.")
            }
    }

    /// Segmented Darkroom pill tab bar matching the left Studio Drawer (step 52c); ⌥⌘1–4 in the
    /// View menu do the same. A red dot marks tabs whose settings change in the clip (step 40b),
    /// with the "Only Animated" filter toggle beside the pill track.
    private func tabBar(animatedTracks: Set<Track.Name>) -> some View {
        HStack(spacing: 6) {
            HStack(spacing: 2) {
                ForEach(InspectorTab.allCases, id: \.self) { tab in
                    let isSelected = state.workspace.inspectorTab == tab
                    let animated = !animatedTracks.isDisjoint(with: tab.tracks)
                    ControlButton("\(tab.name) tab", value: isSelected ? "selected" : nil,
                                  action: { state.workspace.inspectorTab = tab }) {
                        Text(tab.name)
                            .lineLimit(1)
                            .font(.caption.weight(isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? .primary : .secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background {
                                if isSelected {
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(.primary.opacity(0.16))
                                }
                            }
                            .overlay(alignment: .topTrailing) {
                                if animated {
                                    Circle()
                                        .fill(.red)
                                        .frame(width: 5, height: 5)
                                        .padding(.top, 3)
                                        .padding(.trailing, 3)
                                }
                            }
                            .contentShape(.rect(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                    .help("\(tab.name): \(tab.contents.lowercased())" + (animated ? ". Some of it changes in the clip." : ""))
                    .accessibilityLabel(tab.name)
                    .accessibilityValue(animated ? "Animated" : "")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(3)
            .background(.primary.opacity(0.06), in: .rect(cornerRadius: 8))
            animatedSwitch
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    /// "Only animated" (step 40b, After Effects' U): only the rows that change in the clip.
    /// Greyed out while nothing changes; View → Show Only Animated Settings does the same.
    private var animatedSwitch: some View {
        // Shown off while nothing changes, whatever the switch was left at.
        let on = state.filtersInspector
        // After a half-typed number is sent: the filter may hide the box it is in.
        return ControlButton("Only Animated Settings", value: on ? "on" : "off",
                             action: { FileMenu.afterEditing { state.workspace.showsOnlyAnimated = !on } }) {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .symbolVariant(on ? .fill : .none)
                .font(.system(size: 14))
                .foregroundStyle(on ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .frame(width: 24, height: 24)
                .background {
                    if on {
                        RoundedRectangle(cornerRadius: 6).fill(.tint.opacity(0.16))
                    }
                }
                .contentShape(.rect(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .disabled(!state.timeline.animatesAnything)
        .help(on ? "Show every setting again." : "Show only the settings that change in the clip.")
        .accessibilityLabel("Only Animated Settings")
        .accessibilityValue(on ? "On" : "Off")
    }

    /// What the rows mark (step 38c): what the selected key changes (none while playing), and
    /// what changes anywhere in the clip.
    private var marks: SettingMarks {
        if state.isEditingDrag, let frozen = changeCache.frozenMarks { return frozen }
        let timeline = state.timeline
        var marks = SettingMarks(animated: timeline.animatedPaths(paths: { [changeCache] track, before, key in
            changeCache.changedPaths(track, before: before, key: key)
        }))
        if !state.isPlaying, let key = state.keyAtCursor {
            marks.changed = timeline.changedPaths(at: key.time, in: state.selectedKeyRow.tracks,
                                                  paths: { [changeCache] track, before, key in
                changeCache.changedPaths(track, before: before, key: key)
            })
        }
        changeCache.frozenMarks = marks
        return marks
    }

    // MARK: Editing the scene

    /// Cached default scene for slider modified-dot comparisons and double-click resets.
    static let defaultScene = SceneModel()

    /// One scene value as a binding: a change goes through `clamp`, then `AppState.set`, so it
    /// can be undone.
    func sceneValue<Value>(_ keyPath: WritableKeyPath<SceneModel, Value>, actionName: String,
                           clamp: @escaping (Value) -> Value = { $0 }) -> Binding<Value> {
        Binding(get: { state.scene[keyPath: keyPath] },
                set: { state.set(keyPath, to: clamp($0), actionName: actionName) })
    }

    /// One scene number as a slider row, clamped to `range`, with the bar `bar` (one of
    /// `InspectorBars.swift` where the range sheets render it). `percent` shows a fraction ×100.
    /// The undo name is "Change <label>" unless one is given (rows sharing one name, like the
    /// three axes of a rotation). `help` is the row's tooltip (`SliderRow.help`).
    func numberRow(_ label: String, _ keyPath: WritableKeyPath<SceneModel, Double>,
                   range: ClosedRange<Double>, bar: SliderTravel, percent: Bool = false, unit: String = "",
                   format: FloatingPointFormatStyle<Double>? = nil, actionName: String? = nil,
                   help: String) -> some View {
        let actionName = actionName ?? "Change \(label)"
        let rawDefault = Self.defaultScene[keyPath: keyPath]
        let value = sceneValue(keyPath, actionName: actionName) { $0.clamped(to: range) }
        return numberRow(label, value: percent ? Binding(get: { value.wrappedValue * 100 },
                                                         set: { value.wrappedValue = $0 / 100 }) : value,
                         bar: bar, unit: unit, format: format, actionName: actionName,
                         defaultValue: percent ? rawDefault * 100 : rawDefault,
                         onReset: { state.set(keyPath, to: rawDefault, actionName: "Reset \(label)") },
                         help: help)
    }

    /// The same with a bar of its own, over `slider`.
    func numberRow(_ label: String, _ keyPath: WritableKeyPath<SceneModel, Double>,
                   range: ClosedRange<Double>, slider: ClosedRange<Double>,
                   scale: SliderTravel.Scale = .linear, percent: Bool = false, unit: String = "",
                   format: FloatingPointFormatStyle<Double>? = nil, actionName: String? = nil,
                   help: String) -> some View {
        numberRow(label, keyPath, range: range, bar: SliderTravel(range: slider, scale: scale), percent: percent,
                  unit: unit, format: format, actionName: actionName, help: help)
    }

    /// A slider row over any binding (the binding clamps and records the undo step); a drag is
    /// one undo step named `actionName`.
    func numberRow(_ label: String, value: Binding<Double>, bar: SliderTravel, unit: String = "",
                   format: FloatingPointFormatStyle<Double>? = nil, actionName: String,
                   defaultValue: Double? = nil, onReset: (() -> Void)? = nil,
                   help: String) -> some View {
        SliderRow(label: label, value: value, bar: bar, help: help, format: format, unit: unit,
                  defaultValue: defaultValue, onReset: onReset, onDrag: drag(actionName))
    }

    /// Three rows, "<label> x", "<label> y", "<label> z", for one vector's components, sharing
    /// one tooltip. `mark` is the vector's `SettingName` path; each row is marked by its own axis.
    @ViewBuilder func xyzRows(_ label: String, _ vector: WritableKeyPath<SceneModel, SIMD3<Double>>,
                              range: ClosedRange<Double>, slider: ClosedRange<Double>, unit: String = "",
                              actionName: String? = nil, mark: String, help: String,
                              disabled: (Bool, Bool, Bool) = (false, false, false)) -> some View {
        numberRow("\(label) x", vector.appending(path: \.x), range: range, slider: slider, unit: unit,
                  actionName: actionName, help: help)
            .marked("\(mark)[0]")
            .disabled(disabled.0)
        numberRow("\(label) y", vector.appending(path: \.y), range: range, slider: slider, unit: unit,
                  actionName: actionName, help: help)
            .marked("\(mark)[1]")
            .disabled(disabled.1)
        numberRow("\(label) z", vector.appending(path: \.z), range: range, slider: slider, unit: unit,
                  actionName: actionName, help: help)
            .marked("\(mark)[2]")
            .disabled(disabled.2)
    }

    /// A row with its label in the left column (`InspectorRow`) and `help` as the tooltip of the
    /// whole row, label and control. Every inspector row is built through this (or one of the
    /// row functions above), so none lacks a tooltip (`InspectorHelpTests`). A control in the
    /// row with a `.help` of its own shows that one instead.
    func row<Content: View>(_ label: String, help: String, @ViewBuilder content: () -> Content) -> some View {
        LabeledContent(label, content: content)
            .help(help)
    }

    /// A line of explanation in the right column, which sets nothing and so needs no tooltip.
    func note(_ text: String) -> some View {
        LabeledContent("") {
            Text(text)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.secondary)
        }
    }

    /// A colour swatch for one scene colour, each channel clamped to `range`; `title` names it in
    /// the popover and in undo. `help` is its tooltip, required like a row's: over the swatch the
    /// row's own tooltip doesn't show, so a swatch without one would show just its name.
    func colourSwatch(_ title: String, _ keyPath: WritableKeyPath<SceneModel, SIMD3<Double>>,
                      range: ClosedRange<Double>, help: String) -> some View {
        let actionName = "Change \(title)"
        return ColourSwatch(label: title, colour: state.scene[keyPath: keyPath],
                            set: { state.set(keyPath, to: $0.clampedComponents(to: range), actionName: actionName) },
                            onDrag: drag(actionName), help: help)
    }

    /// A checkbox with its title beside it in the right column, as Xcode lays one out. A click
    /// waits for a half-typed number to be sent first (`FileMenu.afterEditing`), then calls `set`,
    /// which records the undo step.
    func toggleRow(_ title: String, isOn: Bool, help: String,
                   set: @escaping (Bool) -> Void) -> some View {
        LabeledContent("") {
            ControlToggle(title: title, isOn: isOn, set: { on in FileMenu.afterEditing { set(on) } })
                .help(help)
        }
    }

    /// Start and end of a slider or colour drag, so the whole drag is one undo step.
    func drag(_ actionName: String) -> (Bool) -> Void {
        { began in began ? state.beginEditDrag() : state.endEditDrag(actionName: actionName) }
    }

    /// A Shape tab section's Reset: its own part of the fractal back to the defaults (`Fractal.Section`).
    func resetFractal(_ section: Fractal.Section, actionName: String) {
        state.change(\.fractal, actionName: actionName) { $0 = $0.withDefaults(section) }
    }

    /// Compact per-tab Mutate bar (Shape, Surface, or Light) with Gentle / Medium / Wild strength
    /// and a quick link to the 3×3 Variations grid. Every scene edit runs through `afterEditing`.
    private func mutateBar(for scope: Mutation.Scope) -> some View {
        HStack(spacing: 6) {
            ControlButton("Mutate \(scope.name)", systemImage: "dice") { FileMenu.afterEditing { state.mutate(scope) } }
                .help("Vary \(scope.name.lowercased()) settings at the chosen strength while keeping the rest of the scene intact (one undo step).")
            ControlPicker("Strength", selection: Bindable(state.studio).mutationStrength,
                          Mutation.Strength.allCases, title: \.name)
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
            .help("How far Mutate moves \(scope.name.lowercased()) settings: Gentle, Medium, or Wild.")
            Spacer(minLength: 0)
            ControlButton("Variations", systemImage: "square.grid.3x3") { FileMenu.afterEditing { state.openVariations(scope: scope) } }
                .labelStyle(.iconOnly)
                .help("Open 8 visual \(scope.name.lowercased()) variations in the Studio Drawer (⌥⌘V).")
        }
        .controlSize(.small)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.primary.opacity(0.05), in: .rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.08), lineWidth: 1))
        .padding(.top, 8)
    }

    /// Shared Darkroom quick-chip label used by Finish presets and Sky moods/colors.
    func quickChipLabel(_ title: String, isSelected: Bool) -> some View {
        Text(title)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .font(.caption.weight(isSelected ? .semibold : .medium))
            .foregroundStyle(isSelected ? .primary : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? AnyShapeStyle(.tint.opacity(0.24)) : AnyShapeStyle(.primary.opacity(0.06)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(isSelected ? AnyShapeStyle(.tint.opacity(0.65)) : AnyShapeStyle(.primary.opacity(0.10)), lineWidth: 1)
            )
            .contentShape(.rect(cornerRadius: 6))
    }

    // MARK: Shared pieces

    static let axisNames = ["x", "y", "z"]

    func vector(_ v: SIMD3<Double>) -> String {
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(3))
        return "(\(v.x.formatted(style)), \(v.y.formatted(style)), \(v.z.formatted(style)))"
    }
}
