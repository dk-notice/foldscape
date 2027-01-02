import Foundation
import simd

/// One numeric scene parameter that the Spline Curve Editor can plot over time and edit vertically.
///
/// Each descriptor pairs a `SettingName`-compatible `id` (e.g. `"fractal.scale"`, `"camera.yaw"`,
/// `"lights[0].brightness"`) with typed `get` / `set` closures on `SceneModel` so curve sampling
/// and 60–120 Hz vertical dragging run directly on Swift values with zero JSON allocation.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct CurveParameter: Identifiable, Equatable, Sendable {
    /// Saved-value path matching `SettingName` / `changedPaths` (e.g. `"fractal.scale"`, `"camera.target[0]"`).
    let id: String
    let track: Track.Name
    /// On-screen label in inspector order (e.g. `"Scale"`, `"4D unfold"`, `"Target x"`).
    let label: String
    let unit: String
    /// True for fractions shown as percentages (`Aperture`, `Grain`, `Chromatic aberration`).
    let isPercent: Bool
    /// True when the parameter blends and plots logarithmically (`Distance`, `Size`, `Fog distance`, …).
    let isLogarithmic: Bool
    /// True for integer settings (`Iterations`, `Bounces`, `Fold passes`, `Gradient colors`).
    let isWholeNumber: Bool
    /// True for `-180°…180°` wrapping angles (`Yaw`, `Sun azimuth`, etc.) so consecutive samples
    /// unroll smoothly across the `±180°` seam instead of jumping vertically.
    let wrapsAngle: Bool
    /// Full model clamping range for vertical dragging.
    let valueRange: ClosedRange<Double>
    /// Friendly vertical span shown when the parameter is flat or has no keys yet.
    let defaultDisplayRange: ClosedRange<Double>
    let get: @Sendable (SceneModel) -> Double
    let set: @Sendable (inout SceneModel, Double) -> Void
    /// For a setting that can be missing from a key (an extra light or fold plane the key doesn't have,
    /// or the brightness of a sun, extra light, sky or Emissive switched off there): whether `scene` has it. A missing key's value isn't real, so the curve shows what playback does there
    /// instead (`valueWhenAbsent`, or the nearest real key's value) and the dot can't be dragged
    /// up or down. Nil for settings every scene has.
    var isPresent: (@Sendable (SceneModel) -> Bool)? = nil
    /// The value a missing key plots at when playback fades the setting from nothing (an extra
    /// light's brightness: `Lighting.blend` dims a one-sided light to 0). Nil holds the nearest real
    /// key's value, as playback holds the light's other settings.
    var valueWhenAbsent: Double? = nil

    static func == (lhs: CurveParameter, rhs: CurveParameter) -> Bool { lhs.id == rhs.id }

    /// True for wrapping-angle parameters that carry whole-turn `turns × 360°` rotation counts on
    /// their track (`camera.yaw` and `placement.rotation[1]`).
    var includesTurns: Bool {
        id == "camera.yaw" || id == "placement.rotation[1]"
    }

    /// Formats a value in the parameter's on-screen units (for Y-axis ticks and drag readouts).
    func format(_ value: Double, locale: Locale = .autoupdatingCurrent) -> String {
        guard value.isFinite else { return "–" }
        let shown = isPercent ? value * 100 : value
        if isWholeNumber {
            let clamped = shown.clamped(to: Double(Int.min)...Double(Int.max))
            return "\(Int(clamped.rounded()))\(unit)"
        }
        let style: FloatingPointFormatStyle<Double> = isLogarithmic
            ? .number.precision(.significantDigits(1...4))
            : .number.precision(.fractionLength(0...(unit == "°" ? 1 : 3)))
        return shown.formatted(style.locale(locale)) + unit
    }

    /// Maps `value` into the curve editor's linear plotting space (log space for logarithmic settings).
    func toPlotSpace(_ value: Double) -> Double {
        isLogarithmic ? log(max(value, max(valueRange.lowerBound, 1e-9))) : value
    }

    /// The vertical span, in plotting space, for a curve that is flat at `anchor` (or has no keys
    /// yet): the setting's usual span when the value is inside it, else a span of the same
    /// height centered on the value.
    func flatPlotSpan(around anchor: Double) -> ClosedRange<Double> {
        let low = toPlotSpace(defaultDisplayRange.lowerBound)
        let high = toPlotSpace(defaultDisplayRange.upperBound)
        if anchor >= low && anchor <= high { return low...high }
        // No fixed least height: 0.5 in the model's units is ±50 points of a setting shown as
        // a percentage (Aperture's usual span is 8 %). Only a span of no height needs one.
        let halfSpan = high > low ? 0.5 * (high - low) : 0.5
        return (anchor - halfSpan)...(anchor + halfSpan)
    }

    /// Maps a plotting-space coordinate back to a model value (wrapping angles stay unrolled until `set`).
    func fromPlotSpace(_ plotValue: Double) -> Double {
        let raw = isLogarithmic ? exp(plotValue) : plotValue
        guard raw.isFinite else { return valueRange.lowerBound }
        if wrapsAngle { return raw }
        let clamped = raw.clamped(to: valueRange)
        return isWholeNumber ? clamped.rounded().clamped(to: valueRange) : clamped
    }

    // MARK: Catalog & Discovery

    /// Every non-indexed numeric parameter in inspector order.
    static let standard: [CurveParameter] =
        camera + placement + fractal + material + lights + sky + lens + post

    private static let standardByID: [String: CurveParameter] =
        Dictionary(uniqueKeysWithValues: standard.map { ($0.id, $0) })

    private static let standardByTrack: [Track.Name: [CurveParameter]] =
        Dictionary(grouping: standard, by: \.track)

    /// Looks up a parameter by `id`, including dynamic indexed parameters (fold plane offsets,
    /// extra light settings, per-color emissions).
    static func parameter(id: String) -> CurveParameter? {
        if let found = standardByID[id] { return found }
        return indexedParameter(for: id)
    }

    /// Every numeric parameter that changes somewhere in `timeline` (including full turns on
    /// Camera `Yaw` and Placement `Rotation y`), in inspector order. Compares Swift values
    /// directly with zero JSON allocation so menu/view updates stay fast during drags. A
    /// setting a key lacks or has switched off counts as playback shows it there
    /// (`Timeline.unrolledValues`): a sun faded by its switch is animated, and the flat
    /// direction of a light only one key has is not.
    static func animated(in timeline: Timeline) -> [CurveParameter] {
        var result: [CurveParameter] = []
        for track in timeline.tracks where track.keys.count >= 2 {
            let keys = track.keys
            let hasTurns = keys.dropLast().contains { $0.turns != 0 }
            let candidates = (standardByTrack[track.name] ?? []) + indexedCandidates(for: track)
            for param in candidates {
                if hasTurns && param.includesTurns {
                    result.append(param)
                    continue
                }
                if param.isPresent == nil {
                    let first = param.get(keys[0].scene)
                    if keys.dropFirst().contains(where: { param.get($0.scene) != first }) { result.append(param) }
                } else {
                    let values = timeline.unrolledValues(for: param, in: track)
                    if values.dropFirst().contains(where: { $0 != values[0] }) { result.append(param) }
                }
            }
        }
        return result
    }

    private static func indexedCandidates(for track: Track) -> [CurveParameter] {
        switch track.name {
        case .shape:
            let planeCount = track.keys.map(\.scene.fractal.planes.count).max() ?? 0
            return (0..<planeCount).compactMap(planeOffsetParameter(index:))
        case .lights:
            let lightCount = track.keys.map(\.scene.lighting.lights.count).max() ?? 0
            return (0..<lightCount).flatMap(extraLightParameters(index:))
        case .surface:
            return surfaceIndexedParameters()
        default:
            return []
        }
    }

    private static func surfaceIndexedParameters() -> [CurveParameter] {
        (0..<Material.gradientColourCount).compactMap { indexedParameter(for: "material.gradientEmissions[\($0)]") }
    }

    /// All parameters available for selection in the Curve Editor given `timeline` and `live`:
    /// every standard parameter plus active fold plane offsets, extra lights, and gradient
    /// emissions present in the scene or timeline.
    static func available(in timeline: Timeline, live: SceneModel) -> [CurveParameter] {
        var result = standard
        let planeCount = max(
            live.fractal.planes.count,
            timeline.track(.shape).keys.map(\.scene.fractal.planes.count).max() ?? 0
        )
        for index in 0..<planeCount {
            if let p = planeOffsetParameter(index: index) { result.append(p) }
        }
        result += surfaceIndexedParameters()
        let lightCount = max(
            live.lighting.lights.count,
            timeline.track(.lights).keys.map(\.scene.lighting.lights.count).max() ?? 0
        )
        for index in 0..<lightCount {
            result += extraLightParameters(index: index)
        }
        return result
    }

    // MARK: Builders

    private static func scalar(
        _ id: String,
        _ track: Track.Name,
        _ label: String,
        unit: String = "",
        isPercent: Bool = false,
        isLogarithmic: Bool = false,
        wrapsAngle: Bool = false,
        range: ClosedRange<Double>,
        display: ClosedRange<Double>? = nil,
        _ path: WritableKeyPath<SceneModel, Double> & Sendable,
        isPresent: (@Sendable (SceneModel) -> Bool)? = nil,
        valueWhenAbsent: Double? = nil
    ) -> CurveParameter {
        CurveParameter(
            id: id,
            track: track,
            label: label,
            unit: unit,
            isPercent: isPercent,
            isLogarithmic: isLogarithmic,
            isWholeNumber: false,
            wrapsAngle: wrapsAngle,
            valueRange: range,
            defaultDisplayRange: display ?? range,
            get: { $0[keyPath: path] },
            set: { scene, value in
                guard value.isFinite else { return }
                let v = wrapsAngle ? remainder(value, 360) : value.clamped(to: range)
                scene[keyPath: path] = v
            },
            isPresent: isPresent,
            valueWhenAbsent: valueWhenAbsent
        )
    }

    private static func whole(
        _ id: String,
        _ track: Track.Name,
        _ label: String,
        range: ClosedRange<Int>,
        _ path: WritableKeyPath<SceneModel, Int> & Sendable
    ) -> CurveParameter {
        let doubleRange = Double(range.lowerBound)...Double(range.upperBound)
        return CurveParameter(
            id: id,
            track: track,
            label: label,
            unit: "",
            isPercent: false,
            isLogarithmic: false,
            isWholeNumber: true,
            wrapsAngle: false,
            valueRange: doubleRange,
            defaultDisplayRange: doubleRange,
            get: { Double($0[keyPath: path]) },
            set: { scene, value in
                guard value.isFinite else { return }
                let clamped = value.clamped(to: doubleRange)
                scene[keyPath: path] = Int(clamped.rounded()).clamped(to: range)
            }
        )
    }

    private static func xyz(
        _ baseID: String,
        _ track: Track.Name,
        _ baseLabel: String,
        unit: String = "",
        wrapsAngle: Bool = false,
        range: ClosedRange<Double>,
        display: ClosedRange<Double>? = nil,
        _ path: WritableKeyPath<SceneModel, SIMD3<Double>> & Sendable
    ) -> [CurveParameter] {
        let axes = ["x", "y", "z"]
        return (0..<3).map { axis in
            CurveParameter(
                id: "\(baseID)[\(axis)]",
                track: track,
                label: "\(baseLabel) \(axes[axis])",
                unit: unit,
                isPercent: false,
                isLogarithmic: false,
                isWholeNumber: false,
                wrapsAngle: wrapsAngle,
                valueRange: range,
                defaultDisplayRange: display ?? range,
                get: { $0[keyPath: path][axis] },
                set: { scene, value in
                    guard value.isFinite else { return }
                    let v = wrapsAngle ? remainder(value, 360) : value.clamped(to: range)
                    scene[keyPath: path][axis] = v
                }
            )
        }
    }

    // MARK: Track tables

    private static let camera: [CurveParameter] =
        xyz("camera.target", .camera, "Target", range: OrbitCamera.targetRange, display: -2...2, \.camera.target) + [
            scalar("camera.distance", .camera, "Distance", isLogarithmic: true,
                   range: OrbitCamera.distanceRange, display: 0.5...12, \.camera.distance),
            scalar("camera.yaw", .camera, "Yaw", unit: "°", wrapsAngle: true,
                   range: -180...180, display: -180...180, \.camera.yaw),
            scalar("camera.pitch", .camera, "Pitch", unit: "°",
                   range: OrbitCamera.pitchRange, display: -89...89, \.camera.pitch),
            scalar("camera.fieldOfView", .camera, "Field of view", unit: "°",
                   range: OrbitCamera.fieldOfViewRange, display: 15...90, \.camera.fieldOfView),
        ]

    private static let placement: [CurveParameter] =
        xyz("placement.position", .placement, "Position", range: Placement.positionRange, \.placement.position)
        + xyz("placement.rotation", .placement, "Rotation", unit: "°", wrapsAngle: true,
              range: Placement.rotationRange, \.placement.rotation)
        + [
            scalar("placement.size", .placement, "Size", isLogarithmic: true,
                   range: Placement.sizeRange, \.placement.size),
        ]

    private static let fractal: [CurveParameter] = [
        whole("fractal.iterations", .shape, "Iterations", range: Fractal.iterationRange, \.fractal.iterations),
        scalar("fractal.scale", .shape, "Scale", range: Fractal.scaleRange, \.fractal.scale),
    ] + xyz("fractal.centre", .shape, "Center", range: Fractal.centreRange, \.fractal.centre) + [
        scalar("fractal.foldSmoothness", .shape, "Softness",
               range: Fractal.foldSmoothnessRange, display: 0...0.6, \.fractal.foldSmoothness),
        scalar("fractal.shape.size", .shape, "Base shape size", range: BaseShape.sizeRange, \.fractal.shape.size),
        scalar("fractal.shape.thickness", .shape, "Thickness", range: BaseShape.thicknessRange, \.fractal.shape.thickness),
        scalar("fractal.shape.rounding", .shape, "Rounding", range: BaseShape.roundingRange, \.fractal.shape.rounding),
        scalar("fractal.cutout.offset", .shape, "Cutout offset",
               range: Cutout.offsetRange, display: -2...2, \.fractal.cutout.offset),
        scalar("fractal.cutout.azimuth", .shape, "Cutout azimuth", unit: "°", wrapsAngle: true,
               range: Cutout.azimuthRange, \.fractal.cutout.azimuth),
        scalar("fractal.cutout.elevation", .shape, "Cutout elevation", unit: "°",
               range: Cutout.elevationRange, \.fractal.cutout.elevation),
        scalar("fractal.cutout.radius", .shape, "Cutout radius",
               range: Cutout.radiusRange, display: 0...2.5, \.fractal.cutout.radius),
    ] + xyz("fractal.cutout.center", .shape, "Cutout center",
            range: Cutout.centerRange, display: -2...2, \.fractal.cutout.center) + [
        scalar("fractal.slice4D.foldAngle", .shape, "4D unfold", unit: "°",
               range: Slice4D.angleRange, display: 0...360, \.fractal.slice4D.foldAngle),
        scalar("fractal.slice4D.sliceW", .shape, "Slice W",
               range: Slice4D.sliceWRange, display: -1.5...1.5, \.fractal.slice4D.sliceW),
        scalar("fractal.slice4D.centreW", .shape, "Center W",
               range: Slice4D.centreWRange, \.fractal.slice4D.centreW),
        scalar("fractal.slice4D.xw", .shape, "Slice XW", unit: "°",
               range: Slice4D.angleRange, display: 0...360, \.fractal.slice4D.xw),
        scalar("fractal.slice4D.yw", .shape, "Slice YW", unit: "°",
               range: Slice4D.angleRange, display: 0...360, \.fractal.slice4D.yw),
        scalar("fractal.slice4D.zw", .shape, "Slice ZW", unit: "°",
               range: Slice4D.angleRange, display: 0...360, \.fractal.slice4D.zw),
        whole("fractal.foldPasses", .shape, "Fold passes", range: Fractal.foldPassRange, \.fractal.foldPasses),
        scalar("fractal.mengerOffset", .shape, "Menger split",
               range: Fractal.mengerOffsetRange, \.fractal.mengerOffset),
        CurveParameter(
            id: "fractal.midFoldSplit",
            track: .shape,
            label: "Split after plane",
            unit: "",
            isPercent: false,
            isLogarithmic: false,
            isWholeNumber: true,
            wrapsAngle: false,
            valueRange: 0...Double(Fractal.planeCountRange.upperBound - 1),
            defaultDisplayRange: 0...Double(Fractal.planeCountRange.upperBound - 1),
            get: { Double($0.fractal.midFoldSplit) },
            set: { scene, value in
                guard value.isFinite else { return }
                let upper = max(scene.fractal.planes.count - 1, 0)
                let clamped = value.clamped(to: 0...Double(upper))
                scene.fractal.midFoldSplit = Int(clamped.rounded()).clamped(to: 0...upper)
            }
        ),
    ] + xyz("fractal.rotateBetweenFolds", .shape, "Rotation between folds", unit: "°", wrapsAngle: true,
            range: FractalTransform.rotationRange, display: -45...45, \.fractal.rotateBetweenFolds)
      + xyz("fractal.shiftBetweenFolds", .shape, "Shift between folds",
            range: FractalTransform.translationRange, \.fractal.shiftBetweenFolds) + [
        whole("fractal.schedule.startIteration", .shape, "Detail after iteration",
              range: IterationSchedule.startIterationRange, \.fractal.schedule.startIteration),
        scalar("fractal.schedule.scale", .shape, "Detail scale",
               range: Fractal.scaleRange, \.fractal.schedule.scale),
    ] + xyz("fractal.schedule.centre", .shape, "Detail center",
            range: Fractal.centreRange, \.fractal.schedule.centre) + [
        scalar("fractal.warp.inversionRadius", .shape, "Inversion radius",
               range: SpaceWarp.inversionRadiusRange, display: 0.5...3.5, \.fractal.warp.inversionRadius),
    ] + xyz("fractal.warp.inversionCenter", .shape, "Inversion center",
            range: SpaceWarp.inversionCenterRange, display: -3...3, \.fractal.warp.inversionCenter) + [
        scalar("fractal.warp.twist", .shape, "Global twist", unit: "°",
               range: SpaceWarp.twistRange, display: -90...90, \.fractal.warp.twist),
        scalar("fractal.warp.bend", .shape, "Global bend", unit: "°",
               range: SpaceWarp.bendRange, display: -45...45, \.fractal.warp.bend),
    ] + xyz("fractal.warp.repeatSpacing", .shape, "Repeat spacing",
            range: SpaceWarp.repeatSpacingRange, display: 1...10, \.fractal.warp.repeatSpacing) + [
        scalar("fractal.warp.maxMarchDistance", .shape, "Max march distance", isLogarithmic: true,
               range: SpaceWarp.maxMarchDistanceRange, display: 10...200, \.fractal.warp.maxMarchDistance),
        scalar("fractal.boxFoldLimit", .shape, "Box fold limit",
               range: Fractal.boxFoldLimitRange, display: 0.25...2, \.fractal.boxFoldLimit),
        scalar("fractal.sphereInnerRadius", .shape, "Sphere inner radius",
               range: Fractal.sphereRadiusRange, display: 0...1, \.fractal.sphereInnerRadius),
        scalar("fractal.sphereOuterRadius", .shape, "Sphere outer radius",
               range: Fractal.sphereRadiusRange, display: 0...2, \.fractal.sphereOuterRadius),
    ] + xyz("fractal.preTransform.rotation", .shape, "Rotation before folds", unit: "°", wrapsAngle: true,
            range: FractalTransform.rotationRange, \.fractal.preTransform.rotation)
      + xyz("fractal.preTransform.translation", .shape, "Shift before folds",
            range: FractalTransform.translationRange, \.fractal.preTransform.translation)
      + xyz("fractal.postTransform.rotation", .shape, "Rotation after folds", unit: "°", wrapsAngle: true,
            range: FractalTransform.rotationRange, \.fractal.postTransform.rotation)
      + xyz("fractal.postTransform.translation", .shape, "Shift after folds",
            range: FractalTransform.translationRange, \.fractal.postTransform.translation)
      + xyz("fractal.rotationStep", .shape, "Rotation step", unit: "°",
            range: Fractal.rotationStepRange, display: -45...45, \.fractal.rotationStep)

    private static let material: [CurveParameter] = [
        whole("material.gradientCount", .surface, "Gradient colors",
              range: Material.gradientCountRange, \.material.gradientCount),
        scalar("material.gradientRepeat", .surface, "Gradient repeat",
               range: Material.gradientRepeatRange, \.material.gradientRepeat),
        scalar("material.gradientOffset", .surface, "Gradient offset",
               range: Material.gradientOffsetRange, \.material.gradientOffset),
        scalar("material.gradientMin", .surface, "Gradient min",
               range: Material.gradientBoundRange, display: 0...1.5, \.material.gradientMin),
        scalar("material.gradientMax", .surface, "Gradient max",
               range: Material.gradientBoundRange, display: 0...1.5, \.material.gradientMax),
        scalar("material.slopeAmount", .surface, "Slope amount", range: Material.amountRange, \.material.slopeAmount),
        scalar("material.slopeAngle", .surface, "Slope angle", unit: "°",
               range: Material.slopeAngleRange, \.material.slopeAngle),
        scalar("material.roughness", .surface, "Roughness", range: Material.amountRange, \.material.roughness),
        scalar("material.metal", .surface, "Metal", range: Material.amountRange, \.material.metal),
        scalar("material.glitterSmoothing", .surface, "Glitter smoothing",
               range: Material.amountRange, \.material.glitterSmoothing),
        scalar("material.coat", .surface, "Coat", range: Material.amountRange, \.material.coat),
        scalar("material.coatRoughness", .surface, "Coat roughness",
               range: Material.amountRange, \.material.coatRoughness),
        scalar("material.bump", .surface, "Micro-bump", range: Material.bumpRange, \.material.bump),
        scalar("material.bumpSize", .surface, "Bump size", isLogarithmic: true,
               range: Material.bumpSizeRange, \.material.bumpSize),
        scalar("material.sheen", .surface, "Sheen", range: Material.amountRange, \.material.sheen),
        scalar("material.sheenRoughness", .surface, "Sheen width",
               range: Material.amountRange, \.material.sheenRoughness),
        scalar("material.translucency", .surface, "Backlight",
               range: Material.amountRange, \.material.translucency),
        scalar("material.translucencyDepth", .surface, "Backlight depth", isLogarithmic: true,
               range: Material.translucencyDepthRange, \.material.translucencyDepth),
        scalar("material.transmission", .surface, "Glass",
               range: Material.amountRange, \.material.transmission),
        scalar("material.ior", .surface, "IOR",
               range: Material.iorRange, \.material.ior),
        scalar("material.absorptionDepth", .surface, "Glass absorption depth", isLogarithmic: true,
               range: Material.absorptionDepthRange, \.material.absorptionDepth),
        scalar("material.subsurface", .surface, "Subsurface",
               range: Material.amountRange, \.material.subsurface),
        scalar("material.subsurfaceDepth", .surface, "Subsurface depth", isLogarithmic: true,
               range: Material.subsurfaceDepthRange, \.material.subsurfaceDepth),
        scalar("material.subsurfaceAnisotropy", .surface, "Subsurface directionality",
               range: Material.subsurfaceAnisotropyRange, \.material.subsurfaceAnisotropy),
        scalar("material.mask.position", .surface, "Mask position",
               range: MaterialMask.positionRange, display: 0...1, \.material.mask.position),
        scalar("material.mask.width", .surface, "Mask band width",
               range: MaterialMask.widthRange, display: 0...1, \.material.mask.width),
        scalar("material.mask.feather", .surface, "Mask feather",
               range: MaterialMask.featherRange, display: 0...0.5, \.material.mask.feather),
        scalar("material.mask.roughness", .surface, "Mask roughness",
               range: Material.amountRange, \.material.mask.roughness),
        scalar("material.mask.metal", .surface, "Mask metal", range: Material.amountRange, \.material.mask.metal),
        scalar("material.mask.coat", .surface, "Mask coat", range: Material.amountRange, \.material.mask.coat),
        scalar("material.mask.bump", .surface, "Mask micro-bump", range: Material.bumpRange, \.material.mask.bump),
        scalar("material.mask.tintAmount", .surface, "Mask tint amount",
               range: Material.amountRange, \.material.mask.tintAmount),
    ] + materialDriverParameters("roughnessDriver", "Roughness driver", range: Material.amountRange,
                                 \.material.roughnessDriver.rangeMin, \.material.roughnessDriver.rangeMax,
                                 \.material.roughnessDriver.low, \.material.roughnessDriver.high)
      + materialDriverParameters("metalDriver", "Metal driver", range: Material.amountRange,
                                 \.material.metalDriver.rangeMin, \.material.metalDriver.rangeMax,
                                 \.material.metalDriver.low, \.material.metalDriver.high)
      + materialDriverParameters("coatDriver", "Coat driver", range: Material.amountRange,
                                 \.material.coatDriver.rangeMin, \.material.coatDriver.rangeMax,
                                 \.material.coatDriver.low, \.material.coatDriver.high)
      + materialDriverParameters("emissionDriver", "Emission driver", range: Material.emissionRange, display: 0...12,
                                 \.material.emissionDriver.rangeMin, \.material.emissionDriver.rangeMax,
                                 \.material.emissionDriver.low, \.material.emissionDriver.high)
      + [
        scalar("material.cutFace.colourAmount", .surface, "Cut face color mix",
               range: Material.amountRange, \.material.cutFace.colourAmount),
        scalar("material.cutFace.roughness", .surface, "Cut face roughness",
               range: Material.amountRange, \.material.cutFace.roughness),
        scalar("material.cutFace.metal", .surface, "Cut face metal",
               range: Material.amountRange, \.material.cutFace.metal),
        scalar("material.cutFace.coat", .surface, "Cut face coat",
               range: Material.amountRange, \.material.cutFace.coat),
        scalar("material.cutFace.emission", .surface, "Cut face emission",
               range: Material.emissionRange, display: 0...12, \.material.cutFace.emission),
    ]

    private static func materialDriverParameters(
        _ key: String,
        _ label: String,
        range: ClosedRange<Double>,
        display: ClosedRange<Double>? = nil,
        _ rangeMin: WritableKeyPath<SceneModel, Double> & Sendable,
        _ rangeMax: WritableKeyPath<SceneModel, Double> & Sendable,
        _ low: WritableKeyPath<SceneModel, Double> & Sendable,
        _ high: WritableKeyPath<SceneModel, Double> & Sendable
    ) -> [CurveParameter] {
        [
            scalar("material.\(key).rangeMin", .surface, "\(label) min",
                   range: Material.gradientBoundRange, display: 0...1.5, rangeMin),
            scalar("material.\(key).rangeMax", .surface, "\(label) max",
                   range: Material.gradientBoundRange, display: 0...1.5, rangeMax),
            scalar("material.\(key).low", .surface, "\(label) low",
                   range: range, display: display, low),
            scalar("material.\(key).high", .surface, "\(label) high",
                   range: range, display: display, high),
        ]
    }

    private static let lights: [CurveParameter] = [
        scalar("sunAzimuth", .lights, "Sun azimuth", unit: "°", wrapsAngle: true,
               range: -180...180, \.lighting.sunAzimuth),
        scalar("sunElevation", .lights, "Sun elevation", unit: "°",
               range: Lighting.sunElevationRange, \.lighting.sunElevation),
        scalar("sunSize", .lights, "Sun size", unit: "°",
               range: Lighting.sunSizeRange, display: 0...15, \.lighting.sunSize),
        // A key with the sun switched off plots at 0, where `Light.blend` fades it (step
        // 71b-1), not at its stored brightness: that showed as a jump at the key.
        scalar("sunBrightness", .lights, "Sun brightness",
               range: Lighting.sunBrightnessRange, display: 0...8, \.lighting.sunBrightness,
               isPresent: { $0.lighting.sunIsOn }, valueWhenAbsent: 0),
    ]

    private static let sky: [CurveParameter] = [
        // A key with the sky (or the glow) switched off plots at 0, where `Lighting.blend`
        // fades it (step 71b-2b): its stored number shows nowhere, and plotted it would be a
        // jump at the key.
        scalar("skyBrightness", .sky, "Sky brightness",
               range: Lighting.skyBrightnessRange, display: 0...2, \.lighting.skyBrightness,
               isPresent: { $0.lighting.skyIsOn }, valueWhenAbsent: 0),
        scalar("skyBelowAmount", .sky, "Sky below amount",
               range: Lighting.skyBelowAmountRange, display: 0...1, \.lighting.skyBelowAmount),
        scalar("backgroundBrightness", .sky, "Backdrop brightness",
               range: Lighting.skyBrightnessRange, display: 0...2, \.lighting.backgroundBrightness),
        scalar("backgroundRadial", .sky, "Backdrop radial",
               range: Lighting.backgroundRadialRange, display: 0...1, \.lighting.backgroundRadial),
        scalar("backgroundRadialSize", .sky, "Backdrop pool size", isLogarithmic: true,
               range: Lighting.backgroundRadialSizeRange, display: 0.1...2, \.lighting.backgroundRadialSize),
        scalar("emissiveMultiplier", .sky, "Emissive multiplier",
               range: Lighting.emissiveMultiplierRange, display: 0...8, \.lighting.emissiveMultiplier,
               isPresent: { $0.lighting.emissiveIsOn }, valueWhenAbsent: 0),
        scalar("haloStrength", .sky, "Halo",
               range: Lighting.haloStrengthRange, display: 0...5, \.lighting.haloStrength),
        scalar("haloSize", .sky, "Halo size", unit: "°",
               range: Lighting.haloSizeRange, display: 2...45, \.lighting.haloSize),
        whole("bounces", .sky, "Bounces", range: Lighting.bounceRange, \.lighting.bounces),
        scalar("fog.distance", .sky, "Fog distance", isLogarithmic: true,
               range: Fog.distanceRange, display: 1...1000, \.lighting.fog.distance),
        scalar("fog.hug", .sky, "Fog hug ground",
               range: Fog.hugRange, display: 0...4, \.lighting.fog.hug),
        scalar("fog.scatter", .sky, "Light shafts",
               range: Fog.scatterRange, \.lighting.fog.scatter),
        scalar("fog.anisotropy", .sky, "Shaft directionality",
               range: Fog.anisotropyRange, \.lighting.fog.anisotropy),
        scalar("fog.tintAmount", .sky, "Fog tint amount",
               range: Fog.tintAmountRange, \.lighting.fog.tintAmount),
        scalar("fog.tintBrightness", .sky, "Fog tint brightness",
               range: Fog.tintBrightnessRange, display: 0...2, \.lighting.fog.tintBrightness),
        scalar("fog.start", .sky, "Fog start",
               range: Fog.startRange, display: 0...2, \.lighting.fog.start),
        scalar("ground.height", .sky, "Ground height",
               range: Ground.heightRange, display: -5...5, \.ground.height),
        scalar("ground.roughness", .sky, "Ground roughness", range: Ground.shineRange, \.ground.roughness),
        scalar("ground.metal", .sky, "Ground metal", range: Ground.shineRange, \.ground.metal),
        scalar("ground.ripples", .sky, "Ripples",
               range: Ground.ripplesRange, display: 0...0.3, \.ground.ripples),
        scalar("ground.rippleSize", .sky, "Ripple size", isLogarithmic: true,
               range: Ground.rippleSizeRange, display: 0.02...5, \.ground.rippleSize),
        scalar("ground.rippleAngle", .sky, "Wind direction", unit: "°", wrapsAngle: true,
               range: Ground.rippleAngleRange, \.ground.rippleAngle),
        scalar("ground.ripplePhase", .sky, "Water drift",
               range: Ground.ripplePhaseRange, display: 0...10, \.ground.ripplePhase),
        scalar("ground.radius", .sky, "Ground radius",
               range: Ground.radiusRange, display: 0.5...50, \.ground.radius),
        scalar("ground.edgeFade", .sky, "Ground edge fade", range: Ground.edgeFadeRange, \.ground.edgeFade),
    ]

    private static let lens: [CurveParameter] = [
        // The span of the inspector's bar (`InspectorBars.swift`, step 72-3), so a flat curve
        // set from the bar is drawn on it; Chromatic aberration's below likewise.
        scalar("lens.aperture", .lens, "Aperture", unit: "%", isPercent: true,
               range: Lens.apertureRange, display: 0...0.08, \.lens.aperture),
        scalar("lens.focus", .lens, "Focus", unit: "×",
               range: Lens.focusRange, display: 0.1...5, \.lens.focus),
        whole("lens.bokehBlades", .lens, "Bokeh blades",
              range: 0...Lens.bokehBladeMax, \.lens.bokehBlades),
        scalar("lens.bokehRotation", .lens, "Bokeh rotation", unit: "°",
               range: Lens.bokehRotationRange, \.lens.bokehRotation),
    ]

    private static let post: [CurveParameter] = [
        scalar("post.exposure", .post, "Exposure", unit: " EV",
               range: Post.exposureRange, display: -4...4, \.post.exposure),
        scalar("post.bloom", .post, "Bloom",
               range: Post.bloomRange, \.post.bloom),
        scalar("post.bloomThreshold", .post, "Bloom threshold",
               range: Post.bloomThresholdRange, \.post.bloomThreshold),
        scalar("post.bloomRadius", .post, "Bloom radius",
               range: Post.bloomRadiusRange, \.post.bloomRadius),
        scalar("post.vignette", .post, "Vignette",
               range: Post.vignetteRange, display: 0...2, \.post.vignette),
        scalar("post.grain", .post, "Grain", unit: "%", isPercent: true,
               range: Post.grainRange, display: 0...0.05, \.post.grain),
        scalar("post.chromaticAberration", .post, "Chromatic aberration", unit: "%", isPercent: true,
               range: Post.chromaticAberrationRange, display: 0...0.025, \.post.chromaticAberration),
        scalar("post.depthAberration", .post, "Depth aberration", unit: "%", isPercent: true,
               range: Post.depthAberrationRange, display: 0...0.005, \.post.depthAberration),
        scalar("post.lensDistortion", .post, "Lens distortion",
               range: Post.lensDistortionRange, \.post.lensDistortion),
    ] + gradeParameters("all", "", \.post.grade.all.lift, \.post.grade.all.gamma, \.post.grade.all.gain)
      + gradeParameters("red", " red", \.post.grade.red.lift, \.post.grade.red.gamma, \.post.grade.red.gain)
      + gradeParameters("green", " green", \.post.grade.green.lift, \.post.grade.green.gamma, \.post.grade.green.gain)
      + gradeParameters("blue", " blue", \.post.grade.blue.lift, \.post.grade.blue.gamma, \.post.grade.blue.gain)
      + curveParameters("all", "", \.post.curve.all.blacks, \.post.curve.all.shadows,
                        \.post.curve.all.midtones, \.post.curve.all.highlights, \.post.curve.all.whites)
      + curveParameters("red", " red", \.post.curve.red.blacks, \.post.curve.red.shadows,
                        \.post.curve.red.midtones, \.post.curve.red.highlights, \.post.curve.red.whites)
      + curveParameters("green", " green", \.post.curve.green.blacks, \.post.curve.green.shadows,
                        \.post.curve.green.midtones, \.post.curve.green.highlights, \.post.curve.green.whites)
      + curveParameters("blue", " blue", \.post.curve.blue.blacks, \.post.curve.blue.shadows,
                        \.post.curve.blue.midtones, \.post.curve.blue.highlights, \.post.curve.blue.whites)

    private static func curveParameters(
        _ name: String,
        _ suffix: String,
        _ blacks: WritableKeyPath<SceneModel, Double> & Sendable,
        _ shadows: WritableKeyPath<SceneModel, Double> & Sendable,
        _ midtones: WritableKeyPath<SceneModel, Double> & Sendable,
        _ highlights: WritableKeyPath<SceneModel, Double> & Sendable,
        _ whites: WritableKeyPath<SceneModel, Double> & Sendable
    ) -> [CurveParameter] {
        [
            scalar("post.curve.\(name).blacks", .post, "Curve\(suffix) blacks",
                   range: ToneCurveSpline.Channel.range, blacks),
            scalar("post.curve.\(name).shadows", .post, "Curve\(suffix) shadows",
                   range: ToneCurveSpline.Channel.range, shadows),
            scalar("post.curve.\(name).midtones", .post, "Curve\(suffix) midtones",
                   range: ToneCurveSpline.Channel.range, midtones),
            scalar("post.curve.\(name).highlights", .post, "Curve\(suffix) highlights",
                   range: ToneCurveSpline.Channel.range, highlights),
            scalar("post.curve.\(name).whites", .post, "Curve\(suffix) whites",
                   range: ToneCurveSpline.Channel.range, whites),
        ]
    }

    private static func gradeParameters(
        _ name: String,
        _ suffix: String,
        _ lift: WritableKeyPath<SceneModel, Double> & Sendable,
        _ gamma: WritableKeyPath<SceneModel, Double> & Sendable,
        _ gain: WritableKeyPath<SceneModel, Double> & Sendable
    ) -> [CurveParameter] {
        [
            scalar("post.grade.\(name).lift", .post, "Lift\(suffix)",
                   range: Grade.Channel.liftRange, display: -0.2...0.2, lift),
            scalar("post.grade.\(name).gamma", .post, "Gamma\(suffix)",
                   range: Grade.Channel.gammaRange, display: 0.5...2, gamma),
            scalar("post.grade.\(name).gain", .post, "Gain\(suffix)",
                   range: Grade.Channel.gainRange, display: 0.5...1.5, gain),
        ]
    }

    // MARK: Dynamic indexed parameters (planes, extra lights, per-color emissions)

    private static func planeOffsetParameter(index: Int) -> CurveParameter? {
        guard (0..<Fractal.planeCountRange.upperBound).contains(index) else { return nil }
        return CurveParameter(
            id: "fractal.planes[\(index)].offset",
            track: .shape,
            label: "Fold plane \(index + 1) offset",
            unit: "",
            isPercent: false,
            isLogarithmic: false,
            isWholeNumber: false,
            wrapsAngle: false,
            valueRange: FoldPlane.offsetRange,
            defaultDisplayRange: -0.6...0.6,
            get: { $0.fractal.planes.indices.contains(index) ? $0.fractal.planes[index].offset : 0 },
            set: { scene, value in
                guard value.isFinite, scene.fractal.planes.indices.contains(index) else { return }
                scene.fractal.planes[index].offset = value.clamped(to: FoldPlane.offsetRange)
            },
            // No `valueWhenAbsent`: an extra plane never fades from an offset of 0. It starts as
            // a copy of its nearest plane in the other key (`Fractal.blend`), so the dot holds the
            // nearest real key's offset, like an extra light's other settings.
            // Known gap: the curve itself is what plays, so beside that dot it can start from the
            // copied plane's offset, a step away from the dot, where the two offsets differ.
            isPresent: { $0.fractal.planes.indices.contains(index) }
        )
    }

    private static func extraLightParameters(index: Int) -> [CurveParameter] {
        guard (0..<Lighting.maxExtraLights).contains(index) else { return [] }
        let n = index + 1
        func make(
            _ field: String,
            _ label: String,
            unit: String = "",
            wrapsAngle: Bool = false,
            range: ClosedRange<Double>,
            display: ClosedRange<Double>? = nil,
            _ path: WritableKeyPath<Light, Double> & Sendable
        ) -> CurveParameter {
            CurveParameter(
                id: "lights[\(index)].\(field)",
                track: .lights,
                label: "Light \(n) \(label)",
                unit: unit,
                isPercent: false,
                isLogarithmic: false,
                isWholeNumber: false,
                wrapsAngle: wrapsAngle,
                valueRange: range,
                defaultDisplayRange: display ?? range,
                get: { $0.lighting.lights.indices.contains(index) ? $0.lighting.lights[index][keyPath: path] : Light()[keyPath: path] },
                set: { scene, value in
                    guard value.isFinite, scene.lighting.lights.indices.contains(index) else { return }
                    scene.lighting.lights[index][keyPath: path] = wrapsAngle ? remainder(value, 360) : value.clamped(to: range)
                },
                // Brightness is also missing where the light is switched off: the blend fades
                // it to 0 there, as it does towards a key without the light. Its other settings
                // are kept while it is off, so their curves show the stored values.
                isPresent: { scene in
                    guard scene.lighting.lights.indices.contains(index) else { return false }
                    return field != "brightness" || scene.lighting.lights[index].isOn
                },
                valueWhenAbsent: field == "brightness" ? 0 : nil
            )
        }
        return [
            make("azimuth", "azimuth", unit: "°", wrapsAngle: true, range: -180...180, \.azimuth),
            make("elevation", "elevation", unit: "°", range: Lighting.sunElevationRange, \.elevation),
            make("distanceAhead", "distance", range: Light.distanceAheadRange, display: 0...1, \.distanceAhead),
            make("localDistance", "local distance", range: Light.localDistanceRange, display: 0...15, \.localDistance),
            make("localRadius", "radius", range: Light.localRadiusRange, display: 0...2, \.localRadius),
            make("referenceDistance", "full at", range: Light.referenceDistanceRange, display: 0...15, \.referenceDistance),
            make("size", "size", unit: "°", range: Lighting.sunSizeRange, display: 0...15, \.size),
            make("beamWidth", "beam width", unit: "°", range: Light.beamWidthRange, \.beamWidth),
            make("beamEdge", "soft edge", range: Light.beamEdgeRange, \.beamEdge),
            // As the other vectors' ids are (`xyz`): one curve per axis.
            make("aimOffset[0]", "aim x", range: Light.aimOffsetRange, display: -3...3, \.aimOffset.x),
            make("aimOffset[1]", "aim y", range: Light.aimOffsetRange, display: -3...3, \.aimOffset.y),
            make("aimOffset[2]", "aim z", range: Light.aimOffsetRange, display: -3...3, \.aimOffset.z),
            make("falloff", "fall-off", range: Light.falloffRange, \.falloff),
            make("brightness", "brightness", range: Light.brightnessRange, display: 0...8, \.brightness),
        ]
    }

    private static func indexedParameter(for id: String) -> CurveParameter? {
        guard let open = id.firstIndex(of: "["),
              let close = id[open...].firstIndex(of: "]"),
              let index = Int(id[id.index(after: open)..<close]) else { return nil }
        let prefix = String(id[..<open])
        let suffix = String(id[id.index(after: close)...])
        switch (prefix, suffix) {
        case ("fractal.planes", ".offset"):
            return planeOffsetParameter(index: index)
        case ("lights", _):
            return extraLightParameters(index: index).first { $0.id == id }
        case ("material.gradientEmissions", "") where (0..<Material.gradientColourCount).contains(index):
            return CurveParameter(
                id: id, track: .surface, label: "Gradient color \(index + 1) emission", unit: "",
                isPercent: false, isLogarithmic: false, isWholeNumber: false, wrapsAngle: false,
                valueRange: Material.emissionRange, defaultDisplayRange: 0...12,
                get: { $0.material.gradientEmissions.indices.contains(index) ? $0.material.gradientEmissions[index] : 0 },
                set: {
                    guard $1.isFinite, $0.material.gradientEmissions.indices.contains(index) else { return }
                    $0.material.gradientEmissions[index] = $1.clamped(to: Material.emissionRange)
                }
            )
        default:
            return nil
        }
    }
}
