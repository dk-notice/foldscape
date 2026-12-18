import SwiftUI

/// The panel on the right of the window, in four tabs (`InspectorTab`): every fractal, look and
/// camera value, editable. Scene edits go through `AppState.set` (via `sceneValue` / `numberRow`
/// below), so they can be undone; camera edits write the camera directly (the camera isn't
/// undoable, see `AppState`). Each section is in its own `Inspector+Name.swift`; this file
/// holds the tabs and the row functions every section uses. The mixer is in the strip under the picture (`MixerStrip`).
struct Inspector: View {
    let state: AppState

    // Which sections are open: a viewing choice, remembered across launches, not in scene files.
    // The busy ones (placement, fold planes, transforms) start closed.
    @AppStorage("section.placement") var showsPlacement = false
    @AppStorage("section.fractal") var showsFractal = true
    @AppStorage("section.baseShape") var showsBaseShape = true
    @AppStorage("section.foldPlanes") var showsFoldPlanes = false
    @AppStorage("section.boxAndSphereFolds") var showsBoxAndSphereFolds = false
    @AppStorage("section.preTransform") var showsPreTransform = false
    @AppStorage("section.postTransform") var showsPostTransform = false
    @AppStorage("section.material") var showsColour = true  // the key from before step 34a split it
    @AppStorage("section.finish") var showsFinish = true
    @AppStorage("section.lighting") var showsLighting = true
    @AppStorage("section.lightAngles") var showsLightAngles = false
    @AppStorage("section.sky") var showsSky = true
    @AppStorage("section.fog") var showsFog = true
    @AppStorage("section.ground") var showsGround = true
    @AppStorage("section.post") var showsPost = true
    @AppStorage("section.glow") var showsGlow = true
    @AppStorage("section.camera") var showsCamera = true
    @AppStorage("section.lens") var showsLens = true
    /// Which channel the post section's lift / gamma / gain sliders edit.
    @State var gradeChannel = GradeChannel.all
    /// Each key's changed paths, for the marks (`SettingMark`): worked out again only for keys
    /// that changed, since the inspector redraws at drag rate.
    @State private var changeCache = KeyChangeCache()

    var body: some View {
        let marks = marks, filters = state.filtersInspector
        // The tracks something changes in, for the tabs' dots and an empty tab's line.
        let animatedTracks = Set(marks.animated.compactMap(TrackSetting.track(of:)))
        VStack(spacing: 0) {
            tabBar(animatedTracks: animatedTracks)
            Divider()
            ScrollView {
                // Xcode's inspector look: labels right-aligned in a left column, controls on the right.
                VStack(alignment: .leading, spacing: 8) {
                    if filters, animatedTracks.isDisjoint(with: state.inspectorTab.tracks) {
                        Text("Nothing on this tab changes in the clip.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .padding(.top, 8)
                    }
                    switch state.inspectorTab {
                    case .shape:
                        if !filters { mutateBar(for: .shape) }
                        placementSection
                        fractalSection
                        baseShapeSection
                        foldPlanesSection
                        boxAndSphereFoldsSection
                        transformSection("Pre-transform", \.preTransform, isExpanded: $showsPreTransform)
                        transformSection("Post-transform", \.postTransform, isExpanded: $showsPostTransform)
                    case .surface:
                        if !filters { mutateBar(for: .surface) }
                        colourSection
                        finishSection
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
                        glowSection
                    }
                }
                .labeledContentStyle(InspectorRow())
                .environment(\.settingMarks, marks)
                .environment(\.filtersInspector, filters)
                .environment(\.hidesUnmarkedRows, filters)
                .environment(state)
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
    }

    /// Icon tabs, as at the top of Xcode's inspector; ⌘⌥1–4 in the View menu do the same. A
    /// red dot on a tab whose settings change in the clip, like the rows' own (step 40b), and
    /// on the right the switch for only those settings.
    private func tabBar(animatedTracks: Set<Track.Name>) -> some View {
        HStack(spacing: 20) {
            ForEach(InspectorTab.allCases, id: \.self) { tab in
                let animated = !animatedTracks.isDisjoint(with: tab.tracks)
                Button { state.inspectorTab = tab } label: {
                    Image(systemName: tab.symbol)
                        .symbolVariant(state.inspectorTab == tab ? .fill : .none)
                        .foregroundStyle(state.inspectorTab == tab ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        .frame(width: 24, height: 20)
                        .overlay(alignment: .topTrailing) {
                            if animated {
                                Circle().fill(.red).frame(width: 5, height: 5)
                            }
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help("\(tab.name): \(tab.contents.lowercased())" + (animated ? ". Some of it changes in the clip." : ""))
                .accessibilityLabel(tab.name)
                .accessibilityValue(animated ? "Animated" : "")
                .accessibilityAddTraits(state.inspectorTab == tab ? .isSelected : [])
            }
        }
        .font(.system(size: 14))
        .frame(maxWidth: .infinity)
        .overlay(alignment: .trailing) { animatedSwitch }
        .padding(.vertical, 6)
    }

    /// "Only animated" (step 40b, After Effects' U): only the rows that change in the clip.
    /// Greyed out while nothing changes; View → Show Only Animated Settings does the same.
    private var animatedSwitch: some View {
        // Shown off while nothing changes, whatever the switch was left at.
        let on = state.filtersInspector
        // After a half-typed number is sent: the filter may hide the box it is in.
        return Button { FileMenu.afterEditing { state.showsOnlyAnimated = !on } } label: {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .symbolVariant(on ? .fill : .none)
                .foregroundStyle(on ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .frame(width: 24, height: 20)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!state.timeline.animatesAnything)
        .help(on ? "Show every setting again." : "Show only the settings that change in the clip.")
        .accessibilityLabel("Only Animated Settings")
        .accessibilityValue(on ? "On" : "Off")
        .padding(.trailing, 8)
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
        let value = sceneValue(keyPath, actionName: actionName) { $0.clamped(to: range) }
        return numberRow(label, value: percent ? Binding(get: { value.wrappedValue * 100 },
                                                         set: { value.wrappedValue = $0 / 100 }) : value,
                         bar: bar, unit: unit, format: format, actionName: actionName, help: help)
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
                   help: String) -> some View {
        SliderRow(label: label, value: value, bar: bar, help: help, format: format, unit: unit,
                  onDrag: drag(actionName))
    }

    /// Three rows, "<label> x", "<label> y", "<label> z", for one vector's components, sharing
    /// one tooltip. `mark` is the vector's `SettingName` path; each row is marked by its own axis.
    @ViewBuilder func xyzRows(_ label: String, _ vector: WritableKeyPath<SceneModel, SIMD3<Double>>,
                              range: ClosedRange<Double>, slider: ClosedRange<Double>, unit: String = "",
                              actionName: String? = nil, mark: String, help: String) -> some View {
        numberRow("\(label) x", vector.appending(path: \.x), range: range, slider: slider, unit: unit,
                  actionName: actionName, help: help)
            .marked("\(mark)[0]")
        numberRow("\(label) y", vector.appending(path: \.y), range: range, slider: slider, unit: unit,
                  actionName: actionName, help: help)
            .marked("\(mark)[1]")
        numberRow("\(label) z", vector.appending(path: \.z), range: range, slider: slider, unit: unit,
                  actionName: actionName, help: help)
            .marked("\(mark)[2]")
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
            Toggle(title, isOn: Binding(get: { isOn }, set: { on in FileMenu.afterEditing { set(on) } }))
                .help(help)
        }
    }

    /// Start and end of a slider or colour drag, so the whole drag is one undo step.
    func drag(_ actionName: String) -> (Bool) -> Void {
        { began in began ? state.beginEditDrag() : state.endEditDrag(actionName: actionName) }
    }

    /// A Shape tab section's Reset: its own part of the fractal back to the defaults (`Fractal.Section`).
    func resetFractal(_ section: Fractal.Section, actionName: String) {
        state.set(\.fractal, to: state.scene.fractal.withDefaults(section), actionName: actionName)
    }

    /// Compact per-tab Mutate bar (Shape, Surface, or Light) with Gentle / Medium / Wild strength
    /// and a quick link to the 3×3 Variations grid. Every scene edit runs through `afterEditing`.
    private func mutateBar(for scope: Mutation.Scope) -> some View {
        HStack(spacing: 6) {
            Button("Mutate \(scope.name)", systemImage: "dice") { FileMenu.afterEditing { state.mutate(scope) } }
                .help("Vary \(scope.name.lowercased()) settings at the chosen strength while keeping the rest of the scene intact (one undo step).")
            Picker("Strength", selection: Bindable(state).mutationStrength) {
                ForEach(Mutation.Strength.allCases, id: \.self) { strength in
                    Text(strength.name).tag(strength)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
            .help("How far Mutate moves \(scope.name.lowercased()) settings: Gentle, Medium, or Wild.")
            Spacer(minLength: 0)
            Button("Variations", systemImage: "square.grid.3x3") { FileMenu.afterEditing { state.openVariations(scope: scope) } }
                .labelStyle(.iconOnly)
                .help("Open 8 visual \(scope.name.lowercased()) variations in the Studio Drawer (⌥⌘V).")
        }
        .controlSize(.small)
        .padding(.top, 8)
    }

    // MARK: Shared pieces

    static let axisNames = ["x", "y", "z"]

    func vector(_ v: SIMD3<Double>) -> String {
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(3))
        return "(\(v.x.formatted(style)), \(v.y.formatted(style)), \(v.z.formatted(style)))"
    }
}
