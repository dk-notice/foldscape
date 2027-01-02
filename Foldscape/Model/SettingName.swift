import Foundation

/// The on-screen name of every value a timeline key saves, and how to show it. A
/// value is named by its place in the saved settings, as in the scene's JSON: `camera.yaw`,
/// `material.gradientColours[2]`. A list index is written `#` in the table, and `#` in the label
/// becomes the item's number, counted from 1: `lights[#].brightness` is "Light # brightness", so
/// `lights[1].brightness` shows as "Light 2 brightness".
///
/// Read by the hover list of a key (`KeyChanges.swift`); the inspector's rows are tagged with
/// the same names. The labels are the inspector's, with the section added where two tracks'
/// settings would read alike ("Fog distance", "Fog fade"). The table is in inspector order, and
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
        SettingName("placement.rotation", "Rotation", .xyz(unit: "°")),
        SettingName("placement.size", "Size", .number(significant: true)),
    ]

    private static let fractal: [SettingName] = [
        SettingName("fractal.iterations", "Iterations"),
        SettingName("fractal.scale", "Scale"),
        SettingName("fractal.centre", "Center", .xyz()),
        SettingName("fractal.foldSmoothness", "Softness"),
        SettingName("fractal.shape.kind", "Base shape",
                    .choice { BaseShape.Kind(rawValue: $0)?.name ?? $0 }),
        SettingName("fractal.shape.size", "Base shape size"),
        SettingName("fractal.shape.thickness", "Thickness"),
        SettingName("fractal.shape.rounding", "Rounding"),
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
        SettingName("fractal.slice4D.centreW", "Center W"),
        SettingName("fractal.slice4D.xw", "Slice XW", degrees),
        SettingName("fractal.slice4D.yw", "Slice YW", degrees),
        SettingName("fractal.slice4D.zw", "Slice ZW", degrees),
        SettingName("fractal.planes", "Fold planes", .count),
        SettingName("fractal.planes[#].normal", "Fold plane #", .colour),
        SettingName("fractal.planes[#].offset", "Fold plane # offset"),
        SettingName("fractal.foldPasses", "Fold passes"),
        SettingName("fractal.mengerFold", "Menger fold", .onOff),
        SettingName("fractal.mengerOffset", "Menger split"),
        SettingName("fractal.foldsTwice", "Mid-fold", .onOff),
        SettingName("fractal.midFoldSplit", "Split after plane"),
        SettingName("fractal.rotateBetweenFolds", "Rotation between folds", .xyz(unit: "°")),
        SettingName("fractal.shiftBetweenFolds", "Shift between folds", .xyz()),
        SettingName("fractal.schedule.isEnabled", "Detail iterations", .onOff),
        SettingName("fractal.schedule.startIteration", "Detail after iteration"),
        SettingName("fractal.schedule.fold", "Detail mirrors",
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
        SettingName("fractal.preTransform.rotation", "Rotation before folds", .xyz(unit: "°")),
        SettingName("fractal.preTransform.translation", "Shift before folds", .xyz()),
        SettingName("fractal.postTransform.rotation", "Rotation after folds", .xyz(unit: "°")),
        SettingName("fractal.postTransform.translation", "Shift after folds", .xyz()),
        SettingName("fractal.rotationStep", "Rotation step", .xyz(unit: "°")),
    ]

    /// The five rows of one material driver, in the inspector's order.
    private static func driver(_ key: String, _ label: String) -> [SettingName] {
        [SettingName("material.\(key).source", label,
                     .choice { $0 == "off" ? "Off" : (Material.GradientSource(rawValue: $0)?.name ?? $0) }),
         SettingName("material.\(key).rangeMin", "\(label) min"),
         SettingName("material.\(key).rangeMax", "\(label) max"),
         SettingName("material.\(key).low", "\(label) low"),
         SettingName("material.\(key).high", "\(label) high")]
    }

    private static let material: [SettingName] = [
        SettingName("material.gradientColours[#]", "Gradient color #", .colour),
        SettingName("material.gradientEmissions", "Gradient emissions", .whole),
        SettingName("material.gradientCount", "Gradient colors"),
        SettingName("material.gradientPositions", "Gradient stop positions", .whole),
        SettingName("material.gradientMidpoints", "Gradient midpoints", .whole),
        SettingName("material.gradientCurve", "Gradient curve",
                    .choice { Material.GradientCurve(rawValue: $0)?.name ?? $0 }),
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
        SettingName("material.roughness", "Roughness"),
        SettingName("material.metal", "Metal"),
        SettingName("material.glitterSmoothing", "Glitter smoothing"),
        SettingName("material.coat", "Coat"),
        SettingName("material.coatRoughness", "Coat roughness"),
        SettingName("material.bump", "Micro-bump"),
        SettingName("material.bumpSize", "Bump size", .number(significant: true)),
        SettingName("material.bumpPattern", "Bump pattern",
                    .choice { Material.BumpPattern(rawValue: $0)?.name ?? $0 }),
        SettingName("material.sheen", "Sheen"),
        SettingName("material.sheenRoughness", "Sheen width"),
        SettingName("material.sheenColour", "Sheen color", .colour),
        SettingName("material.translucency", "Backlight"),
        SettingName("material.translucencyDepth", "Backlight depth", .number(significant: true)),
        SettingName("material.translucencyColour", "Backlight color", .colour),
        SettingName("material.transmission", "Glass"),
        SettingName("material.ior", "IOR"),
        SettingName("material.absorptionDepth", "Glass absorption depth", .number(significant: true)),
        SettingName("material.subsurface", "Subsurface"),
        SettingName("material.subsurfaceDepth", "Subsurface depth", .number(significant: true)),
        SettingName("material.subsurfaceColour", "Subsurface color", .colour),
        SettingName("material.subsurfaceAnisotropy", "Subsurface directionality"),
        SettingName("material.mask.source", "Mask source",
                    .choice { $0 == "off" ? "Off" : (Material.GradientSource(rawValue: $0)?.name ?? $0) }),
        SettingName("material.mask.position", "Mask position"),
        SettingName("material.mask.width", "Mask band width"),
        SettingName("material.mask.feather", "Mask feather"),
        SettingName("material.mask.roughness", "Mask roughness"),
        SettingName("material.mask.metal", "Mask metal"),
        SettingName("material.mask.coat", "Mask coat"),
        SettingName("material.mask.bump", "Mask micro-bump"),
        SettingName("material.mask.tint", "Mask tint", .colour),
        SettingName("material.mask.tintAmount", "Mask tint amount"),
    ] + [("roughnessDriver", "Roughness driver"), ("metalDriver", "Metal driver"),
         ("coatDriver", "Coat driver"), ("emissionDriver", "Emission driver")].flatMap(driver) + [
        SettingName("material.emissionDriverColour", "Glow color", .colour),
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
        SettingName("sunIsOn", "Sun", .onOff),
        SettingName("sunAzimuth", "Sun azimuth", degrees),
        SettingName("sunElevation", "Sun elevation", degrees),
        SettingName("sunFollowsCamera", "Sun follows camera", .onOff),
        SettingName("sunSize", "Sun size", degrees),
        SettingName("sunBrightness", "Sun brightness"),
        SettingName("sunColour", "Sun color", .colour),
        SettingName("lights", "Extra lights", .count),
        SettingName("lights[#].isOn", "Light #", .onOff),
        SettingName("lights[#].kind", "Light # kind", word),
        SettingName("lights[#].azimuth", "Light # azimuth", degrees),
        SettingName("lights[#].elevation", "Light # elevation", degrees),
        SettingName("lights[#].followsCamera", "Light # follows camera", .onOff),
        SettingName("lights[#].distanceAhead", "Light # distance"),
        SettingName("lights[#].localDistance", "Light # local distance"),
        SettingName("lights[#].localRadius", "Light # radius"),
        SettingName("lights[#].travelsWithCamera", "Light # travels with camera", .onOff),
        SettingName("lights[#].referenceDistance", "Light # full at"),
        SettingName("lights[#].size", "Light # size", degrees),
        SettingName("lights[#].beamWidth", "Light # beam width", degrees),
        SettingName("lights[#].beamEdge", "Light # soft edge"),
        SettingName("lights[#].aimOffset", "Light # aim", .xyz()),
        SettingName("lights[#].falloff", "Light # fall-off"),
        SettingName("lights[#].brightness", "Light # brightness"),
        SettingName("lights[#].colour", "Light # color", .colour),
    ]

    private static let sky: [SettingName] = [
        SettingName("skyIsOn", "Sky", .onOff),
        SettingName("skyBrightness", "Sky brightness"),
        SettingName("skyHorizon", "Sky horizon color", .colour),
        SettingName("skyZenith", "Sky zenith color", .colour),
        SettingName("skyBelowAmount", "Sky below amount"),
        SettingName("skyBelow", "Sky below color", .colour),
        SettingName("separateBackground", "Separate backdrop", .onOff),
        SettingName("backgroundBrightness", "Backdrop brightness"),
        SettingName("backgroundHorizon", "Backdrop horizon color", .colour),
        SettingName("backgroundZenith", "Backdrop zenith color", .colour),
        SettingName("backgroundRadial", "Backdrop radial"),
        SettingName("backgroundRadialSize", "Backdrop pool size"),
        SettingName("emissiveIsOn", "Emissive", .onOff),
        SettingName("emissiveMultiplier", "Emissive multiplier"),
        SettingName("haloStrength", "Halo"),
        SettingName("haloSize", "Halo size", degrees),
        SettingName("bounces", "Bounces"),
        SettingName("fog.isShown", "Fog", .onOff),
        // How far a fog that one end of a blend lacks has thinned in; not an inspector row.
        SettingName("fog.amount", "Fog fade", percent),
        SettingName("fog.distance", "Fog distance", .number(significant: true)),
        SettingName("fog.hug", "Fog hug ground"),
        SettingName("fog.scatter", "Light shafts"),
        SettingName("fog.anisotropy", "Shaft directionality"),
        SettingName("fog.tintAmount", "Fog tint amount"),
        SettingName("fog.tint", "Fog tint", .colour),
        SettingName("fog.tintBrightness", "Fog tint brightness"),
        SettingName("fog.start", "Fog start"),
        SettingName("fog.scalesWithCamera", "Fog scales with camera", .onOff),
        SettingName("ground.isShown", "Ground", .onOff),
        SettingName("ground.amount", "Ground fade", percent),
        SettingName("ground.height", "Ground height"),
        SettingName("ground.colour", "Ground color", .colour),
        SettingName("ground.roughness", "Ground roughness"),
        SettingName("ground.metal", "Ground metal"),
        SettingName("ground.ripples", "Ripples"),
        SettingName("ground.rippleSize", "Ripple size", .number(significant: true)),
        SettingName("ground.ripplePattern", "Ripple pattern", word),
        SettingName("ground.rippleAngle", "Wind direction", degrees),
        SettingName("ground.ripplePhase", "Water drift"),
        SettingName("ground.shape", "Ground shape", word),
        SettingName("ground.radius", "Ground radius", .number(significant: true)),
        SettingName("ground.edgeFade", "Ground edge fade"),
    ]

    private static let lens: [SettingName] = [
        SettingName("lens.aperture", "Aperture", .number(unit: "%", percent: true, significant: true)),
        SettingName("lens.focus", "Focus", .number(unit: "×", significant: true)),
        SettingName("lens.bokehBlades", "Bokeh blades"),
        SettingName("lens.bokehRotation", "Bokeh rotation", degrees),
    ]

    private static let post: [SettingName] = [
        SettingName("post.exposure", "Exposure", .number(unit: " EV")),
        SettingName("post.toneMap", "Tone map", .choice { Post.ToneMap(rawValue: $0)?.name ?? $0 }),
        SettingName("post.bloom", "Bloom"),
        SettingName("post.bloomThreshold", "Bloom threshold"),
        SettingName("post.bloomRadius", "Bloom radius"),
        SettingName("post.vignette", "Vignette"),
        SettingName("post.grain", "Grain", percent),
        SettingName("post.chromaticAberration", "Chromatic aberration", percent),
        SettingName("post.depthAberration", "Depth aberration", percent),
        SettingName("post.lensDistortion", "Lens distortion"),
    ] + ["all", "red", "green", "blue"].flatMap { channel in
        let name = channel == "all" ? "" : " \(channel)"
        return [SettingName("post.grade.\(channel).lift", "Lift\(name)"),
                SettingName("post.grade.\(channel).gamma", "Gamma\(name)"),
                SettingName("post.grade.\(channel).gain", "Gain\(name)")]
    } + ["all", "red", "green", "blue"].flatMap { channel in
        let name = channel == "all" ? "" : " \(channel)"
        return [SettingName("post.curve.\(channel).blacks", "Curve\(name) blacks"),
                SettingName("post.curve.\(channel).shadows", "Curve\(name) shadows"),
                SettingName("post.curve.\(channel).midtones", "Curve\(name) midtones"),
                SettingName("post.curve.\(channel).highlights", "Curve\(name) highlights"),
                SettingName("post.curve.\(channel).whites", "Curve\(name) whites")]
    }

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
