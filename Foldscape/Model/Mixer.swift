/// The crossfader (step 12a): the current scene is end A, `b` a stored shape and look, and
/// `amount` how far the picture has moved from A towards B. The inspector always edits A; the
/// picture shows `applied(to:)`. Keep Mix makes the blend the new A.
///
/// Saved in scene files beside the scene, not inside it (`SceneFile`), so the renderer only
/// ever receives one ordinary picture. Undoable like the fractal.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Mixer: Codable, Equatable {
    /// What end B holds: the parts of a scene that make the shape and its look. The camera, lens and
    /// post stay the current scene's, so mixing never moves the view.
    struct Channel: Codable, Equatable {
        /// Where it came from ("Megastructure", "Current scene"), shown in the mixer.
        var name: String
        var fractal: Fractal
        var material: Material
        var lighting: Lighting
        /// The ground goes with the light (step 24b): a ground on one end only dissolves in.
        var ground: Ground

        init(name: String, from scene: SceneModel) {
            self.name = name
            fractal = scene.fractal
            material = scene.material
            lighting = scene.lighting
            ground = scene.ground
        }

        /// `scene` with this end's parts in place of its own: the picture at B, and what Swap makes
        /// the scene. With `init(name:from:)` the one list of what B carries; a scene part in
        /// neither stays A's (`EverySettingTests` holds the list of those).
        func written(into scene: SceneModel) -> SceneModel {
            var scene = scene
            scene.fractal = fractal
            scene.material = material
            scene.lighting = lighting
            scene.ground = ground
            return scene
        }

        /// This end blended from `scene`'s own parts towards B's; the view is `scene`'s at both ends.
        func blended(into scene: SceneModel, _ amount: Double) -> SceneModel {
            var mixed = scene
            mixed.fractal = .blend(scene.fractal, fractal, amount)
            mixed.material = .blend(scene.material, material, amount)
            let yaw = scene.camera.yaw
            mixed.lighting = .blend(scene.lighting, lighting, amount, cameraYaws: (yaw, yaw, yaw))
            mixed.ground = .blend(scene.ground, ground, amount)
            return mixed
        }

        func clamped() -> Channel {
            var channel = self
            channel.fractal = fractal.clamped()
            channel.material = material.clamped()
            channel.lighting = lighting.clamped()
            channel.ground = ground.clamped()
            return channel
        }
    }

    /// Empty until something is put there; an empty mixer leaves the scene as it is.
    var b: Channel?
    /// 0 is all A, 1 all B.
    var amount: Double = 0

    static let amountRange: ClosedRange<Double> = 0...1

    /// Whether the picture differs from the current scene.
    var isMixing: Bool { b != nil && amount > 0 }

    /// The picture: the scene with its shape and look blended towards B. The ends are exact (the
    /// blend is skipped there): at 0 nothing at all changes, at 1 it is exactly B.
    func applied(to scene: SceneModel) -> SceneModel {
        guard let b, amount > 0 else { return scene }
        return amount >= 1 ? b.written(into: scene) : b.blended(into: scene, amount)
    }
}

// MARK: Loading

nonisolated extension Mixer {
    /// A field missing from a saved file keeps its default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        b = try c.decodeIfPresent(Channel.self, forKey: .b)
        amount = try c.decodeIfPresent(Double.self, forKey: .amount) ?? 0
    }

    func clamped() -> Mixer {
        var mixer = self
        mixer.b = b?.clamped()
        mixer.amount = amount.clamped(to: Self.amountRange)
        return mixer
    }
}

nonisolated extension Mixer.Channel {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "B"
        fractal = try c.decodeIfPresent(Fractal.self, forKey: .fractal) ?? Fractal()
        material = try c.decodeIfPresent(Material.self, forKey: .material) ?? .forOlderFiles
        lighting = try c.decodeIfPresent(Lighting.self, forKey: .lighting) ?? .forOlderFiles
        ground = try c.decodeIfPresent(Ground.self, forKey: .ground) ?? Ground()
    }
}
