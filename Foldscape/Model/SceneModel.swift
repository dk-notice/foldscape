/// Everything that defines a picture: the single source of truth that the inspector edits,
/// undo restores, save/load (step 4) writes, and the renderer draws a copy of each frame.
/// Later steps add materials, lights, lens and post settings here.
///
/// Not called `Scene`, which would clash with SwiftUI's `Scene` in the app's entry point.
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct SceneModel: Codable, Equatable {
    var camera = OrbitCamera()
    var fractal = Fractal()
}

// MARK: Loading

nonisolated extension SceneModel {
    /// A section missing from a saved file keeps its defaults: a step-4 file opened after
    /// step 5 adds lights simply gets the default lights.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        camera = try c.decodeIfPresent(OrbitCamera.self, forKey: .camera) ?? OrbitCamera()
        fractal = try c.decodeIfPresent(Fractal.self, forKey: .fractal) ?? Fractal()
    }

    /// Every value made safe to draw. Used on everything loaded from a file.
    func clamped() -> SceneModel {
        SceneModel(camera: camera.clamped(), fractal: fractal.clamped())
    }
}
