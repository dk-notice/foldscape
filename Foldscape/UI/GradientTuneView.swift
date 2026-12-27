import SwiftUI

/// Inline Oklab LCH whole-palette tuning controls folded directly into the Palette section
/// (step 70b-1, replacing the floating `GradientTunePopover` so the canvas stays unobstructed).
/// Three compact scrubbable number tiles (`Hue`, `Sat`, `Light`) fit 3-across at 265 pt and
/// preview live on the ramp and fractal; each scrub or reset is one undo step.
struct GradientTuneView: View {
    let state: AppState

    @State private var baseColours: [SIMD3<Double>]?
    @State private var baseCount: Int = Material.gradientColourCount
    @State private var lastWrittenColours: [SIMD3<Double>]?
    @State private var tune = GradientTune()
    @State private var ownDrag = OwnDrag()

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text("Tune Palette")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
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
                .controlSize(.mini)
                .disabled(tune.isIdentity)
                .help("Restore the gradient colors to how they were when you opened Tune.")
            }

            ScrubFieldRow {
                ScrubField(
                    label: "Hue",
                    value: Binding(
                        get: { tune.hueDegrees },
                        set: { newValue in applyTune { $0.hueDegrees = newValue.clamped(to: -180...180) } }
                    ),
                    travel: SliderTravel(range: -180...180),
                    help: "Rotates every active gradient color's hue in Oklab while keeping perceived lightness steady.",
                    format: .number.precision(.fractionLength(0...1)),
                    defaultValue: 0,
                    onDrag: tuneDrag,
                    unit: "°"
                )
                ScrubField(
                    label: "Sat",
                    value: Binding(
                        get: { tune.chromaScale * 100 },
                        set: { newValue in applyTune { $0.chromaScale = newValue.clamped(to: -100...100) / 100 } }
                    ),
                    travel: SliderTravel(range: -100...100),
                    help: "Scales chroma across all active gradient colors. -100% is neutral grey; positive values enrich hues.",
                    format: .number.precision(.fractionLength(0...1)),
                    defaultValue: 0,
                    onDrag: tuneDrag,
                    unit: "%"
                )
                ScrubField(
                    label: "Light",
                    value: Binding(
                        get: { tune.lightnessOffset * 100 },
                        set: { newValue in applyTune { $0.lightnessOffset = newValue.clamped(to: -40...40) / 100 } }
                    ),
                    travel: SliderTravel(range: -40...40),
                    help: "Shifts Oklab lightness up or down across all active gradient colors.",
                    format: .number.precision(.fractionLength(0...1)),
                    defaultValue: 0,
                    onDrag: tuneDrag,
                    unit: "%"
                )
            }
        }
        .padding(6)
        .background(.primary.opacity(0.04), in: .rect(cornerRadius: 6))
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

    private var tuneDrag: (Bool) -> Void {
        ownDrag.tracking { dragging in
            if dragging {
                if baseColours == nil { captureBase() }
                state.beginEditDrag()
            } else {
                state.endEditDrag(actionName: "Tune Gradient")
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
