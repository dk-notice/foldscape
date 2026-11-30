/// A base shape part-way towards a second one (step 12b): the shader measures both and blends
/// the distances, (1 − amount) × the fractal's own shape's + amount × `shape`'s, so one shape
/// melts into the other (docs/math.md, "Base shapes").
///
/// The mixer makes one when its two ends have different shape kinds or cut axes, which can't
/// blend setting by setting. Keep Mix can leave one in the current scene.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct ShapeMorph: Codable, Equatable {
    /// The shape being morphed towards.
    var shape: BaseShape
    /// 0 is all the fractal's own shape, 1 all this one; a morph only exists in between.
    var amount: Double
}
