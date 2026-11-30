import simd

/// Blending two settings of the same kind: t = 0 gives the first, t = 1 the second. The mixer
/// (step 12a) blends the current scene with B this way; the timeline (12c) will blend neighbouring
/// keys. The result is an ordinary model value, so the renderer never knows a blend happened.
///
/// The rules (docs/plan.md, step 12): numbers and linear-light colours straight; orientation angles
/// the short way round; plane normals averaged and rescaled; whole numbers rounded; switches that
/// can't blend change at the halfway point. Every result lies between its two ends, so it stays
/// inside the ranges `clamped()` allows.
nonisolated enum Blend {
    static func value(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

    static func vector(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ t: Double) -> SIMD3<Double> {
        a + (b - a) * t
    }

    /// The short way round: 170° to −170° passes through 180°, not 0. The result is in −180…180.
    static func angle(_ a: Double, _ b: Double, _ t: Double) -> Double {
        remainder(a + remainder(b - a, 360) * t, 360)
    }

    static func angles(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ t: Double) -> SIMD3<Double> {
        SIMD3(angle(a.x, b.x, t), angle(a.y, b.y, t), angle(a.z, b.z, t))
    }

    static func whole(_ a: Int, _ b: Int, _ t: Double) -> Int {
        Int(value(Double(a), Double(b), t).rounded())
    }

    /// Settings with no in-between (a shape kind, an axis): the nearer end.
    static func choice<T>(_ a: T, _ b: T, _ t: Double) -> T { t < 0.5 ? a : b }

    /// Two unit vectors: their weighted average, rescaled to length 1. For the small turns between
    /// similar planes this is close to moving along the great circle (slerp). Exactly opposite
    /// normals have no average; the nearer end is taken.
    static func direction(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ t: Double) -> SIMD3<Double> {
        let mix = vector(a, b, t)
        let length = simd_length(mix)
        return length > 1e-6 ? mix / length : choice(a, b, t)
    }
}

// MARK: The fractal

nonisolated extension Fractal {
    static func blend(_ a: Fractal, _ b: Fractal, _ t: Double) -> Fractal {
        var mix = a
        mix.iterations = Blend.whole(a.iterations, b.iterations, t)
        // The shorter list repeats its last plane: folding through the same plane again right
        // after it mirrors nothing (every point is already in front), so that end looks exactly
        // as before while the extra planes turn smoothly into the other end's.
        let count = max(a.planes.count, b.planes.count)
        let planesA = a.planes.padded(to: count), planesB = b.planes.padded(to: count)
        mix.planes = (0..<count).map {
            FoldPlane(normal: Blend.direction(planesA[$0].normal, planesB[$0].normal, t))
        }
        // More passes only matter where a pass still mirrors something; fewer could leave
        // points unsorted halfway through.
        mix.foldPasses = max(a.foldPasses, b.foldPasses)
        mix.preTransform = .blend(a.preTransform, b.preTransform, t)
        // A rate (degrees per iteration), not an orientation: straight, never wrapped.
        mix.rotationStep = Blend.vector(a.rotationStep, b.rotationStep, t)
        // A side without Fold twice counts as folding twice with no shift: for planes that sort
        // every point in one go (all the symmetries) the second fold then does nothing. With
        // neither folding twice the stored shifts blend as they are, so Keep Mix doesn't lose them.
        mix.foldsTwice = a.foldsTwice || b.foldsTwice
        let usesShift = mix.foldsTwice
        mix.shiftBetweenFolds = Blend.vector(a.foldsTwice || !usesShift ? a.shiftBetweenFolds : .zero,
                                             b.foldsTwice || !usesShift ? b.shiftBetweenFolds : .zero, t)
        mix.postTransform = .blend(a.postTransform, b.postTransform, t)
        mix.scale = Blend.value(a.scale, b.scale, t)
        mix.centre = Blend.vector(a.centre, b.centre, t)
        mix.shape = .blend(a.shape, b.shape, t)
        return mix
    }
}

private nonisolated extension Array where Element == FoldPlane {
    func padded(to count: Int) -> [FoldPlane] {
        guard let last else { return self }
        return self + Array(repeating: last, count: count - self.count)
    }
}

nonisolated extension FractalTransform {
    static func blend(_ a: FractalTransform, _ b: FractalTransform, _ t: Double) -> FractalTransform {
        FractalTransform(rotation: Blend.angles(a.rotation, b.rotation, t),
                         translation: Blend.vector(a.translation, b.translation, t))
    }
}

nonisolated extension BaseShape {
    /// Two shapes of one kind (and cut axis) blend their sizes. Different kinds switch at the
    /// halfway point until step 12b morphs between their distances.
    static func blend(_ a: BaseShape, _ b: BaseShape, _ t: Double) -> BaseShape {
        guard a.kind == b.kind, a.cutAxis == b.cutAxis else { return Blend.choice(a, b, t) }
        var mix = a
        mix.size = Blend.value(a.size, b.size, t)
        mix.thickness = Blend.value(a.thickness, b.thickness, t)
        mix.rounding = Blend.value(a.rounding, b.rounding, t)
        mix.cutRadius = Blend.value(a.cutRadius, b.cutRadius, t)
        return mix
    }
}

// MARK: The look

nonisolated extension Material {
    static func blend(_ a: Material, _ b: Material, _ t: Double) -> Material {
        // Clamped first so both colour lists have every plane's colour.
        let a = a.clamped(), b = b.clamped()
        var mix = a
        mix.dark = Blend.vector(a.dark, b.dark, t)
        mix.light = Blend.vector(a.light, b.light, t)
        mix.top = Blend.vector(a.top, b.top, t)
        mix.planeColours = zip(a.planeColours, b.planeColours).map { Blend.vector($0, $1, t) }
        mix.foldAmount = Blend.value(a.foldAmount, b.foldAmount, t)
        mix.foldDetail = Blend.value(a.foldDetail, b.foldDetail, t)
        mix.slopeAmount = Blend.value(a.slopeAmount, b.slopeAmount, t)
        mix.slopeAngle = Blend.value(a.slopeAngle, b.slopeAngle, t)
        return mix
    }
}

nonisolated extension Lighting {
    static func blend(_ a: Lighting, _ b: Lighting, _ t: Double) -> Lighting {
        var mix = a
        mix.sunAzimuth = Blend.angle(a.sunAzimuth, b.sunAzimuth, t)
        mix.sunElevation = Blend.value(a.sunElevation, b.sunElevation, t)
        mix.sunSize = Blend.value(a.sunSize, b.sunSize, t)
        mix.sunBrightness = Blend.value(a.sunBrightness, b.sunBrightness, t)
        mix.sunColour = Blend.vector(a.sunColour, b.sunColour, t)
        mix.skyBrightness = Blend.value(a.skyBrightness, b.skyBrightness, t)
        mix.skyHorizon = Blend.vector(a.skyHorizon, b.skyHorizon, t)
        mix.skyZenith = Blend.vector(a.skyZenith, b.skyZenith, t)
        mix.bounces = Blend.whole(a.bounces, b.bounces, t)
        return mix
    }
}
