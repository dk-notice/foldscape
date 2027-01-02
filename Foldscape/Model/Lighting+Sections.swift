import Foundation

// The Light tab's Lights, Sky Light, Backdrop and Global sections and World's Fog each reset
// their own part of the lighting (step 34d; step 71-1 split Sky in three). Each section lists
// its settings here, so a new setting left out of all of them is
// reset by none: `EverySettingTests` catches that, and a setting listed twice.

nonisolated extension Lighting {
    /// The sections that reset a part of the lighting.
    enum Section: CaseIterable {
        /// The sun (its color too); the extra lights go.
        case lights
        /// The light the sky gives: its brightness and colors, and the sun's halo in it.
        case sky
        /// The separate backdrop's brightness and colors; whether there is one is kept, as
        /// whether the fog shows is.
        case backdrop
        /// What holds for every light at once: Bounces and the emissive multiplier.
        case global
        /// Every fog setting but the switch: whether the fog shows is kept, as the other shown/hidden parts' are.
        case fog
    }

    /// This lighting with one section's settings at their defaults and the rest kept.
    func withDefaults(_ section: Section) -> Lighting {
        var lighting = self
        lighting.take(section, from: Lighting())
        return lighting
    }

    private mutating func take(_ section: Section, from other: Lighting) {
        switch section {
        case .lights:
            sun = other.sun
            lights = other.lights
        case .sky:
            skyIsOn = other.skyIsOn
            skyBrightness = other.skyBrightness
            skyHorizon = other.skyHorizon
            skyZenith = other.skyZenith
            skyBelowAmount = other.skyBelowAmount
            skyBelow = other.skyBelow
            haloStrength = other.haloStrength
            haloSize = other.haloSize
        case .backdrop:
            backgroundBrightness = other.backgroundBrightness
            backgroundHorizon = other.backgroundHorizon
            backgroundZenith = other.backgroundZenith
            backgroundRadial = other.backgroundRadial
            backgroundRadialSize = other.backgroundRadialSize
        case .global:
            emissiveIsOn = other.emissiveIsOn
            emissiveMultiplier = other.emissiveMultiplier
            bounces = other.bounces
        case .fog:
            let isShown = fog.isShown
            fog = other.fog
            fog.isShown = isShown
        }
    }
}
