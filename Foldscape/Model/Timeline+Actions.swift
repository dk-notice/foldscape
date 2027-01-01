import Foundation

/// One-click Quick Loops, Close Loop, Duplicate Key, and Stretch Keys to Length (step 57a).
/// All live in the model so every operation is pure, deterministic, and unit-testable without UI.
nonisolated extension Timeline {
    /// Curated 1-click loop presets. Each writes only the track(s) it animates so Turntable,
    /// 4D Unfold, and Color Flow can be layered together cleanly in three clicks.
    enum QuickLoop: String, CaseIterable, Identifiable {
        case turntable360
        case unfold4D
        case colorFlow
        case mixerPingPong

        var id: String { rawValue }

        var title: String {
            switch self {
            case .turntable360: "Turntable 360°"
            case .unfold4D: "4D Unfold 0°→360°"
            case .colorFlow: "Color Flow 0→1"
            case .mixerPingPong: "A↔B Ping-Pong"
            }
        }

        var undoActionName: String { "Quick Loop: \(title)" }

        var explanation: String {
            switch self {
            case .turntable360:
                "Orbit the camera one full 360° turn around the shape (Camera track)"
            case .unfold4D:
                "Enable 4D Slice and unfold the fractal continuously from 0° to 360° (Shape track)"
            case .colorFlow:
                "Sweep Gradient Offset from 0 to 1 (Surface track)"
            case .mixerPingPong:
                "Morph smoothly from A to Mixer B at the midpoint and back to A (active Mixer tracks)"
            }
        }
    }

    // MARK: Close Loop

    /// True when at least one track has keys and either lacks a key at the end or its end key
    /// differs from its first key (so Close Loop has work to do).
    var canCloseLoop: Bool {
        tracks.contains { track in
            guard let first = track.keys.first, let last = track.keys.last else { return false }
            if track.keys.count == 1 { return length - first.time >= Self.minimumGap }
            return !Self.isSameMoment(last.time, length) || last.scene != first.scene
        }
    }

    /// Copies Key 1's settings of every keyed track to the end (`length`) so the animation loops
    /// back seamlessly to its start. Returns true if any track changed.
    @discardableResult
    mutating func closeLoop() -> Bool {
        guard canCloseLoop else { return false }
        let end = length
        var changed = false
        for name in Track.Name.allCases {
            let current = track(name)
            guard let first = current.keys.first, let last = current.keys.last else { continue }
            if current.keys.count >= 2, Self.isSameMoment(last.time, end) {
                if last.scene != first.scene || last.time != end || last.turns != 0 {
                    updateTrack(name) { track in
                        let idx = track.keys.count - 1
                        // Fresh id so `keepingCameras(of:)` lets a closed Camera end key keep Key 1's view.
                        track.keys[idx].id = UUID()
                        track.keys[idx].scene = first.scene
                        track.keys[idx].time = end
                        track.keys[idx].turns = 0
                        track.keys[idx].outHandle = nil
                    }
                    changed = true
                }
            } else if current.keys.count == 1, end - first.time < Self.minimumGap {
                continue
            } else if end - last.time >= Self.minimumGap {
                insertKey(Track.Key(time: end, easing: first.easing, scene: first.scene, turns: 0), into: name)
                changed = true
            } else if current.keys.count >= 2 {
                // Last key sits within a single minimumGap of the end: pull it onto the end with Key 1's settings.
                updateTrack(name) { track in
                    let idx = track.keys.count - 1
                    track.keys[idx].id = UUID()
                    track.keys[idx].scene = first.scene
                    track.keys[idx].time = end
                    track.keys[idx].turns = 0
                }
                changed = true
            }
        }
        return changed
    }

    // MARK: Duplicate Key

    /// Computes a clean nearby time for duplicating moment `index` in `names` (preferring up to
    /// +1 s after the key, or halfway to the next key; falling back before the key when right at
    /// the end). Returns nil if there is no room at least `minimumGap` away.
    func duplicateTargetTime(forMomentAt index: Int, in names: [Track.Name] = Track.Name.allCases) -> Double? {
        duplicateTargetTime(forMomentAt: index, among: moments(in: names, comparingKeys: false).map(\.time),
                            allTimes: moments(in: Track.Name.allCases, comparingKeys: false).map(\.time))
    }

    /// The same, given the times of the row's moments (`rowTimes`) and of every track's
    /// (`allTimes`), both in order: the strip asks for each of its marks at every redraw, and makes the two
    /// lists once.
    func duplicateTargetTime(forMomentAt index: Int, among rowTimes: [Double], allTimes: [Double]) -> Double? {
        guard rowTimes.indices.contains(index) else { return nil }
        let sourceTime = rowTimes[index]

        var candidate: Double?
        var lowerBound: Double = 0
        var upperBound: Double = length

        // Prefer placing the duplicate after the source key.
        if index + 1 < rowTimes.count {
            let nextTime = rowTimes[index + 1]
            let gap = nextTime - sourceTime
            if gap >= 2 * Self.minimumGap {
                candidate = sourceTime + min(1.0, gap / 2)
                lowerBound = sourceTime + Self.minimumGap
                upperBound = nextTime - Self.minimumGap
            }
        } else {
            let gap = length - sourceTime
            if gap >= Self.minimumGap {
                candidate = gap >= 1.0 ? sourceTime + 1.0 : (gap >= 2 * Self.minimumGap ? sourceTime + gap / 2 : length)
                lowerBound = sourceTime + Self.minimumGap
                upperBound = length
            }
        }

        // Fall back to placing the duplicate before the source key (e.g. when duplicating a key at `length`).
        if candidate == nil {
            if index > 0 {
                let prevTime = rowTimes[index - 1]
                let gap = sourceTime - prevTime
                if gap >= 2 * Self.minimumGap {
                    candidate = sourceTime - min(1.0, gap / 2)
                    lowerBound = prevTime + Self.minimumGap
                    upperBound = sourceTime - Self.minimumGap
                }
            } else {
                let gap = sourceTime
                if gap >= Self.minimumGap {
                    candidate = gap >= 1.0 ? sourceTime - 1.0 : (gap >= 2 * Self.minimumGap ? sourceTime - gap / 2 : 0)
                    lowerBound = 0
                    upperBound = sourceTime - Self.minimumGap
                }
            }
        }

        guard var target = candidate, lowerBound <= upperBound else { return nil }
        target = target.clamped(to: lowerBound...upperBound)

        // Snap onto an existing moment from another track if within `minimumGap`, so the All keys
        // row never ends up with two marks closer than `minimumGap`.
        // The nearest other moment is one of the two either side of `target` (the times are in
        // order): found by halving, since the strip asks for every mark and a look through
        // every time for each was 7 % of a redraw at 1,000 key times.
        var low = 0, high = allTimes.count
        while low < high {
            let middle = (low + high) / 2
            if allTimes[middle] < target { low = middle + 1 } else { high = middle }
        }
        var below = low - 1, above = low
        while below >= 0, Self.isSameMoment(allTimes[below], sourceTime) { below -= 1 }
        while above < allTimes.count, Self.isSameMoment(allTimes[above], sourceTime) { above += 1 }
        let either = [below, above].filter(allTimes.indices.contains).map { allTimes[$0] }
        // The earlier one when both are as near.
        if let near = either.min(by: { abs($0 - target) < abs($1 - target) }),
           abs(near - target) < Self.minimumGap,
           (lowerBound...upperBound).contains(near) {
            target = near
        }
        return target
    }

    /// Duplicates the keys of `names` at moment `index` to a nearby time (`duplicateTargetTime`).
    /// Returns the new key's time, or nil if there was no room.
    @discardableResult
    mutating func duplicateMoment(at index: Int, in names: [Track.Name] = Track.Name.allCases) -> Double? {
        let rowMoments = moments(in: names)
        guard rowMoments.indices.contains(index),
              let target = duplicateTargetTime(forMomentAt: index, in: names) else { return nil }
        let sourceTime = rowMoments[index].time
        for name in names {
            let t = track(name)
            guard let k = t.keyIndex(at: sourceTime) else { continue }
            let source = t.keys[k]
            insertKey(Track.Key(time: target, easing: source.easing, scene: source.scene, turns: 0), into: name)
        }
        return target
    }

    // MARK: Stretch Keys to Length

    /// True when the timeline has at least two moments whose span does not already fill `0...length`.
    var canStretchToLength: Bool { canStretchToLength(moments: moments) }

    /// The same, for a caller that already holds `moments` (the strip, at every redraw).
    func canStretchToLength(moments all: [Moment]) -> Bool {
        guard all.count >= 2, let first = all.first?.time, let last = all.last?.time else { return false }
        let span = last - first
        guard span > 1e-6 else { return false }
        return first > 1e-6 || abs(last - length) > 1e-6
    }

    /// Proportionally rescales every key's timestamp so the first moment lands at `0` and the last
    /// moment lands at `length`. Because `length >= last >= last - first`, gaps only expand or hold.
    @discardableResult
    mutating func stretchToLength() -> Bool {
        guard canStretchToLength else { return false }
        let all = moments
        let first = all.first!.time
        let last = all.last!.time
        let span = last - first
        let targetLength = length
        for name in Track.Name.allCases {
            updateTrack(name) { track in
                for k in track.keys.indices {
                    let old = track.keys[k].time
                    if Self.isSameMoment(old, first) {
                        track.keys[k].time = 0
                    } else if Self.isSameMoment(old, last) {
                        track.keys[k].time = targetLength
                    } else {
                        track.keys[k].time = (((old - first) / span) * targetLength).clamped(to: 0...targetLength)
                    }
                }
            }
        }
        self = clamped()
        return true
    }
}

nonisolated extension SceneDocument {
    /// Whether `loop` can be applied to this document right now (`A↔B Ping-Pong` needs Mixer B).
    func canApplyQuickLoop(_ loop: Timeline.QuickLoop) -> Bool {
        switch loop {
        case .turntable360, .unfold4D, .colorFlow: true
        case .mixerPingPong: mixer.canSwap
        }
    }

    /// Applies one of the 1-click Quick Loops starting from `baseScene` (the paused picture at the
    /// cursor, without mixer blending for A↔B). Returns true when applied.
    @discardableResult
    mutating func applyQuickLoop(_ loop: Timeline.QuickLoop, baseScene: SceneModel) -> Bool {
        let end = timeline.length
        switch loop {
        case .turntable360:
            let camScene = Track.Name.camera.isolated(baseScene)
            timeline.setKeys([
                Track.Key(time: 0, easing: .steady, scene: camScene, turns: 1),
                Track.Key(time: end, easing: .steady, scene: camScene, turns: 0),
            ], of: .camera)
            return true

        case .unfold4D:
            var start = baseScene
            start.fractal.slice4D.isEnabled = true
            start.fractal.slice4D.foldAngle = 0
            var finish = start
            finish.fractal.slice4D.foldAngle = 360
            timeline.setKeys([
                Track.Key(time: 0, easing: .steady, scene: Track.Name.shape.isolated(start)),
                Track.Key(time: end, easing: .steady, scene: Track.Name.shape.isolated(finish)),
            ], of: .shape)
            return true

        case .colorFlow:
            var start = baseScene
            start.material.gradientOffset = 0
            var finish = start
            finish.material.gradientOffset = 1
            timeline.setKeys([
                Track.Key(time: 0, easing: .steady, scene: Track.Name.surface.isolated(start)),
                Track.Key(time: end, easing: .steady, scene: Track.Name.surface.isolated(finish)),
            ], of: .surface)
            return true

        case .mixerPingPong:
            guard mixer.canSwap else { return false }
            let activeTracks = Mixer.Channel.tracks.filter { mixer.weights[$0] > 0 }
            guard !activeTracks.isEmpty else { return false }
            var fullMix = mixer
            fullMix.amount = 1
            let midScene = fullMix.applied(to: baseScene).clamped()
            let mid = end / 2
            for name in activeTracks {
                let startIso = name.isolated(baseScene)
                let midIso = name.isolated(midScene)
                timeline.setKeys([
                    Track.Key(time: 0, easing: .ease, scene: startIso),
                    Track.Key(time: mid, easing: .ease, scene: midIso),
                    Track.Key(time: end, easing: .ease, scene: startIso),
                ], of: name)
            }
            mixer.amount = 0
            return true
        }
    }
}
