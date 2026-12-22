import Foundation

/// How the camera travels through the Camera track's keys (step 12d, owner asked for both):
/// - straight: from key to key in straight blends (`OrbitCamera.blend`). Simple, but the camera
///   turns sharply at each key, changing direction and speed at once.
/// - smooth: on a curve through all the keys, so it flows through them. The curve is a monotone
///   cubic (Fritsch and Carlson's, as in PCHIP): between two keys each value stays between those
///   keys' values, so the camera never swings wider than the keys, the usual worry with splines.
///   The price: where a value turns back (yaw swinging left, then right) it comes to rest at that
///   key, as if eased.
/// Only the camera follows the curve; every other track blends straight. Easing still reshapes the
/// time between keys, so Ease and Hold work the same on both paths.
nonisolated extension Timeline {
    enum CameraPath: String, Codable, CaseIterable {
        case straight
        case smooth
    }

    /// The camera on the smooth path at `time`, between Camera key `i` and the next.
    func smoothCamera(at time: Double, after i: Int) -> OrbitCamera {
        let keys = track(.camera).keys
        // The four keys around the stretch (fewer at the ends); their values come in relative to
        // key i, so key i itself is exact.
        let range = max(0, i - 1)...min(keys.count - 1, i + 2)
        let times = range.map { keys[$0].time }
        let cameras = range.map { keys[$0].scene.camera }
        let j = i - range.lowerBound  // key i's place in the arrays
        func curve(_ values: [Double]) -> Double {
            MonotoneCubic.value(times: times, values: values, segment: j, at: time)
        }
        let distance = exp(curve(cameras.map { log($0.distance) }))  // log scale, as straight
        let cubicTarget = SIMD3(curve(cameras.map(\.target.x)), curve(cameras.map(\.target.y)),
                                curve(cameras.map(\.target.z)))
        // Couple target progress to `(d(t) − d_a) / (d_b − d_a)` when key distances change so a
        // deep zoom onto a surface flies straight along the ray instead of plunging inside the
        // fractal; blend smoothly back to the cubic spline when distances match so constant-distance
        // pans keep smooth curves without corners.
        let dA = cameras[j].distance, dB = cameras[j + 1].distance
        let logSpan = abs(log(dB / dA))
        let target: SIMD3<Double>
        if logSpan <= 0.01 {
            target = cubicTarget
        } else {
            let s = ((distance - dA) / (dB - dA)).clamped(to: 0...1)
            let coupledTarget = Blend.vector(cameras[j].target, cameras[j + 1].target, s)
            let raw = ((logSpan - 0.01) / (0.1 - 0.01)).clamped(to: 0...1)
            let weight = raw * raw * (3 - 2 * raw)
            target = Blend.vector(cubicTarget, coupledTarget, weight)
        }
        return OrbitCamera(target: target,
                           distance: distance,
                           yaw: remainder(smoothYaw(at: time, after: i), 360),
                           pitch: curve(cameras.map(\.pitch)),
                           fieldOfView: curve(cameras.map(\.fieldOfView)))
    }

    /// The smooth path's yaw at `time`, between Camera key `i` and the next, counted on from key
    /// i's own yaw without folding into ±180°: a spin of four turns ends 1440° further.
    private func smoothYaw(at time: Double, after i: Int) -> Double {
        let keys = track(.camera).keys
        let range = max(0, i - 1)...min(keys.count - 1, i + 2)
        let turns = range.map { Double(keys[$0].turns) * 360 }
        let j = i - range.lowerBound
        // Each step the short way round plus its key's whole turns (step 38d), so the curve
        // spins only as asked.
        let folded = range.map { keys[$0].scene.camera.yaw }
        var yaws = folded
        for k in stride(from: j + 1, to: yaws.count, by: 1) {
            yaws[k] = yaws[k - 1] + remainder(folded[k] - folded[k - 1], 360) + turns[k - 1]
        }
        for k in stride(from: j - 1, through: 0, by: -1) {
            yaws[k] = yaws[k + 1] - remainder(folded[k + 1] - folded[k], 360) - turns[k]
        }
        return MonotoneCubic.value(times: range.map { keys[$0].time }, values: yaws, segment: j, at: time)
    }

    /// How far the camera has turned at `time` since the Camera key before it, whole turns
    /// included, when it is on the smooth path there; nil where it isn't (`camera(at:)`'s rule).
    /// A key added inside a spin shares the turns by this (`Track.splitTurns`).
    func smoothYawTurned(at time: Double) -> Double? {
        let track = track(.camera)
        guard cameraPath == .smooth, track.keys.count > 2, let (i, t) = track.segment(at: time) else { return nil }
        let from = track.keys[i].time, to = track.keys[i + 1].time
        return smoothYaw(at: from + t * (to - from), after: i) - track.keys[i].scene.camera.yaw
    }
}

/// A curve through points (time, value) that is smooth (no corner at a point) and never goes
/// beyond its neighbouring points' values (Fritsch–Carlson, "Monotone piecewise cubic
/// interpolation", 1980; the slopes are Fritsch and Butland's weighted harmonic mean, as in PCHIP).
nonisolated enum MonotoneCubic {
    /// The value at `t` between point `segment` and the next. Times must increase.
    static func value(times: [Double], values: [Double], segment i: Int, at t: Double) -> Double {
        let h = times[i + 1] - times[i]
        let s = ((t - times[i]) / h).clamped(to: 0...1)
        let m0 = slope(times, values, at: i), m1 = slope(times, values, at: i + 1)
        // Cubic Hermite: the two values and the two slopes.
        let s2 = s * s, s3 = s2 * s
        return (2 * s3 - 3 * s2 + 1) * values[i] + (s3 - 2 * s2 + s) * h * m0
            + (-2 * s3 + 3 * s2) * values[i + 1] + (s3 - s2) * h * m1
    }

    /// The curve's slope at point `k`: at the ends the slope towards the neighbour; between two
    /// stretches 0 where the values turn back (so nothing overshoots), otherwise a weighted harmonic
    /// mean of the two stretches' slopes, never more than three times the smaller.
    static func slope(_ times: [Double], _ values: [Double], at k: Int) -> Double {
        func secant(_ a: Int) -> Double { (values[a + 1] - values[a]) / (times[a + 1] - times[a]) }
        if k == 0 { return secant(0) }
        if k == values.count - 1 { return secant(k - 1) }
        let before = secant(k - 1), after = secant(k)
        guard before * after > 0 else { return 0 }
        let hBefore = times[k] - times[k - 1], hAfter = times[k + 1] - times[k]
        let w1 = 2 * hAfter + hBefore, w2 = hAfter + 2 * hBefore
        return (w1 + w2) / (w1 / before + w2 / after)
    }
}
