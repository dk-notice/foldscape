import Foundation
import simd

/// Lighting a spot picked in the picture (step 82): a local light aimed at it, placed off the
/// surface there, or any light moved so that its highlight lands on it; and the distance
/// between a local light's bulb and its aim, which slides the bulb along the line between them.
/// The spot comes from a click (`AppState+LightClick`); everything here is the model's maths.
nonisolated extension Light {
    /// How far a `.local` light's bulb is from its aim, in the light's own unit: world units,
    /// or camera distances while it travels with the camera.
    func distanceToAim(camera: OrbitCamera, around centre: SIMD3<Double>) -> Double {
        let apart = simd_distance(localPosition(camera: camera, around: centre), aimPoint(camera: camera, around: centre))
        return apart / max(unit(for: camera), 1e-300)
    }

    /// Moves a `.local` light's bulb to `worldPoint`, held the way it is (fixed, turning or
    /// travelling), with its bulb, its fall-off and its aim unchanged.
    mutating func moveBulb(to worldPoint: SIMD3<Double>, camera: OrbitCamera, around centre: SIMD3<Double>) {
        let aim = aimPoint(camera: camera, around: centre)
        let how = placement
        // Fixed first: `place(at:)` writes world numbers.
        var light = held(.fixed, camera: camera, around: centre)
        light.place(at: worldPoint, around: centre)
        light.aim(at: aim, camera: camera, around: centre)
        self = how == .fixed ? light : light.held(how, camera: camera, around: centre)
    }

    /// Slides a `.local` light's bulb along the line from its aim through the bulb until it is
    /// `distance` from the aim (the light's own unit, as `distanceToAim`). The aim stays, so a
    /// beam keeps its spot and only the lamp comes nearer or backs off. A bulb standing on its
    /// aim has no such line: it leaves along the way it is placed from its middle.
    mutating func setDistanceToAim(_ distance: Double, camera: OrbitCamera, around centre: SIMD3<Double>) {
        let unit = unit(for: camera)
        let aim = aimPoint(camera: camera, around: centre)
        let fromAim = localPosition(camera: camera, around: centre) - aim
        let apart = simd_length(fromAim)
        let way = apart > 1e-9 * max(unit, 1e-300) ? fromAim / apart : direction(seenBy: camera)
        let reach = distance.clamped(to: Self.localDistanceRange) * unit
        moveBulb(to: aim + reach * way, camera: camera, around: centre)
    }

    /// How far off a clicked surface Place puts the bulb, in world units. A bulb that already
    /// has an aim of its own keeps its distance to it, so a distance set on the Distance to
    /// Aim tile carries from one click to the next. One still aimed at the middle of what it
    /// stands around has none to keep: it starts a tenth of the way from the spot to the
    /// camera, and clear of its own bulb; and so does a bulb standing on its aim (a Distance
    /// to Aim of 0), which would otherwise be put on the surface itself.
    func standOff(for spot: SurfaceSpot, camera: OrbitCamera, around centre: SIMD3<Double>) -> Double {
        if aimOffset != .zero {
            let unit = unit(for: camera)
            let kept = distanceToAim(camera: camera, around: centre) * unit
            if kept > 1e-9 * max(unit, 1e-300) { return kept }
        }
        return max(Self.firstStandOffShare * simd_distance(camera.position, spot.point),
                   Self.firstStandOffRadii * worldRadius(camera: camera))
    }

    /// The first Place of a bulb: this share of the way from the spot to the camera…
    static let firstStandOffShare = 0.1
    /// …and at least this many of the bulb's radii, so the bulb doesn't reach into the wall.
    static let firstStandOffRadii = 1.5

    /// Place: puts a `.local` light's bulb off the surface at `spot`, along the way the surface
    /// faces there, `standOff` world units out, aimed at the spot, and Fixed in the world, as
    /// Place at Camera leaves it. Its radius and fall-off stay what they were in the world.
    mutating func place(off spot: SurfaceSpot, by standOff: Double, camera: OrbitCamera, around centre: SIMD3<Double>) {
        self = held(.fixed, camera: camera, around: centre)
        place(at: spot.point + standOff * spot.normal(facing: camera.position), around: centre)
        aim(at: spot.point, camera: camera, around: centre)
    }

    /// Highlight: moves the light so that a mirror at `spot` would show it to the camera, which
    /// is where its highlight then sits. A directional light (the sun too) turns to shine from
    /// that way. A `.local` light's bulb goes onto that line, as far from the spot as it was,
    /// and aims at the spot, so its Distance to Aim then slides it along the line with the
    /// highlight kept. A headlight rides on the camera and is left alone.
    mutating func putHighlight(on spot: SurfaceSpot, camera: OrbitCamera, around centre: SIMD3<Double>) {
        let way = spot.mirrored(from: camera.position)
        switch kind {
        case .directional:
            setInView(Self.inView(world: way, of: camera), of: camera)
        case .local:
            let apart = simd_distance(localPosition(camera: camera, around: centre), spot.point)
            // A bulb on the spot itself has no distance to keep.
            let reach = apart > 1e-9 * max(unit(for: camera), 1e-300)
                ? apart : standOff(for: spot, camera: camera, around: centre)
            aim(at: spot.point, camera: camera, around: centre)
            moveBulb(to: spot.point + reach * way, camera: camera, around: centre)
        case .headlight:
            return
        }
    }
}
