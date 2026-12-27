import SwiftUI

/// Compact popover for nudging all active gradient stops together in Oklab LCH (Hue, Saturation,
/// Lightness). Previews live on the fractal while dragging; each drag is one undo step.
/// Kept until Step 70b folds Tune into the interactive gradient ramp editor.
struct GradientTunePopover: View {
    let state: AppState

    @State private var baseColours: [SIMD3<Double>]?
    @State private var baseCount: Int = Material.gradientColourCount
    @State private var lastWrittenColours: [SIMD3<Double>]?
    @State private var tune = GradientTune()
    @State private var ownDrag = OwnDrag()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Tune Gradient").font(.headline)
                Spacer(minLength: 0)
                ControlButton("Reset") {
                    FileMenu.afterEditing {
                        pauseAndRefreshBase()
                        guard let baseColours, !tune.isIdentity else { return }
                        tune = GradientTune()
                        lastWrittenColours = baseColours
                        state.change(\.material, actionName: "Reset Gradient Tune") {
                            $0 = $0.clamped()
                            $0.gradientColours = baseColours
                        }
                    }
                }
                .controlSize(.small)
                .disabled(tune.isIdentity)
                .help("Restore the gradient colors to how they were when you opened Tune.")
            }

            tuneRow(
                label: "Hue",
                value: Binding(
                    get: { tune.hueDegrees },
                    set: { newValue in applyTune { $0.hueDegrees = newValue.clamped(to: -180...180) } }
                ),
                range: -180...180,
                unit: "°",
                help: "Rotates every active gradient color's hue in Oklab while keeping perceived lightness steady."
            )
            tuneRow(
                label: "Saturation",
                value: Binding(
                    get: { tune.chromaScale * 100 },
                    set: { newValue in applyTune { $0.chromaScale = newValue.clamped(to: -100...100) / 100 } }
                ),
                range: -100...100,
                unit: "%",
                help: "Scales chroma across all active gradient colors. -100% is neutral grey; positive values enrich hues."
            )
            tuneRow(
                label: "Lightness",
                value: Binding(
                    get: { tune.lightnessOffset * 100 },
                    set: { newValue in applyTune { $0.lightnessOffset = newValue.clamped(to: -40...40) / 100 } }
                ),
                range: -40...40,
                unit: "%",
                help: "Shifts Oklab lightness up or down across all active gradient colors."
            )
        }
        .padding(12)
        .frame(width: 260)
        .onAppear { captureBase() }
        .onDisappear { ownDrag.endIfOpen() }
        .onChange(of: state.scene.material.gradientColours) {
            let current = state.scene.material.clamped().gradientColours
            if lastWrittenColours != current {
                captureBase()
            }
        }
        .onChange(of: state.scene.material.gradientCount) {
            if state.scene.material.clamped().gradientCount != baseCount {
                captureBase()
            }
        }
    }

    private func captureBase() {
        let material = state.scene.material.clamped()
        baseColours = material.gradientColours
        baseCount = material.gradientCount
        lastWrittenColours = material.gradientColours
        tune = GradientTune()
    }

    private func tuneRow(label: String, value: Binding<Double>, range: ClosedRange<Double>,
                         unit: String, help: String) -> some View {
        SliderRow(
            label: label,
            value: value,
            bar: SliderTravel(range: range),
            help: help,
            unit: unit,
            defaultValue: 0,
            onDrag: ownDrag.tracking { dragging in
                if dragging {
                    if baseColours == nil { captureBase() }
                    state.beginEditDrag()
                } else {
                    state.endEditDrag(actionName: "Tune Gradient")
                }
            }
        )
    }

    /// Stops playback before the gradient is read. When the clip changes the gradient, the frame it
    /// stops on has other colors than the ones being tuned: tuning starts again from those.
    private func pauseAndRefreshBase() {
        state.pause()
        if state.scene.material.clamped().gradientColours != lastWrittenColours { captureBase() }
    }

    private func applyTune(_ change: (inout GradientTune) -> Void) {
        pauseAndRefreshBase()
        change(&tune)
        state.change(\.material, actionName: "Tune Gradient") {
            $0 = $0.clamped()
            if let baseColours { $0.gradientColours = baseColours }
            $0 = $0.tuningGradient(tune)
            lastWrittenColours = $0.gradientColours
        }
    }
}
