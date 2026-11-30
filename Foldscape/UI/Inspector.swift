import SwiftUI

/// The panel on the right of the window: the mixer and every camera, lens, post, light, material and
/// fractal value, editable. Fractal, light, material, lens and post edits go through `AppState.setFractal` /
/// `setLighting` / `setMaterial` / `setLens` / `setPost`, so they can be undone; camera edits write the camera
/// directly (the camera isn't undoable, see `AppState`). The lens, the light, the material, the base
/// shape, the fold planes, the two transforms and the mixer are in `Inspector+Lens`, `Inspector+Post`, `Inspector+Lighting`,
/// `Inspector+Material`, `Inspector+BaseShape`, `Inspector+FoldPlanes`, `Inspector+Transforms` and
/// `Inspector+Mixer`.
struct Inspector: View {
    let state: AppState

    // Which sections are open. A view choice, so not part of the scene. The pre-transform
    // starts closed: it does nothing by default, and the panel is long.
    @State var showsMaterial = true
    @State var showsBaseShape = true
    @State var showsFoldPlanes = true
    @State var showsPreTransform = false
    @State var showsPostTransform = true
    /// Which channel the post section's lift / gamma / gain sliders edit.
    @State var gradeChannel = GradeChannel.all

    var body: some View {
        Form {
            renderSection
            mixerSection
            lightingSection
            materialSection
            cameraSection
            lensSection
            postSection
            fractalSection
            baseShapeSection
            foldPlanesSection
            transformSection("Pre-transform", \.preTransform, isExpanded: $showsPreTransform)
            transformSection("Post-transform", \.postTransform, isExpanded: $showsPostTransform)
        }
        .formStyle(.grouped)
    }

    // MARK: Render

    /// Viewing choices for the picture, not part of the scene: not saved, not undone.
    private var renderSection: some View {
        Section("Render") {
            Picker("Samples", selection: Binding(get: { state.sampleTarget },
                                                 set: { state.sampleTarget = $0 })) {
                ForEach(AppState.sampleTargetChoices, id: \.self) { Text("\($0)").tag($0) }
            }
            Toggle("Denoise", isOn: Binding(get: { state.denoise }, set: { state.denoise = $0 }))
            // Greyed out where no screen can go past white (macOS reports a potential of 1).
            Toggle("HDR highlights", isOn: Binding(get: { state.hdr }, set: { state.hdr = $0 }))
                .disabled(!screenCanShowHDR)
                .help("On a screen that can show light brighter than white, let the brightest highlights use it.")
            Button("Render Final Image…") { state.showsFinalRenderDialog = true }
                .disabled(state.finalRender != nil)
        }
    }

    private var screenCanShowHDR: Bool {
        NSScreen.screens.contains { $0.maximumPotentialExtendedDynamicRangeColorComponentValue > 1 }
    }

    // MARK: Camera

    private var cameraSection: some View {
        Section {
            LabeledContent("Target") {
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { axis in
                        NumberField(label: "xyz".map(String.init)[axis], value: target(axis))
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
        } header: {
            header("Camera") { state.resetCamera() }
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
        Section {
            VStack(spacing: 2) {
                LabeledContent("Iterations") {
                    Stepper(value: iterations, in: Fractal.iterationRange) {
                        Text("\(state.scene.fractal.iterations)").monospacedDigit()
                    }
                }
                Slider(value: iterationsSlider,
                       in: Double(Fractal.iterationRange.lowerBound)...Double(Fractal.iterationRange.upperBound),
                       step: 1, onEditingChanged: drag("Change Iterations"))
                    .controlSize(.small)
                    .labelsHidden()
            }
            fractalRow("Scale", \.scale, Fractal.scaleRange, slider: Fractal.scaleRange)
            ForEach(0..<3, id: \.self) { axis in
                fractalRow("Centre \("xyz".map(String.init)[axis])", centreAxis(axis), Fractal.centreRange,
                           slider: Fractal.centreRange)
                    // Scaling by 1 about any point changes nothing.
                    .disabled(state.scene.fractal.scale == 1)
            }
        } header: {
            header("Fractal") { state.setFractal(Fractal(), actionName: "Reset Fractal") }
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

    func header(_ title: String, reset: @escaping () -> Void) -> some View {
        HStack {
            Text(title)
            Spacer()
            Button("Reset", action: reset)
                .buttonStyle(.link)
                .font(.callout)
        }
    }

    func vector(_ v: SIMD3<Double>) -> String {
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(3))
        return "(\(v.x.formatted(style)), \(v.y.formatted(style)), \(v.z.formatted(style)))"
    }
}
