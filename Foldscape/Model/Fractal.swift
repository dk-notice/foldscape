/// The fractal's settings. Step 2 has only the iteration count; step 3 grows this into the
/// full fractal model (scale, offset, rotations), and step 4 into the editable fold stack.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Fractal: Codable, Equatable {
    /// How many times the folds are applied. Each one adds a level of detail.
    var iterations = 11

    /// 0 is the bare final shape. Past 20 the detail is far below a pixel at any useful distance.
    static let iterationRange: ClosedRange<Int> = 0...20

    mutating func changeIterations(by delta: Int) {
        iterations = min(max(iterations + delta, Self.iterationRange.lowerBound), Self.iterationRange.upperBound)
    }
}
