/// Everything that defines a picture: the single source of truth that the inspector edits,
/// undo restores, save/load (step 4) writes, and the renderer draws a copy of each frame.
///
/// Not called `Scene`, which would clash with SwiftUI's `Scene` in the app's entry point.
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct SceneModel: Codable, Equatable {
    var camera = OrbitCamera()
    var fractal = Fractal()
    var lighting = Lighting()
    var material = Material()
    var lens = Lens()
    var post = Post()
}

// MARK: Loading

nonisolated extension SceneModel {
    /// A section missing from a saved file keeps its defaults: a step 4 file (no lighting,
    /// no material) opens with the reference's light and sandstone, and a file from before
    /// step 8 with a pinhole lens, one from before step 9 with the old look.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        camera = try c.decodeIfPresent(OrbitCamera.self, forKey: .camera) ?? OrbitCamera()
        fractal = try c.decodeIfPresent(Fractal.self, forKey: .fractal) ?? Fractal()
        lighting = try c.decodeIfPresent(Lighting.self, forKey: .lighting) ?? Lighting()
        material = try c.decodeIfPresent(Material.self, forKey: .material) ?? Material()
        lens = try c.decodeIfPresent(Lens.self, forKey: .lens) ?? Lens()
        post = try c.decodeIfPresent(Post.self, forKey: .post) ?? Post()
    }

    /// Every value made safe to draw. Used on everything loaded from a file.
    func clamped() -> SceneModel {
        SceneModel(camera: camera.clamped(), fractal: fractal.clamped(),
                   lighting: lighting.clamped(), material: material.clamped(), lens: lens.clamped(),
                   post: post.clamped())
    }
}
