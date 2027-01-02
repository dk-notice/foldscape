import Foundation

/// Short monochrome status summaries shown on collapsed `InspectorSection` headers when a
/// section is active or differs from defaults (step 58a). Returns `nil` at resting defaults so
/// untouched sections stay quiet. Pure model logic so unit tests can check every section.
nonisolated enum InspectorStatus {
    private static let defaultScene = SceneModel()

    static func fractal(_ fractal: Fractal) -> String? {
        guard fractal.withDefaults(.fractal) != fractal else { return nil }
        if fractal.foldSmoothness > 0 { return "Soft" }
        if abs(fractal.scale - defaultScene.fractal.scale) > 1e-6 {
            return "×\(format(fractal.scale, decimals: 2))"
        }
        return "Modified"
    }

    static func baseShape(_ fractal: Fractal) -> String? {
        guard fractal.withDefaults(.baseShape) != fractal else { return nil }
        if fractal.shapeMorph != nil { return "Morph" }
        if fractal.shape.kind != defaultScene.fractal.shape.kind { return fractal.shape.kind.name }
        return "Modified"
    }

    static func cutout(_ cutout: Cutout) -> String? {
        cutout.kind == .off ? nil : cutout.kind.name
    }

    static func slice4D(_ slice: Slice4D) -> String? {
        guard slice.isEnabled else { return nil }
        if abs(slice.foldAngle) > 0.5 {
            return "\(Int(slice.foldAngle.rounded()))°"
        }
        return "On"
    }

    static func folds(_ fractal: Fractal) -> String? {
        guard fractal.withDefaults(.folds) != fractal else { return nil }
        let on = [(fractal.mengerFold, "Menger"), (fractal.boxFold, "Box"), (fractal.sphereFold, "Sphere")]
            .filter(\.0).map(\.1)
        if !on.isEmpty { return on.joined(separator: " · ") }
        if let symmetry = Symmetry.matching(fractal),
           symmetry != Symmetry.matching(defaultScene.fractal) {
            return symmetry.name
        }
        if Symmetry.matching(fractal) == nil {
            return "Custom (\(fractal.planes.count))"
        }
        return "Modified"
    }

    static func foldTransforms(_ fractal: Fractal) -> String? {
        guard fractal.withDefaults(.foldTransforms) != fractal else { return nil }
        if fractal.foldsTwice { return fractal.midFoldSplit > 0 ? "Split \(fractal.midFoldSplit)" : "Repeat all" }
        return "Modified"
    }

    /// How the iterations divide, as the open section says it: "3 main · 9 detail".
    static func schedule(_ fractal: Fractal) -> String? {
        guard fractal.schedule.isEnabled else { return nil }
        return detailCount(fractal)
    }

    static func detailCount(_ fractal: Fractal) -> String {
        let split = fractal.schedule.split(of: fractal.iterations)
        return "\(split.main) main · \(split.detail) detail"
    }

    static func spaceWarp(_ warp: SpaceWarp) -> String? {
        guard warp != defaultScene.fractal.warp else { return nil }
        var parts: [String] = []
        if warp.inversionEnabled { parts.append("Invert") }
        if abs(warp.twist) > 0.5 { parts.append("Twist") }
        if abs(warp.bend) > 0.5 { parts.append("Bend") }
        if warp.isTiled {
            let axes = (warp.repeatX ? "X" : "") + (warp.repeatY ? "Y" : "") + (warp.repeatZ ? "Z" : "")
            parts.append("\(warp.repeatMode.name) \(axes)")
        }
        return parts.isEmpty ? "Modified" : parts.joined(separator: " · ")
    }

    static func placement(_ placement: Placement) -> String? {
        placement != defaultScene.placement ? "Modified" : nil
    }

    static func palette(_ material: Material) -> String? {
        guard material.withDefaultPalette() != material else { return nil }
        let clamped = material.clamped()
        if clamped.isUniformGradientRamp, let set = GradientSet.matching(clamped), set != .deepPastels {
            let expectedEmissions = set.emissions ?? Array(repeating: 0.0, count: set.colours.count)
            let emissionsMatch = zip(clamped.gradientEmissions.prefix(clamped.gradientCount), expectedEmissions)
                .allSatisfy { abs($0 - $1) < 1e-5 }
            if emissionsMatch { return set.name }
        }
        if clamped.gradientEmissions.prefix(clamped.gradientCount).contains(where: { $0 > 0 }) {
            return "Glowing"
        }
        if clamped.gradientCurve != .smooth {
            return clamped.gradientCurve.name
        }
        return "Modified"
    }

    static func colorMapping(_ material: Material) -> String? {
        guard material.withDefaultColorMapping() != material else { return nil }
        if material.gradientSource != defaultScene.material.gradientSource {
            return material.gradientSource.name
        }
        if material.gradientClamp { return "Clamped" }
        return "Modified"
    }

    static func upwardTint(_ material: Material) -> String? {
        if material.slopeAmount > 0 {
            let pct = Int((material.slopeAmount * 100).rounded())
            return pct > 0 ? "\(pct)%" : "On"
        }
        return material.withDefaultUpwardTint() != material ? "Modified" : nil
    }

    static func colour(_ material: Material) -> String? {
        guard material.withDefaultColours() != material else { return nil }
        if material.gradientSource != defaultScene.material.gradientSource {
            return material.gradientSource.name
        }
        if material.gradientClamp { return "Clamped" }
        return "Modified"
    }

    /// The Material section's pill: the named material the surface matches, but for Chalk (the
    /// default). Metal colors first, so Brushed Steel matches before Metal.
    static func material(_ material: Material) -> String? {
        let named = MaterialPreset.metals + MaterialPreset.finishes.filter { $0.name != "Chalk" }
        return named.first(where: { material.matches($0) })?.name
    }

    static func finish(_ material: Material) -> String? {
        guard material.withDefaultFinish() != material else { return nil }
        if material.sheen > 0 { return "Sheen" }
        if material.coat > 0 { return "Coated" }
        if material.metal >= 0.5 { return "Metal" }
        return "Modified"
    }

    static func texture(_ material: Material) -> String? {
        if material.bump > 0 { return material.bumpPattern.name }
        // At Amount 0 only a chosen pattern counts: Size follows the pattern, and a scene from
        // before step 70-2b holds another default Size, with nothing changed by anyone.
        return material.bumpPattern != Material().bumpPattern ? "Modified" : nil
    }

    /// The effects that are on, by their labels: "Backlight · Glass". All three by name don't
    /// fit the heading at the panel's narrowest.
    static func lightThrough(_ material: Material) -> String? {
        let on = [(material.translucency, "Backlight"), (material.transmission, "Glass"),
                  (material.subsurface, "Subsurface")].filter { $0.0 > 0 }.map(\.1)
        if on.count == 3 { return "All three" }
        if !on.isEmpty { return on.joined(separator: " · ") }
        return material.withDefaultLightThrough() != material ? "Modified" : nil
    }

    /// The mask's source; without a mask, the values with a pattern of their own.
    static func materialMask(_ material: Material) -> String? {
        if let source = material.mask.source { return source.name }
        let on = [(material.roughnessDriver, "Roughness"), (material.metalDriver, "Metal"),
                  (material.coatDriver, "Coat")].filter(\.0.isEnabled).map(\.1)
        if !on.isEmpty { return on.joined(separator: " · ") }
        return material.withDefaultMaterialMask() != material ? "Modified" : nil
    }

    /// The Emission driver's source, or "Muted" while Light → Global's Emissive multiplier is 0
    /// or Emissive is switched off (`Lighting.effectiveEmissiveMultiplier`) and so nothing glows.
    static func emission(_ material: Material, emissiveMultiplier: Double) -> String? {
        if let source = material.emissionDriver.source {
            return emissiveMultiplier <= 0 ? "Muted" : source.name
        }
        // Off, its Low and High show nowhere, and a scene from before step 70-2b holds the
        // older default High: only a changed Where or Glow color counts.
        var shown = material
        shown.emissionDriver.low = MaterialDriver.defaultEmission.low
        shown.emissionDriver.high = MaterialDriver.defaultEmission.high
        return shown.withDefaultEmission() != shown ? "Modified" : nil
    }

    static func cutFace(_ cutFace: CutFace) -> String? {
        guard cutFace.isEnabled else { return nil }
        if cutFace.emission > 0 { return "Glowing" }
        if cutFace.colourAmount <= 0.01 { return "Agate" }
        return "Solid"
    }

    static func lights(_ lighting: Lighting) -> String? {
        guard lighting.withDefaults(.lights) != lighting else { return nil }
        // The lights that shine: one switched off is in the scene but not in the picture.
        let lit = (lighting.sunIsOn ? 1 : 0) + lighting.lights.filter(\.isOn).count
        if !lighting.lights.isEmpty { return lit == 1 ? "1 light" : "\(lit) lights" }
        return lighting.sunIsOn ? "Modified" : "Sun off"
    }

    /// The mood the lighting matches, if any: the section stores nothing of its own.
    static func mood(_ lighting: Lighting) -> String? {
        LightingMood.all.first { lighting.matches($0) }?.name
    }

    static func sky(_ lighting: Lighting) -> String? {
        guard lighting.withDefaults(.sky) != lighting else { return nil }
        if !lighting.skyIsOn { return "Off" }
        if lighting.skyBrightness <= 0 { return "Black" }
        return "Modified"
    }

    static func backdrop(_ lighting: Lighting) -> String? {
        guard lighting.separateBackground else { return nil }
        if lighting.backgroundBrightness <= 0 { return "Black" }
        return lighting.backgroundRadial >= 0.5 ? "Radial" : "Separate"
    }

    static func globalLight(_ lighting: Lighting) -> String? {
        guard lighting.withDefaults(.global) != lighting else { return nil }
        if !lighting.emissiveIsOn { return "Emissive off" }
        if lighting.bounces != Lighting().bounces { return "\(lighting.bounces) bounces" }
        return "Modified"
    }

    static func fog(_ fog: Fog) -> String? {
        guard fog.isShown else { return nil }
        // Two digits, not one decimal: a close-up's 0.03 would read "d 0" (step 71-3).
        // "×": a multiple of the camera's distance (step 88).
        return "d \(fog.distance.formatted(.number.precision(.significantDigits(1...2))))\(fog.scalesWithCamera ? "×" : "")"
    }

    static func ground(_ ground: Ground) -> String? {
        guard ground.isShown else { return nil }
        if ground.ripples > 0 { return "Rippled" }
        if ground.roughness < 0.15 { return "Mirror" }
        return ground.shape == .disc ? "Disc" : "On"
    }

    static func camera(_ camera: OrbitCamera) -> String? {
        guard camera != defaultScene.camera else { return nil }
        if abs(camera.fieldOfView - defaultScene.camera.fieldOfView) > 0.5 {
            return "FOV \(Int(camera.fieldOfView.rounded()))°"
        }
        return "Moved"
    }

    static func lens(_ lens: Lens) -> String? {
        guard lens != defaultScene.lens else { return nil }
        if lens.aperture > 0 {
            return "\(format(lens.aperture * 100, decimals: 1))%"
        }
        return "Modified"
    }

    // Post's six sections (step 72-2).

    static func tone(_ post: Post) -> String? {
        if abs(post.exposure - defaultScene.post.exposure) > 0.01 {
            let normalized = abs(post.exposure) < 0.05 ? 0.0 : post.exposure
            let sign = normalized > 0 ? "+" : ""
            return "\(sign)\(format(normalized, decimals: 1)) EV"
        }
        return post.toneMap != defaultScene.post.toneMap ? post.toneMap.name : nil
    }

    static func grade(_ post: Post) -> String? {
        post.grade != defaultScene.post.grade ? "Modified" : nil
    }

    static func toneCurve(_ post: Post) -> String? {
        post.curve.isIdentity ? nil : "Active"
    }

    /// The amount while it blooms; Threshold or Radius changed under Bloom 0 is only Modified.
    static func bloom(_ post: Post) -> String? {
        if post.bloom > 0 { return format(post.bloom, decimals: 2) }
        let d = defaultScene.post
        return post.bloomThreshold != d.bloomThreshold || post.bloomRadius != d.bloomRadius ? "Modified" : nil
    }

    static func optics(_ post: Post) -> String? {
        let d = defaultScene.post
        let changed = post.lensDistortion != d.lensDistortion || post.vignette != d.vignette
            || post.chromaticAberration != d.chromaticAberration || post.depthAberration != d.depthAberration
        return changed ? "On" : nil
    }

    static func grain(_ post: Post) -> String? {
        post.grain > 0 ? "\(format(post.grain * 100, decimals: 1))%" : nil
    }

    private static func format(_ value: Double, decimals: Int) -> String {
        value.formatted(.number.precision(.fractionLength(0...decimals)))
    }
}
