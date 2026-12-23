import SwiftUI

/// The post stack: what happens to the light on its way to the screen. Part of the scene, so
/// every change is undoable (through `AppState.set`), but it never restarts the picture:
/// the samples already gathered are shown again with the new settings.
extension Inspector {
    var postSection: some View {
        InspectorSection(title: "Post", isExpanded: $showsPost, reset: resetPost,
                         status: InspectorStatus.post(state.scene.post),
                         marks: ["post.exposure", "post.toneMap", "post.bloom", "post.bloomThreshold", "post.bloomRadius",
                                 "post.vignette", "post.grain", "post.chromaticAberration", "post.depthAberration",
                                 "post.lensDistortion", "post.grade", "post.curve"]) {
            postRow("Exposure", \.post.exposure, range: Post.exposureRange, bar: .exposure, unit: "EV",
                    help: "Brightens or darkens the whole picture, like a camera's exposure. +1 lets in twice the light.")
                .marked("post.exposure")
            row("Tone map", help: "How very bright light is brought into the screen's range, as a film stock would. Each gives highlights and colors its own character.") {
                ControlPicker("Tone map", selection: sceneValue(\.post.toneMap, actionName: "Change Tone Map"),
                              Post.ToneMap.allCases, title: \.name)
                .labelsHidden()
                .fixedSize()
            }
            .marked("post.toneMap")
            postRow("Bloom", \.post.bloom, range: Post.bloomRange, bar: .bloom,
                    help: "Soft optical halo around bright emissive cavities and specular glints, added in linear light without restarting samples. 0: off.")
                .marked("post.bloom")
            if state.scene.post.bloom > 0 || state.filtersInspector {
                postRow("Threshold", \.post.bloomThreshold, range: Post.bloomThresholdRange, bar: .bloomThreshold,
                        help: "Linear brightness above which highlights start to bloom. Higher values isolate only the hottest glints and embers.")
                    .marked("post.bloomThreshold")
                postRow("Radius", \.post.bloomRadius, range: Post.bloomRadiusRange, bar: .bloomRadius,
                        help: "How far the bloom halo spreads across the picture: 0 for a tight core, 1 for a wide soft veil.")
                    .marked("post.bloomRadius")
            }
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
                    help: "Spectral color fringes toward the edges of the picture, as a simple lens makes. 0: off.")
                .marked("post.chromaticAberration")
            postRow("Depth aberration", \.post.depthAberration, range: Post.depthAberrationRange,
                    bar: .depthAberration, percent: true, unit: "%",
                    help: "Adds prismatic color fringing to out-of-focus foreground and background while keeping the focus plane crisp. 0: off.")
                .marked("post.depthAberration")
            postRow("Lens distortion", \.post.lensDistortion, range: Post.lensDistortionRange,
                    bar: .lensDistortion,
                    help: "Curves straight edges like a wide-angle lens (positive: barrel) or telephoto (negative: pincushion). 0: off.")
                .marked("post.lensDistortion")
            gradeRows
            curveRows
        }
    }

    /// Every post setting back to its default.
    private func resetPost() {
        state.set(\.post, to: Post(), actionName: "Reset Post")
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
            // "R G B" rather than the names, so the switch fits a 320-point panel.
            ControlPicker("Grade", selection: Binding(get: { gradeChannel },
                                                      set: { channel in FileMenu.afterEditing { gradeChannel = channel } }),
                          GradeChannel.allCases, title: { $0 == .all ? "All" : String($0.rawValue.prefix(1)) })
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

    @ViewBuilder var curveRows: some View {
        InspectorDisclosure(title: "Tone Curve",
                            summary: state.scene.post.curve.isIdentity ? nil : "Active",
                            animatedPaths: ["post.curve"],
                            isExpanded: $showsPostCurve,
                            help: "5-point monotone cubic tone curve for luminance and individual RGB channels.") {
            let curvePath: WritableKeyPath<SceneModel, ToneCurveSpline> = \.post.curve
            let channelPath = curvePath.appending(path: curveChannel.curveKeyPath)
            let name = curveChannel == .all ? "" : " \(curveChannel.rawValue)"
            let file = curveChannel.rawValue.lowercased()
            row("Curve", help: "Which channel the 5-point tone curve shapes: All (luminance), or only red, green or blue.") {
                HStack(spacing: 6) {
                    ControlPicker("Curve", selection: Binding(get: { curveChannel },
                                                              set: { channel in FileMenu.afterEditing { curveChannel = channel } }),
                                  GradeChannel.allCases, title: { $0 == .all ? "All" : String($0.rawValue.prefix(1)) })
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .controlSize(.small)
                    if !state.scene.post.curve.isIdentity {
                        ControlButton("Reset Curve", action: {
                            FileMenu.afterEditing {
                                state.set(\.post.curve, to: ToneCurveSpline(), actionName: "Reset Tone Curve")
                            }
                        }) {
                            Text("Reset")
                        }
                        .controlSize(.small)
                    }
                }
            }
            .marked("post.curve")
            ToneCurveGraph(
                channel: state.scene[keyPath: channelPath],
                tint: curveChannel.curveTint,
                onPointChange: { pointPath, value in
                    state.set(channelPath.appending(path: pointPath), to: value, actionName: "Edit Tone Curve")
                },
                onReset: {
                    state.set(channelPath, to: ToneCurveSpline.Channel(), actionName: "Reset Tone Curve")
                },
                onDrag: drag("Edit Tone Curve")
            )
            .help("Drag any of the five control points vertically to shape tones; double-click to reset this channel.")
            postRow("Blacks\(name)", channelPath.appending(path: \.blacks), range: ToneCurveSpline.Channel.range,
                    bar: .curvePoint,
                    help: "Output level for the darkest blacks (input 0.0). Raising lifts blacks into soft matte shadows.")
                .marked("post.curve.\(file).blacks")
            postRow("Shadows\(name)", channelPath.appending(path: \.shadows), range: ToneCurveSpline.Channel.range,
                    bar: .curvePoint,
                    help: "Output level for lower shadows (input 0.25). Pulling down deepens shadow contrast.")
                .marked("post.curve.\(file).shadows")
            postRow("Midtones\(name)", channelPath.appending(path: \.midtones), range: ToneCurveSpline.Channel.range,
                    bar: .curvePoint,
                    help: "Output level for midtones (input 0.50). Shifts overall brightness smoothly without clipping ends.")
                .marked("post.curve.\(file).midtones")
            postRow("Highlights\(name)", channelPath.appending(path: \.highlights), range: ToneCurveSpline.Channel.range,
                    bar: .curvePoint,
                    help: "Output level for upper highlights (input 0.75). Shapes highlight punch or gentle roll-off.")
                .marked("post.curve.\(file).highlights")
            postRow("Whites\(name)", channelPath.appending(path: \.whites), range: ToneCurveSpline.Channel.range,
                    bar: .curvePoint,
                    help: "Output level for peak whites (input 1.0). Pulling down softly compresses bright peaks.")
                .marked("post.curve.\(file).whites")
        }
    }
}

extension GradeChannel {
    var curveKeyPath: WritableKeyPath<ToneCurveSpline, ToneCurveSpline.Channel> {
        switch self {
        case .all: \.all
        case .red: \.red
        case .green: \.green
        case .blue: \.blue
        }
    }

    var curveTint: Color {
        switch self {
        case .all: .primary
        case .red: .red
        case .green: .green
        case .blue: .blue
        }
    }
}
