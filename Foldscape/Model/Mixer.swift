/// The crossfader: the current scene is end A, `b` a stored shape and look, and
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
        /// The timeline tracks this end's parts make up, each with its own weight (`Weights`, step
        /// 39). `MixerWeightTests.theChannelIsItsTracks` checks they hold exactly what `written(into:)`
        /// writes.
        static let tracks: [Track.Name] = [.shape, .surface, .lights, .sky]

        /// Where it came from ("Megastructure", "Current scene"), shown in the mixer.
        var name: String
        var fractal: Fractal
        var material: Material
        var lighting: Lighting
        /// The ground goes with the light: a ground on one end only dissolves in.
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
            if amount <= 0 { return scene }
            if amount >= 1 { return written(into: scene) }
            var mixed = scene
            mixed.fractal = .blend(scene.fractal, fractal, amount)
            mixed.material = .blend(scene.material, material, amount)
            // One view for both ends: B holds no camera or placement.
            let frame = Light.Frame(camera: scene.camera, centre: scene.placement.position)
            mixed.lighting = .blend(scene.lighting, lighting, amount, frames: (frame, frame, frame))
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
    /// Each track's share of `amount`.
    var weights = Weights()

    static let amountRange: ClosedRange<Double> = 0...1

    /// Written out because `encode(to:)` is (it leaves full weights out).
    enum CodingKeys: String, CodingKey { case b, amount, weights }

    /// How far track `track` has moved towards B.
    func share(of track: Track.Name) -> Double { amount * weights[track] }

    /// Whether Swap has anything to exchange: a B, and a track that takes some of it.
    var canSwap: Bool { b != nil && Channel.tracks.contains { weights[$0] > 0 } }

    /// Whether the picture differs from the current scene.
    var isMixing: Bool { b != nil && Channel.tracks.contains { share(of: $0) > 0 } }

    /// The picture: the scene with its shape and look blended towards B, each track by its own
    /// share. The ends are exact (the blend is skipped there): a track at 0 doesn't change at
    /// all, one at 1 is exactly B's.
    func applied(to scene: SceneModel) -> SceneModel {
        guard let b, isMixing else { return scene }
        // Every track at one share (the usual case): one blend, as without weights.
        if weights.areFull { return b.blended(into: scene, amount) }
        // Otherwise each track is taken from a blend at its share; tracks at the same share
        // share one blend.
        var mixed = scene
        var blends: [Double: SceneModel] = [:]
        for track in Channel.tracks {
            let share = share(of: track)
            guard share > 0 else { continue }
            // The halo's settings are Sky's, but it is the sun's, and a blend keeps the lit
            // end's halo where the other end's sun is off (`Lighting.blend`). That holds only
            // while the sun goes the same way: with Lights at another share the sun shown is
            // not the one that blend fades, so the halo blends as between two suns switched
            // alike, straight to B's, which the Sky track reaches at full share anyway.
            if track == .sky, share != self.share(of: .lights) {
                var sunAlike = b
                sunAlike.lighting.sunIsOn = scene.lighting.sunIsOn
                track.copy(from: sunAlike.blended(into: scene, share), into: &mixed)
                continue
            }
            let blend = blends[share] ?? b.blended(into: scene, share)
            blends[share] = blend
            track.copy(from: blend, into: &mixed)
        }
        return mixed
    }

    /// Swap A and B: the scene takes B's parts and B the scene's, and each track's share becomes
    /// 1 − what it was, so the picture stays the same (one exception, at exactly 50 %: a switch
    /// with no in-between takes the other end's value). A track at weight 0 isn't swapped: it
    /// shows A's parts, so A keeps them, B keeps its own, and the weight stays 0. Nil with B
    /// empty or every weight at 0 (`canSwap`).
    func swapped(with scene: SceneModel) -> (scene: SceneModel, mixer: Mixer)? {
        guard let b, canSwap else { return nil }
        let swappedTracks = Channel.tracks.filter { weights[$0] > 0 }
        var edited = scene, newB = b.written(into: scene)
        for track in swappedTracks {
            track.copy(from: newB, into: &edited)
            track.copy(from: scene, into: &newB)
        }

        var next = self
        next.b = Channel(name: "Previous A", from: newB)
        // The new amount is the largest new share, and each weight its share of it. With every
        // weight at 1 that is 1 − amount and weights of 1 (x / x is exactly 1), as without weights.
        let shares = swappedTracks.map { 1 - share(of: $0) }
        next.amount = shares.max() ?? 1 - amount
        for (track, share) in zip(swappedTracks, shares) {
            next.weights[track] = next.amount > 0 ? share / next.amount : 1
        }
        return (edited, next)
    }
}

// MARK: Loading

nonisolated extension Mixer {
    /// A field missing from a saved file keeps its default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        b = try c.decodeIfPresent(Channel.self, forKey: .b)
        amount = try c.decodeIfPresent(Double.self, forKey: .amount) ?? 0
        weights = try c.decodeIfPresent(Weights.self, forKey: .weights) ?? Weights()
    }

    /// Weights all at 1 aren't written, so a file without per-track weights reads as before.
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(b, forKey: .b)
        try c.encode(amount, forKey: .amount)
        if !weights.areFull { try c.encode(weights, forKey: .weights) }
    }

    func clamped() -> Mixer {
        var mixer = self
        mixer.b = b?.clamped()
        mixer.amount = amount.clamped(to: Self.amountRange)
        mixer.weights = weights.clamped()
        return mixer
    }
}

nonisolated extension Mixer.Channel {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "B"
        fractal = try c.decodeIfPresent(Fractal.self, forKey: .fractal) ?? Fractal()
        material = try c.decodeIfPresent(Material.self, forKey: .material) ?? Material()
        lighting = try c.decodeIfPresent(Lighting.self, forKey: .lighting) ?? Lighting()
        ground = try c.decodeIfPresent(Ground.self, forKey: .ground) ?? Ground()
    }
}
