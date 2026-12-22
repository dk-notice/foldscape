import SwiftUI

/// The post stack: what happens to the light on its way to the screen. Part of the scene, so
/// every change is undoable (through `AppState.set`), but it never restarts the picture:
/// the samples already gathered are shown again with the new settings.
extension Inspector {
    var postSection: some View {
        InspectorSection(title: "Post", isExpanded: $showsPost, reset: resetPost,
                         status: InspectorStatus.post(state.scene.post),
                         marks: ["post.exposure", "post.toneMap", "post.vignette", "post.grain",
                                 "post.chromaticAberration", "post.grade"]) {
            postRow("Exposure", \.post.exposure, range: Post.exposureRange, bar: .exposure, unit: "EV",
                    help: "Brightens or darkens the whole picture, like a camera's exposure. +1 lets in twice the light.")
                .marked("post.exposure")
            row("Tone map", help: "How very bright light is brought into the screen's range, as a film stock would. Each gives highlights and colors its own character.") {
                Picker("Tone map", selection: sceneValue(\.post.toneMap, actionName: "Change Tone Map")) {
                    ForEach(Post.ToneMap.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
            .marked("post.toneMap")
            postRow("Vignette", \.post.vignette, range: Post.vignetteRange, bar: .vignette,
                    help: "Darkens the corners, as an old lens does, drawing the eye to the middle. 0: off.")
                .marked("post.vignette")
            // Percentages: grain is peak-to-peak in screen brightness (the reference shader's is
            // 2 %); chromatic aberration is how much bigger red's image is than green's (0.15 %;
            // 1 % already fringes the corners by ~15 pixels on a Retina window).
            postRow("Grain", \.post.grain, range: Post.grainRange, bar: .grain, percent: true, unit: "%",
                    help: "Film grain: fine noise over the picture. A little makes it look photographic. 0: off.")
                .marked("post.grain")
            postRow("Chromatic aberration", \.post.chromaticAberration, range: Post.chromaticAberrationRange,
                    bar: .chromaticAberration, percent: true, unit: "%",
                    help: "Colored fringes toward the edges of the picture, as a simple lens makes. 0: off.")
                .marked("post.chromaticAberration")
            gradeRows
        }
    }

    /// Every post setting back to its default but the glow: it has its own section and Reset.
    private func resetPost() {
        state.change(\.post, actionName: "Reset Post") {
            let glow = $0.glow
            $0 = Post()
            $0.glow = glow
        }
    }

    /// One post number: like `numberRow`, with up to 2 decimals.
    func postRow(_ label: String, _ keyPath: WritableKeyPath<SceneModel, Double>,
                 range: ClosedRange<Double>, bar: SliderTravel, percent: Bool = false, unit: String = "",
                 help: String) -> some View {
        numberRow(label, keyPath, range: range, bar: bar, percent: percent, unit: unit,
                  format: .number.precision(.fractionLength(0...2)), help: help)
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
        row("Grade", help: "Which colors the three rows below change: All, or only red, green or blue. Warm highlights over cool shadows is a classic look.") {
            // The boxes below are the picked channel's: a half-typed number goes to its own first.
            Picker("Grade", selection: Binding(get: { gradeChannel },
                                               set: { channel in FileMenu.afterEditing { gradeChannel = channel } })) {
                // "R G B" rather than the names, so the switch fits a 320-point panel.
                ForEach(GradeChannel.allCases, id: \.self) { Text($0 == .all ? "All" : String($0.rawValue.prefix(1))).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)
        }
        // Marked for every channel: the rows below show only the one picked.
        .marked("post.grade")
        let grade: WritableKeyPath<SceneModel, Grade> = \.post.grade
        let channel = grade.appending(path: gradeChannel.keyPath)
        let name = gradeChannel == .all ? "" : " \(gradeChannel.rawValue)"
        let file = gradeChannel.rawValue.lowercased()  // the channel's key in the saved grade
        postRow("Lift\(name)", channel.appending(path: \.lift), range: Grade.Channel.liftRange, bar: .gradeLift,
                help: "Raises the shadows above 0, sinks them below. On one channel it tints the shadows.")
            .marked("post.grade.\(file).lift")
        postRow("Gamma\(name)", channel.appending(path: \.gamma), range: Grade.Channel.gammaRange,
                bar: .gradeGamma,
                help: "Brightens the middle tones above 1, darkens them below. On one channel it tints the middle tones.")
            .marked("post.grade.\(file).gamma")
        postRow("Gain\(name)", channel.appending(path: \.gain), range: Grade.Channel.gainRange, bar: .gradeGain,
                help: "Brightens the picture above 1, mostly its highlights, and darkens it below. On one channel it tints the highlights.")
            .marked("post.grade.\(file).gain")
    }
}
