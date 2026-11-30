import SwiftUI

/// The post stack: what happens to the light on its way to the screen. Part of the scene, so
/// every change is undoable (through `AppState.setPost`), but it never restarts the picture:
/// the samples already gathered are shown again with the new settings.
extension Inspector {
    var postSection: some View {
        InspectorSection(title: "Post", isExpanded: $showsPost, reset: { state.setPost(Post(), actionName: "Reset Post") }) {
            postRow("Exposure", get: { $0.exposure }, set: { $0.exposure = $1 },
                    range: Post.exposureRange, slider: -4...4, unit: "EV")
            LabeledContent("Tone map") {
                Picker("Tone map", selection: Binding(get: { state.scene.post.toneMap },
                                                      set: { toneMap in
                                                          var post = state.scene.post
                                                          post.toneMap = toneMap
                                                          state.setPost(post, actionName: "Change Tone Map")
                                                      })) {
                    ForEach(Post.ToneMap.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
            postRow("Vignette", get: { $0.vignette }, set: { $0.vignette = $1 },
                    range: Post.vignetteRange, slider: 0...2)
            // Percentages: grain is peak-to-peak in screen brightness (the reference shader's is
            // 2 %); chromatic aberration is how much bigger red's image is than green's (0.15 %;
            // 1 % already fringes the corners by ~15 pixels on a Retina window).
            postRow("Grain", get: { $0.grain * 100 }, set: { $0.grain = $1 / 100 },
                    range: Post.grainRange.lowerBound * 100...Post.grainRange.upperBound * 100,
                    slider: 0...10, unit: "%")
            postRow("Chromatic aberration", get: { $0.chromaticAberration * 100 },
                    set: { $0.chromaticAberration = $1 / 100 },
                    range: Post.chromaticAberrationRange.lowerBound * 100...Post.chromaticAberrationRange.upperBound * 100,
                    slider: 0...0.5, unit: "%")
            gradeRows
        }
    }

    /// One post number, clamped to `range`, written through `setPost` so it can be undone.
    func postRow(_ label: String, get: @escaping (Post) -> Double,
                 set: @escaping (inout Post, Double) -> Void,
                 range: ClosedRange<Double>, slider: ClosedRange<Double>,
                 scale: SliderRow.Scale = .linear, unit: String = "",
                 format: FloatingPointFormatStyle<Double> = .number.precision(.fractionLength(0...2))) -> some View {
        let actionName = "Change \(label)"
        return SliderRow(
            label: label,
            value: Binding(get: { get(state.scene.post) },
                           set: { newValue in
                               var post = state.scene.post
                               set(&post, newValue.clamped(to: range))
                               state.setPost(post, actionName: actionName)
                           }),
            sliderRange: slider,
            scale: scale,
            format: format,
            unit: unit,
            onDrag: drag(actionName))
    }
}

// MARK: Grade

/// The channel switch above the lift / gamma / gain sliders.
enum GradeChannel: String, CaseIterable {
    case all = "All", red = "Red", green = "Green", blue = "Blue"

    var keyPath: WritableKeyPath<Grade, Grade.Channel> {
        switch self {
        case .all: \.all
        case .red: \.red
        case .green: \.green
        case .blue: \.blue
        }
    }
}

extension Inspector {
    /// Three sliders for whichever channel the switch picks; "All" applies to every channel
    /// and each colour's own settings go on top (see `Grade`).
    @ViewBuilder var gradeRows: some View {
        LabeledContent("Grade") {
            Picker("Grade", selection: $gradeChannel) {
                // "R G B" rather than the names, so the switch fits a 320-point panel.
                ForEach(GradeChannel.allCases, id: \.self) { Text($0 == .all ? "All" : String($0.rawValue.prefix(1))).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)
        }
        let grade: WritableKeyPath<Post, Grade> = \.grade
        let channel = grade.appending(path: gradeChannel.keyPath)
        let name = gradeChannel == .all ? "" : " \(gradeChannel.rawValue)"
        postRow("Lift\(name)", get: { $0[keyPath: channel].lift }, set: { $0[keyPath: channel].lift = $1 },
                range: Grade.Channel.liftRange, slider: -0.2...0.2)
        postRow("Gamma\(name)", get: { $0[keyPath: channel].gamma }, set: { $0[keyPath: channel].gamma = $1 },
                range: Grade.Channel.gammaRange, slider: 0.5...2, scale: .logarithmic)
        postRow("Gain\(name)", get: { $0[keyPath: channel].gain }, set: { $0[keyPath: channel].gain = $1 },
                range: Grade.Channel.gainRange, slider: 0.5...1.5)
    }
}

extension Post.ToneMap {
    var name: String {
        switch self {
        case .aces: "ACES"
        case .agx: "AgX"
        case .filmic: "Filmic"
        case .reinhard: "Reinhard"
        case .none: "None (clip)"
        }
    }
}
