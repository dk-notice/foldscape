import SwiftUI

/// The panel on the right of the window, in three tabs (`InspectorTab`): every fractal, look and
/// camera value, editable. Fractal, light, material, lens and post edits go through `AppState.setFractal` /
/// `setLighting` / `setMaterial` / `setLens` / `setPost`, so they can be undone; camera edits write the camera
/// directly (the camera isn't undoable, see `AppState`). The lens, the post stack, the light, the
/// material, the base shape, the fold planes and the two transforms are in `Inspector+Lens`, `Inspector+Post`,
/// `Inspector+Lighting`, `Inspector+Material`, `Inspector+BaseShape`, `Inspector+FoldPlanes` and
/// `Inspector+Transforms`; the mixer is in the strip under the picture (`MixerStrip`).
struct Inspector: View {
    let state: AppState

    // Which sections are open: a viewing choice, remembered across launches, not in scene files.
    // The busy ones (fold planes, transforms) start closed.
    @AppStorage("section.fractal") var showsFractal = true
    @AppStorage("section.baseShape") var showsBaseShape = true
    @AppStorage("section.foldPlanes") var showsFoldPlanes = false
    @AppStorage("section.preTransform") var showsPreTransform = false
    @AppStorage("section.postTransform") var showsPostTransform = false
    @AppStorage("section.material") var showsMaterial = true
    @AppStorage("section.lighting") var showsLighting = true
    @AppStorage("section.post") var showsPost = true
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
                        fractalSection
                        baseShapeSection
                        foldPlanesSection
                        transformSection("Pre-transform", \.preTransform, isExpanded: $showsPreTransform)
                        transformSection("Post-transform", \.postTransform, isExpanded: $showsPostTransform)
                    case .look:
                        materialSection
                        lightingSection
                        postSection
                    case .camera:
                        cameraSection
                        lensSection
                    }
                }
                .labeledContentStyle(InspectorRow())
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
    }

    /// Icon tabs, as at the top of Xcode's inspector; ⌘⌥1–3 in the View menu do the same.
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
        InspectorSection(title: "Camera", isExpanded: $showsCamera, reset: { state.resetCamera() }) {
            LabeledContent("Target") {
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { axis in
                        NumberField(label: "xyz".map(String.init)[axis], value: target(axis))
                            .frame(width: 54)
                    }
                }
            }
            SliderRow(label: "Distance",
                      value: camera(\.distance, OrbitCamera.distanceRange),
                      sliderRange: 0.01...20, scale: .logarithmic,
                      format: .number.precision(.significantDigits(1...4)))
            SliderRow(label: "Yaw", value: camera(\.yaw, -180...180),
                      sliderRange: -180...180, format: degrees, unit: "°")
            SliderRow(label: "Pitch", value: camera(\.pitch, -OrbitCamera.pitchLimit...OrbitCamera.pitchLimit),
                      sliderRange: -OrbitCamera.pitchLimit...OrbitCamera.pitchLimit, format: degrees, unit: "°")
            SliderRow(label: "Field of view", value: camera(\.fieldOfView, OrbitCamera.fieldOfViewRange),
                      sliderRange: OrbitCamera.fieldOfViewRange, format: degrees, unit: "°")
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
                         reset: { state.setFractal(Fractal(), actionName: "Reset Fractal") }) {
            // Like a SliderRow: the stepper on the label's line, the slider under it.
            LabeledContent("Iterations") {
                VStack(alignment: .leading, spacing: 2) {
                    Stepper(value: iterations, in: Fractal.iterationRange) {
                        Text("\(state.scene.fractal.iterations)").monospacedDigit()
                    }
                    Slider(value: iterationsSlider,
                           in: Double(Fractal.iterationRange.lowerBound)...Double(Fractal.iterationRange.upperBound),
                           step: 1, onEditingChanged: drag("Change Iterations"))
                        .controlSize(.small)
                        .labelsHidden()
                }
            }
            fractalRow("Scale", \.scale, Fractal.scaleRange, slider: Fractal.scaleRange)
            ForEach(0..<3, id: \.self) { axis in
                fractalRow("Centre \("xyz".map(String.init)[axis])", centreAxis(axis), Fractal.centreRange,
                           slider: Fractal.centreRange)
                    // Scaling by 1 about any point changes nothing.
                    .disabled(state.scene.fractal.scale == 1)
            }
        }
    }

    private func centreAxis(_ axis: Int) -> WritableKeyPath<Fractal, Double> {
        let axes: [WritableKeyPath<Fractal, Double>] = [\.centre.x, \.centre.y, \.centre.z]
        return axes[axis]
    }

    func fractalRow(_ label: String, _ keyPath: WritableKeyPath<Fractal, Double>,
                    _ range: ClosedRange<Double>, slider: ClosedRange<Double>,
                    unit: String = "", actionName: String? = nil) -> some View {
        fractalRow(label, get: { $0[keyPath: keyPath] }, set: { $0[keyPath: keyPath] = $1 },
                   range, slider: slider, unit: unit, actionName: actionName)
    }

    /// One fractal number: reads it with `get`, and writes a change (clamped to `range`)
    /// with `set` through `setFractal`, so it can be undone.
    func fractalRow(_ label: String, get: @escaping (Fractal) -> Double,
                    set: @escaping (inout Fractal, Double) -> Void,
                    _ range: ClosedRange<Double>, slider: ClosedRange<Double>,
                    unit: String = "", actionName: String? = nil) -> some View {
        let actionName = actionName ?? "Change \(label)"
        return SliderRow(
            label: label,
            value: Binding(get: { get(state.scene.fractal) },
                           set: { newValue in
                               var fractal = state.scene.fractal
                               set(&fractal, newValue.clamped(to: range))
                               state.setFractal(fractal, actionName: actionName)
                           }),
            sliderRange: slider,
            format: unit == "°" ? degrees : .number.precision(.fractionLength(0...3)),
            unit: unit,
            onDrag: drag(actionName))
    }

    private var iterations: Binding<Int> {
        Binding(get: { state.scene.fractal.iterations },
                set: { newValue in
                    var fractal = state.scene.fractal
                    fractal.iterations = newValue.clamped(to: Fractal.iterationRange)
                    state.setFractal(fractal, actionName: "Change Iterations")
                })
    }

    private var iterationsSlider: Binding<Double> {
        Binding(get: { Double(state.scene.fractal.iterations) },
                set: { iterations.wrappedValue = Int($0.rounded()) })
    }

    /// Start and end of a slider drag (fractal, light or material), so the whole drag is one undo step.
    func drag(_ actionName: String) -> (Bool) -> Void {
        { began in began ? state.beginEditDrag() : state.endEditDrag(actionName: actionName) }
    }

    // MARK: Shared pieces

    var degrees: FloatingPointFormatStyle<Double> { .number.precision(.fractionLength(0...2)) }

    func vector(_ v: SIMD3<Double>) -> String {
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(3))
        return "(\(v.x.formatted(style)), \(v.y.formatted(style)), \(v.z.formatted(style)))"
    }
}
