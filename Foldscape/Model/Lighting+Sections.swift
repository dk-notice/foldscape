import Foundation

// The Light tab's Lights, Sky and Fog sections each reset their own part of the lighting
// (step 34d). Each section lists its settings here, so a new setting left out of all of them is
// reset by none: `EverySettingTests` catches that, and a setting listed twice.

nonisolated extension Lighting {
    /// The Light tab's sections that reset a part of the lighting.
    enum Section: CaseIterable {
        /// The sun (its color too); the extra lights go.
        case lights
        /// The sky's brightness and colors, the halo and Bounces.
        case sky
        /// Distance and Hug ground; whether the fog shows is kept, as the other shown/hidden parts' are.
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
            skyBrightness = other.skyBrightness
            skyHorizon = other.skyHorizon
            skyZenith = other.skyZenith
            separateBackground = other.separateBackground
            backgroundBrightness = other.backgroundBrightness
            backgroundHorizon = other.backgroundHorizon
            backgroundZenith = other.backgroundZenith
            emissiveMultiplier = other.emissiveMultiplier
            haloStrength = other.haloStrength
            haloSize = other.haloSize
            bounces = other.bounces
        case .fog:
            let isShown = fog.isShown
            fog = other.fog
            fog.isShown = isShown
        }
    }
}
