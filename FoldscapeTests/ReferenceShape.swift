@testable import Foldscape

// The reference shader's shape and view (reference/shadertoy/kifs_preview.glsl): the default scene
// until step 17b. Tests whose numbers were worked out on it (six octahedral planes, scale 2, the box
// of half-side 1, the camera 2.3 away) start from these instead of today's default.

nonisolated extension Fractal {
    static let reference = Fractal(
        iterations: 11,
        planes: FoldPlane.mengerStyle,
        foldPasses: 1,
        postTransform: FractalTransform(rotation: [0.12 * 180 / .pi, 0, 0.20 * 180 / .pi]),
        scale: 2,
        centre: [1, 1.08, 0.94],
        shape: BaseShape(size: 1))
}

nonisolated extension OrbitCamera {
    static let reference = OrbitCamera(distance: 2.3)
}

nonisolated extension SceneModel {
    /// The reference shape and view in today's light, material and post.
    static let reference = SceneModel(camera: .reference, fractal: .reference)
}
