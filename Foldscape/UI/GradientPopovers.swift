import SwiftUI

/// Stay-open browser for the curated 3D-native `GradientSet` palettes grouped by mood, with live
/// Oklab mini ramps, glow/metallic indicators, a 1-click Harmonize random palette generator, and
/// a From Photo… picker. Clicking a palette applies it immediately while keeping the popover open
/// so you can audition looks on the live fractal.
struct PaletteBrowserPopover: View {
    let onApplySet: (GradientSet) -> Void
    let onHarmonize: () -> Void
    let onFromPhoto: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text("Palettes").font(.headline)
                Spacer(minLength: 0)
                Button {
                    FileMenu.afterEditing { onHarmonize() }
                } label: {
                    Label("Harmonize", systemImage: "sparkles")
                }
                .controlSize(.small)
                .help("Generate a new 3D-safe harmonious Oklab palette.")

                Button {
                    FileMenu.afterEditing { onFromPhoto() }
                } label: {
                    Label("From Photo…", systemImage: "photo")
                }
                .controlSize(.small)
                .help("Pick an image file to extract an Oklab-balanced 3D palette.")
            }

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(GradientSet.Mood.allCases, id: \.self) { mood in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(mood.name)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            ForEach(GradientSet.sets(in: mood), id: \.name) { set in
                                paletteRow(set)
                            }
                        }
                    }
                }
                .padding(.trailing, 4)
            }
            .frame(maxHeight: 380)
        }
        .padding(12)
        .frame(width: 290)
    }

    private func paletteRow(_ set: GradientSet) -> some View {
        Button {
            FileMenu.afterEditing { onApplySet(set) }
        } label: {
            HStack(spacing: 8) {
                GradientStrip(colours: set.colours, height: 14, slices: 48)
                    .frame(width: 82)
                Text(set.name)
                    .font(.callout)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if set.hasEmission {
                    Image(systemName: "sun.max.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .help("Includes emissive stops that cast path-traced light.")
                }
                if set.hasMetallicVeins {
                    Image(systemName: "sparkle")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .help("Includes metallic or glossy vein stops (enables Roughness and Metal per color).")
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(RoundedRectangle(cornerRadius: 5).fill(.quaternary.opacity(0.45)))
        .accessibilityLabel(set.name)
    }
}

/// Compact popover for nudging all active gradient stops together in Oklab LCH (Hue, Saturation,
/// Lightness). Previews live on the fractal while dragging; each drag is one undo step.
struct GradientTunePopover: View {
    let state: AppState

    @State private var baseColours: [SIMD3<Double>]?
    @State private var baseCount: Int = Material.gradientColourCount
    @State private var lastWrittenColours: [SIMD3<Double>]?
    @State private var tune = GradientTune()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Tune Gradient").font(.headline)
                Spacer(minLength: 0)
                Button("Reset") {
                    FileMenu.afterEditing {
                        guard let baseColours, !tune.isIdentity else { return }
                        tune = GradientTune()
                        var material = state.scene.material.clamped()
                        material.gradientColours = baseColours
                        lastWrittenColours = baseColours
                        state.set(\.material, to: material, actionName: "Reset Gradient Tune")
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
                    set: { tune.hueDegrees = $0.clamped(to: -180...180); applyTune() }
                ),
                range: -180...180,
                unit: "°",
                help: "Rotates every active gradient color's hue in Oklab while keeping perceived lightness steady."
            )
            tuneRow(
                label: "Saturation",
                value: Binding(
                    get: { tune.chromaScale * 100 },
                    set: { tune.chromaScale = $0.clamped(to: -100...100) / 100; applyTune() }
                ),
                range: -100...100,
                unit: "%",
                help: "Scales chroma across all active gradient colors. -100% is neutral grey; positive values enrich hues."
            )
            tuneRow(
                label: "Lightness",
                value: Binding(
                    get: { tune.lightnessOffset * 100 },
                    set: { tune.lightnessOffset = $0.clamped(to: -40...40) / 100; applyTune() }
                ),
                range: -40...40,
                unit: "%",
                help: "Shifts Oklab lightness up or down across all active gradient colors."
            )
        }
        .padding(12)
        .frame(width: 260)
        .onAppear { captureBase() }
        .onDisappear {
            state.endEditDrag(actionName: "Tune Gradient")
        }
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
            onDrag: { dragging in
                if dragging {
                    if baseColours == nil { captureBase() }
                    state.beginEditDrag()
                } else {
                    state.endEditDrag(actionName: "Tune Gradient")
                }
            }
        )
    }

    private func applyTune() {
        var material = state.scene.material.clamped()
        if let baseColours {
            material.gradientColours = baseColours
        }
        let tuned = material.tuningGradient(tune)
        lastWrittenColours = tuned.gradientColours
        state.set(\.material, to: tuned, actionName: "Tune Gradient")
    }
}
