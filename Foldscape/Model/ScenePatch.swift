import Foundation

/// A partial scene edit written as JSON, merged onto a whole scene (the control channel's
/// `patch`, step 65a-2). The patch uses a scene file's own keys and names only what it changes:
/// `{"material":{"roughness":0.2}}` leaves every other value as it was.
///
/// Merging into the scene's own JSON first keeps every setting the patch doesn't name instead of
/// resetting missing fields to their defaults.
nonisolated enum ScenePatch {
    struct PatchError: Error, Equatable, CustomStringConvertible {
        let description: String
        init(_ description: String) { self.description = description }
    }

    /// `scene` with the patch's values written over its own, then clamped like a loaded file.
    /// An object in the patch is merged key by key; anything else (a number, a list such as the
    /// gradient's stops) replaces the scene's value whole. The camera is not a patch's to move,
    /// and a key the scene doesn't have is an error instead of being dropped unseen.
    static func apply(_ json: Data, to scene: SceneModel) throws -> SceneModel {
        let patch = try object(from: json)
        guard patch["camera"] == nil else {
            throw PatchError("patch can't change the camera (use the 'camera' command)")
        }
        return try apply(patch, to: scene)
    }

    /// The patch as read from its JSON text.
    static func object(from json: Data) throws -> [String: Any] {
        guard let patch = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else {
            throw PatchError("patch must be a JSON object, like {\"material\":{\"roughness\":0.2}}")
        }
        return patch
    }

    /// The same for a patch already read, which may name the camera too: a Camera key's edit
    /// (`KeyEdit`) is one, where the live scene's `patch` is not.
    static func apply(_ patch: [String: Any], to scene: SceneModel) throws -> SceneModel {
        // A null would read as a missing key, resetting the named field to its default.
        guard !holdsNull(patch) else {
            throw PatchError("patch can't hold null: give each value it names")
        }
        var merged = merge(patch, onto: try object(for: scene))
        // When a patch changes `gradientCount` or `gradientClamp` on a uniformly spaced ramp
        // without naming `gradientPositions`, drop the old positions so `Material.init(from:)`
        // re-spaces evenly for the new count/mode (matching `Material`'s `didSet`).
        if let matPatch = patch["material"] as? [String: Any],
           matPatch["gradientPositions"] == nil,
           matPatch["gradientCount"] != nil || matPatch["gradientClamp"] != nil,
           scene.material.clamped().hasUniformGradientPositions(forClamped: scene.material.gradientClamp),
           var mergedMaterial = merged["material"] as? [String: Any] {
            mergedMaterial.removeValue(forKey: "gradientPositions")
            merged["material"] = mergedMaterial
        }
        // A light a patch writes is a new one, whose beam is meant: without an aim it would be
        // read as a light from before step 81-1 and opened all round (`Light.init(from:)`).
        if var lighting = merged["lighting"] as? [String: Any],
           (patch["lighting"] as? [String: Any])?["lights"] != nil,
           let lights = lighting["lights"] as? [[String: Any]] {
            lighting["lights"] = lights.map { $0.merging(["aimOffset": [0, 0, 0]]) { written, _ in written } }
            merged["lighting"] = lighting
        }
        // A number too big for a Double arrives as infinity, which JSON can't write: writing it
        // anyway raises an exception no `catch` here would see.
        guard JSONSerialization.isValidJSONObject(merged) else {
            throw PatchError("patch holds a number that is out of range")
        }
        let patched: SceneModel
        do {
            let data = try JSONSerialization.data(withJSONObject: merged)
            patched = try JSONDecoder().decode(SceneModel.self, from: data).clamped()
        } catch let error as DecodingError {
            throw PatchError("patch doesn't fit the scene: \(describe(error))")
        }
        if let unknown = firstKey(of: patch, missingFrom: try object(for: patched), path: "") {
            throw PatchError("unknown key '\(unknown)'")
        }
        // The sections the patch doesn't name are handed back as they were, not as they came
        // through the JSON round trip, so a patch can't disturb what it doesn't mention.
        var result = scene
        if patch["camera"] != nil { result.camera = patched.camera }
        if patch["fractal"] != nil { result.fractal = patched.fractal }
        if patch["placement"] != nil { result.placement = patched.placement }
        if patch["lighting"] != nil { result.lighting = patched.lighting }
        if patch["ground"] != nil { result.ground = patched.ground }
        if patch["material"] != nil { result.material = patched.material }
        if patch["lens"] != nil { result.lens = patched.lens }
        if patch["post"] != nil { result.post = patched.post }
        return result
    }

    private static func object(for scene: SceneModel) throws -> [String: Any] {
        let data = try JSONEncoder().encode(scene)
        return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
    }

    private static func merge(_ patch: [String: Any], onto base: [String: Any]) -> [String: Any] {
        var result = base
        for (key, value) in patch {
            if let inner = value as? [String: Any], let baseInner = base[key] as? [String: Any] {
                result[key] = merge(inner, onto: baseInner)
            } else {
                result[key] = value
            }
        }
        return result
    }

    /// The first key in `patch` (as a dotted path) that the patched scene, written out again,
    /// doesn't have: a misspelling, which the decoder skips without a word. A list's entries
    /// are checked too, each against the scene's entry at the same place (`lighting.lights[1].…`):
    /// clamping keeps a list's order and only cuts its end, and an entry it cut has none to be
    /// checked against.
    private static func firstKey(of patch: [String: Any], missingFrom scene: [String: Any], path: String) -> String? {
        for key in patch.keys.sorted() {
            let here = path.isEmpty ? key : "\(path).\(key)"
            guard let sceneValue = scene[key] else { return here }
            if let missing = firstKey(in: patch[key]!, missingFrom: sceneValue, path: here) {
                return missing
            }
        }
        return nil
    }

    private static func firstKey(in value: Any, missingFrom sceneValue: Any, path: String) -> String? {
        if let inner = value as? [String: Any], let sceneInner = sceneValue as? [String: Any] {
            return firstKey(of: inner, missingFrom: sceneInner, path: path)
        }
        if let list = value as? [Any], let sceneList = sceneValue as? [Any] {
            for (index, (entry, sceneEntry)) in zip(list, sceneList).enumerated() {
                if let missing = firstKey(in: entry, missingFrom: sceneEntry, path: "\(path)[\(index)]") {
                    return missing
                }
            }
        }
        return nil
    }

    private static func holdsNull(_ value: Any) -> Bool {
        if value is NSNull { return true }
        if let object = value as? [String: Any] { return object.values.contains(where: holdsNull) }
        if let list = value as? [Any] { return list.contains(where: holdsNull) }
        return false
    }

    private static func describe(_ error: DecodingError) -> String {
        let context: DecodingError.Context
        switch error {
        case .typeMismatch(_, let c), .valueNotFound(_, let c), .keyNotFound(_, let c), .dataCorrupted(let c):
            context = c
        @unknown default:
            return "\(error)"
        }
        let path = context.codingPath.map { $0.intValue.map { "[\($0)]" } ?? $0.stringValue }.joined(separator: ".")
        return path.isEmpty ? context.debugDescription : "\(path): \(context.debugDescription)"
    }
}
