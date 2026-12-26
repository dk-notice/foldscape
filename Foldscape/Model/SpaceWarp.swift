import Foundation
import simd

/// Pre-iteration space warps in fractal space (step 60): off-center sphere inversion (Möbius /
/// stereographic curl), global twist and bend, and infinite spatial mirroring or periodic tiling.
/// Applied before `iterate()` / `iterate4D()`, so every warp composes with 3D/4D KIFS folds,
/// smooth creases, Menger fold, Hybrid Schedule, Box & Sphere folds, and post-iteration Cutout.
///
/// Off by default so existing scenes and presets stay bit-identical.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct SpaceWarp: Codable, Equatable {
    /// Primary coordinate axis for Global Twist and Global Bend.
    enum Axis: String, Codable, Equatable, CaseIterable, Sendable {
        case x, y, z

        var name: String { rawValue.uppercased() }

        var index: UInt32 {
            switch self {
            case .x: 0
            case .y: 1
            case .z: 2
            }
        }
    }

    /// How infinite domain repetition folds space along active axes.
    enum RepeatMode: String, Codable, Equatable, CaseIterable, Sendable {
        case off
        /// Seamless triangle-wave mirror repeat: reflects alternate cells so adjacent tiles meet
        /// continuously and stay 1-Lipschitz at any spacing, even when overlapping.
        case mirror

        var name: String {
            switch self {
            case .off: "Off"
            case .mirror: "Mirror"
            }
        }
    }

    // MARK: Off-center sphere inversion

    /// Turns off-center sphere inversion on.
    var inversionEnabled = false
    /// Inversion center in fractal space. Defaults to `(0, −2, 0)` with radius `2` so the origin is
    /// a fixed point and the default dodecahedron curls into an arch right in front of the camera.
    var inversionCenter = SIMD3<Double>(0, -2, 0)
    /// Radius of the inversion sphere (`p' = c + R²·(p − c) / |p − c|²`).
    var inversionRadius: Double = 1.5

    // MARK: Global twist & bend

    /// Global twist rate around `warpAxis`, in degrees per fractal unit (0 = off).
    var twist: Double = 0
    /// Global bend curvature along `warpAxis`, in degrees per fractal unit (0 = off).
    var bend: Double = 0
    /// Primary axis for Twist and Bend (default Y: twists horizontally around Y, bends Y toward X).
    var warpAxis: Axis = .y

    // MARK: Infinite spatial mirroring / tiling

    /// Domain repetition mode (Off or Mirror).
    var repeatMode: RepeatMode = .off
    /// Axes repeated when `repeatMode != .off` (default X and Z for an instant infinite landscape).
    var repeatX = true
    var repeatY = false
    var repeatZ = true
    /// Cell spacing along each axis in fractal units.
    var repeatSpacing = SIMD3<Double>(4, 4, 4)
    /// Maximum march distance in fractal units (scaled by `Placement.size`) when the warped fractal
    /// is unbounded (tiling active, or sphere inversion center inside/near the bounding ball).
    var maxMarchDistance: Double = 60

    // MARK: Ranges

    static let inversionCenterRange: ClosedRange<Double> = -20...20
    static let inversionRadiusRange: ClosedRange<Double> = 0.05...20
    static let twistRange: ClosedRange<Double> = -360...360
    static let bendRange: ClosedRange<Double> = -180...180
    static let repeatSpacingRange: ClosedRange<Double> = 0.5...40
    static let maxMarchDistanceRange: ClosedRange<Double> = 5...1000

    /// True when infinite domain repetition repeats along at least one axis.
    var isTiled: Bool {
        repeatMode != .off && (repeatX || repeatY || repeatZ)
    }

    /// True when any pre-iteration warp alters space (triggers the Space Warp shader path).
    var isActive: Bool {
        inversionEnabled || twist != 0 || bend != 0 || isTiled
    }

    /// Whether the shape repeats along `axis`: its flag, and repetition on at all. What the
    /// inspector's X, Y and Z buttons show (step 69c).
    func repeats(_ axis: Axis) -> Bool {
        repeatMode != .off && self[keyPath: Self.repeatFlag(axis)]
    }

    /// One press of the inspector's X, Y or Z button: that axis on or off, the others as they
    /// show. Files keep a mode beside the three flags, and a scene with the mode off still
    /// holds flags from before (X and Z in a new scene), so the first axis turned on clears
    /// the ones that weren't showing, and turning the last one off puts the mode and flags
    /// back as a new scene has them: on and off again leaves no trace. Spacing is untouched.
    func togglingRepeat(_ axis: Axis) -> SpaceWarp {
        var copy = self
        let turnsOn = !repeats(axis)
        if repeatMode == .off {
            copy.repeatMode = .mirror
            (copy.repeatX, copy.repeatY, copy.repeatZ) = (false, false, false)
        }
        copy[keyPath: Self.repeatFlag(axis)] = turnsOn
        if !copy.isTiled {
            let resting = SpaceWarp()
            copy.repeatMode = .off
            (copy.repeatX, copy.repeatY, copy.repeatZ) = (resting.repeatX, resting.repeatY, resting.repeatZ)
        }
        return copy
    }

    private static func repeatFlag(_ axis: Axis) -> WritableKeyPath<SpaceWarp, Bool> {
        switch axis {
        case .x: \.repeatX
        case .y: \.repeatY
        case .z: \.repeatZ
        }
    }

    /// Bitmask of repeated axes (`bit 0 = x`, `bit 1 = y`, `bit 2 = z`).
    var repeatAxisMask: UInt32 {
        (repeatX ? 1 : 0) | (repeatY ? 2 : 0) | (repeatZ ? 4 : 0)
    }
}

// MARK: Loading

nonisolated extension SpaceWarp {
    /// Missing fields keep their defaults, so older files open cleanly with Space Warp off.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SpaceWarp()
        inversionEnabled = try c.decodeIfPresent(Bool.self, forKey: .inversionEnabled) ?? d.inversionEnabled
        inversionCenter = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .inversionCenter) ?? d.inversionCenter
        inversionRadius = try c.decodeIfPresent(Double.self, forKey: .inversionRadius) ?? d.inversionRadius
        twist = try c.decodeIfPresent(Double.self, forKey: .twist) ?? d.twist
        bend = try c.decodeIfPresent(Double.self, forKey: .bend) ?? d.bend
        warpAxis = (try? c.decodeIfPresent(Axis.self, forKey: .warpAxis)) ?? d.warpAxis
        repeatMode = (try? c.decodeIfPresent(RepeatMode.self, forKey: .repeatMode)) ?? d.repeatMode
        repeatX = try c.decodeIfPresent(Bool.self, forKey: .repeatX) ?? d.repeatX
        repeatY = try c.decodeIfPresent(Bool.self, forKey: .repeatY) ?? d.repeatY
        repeatZ = try c.decodeIfPresent(Bool.self, forKey: .repeatZ) ?? d.repeatZ
        repeatSpacing = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .repeatSpacing) ?? d.repeatSpacing
        maxMarchDistance = try c.decodeIfPresent(Double.self, forKey: .maxMarchDistance) ?? d.maxMarchDistance
    }

    func clamped() -> SpaceWarp {
        var copy = self
        copy.inversionCenter = inversionCenter.clampedComponents(to: Self.inversionCenterRange)
        copy.inversionRadius = inversionRadius.isFinite
            ? inversionRadius.clamped(to: Self.inversionRadiusRange) : 1.5
        copy.twist = twist.isFinite ? twist.clamped(to: Self.twistRange) : 0
        copy.bend = bend.isFinite ? bend.clamped(to: Self.bendRange) : 0
        copy.repeatSpacing = SIMD3(
            repeatSpacing.x.isFinite ? repeatSpacing.x.clamped(to: Self.repeatSpacingRange) : 4,
            repeatSpacing.y.isFinite ? repeatSpacing.y.clamped(to: Self.repeatSpacingRange) : 4,
            repeatSpacing.z.isFinite ? repeatSpacing.z.clamped(to: Self.repeatSpacingRange) : 4
        )
        copy.maxMarchDistance = maxMarchDistance.isFinite
            ? maxMarchDistance.clamped(to: Self.maxMarchDistanceRange) : 60
        return copy
    }
}
