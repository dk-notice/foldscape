import Foundation
import simd

/// An optional post-iteration distance-field cutout applied to the finished fractal in fractal
/// space (`max(d, cut)` in `Shaders/DistanceEstimate.h`, step 54): a flat cutting plane (`slice`)
/// or a spherical cavity scoop (`sphere`) that cracks solid specimens open to reveal lit and
/// emissive interior chambers without disturbing the fold stack or shading.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Cutout: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable {
        case off, slice, sphere

        var name: String {
            switch self {
            case .off: "Off"
            case .slice: "Slice"
            case .sphere: "Sphere"
            }
        }
    }

    var kind = Kind.off

    // MARK: Slice (flat cutting plane: keeps dot(p, normal) <= offset; cut face points along +normal)

    /// Direction the exposed flat cut face points toward (degrees, matching `OrbitCamera` yaw/pitch
    /// and `FoldPlane`). Defaults face the launch camera (−126°, 24°) so switching to Slice cracks
    /// open the front of the specimen immediately.
    var azimuth: Double = -126
    var elevation: Double = 24
    /// Signed plane position along `normal`: 0 cuts through the origin, positive leaves more of
    /// the front, negative cuts deeper back.
    var offset: Double = 0

    // MARK: Sphere (spherical cavity scoop: keeps |p - center| >= radius)

    /// Cavity centre in fractal space. Defaults to the camera-facing shoulder of the default
    /// specimen so switching to Sphere immediately scoops a visible geode bowl.
    var center = SIMD3<Double>(-0.9, 0.5, -0.65)
    /// Cavity radius in fractal units; 0 removes nothing.
    var radius: Double = 1.15

    static let azimuthRange: ClosedRange<Double> = -180...180
    static let elevationRange: ClosedRange<Double> = -90...90
    static let offsetRange: ClosedRange<Double> = -20...20
    /// The farthest a blend parks a Slice it is bringing in or out (`Fractal.sliceClearance`), past
    /// what the inspector offers. `clamped()` allows it, so Keep Mix part-way keeps the picture.
    static let parkedOffsetLimit = 2 * SpaceWarp.maxMarchDistanceRange.upperBound
    static let centerRange: ClosedRange<Double> = -20...20
    static let radiusRange: ClosedRange<Double> = 0...30

    /// Unit normal of the Slice plane in fractal space (outward normal of the exposed cut face).
    var normal: SIMD3<Double> { SIMD3(azimuth: azimuth, elevation: elevation) }

    /// The same Slice plane reversed to keep the opposite half of the fractal.
    func flipped() -> Cutout {
        var copy = self
        copy.azimuth = Self.wrappedAzimuth(azimuth + 180)
        copy.elevation = (-elevation).clamped(to: Self.elevationRange)
        copy.offset = (-offset).clamped(to: Self.offsetRange)
        return copy
    }

    /// Aims the Slice plane toward the camera in fractal space, keeping `offset` and other fields.
    func facingCamera(_ camera: OrbitCamera, placement: Placement) -> Cutout {
        let dir = Self.cameraDirectionInFractalSpace(camera: camera, placement: placement)
        var copy = self
        copy.azimuth = Self.wrappedAzimuth(dir.azimuth)
        copy.elevation = dir.elevation.clamped(to: Self.elevationRange)
        return copy
    }

    /// Places the Sphere cavity on the camera-facing shoulder of `fractal` in fractal space.
    func scoopingFront(of fractal: Fractal, camera: OrbitCamera, placement: Placement) -> Cutout {
        let dir = Self.cameraDirectionInFractalSpace(camera: camera, placement: placement)
        let reach = min(max(fractal.estimatedBoundingRadius * 0.65, 0.4), 2.0)
        var copy = self
        copy.center = (dir * reach).clampedComponents(to: Self.centerRange)
        return copy
    }

    /// Unit direction from the placed fractal's middle toward the camera, in fractal space.
    static func cameraDirectionInFractalSpace(camera: OrbitCamera, placement: Placement) -> SIMD3<Double> {
        let fallback = SIMD3<Double>(azimuth: -126, elevation: 24)
        let worldDelta = camera.position - placement.position
        let worldLength = simd_length(worldDelta)
        let worldDirection = worldLength > 1e-9 ? worldDelta / worldLength : fallback
        let local = Rotation.matrix(degrees: placement.rotation).transpose * worldDirection
        let localLength = simd_length(local)
        return localLength > 1e-9 ? local / localLength : fallback
    }

    /// Wraps any finite angle into `−180…180` (matching `OrbitCamera.yaw`); non-finite becomes 0.
    static func wrappedAzimuth(_ degrees: Double) -> Double {
        guard degrees.isFinite else { return 0 }
        let wrapped = remainder(degrees, 360)
        return wrapped == -180 ? 180 : wrapped
    }
}

// MARK: Loading

nonisolated extension Cutout {
    /// Missing fields keep their defaults, and an unknown `kind` falls back to `.off`.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Cutout()
        kind = (try? c.decodeIfPresent(Kind.self, forKey: .kind)) ?? d.kind
        azimuth = try c.decodeIfPresent(Double.self, forKey: .azimuth) ?? d.azimuth
        elevation = try c.decodeIfPresent(Double.self, forKey: .elevation) ?? d.elevation
        offset = try c.decodeIfPresent(Double.self, forKey: .offset) ?? d.offset
        center = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .center) ?? d.center
        radius = try c.decodeIfPresent(Double.self, forKey: .radius) ?? d.radius
    }

    func clamped() -> Cutout {
        var copy = self
        copy.azimuth = Self.wrappedAzimuth(azimuth)
        copy.elevation = elevation.clamped(to: Self.elevationRange)
        copy.offset = offset.clamped(to: Self.offsetRange.lowerBound...Self.parkedOffsetLimit)
        copy.center = center.clampedComponents(to: Self.centerRange)
        copy.radius = radius.clamped(to: Self.radiusRange)
        return copy
    }
}
