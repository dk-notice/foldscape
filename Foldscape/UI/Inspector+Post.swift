import SwiftUI

/// The post stack: what happens to the light on its way to the screen. Part of the scene, so
/// every change is undoable (through `AppState.set`), but it never restarts the picture:
/// the samples already gathered are shown again with the new settings.
extension Inspector {
    var postSection: some View {
        InspectorSection(title: "Post", isExpanded: $showsPost, reset: resetPost) {
            postRow("Exposure", \.post.exposure, range: Post.exposureRange, slider: -4...4, unit: "EV")
            LabeledContent("Tone map") {
                Picker("Tone map", selection: sceneValue(\.post.toneMap, actionName: "Change Tone Map")) {
                    ForEach(Post.ToneMap.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
            postRow("Vignette", \.post.vignette, range: Post.vignetteRange, slider: 0...2)
            // Percentages: grain is peak-to-peak in screen brightness (the reference shader's is
            // 2 %); chromatic aberration is how much bigger red's image is than green's (0.15 %;
            // 1 % already fringes the corners by ~15 pixels on a Retina window).
            postRow("Grain", \.post.grain, range: Post.grainRange, slider: 0...10, percent: true, unit: "%")
            postRow("Chromatic aberration", \.post.chromaticAberration, range: Post.chromaticAberrationRange,
                    slider: 0...0.5, percent: true, unit: "%")
            gradeRows
        }
    }

    /// Every post setting back to its default but the glow: it has its own section and Reset.
    private func resetPost() {
        var post = Post()
        post.glow = state.scene.post.glow
        state.set(\.post, to: post, actionName: "Reset Post")
    }

    /// One post number: like `numberRow`, with up to 2 decimals.
    func postRow(_ label: String, _ keyPath: WritableKeyPath<SceneModel, Double>,
                 range: ClosedRange<Double>, slider: ClosedRange<Double>,
                 scale: SliderRow.Scale = .linear, percent: Bool = false, unit: String = "") -> some View {
        numberRow(label, keyPath, range: range, slider: slider, scale: scale, percent: percent, unit: unit,
                  format: .number.precision(.fractionLength(0...2)))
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
        let grade: WritableKeyPath<SceneModel, Grade> = \.post.grade
        let channel = grade.appending(path: gradeChannel.keyPath)
        let name = gradeChannel == .all ? "" : " \(gradeChannel.rawValue)"
        postRow("Lift\(name)", channel.appending(path: \.lift), range: Grade.Channel.liftRange, slider: -0.2...0.2)
        postRow("Gamma\(name)", channel.appending(path: \.gamma), range: Grade.Channel.gammaRange,
                slider: 0.5...2, scale: .logarithmic)
        postRow("Gain\(name)", channel.appending(path: \.gain), range: Grade.Channel.gainRange, slider: 0.5...1.5)
    }
}
