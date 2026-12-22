import Foundation

/// Pure model operations behind the Spline Curve Editor (step 57b):
/// - Sampling any numeric parameter's exact animated curve (reflecting easing, cubic Bézier
///   handles, Smooth Camera, and full turns).
/// - Updating a key's parameter value and cubic Bézier handles.
/// - `Smooth Tangents` (Fritsch–Butland monotone C¹ slopes converted directly into `[0, 1]` handles).
/// - `Init Keys [0,1]` (ensuring start `0 s` and end `length` keys exist on the plotted track
///   without disturbing middle keys or current values).
nonisolated extension Timeline {
    /// One plotted key point in the curve editor for a chosen `CurveParameter`.
    struct CurveKeyPoint: Equatable, Identifiable {
        let id: UUID
        let index: Int
        let time: Double
        /// Value in model units (unrolled continuously across ±180° for wrapping angles / turns).
        let value: Double
        let easing: Easing
        let inHandle: CurveHandle?
        let outHandle: CurveHandle?
        /// True when this key doesn't have the setting (`CurveParameter.isPresent`): `value` is the
        /// nearest real key's (held), and the dot moves in time only.
        let isAbsent: Bool
        /// Effective handles used for drawing the tangent stems even when no custom handle is set.
        var effectiveInHandle: CurveHandle { inHandle ?? CurveHandle.defaultIn(for: easing) }
        var effectiveOutHandle: CurveHandle { outHandle ?? CurveHandle.defaultOut(for: easing) }
    }

    struct CurveSample: Equatable {
        let time: Double
        let value: Double
    }

    /// Everything the Spline Curve Editor needs to draw one parameter's curve and handles.
    struct CurvePlot: Equatable {
        let keys: [CurveKeyPoint]
        let samples: [CurveSample]
        /// Value shown when the track has no keys yet (flat dashed reference line).
        let liveValue: Double
    }

    // MARK: Sampling

    /// Samples `parameter` across `0...length` using the exact timeline evaluation rules.
    /// `samplesPerSegment` controls visual curve resolution between adjacent keys.
    func curvePlot(for parameter: CurveParameter, over live: SceneModel,
                   samplesPerSegment: Int = 36) -> CurvePlot {
        let track = track(parameter.track)
        let liveValue = parameter.get(live)
        guard !track.keys.isEmpty else {
            return CurvePlot(keys: [], samples: [], liveValue: liveValue)
        }

        // Unroll key values for wrapping angles (and whole turns on Camera yaw) so continuous
        // spins and short-way crossings plot smoothly without ±180° jumps.
        let unrolledKeyValues = unrolledValues(for: parameter, in: track)
        let keyPoints: [CurveKeyPoint] = track.keys.enumerated().map { index, key in
            let precededByHold = index > 0 && track.keys[index - 1].easing == .hold
            return CurveKeyPoint(
                id: key.id,
                index: index,
                time: key.time,
                value: unrolledKeyValues[index],
                easing: key.easing,
                inHandle: (index > 0 && !precededByHold) ? key.inHandle : nil,
                outHandle: (index + 1 < track.keys.count && key.easing != .hold) ? key.outHandle : nil,
                isAbsent: parameter.isPresent.map { !$0(key.scene) } ?? false
            )
        }

        var samples: [CurveSample] = []
        let first = keyPoints[0]
        if first.time > 0 {
            samples.append(CurveSample(time: 0, value: first.value))
        }
        samples.append(CurveSample(time: first.time, value: first.value))

        let steps = max(2, samplesPerSegment)
        let evaluatesFullCamera = parameter.track == .camera
        let isCameraYaw = parameter.id == "camera.yaw"
        let isPlacementSpin = parameter.id == "placement.rotation[1]"
        let keyTimes = track.keys.map(\.time)
        for i in 0..<(track.keys.count - 1) {
            let from = track.keys[i]
            let to = track.keys[i + 1]
            let v0 = unrolledKeyValues[i]
            let v1 = unrolledKeyValues[i + 1]

            if from.easing == .hold {
                // Step hold: stay flat right up to the next key, then jump cleanly.
                samples.append(CurveSample(time: to.time, value: v0))
                samples.append(CurveSample(time: to.time, value: v1))
                continue
            }

            for step in 1..<steps {
                let u = Double(step) / Double(steps)
                let tTime = from.time + (to.time - from.time) * u
                let shapedT = Timeline.shaped(u, leaving: from.easing, arriving: to.easing,
                                              outHandle: from.outHandle, inHandle: to.inHandle)
                let value: Double
                if isCameraYaw {
                    // Evaluate unrolled yaw directly so steep Bézier handles and high `turns`
                    // never wrap backward across ±180° between discrete plot samples.
                    if cameraPath == .smooth, track.keys.count > 2 {
                        let easedTime = from.time + shapedT * (to.time - from.time)
                        value = MonotoneCubic.value(times: keyTimes, values: unrolledKeyValues, segment: i, at: easedTime)
                    } else {
                        value = v0 + (v1 - v0) * shapedT
                    }
                } else if isPlacementSpin, from.turns != 0 {
                    // `Rotation.degrees(of:)` folds Euler Y into −90°…90° across ±90° gimbal flips;
                    // plot the continuous world-Y spin progress directly on turning segments.
                    value = v0 + (v1 - v0) * shapedT
                } else {
                    let sampledScene: SceneModel
                    if evaluatesFullCamera {
                        var s = live
                        if let cam = camera(at: tTime) { s.camera = cam }
                        sampledScene = s
                    } else {
                        sampledScene = track.scene(at: tTime, cameraYaw: { self.camera(at: $0)?.yaw ?? live.camera.yaw }) ?? live
                    }
                    var raw = parameter.get(sampledScene)
                    if let isPresent = parameter.isPresent, !isPresent(sampledScene) {
                        // Between two keys that both lack the setting, playback has none either:
                        // the getter would give its stand-in, so join the two keys' held values.
                        raw = v0 + (v1 - v0) * shapedT
                    } else if parameter.wrapsAngle {
                        // Anchor unrolling to the monotonic expected path `v0 + (v1 - v0) * shapedT`
                        // so Placement turns and steep handles stay continuous without wrapping backward.
                        let expected = v0 + (v1 - v0) * shapedT
                        raw = expected + remainder(raw - expected, 360)
                    }
                    value = raw
                }
                samples.append(CurveSample(time: tTime, value: value))
            }
            samples.append(CurveSample(time: to.time, value: v1))
        }

        if let last = keyPoints.last, last.time < length {
            samples.append(CurveSample(time: length, value: last.value))
        }

        return CurvePlot(keys: keyPoints, samples: samples, liveValue: liveValue)
    }

    /// Key values along `track`, unrolled continuously for wrapping angles (including `turns × 360°`
    /// on Camera yaw and Placement up-axis turn) so handles and `Smooth Tangents` operate on true continuous deltas.
    func unrolledValues(for parameter: CurveParameter, in track: Track) -> [Double] {
        guard !track.keys.isEmpty else { return [] }
        var values = track.keys.map { parameter.get($0.scene) }
        if let isPresent = parameter.isPresent {
            // A key without the setting takes what playback shows there, not the getter's stand-in.
            let present = track.keys.map { isPresent($0.scene) }
            for i in values.indices where !present[i] {
                if let faded = parameter.valueWhenAbsent {
                    values[i] = faded
                } else if let real = present[..<i].lastIndex(of: true) ?? present[i...].firstIndex(of: true) {
                    values[i] = values[real]
                }
            }
        }
        guard parameter.wrapsAngle else { return values }
        let includesTurns = parameter.includesTurns
        for i in 1..<values.count {
            let turnDegrees = includesTurns ? Double(track.keys[i - 1].turns) * 360 : 0
            values[i] = values[i - 1] + remainder(values[i] - values[i - 1], 360) + turnDegrees
        }
        return values
    }

    // MARK: Direct Key & Handle Edits

    /// Updates `parameter`'s value on key `keyID` of `parameter.track`, clamping to valid ranges.
    /// Returns true if the key was found and updated.
    @discardableResult
    mutating func setKeyValue(_ value: Double, of parameter: CurveParameter, keyID: UUID) -> Bool {
        var changed = false
        updateTrack(parameter.track) { track in
            guard let index = track.keys.firstIndex(where: { $0.id == keyID }) else { return }
            var edited = track.keys[index].scene
            parameter.set(&edited, value)
            edited = parameter.track.isolated(edited.clamped())
            if edited != track.keys[index].scene {
                track.keys[index].scene = edited
                changed = true
            }
        }
        return changed
    }

    /// Updates the incoming and/or outgoing cubic Bézier timing handles of key `keyID` in `trackName`.
    /// Passing a non-nil inner value sets that handle (clamped to `0...1`); first keys always keep
    /// `inHandle == nil`, and last or Hold keys always keep `outHandle == nil`.
    @discardableResult
    mutating func setHandles(
        ofKeyID keyID: UUID,
        in trackName: Track.Name,
        inHandle: CurveHandle?? = nil,
        outHandle: CurveHandle?? = nil
    ) -> Bool {
        var changed = false
        updateTrack(trackName) { track in
            guard let index = track.keys.firstIndex(where: { $0.id == keyID }) else { return }
            if let inHandle {
                let canArrive = index > 0 && track.keys[index - 1].easing != .hold
                let nextIn = canArrive ? inHandle?.clamped() : nil
                if track.keys[index].inHandle != nextIn {
                    track.keys[index].inHandle = nextIn
                    changed = true
                }
            }
            if let outHandle {
                let canLeave = index + 1 < track.keys.count && track.keys[index].easing != .hold
                let nextOut = canLeave ? outHandle?.clamped() : nil
                if track.keys[index].outHandle != nextOut {
                    track.keys[index].outHandle = nextOut
                    changed = true
                }
            }
        }
        return changed
    }

    /// True when any key of `names` at `time` carries an active custom Bézier handle.
    func hasCustomHandles(at time: Double, in names: [Track.Name] = Track.Name.allCases) -> Bool {
        names.contains { name in
            let t = track(name)
            guard let k = t.keyIndex(at: time) else { return false }
            let hasIn = k > 0 && t.keys[k - 1].easing != .hold && t.keys[k].inHandle != nil
            let hasOut = k + 1 < t.keys.count && t.keys[k].easing != .hold && t.keys[k].outHandle != nil
            return hasIn || hasOut
        }
    }

    // MARK: Smooth Tangents

    /// True when `parameter.track` has at least two keys with at least one non-Hold segment.
    func canSmoothTangents(for parameter: CurveParameter) -> Bool {
        let keys = track(parameter.track).keys
        guard keys.count >= 2 else { return false }
        return keys.dropLast().contains { $0.easing != .hold }
    }

    /// Computes overshoot-free Fritsch–Butland monotone C¹ slopes for `parameter`'s keys and writes
    /// matching normalized cubic Bézier timing handles (`dx = 1/3`, `dy ∈ 0...1`) onto each non-Hold
    /// segment of `parameter.track`.
    ///
    /// Because Fritsch–Butland guarantees `0 ≤ m_k / s_i ≤ 3` on every monotonic span, multiplying
    /// by `dx = 1/3` always lands `dy` strictly inside `[0, 1]` with zero clamping distortion—giving
    /// flat ease handles at endpoints and local extrema and smooth C¹ continuity through rising or
    /// falling middle keys.
    @discardableResult
    mutating func smoothTangents(for parameter: CurveParameter) -> Bool {
        let current = track(parameter.track)
        let n = current.keys.count
        guard n >= 2 else { return false }

        let times = current.keys.map(\.time)
        let values = unrolledValues(for: parameter, in: current).map { parameter.toPlotSpace($0) }

        // Secant slope on each segment i (from key i to key i+1).
        var secants = [Double](repeating: 0, count: n - 1)
        for i in 0..<(n - 1) {
            let dt = times[i + 1] - times[i]
            secants[i] = dt > 1e-12 ? (values[i + 1] - values[i]) / dt : 0
        }

        // Target physical slope at each key k (endpoints & extrema = 0; interior monotonic = weighted harmonic mean).
        var slopes = [Double](repeating: 0, count: n)
        if n >= 3 {
            for k in 1..<(n - 1) {
                guard current.keys[k - 1].easing != .hold, current.keys[k].easing != .hold else {
                    slopes[k] = 0
                    continue
                }
                let before = secants[k - 1]
                let after = secants[k]
                guard before * after > 0 else {
                    slopes[k] = 0
                    continue
                }
                let hBefore = times[k] - times[k - 1]
                let hAfter = times[k + 1] - times[k]
                let w1 = 2 * hAfter + hBefore
                let w2 = hAfter + 2 * hBefore
                slopes[k] = (w1 + w2) / (w1 / before + w2 / after)
            }
        }

        let reach = CurveHandle.defaultReach
        // When `cameraPath == .smooth` on 3+ Camera keys, `Timeline.camera(at:)` already evaluates
        // Fritsch–Butland monotone C¹ slopes (`MonotoneCubic`) after time warping. Composing a
        // second Fritsch–Butland slope factor in the timing curve would square the interior slope
        // ratio (`m_k² / secant_i`) and kink velocity whenever adjacent segments differ in speed.
        // Passing through interior non-Hold keys with unit timing slope (`dy = reach`) preserves
        // `MonotoneCubic`'s exact C¹ continuity across every camera channel while easing smoothly
        // at endpoints and Hold boundaries.
        let usesSmoothCamera = parameter.track == .camera && cameraPath == .smooth && n > 2
        var changed = false
        updateTrack(parameter.track) { track in
            for i in 0..<(n - 1) {
                if track.keys[i].easing == .hold {
                    if track.keys[i].outHandle != nil {
                        track.keys[i].outHandle = nil
                        changed = true
                    }
                    if track.keys[i + 1].inHandle != nil {
                        track.keys[i + 1].inHandle = nil
                        changed = true
                    }
                    continue
                }
                let outDy: Double
                let inDy: Double
                if usesSmoothCamera {
                    let easeStart = i == 0 || track.keys[i - 1].easing == .hold
                    let easeEnd = i + 1 == n - 1 || track.keys[i + 1].easing == .hold
                    outDy = easeStart ? 0 : reach
                    inDy = easeEnd ? 0 : reach
                } else {
                    let secant = secants[i]
                    if abs(secant) > 1e-12 {
                        outDy = (reach * (slopes[i] / secant)).clamped(to: CurveHandle.range)
                        inDy = (reach * (slopes[i + 1] / secant)).clamped(to: CurveHandle.range)
                    } else {
                        outDy = 0
                        inDy = 0
                    }
                }
                let nextOut = CurveHandle(dx: reach, dy: outDy)
                let nextIn = CurveHandle(dx: reach, dy: inDy)
                if track.keys[i].outHandle != nextOut {
                    track.keys[i].outHandle = nextOut
                    changed = true
                }
                if track.keys[i + 1].inHandle != nextIn {
                    track.keys[i + 1].inHandle = nextIn
                    changed = true
                }
            }
            if track.keys[0].inHandle != nil {
                track.keys[0].inHandle = nil
                changed = true
            }
            if track.keys[n - 1].outHandle != nil {
                track.keys[n - 1].outHandle = nil
                changed = true
            }
        }
        return changed
    }

    // MARK: Init Keys [0,1]

    /// True when `trackName` lacks a key near `0 s` or near `length` (so `Init Keys [0,1]` has work to do).
    func canInitKeys(for trackName: Track.Name) -> Bool {
        let t = track(trackName)
        let missingStart = t.keys.first.map { $0.time >= Self.minimumGap } ?? true
        let missingEnd = t.keys.last.map { length - $0.time >= Self.minimumGap } ?? true
        return missingStart || missingEnd
    }

    /// Ensures `trackName` has keys at `0 s` and `length`, using the scene at each endpoint
    /// (preserving any existing middle keys and current values). Returns true if any key was added.
    @discardableResult
    mutating func initKeys(for trackName: Track.Name, over live: SceneModel) -> Bool {
        let t = track(trackName)
        let startMissing = t.keys.first.map { $0.time >= Self.minimumGap } ?? true
        let endMissing = t.keys.last.map { length - $0.time >= Self.minimumGap } ?? true
        guard startMissing || endMissing else { return false }

        let beforeCount = t.keys.count
        let startScene = scene(at: 0, over: live, snapsToKeys: true)
        let endScene = scene(at: length, over: live, snapsToKeys: true)

        if startMissing {
            addKey(startScene, at: 0, in: [trackName], easing: .steady)
        }
        if endMissing {
            addKey(endScene, at: length, in: [trackName], easing: .steady)
        }
        return track(trackName).keys.count > beforeCount
    }
}
