import simd

/// A named material (step 33a; cut to seven in step 70-2a): the Surface tab's Material section.
/// Like a `GradientSet`, applying one writes values into the `Material` and files store the
/// values, never the name, so a preset can be changed afterwards and two scenes blend number by
/// number.
///
/// Two kinds:
/// - **Finishes** (`colour` nil) set how the surface reflects and lets light through (Roughness,
///   Metal, Coat, Coat roughness, Sheen, Backlight, Glass, Subsurface) and keep the scene's
///   colors.
/// - **Metal colors** also give the surface a 2-stop `orbit` gradient from `0.7 × colour` to
///   `colour` with `slopeAmount = 0`, because a metal's reflection *is* its color while the
///   darker stop keeps terraces legible.
///
/// Glitter smoothing is left as it is: it is about the picture's size, not the material.
/// Micro-bump is left too, so a chosen texture survives a change of material.
nonisolated struct MaterialPreset: Equatable {
    var name: String
    var roughness: Double
    var metal: Double
    var coat = 0.0
    var coatRoughness = Material.defaultCoatRoughness
    var sheen = 0.0
    var sheenRoughness = 0.5
    /// Linear light; written only by a preset with Sheen.
    var sheenColour: SIMD3<Double> = [1, 1, 1]
    var transmission = 0.0
    var ior = 1.5
    var absorptionDepth = 1.0
    var subsurface = 0.0
    var subsurfaceDepth = 0.15
    /// A metal's color, linear reflectance seen head on; nil for a finish.
    var colour: SIMD3<Double>? = nil

    // Finishes. Values chosen from `MaterialSheets.presets` (step 33a) and step 67b; the list of
    // seven is the Surface review's (UI-032): Satin and Polished Stone are Chalk at Roughness 0.5
    // and 0.2, Lacquer was hard to tell from Glazed Ceramic, Polished Metal is Metal at 0.15.
    static let chalk = MaterialPreset(name: "Chalk", roughness: 1, metal: 0)
    static let glazedCeramic = MaterialPreset(name: "Glazed Ceramic", roughness: 1, metal: 0, coat: 1, coatRoughness: 0.05)
    /// The owner's recipe (2026-12-26); the sheen color shows on screen as #FFF1ED.
    static let velvet = MaterialPreset(name: "Velvet", roughness: 0.9, metal: 0, sheen: 0.48, sheenRoughness: 0.29,
                                       sheenColour: ScreenColour.linear([1, 241.0 / 255, 237.0 / 255]))
    /// Brushed Metal before step 70-2a.
    static let metal = MaterialPreset(name: "Metal", roughness: 0.45, metal: 1)
    /// Car Paint before step 70-2a.
    static let coatedMetal = MaterialPreset(name: "Coated Metal", roughness: 0.5, metal: 1, coat: 1)
    static let wax = MaterialPreset(name: "Wax", roughness: 0.25, metal: 0, subsurface: 0.85, subsurfaceDepth: 0.2)
    static let glass = MaterialPreset(name: "Glass", roughness: 0.02, metal: 0, transmission: 1, ior: 1.5, absorptionDepth: 1.5)
    static let frostedGlass = MaterialPreset(name: "Frosted Glass", roughness: 0.25, metal: 0, transmission: 1, ior: 1.5, absorptionDepth: 1.0)

    // Metal colors, in linear reflectance (deepened by power curve so bright skies don't wash gold to cream).
    static let gold = MaterialPreset(name: "Gold", roughness: 0.2, metal: 1, colour: [1.000, 0.471, 0.066])
    static let copper = MaterialPreset(name: "Copper", roughness: 0.25, metal: 1, colour: [0.893, 0.375, 0.258])
    static let brushedSteel = MaterialPreset(name: "Brushed Steel", roughness: 0.45, metal: 1, colour: [0.396, 0.407, 0.418])

    /// The six buttons of the Material section, in two rows of three.
    static let buttons = [chalk, glazedCeramic, velvet, metal, coatedMetal, wax]
    /// Glass's two kinds, on a row of their own: they differ in absorption depth as well as roughness.
    static let glasses = [glass, frostedGlass]
    static let finishes = buttons + glasses
    /// The Metal colors menu.
    static let metals = [gold, copper, brushedSteel]
    static let all = finishes + metals

    /// The label on its button, short enough for a third of the panel at its narrowest.
    var buttonName: String {
        switch name {
        case "Glass": "Clear"
        case "Frosted Glass": "Frosted"
        default: name
        }
    }
}

nonisolated extension Material {
    /// This material with `preset`'s values written in (see `MaterialPreset`).
    func applying(_ preset: MaterialPreset) -> Material {
        var material = clamped()
        material.roughness = preset.roughness
        material.metal = preset.metal
        material.coat = preset.coat
        material.coatRoughness = preset.coatRoughness
        // Every material writes Sheen and clears Backlight, as it does Glass and Subsurface: or
        // Chalk after Velvet would keep the velvet rim.
        material.sheen = preset.sheen
        if preset.sheen > 0 {
            material.sheenRoughness = preset.sheenRoughness
            material.sheenColour = preset.sheenColour
        }
        material.translucency = 0
        material.transmission = preset.transmission
        if preset.transmission > 0 {
            material.ior = preset.ior
            material.absorptionDepth = preset.absorptionDepth
        }
        material.subsurface = preset.subsurface
        if preset.subsurface > 0 {
            material.subsurfaceDepth = preset.subsurfaceDepth
            // No material scatters forward (step 89): Wax after a backlit coral is plain wax.
            material.subsurfaceAnisotropy = 0
        }
        // A preset is a material for the whole surface: the mask and finish drivers go off.
        material.mask.source = nil
        material.roughnessDriver.source = nil
        material.metalDriver.source = nil
        material.coatDriver.source = nil
        if let colour = preset.colour {
            material.gradientCount = 2
            material.gradientSource = .orbit
            material.gradientSourceMorph = nil
            material.gradientClamp = false
            material.gradientRepeat = 1
            material.gradientOffset = 0
            material.gradientColours[0] = colour * 0.7
            material.gradientColours[1] = colour
            material.gradientPositions = Material.defaultGradientPositions(count: 2, isClamped: false)
            material.gradientMidpoints = Material.defaultGradientMidpoints
            material.gradientCurve = .smooth
            material.gradientEmissions = Array(repeating: 0, count: Material.gradientColourCount)
            material.slopeAmount = 0
        }
        return material
    }

    /// Whether this material matches `preset`'s values closely enough to highlight its button.
    func matches(_ preset: MaterialPreset) -> Bool {
        guard !mask.isEnabled,
              !roughnessDriver.isEnabled,
              !metalDriver.isEnabled,
              !coatDriver.isEnabled,
              abs(roughness - preset.roughness) < 1e-4,
              abs(metal - preset.metal) < 1e-4,
              abs(coat - preset.coat) < 1e-4,
              preset.coat == 0 || abs(coatRoughness - preset.coatRoughness) < 1e-4,
              abs(sheen - preset.sheen) < 1e-4,
              preset.sheen == 0 || (abs(sheenRoughness - preset.sheenRoughness) < 1e-4
                                    && simd_distance(sheenColour, preset.sheenColour) < 1e-3),
              translucency < 1e-4,
              abs(transmission - preset.transmission) < 1e-4,
              preset.transmission == 0 || (abs(ior - preset.ior) < 1e-4 && abs(absorptionDepth - preset.absorptionDepth) < 1e-4),
              abs(subsurface - preset.subsurface) < 1e-4,
              preset.subsurface == 0 || (abs(subsurfaceDepth - preset.subsurfaceDepth) < 1e-4
                                         && subsurfaceAnisotropy < 1e-4) else {
            return false
        }
        guard let colour = preset.colour else { return true }
        return gradientCount == 2
            && gradientSource == .orbit
            && gradientSourceMorph == nil
            && slopeAmount == 0
            && gradientColours.count >= 2
            && simd_distance(gradientColours[0], colour * 0.7) < 1e-3
            && simd_distance(gradientColours[1], colour) < 1e-3
    }
}
