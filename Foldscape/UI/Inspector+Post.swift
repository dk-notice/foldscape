import SwiftUI

/// The post stack: what happens to the light on its way to the screen. Part of the scene, so
/// every change is undoable (through `AppState.set`), but it never restarts the picture:
/// the samples already gathered are shown again with the new settings.
///
/// Six sections on number tiles (step 72-2), the color work first: Tone, Grade, Tone Curve,
/// then Bloom, Optics and Grain. All six are on the Post track; each Reset puts back what its
/// own section shows.
extension Inspector {
    @ViewBuilder var postSections: some View {
        toneSection
        gradeSection
        toneCurveSection
        bloomSection
        opticsSection
        grainSection
    }

    private var toneSection: some View {
        InspectorSection(title: "Tone", isExpanded: $showsPost, reset: {
            state.change(\.post, actionName: "Reset Tone") {
                $0.exposure = Self.defaultScene.post.exposure
                $0.toneMap = Self.defaultScene.post.toneMap
            }
        }, status: InspectorStatus.tone(state.scene.post), marks: ["post.exposure", "post.toneMap"]) {
            ScrubFieldRow(marks: ["post.exposure", "post.toneMap"]) {
                scrubField("Exposure", \.post.exposure, range: Post.exposureRange, bar: .exposure, unit: " EV",
                           help: "Brightens or darkens the whole picture, like a camera's exposure. +1 lets in twice the light.")
                    .marked("post.exposure")
                menuTile("Tone map", title: state.scene.post.toneMap.name, current: state.scene.post.toneMap.name,
                         help: "How very bright light is brought into the screen's range, as a film stock would. Each gives highlights and colors its own character.",
                         items: Post.ToneMap.allCases.map { toneMap in
                             .option(ControlOption(title: toneMap.name) {
                                 FileMenu.afterEditing {
                                     state.set(\.post.toneMap, to: toneMap, actionName: "Change Tone Map")
                                 }
                             })
                         })
                    .marked("post.toneMap")
                if !state.filtersInspector {
                    tileButton("Meter", help: "Sets Exposure so the bright end of the picture lands just under white. Press it again after moving a light. Also View → Meter Exposure.") {
                        state.meterExposure()
                    }
                }
            }
        }
    }

    private var bloomSection: some View {
        let post = state.scene.post
        return InspectorSection(title: "Bloom", isExpanded: $showsPostBloom, reset: {
            state.change(\.post, actionName: "Reset Bloom") {
                $0.bloom = Self.defaultScene.post.bloom
                $0.bloomThreshold = Self.defaultScene.post.bloomThreshold
                $0.bloomRadius = Self.defaultScene.post.bloomRadius
            }
        }, status: InspectorStatus.bloom(post),
                                marks: ["post.bloom", "post.bloomThreshold", "post.bloomRadius"]) {
            ScrubFieldRow(marks: ["post.bloom", "post.bloomThreshold", "post.bloomRadius"]) {
                scrubField("Bloom", \.post.bloom, range: Post.bloomRange, bar: .bloom,
                           help: "Soft optical halo around bright emissive cavities and specular glints, added in linear light without restarting samples. 0: off.")
                    .marked("post.bloom")
                // In place whatever Bloom is, so its tile keeps its width while it is scrubbed
                // up from 0 (as Halo size beside Halo).
                scrubField("Threshold", \.post.bloomThreshold, range: Post.bloomThresholdRange, bar: .bloomThreshold,
                           owner: "Bloom",
                           help: "Linear brightness above which highlights start to bloom. Higher values isolate only the hottest glints and embers. Grayed out while Bloom is 0.")
                    .disabled(post.bloom <= 0 && dimsInertControls)
                    .marked("post.bloomThreshold")
                scrubField("Radius", \.post.bloomRadius, range: Post.bloomRadiusRange, bar: .bloomRadius,
                           owner: "Bloom",
                           help: "How far the bloom halo spreads across the picture: 0 for a tight core, 1 for a wide soft veil. Grayed out while Bloom is 0.")
                    .disabled(post.bloom <= 0 && dimsInertControls)
                    .marked("post.bloomRadius")
            }
        }
    }

    /// What a lens does to the finished picture. They are here and not in Camera's Lens section
    /// because the present pass works them out from the kept samples: on Post, nothing restarts
    /// the picture (`docs/features/lens-and-post.md`, Decisions). Lens links here.
    private var opticsSection: some View {
        InspectorSection(title: "Optics", isExpanded: $showsPostOptics, reset: {
            state.change(\.post, actionName: "Reset Optics") {
                $0.lensDistortion = Self.defaultScene.post.lensDistortion
                $0.vignette = Self.defaultScene.post.vignette
                $0.chromaticAberration = Self.defaultScene.post.chromaticAberration
                $0.depthAberration = Self.defaultScene.post.depthAberration
            }
        }, status: InspectorStatus.optics(state.scene.post),
                         marks: ["post.lensDistortion", "post.vignette", "post.chromaticAberration",
                                 "post.depthAberration"]) {
            ScrubFieldRow(marks: ["post.lensDistortion", "post.vignette"]) {
                scrubField("Lens distortion", \.post.lensDistortion, range: Post.lensDistortionRange,
                           bar: .lensDistortion,
                           help: "Curves straight edges like a wide-angle lens (positive: barrel) or telephoto (negative: pincushion). 0: off.")
                    .marked("post.lensDistortion")
                scrubField("Vignette", \.post.vignette, range: Post.vignetteRange, bar: .vignette,
                           help: "Darkens the corners, as an old lens does, drawing the eye to the middle. 0: off.")
                    .marked("post.vignette")
            }
            // Chromatic aberration is how much bigger red's image is than green's (the
            // reference shader's is 0.15 %; 1 % already fringes the corners by ~15 pixels on a
            // Retina window).
            ScrubFieldRow(marks: ["post.chromaticAberration", "post.depthAberration"]) {
                percentField("Chromatic aberration", \.post.chromaticAberration,
                             range: Post.chromaticAberrationRange, bar: .chromaticAberration,
                             help: "Spectral color fringes toward the edges of the picture, as a simple lens makes. 0: off.")
                    .marked("post.chromaticAberration")
                percentField("Depth aberration", \.post.depthAberration, range: Post.depthAberrationRange,
                             bar: .depthAberration,
                             help: "Adds prismatic color fringing to out-of-focus foreground and background while keeping the focus plane crisp. 0: off.")
                    .marked("post.depthAberration")
            }
        }
    }

    private var grainSection: some View {
        InspectorSection(title: "Grain", isExpanded: $showsPostGrain, reset: {
            state.set(\.post.grain, to: Self.defaultScene.post.grain, actionName: "Reset Grain")
        }, status: InspectorStatus.grain(state.scene.post), marks: ["post.grain"]) {
            // Peak-to-peak in screen brightness (the reference shader's is 2 %).
            ScrubFieldRow(marks: ["post.grain"]) {
                percentField("Grain", \.post.grain, range: Post.grainRange, bar: .grain,
                             help: "Film grain: fine noise over the picture. A little makes it look photographic. 0: off.")
                    .marked("post.grain")
                // Half the panel, as a tile beside another is: a lone full-width tile would
                // scrub the same range over twice the distance on screen for no gain.
                Color.clear.frame(maxWidth: .infinity, maxHeight: 0)
            }
        }
    }

    /// One post number stored as a fraction and shown as a percentage, as a tile: clamped to
    /// `range` (a fraction), scrubbed over `bar` (in percent).
    private func percentField(_ label: String, _ keyPath: WritableKeyPath<SceneModel, Double>,
                              range: ClosedRange<Double>, bar: SliderTravel, help: String) -> ScrubField {
        let actionName = "Change \(label)"
        let fraction = sceneValue(keyPath, actionName: actionName) { $0.clamped(to: range) }
        let defaultFraction = Self.defaultScene[keyPath: keyPath]
        return ScrubField(label: label,
                          value: Binding(get: { fraction.wrappedValue * 100 }, set: { fraction.wrappedValue = $0 / 100 }),
                          travel: bar, help: help, defaultValue: defaultFraction * 100,
                          onReset: { state.set(keyPath, to: defaultFraction, actionName: "Reset \(label)") },
                          onDrag: drag(actionName), unit: "%")
    }
}

// MARK: Grade

/// The channel switch above the lift / gamma / gain tiles.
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
    /// Three tiles for whichever channel the switch picks; "All" applies to every channel
    /// and each colour's own settings go on top (see `Grade`).
    private var gradeSection: some View {
        InspectorSection(title: "Grade", isExpanded: $showsPostGrade, reset: {
            state.set(\.post.grade, to: Grade(), actionName: "Reset Grade")
        }, status: InspectorStatus.grade(state.scene.post), marks: ["post.grade"]) {
            ScrubFieldRow(marks: ["post.grade"]) {
                // The tiles below are the picked channel's: a half-typed number goes to its own first.
                controlTile("Channel", help: "Which colors the three tiles below change: All, or only red, green or blue. Warm highlights over cool shadows is a classic look.") {
                    // "R G B" rather than the names, so the switch fits a 280-point panel.
                    ControlPicker("Grade", selection: Binding(get: { gradeChannel },
                                                         set: { channel in FileMenu.afterEditing { gradeChannel = channel } }),
                                  GradeChannel.allCases, title: { $0 == .all ? "All" : String($0.rawValue.prefix(1)) })
                    .pickerStyle(.segmented)
                }
                // Marked for every channel: the tiles below show only the one picked.
                .marked("post.grade")
            }
            let grade: WritableKeyPath<SceneModel, Grade> = \.post.grade
            let channel = grade.appending(path: gradeChannel.keyPath)
            let name = gradeChannel == .all ? "" : " \(gradeChannel.rawValue)"
            let file = gradeChannel.rawValue.lowercased()  // the channel's key in the saved grade
            // The row's marks are its tiles': marked for every channel, it stayed under Only
            // Animated with no tiles while another channel's numbers changed in the clip.
            ScrubFieldRow(marks: ["post.grade.\(file).lift", "post.grade.\(file).gamma", "post.grade.\(file).gain"]) {
                scrubField("Lift\(name)", channel.appending(path: \.lift), range: Grade.Channel.liftRange, bar: .gradeLift,
                           help: "Raises the shadows above 0, sinks them below. On one channel it tints the shadows.")
                    .marked("post.grade.\(file).lift")
                scrubField("Gamma\(name)", channel.appending(path: \.gamma), range: Grade.Channel.gammaRange,
                           bar: .gradeGamma,
                           help: "Brightens the middle tones above 1, darkens them below. On one channel it tints the middle tones.")
                    .marked("post.grade.\(file).gamma")
                scrubField("Gain\(name)", channel.appending(path: \.gain), range: Grade.Channel.gainRange, bar: .gradeGain,
                           help: "Brightens the picture above 1, mostly its highlights, and darkens it below. On one channel it tints the highlights.")
                    .marked("post.grade.\(file).gain")
            }
        }
    }

    /// The 5-point curve: the channel switch, the graph, then a tile for each point. Closed at
    /// first; its heading says Active while any channel's curve bends.
    private var toneCurveSection: some View {
        InspectorSection(title: "Tone Curve", isExpanded: $showsPostCurve, reset: {
            state.set(\.post.curve, to: ToneCurveSpline(), actionName: "Reset Tone Curve")
        }, status: InspectorStatus.toneCurve(state.scene.post), marks: ["post.curve"]) {
            let curvePath: WritableKeyPath<SceneModel, ToneCurveSpline> = \.post.curve
            let channelPath = curvePath.appending(path: curveChannel.curveKeyPath)
            let name = curveChannel == .all ? "" : " \(curveChannel.rawValue)"
            let file = curveChannel.rawValue.lowercased()
            ScrubFieldRow(marks: ["post.curve"]) {
                controlTile("Channel", help: "Which channel the 5-point tone curve shapes: All (luminance), or only red, green or blue.") {
                    // "R G B" rather than the names, so the switch fits a 280-point panel.
                    ControlPicker("Curve", selection: Binding(get: { curveChannel },
                                                         set: { channel in FileMenu.afterEditing { curveChannel = channel } }),
                                  GradeChannel.allCases, title: { $0 == .all ? "All" : String($0.rawValue.prefix(1)) })
                    .pickerStyle(.segmented)
                }
                .marked("post.curve")
            }
            // Under Only Animated too: the section shows there only while a curve is keyed.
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
            // The rows' marks are their tiles', as Grade's.
            ScrubFieldRow(marks: ["post.curve.\(file).blacks", "post.curve.\(file).shadows", "post.curve.\(file).midtones"]) {
                curvePoint("Blacks\(name)", channelPath.appending(path: \.blacks),
                           help: "Output level for the darkest blacks (input 0.0). Raising lifts blacks into soft matte shadows.")
                    .marked("post.curve.\(file).blacks")
                curvePoint("Shadows\(name)", channelPath.appending(path: \.shadows),
                           help: "Output level for lower shadows (input 0.25). Pulling down deepens shadow contrast.")
                    .marked("post.curve.\(file).shadows")
                curvePoint("Midtones\(name)", channelPath.appending(path: \.midtones),
                           help: "Output level for midtones (input 0.50). Shifts overall brightness smoothly without clipping ends.")
                    .marked("post.curve.\(file).midtones")
            }
            ScrubFieldRow(marks: ["post.curve.\(file).highlights", "post.curve.\(file).whites"]) {
                curvePoint("Highlights\(name)", channelPath.appending(path: \.highlights),
                           help: "Output level for upper highlights (input 0.75). Shapes highlight punch or gentle roll-off.")
                    .marked("post.curve.\(file).highlights")
                curvePoint("Whites\(name)", channelPath.appending(path: \.whites),
                           help: "Output level for peak whites (input 1.0). Pulling down softly compresses bright peaks.")
                    .marked("post.curve.\(file).whites")
            }
        }
    }

    private func curvePoint(_ label: String, _ keyPath: WritableKeyPath<SceneModel, Double>,
                            help: String) -> ScrubField {
        scrubField(label, keyPath, range: ToneCurveSpline.Channel.range, bar: .curvePoint, help: help)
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
