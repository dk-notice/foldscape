import Foundation
import simd

/// Palette-wide Oklab LCH nudge applied to all active gradient stops at once.
/// Hue shifts in degrees (`-180...180`), chroma scales relatively (`-1...1`, where `0` is unchanged),
/// and lightness offsets Oklab `L` (`-0.4...0.4`).
nonisolated struct GradientTune: Equatable {
    var hueDegrees = 0.0
    var chromaScale = 0.0
    var lightnessOffset = 0.0

    var isIdentity: Bool {
        hueDegrees == 0 && chromaScale == 0 && lightnessOffset == 0
    }
}

nonisolated extension Material {
    /// Reverses the active gradient stops while keeping each stop's paired `Emission` attached,
    /// mirroring stop positions within the active span and flipping segment midpoints so the ramp
    /// reads backwards. Unused tail stops stay where they are.
    mutating func reverseGradient() {
        var material = clamped()
        let count = material.gradientCount
        material.gradientColours[0..<count].reverse()
        material.gradientEmissions[0..<count].reverse()
        let oldPos = Array(material.gradientPositions[0..<count])
        let pMin = oldPos[0], pMax = oldPos[count - 1]
        for i in 0..<count {
            material.gradientPositions[i] = (pMin + (pMax - oldPos[count - 1 - i])).clamped(to: Self.gradientPositionRange)
        }
        let oldMids = Array(material.gradientMidpoints[0..<count])
        for i in 0..<(count - 1) {
            material.gradientMidpoints[i] = (1.0 - oldMids[count - 2 - i]).clamped(to: Self.gradientMidpointRange)
        }
        material.gradientMidpoints[count - 1] = (1.0 - oldMids[count - 1]).clamped(to: Self.gradientMidpointRange)
        self = material
    }

    /// Moves gradient stop `index` by `delta` (`-1` left, `+1` right) within the active stops,
    /// carrying its paired `Emission` along while keeping stop positions in place.
    @discardableResult
    mutating func moveGradientStop(from index: Int, by delta: Int) -> Bool {
        var material = clamped()
        let target = index + delta
        guard (0..<material.gradientCount).contains(index),
              (0..<material.gradientCount).contains(target),
              index != target else { return false }
        material.gradientColours.swapAt(index, target)
        material.gradientEmissions.swapAt(index, target)
        self = material
        return true
    }

    /// Inserts a new stop at `position` (`0…1`) sampled from the current ramp (colour and emission)
    /// when below `gradientCountRange.upperBound`, keeping stops sorted. Returns the new index,
    /// or `nil` when already at the maximum stop count.
    @discardableResult
    mutating func insertGradientStop(at position: Double) -> Int? {
        var material = clamped()
        let count = material.gradientCount
        guard count < Self.gradientCountRange.upperBound else { return nil }
        let clampedPos = position.clamped(to: Self.gradientPositionRange)
        let ramp = GradientRamp(material)
        let colour = ramp.colour(at: clampedPos).clampedComponents(to: Self.colourRange)
        let emission = ramp.emission(at: clampedPos).clamped(to: Self.emissionRange)
        var insertAt = count
        for i in 0..<count where clampedPos < material.gradientPositions[i] {
            insertAt = i
            break
        }
        material.gradientColours.insert(colour, at: insertAt)
        material.gradientColours.removeLast()
        material.gradientEmissions.insert(emission, at: insertAt)
        material.gradientEmissions.removeLast()
        material.gradientPositions.insert(clampedPos, at: insertAt)
        material.gradientPositions.removeLast()
        material.gradientMidpoints.insert(0.5, at: insertAt)
        material.gradientMidpoints.removeLast()
        if insertAt > 0 {
            material.gradientMidpoints[insertAt - 1] = 0.5
        } else {
            // Inserted before stop 0: reset the wrap segment midpoint too.
            material.gradientMidpoints[count] = 0.5
        }
        material.gradientCount = count + 1
        self = material.clamped()
        return insertAt
    }

    /// Duplicates stop `index` (colour and emission) just beside it when below the maximum stop
    /// count, returning the new stop's index.
    @discardableResult
    mutating func duplicateGradientStop(at index: Int) -> Int? {
        var material = clamped()
        let count = material.gradientCount
        guard count < Self.gradientCountRange.upperBound, (0..<count).contains(index) else { return nil }
        let p = material.gradientPositions[index]
        let hasLeft = index > 0
        let hasRight = index + 1 < count
        let leftGap = hasLeft ? p - material.gradientPositions[index - 1] : p
        let rightGap = hasRight ? material.gradientPositions[index + 1] - p : (1.0 - p)
        let newPos: Double
        if rightGap >= leftGap {
            let step = hasRight ? min(0.06, rightGap * 0.5) : min(0.06, max(rightGap * 0.5, 0.01))
            newPos = min(1.0, p + step)
        } else {
            let step = hasLeft ? min(0.06, leftGap * 0.5) : min(0.06, max(leftGap * 0.5, 0.01))
            newPos = max(0.0, p - step)
        }
        let colour = material.gradientColours[index]
        let emission = material.gradientEmissions[index]
        guard let inserted = material.insertGradientStop(at: newPos) else { return nil }
        material.gradientColours[inserted] = colour
        material.gradientEmissions[inserted] = emission
        self = material.clamped()
        return inserted
    }

    /// Moves stop `index` to `position` (`0…1`), sliding past neighbors if crossed while keeping
    /// its paired colour and emission attached. Returns the stop's resulting index.
    @discardableResult
    mutating func moveGradientStopPosition(from index: Int, to position: Double) -> Int {
        var material = clamped()
        let count = material.gradientCount
        guard (0..<count).contains(index) else { return index }
        let clampedPos = position.clamped(to: Self.gradientPositionRange)
        material.gradientPositions[index] = clampedPos
        var current = index
        while current > 0 && material.gradientPositions[current] < material.gradientPositions[current - 1] {
            material.gradientPositions.swapAt(current, current - 1)
            material.gradientColours.swapAt(current, current - 1)
            material.gradientEmissions.swapAt(current, current - 1)
            current -= 1
        }
        while current + 1 < count && material.gradientPositions[current] > material.gradientPositions[current + 1] {
            material.gradientPositions.swapAt(current, current + 1)
            material.gradientColours.swapAt(current, current + 1)
            material.gradientEmissions.swapAt(current, current + 1)
            current += 1
        }
        self = material.clamped()
        return current
    }

    /// Sets the midpoint bias of segment `index` (`0..<gradientCount`), clamped to `0.05…0.95`.
    mutating func setGradientMidpoint(at index: Int, to value: Double) {
        var material = clamped()
        guard (0..<material.gradientCount).contains(index) else { return }
        material.gradientMidpoints[index] = value.clamped(to: Self.gradientMidpointRange)
        self = material
    }

    /// Spaces active stops evenly for the current Wrap/Clamp mode, leaving colours and emissions intact.
    mutating func distributeGradientStopsEvenly() {
        var material = clamped()
        let defaults = Self.defaultGradientPositions(count: material.gradientCount, isClamped: material.gradientClamp)
        for i in 0..<material.gradientCount {
            material.gradientPositions[i] = defaults[i]
        }
        self = material
    }

    /// Resets all active segment midpoints back to 0.5.
    mutating func resetGradientMidpoints() {
        var material = clamped()
        for i in 0..<material.gradientCount {
            material.gradientMidpoints[i] = 0.5
        }
        self = material
    }

    /// Switches Wrap ↔ Clamp. If stops are currently evenly spaced for the old mode, re-spaces
    /// them evenly for the new mode; custom stop positions stay put.
    mutating func setGradientClamp(_ newClamp: Bool) {
        var material = clamped()
        guard material.gradientClamp != newClamp else { return }
        let wasUniform = material.hasUniformGradientPositions(forClamped: material.gradientClamp)
        material.gradientClamp = newClamp
        if wasUniform {
            let defaults = Self.defaultGradientPositions(count: material.gradientCount, isClamped: newClamp)
            for i in 0..<material.gradientCount {
                material.gradientPositions[i] = defaults[i]
            }
        }
        self = material
    }

    /// Removes gradient stop `index` (down to `gradientCountRange.lowerBound`), shifting later
    /// active stops down together with their paired `Emission` and position. The removed stop is
    /// tucked at the end of the fixed-length arrays so nothing is lost if the count is raised again.
    @discardableResult
    mutating func removeGradientStop(at index: Int) -> Bool {
        var material = clamped()
        guard material.gradientCount > Self.gradientCountRange.lowerBound,
              (0..<material.gradientCount).contains(index) else { return false }
        let removedColour = material.gradientColours.remove(at: index)
        let removedEmission = material.gradientEmissions.remove(at: index)
        let removedPos = material.gradientPositions.remove(at: index)
        let removedMid = material.gradientMidpoints.remove(at: index)
        material.gradientColours.append(removedColour)
        material.gradientEmissions.append(removedEmission)
        material.gradientPositions.append(removedPos)
        material.gradientMidpoints.append(removedMid)
        if index > 0 {
            material.gradientMidpoints[index - 1] = 0.5
        } else {
            // Removed stop 0: reset the merged wrap segment's midpoint.
            material.gradientMidpoints[material.gradientCount - 2] = 0.5
        }
        material.gradientCount -= 1
        self = material.clamped()
        return true
    }

    /// Returns a copy with all active gradient stops nudged in Oklab LCH (`GradientTune`).
    /// Perceived lightness stays steady across hue shifts, and every stop is clamped to valid
    /// linear reflectance (`Material.colourRange`).
    func tuningGradient(_ tune: GradientTune) -> Material {
        guard !tune.isIdentity else { return self }
        var material = clamped()
        let angle = tune.hueDegrees * .pi / 180
        let chromaFactor = max(0, 1 + tune.chromaScale)
        for index in 0..<material.gradientCount {
            let lab = Oklab.fromLinear(material.gradientColours[index])
            let chroma = hypot(lab.y, lab.z) * chromaFactor
            let hue = atan2(lab.z, lab.y) + angle
            let lightness = tune.lightnessOffset == 0
                ? lab.x
                : (lab.x + tune.lightnessOffset).clamped(to: 0.12...0.94)
            let shifted = SIMD3(lightness, cos(hue) * chroma, sin(hue) * chroma)
            material.gradientColours[index] = Oklab.toLinear(shifted).clampedComponents(to: Self.colourRange)
        }
        return material
    }

    /// Generates a 3D-safe harmonious Oklab palette (4–5 stops, restrained reflectance so darks
    /// never crush to holes and highlights stay below 0.82). Pass `seed` for repeatable results.
    static func harmonizedGradient(seed: UInt64? = nil) -> [SIMD3<Double>] {
        var rng = SplitMix64(seed: seed ?? UInt64.random(in: 1...UInt64.max))
        let baseHue = rng.nextUnit() * 2 * .pi
        let scheme = Int(rng.next() % 4)

        func makeColour(lightness: Double, chroma: Double, hue: Double) -> SIMD3<Double> {
            let lab = SIMD3(lightness.clamped(to: 0.30...0.84), cos(hue) * chroma, sin(hue) * chroma)
            return Oklab.toLinear(lab).clampedComponents(to: 0.01...0.82)
        }

        switch scheme {
        case 0:
            // Analogous mineral ramp (4 stops, smooth lightness arch)
            let spread = 0.45 + rng.nextUnit() * 0.35
            let chroma = 0.045 + rng.nextUnit() * 0.055
            return [
                makeColour(lightness: 0.34 + rng.nextUnit() * 0.06, chroma: chroma * 0.85, hue: baseHue - spread),
                makeColour(lightness: 0.56 + rng.nextUnit() * 0.06, chroma: chroma, hue: baseHue),
                makeColour(lightness: 0.78 + rng.nextUnit() * 0.05, chroma: chroma * 0.65, hue: baseHue + spread),
                makeColour(lightness: 0.50 + rng.nextUnit() * 0.08, chroma: chroma * 0.75, hue: baseHue + spread * 0.4),
            ]
        case 1:
            // Split-complementary (4 stops: deep anchor, muted mid, complementary accent, soft highlight)
            let accentHue = baseHue + .pi + (rng.nextUnit() - 0.5) * 0.7
            let baseChroma = 0.035 + rng.nextUnit() * 0.045
            let accentChroma = 0.08 + rng.nextUnit() * 0.055
            return [
                makeColour(lightness: 0.33 + rng.nextUnit() * 0.06, chroma: baseChroma, hue: baseHue),
                makeColour(lightness: 0.55 + rng.nextUnit() * 0.06, chroma: baseChroma * 0.8, hue: baseHue + 0.25),
                makeColour(lightness: 0.66 + rng.nextUnit() * 0.08, chroma: accentChroma, hue: accentHue),
                makeColour(lightness: 0.80 + rng.nextUnit() * 0.04, chroma: baseChroma * 0.5, hue: baseHue - 0.2),
            ]
        case 2:
            // Restrained stone + jewel accent (4 stops)
            let stoneChroma = 0.015 + rng.nextUnit() * 0.025
            let jewelHue = baseHue + 1.8 + rng.nextUnit() * 2.2
            let jewelChroma = 0.09 + rng.nextUnit() * 0.05
            return [
                makeColour(lightness: 0.34 + rng.nextUnit() * 0.05, chroma: stoneChroma, hue: baseHue),
                makeColour(lightness: 0.56 + rng.nextUnit() * 0.06, chroma: stoneChroma * 1.1, hue: baseHue + 0.15),
                makeColour(lightness: 0.62 + rng.nextUnit() * 0.08, chroma: jewelChroma, hue: jewelHue),
                makeColour(lightness: 0.78 + rng.nextUnit() * 0.05, chroma: stoneChroma * 0.8, hue: baseHue - 0.15),
            ]
        default:
            // Triadic 5-stop vivid-balanced ramp
            let chroma = 0.065 + rng.nextUnit() * 0.055
            return [
                makeColour(lightness: 0.36 + rng.nextUnit() * 0.06, chroma: chroma * 0.9, hue: baseHue),
                makeColour(lightness: 0.58 + rng.nextUnit() * 0.06, chroma: chroma, hue: baseHue + 2.094),
                makeColour(lightness: 0.76 + rng.nextUnit() * 0.05, chroma: chroma * 0.75, hue: baseHue + 4.188),
                makeColour(lightness: 0.52 + rng.nextUnit() * 0.06, chroma: chroma * 0.85, hue: baseHue + 1.047),
                makeColour(lightness: 0.70 + rng.nextUnit() * 0.06, chroma: chroma * 0.65, hue: baseHue - 0.4),
            ]
        }
    }
}

/// Small deterministic 64-bit PRNG (Steele et al., SplitMix64) for repeatable palette generation.
private nonisolated struct SplitMix64 {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }

    mutating func nextUnit() -> Double {
        Double(next() >> 11) * (1.0 / Double(1 << 53))
    }
}
