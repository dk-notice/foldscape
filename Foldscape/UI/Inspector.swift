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
    @AppStorage("section.preTransform") var showsPreTransform = false
    @AppStorage("section.postTransform") var showsPostTransform = false
    @AppStorage("section.material") var showsColour = true  // the key from before step 34a split it
    @AppStorage("section.finish") var showsFinish = true
    @AppStorage("section.lighting") var showsLighting = true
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
        VStack(spacing: 0) {
            tabBar
            Divider()
            ScrollView {
                // Xcode's inspector look: labels right-aligned in a left column, controls on the right.
                VStack(alignment: .leading, spacing: 8) {
                    switch state.inspectorTab {
                    case .shape:
                        placementSection
                        fractalSection
                        baseShapeSection
                        foldPlanesSection
                        transformSection("Pre-transform", \.preTransform, isExpanded: $showsPreTransform)
                        transformSection("Post-transform", \.postTransform, isExpanded: $showsPostTransform)
                    case .surface:
                        colourSection
                        finishSection
                    case .light:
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
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
    }

    /// Icon tabs, as at the top of Xcode's inspector; ⌘⌥1–4 in the View menu do the same.
    private var tabBar: some View {
        HStack(spacing: 20) {
            ForEach(InspectorTab.allCases, id: \.self) { tab in
                Button { state.inspectorTab = tab } label: {
                    Image(systemName: tab.symbol)
                        .symbolVariant(state.inspectorTab == tab ? .fill : .none)
                        .foregroundStyle(state.inspectorTab == tab ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        .frame(width: 24, height: 20)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help("\(tab.name): \(tab.contents.lowercased())")
                .accessibilityLabel(tab.name)
                .accessibilityAddTraits(state.inspectorTab == tab ? .isSelected : [])
            }
        }
        .font(.system(size: 14))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }

    /// What the rows mark (step 38c): what the selected key changes (none while playing), and
    /// what changes anywhere in the clip.
    private var marks: SettingMarks {
        let timeline = state.timeline
        var marks = SettingMarks(animated: timeline.animatedPaths(paths: changeCache.changedPaths))
        if !state.isPlaying, let key = state.keyAtCursor {
            marks.changed = timeline.changedPaths(at: key.time, in: state.selectedKeyLane.tracks,
                                                  paths: changeCache.changedPaths)
        }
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
    /// the popover and in undo, and is its tooltip unless `help` is given (`ColourSwatch.help`).
    func colourSwatch(_ title: String, _ keyPath: WritableKeyPath<SceneModel, SIMD3<Double>>,
                      range: ClosedRange<Double>, help: String? = nil) -> some View {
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

    // MARK: Shared pieces

    static let axisNames = ["x", "y", "z"]

    func vector(_ v: SIMD3<Double>) -> String {
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(3))
        return "(\(v.x.formatted(style)), \(v.y.formatted(style)), \(v.z.formatted(style)))"
    }
}
