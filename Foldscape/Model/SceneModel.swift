/// Everything that defines a picture: the single source of truth that the inspector edits,
/// undo restores, save/load (step 4) writes, and the renderer draws a copy of each frame.
///
/// Not called `Scene`, which would clash with SwiftUI's `Scene` in the app's entry point.
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct SceneModel: Codable, Equatable {
    var camera = OrbitCamera()
    var fractal = Fractal()
    /// Where the fractal stands in the world: position, turn, size (step 23c).
    var placement = Placement()
    var lighting = Lighting()
    /// A level ground under the fractal (step 24b); off by default.
    var ground = Ground()
    var material = Material()
    var lens = Lens()
    var post = Post()
}

// MARK: Loading

nonisolated extension SceneModel {
    /// A section missing from a saved file takes its default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        camera = try c.decodeIfPresent(OrbitCamera.self, forKey: .camera) ?? OrbitCamera()
        fractal = try c.decodeIfPresent(Fractal.self, forKey: .fractal) ?? Fractal()
        placement = try c.decodeIfPresent(Placement.self, forKey: .placement) ?? Placement()
        lighting = try c.decodeIfPresent(Lighting.self, forKey: .lighting) ?? Lighting()
        ground = try c.decodeIfPresent(Ground.self, forKey: .ground) ?? Ground()
        material = try c.decodeIfPresent(Material.self, forKey: .material) ?? Material()
        lens = try c.decodeIfPresent(Lens.self, forKey: .lens) ?? Lens()
        post = try c.decodeIfPresent(Post.self, forKey: .post) ?? Post()
    }

    /// Every value made safe to draw. Used on everything loaded from a file.
    ///
    /// A copy with its parts changed, here and in every part's `clamped()` and `blend`, not a new
    /// value from the memberwise initializer: every field has a default, so a field left out of an
    /// initializer call would reset without a build error (step 27d; `EverySettingTests`).
    func clamped() -> SceneModel {
        var scene = self
        scene.camera = camera.clamped()
        scene.fractal = fractal.clamped()
        scene.placement = placement.clamped()
        scene.lighting = lighting.clamped()
        scene.ground = ground.clamped()
        scene.material = material.clamped()
        scene.lens = lens.clamped()
        scene.post = post.clamped()
        return scene
    }
}
