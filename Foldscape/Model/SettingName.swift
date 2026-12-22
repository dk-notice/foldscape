import Foundation

/// The on-screen name of every value a timeline key saves, and how to show it. A
/// value is named by its place in the saved settings, as in the scene's JSON: `camera.yaw`,
/// `material.planeColours[2]`. A list index is written `#` in the table, and `#` in the label
/// becomes the item's number, counted from 1: `lights[#].brightness` is "Light # brightness", so
/// `lights[1].brightness` shows as "Light 2 brightness".
///
/// Read by the hover list of a key (`KeyChanges.swift`); the inspector's rows are tagged with
/// the same names. The labels are the inspector's, with the section added where two tracks'
/// settings would read alike ("Fog distance", "Glow size"). The table is in inspector order, and
/// lines are listed in that order. `KeyChangesTests.everySavedValueHasAName` fails for a saved value with no name here,
/// so a new setting can't drop out of the list unnoticed.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct SettingName: Sendable {
    enum Style: Sendable {
        /// A number in the inspector's units: `percent` shows a fraction ×100, `significant`
        /// rounds to 4 significant digits (for values that span powers of ten, like a distance),
        /// otherwise to 3 decimals (2 for degrees).
        case number(unit: String = "", percent: Bool = false, significant: Bool = false)
        /// Three numbers, listed as "<label> x", "y" and "z".
        case xyz(unit: String = "")
        /// A color: a tooltip can't show one, so it says only "changed".
        case colour
        case onOff
        /// A word saved as text (an enum's raw value), shown by `name`.
        case choice(@Sendable (String) -> String)
        /// A number shown by `name`.
        case named(@Sendable (Double) -> String)
        /// The length of a list whose items can be added and removed ("Extra lights 1 → 2").
        case count
        /// Everything saved under this name is one line, "<label> changed".
        case whole
    }

    let path: String
    let label: String
    let style: Style

    init(_ path: String, _ label: String, _ style: Style = .number()) {
        self.path = path
        self.label = label
        self.style = style
    }

    static let degrees = Style.number(unit: "°")
    static let percent = Style.number(unit: "%", percent: true)
    /// Capitalized raw value: "waves" → "Waves".
    static let word = Style.choice { $0.prefix(1).uppercased() + $0.dropFirst() }

    static let all: [SettingName] = camera + placement + fractal + material + lights + sky + lens + post

    private static let camera: [SettingName] = [
        SettingName("camera.target", "Target", .xyz()),
        SettingName("camera.distance", "Distance", .number(significant: true)),
        SettingName("camera.yaw", "Yaw", degrees),
        SettingName("camera.pitch", "Pitch", degrees),
        SettingName("camera.fieldOfView", "Field of view", degrees),
    ]

    private static let placement: [SettingName] = [
        SettingName("placement.position", "Position", .xyz()),
        SettingName("placement.rotation", "Turn about", .xyz(unit: "°")),
        SettingName("placement.size", "Size", .number(significant: true)),
    ]

    private static let fractal: [SettingName] = [
        SettingName("fractal.iterations", "Iterations"),
        SettingName("fractal.scale", "Scale"),
        SettingName("fractal.centre", "Center", .xyz()),
        SettingName("fractal.foldSmoothness", "Smoothness"),
        SettingName("fractal.shape.kind", "Base shape",
                    .choice { BaseShape.Kind(rawValue: $0)?.name ?? $0 }),
        SettingName("fractal.shape.size", "Base shape size"),
        SettingName("fractal.shape.thickness", "Thickness"),
        SettingName("fractal.shape.rounding", "Rounding"),
        SettingName("fractal.shape.cutRadius", "Cut radius"),
        SettingName("fractal.shape.cutAxis", "Cut along", .choice { $0 }),
        SettingName("fractal.shapeMorph", "Shape morph", .whole),
        SettingName("fractal.cutout.kind", "Cutout",
                    .choice { Cutout.Kind(rawValue: $0)?.name ?? $0 }),
        SettingName("fractal.cutout.offset", "Cutout offset"),
        SettingName("fractal.cutout.azimuth", "Cutout azimuth", degrees),
        SettingName("fractal.cutout.elevation", "Cutout elevation", degrees),
        SettingName("fractal.cutout.radius", "Cutout radius"),
        SettingName("fractal.cutout.center", "Cutout center", .xyz()),
        SettingName("fractal.slice4D.isEnabled", "4D slice", .onOff),
        SettingName("fractal.slice4D.foldAngle", "4D unfold", degrees),
        SettingName("fractal.slice4D.sliceW", "Slice W"),
        SettingName("fractal.slice4D.centreW", "Center w"),
        SettingName("fractal.slice4D.xw", "Slice XW", degrees),
        SettingName("fractal.slice4D.yw", "Slice YW", degrees),
        SettingName("fractal.slice4D.zw", "Slice ZW", degrees),
        SettingName("fractal.planes", "Fold planes", .count),
        SettingName("fractal.planes[#].normal", "Fold plane #", .colour),
        SettingName("fractal.planes[#].offset", "Fold plane # offset"),
        SettingName("fractal.planes[#].colourSlot", "Fold plane # shows color", .named { "\(Int($0) + 1)" }),
        SettingName("fractal.foldPasses", "Fold passes"),
        SettingName("fractal.mengerFold", "Menger fold", .onOff),
        SettingName("fractal.mengerOffset", "Menger split"),
        SettingName("fractal.foldsTwice", "Mid-fold", .onOff),
        SettingName("fractal.midFoldSplit", "Split after plane"),
        SettingName("fractal.rotateBetweenFolds", "Rotate between", .xyz(unit: "°")),
        SettingName("fractal.shiftBetweenFolds", "Shift between", .xyz()),
        SettingName("fractal.schedule.isEnabled", "Hybrid schedule", .onOff),
        SettingName("fractal.schedule.startIteration", "Switch at iteration"),
        SettingName("fractal.schedule.fold", "Detail fold",
                    .choice { IterationSchedule.Fold(rawValue: $0)?.name ?? $0 }),
        SettingName("fractal.schedule.scale", "Detail scale"),
        SettingName("fractal.schedule.centre", "Detail center", .xyz()),
        SettingName("fractal.schedule.mengerFold", "Detail Menger fold", .onOff),
        SettingName("fractal.schedule.boxFold", "Detail box fold", .onOff),
        SettingName("fractal.schedule.sphereFold", "Detail sphere fold", .onOff),
        SettingName("fractal.warp.inversionEnabled", "Sphere inversion", .onOff),
        SettingName("fractal.warp.inversionRadius", "Inversion radius"),
        SettingName("fractal.warp.inversionCenter", "Inversion center", .xyz()),
        SettingName("fractal.warp.twist", "Global twist", degrees),
        SettingName("fractal.warp.bend", "Global bend", degrees),
        SettingName("fractal.warp.warpAxis", "Warp axis",
                    .choice { SpaceWarp.Axis(rawValue: $0)?.name ?? $0 }),
        SettingName("fractal.warp.repeatMode", "Spatial repeat",
                    .choice { SpaceWarp.RepeatMode(rawValue: $0)?.name ?? $0 }),
        SettingName("fractal.warp.repeatX", "Repeat X", .onOff),
        SettingName("fractal.warp.repeatY", "Repeat Y", .onOff),
        SettingName("fractal.warp.repeatZ", "Repeat Z", .onOff),
        SettingName("fractal.warp.repeatSpacing", "Repeat spacing", .xyz()),
        SettingName("fractal.warp.maxMarchDistance", "Max march distance", .number(significant: true)),
        SettingName("fractal.boxFold", "Box fold", .onOff),
        SettingName("fractal.boxFoldLimit", "Box fold limit"),
        SettingName("fractal.sphereFold", "Sphere fold", .onOff),
        SettingName("fractal.sphereInnerRadius", "Sphere inner radius"),
        SettingName("fractal.sphereOuterRadius", "Sphere outer radius"),
        SettingName("fractal.preTransform.rotation", "Pre-transform rotation about", .xyz(unit: "°")),
        SettingName("fractal.preTransform.translation", "Pre-transform shift", .xyz()),
        SettingName("fractal.postTransform.rotation", "Post-transform rotation about", .xyz(unit: "°")),
        SettingName("fractal.postTransform.translation", "Post-transform shift", .xyz()),
        SettingName("fractal.rotationStep", "Rotation step", .xyz(unit: "°")),
    ]

    private static let material: [SettingName] = [
        SettingName("material.gradientAmount", "Coloring", .named { amount in
            switch amount {
            case 0: "Planes"
            case 1: "Gradient"
            // Left part-way by Keep Mix: the share of Gradient, so two mixes tell apart.
            default: "Mixed \(Int((amount * 100).rounded()))%"
            }
        }),
        SettingName("material.planeColours[#]", "Plane # color", .colour),
        SettingName("material.planeEmissions", "Plane emissions", .whole),
        SettingName("material.foldAmount", "Fold color"),
        SettingName("material.foldDetail", "Fold detail"),
        SettingName("material.foldBlend", "Plane blend"),
        SettingName("material.dark", "Banding dark color", .colour),
        SettingName("material.light", "Banding light color", .colour),
        SettingName("material.gradientColours[#]", "Gradient color #", .colour),
        SettingName("material.gradientEmissions", "Gradient emissions", .whole),
        SettingName("material.gradientCount", "Gradient colors"),
        SettingName("material.gradientRepeat", "Gradient repeat", .number(significant: true)),
        SettingName("material.gradientOffset", "Gradient offset"),
        SettingName("material.gradientSource", "Gradient source",
                    .choice { Material.GradientSource(rawValue: $0)?.name ?? $0 }),
        SettingName("material.gradientSourceMorph", "Gradient source mix", .whole),
        SettingName("material.gradientClamp", "Clamp gradient", .onOff),
        SettingName("material.gradientMin", "Gradient min"),
        SettingName("material.gradientMax", "Gradient max"),
        SettingName("material.top", "Top color", .colour),
        SettingName("material.slopeAmount", "Slope amount"),
        SettingName("material.slopeAngle", "Slope angle", degrees),
        SettingName("material.finishPerColour", "Roughness and Metal per color", .onOff),
        SettingName("material.roughness", "Roughness"),
        SettingName("material.metal", "Metal"),
        SettingName("material.planeFinishes[#].roughness", "Plane # roughness"),
        SettingName("material.planeFinishes[#].metal", "Plane # metal"),
        SettingName("material.gradientFinishes[#].roughness", "Gradient color # roughness"),
        SettingName("material.gradientFinishes[#].metal", "Gradient color # metal"),
        SettingName("material.topFinish.roughness", "Top roughness"),
        SettingName("material.topFinish.metal", "Top metal"),
        SettingName("material.glitterSmoothing", "Glitter smoothing"),
        SettingName("material.coat", "Coat"),
        SettingName("material.coatRoughness", "Coat roughness"),
        SettingName("material.roughnessDriver.source", "Roughness driver",
                    .choice { $0 == "off" ? "Off" : (Material.GradientSource(rawValue: $0)?.name ?? $0) }),
        SettingName("material.roughnessDriver.rangeMin", "Roughness driver min"),
        SettingName("material.roughnessDriver.rangeMax", "Roughness driver max"),
        SettingName("material.roughnessDriver.low", "Roughness driver low"),
        SettingName("material.roughnessDriver.high", "Roughness driver high"),
        SettingName("material.roughnessDriver.amount", "Roughness driver fade", percent),
        SettingName("material.metalDriver.source", "Metal driver",
                    .choice { $0 == "off" ? "Off" : (Material.GradientSource(rawValue: $0)?.name ?? $0) }),
        SettingName("material.metalDriver.rangeMin", "Metal driver min"),
        SettingName("material.metalDriver.rangeMax", "Metal driver max"),
        SettingName("material.metalDriver.low", "Metal driver low"),
        SettingName("material.metalDriver.high", "Metal driver high"),
        SettingName("material.metalDriver.amount", "Metal driver fade", percent),
        SettingName("material.coatDriver.source", "Coat driver",
                    .choice { $0 == "off" ? "Off" : (Material.GradientSource(rawValue: $0)?.name ?? $0) }),
        SettingName("material.coatDriver.rangeMin", "Coat driver min"),
        SettingName("material.coatDriver.rangeMax", "Coat driver max"),
        SettingName("material.coatDriver.low", "Coat driver low"),
        SettingName("material.coatDriver.high", "Coat driver high"),
        SettingName("material.coatDriver.amount", "Coat driver fade", percent),
        SettingName("material.emissionDriver.source", "Emission driver",
                    .choice { $0 == "off" ? "Off" : (Material.GradientSource(rawValue: $0)?.name ?? $0) }),
        SettingName("material.emissionDriver.rangeMin", "Emission driver min"),
        SettingName("material.emissionDriver.rangeMax", "Emission driver max"),
        SettingName("material.emissionDriver.low", "Emission driver low"),
        SettingName("material.emissionDriver.high", "Emission driver high"),
        SettingName("material.emissionDriver.amount", "Emission driver fade", percent),
        SettingName("material.emissionDriverColour", "Emission driver color", .colour),
        SettingName("material.cutFace.isEnabled", "Cut face", .onOff),
        SettingName("material.cutFace.amount", "Cut face fade", percent),
        SettingName("material.cutFace.colour", "Cut face color", .colour),
        SettingName("material.cutFace.colourAmount", "Cut face color mix"),
        SettingName("material.cutFace.roughness", "Cut face roughness"),
        SettingName("material.cutFace.metal", "Cut face metal"),
        SettingName("material.cutFace.coat", "Cut face coat"),
        SettingName("material.cutFace.emission", "Cut face emission"),
    ]

    // The Lights track: the sun, then the extra lights. A track key saves the lighting's
    // settings by their own names, not under `lighting` (`TrackSetting.all`).
    private static let lights: [SettingName] = [
        SettingName("sunAzimuth", "Sun azimuth", degrees),
        SettingName("sunElevation", "Sun elevation", degrees),
        SettingName("sunFollowsCamera", "Sun follows camera", .onOff),
        SettingName("sunSize", "Sun size", degrees),
        SettingName("sunBrightness", "Sun brightness"),
        SettingName("sunColour", "Sun color", .colour),
        SettingName("lights", "Extra lights", .count),
        SettingName("lights[#].kind", "Light # kind", word),
        SettingName("lights[#].azimuth", "Light # azimuth", degrees),
        SettingName("lights[#].elevation", "Light # elevation", degrees),
        SettingName("lights[#].followsCamera", "Light # follows camera", .onOff),
        SettingName("lights[#].distanceAhead", "Light # distance"),
        SettingName("lights[#].size", "Light # size", degrees),
        SettingName("lights[#].beamWidth", "Light # beam width", degrees),
        SettingName("lights[#].beamEdge", "Light # soft edge"),
        SettingName("lights[#].falloff", "Light # fall-off"),
        SettingName("lights[#].brightness", "Light # brightness"),
        SettingName("lights[#].colour", "Light # color", .colour),
    ]

    private static let sky: [SettingName] = [
        SettingName("skyBrightness", "Sky brightness"),
        SettingName("skyHorizon", "Sky horizon color", .colour),
        SettingName("skyZenith", "Sky zenith color", .colour),
        SettingName("separateBackground", "Separate backdrop", .onOff),
        SettingName("backgroundBrightness", "Backdrop brightness"),
        SettingName("backgroundHorizon", "Backdrop horizon color", .colour),
        SettingName("backgroundZenith", "Backdrop zenith color", .colour),
        SettingName("emissiveMultiplier", "Emissive multiplier"),
        SettingName("haloStrength", "Halo"),
        SettingName("haloSize", "Halo size", degrees),
        SettingName("bounces", "Bounces"),
        SettingName("fog.isShown", "Fog", .onOff),
        // How far a fog that one end of a blend lacks has thinned in; not an inspector row.
        SettingName("fog.amount", "Fog fade", percent),
        SettingName("fog.distance", "Fog distance", .number(significant: true)),
        SettingName("fog.hug", "Fog hug ground"),
        SettingName("ground.isShown", "Ground", .onOff),
        SettingName("ground.amount", "Ground fade", percent),
        SettingName("ground.height", "Ground height"),
        SettingName("ground.colour", "Ground color", .colour),
        SettingName("ground.roughness", "Ground roughness"),
        SettingName("ground.metal", "Ground metal"),
        SettingName("ground.ripples", "Ripples"),
        SettingName("ground.rippleSize", "Ripple size", .number(significant: true)),
        SettingName("ground.ripplePattern", "Ripple pattern", word),
        SettingName("ground.shape", "Ground shape", word),
        SettingName("ground.radius", "Ground radius", .number(significant: true)),
    ]

    private static let lens: [SettingName] = [
        SettingName("lens.aperture", "Aperture", .number(unit: "%", percent: true, significant: true)),
        SettingName("lens.focus", "Focus", .number(unit: "×", significant: true)),
    ]

    private static let post: [SettingName] = [
        SettingName("post.exposure", "Exposure", .number(unit: " EV")),
        SettingName("post.toneMap", "Tone map", .choice { Post.ToneMap(rawValue: $0)?.name ?? $0 }),
        SettingName("post.vignette", "Vignette"),
        SettingName("post.grain", "Grain", percent),
        SettingName("post.chromaticAberration", "Chromatic aberration", percent),
    ] + ["all", "red", "green", "blue"].flatMap { channel in
        let name = channel == "all" ? "" : " \(channel)"
        return [SettingName("post.grade.\(channel).lift", "Lift\(name)"),
                SettingName("post.grade.\(channel).gamma", "Gamma\(name)"),
                SettingName("post.grade.\(channel).gain", "Gain\(name)")]
    } + [
        SettingName("post.glow.isShown", "Glow", .onOff),
        SettingName("post.glow.strength", "Glow strength"),
        SettingName("post.glow.size", "Glow size", percent),
        SettingName("post.glow.colour", "Glow color", .colour),
    ]

    // MARK: Looking up

    /// Each name with its place in `all`, by path.
    private static let byPath: [String: (order: Int, name: SettingName)] =
        Dictionary(uniqueKeysWithValues: all.enumerated().map { ($0.element.path, ($0.offset, $0.element)) })

    /// The name of the saved value at `path` ("lights[1].brightness"), with its place in the table
    /// and its list index if it has one. A value inside a `.whole` name gets that name. Nil for a
    /// value with no name.
    static func named(_ path: String) -> (order: Int, name: SettingName, index: Int?)? {
        var pattern = "", index: Int?, digits = ""
        for character in path {
            if character.isNumber, pattern.last == "[" || !digits.isEmpty {
                digits.append(character)
                continue
            }
            if !digits.isEmpty {
                index = index ?? Int(digits)
                pattern += "#"
                digits = ""
            }
            pattern.append(character)
        }
        // A `.whole` name covers everything under it: try the path, then each shorter one.
        var candidate = Substring(pattern)
        while true {
            if let (order, name) = byPath[String(candidate)],
               candidate.count == pattern.count || { if case .whole = name.style { true } else { false } }() {
                return (order, name, index)
            }
            guard let cut = candidate.lastIndex(where: { $0 == "." || $0 == "[" }) else { return nil }
            candidate = candidate[..<cut]
        }
    }

    /// The label with the list item's number in place of `#`.
    func label(index: Int?) -> String {
        guard let index else { return label }
        return label.replacingOccurrences(of: "#", with: "\(index + 1)")
    }
}
