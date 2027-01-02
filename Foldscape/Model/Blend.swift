import simd

/// Blending two settings of the same kind: t = 0 gives the first, t = 1 the second. The mixer
/// (step 12a) blends the current scene with B this way; the timeline (12d) blends neighbouring
/// keys. The result is an ordinary model value, so the renderer never knows a blend happened.
///
/// The rules (docs/features/mixer.md): numbers and linear-light colours straight; orientation angles
/// the short way round; plane normals averaged and rescaled; whole numbers rounded; switches that
/// can't blend change at the halfway point; different base shapes morph (step 12b). Every result
/// lies between its two ends, so it stays inside the ranges `clamped()` allows.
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

    /// A size or distance on a log scale, so ½ to 2 passes 1 at halfway. Equal ends stay exactly as
    /// they are (exp(log(x)) can miss x by a bit). Non-positive inputs fall back to linear blending.
    static func logScale(_ a: Double, _ b: Double, _ t: Double) -> Double {
        guard a > 0, b > 0 else { return value(a, b, t) }
        return a == b ? a : exp(value(log(a), log(b), t))
    }

    /// A part that can be off (fog, ground): shown at both ends, `bothShown` blends it. Shown
    /// at one end only, that end's part comes in (or goes) with the blend, its `fade` value (amount
    /// or strength) scaled towards 0 at the other end, so it never pops. Off at both, it stays off
    /// and its stored values blend the same way, so Swap A and B keeps them and Keep Mix stores
    /// the mix.
    static func fading<T>(_ a: T, _ b: T, _ t: Double, isShown: KeyPath<T, Bool>,
                          fade: WritableKeyPath<T, Double>, bothShown: () -> T) -> T {
        if t <= 0 { return a }
        if t >= 1 { return b }
        switch (a[keyPath: isShown], b[keyPath: isShown]) {
        case (true, true), (false, false):
            return bothShown()
        case (true, false):
            var mix = a
            mix[keyPath: fade] *= 1 - t
            return mix
        case (false, true):
            var mix = b
            mix[keyPath: fade] *= t
            return mix
        }
    }

    /// A setting that only counts while its switch is on (a fold's radii, a 4D angle): an end with
    /// the switch off stands in as `off`, the value that does nothing, so the effect grows in
    /// from nothing instead of popping. Switched alike at both ends (on, or off: stored values
    /// show nowhere), the two blend as they are, so Keep Mix doesn't lose them.
    static func gated<T>(_ a: T, _ b: T, _ t: Double, aOn: Bool, bOn: Bool, off: T,
                         with blend: (T, T, Double) -> T) -> T {
        if aOn == bOn { return blend(a, b, t) }
        return aOn ? blend(a, off, t) : blend(off, b, t)
    }

    /// A setting with no value that does nothing (a fold's limit, a ripple's size): used at one
    /// end only, that end's is kept whole; used at both or neither, the two blend.
    static func activeSide<T>(_ a: T, _ b: T, _ t: Double, aOn: Bool, bOn: Bool,
                              with blend: (T, T, Double) -> T) -> T {
        aOn == bOn ? blend(a, b, t) : (aOn ? a : b)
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

nonisolated extension Placement {
    /// Position straight; the turn as one rotation the shortest way round (blending the three
    /// angles one by one can tumble through turns neither end has); size on a log scale, so ½ to 2
    /// passes 1 at halfway. Equal ends stay exactly as they are.
    static func blend(_ a: Placement, _ b: Placement, _ t: Double) -> Placement {
        if t <= 0 { return a }
        if t >= 1 { return b }
        var mix = a
        mix.position = Blend.vector(a.position, b.position, t)
        if a.rotation != b.rotation {
            mix.rotation = Rotation.degrees(of: simd_slerp(Rotation.quaternion(degrees: a.rotation),
                                                           Rotation.quaternion(degrees: b.rotation), t))
        }
        mix.size = Blend.logScale(a.size, b.size, t)
        return mix
    }
}

nonisolated extension Fractal {
    static func blend(_ a: Fractal, _ b: Fractal, _ t: Double) -> Fractal {
        if t <= 0 { return a }
        if t >= 1 { return b }
        var mix = a
        mix.iterations = Blend.whole(a.iterations, b.iterations, t)
        mix.planes = Self.blendPlanes(a.planes, b.planes, t)
        // More passes only matter where a pass still mirrors something; fewer could leave
        // points unsorted halfway through.
        mix.foldPasses = max(a.foldPasses, b.foldPasses)
        mix.preTransform = .blend(a.preTransform, b.preTransform, t)
        // A rate (degrees per iteration), not an orientation: straight, never wrapped.
        mix.rotationStep = Blend.vector(a.rotationStep, b.rotationStep, t)
        // A side without Mid-fold (`foldsTwice`) counts as Repeat-all with no shift or rotation
        // (for Repeat-all on symmetric planes the second fold is a no-op; Split planes is a discrete
        // topology change like Box/Menger fold). With neither on, stored values blend so Keep Mix preserves them.
        mix.foldsTwice = a.foldsTwice || b.foldsTwice
        mix.shiftBetweenFolds = Blend.gated(a.shiftBetweenFolds, b.shiftBetweenFolds, t,
                                            aOn: a.foldsTwice, bOn: b.foldsTwice, off: .zero, with: Blend.vector)
        mix.rotateBetweenFolds = Blend.gated(a.rotateBetweenFolds, b.rotateBetweenFolds, t,
                                             aOn: a.foldsTwice, bOn: b.foldsTwice, off: .zero, with: Blend.angles)
        // An end that splits against one that doesn't (Mid-fold off, or Repeat all, whose 0
        // means "no split") keeps its number: one change of shape as the mix leaves the other
        // end, not one per plane on the way (step 69b-2).
        let aSplits = a.foldsTwice && a.midFoldSplit > 0, bSplits = b.foldsTwice && b.midFoldSplit > 0
        let rawSplit = aSplits != bSplits
            ? (aSplits ? a.midFoldSplit : b.midFoldSplit)
            : Blend.activeSide(a.midFoldSplit, b.midFoldSplit, t,
                               aOn: a.foldsTwice, bOn: b.foldsTwice, with: Blend.whole)
        mix.midFoldSplit = rawSplit.clamped(to: 0...max(mix.planes.count - 1, 0))
        // Shared Menger/Box/Sphere parameters also serve active Hybrid Schedule detail iterations,
        // so check whether each end actually runs each fold in either stage.
        let aUsesMenger = a.mengerFold || (a.schedule.isEnabled && a.schedule.mengerFold)
        let bUsesMenger = b.mengerFold || (b.schedule.isEnabled && b.schedule.mengerFold)
        mix.mengerFold = a.mengerFold || b.mengerFold
        mix.mengerOffset = Blend.activeSide(a.mengerOffset, b.mengerOffset, t,
                                            aOn: aUsesMenger, bOn: bUsesMenger, with: Blend.value)
        // The box fold has no setting that does nothing, so it is on if either end has it, at the
        // limit of the end(s) that use it, as Menger fold is.
        let aUsesBox = a.boxFold || (a.schedule.isEnabled && a.schedule.boxFold)
        let bUsesBox = b.boxFold || (b.schedule.isEnabled && b.schedule.boxFold)
        mix.boxFold = a.boxFold || b.boxFold
        mix.boxFoldLimit = Blend.activeSide(a.boxFoldLimit, b.boxFoldLimit, t,
                                            aOn: aUsesBox, bOn: bUsesBox, with: Blend.value)
        // A side without the sphere fold (main or detail) counts as one with both radii 0, which
        // turns nothing inside out: the fold grows in smoothly from nothing. With neither using it,
        // the stored radii blend as they are, so Keep Mix doesn't lose them. Main and detail share
        // the radii, so main only at one end and detail only at the other can't both start from 0:
        // the radii blend, and each stage's fold comes on at full size as the blend leaves an end.
        let aUsesSphere = a.sphereFold || (a.schedule.isEnabled && a.schedule.sphereFold)
        let bUsesSphere = b.sphereFold || (b.schedule.isEnabled && b.schedule.sphereFold)
        mix.sphereFold = a.sphereFold || b.sphereFold
        mix.sphereInnerRadius = Blend.gated(a.sphereInnerRadius, b.sphereInnerRadius, t,
                                            aOn: aUsesSphere, bOn: bUsesSphere, off: 0, with: Blend.value)
        mix.sphereOuterRadius = Blend.gated(a.sphereOuterRadius, b.sphereOuterRadius, t,
                                            aOn: aUsesSphere, bOn: bUsesSphere, off: 0, with: Blend.value)
        mix.postTransform = .blend(a.postTransform, b.postTransform, t)
        mix.scale = Blend.value(a.scale, b.scale, t)
        mix.foldSmoothness = Blend.value(a.foldSmoothness, b.foldSmoothness, t)
        mix.centre = Blend.vector(a.centre, b.centre, t)
        // When both ends place their scaling centre inside their own folded wedge, linear
        // interpolation can drag it behind a blended plane (collapsing the attractor at 50 %,
        // e.g. Default Icosahedral → Sierpinski Octahedron). Folding it through the blended
        // planes keeps it inside the wedge, stays continuous at both ends (a no-op at t = 0
        // and t = 1), and stays symmetric under Swap A and B.
        if Self.isInsideWedge(a.centre, planes: a.planes), Self.isInsideWedge(b.centre, planes: b.planes) {
            mix.centre = Self.foldPoint(mix.centre, through: mix.planes, passes: mix.foldPasses)
                .clampedComponents(to: Fractal.centreRange)
        }
        (mix.shape, mix.shapeMorph) = blendShapes(a, b, t)
        mix.slice4D = Slice4D.blend(a.slice4D, b.slice4D, t)
        mix.schedule = IterationSchedule.blend(a.schedule, b.schedule, t, mainA: a, mainB: b)
        // Detail iterations on the main planes scale about their own centre, which needs the same
        // care as the main one above. (A detail symmetry's planes don't move with the blend.)
        if mix.schedule.isEnabled, mix.schedule.fold == .same,
           a.isDetailCentreInsideWedge, b.isDetailCentreInsideWedge {
            mix.schedule.centre = Self.foldPoint(mix.schedule.centre, through: mix.planes, passes: mix.foldPasses)
                .clampedComponents(to: Fractal.centreRange)
        }
        mix.warp = SpaceWarp.blend(a.warp, b.warp, t)
        // Last, because where a Slice parks depends on the blend's own shape too: a blend can
        // be endless where one end isn't, with a Max distance neither end has (step 69b-2).
        mix.cutout = Cutout.blend(a.cutout, b.cutout, t,
                                  sliceClearance: max(a.sliceClearance, b.sliceClearance, mix.sliceClearance))
        return mix
    }

    /// Two shapes that blend setting by setting stay one shape; otherwise the result morphs from
    /// A's shape towards B's (step 12b: the shader blends their distances).
    ///
    /// An end can already be a morph (Keep Mix part-way through one). Each end is then two shapes
    /// with weights; the shapes that blend with each other merge, and if that leaves at most two the
    /// blend is smooth. More than two different ones don't fit the shader's two slots: the two
    /// heaviest are kept. Near either end that is the end's own picture; the jump comes where a
    /// newcomer outweighs a kept shape, and is as big as the shape dropped there (only after Keep
    /// Mix mid-morph, mixing towards a third kind).
    static func blendShapes(_ a: Fractal, _ b: Fractal, _ t: Double) -> (BaseShape, ShapeMorph?) {
        if a.shapeMorph == nil, b.shapeMorph == nil {
            // Kept apart from the general case so plain blends stay bit for bit as in step 12a.
            if a.shape.blends(with: b.shape) { return (.blend(a.shape, b.shape, t), nil) }
            return (a.shape, ShapeMorph(shape: b.shape, amount: t))
        }
        return merged(a.shapeParts, b.shapeParts, t)
    }

    private typealias ShapePart = (shape: BaseShape, weight: Double)

    /// The base shape as weighted parts: one shape, or a morph's two.
    private var shapeParts: [ShapePart] {
        guard let morph = shapeMorph else { return [(shape, 1)] }
        return [(shape, 1 - morph.amount), (morph.shape, morph.amount)]
    }

    /// A's parts weighted by 1 − t, B's by t, the ones that blend merged, then the two heaviest
    /// kept (in their order, so A's shape stays first while it lasts).
    private static func merged(_ a: [ShapePart], _ b: [ShapePart], _ t: Double) -> (BaseShape, ShapeMorph?) {
        var parts: [ShapePart] = []
        let weighted = a.map { ($0.shape, $0.weight * (1 - t)) } + b.map { ($0.shape, $0.weight * t) }
        for (shape, weight) in weighted where weight > 0 {
            if let i = parts.firstIndex(where: { $0.shape.blends(with: shape) }) {
                let total = parts[i].weight + weight
                parts[i] = (.blend(parts[i].shape, shape, weight / total), total)
            } else {
                parts.append((shape, weight))
            }
        }
        while parts.count > 2, let lightest = parts.indices.min(by: { parts[$0].weight < parts[$1].weight }) {
            parts.remove(at: lightest)
        }
        guard parts.count == 2 else { return (parts[0].shape, nil) }
        return (parts[0].shape, ShapeMorph(shape: parts[1].shape,
                                           amount: parts[1].weight / (parts[0].weight + parts[1].weight)))
    }
    /// Pairs two fold-plane lists by nearest normal (instead of raw list index) so crossfades
    /// between different symmetries don't sweep planes through opposite directions and collapse
    /// the folded wedge at 50%.
    ///
    /// Every plane of the shorter list matches a distinct plane of the longer list to maximize
    /// total normal alignment (`dot`); any extra planes in the longer list pair with their nearest
    /// plane in the shorter list. Output follows the longer list's order. On equal length the
    /// pairing starts from a canonical choice between the two lists, so Swap A and B
    /// (`blend(b, a, 1 − t)`) pairs the same planes, and the output takes the nearer end's order
    /// (recommended, owner OK'd from render sheets, 2026-12-25): order has no in-between, and
    /// one end's order for the whole blend made the other end jump as the mix left it.
    private static func blendPlanes(_ a: [FoldPlane], _ b: [FoldPlane], _ t: Double) -> [FoldPlane] {
        guard !a.isEmpty, !b.isEmpty else { return t < 0.5 ? a : b }
        // Choose (first, second) symmetrically so swapping A and B runs the same assignment.
        let aIsFirst: Bool
        if a.count != b.count {
            aIsFirst = a.count < b.count
        } else {
            aIsFirst = isLexicographicallyBefore(a, b)
        }
        let short = aIsFirst ? a : b
        let long = aIsFirst ? b : a
        let tForward = aIsFirst ? t : 1 - t

        // Globally optimal injective match short[i] -> long[j] (count <= 7, so at most 5040 states).
        let assignment = bestInjectiveMatch(from: short, to: long)
        var partnerForLong = Array(repeating: -1, count: long.count)
        for (shortIndex, longIndex) in assignment.enumerated() {
            partnerForLong[longIndex] = shortIndex
        }
        // Any unmatched extra plane in `long` morphs from its closest plane in `short`.
        for longIndex in long.indices where partnerForLong[longIndex] == -1 {
            partnerForLong[longIndex] = nearestIndex(to: long[longIndex], in: short)
        }

        let inLongOrder = long.indices.map { longIndex in
            let shortIndex = partnerForLong[longIndex]
            let pShort = short[shortIndex]
            let pLong = long[longIndex]
            var plane = pShort
            plane.normal = Blend.direction(pShort.normal, pLong.normal, tForward)
            plane.offset = Blend.value(pShort.offset, pLong.offset, tForward)
            return plane
        }
        // Equal counts pair one to one, so the same planes can come out in either end's order.
        // Exactly halfway neither end is nearer: the canonical list's order, so that Swap A
        // and B, which changes which end is B, keeps the picture there too.
        let wantsShortOrder = t != 0.5 && aIsFirst == (t < 0.5)
        return a.count == b.count && wantsShortOrder ? assignment.map { inLongOrder[$0] } : inLongOrder
    }

    /// Alignment score for pairing two fold planes: dot product of unit normals dominates, with
    /// tiny tie-breakers for matching offsets and preserving original index order.
    private static func planeMatchScore(_ a: FoldPlane, indexA: Int, _ b: FoldPlane, indexB: Int) -> Double {
        simd_dot(a.normal, b.normal)
            - 1e-6 * abs(a.offset - b.offset)
            - 1e-9 * Double(abs(indexA - indexB))
    }

    private static func nearestIndex(to target: FoldPlane, in candidates: [FoldPlane]) -> Int {
        var bestIndex = 0
        var bestScore = -Double.infinity
        for (index, candidate) in candidates.enumerated() {
            let score = simd_dot(candidate.normal, target.normal) - 1e-6 * abs(candidate.offset - target.offset)
            if score > bestScore {
                bestScore = score
                bestIndex = index
            }
        }
        return bestIndex
    }

    /// Exact maximum-weight injective assignment from `short` (`k <= L <= 7`) into `long`.
    private static func bestInjectiveMatch(from short: [FoldPlane], to long: [FoldPlane]) -> [Int] {
        let k = short.count, l = long.count
        var scores = Array(repeating: Array(repeating: 0.0, count: l), count: k)
        for i in 0..<k {
            for j in 0..<l {
                scores[i][j] = planeMatchScore(short[i], indexA: i, long[j], indexB: j)
            }
        }
        // Upper bound per remaining short plane for branch-and-bound pruning.
        var maxFrom = Array(repeating: 0.0, count: k + 1)
        for i in stride(from: k - 1, through: 0, by: -1) {
            maxFrom[i] = maxFrom[i + 1] + (scores[i].max() ?? 0)
        }
        var bestScore = -Double.infinity
        var best = Array(0..<k)
        var current = Array(repeating: 0, count: k)
        var used = Array(repeating: false, count: l)

        func search(_ i: Int, _ total: Double) {
            if i == k {
                if total > bestScore {
                    bestScore = total
                    best = current
                }
                return
            }
            if total + maxFrom[i] <= bestScore { return }
            for j in 0..<l where !used[j] {
                used[j] = true
                current[i] = j
                search(i + 1, total + scores[i][j])
                used[j] = false
            }
        }
        search(0, 0)
        return best
    }

    private static func isInsideWedge(_ point: SIMD3<Double>, planes: [FoldPlane]) -> Bool {
        planes.allSatisfy { simd_dot(point, $0.normal) - $0.offset >= -1e-4 }
    }

    /// Whether the centre the detail iterations scale about lies inside the wedge they fold into:
    /// the main centre and planes while the Hybrid Schedule is off, as its blend counts that end.
    private var isDetailCentreInsideWedge: Bool {
        guard schedule.isEnabled else { return Self.isInsideWedge(centre, planes: planes) }
        return Self.isInsideWedge(schedule.centre, planes: schedule.fold == .same ? planes : schedule.fold.planes)
    }

    /// `point` mirrored into the planes' wedge: up to `passes` rounds (at least one), stopping
    /// at the first round that mirrors nothing. Also `Mutation`'s, to keep a nudged centre in its wedge.
    static func foldPoint(_ point: SIMD3<Double>, through planes: [FoldPlane], passes: Int) -> SIMD3<Double> {
        var p = point
        for _ in 0..<max(passes, 1) {
            var mirrored = false
            for plane in planes {
                let d = simd_dot(p, plane.normal) - plane.offset
                if d < 0 {
                    p -= 2 * d * plane.normal
                    mirrored = true
                }
            }
            if !mirrored { break }
        }
        return p
    }

    private static func isLexicographicallyBefore(_ a: [FoldPlane], _ b: [FoldPlane]) -> Bool {
        for (p, q) in zip(a, b) {
            for value in [(p.normal.x, q.normal.x), (p.normal.y, q.normal.y),
                          (p.normal.z, q.normal.z), (p.offset, q.offset)] where value.0 != value.1 {
                return value.0 < value.1
            }
        }
        return true
    }
}

nonisolated extension FractalTransform {
    static func blend(_ a: FractalTransform, _ b: FractalTransform, _ t: Double) -> FractalTransform {
        var mix = a
        mix.rotation = Blend.angles(a.rotation, b.rotation, t)
        mix.translation = Blend.vector(a.translation, b.translation, t)
        return mix
    }
}

nonisolated extension Cutout {
    /// Blends two cutouts without popping (step 54) while staying symmetric under Swap A and B:
    /// - Both the same kind (including both off): every field blends smoothly.
    /// - Off ↔ Sphere: stays `.sphere` and grows `radius` from 0 to the active end's radius.
    /// - Off ↔ Slice: stays `.slice` and sweeps `offset` from where it removes nothing
    ///   (`Fractal.sliceClearance`, the largest of the two ends' and the blend's own) to the
    ///   active end's offset.
    /// - Slice ↔ Sphere: retracts A smoothly to intact at t = 0.5, then opens B from t = 0.5 to 1.
    static func blend(_ a: Cutout, _ b: Cutout, _ t: Double, sliceClearance: Double) -> Cutout {
        if t <= 0 { return a }
        if t >= 1 { return b }
        func blendAllFields() -> Cutout {
            var mix = a
            mix.azimuth = Blend.angle(a.azimuth, b.azimuth, t)
            mix.elevation = Blend.value(a.elevation, b.elevation, t)
            mix.offset = Blend.value(a.offset, b.offset, t)
            mix.center = Blend.vector(a.center, b.center, t)
            mix.radius = Blend.value(a.radius, b.radius, t)
            return mix
        }
        func retracted(_ cutout: Cutout, fraction: Double) -> Cutout {
            var mix = cutout
            switch cutout.kind {
            case .off:
                break
            case .slice:
                let clear = max(cutout.offset, min(sliceClearance, Cutout.parkedOffsetLimit))
                mix.offset = Blend.value(cutout.offset, clear, fraction)
            case .sphere:
                mix.radius = Blend.value(cutout.radius, 0, fraction)
            }
            return mix
        }
        switch (a.kind, b.kind) {
        case (.off, .off), (.slice, .slice), (.sphere, .sphere):
            return blendAllFields()
        case (_, .off):
            return retracted(a, fraction: t)
        case (.off, _):
            return retracted(b, fraction: 1 - t)
        case (.slice, .sphere), (.sphere, .slice):
            return t < 0.5 ? retracted(a, fraction: 2 * t) : retracted(b, fraction: 2 * (1 - t))
        }
    }
}

nonisolated extension Slice4D {
    /// Blends two 4D slices symmetrically under Swap A and B (step 55):
    /// - Angles (`foldAngle`, `xw`, `yw`, `zw`) blend straight rather than short-way wrapped, so
    ///   keying 0° → 360° on the timeline runs one complete seamless loop (matching `gradientOffset`).
    /// - When one end is 3D (`isEnabled == false`) and the other is 4D, stays enabled in between
    ///   and blends the active end's parameters from `(0°, 0, 0, 0°)` at the 3D end. That transition
    ///   is seamless on sharp-fold scenes whose `foldPasses` cover the symmetry and whose `centre`
    ///   lies inside the folded wedge (including the default scene); scenes with under-passed folds,
    ///   an outside-wedge `centre`, `foldSmoothness > 0` or Split planes step at the 3D boundary
    ///   because `iterate4D` applies extra 4D folds (documented in `docs/features/shape.md`, Known limits).
    /// - When both are off, stays off and blends stored values so Keep Mix preserves them.
    static func blend(_ a: Slice4D, _ b: Slice4D, _ t: Double) -> Slice4D {
        if t <= 0 { return a }
        if t >= 1 { return b }
        var mix = a
        mix.isEnabled = a.isEnabled || b.isEnabled
        for field in [\Slice4D.foldAngle, \.sliceW, \.centreW, \.xw, \.yw, \.zw] {
            mix[keyPath: field] = Blend.gated(a[keyPath: field], b[keyPath: field], t,
                                              aOn: a.isEnabled, bOn: b.isEnabled, off: 0, with: Blend.value)
        }
        return mix
    }
}

nonisolated extension IterationSchedule {
    /// Blends two hybrid schedules symmetrically under Swap A and B (step 59):
    /// - Both on (or both off, preserving stored settings for Keep Mix): every field blends directly.
    /// - One on and one off: stays enabled strictly between ends, blending detail scale and center
    ///   from the off end's main scale and center so `.same`-fold hybrids ease in with zero pop.
    static func blend(_ a: IterationSchedule, _ b: IterationSchedule, _ t: Double,
                      mainA: Fractal, mainB: Fractal) -> IterationSchedule {
        if t <= 0 { return a }
        if t >= 1 { return b }
        if a.isEnabled == b.isEnabled {
            var mix = a
            mix.startIteration = Blend.whole(a.startIteration, b.startIteration, t)
            mix.fold = Blend.choice(a.fold, b.fold, t)
            mix.scale = Blend.value(a.scale, b.scale, t)
            mix.centre = Blend.vector(a.centre, b.centre, t)
            mix.mengerFold = Blend.choice(a.mengerFold, b.mengerFold, t)
            mix.boxFold = Blend.choice(a.boxFold, b.boxFold, t)
            // Sphere fold grows smoothly from radii 0 in `Fractal.blend`, so keep it active
            // whenever either end enables it instead of popping on at 50 %.
            mix.sphereFold = a.sphereFold || b.sphereFold
            return mix
        }
        var mix = a.isEnabled ? a : b
        mix.isEnabled = true
        mix.scale = Blend.value(a.isEnabled ? a.scale : mainA.scale,
                                b.isEnabled ? b.scale : mainB.scale, t)
        mix.centre = Blend.vector(a.isEnabled ? a.centre : mainA.centre,
                                  b.isEnabled ? b.centre : mainB.centre, t)
        return mix
    }
}

nonisolated extension SpaceWarp {
    /// Blends two space warps symmetrically under Swap A and B (step 60):
    /// - Twist and Bend blend linearly from 0 so turning them on in a mix or clip is seamless.
    ///   If only one end twists or bends, `warpAxis` stays on the active end's axis.
    /// - Sphere Inversion and Infinite Repeat switch discretely when one end is off and blend
    ///   their parameters when both ends share the same mode (or both are off, preserving values
    ///   for Keep Mix); `maxMarchDistance` blends on a log scale like `Fog.distance`.
    static func blend(_ a: SpaceWarp, _ b: SpaceWarp, _ t: Double) -> SpaceWarp {
        if t <= 0 { return a }
        if t >= 1 { return b }
        var mix = a
        mix.inversionEnabled = Blend.choice(a.inversionEnabled, b.inversionEnabled, t)
        mix.inversionCenter = Blend.activeSide(a.inversionCenter, b.inversionCenter, t,
                                               aOn: a.inversionEnabled, bOn: b.inversionEnabled, with: Blend.vector)
        mix.inversionRadius = Blend.activeSide(a.inversionRadius, b.inversionRadius, t,
                                               aOn: a.inversionEnabled, bOn: b.inversionEnabled, with: Blend.value)
        mix.twist = Blend.value(a.twist, b.twist, t)
        mix.bend = Blend.value(a.bend, b.bend, t)
        mix.warpAxis = Blend.activeSide(a.warpAxis, b.warpAxis, t, aOn: a.twist != 0 || a.bend != 0,
                                        bOn: b.twist != 0 || b.bend != 0, with: Blend.choice)
        mix.repeatMode = Blend.choice(a.repeatMode, b.repeatMode, t)
        for axis in [\SpaceWarp.repeatX, \.repeatY, \.repeatZ] {
            mix[keyPath: axis] = Blend.activeSide(a[keyPath: axis], b[keyPath: axis], t,
                                                  aOn: a.isTiled, bOn: b.isTiled, with: Blend.choice)
        }
        mix.repeatSpacing = Blend.activeSide(a.repeatSpacing, b.repeatSpacing, t,
                                             aOn: a.isTiled, bOn: b.isTiled, with: Blend.vector)
        mix.maxMarchDistance = Blend.logScale(a.maxMarchDistance, b.maxMarchDistance, t)
        return mix
    }
}

nonisolated extension BaseShape {
    /// Whether two shapes blend setting by setting: the same kind.
    func blends(with other: BaseShape) -> Bool {
        kind == other.kind
    }

    /// Two shapes that `blends(with:)` each other blend their sizes. Others don't come here (the
    /// fractal morphs between them); if one did, it would switch at the halfway point.
    static func blend(_ a: BaseShape, _ b: BaseShape, _ t: Double) -> BaseShape {
        guard a.blends(with: b) else { return Blend.choice(a, b, t) }
        var mix = a
        mix.size = Blend.value(a.size, b.size, t)
        mix.thickness = Blend.value(a.thickness, b.thickness, t)
        mix.rounding = Blend.value(a.rounding, b.rounding, t)
        return mix
    }
}

// MARK: The look

nonisolated extension Material {
    static func blend(_ a: Material, _ b: Material, _ t: Double) -> Material {
        if t <= 0 { return a }
        if t >= 1 { return b }
        // Clamped first so both colour lists have every gradient step's colour.
        let a = a.clamped(), b = b.clamped()
        var mix = a
        // The Upward Tint's color and angle show only while its amount is above 0: an end
        // without the tint keeps the other end's, and the amount alone fades it.
        let (aTints, bTints) = (a.slopeAmount > 0, b.slopeAmount > 0)
        mix.top = Blend.activeSide(a.top, b.top, t, aOn: aTints, bOn: bTints, with: Blend.vector)
        mix.slopeAmount = Blend.value(a.slopeAmount, b.slopeAmount, t)
        mix.slopeAngle = Blend.activeSide(a.slopeAngle, b.slopeAngle, t, aOn: aTints, bOn: bTints,
                                          with: Blend.value)
        // Different counts: the shorter ramp is padded up to the longer count with copies of its
        // own stops (the same ramp exactly, so the blend starts without a jump, and Swap A ↔ B
        // stays symmetric), then stops blend 1-to-1 in sorted order so bands glide smoothly.
        let count = max(a.gradientCount, b.gradientCount)
        let stopsA = a.expandedGradientStops(to: count)
        let stopsB = b.expandedGradientStops(to: count)
        mix.gradientCount = count
        mix.gradientClamp = Blend.choice(a.gradientClamp, b.gradientClamp, t)
        mix.gradientColours = Self.blendRamp(a.gradientColours, b.gradientColours, stopsA.colours, stopsB.colours, t,
                                             with: Blend.vector)
        mix.gradientEmissions = Self.blendRamp(a.gradientEmissions, b.gradientEmissions,
                                               stopsA.emissions, stopsB.emissions, t,
                                               with: Blend.value)
        mix.gradientPositions = Self.blendRamp(a.gradientPositions, b.gradientPositions,
                                               stopsA.positions, stopsB.positions, t,
                                               with: Blend.value)
        mix.gradientMidpoints = Self.blendRamp(a.gradientMidpoints, b.gradientMidpoints,
                                               stopsA.midpoints, stopsB.midpoints, t,
                                               with: Blend.value)
        mix.gradientCurve = Blend.choice(a.gradientCurve, b.gradientCurve, t)
        mix.gradientRepeat = Blend.value(a.gradientRepeat, b.gradientRepeat, t)
        // Straight, not the short way round: an offset keyed from 0 to 1 on the timeline should
        // run the colours one whole loop, not stand still. (So 0.9 → 0.1 sweeps back most of a loop.)
        mix.gradientOffset = Blend.value(a.gradientOffset, b.gradientOffset, t)
        (mix.gradientSource, mix.gradientSourceMorph) = Self.blendGradientSources(a, b, t)
        mix.gradientMin = Blend.value(a.gradientMin, b.gradientMin, t)
        mix.gradientMax = Blend.value(a.gradientMax, b.gradientMax, t)
        mix.roughness = Blend.value(a.roughness, b.roughness, t)
        mix.metal = Blend.value(a.metal, b.metal, t)
        mix.glitterSmoothing = Blend.value(a.glitterSmoothing, b.glitterSmoothing, t)
        mix.coat = Blend.value(a.coat, b.coat, t)
        mix.coatRoughness = Blend.value(a.coatRoughness, b.coatRoughness, t)
        mix.cutFace = CutFace.blend(a.cutFace, b.cutFace, t)
        mix.mask = MaterialMask.blend(a.mask, b.mask, t, baseA: a, baseB: b)
        mix.roughnessDriver = MaterialDriver.blend(a.roughnessDriver, b.roughnessDriver, t,
                                                   offA: a.roughness, offB: b.roughness)
        mix.metalDriver = MaterialDriver.blend(a.metalDriver, b.metalDriver, t,
                                               offA: a.metal, offB: b.metal)
        mix.coatDriver = MaterialDriver.blend(a.coatDriver, b.coatDriver, t,
                                              offA: a.coat, offB: b.coat)
        mix.emissionDriver = MaterialDriver.blend(a.emissionDriver, b.emissionDriver, t,
                                                  offA: 0, offB: 0)
        // Driven at one end only, the glow keeps that end's color, as fog does.
        mix.emissionDriverColour = Blend.activeSide(a.emissionDriverColour, b.emissionDriverColour, t,
                                                    aOn: a.emissionDriver.isEnabled, bOn: b.emissionDriver.isEnabled,
                                                    with: Blend.vector)
        mix.bump = Blend.value(a.bump, b.bump, t)
        // A side shows its texture with a base amount, or with one in its mask's band alone.
        let aBumps = a.bump > 0 || (a.mask.isEnabled && a.mask.bump > 0)
        let bBumps = b.bump > 0 || (b.mask.isEnabled && b.mask.bump > 0)
        mix.bumpSize = Blend.activeSide(a.bumpSize, b.bumpSize, t,
                                        aOn: aBumps, bOn: bBumps, with: Blend.logScale)
        mix.bumpPattern = Blend.activeSide(a.bumpPattern, b.bumpPattern, t,
                                           aOn: aBumps, bOn: bBumps, with: Blend.choice)
        mix.sheen = Blend.value(a.sheen, b.sheen, t)
        mix.sheenRoughness = Blend.activeSide(a.sheenRoughness, b.sheenRoughness, t,
                                              aOn: a.sheen > 0, bOn: b.sheen > 0, with: Blend.value)
        mix.sheenColour = Blend.activeSide(a.sheenColour, b.sheenColour, t,
                                           aOn: a.sheen > 0, bOn: b.sheen > 0, with: Blend.vector)
        mix.translucency = Blend.value(a.translucency, b.translucency, t)
        mix.translucencyDepth = Blend.activeSide(a.translucencyDepth, b.translucencyDepth, t,
                                                 aOn: a.translucency > 0, bOn: b.translucency > 0,
                                                 with: Blend.logScale)
        mix.translucencyColour = Blend.activeSide(a.translucencyColour, b.translucencyColour, t,
                                                  aOn: a.translucency > 0, bOn: b.translucency > 0,
                                                  with: Blend.vector)
        mix.transmission = Blend.value(a.transmission, b.transmission, t)
        mix.ior = Blend.activeSide(a.ior, b.ior, t,
                                   aOn: a.transmission > 0, bOn: b.transmission > 0,
                                   with: Blend.value)
        mix.absorptionDepth = Blend.activeSide(a.absorptionDepth, b.absorptionDepth, t,
                                               aOn: a.transmission > 0, bOn: b.transmission > 0,
                                               with: Blend.logScale)
        mix.subsurface = Blend.value(a.subsurface, b.subsurface, t)
        mix.subsurfaceDepth = Blend.activeSide(a.subsurfaceDepth, b.subsurfaceDepth, t,
                                               aOn: a.subsurface > 0, bOn: b.subsurface > 0,
                                               with: Blend.logScale)
        mix.subsurfaceColour = Blend.activeSide(a.subsurfaceColour, b.subsurfaceColour, t,
                                                aOn: a.subsurface > 0, bOn: b.subsurface > 0,
                                                with: Blend.vector)
        mix.subsurfaceAnisotropy = Blend.activeSide(a.subsurfaceAnisotropy, b.subsurfaceAnisotropy, t,
                                                    aOn: a.subsurface > 0, bOn: b.subsurface > 0,
                                                    with: Blend.value)
        return mix
    }

    /// One of the gradient's per-stop lists (colours, emissions): the steps in use blend
    /// between the two ramps padded to the same count (`stopsA`, `stopsB`), the unused slots
    /// after them as stored.
    private static func blendRamp<T>(_ storedA: [T], _ storedB: [T], _ stopsA: [T], _ stopsB: [T], _ t: Double,
                                     with blend: (T, T, Double) -> T) -> [T] {
        storedA.indices.map { index in
            index < stopsA.count ? blend(stopsA[index], stopsB[index], t)
                                 : blend(storedA[index], storedB[index], t)
        }
    }

    /// Smoothly blends gradient sources by combining their weights and keeping the two heaviest
    /// sources in canonical order (heavier first, enum order on a tie), so Swap A and B
    /// (`blend(b, a, 1 − t)`) always yields the exact same model fields.
    private static func blendGradientSources(_ a: Material, _ b: Material, _ t: Double)
        -> (GradientSource, GradientSourceMorph?)
    {
        var totals: [GradientSource: Double] = [:]
        for part in a.gradientSourceParts { totals[part.source, default: 0] += part.weight * (1 - t) }
        for part in b.gradientSourceParts { totals[part.source, default: 0] += part.weight * t }
        let ranked: [(source: GradientSource, order: Int, weight: Double)] = GradientSource.allCases.enumerated()
            .compactMap { order, source in
                guard let weight = totals[source], weight > 1e-12 else { return nil }
                return (source, order, weight)
            }
            .sorted { lhs, rhs in
                if abs(lhs.weight - rhs.weight) > 1e-12 { return lhs.weight > rhs.weight }
                return lhs.order < rhs.order
            }
        guard let first = ranked.first else { return (.orbit, nil) }
        guard ranked.count >= 2 else { return (first.source, nil) }
        let second = ranked[1]
        let total = first.weight + second.weight
        let amount = (second.weight / total).clamped(to: Material.amountRange)
        return (first.source, GradientSourceMorph(source: second.source, amount: amount))
    }
}

nonisolated extension CutFace {
    /// Blending an enabled Cut Face with a disabled one fades `amount` smoothly (0 ↔ 1) while
    /// keeping the active end's color and finish, matching `Ground.blend` and `Fog.blend`.
    static func blend(_ a: CutFace, _ b: CutFace, _ t: Double) -> CutFace {
        if t <= 0 { return a }
        if t >= 1 { return b }
        if a.isEnabled != b.isEnabled {
            var mix = a.isEnabled ? a : b
            mix.isEnabled = true
            mix.amount = Blend.value(a.isEnabled ? a.amount : 0, b.isEnabled ? b.amount : 0, t)
            return mix
        }
        var mix = a
        mix.amount = Blend.value(a.amount, b.amount, t)
        mix.colour = Blend.vector(a.colour, b.colour, t)
        mix.colourAmount = Blend.value(a.colourAmount, b.colourAmount, t)
        mix.roughness = Blend.value(a.roughness, b.roughness, t)
        mix.metal = Blend.value(a.metal, b.metal, t)
        mix.coat = Blend.value(a.coat, b.coat, t)
        mix.emission = Blend.value(a.emission, b.emission, t)
        return mix
    }
}

nonisolated extension MaterialMask {
    /// On at one end only: that end's pattern and band are kept, and the accent starts from the
    /// other end's base finish (`baseA` / `baseB`) with no tint, so the band grows out of the
    /// surface around it with no pop. This is also what `MaterialDriver.blend` does, so a blend
    /// between scenes saved with drivers stays as it was.
    /// On at both ends with different patterns: the pattern switches at the halfway point.
    static func blend(_ a: MaterialMask, _ b: MaterialMask, _ t: Double, baseA: Material, baseB: Material) -> MaterialMask {
        if t <= 0 { return a }
        if t >= 1 { return b }
        if a.isEnabled != b.isEnabled {
            let (masked, base, share) = a.isEnabled ? (a, baseB, 1 - t) : (b, baseA, t)
            var mix = masked
            mix.roughness = Blend.value(base.roughness, masked.roughness, share)
            mix.metal = Blend.value(base.metal, masked.metal, share)
            mix.coat = Blend.value(base.coat, masked.coat, share)
            mix.bump = Blend.value(base.bump, masked.bump, share)
            mix.tintAmount = Blend.value(0, masked.tintAmount, share)
            return mix
        }
        var mix = a
        mix.source = Blend.choice(a.source, b.source, t)
        mix.position = Blend.value(a.position, b.position, t)
        mix.width = Blend.value(a.width, b.width, t)
        mix.feather = Blend.value(a.feather, b.feather, t)
        mix.roughness = Blend.value(a.roughness, b.roughness, t)
        mix.metal = Blend.value(a.metal, b.metal, t)
        mix.coat = Blend.value(a.coat, b.coat, t)
        mix.bump = Blend.value(a.bump, b.bump, t)
        // Tinted at one end only, the tint keeps that end's color and fades by its amount.
        mix.tint = Blend.activeSide(a.tint, b.tint, t, aOn: a.tintAmount > 0, bOn: b.tintAmount > 0,
                                    with: Blend.vector)
        mix.tintAmount = Blend.value(a.tintAmount, b.tintAmount, t)
        return mix
    }
}

nonisolated extension MaterialDriver {
    /// Driven at one end only: that end's source and window are kept, and `low` / `high` start
    /// from the other end's uniform value (`offA` / `offB`), so there is no pop.
    /// Driven at both ends by different sources: the source switches at the halfway point.
    static func blend(_ a: MaterialDriver, _ b: MaterialDriver, _ t: Double, offA: Double, offB: Double) -> MaterialDriver {
        if t <= 0 { return a }
        if t >= 1 { return b }
        if a.isEnabled != b.isEnabled {
            let (driven, off, share) = a.isEnabled ? (a, offB, 1 - t) : (b, offA, t)
            var mix = driven
            mix.low = Blend.value(off, driven.low, share)
            mix.high = Blend.value(off, driven.high, share)
            return mix
        }
        var mix = a
        mix.source = Blend.choice(a.source, b.source, t)
        mix.rangeMin = Blend.value(a.rangeMin, b.rangeMin, t)
        mix.rangeMax = Blend.value(a.rangeMax, b.rangeMax, t)
        mix.low = Blend.value(a.low, b.low, t)
        mix.high = Blend.value(a.high, b.high, t)
        return mix
    }
}

nonisolated extension Lighting {
    /// The sun and each extra light blend as `Light.blend`; the sky straight. Extra lights pair up
    /// by place in the list: a light on one end only fades in from (or out to) nothing, and two
    /// different kinds in one place dim to nothing at the halfway point and swap there, so no light
    /// ever pops on or off (step 23a); but a headlight and a local light, both lamps with a
    /// place, blend as one light (step 81-2). `frames.mix` is the blended view; the mixer has one
    /// view for both ends.
    static func blend(_ a: Lighting, _ b: Lighting, _ t: Double, frames: Light.Frames) -> Lighting {
        if t <= 0 { return a }
        if t >= 1 { return b }
        var mix = a
        mix.sun = Light.blend(a.sun, b.sun, t, frames: frames)
        // The sky and the glow, switched off at one end only, fade by their brightness where
        // the lit end has them, as a light does (step 71b-2b): blending the switch would pop.
        switch (a.skyIsOn, b.skyIsOn) {
        case (true, true), (false, false):
            mix.skyBrightness = Blend.value(a.skyBrightness, b.skyBrightness, t)
            mix.skyHorizon = Blend.vector(a.skyHorizon, b.skyHorizon, t)
            mix.skyZenith = Blend.vector(a.skyZenith, b.skyZenith, t)
            // The sky below the horizon (step 85): the amount fades in from 0, and the
            // colour is the end's that uses it, so it never drifts towards one that shows
            // nowhere.
            mix.skyBelowAmount = Blend.value(a.skyBelowAmount, b.skyBelowAmount, t)
            mix.skyBelow = Blend.activeSide(a.skyBelow, b.skyBelow, t, aOn: a.skyBelowAmount > 0,
                                            bOn: b.skyBelowAmount > 0, with: Blend.vector)
        case (true, false):
            mix.skyBrightness = a.skyBrightness * (1 - t)
        case (false, true):
            (mix.skyIsOn, mix.skyHorizon, mix.skyZenith) = (true, b.skyHorizon, b.skyZenith)
            (mix.skyBelowAmount, mix.skyBelow) = (b.skyBelowAmount, b.skyBelow)
            mix.skyBrightness = b.skyBrightness * t
        }
        if a.separateBackground == b.separateBackground {
            mix.separateBackground = a.separateBackground
            mix.backgroundBrightness = Blend.value(a.backgroundBrightness, b.backgroundBrightness, t)
            mix.backgroundHorizon = Blend.vector(a.backgroundHorizon, b.backgroundHorizon, t)
            mix.backgroundZenith = Blend.vector(a.backgroundZenith, b.backgroundZenith, t)
            // A fade at one end and a pool at the other (step 85): the pool grows out of
            // the fade at its own size.
            mix.backgroundRadial = Blend.value(a.backgroundRadial, b.backgroundRadial, t)
            mix.backgroundRadialSize = Blend.activeSide(
                a.backgroundRadialSize, b.backgroundRadialSize, t,
                aOn: a.backgroundRadial > 0, bOn: b.backgroundRadial > 0, with: Blend.logScale)
        } else {
            // One end uses the sky as its backdrop, the other a separate backdrop: blend from the
            // sky end's visible sky into the separate backdrop so there is no pop at either end.
            mix.separateBackground = true
            let aBrightness = a.separateBackground ? a.backgroundBrightness : a.effectiveSkyBrightness
            let bBrightness = b.separateBackground ? b.backgroundBrightness : b.effectiveSkyBrightness
            let aHorizon = a.separateBackground ? a.backgroundHorizon : a.skyHorizon
            let bHorizon = b.separateBackground ? b.backgroundHorizon : b.skyHorizon
            let aZenith = a.separateBackground ? a.backgroundZenith : a.skyZenith
            let bZenith = b.separateBackground ? b.backgroundZenith : b.skyZenith
            mix.backgroundBrightness = Blend.value(aBrightness, bBrightness, t)
            mix.backgroundHorizon = Blend.vector(aHorizon, bHorizon, t)
            mix.backgroundZenith = Blend.vector(aZenith, bZenith, t)
            // The sky is a fade, never a pool: the pool grows in at the separate end's size.
            // (The sky's own Below colour is not carried into the backdrop: a known limit,
            // docs/features/sky-and-fog.md.)
            mix.backgroundRadial = Blend.value(a.separateBackground ? a.backgroundRadial : 0,
                                               b.separateBackground ? b.backgroundRadial : 0, t)
            mix.backgroundRadialSize = a.separateBackground ? a.backgroundRadialSize : b.backgroundRadialSize
        }
        switch (a.emissiveIsOn, b.emissiveIsOn) {
        case (true, true), (false, false):
            mix.emissiveMultiplier = Blend.value(a.emissiveMultiplier, b.emissiveMultiplier, t)
        case (true, false):
            mix.emissiveMultiplier = a.emissiveMultiplier * (1 - t)
        case (false, true):
            (mix.emissiveIsOn, mix.emissiveMultiplier) = (true, b.emissiveMultiplier * t)
        }
        mix.bounces = Blend.whole(a.bounces, b.bounces, t)
        // The halo is the sun's: with the sun off at one end it keeps the lit end's strength
        // and size and fades with the sun's own brightness (`Light.blend`). Fading its strength
        // here as well would dim it twice.
        mix.haloStrength = Blend.activeSide(a.haloStrength, b.haloStrength, t,
                                            aOn: a.sunIsOn, bOn: b.sunIsOn, with: Blend.value)
        mix.haloSize = Blend.activeSide(a.haloSize, b.haloSize, t,
                                        aOn: a.sunIsOn, bOn: b.sunIsOn, with: Blend.value)
        mix.fog = .blend(a.fog, b.fog, t, cameraDistances: (frames.a.camera.distance, frames.b.camera.distance,
                                                            frames.mix.camera.distance))
        mix.lights = (0..<max(a.lights.count, b.lights.count)).map { index in
            let lightA = a.lights.indices.contains(index) ? a.lights[index] : nil
            let lightB = b.lights.indices.contains(index) ? b.lights[index] : nil
            switch (lightA, lightB) {
            case let (lightA?, lightB?) where lightA.kind == lightB.kind:
                return Light.blend(lightA, lightB, t, frames: frames)
            case let (lightA?, lightB?) where lightA.kind != .directional && lightB.kind != .directional:
                // A headlight and a local light (step 81-2): the headlight is a lamp that
                // travels with the camera, so it hands over in place, as a travelling local
                // light does, instead of dimming out. Between the ends the light is a local
                // one: off the camera's line of sight it is no headlight.
                return Light.blend(lightA.asTravellingLocal, lightB.asTravellingLocal, t, frames: frames)
            case let (lightA?, lightB?):
                return t < 0.5 ? lightA.dimmed(by: 1 - 2 * t) : lightB.dimmed(by: 2 * t - 1)
            case let (lightA?, nil):
                return lightA.dimmed(by: 1 - t)
            case let (nil, lightB?):
                return lightB.dimmed(by: t)
            case (nil, nil):
                preconditionFailure("index is below one of the counts")
            }
        }
        return mix
    }
}

nonisolated extension Fog {
    /// Both shown: distance on a log scale (15 → 60 passes 30 halfway), hug, amount and scatter
    /// straight; anisotropy keeps the active side when only one end has light shafts. The tint's
    /// amount and the start straight; the tint's colour and brightness are the end's that uses
    /// them (as the sky's Below colour), so they never drift towards one that shows nowhere.
    /// Shown on one end only: that end's fog thinning in (or out) with the blend.
    /// One end scales with the camera and the other doesn't (step 88): their distances and hugs
    /// are in different terms, so both are written in camera distances for their own end's
    /// camera, blended there, and the switch flips at the halfway point with the mix written
    /// back for the camera of that moment, so the fog's thickness never jumps (as a light
    /// blending into or out of travelling, `Light.blendIntoOrOutOfTravelling`).
    static func blend(_ a: Fog, _ b: Fog, _ t: Double,
                      cameraDistances: (a: Double, b: Double, mix: Double)) -> Fog {
        Blend.fading(a, b, t, isShown: \.isShown, fade: \.amount) {
            guard a.scalesWithCamera == b.scalesWithCamera else {
                let mix = blend(a.scalingWithCamera(true, cameraDistance: cameraDistances.a, keepsInRange: false),
                                b.scalingWithCamera(true, cameraDistance: cameraDistances.b, keepsInRange: false),
                                t, cameraDistances: cameraDistances)
                return mix.scalingWithCamera(Blend.choice(a.scalesWithCamera, b.scalesWithCamera, t),
                                             cameraDistance: cameraDistances.mix, keepsInRange: false)
            }
            var mix = a
            mix.distance = Blend.logScale(a.distance, b.distance, t)
            mix.hug = Blend.value(a.hug, b.hug, t)
            mix.amount = Blend.value(a.amount, b.amount, t)
            mix.scatter = Blend.value(a.scatter, b.scatter, t)
            mix.anisotropy = Blend.activeSide(a.anisotropy, b.anisotropy, t,
                                              aOn: a.scatter > 0, bOn: b.scatter > 0, with: Blend.value)
            mix.tintAmount = Blend.value(a.tintAmount, b.tintAmount, t)
            let (aTinted, bTinted) = (a.tintAmount > 0, b.tintAmount > 0)
            mix.tint = Blend.activeSide(a.tint, b.tint, t, aOn: aTinted, bOn: bTinted, with: Blend.vector)
            mix.tintBrightness = Blend.activeSide(a.tintBrightness, b.tintBrightness, t,
                                                  aOn: aTinted, bOn: bTinted, with: Blend.value)
            mix.start = Blend.value(a.start, b.start, t)
            return mix
        }
    }
}

nonisolated extension Ground {
    /// Both shown: height, colour, roughness, metal, radius, edge fade, amount and ripples straight, the ripples'
    /// size on a log scale, endless ↔ disc and the ripples' pattern at the halfway point. A flat
    /// end's size and pattern show nowhere, so the other end's are kept and its ripples just grow.
    /// Shown on one end only: that end's ground dissolving in (or out) with the blend.
    static func blend(_ a: Ground, _ b: Ground, _ t: Double) -> Ground {
        Blend.fading(a, b, t, isShown: \.isShown, fade: \.amount) {
            var mix = a
            mix.height = Blend.value(a.height, b.height, t)
            mix.colour = Blend.vector(a.colour, b.colour, t)
            mix.roughness = Blend.value(a.roughness, b.roughness, t)
            mix.metal = Blend.value(a.metal, b.metal, t)
            mix.shape = Blend.choice(a.shape, b.shape, t)
            mix.radius = Blend.value(a.radius, b.radius, t)
            mix.edgeFade = Blend.value(a.edgeFade, b.edgeFade, t)
            mix.amount = Blend.value(a.amount, b.amount, t)
            mix.ripples = Blend.value(a.ripples, b.ripples, t)
            mix.rippleSize = Blend.activeSide(a.rippleSize, b.rippleSize, t,
                                              aOn: a.ripples > 0, bOn: b.ripples > 0, with: Blend.logScale)
            mix.ripplePattern = Blend.activeSide(a.ripplePattern, b.ripplePattern, t,
                                                 aOn: a.ripples > 0, bOn: b.ripples > 0, with: Blend.choice)
            mix.rippleAngle = Blend.activeSide(a.rippleAngle, b.rippleAngle, t,
                                               aOn: a.ripples > 0, bOn: b.ripples > 0, with: Blend.angle)
            mix.ripplePhase = Blend.activeSide(a.ripplePhase, b.ripplePhase, t,
                                               aOn: a.ripples > 0, bOn: b.ripples > 0, with: Blend.value)
            return mix
        }
    }
}

nonisolated extension Light {
    /// Two lights of the same kind. The frames (each end's camera and the shape's middle, and
    /// now's) matter only when the ends are held differently. One end follows the camera and
    /// the other doesn't (step 21a): both blend in the world, and the switch flips at the
    /// halfway point with the light kept where it is, so it never jumps. One end travels with
    /// the camera and the other doesn't (step 79): `blendIntoOrOutOfTravelling`. A light
    /// switched off at one end only stays where the lit end has it and fades by its brightness
    /// (step 71b-1), so a switch never pops and Keep Mix halfway gives a light that is on at
    /// half its brightness.
    static func blend(_ a: Light, _ b: Light, _ t: Double, frames: Frames) -> Light {
        Blend.fading(a, b, t, isShown: \.isOn, fade: \.brightness) {
            blendSettings(a, b, t, frames: frames)
        }
    }

    private static func blendSettings(_ a: Light, _ b: Light, _ t: Double, frames: Frames) -> Light {
        if (a.placement == .travels) != (b.placement == .travels) {
            return blendIntoOrOutOfTravelling(a, b, t, frames: frames)
        }
        var mix = a
        if a.followsCamera == b.followsCamera || a.placement == .travels {
            mix.azimuth = Blend.angle(a.azimuth, b.azimuth, t)
            // The aim is in the same terms at both ends, as the angles are (step 81-1).
            mix.aimOffset = Blend.vector(a.aimOffset, b.aimOffset, t)
        } else {
            // In the world, where the two ends' angles and aims mean the same; then back into
            // the terms of the end that has the switch at this moment.
            let worldA = a.withFollowingCamera(false, cameraYaw: frames.a.camera.yaw)
            let worldB = b.withFollowingCamera(false, cameraYaw: frames.b.camera.yaw)
            mix.followsCamera = false
            mix.azimuth = Blend.angle(worldA.azimuth, worldB.azimuth, t)
            mix.aimOffset = Blend.vector(worldA.aimOffset, worldB.aimOffset, t)
            mix = mix.withFollowingCamera(Blend.choice(a.followsCamera, b.followsCamera, t),
                                          cameraYaw: frames.mix.camera.yaw)
        }
        mix.elevation = Blend.value(a.elevation, b.elevation, t)
        mix.localDistance = Blend.value(a.localDistance, b.localDistance, t)
        mix.localRadius = Blend.value(a.localRadius, b.localRadius, t)
        mix.referenceDistance = Blend.value(a.referenceDistance, b.referenceDistance, t)
        blendOwnSettings(a, b, t, into: &mix)
        return mix
    }

    /// One end travels with the camera, the other is fixed or turns (step 79). Their angles and
    /// distances are in different terms, so the end that doesn't travel is first written as the
    /// travelling light it would be for its own end's camera (`held`), and the two blend as
    /// travelling lights do, their aims with them. In the camera's terms, not the world's: a lamp carried to a spot
    /// and left there (the same place in both terms at that end) then rides with the camera
    /// all the way and stops exactly where it was left, at the size and fall-off it had; blended
    /// in the world it would cut a straight line while the camera turned. How it is held flips
    /// at the halfway point with the light kept where it is, as Follows camera does.
    /// The numbers are not held to the tiles' ranges on the way: in a deep zoom a fixed bulb a
    /// few units out is more camera distances away than a tile takes, and held to the range it
    /// would jump beside its own key.
    private static func blendIntoOrOutOfTravelling(_ a: Light, _ b: Light, _ t: Double, frames: Frames) -> Light {
        let travellingA = a.held(.travels, camera: frames.a.camera, around: frames.a.centre, keepsInRange: false)
        let travellingB = b.held(.travels, camera: frames.b.camera, around: frames.b.centre, keepsInRange: false)
        let mix = blendSettings(travellingA, travellingB, t, frames: frames)
        let end = Blend.choice(a, b, t)
        guard end.placement != .travels else { return mix }
        return mix.held(end.placement, camera: frames.mix.camera, around: frames.mix.centre, keepsInRange: false)
    }

    /// What a light is, apart from where it is held: blended whatever the two ends' placements.
    private static func blendOwnSettings(_ a: Light, _ b: Light, _ t: Double, into mix: inout Light) {
        mix.size = Blend.value(a.size, b.size, t)
        mix.brightness = Blend.value(a.brightness, b.brightness, t)
        mix.colour = Blend.vector(a.colour, b.colour, t)
        mix.beamWidth = Blend.value(a.beamWidth, b.beamWidth, t)
        mix.beamEdge = Blend.value(a.beamEdge, b.beamEdge, t)
        mix.falloff = Blend.value(a.falloff, b.falloff, t)
        mix.distanceAhead = Blend.value(a.distanceAhead, b.distanceAhead, t)
    }

    /// The same light at `fraction` of its brightness: fading in or out during a blend.
    func dimmed(by fraction: Double) -> Light {
        var light = self
        light.brightness *= fraction
        return light
    }
}

// MARK: The view (the timeline's Camera track)

nonisolated extension OrbitCamera {
    /// Distance on a log scale: from 0.01 to 10 the camera covers each factor of ten in the same
    /// time, instead of rushing through the close-up part at the end. Target progress is coupled
    /// to `(d(t) − d_a) / (d_b − d_a)` (falling back smoothly to linear `t` when distances match),
    /// so zooming closely onto a surface point between keys flies straight along the ray instead
    /// of plunging inside the fractal. Yaw goes the short way round; pitch stays inside ±89°.
    static func blend(_ a: OrbitCamera, _ b: OrbitCamera, _ t: Double) -> OrbitCamera {
        if t <= 0 { return a }
        if t >= 1 { return b }
        var mix = a
        let distance = Blend.logScale(a.distance, b.distance, t)
        let targetT = targetProgress(from: a.distance, to: b.distance, t: t)
        mix.target = Blend.vector(a.target, b.target, targetT)
        mix.distance = distance
        mix.yaw = Blend.angle(a.yaw, b.yaw, t)
        mix.pitch = Blend.value(a.pitch, b.pitch, t)
        mix.fieldOfView = Blend.value(a.fieldOfView, b.fieldOfView, t)
        return mix
    }

    /// Normalized log-distance progress `(d(t) − d_a) / (d_b − d_a)` evaluated via `expm1` so
    /// nearly-equal distances fall back smoothly to linear `t` without cancellation.
    static func targetProgress(from a: Double, to b: Double, t: Double) -> Double {
        guard a > 0, b > 0, a != b else { return t }
        let logRatio = log(b / a)
        guard abs(logRatio) > 1e-7 else { return t }
        return (expm1(t * logRatio) / expm1(logRatio)).clamped(to: 0...1)
    }
}

nonisolated extension Lens {
    /// Relative aperture and focus blend straight; polygonal blades blend when both ends are
    /// polygonal and switch at halfway when transitioning from circular. A pinhole end
    /// (aperture 0) blurs nothing, so the blur's shape and turn stay the other end's.
    static func blend(_ a: Lens, _ b: Lens, _ t: Double) -> Lens {
        var mix = a
        mix.aperture = Blend.value(a.aperture, b.aperture, t)
        mix.focus = Blend.value(a.focus, b.focus, t)
        let (aBlurs, bBlurs) = (a.aperture > 0, b.aperture > 0)
        mix.bokehBlades = Blend.activeSide(a.bokehBlades, b.bokehBlades, t, aOn: aBlurs, bOn: bBlurs) { a, b, t in
            a >= Lens.bokehBladeMinPolygon && b >= Lens.bokehBladeMinPolygon
                ? Blend.whole(a, b, t) : Blend.choice(a, b, t)
        }
        mix.bokehRotation = Blend.activeSide(a.bokehRotation, b.bokehRotation, t, aOn: aBlurs, bOn: bBlurs,
                                             with: Blend.value)
        return mix
    }
}

nonisolated extension Post {
    /// Numbers straight; the tone map has no in-between, so it switches at the halfway point.
    static func blend(_ a: Post, _ b: Post, _ t: Double) -> Post {
        var mix = a
        mix.exposure = Blend.value(a.exposure, b.exposure, t)
        mix.toneMap = Blend.choice(a.toneMap, b.toneMap, t)
        mix.vignette = Blend.value(a.vignette, b.vignette, t)
        mix.grain = Blend.value(a.grain, b.grain, t)
        mix.bloom = Blend.value(a.bloom, b.bloom, t)
        // Threshold and radius show only while Bloom is above 0: an end without bloom keeps
        // the other end's, and the amount alone fades it.
        mix.bloomThreshold = Blend.activeSide(a.bloomThreshold, b.bloomThreshold, t,
                                              aOn: a.bloom > 0, bOn: b.bloom > 0, with: Blend.value)
        mix.bloomRadius = Blend.activeSide(a.bloomRadius, b.bloomRadius, t,
                                           aOn: a.bloom > 0, bOn: b.bloom > 0, with: Blend.value)
        mix.chromaticAberration = Blend.value(a.chromaticAberration, b.chromaticAberration, t)
        mix.depthAberration = Blend.value(a.depthAberration, b.depthAberration, t)
        mix.lensDistortion = Blend.value(a.lensDistortion, b.lensDistortion, t)
        mix.grade = .blend(a.grade, b.grade, t)
        mix.curve = .blend(a.curve, b.curve, t)
        return mix
    }
}

nonisolated extension ToneCurveSpline {
    static func blend(_ a: ToneCurveSpline, _ b: ToneCurveSpline, _ t: Double) -> ToneCurveSpline {
        func channel(_ a: Channel, _ b: Channel) -> Channel {
            var mix = a
            mix.blacks = Blend.value(a.blacks, b.blacks, t)
            mix.shadows = Blend.value(a.shadows, b.shadows, t)
            mix.midtones = Blend.value(a.midtones, b.midtones, t)
            mix.highlights = Blend.value(a.highlights, b.highlights, t)
            mix.whites = Blend.value(a.whites, b.whites, t)
            return mix
        }
        var mix = a
        mix.all = channel(a.all, b.all)
        mix.red = channel(a.red, b.red)
        mix.green = channel(a.green, b.green)
        mix.blue = channel(a.blue, b.blue)
        return mix
    }
}

nonisolated extension Grade {
    static func blend(_ a: Grade, _ b: Grade, _ t: Double) -> Grade {
        func channel(_ a: Channel, _ b: Channel) -> Channel {
            var mix = a
            mix.lift = Blend.value(a.lift, b.lift, t)
            mix.gamma = Blend.value(a.gamma, b.gamma, t)
            mix.gain = Blend.value(a.gain, b.gain, t)
            return mix
        }
        var mix = a
        mix.all = channel(a.all, b.all)
        mix.red = channel(a.red, b.red)
        mix.green = channel(a.green, b.green)
        mix.blue = channel(a.blue, b.blue)
        return mix
    }
}

nonisolated extension SceneModel {
    /// Two whole scenes, camera included: neighbouring keys of a timeline track. The ends are exact
    /// (the blend is skipped there), as with the mixer. `lightFrames`, if given, are the views at
    /// the two ends and now, for lights held differently at the two ends (`Light.blend`); the
    /// Lights track holds no camera or placement of its own, so the timeline passes the Camera
    /// and Placement tracks'.
    static func blend(_ a: SceneModel, _ b: SceneModel, _ t: Double,
                      lightFrames: Light.Frames? = nil) -> SceneModel {
        if t <= 0 { return a }
        if t >= 1 { return b }
        // A copy of A, so a part with no blend line stays A's instead of resetting to its default
        // (step 27d). `EverySettingTests` fails for a setting that doesn't move with the blend.
        var mix = a
        mix.camera = .blend(a.camera, b.camera, t)
        mix.fractal = .blend(a.fractal, b.fractal, t)
        mix.placement = .blend(a.placement, b.placement, t)
        mix.lighting = .blend(a.lighting, b.lighting, t, frames: lightFrames ?? (
            Light.Frame(camera: a.camera, centre: a.placement.position),
            Light.Frame(camera: b.camera, centre: b.placement.position),
            Light.Frame(camera: mix.camera, centre: mix.placement.position)))
        mix.ground = .blend(a.ground, b.ground, t)
        mix.material = .blend(a.material, b.material, t)
        mix.lens = .blend(a.lens, b.lens, t)
        mix.post = .blend(a.post, b.post, t)
        return mix
    }
}
