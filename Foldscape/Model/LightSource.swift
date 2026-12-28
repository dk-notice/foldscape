/// One row of the Light Stack (step 71b-2a): a light, the sky's light, or the light glowing
/// surfaces give. What Solo shows alone and what the stack's brightness tiles and the halve
/// and double buttons work on.
nonisolated enum LightSource: Hashable {
    case light(LightChoice)
    case sky
    case emissive
}

nonisolated extension Lighting {
    /// The row's name in the stack and in the picture's Solo notice: "Sun", "Local 1",
    /// "Light 2", "Headlight" (numbered only when an older file holds several), "Sky",
    /// "Emissive".
    func name(of source: LightSource) -> String {
        switch source {
        case .light(let choice):
            guard light(choice)?.kind == .headlight,
                  lights.count(where: { $0.kind == .headlight }) == 1 else { return title(of: choice) }
            return "Headlight"
        case .sky: return "Sky"
        case .emissive: return "Emissive"
        }
    }

    /// Whether the row's switch is on. False for a light that isn't there.
    func isOn(_ source: LightSource) -> Bool {
        switch source {
        case .light(let choice): light(choice)?.isOn ?? false
        case .sky: skyIsOn
        case .emissive: emissiveIsOn
        }
    }

    /// How bright the row is, whether it is on or off: a light's own Brightness, the sky's, or
    /// the Emissive multiplier. Nil for a light that isn't there.
    func brightness(of source: LightSource) -> Double? {
        switch source {
        case .light(let choice): light(choice)?.brightness
        case .sky: skyBrightness
        case .emissive: emissiveMultiplier
        }
    }

    /// The row's brightness times `factor` (the stack's halve and double), kept inside what its
    /// number box takes.
    mutating func scaleBrightness(of source: LightSource, by factor: Double) {
        switch source {
        case .light(let choice):
            changeLight(choice) {
                $0.brightness *= factor
                $0 = $0.clamped()
            }
        case .sky:
            skyBrightness = (skyBrightness * factor).clamped(to: Self.skyBrightnessRange)
        case .emissive:
            emissiveMultiplier = (emissiveMultiplier * factor).clamped(to: Self.emissiveMultiplierRange)
        }
    }

    /// The same lighting with only that row's light in the picture (Solo). A row is shown
    /// even when it is switched off: asked for alone, a black picture would say nothing. The
    /// sky alone keeps the fog and the backdrop, which are the sky's; glowing surfaces alone
    /// are seen against black.
    func soloed(_ source: LightSource) -> Lighting {
        switch source {
        case .light(let choice):
            return soloed(choice)
        case .sky:
            var solo = withoutLights(except: nil)
            solo.emissiveMultiplier = 0
            solo.skyIsOn = true
            return solo
        case .emissive:
            var solo = withoutLights(except: nil)
            solo.skyBrightness = 0
            solo.backgroundBrightness = 0
            solo.fog.isShown = false
            solo.emissiveIsOn = true
            return solo
        }
    }

    /// Every light but `kept` at brightness 0, the sun among them.
    func withoutLights(except kept: LightChoice?) -> Lighting {
        var dark = self
        if kept != .sun { dark.sunBrightness = 0 }
        for index in dark.lights.indices where kept != .extra(index) {
            dark.lights[index].brightness = 0
        }
        return dark
    }
}
