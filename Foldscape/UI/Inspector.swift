import SwiftUI

/// The panel on the right of the window: every camera and fractal value, editable.
/// Fractal edits go through `AppState.setFractal`, so they can be undone; camera edits
/// write the camera directly (the camera isn't undoable, see `AppState`).
struct Inspector: View {
    let state: AppState

    var body: some View {
        Form {
            cameraSection
            fractalSection
        }
        .formStyle(.grouped)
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
            }
            // The slider covers the small twists that give useful shapes; the box takes any angle.
            fractalRow("Rotation about z", \.postTransform.rotation.z, FractalTransform.rotationRange, slider: -45...45, unit: "°")
            fractalRow("Rotation about x", \.postTransform.rotation.x, FractalTransform.rotationRange, slider: -45...45, unit: "°")
        } header: {
            header("Fractal") { state.setFractal(Fractal(), actionName: "Reset Fractal") }
        }
    }

    private func centreAxis(_ axis: Int) -> WritableKeyPath<Fractal, Double> {
        let axes: [WritableKeyPath<Fractal, Double>] = [\.centre.x, \.centre.y, \.centre.z]
        return axes[axis]
    }

    private func fractalRow(_ label: String, _ keyPath: WritableKeyPath<Fractal, Double>,
                            _ range: ClosedRange<Double>, slider: ClosedRange<Double>,
                            unit: String = "") -> some View {
        let actionName = "Change \(label)"
        return SliderRow(
            label: label,
            value: Binding(get: { state.scene.fractal[keyPath: keyPath] },
                           set: { newValue in
                               var fractal = state.scene.fractal
                               fractal[keyPath: keyPath] = newValue.clamped(to: range)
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

    /// Start and end of a slider drag, so the whole drag is one undo step.
    private func drag(_ actionName: String) -> (Bool) -> Void {
        { began in began ? state.beginFractalDrag() : state.endFractalDrag(actionName: actionName) }
    }

    // MARK: Shared pieces

    private let degrees = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...2))

    private func header(_ title: String, reset: @escaping () -> Void) -> some View {
        HStack {
            Text(title)
            Spacer()
            Button("Reset", action: reset)
                .buttonStyle(.link)
                .font(.callout)
        }
    }

    private func vector(_ v: SIMD3<Double>) -> String {
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(3))
        return "(\(v.x.formatted(style)), \(v.y.formatted(style)), \(v.z.formatted(style)))"
    }
}
