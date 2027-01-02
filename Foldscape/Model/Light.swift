import Foundation
import simd

/// One extra light beside the sun (step 23a): `Lighting.lights` holds up to
/// `Lighting.maxExtraLights` of them. Part of the scene: saved, undoable, blended.
///
/// Three kinds:
/// - **Directional**: like the sun, infinitely far, with a direction, an angular size (soft
///   shadows) and its own "follows camera". Angles use the sun's convention (`Lighting`).
/// - **Local**: a free-standing 3D sphere/point bulb placed spherically around the spot it aims
///   at (`azimuth`, `elevation`, `localDistance` from `aimPoint`, step 82-2; the aim starts at
///   `placement.position`; turning with the camera when `followsCamera` is on)
///   with a world-unit bulb radius (`localRadius`, 0 = crisp point) and distance `falloff`. Its
///   `brightness` is defined at `referenceDistance` (world units, independent of camera
///   zoom), so it can sit inside a fractal hollow or wrap closely around a specimen. Or it
///   travels with the camera (`travelsWithCamera`, step 78-1), its numbers then the camera's.
///   Narrowed to a beam (`beamWidth` under 360, step 81-1) it is a spotlight, shining at the
///   middle of what it stands around or at a point of its own (`aimOffset`).
/// - **Headlight**: a light that travels with the camera, for crevices and insides the sun
///   can't reach: at the camera (where its shadows fall straight away from the viewer and
///   hardly show), or carried ahead of it along the view (`distanceAhead`, step 29b), where
///   they show and `size` softens them. `brightness` is what a surface facing it receives one
///   orbit distance of the camera's away from it; with `falloff` above 0 nearer is brighter and
///   farther darker, so zooming in keeps what you look at equally lit (owner chose,
///   2026-12-01). It can be narrowed to a beam along the camera's view (step 29).
///   Direction and the switch mean nothing for it and are kept as they are; the beam,
///   fall-off and distance mean nothing for a directional light.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Light: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable {
        case directional, local, headlight
    }

    var kind = Kind.directional
    /// Whether this light is aimed spherically via `azimuth`, `elevation`, and `followsCamera`
    /// (true for directional and local lights; false for a camera-attached headlight).
    var hasDirection: Bool { kind != .headlight }
    var azimuth = 0.0
    var elevation = 30.0
    var size = Lighting.referenceSunSize
    var brightness = 1.0
    var colour = SIMD3<Double>(1, 1, 1)
    /// As `Lighting.sunFollowsCamera`: the azimuth is then measured from the camera's turn.
    var followsCamera = false
    /// The light's switch (step 71b-1). Off, it lights nothing and keeps every setting, so it
    /// can be compared with and without, or kept in a scene for later. The renderer gets it at
    /// brightness 0 (`effectiveBrightness`), which the shader skips.
    var isOn = true
    /// Headlight and local light: the beam's whole cone angle in degrees, about the way the
    /// camera looks (a headlight) or the way to the light's aim (a local light, step 81-1).
    /// `allRoundBeam` is a bare bulb shining every way (the only headlight before step 29, the
    /// only local light before step 81-1).
    var beamWidth = Light.allRoundBeam
    /// Headlight and local light: how much of the beam, from its rim inwards, fades out. 0 is a
    /// hard-edged circle, 1 fades all the way from the middle (Blender's "spot blend").
    var beamEdge = 0.5
    /// Local light and headlight: how fast its light fades with distance. 1 is a real lamp
    /// (inverse square: twice as far, a quarter of the light), 0 lights near and far alike, as a
    /// big lamp far behind the camera would; between, the inverse square raised to this power.
    var falloff = 1.0
    /// Headlight only: how far ahead of the camera it is carried, along the view, as a share of
    /// the camera's orbit distance: 0 is at the camera, 1 the point the camera orbits. Off the
    /// camera its shadows show, and `size` (the bulb's width in degrees, seen from the camera)
    /// softens them. At 0 the bulb has no width, whatever `size` says (step 29b).
    var distanceAhead = 0.0
    /// Local light only: the distance from its aim (`aimPoint`) to the bulb, along
    /// `direction(seenBy:)`: world units, or camera distances while it travels with the camera.
    /// Until step 82-2 it was counted from the middle the light stands around, which is where
    /// the aim of a light that was never aimed is.
    var localDistance = Light.defaultLocalDistance
    /// Local light only: sphere bulb radius in world units (0 is a crisp point light).
    var localRadius = Light.defaultLocalRadius
    /// Local light only: it travels with the camera (step 78-1), like a lamp on an arm fixed
    /// to it. `azimuth` and `elevation` are then angles in the camera's own frame (azimuth 0
    /// from behind the camera, 90 from the picture's right; elevation up the picture), the
    /// light stands around the camera's target instead of the shape's middle, and `localDistance`,
    /// `localRadius` and `referenceDistance` are multiples of the camera's distance, as `Lens`
    /// is relative: the light keeps its place in the frame, its size and its fall-off at any
    /// zoom, turn, tilt or pan. `followsCamera` is not read while this is on.
    var travelsWithCamera = false
    /// Local light only: the distance from the bulb at which `brightness` is what arrives
    /// (saved since step 78-1; a fixed 2 units until then). World units, or multiples of the
    /// camera's distance while the light travels with the camera.
    var referenceDistance = Light.localReferenceDistance
    /// Local light only: where its beam points, as an offset from the middle of what the light
    /// stands around, in the light's own terms, as its place is (step 81-1). Fixed: world units
    /// from the shape's placed middle. Turning with the camera: the same, turned with the
    /// camera's yaw as the light is. Travelling: from the camera's target, in the camera's
    /// frame (x right, y up, z towards the viewer) and in camera distances. Zero, the start,
    /// aims at that middle, so a light is aimed from the moment its beam is narrowed. The aim
    /// is also what the bulb's place is counted from (`localPosition`, step 82-2), so changing
    /// this alone carries the bulb along: `aim(at:)` moves the aim and leaves the bulb.
    var aimOffset = SIMD3<Double>(0, 0, 0)

    static let brightnessRange = Lighting.sunBrightnessRange
    static let allRoundBeam = 360.0
    static let beamWidthRange: ClosedRange<Double> = 5...allRoundBeam
    static let beamEdgeRange: ClosedRange<Double> = 0...1
    static let falloffRange: ClosedRange<Double> = 0...1
    static let distanceAheadRange: ClosedRange<Double> = 0...2
    /// A headlight's Size is its bulb's width as the camera sees it, not a width in the sky: it
    /// keeps the 45° the sun had before step 71-3 widened the sun's.
    static let headlightSizeRange: ClosedRange<Double> = 0...45
    static let defaultLocalDistance = 3.5
    static let defaultLocalRadius = 0.25
    /// Wide enough that a bulb set up a few camera distances out on the biggest shapes can be
    /// made fixed where it is (`held`): on Megastructure, seen from 48 units, three camera
    /// distances is 144 units. The tiles' bars are much shorter (`InspectorBars`).
    static let localDistanceRange: ClosedRange<Double> = 0...100_000
    static let localRadiusRange: ClosedRange<Double> = 0...10_000
    /// World distance at which a local light's `brightness` delivers 1× arriving radiance
    /// (independent of camera zoom, roughly the radius of a standard specimen): the start of
    /// `referenceDistance`, and what a file from before step 78-1 gets.
    static let localReferenceDistance = 2.0
    /// From far inside a deep zoom to far outside the biggest shape, in either unit.
    static let referenceDistanceRange: ClosedRange<Double> = 1e-6...1000
    /// Each part of `aimOffset`: as far either way as a bulb can stand off (`localDistanceRange`).
    static let aimOffsetRange: ClosedRange<Double> = -100_000...100_000

    /// How a light is held in place. A directional light and the sun have the first two only.
    enum Placement: String, CaseIterable {
        /// Fixed in the world.
        case fixed
        /// Turns with the camera's yaw about the shape's middle ("Follows camera").
        case turns
        /// Travels with the camera (`travelsWithCamera`), local lights only.
        case travels
    }

    /// The view a light's numbers are read against: the camera, and the shape's placed middle
    /// (`placement.position`) a fixed or turning local light stands around. A blend needs one
    /// for each end and one for now (`Light.blend`).
    struct Frame: Equatable {
        var camera: OrbitCamera
        var centre: SIMD3<Double>
    }

    /// The frames of a blend's two ends and of the moment being worked out.
    typealias Frames = (a: Frame, b: Frame, mix: Frame)

    var placement: Placement {
        if kind == .local && travelsWithCamera { return .travels }
        return followsCamera ? .turns : .fixed
    }

    /// What the light gives: its brightness, or nothing while it is switched off.
    var effectiveBrightness: Double { isOn ? brightness : 0 }

    /// The way to the light in the world, for a camera turned to `cameraYaw`. Directional & local.
    func direction(cameraYaw: Double) -> SIMD3<Double> {
        SIMD3(azimuth: worldAzimuth(cameraYaw: cameraYaw), elevation: elevation)
    }

    /// The way to the light in the world as `camera` sees the scene: a travelling light's
    /// angles are in the camera's frame, any other's as `direction(cameraYaw:)`.
    func direction(seenBy camera: OrbitCamera) -> SIMD3<Double> {
        guard placement == .travels else { return direction(cameraYaw: camera.yaw) }
        let inView = SIMD3<Double>(azimuth: azimuth, elevation: elevation)
        return Self.world(inView: inView, of: camera)
    }

    /// A way in the camera's terms (x right, y up, z towards the viewer) as a way in the world.
    static func world(inView: SIMD3<Double>, of camera: OrbitCamera) -> SIMD3<Double> {
        inView.x * camera.right + inView.y * camera.up - inView.z * camera.forward
    }

    /// What a travelling light's distances are multiples of: the camera's distance. 1 for any
    /// other light, whose distances are world units.
    func unit(for camera: OrbitCamera) -> Double { placement == .travels ? camera.distance : 1 }

    /// World position of a `.local` light: spherically placed around the spot it aims at
    /// (step 82-2), so its angles and distance swing the bulb about what it lights. The aim of
    /// a light that was never aimed is the middle it stands around (`centre`, the shape's
    /// placed middle, or the camera's target while it travels), where the bulb was counted
    /// from until then.
    func localPosition(camera: OrbitCamera, around centre: SIMD3<Double>) -> SIMD3<Double> {
        aimPoint(camera: camera, around: centre) + localDistance * unit(for: camera) * direction(seenBy: camera)
    }

    /// A way in the world as a way in the camera's terms (`world(inView:of:)` the other way).
    static func inView(world: SIMD3<Double>, of camera: OrbitCamera) -> SIMD3<Double> {
        SIMD3((world * camera.right).sum(), (world * camera.up).sum(), -(world * camera.forward).sum())
    }

    /// `vector` turned about the world's up by `degrees`, the way an azimuth grows: what
    /// turning with the camera's yaw does to a light's place, and so to its aim.
    static func turned(_ vector: SIMD3<Double>, by degrees: Double) -> SIMD3<Double> {
        let (s, c) = (sin(degrees.radians), cos(degrees.radians))
        return SIMD3(vector.x * c + vector.z * s, vector.y, vector.z * c - vector.x * s)
    }

    /// The world point a `.local` light's beam points at: `aimOffset` from the shape's placed
    /// middle (turned with the camera while the light turns with it), or from the camera's
    /// target in the camera's frame while the light travels.
    func aimPoint(camera: OrbitCamera, around centre: SIMD3<Double>) -> SIMD3<Double> {
        switch placement {
        case .travels: camera.target + camera.distance * Self.world(inView: aimOffset, of: camera)
        case .turns: centre + Self.turned(aimOffset, by: camera.yaw)
        case .fixed: centre + aimOffset
        }
    }

    /// Points a `.local` light's beam at `point` in the world. The bulb stays where it is: its
    /// angles and distance, counted from the aim, are written again from the new one.
    mutating func aim(at point: SIMD3<Double>, camera: OrbitCamera, around centre: SIMD3<Double>) {
        stand(at: localPosition(camera: camera, around: centre), aimedAt: point, camera: camera, around: centre)
    }

    /// Aim at Center: the beam back on the middle of what the light stands around (the shape's
    /// placed middle, or the camera's target while it travels), the bulb left where it is.
    mutating func aimAtMiddle(camera: OrbitCamera, around centre: SIMD3<Double>) {
        aim(at: placement == .travels ? camera.target : centre, camera: camera, around: centre)
    }

    /// Puts a `.local` light's bulb at `position` and its aim at `aim`, two points in the world,
    /// written in the terms the light is held in (fixed, turning or travelling): the aim as an
    /// offset from the light's middle, the bulb as angles and a distance from the aim.
    /// Past the tiles' ranges the aim and the distance stop at their ends, unless
    /// `keepsInRange` is off (`held`).
    mutating func stand(at position: SIMD3<Double>, aimedAt aim: SIMD3<Double>, camera: OrbitCamera,
                        around centre: SIMD3<Double>, keepsInRange: Bool = true) {
        let offset: SIMD3<Double> = switch placement {
        case .travels: Self.inView(world: aim - camera.target, of: camera) / max(camera.distance, 1e-300)
        case .turns: Self.turned(aim - centre, by: -camera.yaw)
        case .fixed: aim - centre
        }
        aimOffset = keepsInRange ? offset.clampedComponents(to: Self.aimOffsetRange) : offset
        // From the aim as written: held to its range it may not be the one asked for, and the
        // bulb is what must not move.
        let unit = max(unit(for: camera), 1e-300)
        let fromAim = position - aimPoint(camera: camera, around: centre)
        let distance = simd_length(fromAim)
        localDistance = keepsInRange ? (distance / unit).clamped(to: Self.localDistanceRange) : distance / unit
        // A bulb on its aim has no way from it: its angles stay.
        guard distance > 1e-12 * unit else { return }
        let world = fromAim / distance
        let way = placement == .travels ? Self.inView(world: world, of: camera) : world
        elevation = way.elevation.clamped(to: Lighting.sunElevationRange)
        // Straight up or down keeps the azimuth, which means nothing there.
        guard way.x * way.x + way.z * way.z > 1e-12 else { return }
        azimuth = remainder(placement == .turns ? way.azimuth - camera.yaw : way.azimuth, 360)
    }

    /// Whether a `.local` light is narrowed to a beam: under all round, it shines only about
    /// the way to its aim.
    var hasBeam: Bool { kind == .local && beamWidth < Self.allRoundBeam }

    /// The way a `.local` light's beam points, in the world: from the bulb to its aim, the
    /// opposite of the way the bulb is placed from it. Nil for a bulb standing on its own aim
    /// (Distance 0), which has no way to point and shines all round.
    func beamAxis(camera: OrbitCamera, around centre: SIMD3<Double>) -> SIMD3<Double>? {
        guard localDistance > 1e-9 else { return nil }
        return -direction(seenBy: camera)
    }

    /// A `.local` light's bulb radius in world units.
    func worldRadius(camera: OrbitCamera) -> Double { localRadius * unit(for: camera) }

    /// The world distance from a `.local` light at which its `brightness` arrives.
    func worldReferenceDistance(camera: OrbitCamera) -> Double { referenceDistance * unit(for: camera) }

    /// The same `.local` light held another way (`Placement`), left where it is in the world
    /// for `camera`, with the bulb and the fall-off it has and its beam on the same spot: only
    /// the numbers that say so change.
    /// Past the ends of their ranges (a bulb more than 100,000 camera distances out) it moves,
    /// unless `keepsInRange` is off: a blend's in-between light is never typed or saved as it
    /// is, and held to the ranges it would jump beside a key in a deep zoom (`Light.blend`).
    /// Any other kind of light has no travelling: asked for, it turns with the camera.
    func held(_ placement: Placement, camera: OrbitCamera, around centre: SIMD3<Double>,
              keepsInRange: Bool = true) -> Light {
        guard kind == .local else {
            var light = self
            light.travelsWithCamera = false
            return light.withFollowingCamera(placement != .fixed, cameraYaw: camera.yaw)
        }
        let position = localPosition(camera: camera, around: centre)
        let aim = aimPoint(camera: camera, around: centre)
        let radius = worldRadius(camera: camera), reference = worldReferenceDistance(camera: camera)
        var light = self
        light.travelsWithCamera = placement == .travels
        // Not read while the light travels, and left as it was.
        if placement != .travels { light.followsCamera = placement == .turns }
        let unit = light.unit(for: camera)
        func inRange(_ value: Double, _ range: ClosedRange<Double>) -> Double {
            keepsInRange ? value.clamped(to: range) : value
        }
        light.localRadius = inRange(radius / unit, Self.localRadiusRange)
        light.referenceDistance = inRange(reference / unit, Self.referenceDistanceRange)
        // The aim and the bulb, written in the terms the light is now held in.
        light.stand(at: position, aimedAt: aim, camera: camera, around: centre, keepsInRange: keepsInRange)
        return light
    }

    /// A headlight written as the local light that is the same lamp (step 81-2): a bulb that
    /// travels with the camera, on its line of sight, its beam straight ahead. Both count in
    /// camera distances, so no camera is needed, and the renderer gets the same numbers from
    /// either (`ExtraLightUniforms`). Leave It Here fixes this light where it is, and a blend
    /// between a headlight and a local light goes through it (`Lighting.blend`). Any other
    /// kind of light is returned as it is.
    var asTravellingLocal: Light {
        guard kind == .headlight else { return self }
        var light = self
        light.kind = .local
        light.followsCamera = false
        light.travelsWithCamera = true
        // Its beam is about the way the camera looks: the aim is one camera distance straight
        // ahead of the bulb (the target itself for a headlight at the camera), so the bulb is
        // one camera distance from its aim, on the viewer's side (azimuth 0 in the camera's
        // frame), wherever along the view it is carried.
        light.azimuth = 0
        light.elevation = 0
        light.localDistance = 1
        // A headlight's bulb is as wide as `size` degrees look from the camera.
        light.localRadius = distanceAhead * tan((size / 2).radians)
        // Its brightness is what arrives one orbit distance of the camera's away.
        light.referenceDistance = 1
        light.aimOffset = [0, 0, -distanceAhead]
        return light
    }

    /// The same light as another kind. Only a local light travels with the camera: one that
    /// does turns with the camera instead as another kind, from where it is now.
    func changed(to newKind: Kind, camera: OrbitCamera, around centre: SIMD3<Double>) -> Light {
        var light = newKind != .local && placement == .travels
            ? held(.turns, camera: camera, around: centre) : self
        light.kind = newKind
        return light
    }

    /// Anchors a Fixed `.local` light's bulb at `worldPoint` (e.g. the camera's position), its
    /// aim left where it is, turning `followsCamera` off so orbiting away leaves it parked.
    /// A light that turns or travels with the camera is first made fixed (`held(.fixed, …)`),
    /// which puts its aim, radius and reference distance in world units.
    mutating func place(at worldPoint: SIMD3<Double>, around centre: SIMD3<Double>) {
        followsCamera = false
        travelsWithCamera = false
        // A fixed light's numbers read against no camera.
        stand(at: worldPoint, aimedAt: centre + aimOffset, camera: OrbitCamera(), around: centre)
    }

    func worldAzimuth(cameraYaw: Double) -> Double {
        followsCamera ? remainder(azimuth + cameraYaw, 360) : azimuth
    }

    /// The same light with the switch set, left where it is in the world for a camera turned to
    /// `cameraYaw`, its aim with it (a light that travels is `held` another way instead).
    func withFollowingCamera(_ follows: Bool, cameraYaw: Double) -> Light {
        var light = self
        light.azimuth = worldAzimuth(cameraYaw: cameraYaw)
        if followsCamera { light.aimOffset = Self.turned(aimOffset, by: cameraYaw) }
        light.followsCamera = follows
        if follows {
            light.azimuth = remainder(light.azimuth - cameraYaw, 360)
            light.aimOffset = Self.turned(light.aimOffset, by: -cameraYaw)
        }
        return light
    }

    /// A fill light for `lighting`: from the side opposite the sun, a third as bright (1 with the
    /// sun off), white, as soft as the sun and following the camera if the sun does. Photographers' classic
    /// second light: it lifts the sun's shadows without making new ones of its own.
    static func fill(for lighting: Lighting) -> Light {
        Light(kind: .directional,
              azimuth: remainder(lighting.sunAzimuth + 180, 360),
              elevation: max(lighting.sunElevation, 15),
              size: lighting.sunSize,
              // With the sun off, a third of nothing would add an invisible light.
              brightness: lighting.sun.effectiveBrightness > 0 ? lighting.sunBrightness / 3 : 1,
              followsCamera: lighting.sunFollowsCamera)
    }

    /// The light **+** adds (step 71b-1): a local bulb where the fill light would shine from
    /// (opposite the sun, at least 15° up, as bright), as far from the shape's middle as the
    /// camera is (`reach`), lighting near and far alike. Chosen on `NewBulbSheets`: a bulb at
    /// a fixed distance with a real lamp's fall-off lit a small shape well and a big one
    /// (Megastructure, seen from 48 units) not at all, at any brightness the bar allows.
    static func bulb(for lighting: Lighting, reach: Double) -> Light {
        var light = fill(for: lighting)
        light.kind = .local
        light.localDistance = reach.clamped(to: localDistanceRange)
        light.falloff = 0
        return light
    }

    /// What a local light's tiles go back to (Option-click) and are compared with for their
    /// modified dot: fixed values, not the bulb **+** would add now, which moves with the
    /// camera and the sun. Fall-off 0 is the new bulb's.
    static let restingBulb: Light = {
        var light = Light(kind: .local)
        light.falloff = 0
        return light
    }()

    /// The same for a bulb that travels with the camera, whose distances are camera distances:
    /// as far from the target as the camera is, a bulb a tenth of that across its radius, full
    /// brightness at the target's distance.
    static let restingTravellingBulb: Light = {
        var light = restingBulb
        light.travelsWithCamera = true
        light.localDistance = 1
        light.localRadius = 0.1
        light.referenceDistance = 1
        return light
    }()

    /// A new headlight is a gentle fill light: all round, lighting near and far alike, a
    /// quarter as bright as a surface in full light. Chosen on sheets of views from inside
    /// hollows of sunlit shapes (step 29): with a real lamp's fall-off the near walls burnt out
    /// white before the back of the hollow was lit, at any brightness.
    /// Its bulb is wide (30°), so that carried ahead of the camera its shadows are soft from
    /// the start; at the camera the width does nothing (step 29b).
    static let headlight = Light(kind: .headlight, size: 30, brightness: 0.25, falloff: 0)
}

// MARK: Loading

nonisolated extension Light {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Light()
        kind = (try? c.decodeIfPresent(Kind.self, forKey: .kind)) ?? d.kind
        azimuth = try c.decodeIfPresent(Double.self, forKey: .azimuth) ?? d.azimuth
        elevation = try c.decodeIfPresent(Double.self, forKey: .elevation) ?? d.elevation
        size = try c.decodeIfPresent(Double.self, forKey: .size) ?? d.size
        brightness = try c.decodeIfPresent(Double.self, forKey: .brightness) ?? d.brightness
        colour = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .colour) ?? d.colour
        followsCamera = try c.decodeIfPresent(Bool.self, forKey: .followsCamera) ?? d.followsCamera
        // A file from before step 71b-1 has no switch: its lights are on.
        isOn = try c.decodeIfPresent(Bool.self, forKey: .isOn) ?? d.isOn
        beamWidth = try c.decodeIfPresent(Double.self, forKey: .beamWidth) ?? d.beamWidth
        beamEdge = try c.decodeIfPresent(Double.self, forKey: .beamEdge) ?? d.beamEdge
        falloff = try c.decodeIfPresent(Double.self, forKey: .falloff) ?? d.falloff
        distanceAhead = try c.decodeIfPresent(Double.self, forKey: .distanceAhead) ?? d.distanceAhead
        localDistance = try c.decodeIfPresent(Double.self, forKey: .localDistance) ?? d.localDistance
        localRadius = try c.decodeIfPresent(Double.self, forKey: .localRadius) ?? d.localRadius
        // A file from before step 78-1 has neither: its lights stay where they were, with the
        // fixed reference distance they had.
        travelsWithCamera = try c.decodeIfPresent(Bool.self, forKey: .travelsWithCamera) ?? d.travelsWithCamera
        referenceDistance = try c.decodeIfPresent(Double.self, forKey: .referenceDistance) ?? d.referenceDistance
        aimOffset = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .aimOffset) ?? d.aimOffset
        // A file from before step 81-1 has no aim, and only its headlights had a beam. Another
        // kind of light may still carry beam numbers that showed nowhere (left by an older
        // inspector's Kind picker, or typed into a file): it stays the all-round light it was.
        if kind != .headlight && !c.contains(.aimOffset) { beamWidth = Light.allRoundBeam }
    }

    /// The sun's ranges (`Lighting`), so a light can do anything the sun can. The sun is clamped
    /// through this too.
    func clamped() -> Light {
        var light = self
        // Wrapped like the camera's yaw: 270° is the same direction as −90°; non-finite becomes 0.
        light.azimuth = azimuth.isFinite ? remainder(azimuth, 360) : 0
        light.elevation = elevation.clamped(to: Lighting.sunElevationRange)
        light.size = size.clamped(to: kind == .headlight ? Self.headlightSizeRange : Lighting.sunSizeRange)
        light.brightness = brightness.clamped(to: Self.brightnessRange)
        light.colour = colour.clampedComponents(to: Lighting.colourRange)
        light.beamWidth = beamWidth.clamped(to: Self.beamWidthRange)
        light.beamEdge = beamEdge.clamped(to: Self.beamEdgeRange)
        light.falloff = falloff.clamped(to: Self.falloffRange)
        light.distanceAhead = distanceAhead.clamped(to: Self.distanceAheadRange)
        light.localDistance = localDistance.clamped(to: Self.localDistanceRange)
        light.localRadius = localRadius.clamped(to: Self.localRadiusRange)
        light.referenceDistance = referenceDistance.clamped(to: Self.referenceDistanceRange)
        // Not-a-number would clamp to the range's lower end, a point far off: the middle instead.
        let aimIsFinite = aimOffset.x.isFinite && aimOffset.y.isFinite && aimOffset.z.isFinite
        light.aimOffset = aimIsFinite ? aimOffset.clampedComponents(to: Self.aimOffsetRange) : .zero
        return light
    }
}
