/// One of the scene's lights: the sun or an extra light by its place in `Lighting.lights`
/// (step 23b). What the Light tab shows, the light ball rings and a Light drag moves.
nonisolated enum LightChoice: Hashable {
    case sun
    case extra(Int)

    /// "Sun", "Light 2": how inspector rows and undo names call it.
    var name: String {
        switch self {
        case .sun: "Sun"
        case .extra(let index): "Light \(index + 1)"
        }
    }

    /// "Sun", "2": the Light tab's picker.
    var shortName: String {
        switch self {
        case .sun: "Sun"
        case .extra(let index): "\(index + 1)"
        }
    }
}

nonisolated extension Lighting {
    /// Every light there is, the sun first.
    var choices: [LightChoice] { [.sun] + lights.indices.map { .extra($0) } }

    /// The chosen light, nil for an extra light that isn't there (any more).
    func light(_ choice: LightChoice) -> Light? {
        switch choice {
        case .sun: sun
        case .extra(let index): lights.indices.contains(index) ? lights[index] : nil
        }
    }

    /// "Light 2: upper left, in front", "Local 1: right, in front", "Headlight 1: at the camera":
    /// the Light tab's title for the shown light and the light ball's VoiceOver text.
    func describe(_ choice: LightChoice, seenFrom camera: OrbitCamera) -> String {
        guard let light = light(choice) else { return choice.name }
        return "\(title(of: choice)): \(light.placeName(seenFrom: camera).lowercased())"
    }

    /// The light's name by its kind and place in the list: "Sun", "Light 2", "Local 1",
    /// "Headlight 3".
    func title(of choice: LightChoice) -> String {
        switch light(choice)?.kind {
        case .local: choice.name.replacing("Light", with: "Local")
        case .headlight: choice.name.replacing("Light", with: "Headlight")
        case .directional, nil: choice.name
        }
    }

    /// Replaces the chosen light; an extra light that isn't there is left alone.
    mutating func setLight(_ choice: LightChoice, to light: Light) {
        switch choice {
        case .sun: sun = light
        case .extra(let index): if lights.indices.contains(index) { lights[index] = light }
        }
    }

    /// Changes the chosen light in place, if it's there.
    mutating func changeLight(_ choice: LightChoice, _ change: (inout Light) -> Void) {
        guard var light = light(choice) else { return }
        change(&light)
        setLight(choice, to: light)
    }

    /// The same lighting with only the chosen light on: every other light and the sky at
    /// brightness 0, so the picture shows what that one light adds (Solo, step 23b). No fog: it
    /// takes the sky's colour, so with the sky dark it would black out far surfaces (step 25a).
    /// A light that is switched off is shown as if on (step 71b-2a): soloed, it would
    /// otherwise leave a black picture. The sky and glowing surfaces alone: `LightSource`.
    func soloed(_ choice: LightChoice) -> Lighting {
        var solo = withoutLights(except: choice)
        solo.skyBrightness = 0
        solo.backgroundBrightness = 0
        solo.emissiveMultiplier = 0
        solo.fog.isShown = false
        solo.changeLight(choice) { $0.isOn = true }
        return solo
    }
}

nonisolated extension LightChoice {
    /// The `SettingName` paths of this light's values: the sun's own names, or an extra light's
    /// place in the list ("lights[1]", which covers "lights[1].brightness"). The sun's are also
    /// in the Lights section's `marks:` (`Inspector+Lights.swift`): a new sun setting goes in both.
    var settingPaths: [String] {
        switch self {
        case .sun: ["sunIsOn", "sunAzimuth", "sunElevation", "sunFollowsCamera", "sunSize", "sunBrightness", "sunColour"]
        case .extra(let index): ["lights[\(index)]"]
        }
    }
}

nonisolated extension Lighting {
    /// The first light whose values are among `animated` (`SettingMarks.animated`), when `shown`'s
    /// aren't; nil when `shown` changes in the clip or no light does. With "only animated" on, the
    /// Light tab shows only the shown light's rows, so it moves to one that has some.
    func animatedLight(insteadOf shown: LightChoice, animated: Set<String>) -> LightChoice? {
        func changes(_ choice: LightChoice) -> Bool { SettingMarks.covers(animated, any: choice.settingPaths) }
        return changes(shown) ? nil : choices.first(where: changes)
    }
}
