import Foundation

/// The timeline's track list as data: every setting of `SceneModel`, where it lives
/// and which track holds it. A track's keys copy, compare, save and load exactly these settings,
/// so a setting is animated with its track and nowhere else. `TrackTests` checks that every
/// setting is in exactly one track; a setting added to the model fails it until it is listed.
///
/// Settings are whole parts (`camera`, `fractal`) except in `Lighting`, which two tracks share:
/// the sun and extra lights are Lights, the sky, halo, bounces and fog are Sky (with the ground).
/// `name` is the setting's key in a saved track key, the same as its key in the scene's JSON.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct TrackSetting: Sendable {
    let name: String
    let track: Track.Name
    /// Writes this setting of the first scene into the second.
    let copy: @Sendable (SceneModel, inout SceneModel) -> Void
    let isEqual: @Sendable (SceneModel, SceneModel) -> Bool
    let encode: @Sendable (SceneModel, inout KeyedEncodingContainer<TrackSetting.FileKey>) throws -> Void
    /// Reads the setting into the scene if the key holds it; a missing one keeps the scene's value.
    let decode: @Sendable (KeyedDecodingContainer<TrackSetting.FileKey>, inout SceneModel) throws -> Void

    init<Value: Codable & Equatable & Sendable>(_ name: String, _ track: Track.Name,
                                                _ path: WritableKeyPath<SceneModel, Value> & Sendable) {
        self.name = name
        self.track = track
        copy = { source, target in target[keyPath: path] = source[keyPath: path] }
        isEqual = { a, b in a[keyPath: path] == b[keyPath: path] }
        encode = { scene, container in try container.encode(scene[keyPath: path], forKey: FileKey(name)) }
        decode = { container, scene in
            if let value = try container.decodeIfPresent(Value.self, forKey: FileKey(name)) {
                scene[keyPath: path] = value
            }
        }
    }

    /// Every setting, grouped by track in the order of `Track.Name`.
    static let all: [TrackSetting] = [
        TrackSetting("camera", .camera, \.camera),
        TrackSetting("placement", .placement, \.placement),
        TrackSetting("fractal", .shape, \.fractal),
        TrackSetting("material", .surface, \.material),
        TrackSetting("sunIsOn", .lights, \.lighting.sunIsOn),
        TrackSetting("sunAzimuth", .lights, \.lighting.sunAzimuth),
        TrackSetting("sunElevation", .lights, \.lighting.sunElevation),
        TrackSetting("sunSize", .lights, \.lighting.sunSize),
        TrackSetting("sunBrightness", .lights, \.lighting.sunBrightness),
        TrackSetting("sunColour", .lights, \.lighting.sunColour),
        TrackSetting("sunFollowsCamera", .lights, \.lighting.sunFollowsCamera),
        TrackSetting("lights", .lights, \.lighting.lights),
        TrackSetting("skyIsOn", .sky, \.lighting.skyIsOn),
        TrackSetting("skyBrightness", .sky, \.lighting.skyBrightness),
        TrackSetting("skyHorizon", .sky, \.lighting.skyHorizon),
        TrackSetting("skyZenith", .sky, \.lighting.skyZenith),
        TrackSetting("skyBelowAmount", .sky, \.lighting.skyBelowAmount),
        TrackSetting("skyBelow", .sky, \.lighting.skyBelow),
        TrackSetting("separateBackground", .sky, \.lighting.separateBackground),
        TrackSetting("backgroundBrightness", .sky, \.lighting.backgroundBrightness),
        TrackSetting("backgroundHorizon", .sky, \.lighting.backgroundHorizon),
        TrackSetting("backgroundZenith", .sky, \.lighting.backgroundZenith),
        TrackSetting("backgroundRadial", .sky, \.lighting.backgroundRadial),
        TrackSetting("backgroundRadialSize", .sky, \.lighting.backgroundRadialSize),
        TrackSetting("emissiveIsOn", .sky, \.lighting.emissiveIsOn),
        TrackSetting("emissiveMultiplier", .sky, \.lighting.emissiveMultiplier),
        TrackSetting("haloStrength", .sky, \.lighting.haloStrength),
        TrackSetting("haloSize", .sky, \.lighting.haloSize),
        TrackSetting("bounces", .sky, \.lighting.bounces),
        TrackSetting("fog", .sky, \.lighting.fog),
        TrackSetting("ground", .sky, \.ground),
        TrackSetting("lens", .lens, \.lens),
        TrackSetting("post", .post, \.post),
    ]

    /// The track holding a saved-value path in `SettingName`'s form: its first name is a
    /// setting's ("camera.yaw" → Camera, "lights[1].colour" → Lights, "fog" → Sky). Nil for a
    /// path that names no setting.
    static func track(of path: String) -> Track.Name? {
        let head = path.prefix { $0 != "." && $0 != "[" }
        return all.first { $0.name == head }?.track
    }

    /// A key in a saved file that is any string: a setting's or a track's name.
    struct FileKey: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(_ string: String) { stringValue = string }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }
}
