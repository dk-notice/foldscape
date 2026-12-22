import Foundation

/// A partial scene edit written as JSON, merged onto a whole scene (the control channel's
/// `patch`, step 65a-2). The patch uses a scene file's own keys and names only what it changes:
/// `{"material":{"roughness":0.2}}` leaves every other value as it was.
///
/// A hand-written partial scene *file* is a trap, because a section missing from a file takes
/// what older files meant (`forOlderFiles`), not the scene's current values. Merging into the
/// scene's own JSON first avoids that: the decoder always sees every key.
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
        guard let patch = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else {
            throw PatchError("patch must be a JSON object, like {\"material\":{\"roughness\":0.2}}")
        }
        guard patch["camera"] == nil else {
            throw PatchError("patch can't change the camera (use the 'camera' command)")
        }
        // A null would read as a missing key, and a missing key takes what older files meant
        // (`forOlderFiles`) or a default: the unseen reset a patch exists to avoid.
        guard !holdsNull(patch) else {
            throw PatchError("patch can't hold null: give each value it names")
        }
        let merged = merge(patch, onto: try object(for: scene))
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
    /// doesn't have: a misspelling, which the decoder skips without a word.
    private static func firstKey(of patch: [String: Any], missingFrom scene: [String: Any], path: String) -> String? {
        for key in patch.keys.sorted() {
            let value = patch[key]!
            let here = path.isEmpty ? key : "\(path).\(key)"
            guard let sceneValue = scene[key] else { return here }
            if let inner = value as? [String: Any], let sceneInner = sceneValue as? [String: Any],
               let missing = firstKey(of: inner, missingFrom: sceneInner, path: here) {
                return missing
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
