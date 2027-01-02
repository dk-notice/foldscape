import Foundation
import Testing
@testable import Foldscape

/// Range sheets (step 28b): for one inspector number, a row of small renders at places evenly
/// spaced along its bar, on the default scene and on the Megastructure preset (a row may name
/// its own values and add built-in presets). A bar whose
/// useful values are bunched at one end shows as a row of tiles that look alike (or all blown
/// out). The bars are the inspector's own (`Foldscape/UI/InspectorBars.swift`): to judge a new
/// range or curve, change it there, run the sheet, look.
/// Not a pass/fail test, and off unless asked for:
///
///     TEST_RUNNER_RANGE_SHEETS=1 scripts/test.sh RangeSheets
///
/// `TEST_RUNNER_RANGE_ROWS=Halo,Fog` renders only the numbers whose name contains one of those.
/// `TEST_RUNNER_RANGE_TILE=640` renders tiles that many pixels wide (two thirds as tall), for a
/// setting whose effect is too fine to see in the usual 240 × 160 (a lens's blur, a soft shadow).
/// `TEST_RUNNER_RANGE_SAMPLES=192` renders each tile with that many samples instead of 48, for a
/// wide lens, whose blur is grainy at 48.
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeRanges/<number>.png`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["RANGE_SHEETS"] != nil))
struct RangeSheets {
    static let renderer = ReferenceImageTests.renderer
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeRanges")
    static let tileWidth = ProcessInfo.processInfo.environment["RANGE_TILE"].flatMap { Int($0) }.flatMap { $0 >= 16 ? $0 : nil } ?? 240
    static let tileHeight = tileWidth * 2 / 3, places = 7
    static let samples = ProcessInfo.processInfo.environment["RANGE_SAMPLES"].flatMap { Int($0) }.flatMap { $0 >= 1 ? $0 : nil } ?? 48

    /// One inspector number: its bar, in the units the row shows (percent for the rows that
    /// show percent), and how to put a value into a scene.
    struct Row {
        let name: String
        let bar: SliderTravel
        /// What the scene needs for the number to show at all (the fog switched on, a headlight added).
        var prepare: (inout SceneModel) -> Void = { _ in }
        let set: (inout SceneModel, Double) -> Void
        /// The values to render, for values no bar reaches (Fog Distance from close by, step
        /// 71-3: its tile has no bar). Nil: `places` values evenly spaced along the bar.
        var values: [Double]? = nil
        /// Built-in presets to render under the two usual scenes.
        var presets: [String] = []
    }

    /// Thick fog seen from close by (step 71-3), down to the floor of `Fog.distanceRange`.
    static let nearFog = [3.0, 1, 0.3, 0.1, 0.03, 0.01]

    /// A close-up: the camera a quarter of the way out, so the picture is a unit or so deep.
    nonisolated static func closeUp(_ scene: inout SceneModel) {
        scene.camera.distance *= 0.25
        scene.lighting.fog.isShown = true
    }

    /// Warm fog that begins just in front of the shape and thickens through its depth, in front
    /// of a separate black backdrop (step 87): the front stays clear and the far side hazes.
    nonisolated static func tintedFogOnBlack(_ scene: inout SceneModel) {
        scene.lighting.separateBackground = true
        scene.lighting.backgroundBrightness = 0
        scene.lighting.fog.isShown = true
        scene.lighting.fog.distance = scene.camera.distance * 0.3
        scene.lighting.fog.start = 0.75
        scene.lighting.fog.tint = [1, 0.7, 0.4]
        scene.lighting.fog.tintBrightness = 0.5
    }

    nonisolated static func facingTheSun(_ scene: inout SceneModel) {
        // The halo is around the sun: look towards it, from below, so it is in the picture.
        scene.camera.yaw = scene.lighting.sunAzimuth + 180
        scene.camera.pitch = -10
    }

    /// A headlight's beam and fall-off hardly show beside the sun: dim the sun and the sky,
    /// brighten the headlight, and move in so the shape fills the picture, near and far.
    nonisolated static func byHeadlight(_ scene: inout SceneModel) {
        scene.lighting.sunBrightness = 0.2
        scene.lighting.skyBrightness = 0.2
        scene.lighting.lights = [.headlight]
        scene.lighting.lights[0].brightness = 1
        scene.camera.distance *= 0.5
    }

    /// A local bulb's distance and radius show clearly with the sun and sky dimmed down.
    nonisolated static func byLocalLight(_ scene: inout SceneModel) {
        scene.lighting.sunBrightness = 0.15
        scene.lighting.skyBrightness = 0.08
        scene.lighting.lights = [Light(kind: .local, azimuth: 35, elevation: 25, brightness: 3.0,
                                       colour: [1.0, 0.82, 0.62], followsCamera: true,
                                       falloff: 1.0, localDistance: 3.2, localRadius: 0.25)]
    }

    /// The same bulb travelling with the camera (step 78-1): its numbers are camera distances,
    /// so one row must read alike on the default scene (5.6 units out) and Megastructure (48).
    nonisolated static func byTravellingLight(_ scene: inout SceneModel) {
        byLocalLight(&scene)
        scene.lighting.lights[0].travelsWithCamera = true
        scene.lighting.lights[0].localDistance = 0.8
        scene.lighting.lights[0].localRadius = 0.1
        scene.lighting.lights[0].referenceDistance = 1
    }

    /// A light's size softens the edges of its shadows, and in both scenes the sun is behind the
    /// camera, so hardly any shadow shows: put the ground under the shape and the sun low at the
    /// side, so the shape casts a long shadow across it.
    nonisolated static func castsShadow(_ scene: inout SceneModel) {
        scene.ground.isShown = true
        scene.lighting.sunElevation = 25
        scene.lighting.sunAzimuth = scene.camera.yaw + 90
        scene.camera.pitch = 25
    }

    nonisolated static func bothFolds(_ scene: inout SceneModel) {
        scene.fractal.boxFold = true
        scene.fractal.sphereFold = true
    }

    static let rows: [Row] = [
        Row(name: "Sun brightness", bar: .lightBrightness,
            set: { $0.lighting.sunBrightness = $1 }),
        Row(name: "Headlight brightness", bar: .headlightBrightness,
            prepare: { $0.lighting.lights = [.headlight] },
            set: { $0.lighting.lights[0].brightness = $1 }),
        Row(name: "Headlight beam width", bar: .beamWidth,
            prepare: byHeadlight, set: { $0.lighting.lights[0].beamWidth = $1 }),
        Row(name: "Headlight soft edge", bar: .beamEdge,
            prepare: { byHeadlight(&$0); $0.lighting.lights[0].beamWidth = 30 },
            set: { $0.lighting.lights[0].beamEdge = $1 }),
        Row(name: "Headlight distance", bar: .headlightDistance,
            prepare: byHeadlight, set: { $0.lighting.lights[0].distanceAhead = $1 }),
        Row(name: "Headlight size", bar: .headlightSize,
            prepare: { byHeadlight(&$0); $0.lighting.lights[0].distanceAhead = 0.3 },
            set: { $0.lighting.lights[0].size = $1 }),
        Row(name: "Headlight fall-off", bar: .headlightFalloff,
            prepare: byHeadlight, set: { $0.lighting.lights[0].falloff = $1 }),
        Row(name: "Local light radius", bar: .localLightRadius,
            prepare: { byLocalLight(&$0); $0.ground.isShown = true }, set: { $0.lighting.lights[0].localRadius = $1 }),
        Row(name: "Local light full at", bar: .localLightReference,
            prepare: byLocalLight, set: { $0.lighting.lights[0].referenceDistance = $1 }),
        Row(name: "Travelling light radius", bar: .travellingLightRadius,
            prepare: { byTravellingLight(&$0); $0.ground.isShown = true }, set: { $0.lighting.lights[0].localRadius = $1 }),
        Row(name: "Travelling light full at", bar: .travellingLightReference,
            prepare: byTravellingLight, set: { $0.lighting.lights[0].referenceDistance = $1 }),
        Row(name: "Fill light brightness", bar: .lightBrightness,
            prepare: { $0.lighting.lights = [.fill(for: $0.lighting)] },
            set: { $0.lighting.lights[0].brightness = $1 }),
        Row(name: "Sun size", bar: .lightSize,
            set: { $0.lighting.sunSize = $1 }),
        Row(name: "Sun size on the ground", bar: .lightSize,
            prepare: castsShadow, set: { $0.lighting.sunSize = $1 }),
        Row(name: "Sky brightness", bar: .skyBrightness,
            set: { $0.lighting.skyBrightness = $1 }),
        Row(name: "Sky below amount", bar: .skyBelowAmount,
            set: { $0.lighting.skyBelowAmount = $1 }, presets: ["Brain Coral", "Fossil Reliquary"]),
        Row(name: "Backdrop pool size", bar: .backdropPoolSize,
            prepare: {
                $0.lighting.separateBackground = true
                $0.lighting.backgroundBrightness = 1
                $0.lighting.backgroundHorizon = [0.01, 0.01, 0.012]
                $0.lighting.backgroundZenith = [0.3, 0.29, 0.27]
                $0.lighting.backgroundRadial = 1
            },
            set: { $0.lighting.backgroundRadialSize = $1 }, presets: ["Brain Coral", "Fossil Reliquary"]),
        Row(name: "Halo", bar: .halo,
            prepare: facingTheSun, set: { $0.lighting.haloStrength = $1 }),
        Row(name: "Halo size", bar: .haloSize,
            prepare: facingTheSun, set: { $0.lighting.haloSize = $1 }),
        Row(name: "Fog distance", bar: .fogDistance,
            prepare: { $0.lighting.fog.isShown = true }, set: { $0.lighting.fog.distance = $1 }),
        Row(name: "Fog distance close up", bar: .fogDistance,
            prepare: closeUp, set: { $0.lighting.fog.distance = $1 }, values: nearFog, presets: ["Sierpinski Octahedron"]),
        Row(name: "Fog distance close up with light shafts", bar: .fogDistance,
            prepare: { closeUp(&$0); facingTheSun(&$0); $0.lighting.fog.scatter = 0.8 },
            set: { $0.lighting.fog.distance = $1 }, values: nearFog, presets: ["Sierpinski Octahedron"]),
        Row(name: "Fog hug ground", bar: .fogHug,
            prepare: { $0.lighting.fog.isShown = true; $0.lighting.fog.distance = 5; $0.ground.isShown = true },
            set: { $0.lighting.fog.hug = $1 }),
        Row(name: "Light shafts", bar: .fogScatter,
            prepare: {
                facingTheSun(&$0)
                $0.lighting.fog.isShown = true
                $0.lighting.fog.distance = 12
            },
            set: { $0.lighting.fog.scatter = $1 }),
        Row(name: "Shaft directionality", bar: .fogAnisotropy,
            prepare: {
                facingTheSun(&$0)
                $0.lighting.fog.isShown = true
                $0.lighting.fog.distance = 12
                $0.lighting.fog.scatter = 0.8
            },
            set: { $0.lighting.fog.anisotropy = $1 }),
        // Thick fog (half hidden half a camera distance in), so where it begins shows (step 87).
        Row(name: "Fog start", bar: .fogStart,
            prepare: { $0.lighting.fog.isShown = true; $0.lighting.fog.distance = $0.camera.distance * 0.5; $0.ground.isShown = true },
            set: { $0.lighting.fog.start = $1 }, presets: ["Brain Coral", "Fossil Reliquary"]),
        // The tint against a black backdrop, where a fog without one shows nothing.
        Row(name: "Fog tint amount", bar: .fogTintAmount,
            prepare: { tintedFogOnBlack(&$0) }, set: { $0.lighting.fog.tintAmount = $1 }, presets: ["Fossil Reliquary"]),
        Row(name: "Fog tint brightness", bar: .fogTintBrightness,
            prepare: { tintedFogOnBlack(&$0); $0.lighting.fog.tintAmount = 1 },
            set: { $0.lighting.fog.tintBrightness = $1 }, presets: ["Fossil Reliquary"]),
        Row(name: "Ground height", bar: .groundHeight,
            prepare: { $0.ground.isShown = true }, set: { $0.ground.height = $1 }),
        Row(name: "Ground roughness", bar: .groundRoughness,
            prepare: { $0.ground.isShown = true }, set: { $0.ground.roughness = $1 }),
        Row(name: "Ground roughness of a metal", bar: .groundRoughness,
            prepare: { $0.ground.isShown = true; $0.ground.metal = 1 }, set: { $0.ground.roughness = $1 }),
        Row(name: "Ground metal", bar: .groundMetal,
            prepare: { $0.ground.isShown = true; $0.ground.roughness = 0.2 }, set: { $0.ground.metal = $1 }),
        Row(name: "Ground radius", bar: .groundRadius,
            prepare: { $0.ground.isShown = true; $0.ground.shape = .disc }, set: { $0.ground.radius = $1 }),
        Row(name: "Ground edge fade", bar: .groundEdgeFade,
            prepare: { $0.ground.isShown = true; $0.ground.shape = .disc; $0.ground.radius = 4 },
            set: { $0.ground.edgeFade = $1 }),
        Row(name: "Ground ripples", bar: .groundRipples,
            prepare: { $0.ground.isShown = true; $0.ground.roughness = 0.05 }, set: { $0.ground.ripples = $1 }),
        Row(name: "Ground ripple size", bar: .groundRippleSize,
            prepare: { $0.ground.isShown = true; $0.ground.roughness = 0.05; $0.ground.ripples = 0.1 },
            set: { $0.ground.rippleSize = $1 }),
        Row(name: "Ground wind direction", bar: .groundRippleAngle,
            prepare: { $0.ground.isShown = true; $0.ground.roughness = 0.05; $0.ground.ripples = 0.12; $0.ground.ripplePattern = .waves },
            set: { $0.ground.rippleAngle = $1 }),
        Row(name: "Ground water drift", bar: .groundRipplePhase,
            prepare: { $0.ground.isShown = true; $0.ground.roughness = 0.05; $0.ground.ripples = 0.12; $0.ground.ripplePattern = .waves },
            set: { $0.ground.ripplePhase = $1 }),
        // Two presets that focus on part of the shape (step 72-3): on the two usual scenes the
        // whole shape is near the plane of focus, so only a wide lens shows.
        Row(name: "Aperture (%)", bar: .aperture,
            set: { $0.lens.aperture = $1 / 100 }, presets: ["Salt Garden", "Shakudo Carapace"]),
        Row(name: "Bokeh angle", bar: .bokehRotation,
            prepare: { $0.lens.aperture = 0.02; $0.lens.bokehBlades = 6 },
            set: { $0.lens.bokehRotation = $1 }),
        Row(name: "Exposure", bar: .exposure,
            set: { $0.post.exposure = $1 }),
        Row(name: "Bloom", bar: .bloom,
            prepare: { $0.material.gradientEmissions[0] = 6 },
            set: { $0.post.bloom = $1 }),
        Row(name: "Bloom threshold", bar: .bloomThreshold,
            prepare: { $0.material.gradientEmissions[0] = 6; $0.post.bloom = 0.6 },
            set: { $0.post.bloomThreshold = $1 }),
        Row(name: "Bloom radius", bar: .bloomRadius,
            prepare: { $0.material.gradientEmissions[0] = 6; $0.post.bloom = 0.6 },
            set: { $0.post.bloomRadius = $1 }),
        Row(name: "Vignette", bar: .vignette,
            set: { $0.post.vignette = $1 }),
        // Brain Coral's pale edge against black shows a fringe most plainly (step 72-3).
        Row(name: "Chromatic aberration (%)", bar: .chromaticAberration,
            set: { $0.post.chromaticAberration = $1 / 100 }, presets: ["Brain Coral"]),
        Row(name: "Depth aberration (%)", bar: .depthAberration,
            set: { $0.post.depthAberration = $1 / 100 }),
        Row(name: "Lens distortion", bar: .lensDistortion,
            set: { $0.post.lensDistortion = $1 }),
        Row(name: "Grain (%)", bar: .grain,
            set: { $0.post.grain = $1 / 100 }),
        Row(name: "Lift", bar: .gradeLift,
            set: { $0.post.grade.all.lift = $1 }),
        Row(name: "Gamma", bar: .gradeGamma,
            set: { $0.post.grade.all.gamma = $1 }),
        Row(name: "Gain", bar: .gradeGain,
            set: { $0.post.grade.all.gain = $1 }),
        Row(name: "Roughness", bar: .roughness,
            set: { $0.material.roughness = $1 }),
        Row(name: "Roughness of a metal", bar: .roughness,
            prepare: { $0.material.metal = 1 }, set: { $0.material.roughness = $1 }),
        Row(name: "Metal", bar: .metal,
            prepare: { $0.material.roughness = 0.3 }, set: { $0.material.metal = $1 }),
        Row(name: "Glitter smoothing", bar: .glitterSmoothing,
            prepare: { $0.material.roughness = 0; $0.material.metal = 1 }, set: { $0.material.glitterSmoothing = $1 }),
        Row(name: "Coat", bar: .coat,
            prepare: { $0.material.roughness = 0.5 }, set: { $0.material.coat = $1 }),
        Row(name: "Coat roughness", bar: .coatRoughness,
            prepare: { $0.material.roughness = 0.5; $0.material.coat = 1 }, set: { $0.material.coatRoughness = $1 }),
        Row(name: "Micro-bump", bar: .bump,
            set: { $0.material.bump = $1 }),
        Row(name: "Bump size", bar: .bumpSize,
            prepare: { $0.material.bump = 0.8 }, set: { $0.material.bumpSize = $1 }),
        Row(name: "Sheen", bar: .sheen,
            set: { $0.material.sheen = $1 }),
        Row(name: "Sheen width", bar: .sheenRoughness,
            prepare: { $0.material.sheen = 1 }, set: { $0.material.sheenRoughness = $1 }),
        Row(name: "Backlight", bar: .translucency,
            prepare: { $0.lighting.sunAzimuth = $0.camera.yaw + 170; $0.lighting.sunElevation = 15 },
            set: { $0.material.translucency = $1 }),
        Row(name: "Backlight depth", bar: .translucencyDepth,
            prepare: { $0.lighting.sunAzimuth = $0.camera.yaw + 170; $0.lighting.sunElevation = 15; $0.material.translucency = 1 },
            set: { $0.material.translucencyDepth = $1 }),
        Row(name: "Glass", bar: .transmission,
            prepare: { $0.material.roughness = 0.05 }, set: { $0.material.transmission = $1 }),
        Row(name: "IOR", bar: .ior,
            prepare: { $0.material.roughness = 0.02; $0.material.transmission = 1 }, set: { $0.material.ior = $1 }),
        Row(name: "Glass absorption depth", bar: .absorptionDepth,
            prepare: { $0.material.roughness = 0.05; $0.material.transmission = 1 }, set: { $0.material.absorptionDepth = $1 }),
        Row(name: "Subsurface", bar: .subsurface,
            prepare: { $0.material.roughness = 0.3 }, set: { $0.material.subsurface = $1 }),
        Row(name: "Subsurface depth", bar: .subsurfaceDepth,
            prepare: { $0.material.roughness = 0.3; $0.material.subsurface = 1 }, set: { $0.material.subsurfaceDepth = $1 }),
        // Lit from behind and a little above, on a dark backdrop, so what comes through the
        // thin parts is most of the picture (step 89).
        Row(name: "Subsurface directionality", bar: .subsurfaceAnisotropy,
            prepare: {
                $0.lighting.sunAzimuth = $0.camera.yaw + 180; $0.lighting.sunElevation = -$0.camera.pitch + 8
                $0.lighting.sunFollowsCamera = false
                $0.lighting.skyBrightness *= 0.2
                $0.material.roughness = 0.3; $0.material.subsurface = 1; $0.material.subsurfaceDepth = 0.4
            },
            set: { $0.material.subsurfaceAnisotropy = $1 }, presets: ["Brain Coral", "Gossamer Cage"]),
        Row(name: "Slope amount", bar: .slopeAmount,
            set: { $0.material.slopeAmount = $1 }),
        // A red top color fully on, so where it starts is plain to see.
        Row(name: "Slope angle", bar: .slopeAngle,
            prepare: { $0.material.slopeAmount = 1; $0.material.top = [1, 0.1, 0.1] },
            set: { $0.material.slopeAngle = $1 }),
        Row(name: "Gradient repeat", bar: .gradientRepeat,
            set: { $0.material.gradientRepeat = $1 }),
        Row(name: "Position x", bar: .position,
            set: { $0.placement.position.x = $1 }),
        // The box and sphere folds show mostly together (alone, one swells the shape into a block,
        // the other hardly changes it), so each row has both on, the others at their defaults.
        Row(name: "Box fold limit", bar: .boxFoldLimit,
            prepare: bothFolds, set: { $0.fractal.boxFoldLimit = $1 }),
        // The inner radius at its default, 0.5, or the outer radius where that is smaller.
        Row(name: "Sphere outer radius", bar: .sphereOuterRadius,
            prepare: bothFolds, set: { $0.fractal.sphereOuterRadius = $1 }),
        Row(name: "Sphere inner radius", bar: .sphereInnerRadius,
            prepare: bothFolds, set: { $0.fractal.sphereInnerRadius = $1 }),
        // Plane offset on the first plane and on all planes together (to judge cages and webs).
        Row(name: "Plane 1 offset", bar: .planeOffset,
            set: { $0.fractal.planes[0].offset = $1 }),
        Row(name: "All planes offset", bar: .planeOffset,
            set: { scene, value in
                for i in scene.fractal.planes.indices { scene.fractal.planes[i].offset = value }
            }),
        Row(name: "Softness", bar: .foldSmoothness,
            set: { $0.fractal.foldSmoothness = $1 }),
        // Geode cutout (step 54): flat slice sweep and spherical cavity scoop on both scenes.
        Row(name: "Cutout offset", bar: .cutoutOffset,
            prepare: { $0.fractal.cutout.kind = .slice },
            set: { $0.fractal.cutout.offset = $1 }),
        Row(name: "Cutout radius", bar: .cutoutRadius,
            prepare: { $0.fractal.cutout.kind = .sphere },
            set: { $0.fractal.cutout.radius = $1 }),
        // 4D Slice (step 55): symmetric unfold loop, W-slice sweep, 4th-axis center, and XW plane tilt.
        Row(name: "4D unfold", bar: .slice4DAngle,
            prepare: { $0.fractal.slice4D.isEnabled = true },
            set: { $0.fractal.slice4D.foldAngle = $1 }),
        Row(name: "Slice W", bar: .slice4DW,
            prepare: { $0.fractal.slice4D.isEnabled = true },
            set: { $0.fractal.slice4D.sliceW = $1 }),
        Row(name: "Center W", bar: .slice4DCentreW,
            prepare: { $0.fractal.slice4D.isEnabled = true; $0.fractal.slice4D.foldAngle = 45 },
            set: { $0.fractal.slice4D.centreW = $1 }),
        Row(name: "Slice XW", bar: .slice4DAngle,
            prepare: { $0.fractal.slice4D.isEnabled = true },
            set: { $0.fractal.slice4D.xw = $1 }),
        // Menger fold, interleaved mid-fold rotation, and Hybrid Schedule detail scale (step 59).
        Row(name: "Menger split", bar: .mengerOffset,
            prepare: {
                $0.fractal = $0.fractal.withSymmetry(.octahedral, centreAt: .vertex)
                $0.fractal.scale = 3
                $0.fractal.centre = [1, 1, 1]
                $0.fractal.shape.size = 1
                $0.fractal.mengerFold = true
            },
            set: { $0.fractal.mengerOffset = $1 }),
        Row(name: "Rotate between x", bar: .midFoldRotation,
            prepare: {
                $0.fractal.foldsTwice = true
                $0.fractal.midFoldSplit = 0
            },
            set: { $0.fractal.rotateBetweenFolds.x = $1 }),
        Row(name: "Rotate between split x", bar: .midFoldRotation,
            prepare: {
                $0.fractal = $0.fractal.withSymmetry(.octahedral, centreAt: .vertex)
                $0.fractal.scale = 2.4
                $0.fractal.centre = [1, 1, 1]
                $0.fractal.shape.size = 0.8
                $0.fractal.foldsTwice = true
                $0.fractal.midFoldSplit = 3
            },
            set: { $0.fractal.rotateBetweenFolds.x = $1 }),
        Row(name: "Detail scale", bar: .scheduleScale,
            prepare: {
                $0.fractal.schedule = IterationSchedule(isEnabled: true, startIteration: 3, fold: .octahedral,
                                                        scale: 2.5, centre: [1, 1, 1], mengerFold: true)
            },
            set: { $0.fractal.schedule.scale = $1 }),
        // Space Warp (step 60): off-center sphere inversion, global twist & bend, and spatial repeat.
        Row(name: "Inversion radius", bar: .inversionRadius,
            prepare: { $0.fractal.warp.inversionEnabled = true },
            set: { $0.fractal.warp.inversionRadius = $1 }),
        Row(name: "Inversion center y", bar: .inversionCenter,
            prepare: { $0.fractal.warp.inversionEnabled = true },
            set: { $0.fractal.warp.inversionCenter.y = $1 }),
        Row(name: "Global twist", bar: .warpTwist,
            set: { $0.fractal.warp.twist = $1 }),
        Row(name: "Global bend", bar: .warpBend,
            set: { $0.fractal.warp.bend = $1 }),
        Row(name: "Repeat spacing", bar: .repeatSpacing,
            prepare: {
                $0.fractal.warp.repeatMode = .mirror
                $0.camera.distance *= 2.2
                $0.camera.pitch = 25
            },
            set: { $0.fractal.warp.repeatSpacing = [$1, $1, $1] }),
        Row(name: "Max march distance", bar: .maxMarchDistance,
            prepare: {
                $0.fractal.warp.repeatMode = .mirror
                $0.camera.distance *= 3.0
                $0.camera.pitch = 18
            },
            set: { $0.fractal.warp.maxMarchDistance = $1 }),
        // Emissive crevice/core glow in a dim studio setting so both direct glow and bounce light show.
        Row(name: "Gradient emission", bar: .emission,
            prepare: {
                $0.lighting.sunBrightness = 0.25
                $0.lighting.skyBrightness = 0.15
                $0.material.gradientSource = .cavity
                $0.material.gradientRepeat = 0.7
                $0.material.slopeAmount = 0
                $0.material.gradientCount = 3
                $0.material.gradientColours[0] = ScreenColour.linear([1.0, 0.36, 0.06])
                $0.material.gradientColours[1] = ScreenColour.linear([0.14, 0.15, 0.18])
                $0.material.gradientColours[2] = ScreenColour.linear([0.24, 0.25, 0.28])
            },
            set: { $0.material.gradientEmissions[0] = $1 }),
        // A glow in dim light (step 70-2b): a driver over the whole surface, and a cut face.
        Row(name: "Emission driver high", bar: .emissionDriver, prepare: glowing,
            set: { $0.material.emissionDriver.high = $1 }),
        Row(name: "Cut face emission", bar: .cutFaceEmission, prepare: cut,
            set: { $0.material.cutFace.emission = $1 }),
        // The Material Mask's band (step 70e-1), its accent tinted so the band shows plainly.
        Row(name: "Mask position", bar: .maskPosition, prepare: masked,
            set: { $0.material.mask.position = $1 }),
        Row(name: "Mask band width", bar: .maskWidth, prepare: masked,
            set: { $0.material.mask.width = $1 }),
        Row(name: "Mask feather", bar: .maskFeather, prepare: { masked(&$0); $0.material.mask.width = 1 },
            set: { $0.material.mask.feather = $1 }),
    ]

    nonisolated static func masked(_ scene: inout SceneModel) {
        scene.material.mask.source = .curvature
        scene.material.mask.feather = 0
        scene.material.mask.tint = [1, 0.1, 0.05]
        scene.material.mask.tintAmount = 1
    }

    nonisolated static func glowing(_ scene: inout SceneModel) {
        scene.lighting.sunBrightness = 0.25
        scene.lighting.skyBrightness = 0.15
        scene.material.emissionDriver.source = .curvature
    }

    nonisolated static func cut(_ scene: inout SceneModel) {
        scene.lighting.sunBrightness = 0.25
        scene.lighting.skyBrightness = 0.15
        scene.fractal.cutout.kind = .slice
        scene.fractal.cutout = scene.fractal.cutout.facingCamera(scene.camera, placement: scene.placement)
        scene.material.cutFace.isEnabled = true
    }

    @Test func sheets() throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        let wanted = ProcessInfo.processInfo.environment["RANGE_ROWS"]?.components(separatedBy: ",")
        let megastructure = try SceneModel.megastructureFixture()
        for row in Self.rows where wanted?.contains(where: { row.name.localizedCaseInsensitiveContains($0) }) ?? true {
            let strips = try [("default scene", SceneModel()), ("Megastructure", megastructure)]
                + row.presets.map { ($0, try SceneModel.builtInPreset($0)) }
            let values = row.values ?? (0..<Self.places).map { row.bar.value(at: Double($0) / Double(Self.places - 1)) }
            let labelHeight = 22, margin = 8
            let canvas = Canvas(width: margin + values.count * (Self.tileWidth + margin),
                                height: margin + strips.count * (2 * labelHeight + Self.tileHeight + margin))
            for (s, (title, base)) in strips.enumerated() {
                let top = margin + s * (2 * labelHeight + Self.tileHeight + margin)
                canvas.text("\(row.name): \(title)", x: margin, y: top + 2, size: 15)
                for (place, value) in values.enumerated() {
                    var scene = base
                    row.prepare(&scene)
                    row.set(&scene, value)
                    let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                        width: Self.tileWidth, height: Self.tileHeight, samples: Self.samples,
                        scene: scene.clamped(), debugView: .shaded))
                    let x = margin + place * (Self.tileWidth + margin)
                    canvas.text(value.formatted(.number.precision(.significantDigits(1...3))),
                                x: x, y: top + labelHeight + 2, size: 14)
                    canvas.image(picture, x: x, y: top + 2 * labelHeight)
                }
            }
            let file = row.name.replacingOccurrences(of: " (%)", with: "").replacingOccurrences(of: " ", with: "-").lowercased()
            try canvas.pixelImage().writePNG(to: Self.output.appending(path: "\(file).png"))
        }
        print("RANGE SHEETS: \(Self.output.path)")
    }
}
