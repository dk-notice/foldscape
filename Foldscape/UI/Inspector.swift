import SwiftUI

/// The panel on the right of the window, in four tabs (`InspectorTab`): every fractal, look and
/// camera value, editable. Scene edits go through `AppState.set` (via `sceneValue` / `numberRow`
/// below), so they can be undone; camera edits write the camera directly (the camera isn't
/// undoable, see `AppState`). Each section but the camera's and the fractal's is in its own
/// `Inspector+Name.swift`; the mixer is in the strip under the picture (`MixerStrip`).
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

    // MARK: Camera

    private var cameraSection: some View {
        InspectorSection(title: "Camera", isExpanded: $showsCamera, reset: state.resetCamera) {
            LabeledContent("Target") {
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { axis in
                        NumberField(label: Self.axisNames[axis], value: target(axis))
                            .frame(width: 54)
                            .accessibilityLabel("Target \(Self.axisNames[axis])")
                    }
                }
            }
            SliderRow(label: "Distance",
                      value: camera(\.distance, OrbitCamera.distanceRange),
                      bar: SliderTravel(range: 0.01...20, scale: .logarithmic),
                      format: .number.precision(.significantDigits(1...4)))
            SliderRow(label: "Yaw", value: camera(\.yaw, -180...180),
                      bar: SliderTravel(range: -180...180), unit: "°")
            SliderRow(label: "Pitch", value: camera(\.pitch, OrbitCamera.pitchRange),
                      bar: SliderTravel(range: OrbitCamera.pitchRange), unit: "°")
            SliderRow(label: "Field of view", value: camera(\.fieldOfView, OrbitCamera.fieldOfViewRange),
                      bar: SliderTravel(range: OrbitCamera.fieldOfViewRange), unit: "°")
            LabeledContent("Position", value: vector(state.scene.camera.position))
        }
    }

    /// A camera value, clamped to what the camera allows.
    private func camera(_ keyPath: WritableKeyPath<OrbitCamera, Double>,
                        _ range: ClosedRange<Double>) -> Binding<Double> {
        Binding(get: { state.scene.camera[keyPath: keyPath] },
                set: { state.scene.camera[keyPath: keyPath] = $0.clamped(to: range) })
    }

    private func target(_ axis: Int) -> Binding<Double> {
        Binding(get: { state.scene.camera.target[axis] },
                set: { state.scene.camera.target[axis] = $0 })
    }

    // MARK: Fractal

    private var fractalSection: some View {
        InspectorSection(title: "Fractal", isExpanded: $showsFractal,
                         reset: { state.set(\.fractal, to: Fractal(), actionName: "Reset Fractal") }) {
            SliderRow(label: "Iterations", value: iterationsNumber,
                      bar: SliderTravel(range: Double(Fractal.iterationRange.lowerBound)...Double(Fractal.iterationRange.upperBound),
                                        step: 1),
                      onDrag: drag("Change Iterations"))
            numberRow("Scale", \.fractal.scale, range: Fractal.scaleRange, slider: Fractal.scaleRange)
            xyzRows("Center", \.fractal.centre, range: Fractal.centreRange, slider: Fractal.centreRange)
                // Scaling by 1 about any point changes nothing.
                .disabled(state.scene.fractal.scale == 1)
        }
    }

    /// Iterations as the row's number: a whole number, whether dragged or typed.
    private var iterationsNumber: Binding<Double> {
        let iterations = sceneValue(\.fractal.iterations, actionName: "Change Iterations") {
            $0.clamped(to: Fractal.iterationRange)
        }
        return Binding(get: { Double(iterations.wrappedValue) },
                       // Clamped before the conversion: a huge typed number must not overflow Int.
                       set: { iterations.wrappedValue = Int($0.rounded().clamped(to: -1000...1000)) })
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
    /// three axes of a rotation).
    func numberRow(_ label: String, _ keyPath: WritableKeyPath<SceneModel, Double>,
                   range: ClosedRange<Double>, bar: SliderTravel, percent: Bool = false, unit: String = "",
                   format: FloatingPointFormatStyle<Double>? = nil, actionName: String? = nil) -> some View {
        let actionName = actionName ?? "Change \(label)"
        let value = sceneValue(keyPath, actionName: actionName) { $0.clamped(to: range) }
        return numberRow(label, value: percent ? Binding(get: { value.wrappedValue * 100 },
                                                         set: { value.wrappedValue = $0 / 100 }) : value,
                         bar: bar, unit: unit, format: format, actionName: actionName)
    }

    /// The same with a bar of its own, over `slider`.
    func numberRow(_ label: String, _ keyPath: WritableKeyPath<SceneModel, Double>,
                   range: ClosedRange<Double>, slider: ClosedRange<Double>,
                   scale: SliderTravel.Scale = .linear, percent: Bool = false, unit: String = "",
                   format: FloatingPointFormatStyle<Double>? = nil, actionName: String? = nil) -> some View {
        numberRow(label, keyPath, range: range, bar: SliderTravel(range: slider, scale: scale), percent: percent,
                  unit: unit, format: format, actionName: actionName)
    }

    /// A slider row over any binding (the binding clamps and records the undo step); a drag is
    /// one undo step named `actionName`.
    func numberRow(_ label: String, value: Binding<Double>, bar: SliderTravel, unit: String = "",
                   format: FloatingPointFormatStyle<Double>? = nil, actionName: String) -> some View {
        SliderRow(label: label, value: value, bar: bar, format: format, unit: unit, onDrag: drag(actionName))
    }

    /// Three rows, "<label> x", "<label> y", "<label> z", for one vector's components.
    @ViewBuilder func xyzRows(_ label: String, _ vector: WritableKeyPath<SceneModel, SIMD3<Double>>,
                              range: ClosedRange<Double>, slider: ClosedRange<Double>, unit: String = "",
                              actionName: String? = nil) -> some View {
        numberRow("\(label) x", vector.appending(path: \.x), range: range, slider: slider, unit: unit,
                  actionName: actionName)
        numberRow("\(label) y", vector.appending(path: \.y), range: range, slider: slider, unit: unit,
                  actionName: actionName)
        numberRow("\(label) z", vector.appending(path: \.z), range: range, slider: slider, unit: unit,
                  actionName: actionName)
    }

    /// A colour swatch for one scene colour, each channel clamped to `range`; `title` names it in
    /// the popover and in undo.
    func colourSwatch(_ title: String, _ keyPath: WritableKeyPath<SceneModel, SIMD3<Double>>,
                      range: ClosedRange<Double>) -> some View {
        let actionName = "Change \(title)"
        return ColourSwatch(label: title, colour: state.scene[keyPath: keyPath],
                            set: { state.set(keyPath, to: $0.clampedComponents(to: range), actionName: actionName) },
                            onDrag: drag(actionName))
    }

    /// A checkbox with its title beside it in the right column, as Xcode lays one out. A click
    /// waits for a half-typed number to be sent first (`FileMenu.afterEditing`), then calls `set`,
    /// which records the undo step.
    func toggleRow(_ title: String, isOn: @autoclosure @escaping () -> Bool, help: String,
                   set: @escaping (Bool) -> Void) -> some View {
        LabeledContent("") {
            Toggle(title, isOn: Binding(get: isOn, set: { on in FileMenu.afterEditing { set(on) } }))
                .help(help)
        }
    }

    /// Start and end of a slider or colour drag, so the whole drag is one undo step.
    func drag(_ actionName: String) -> (Bool) -> Void {
        { began in began ? state.beginEditDrag() : state.endEditDrag(actionName: actionName) }
    }

    // MARK: Shared pieces

    static let axisNames = ["x", "y", "z"]

    func vector(_ v: SIMD3<Double>) -> String {
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(3))
        return "(\(v.x.formatted(style)), \(v.y.formatted(style)), \(v.z.formatted(style)))"
    }
}
