import Foundation
import Metal
import Testing
@testable import Foldscape

/// The pictures in the README and `docs/` (step 27c): the default scene and every built-in preset,
/// rendered the way a final render is (raw path tracing, no denoiser), and the default scene in each
/// debug view (27c-2; not Motion, which is gray while nothing moves), and the feature pages' pictures (27c-3). Not a pass/fail test, and off
/// unless asked for; `scripts/docs-pictures.sh` runs it and copies the result into `docs/images/`.
///
///     TEST_RUNNER_DOCS_PICTURES=1 scripts/test.sh DocsPictures
///
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeDocsPictures/*.png`.
///
/// `scripts/docs-pictures.sh <name>…` makes only the pictures named (step 67c-2), for a step that
/// adds a few: it sets `TEST_RUNNER_DOCS_PICTURES_ONLY` to the names, separated by commas.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["DOCS_PICTURES"] != nil))
struct DocsPictures {
    static let renderer = ReferenceImageTests.renderer
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeDocsPictures")
    static let width = 960, height = 600, samples = 512

    /// The pictures asked for by name; `nil` is every picture.
    static let only: [String]? = ProcessInfo.processInfo.environment["DOCS_PICTURES_ONLY"]
        .map { $0.split(separator: ",").map(String.init) }

    /// Whether to make the picture with this file name (without its ending). A name in `patterns`
    /// may use the shell's wildcards: "feature-lights-*".
    nonisolated static func isWanted(_ name: String, only patterns: [String]?) -> Bool {
        guard let patterns else { return true }
        return patterns.contains { fnmatch($0, name, 0) == 0 }
    }

    /// "Fractal Dodecahedron" → "fractal-dodecahedron", so file names need no quoting in Markdown.
    static func fileName(_ name: String) -> String {
        name.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: "-")
    }

    @Test func presetPictures() throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        var scenes = [(name: "default", scene: SceneModel())]
        scenes += PresetLibrary.standard.builtInPresets().map { ("preset-" + Self.fileName($0.name), $0.scene) }
        #expect(scenes.count > 1)
        for (name, scene) in scenes where Self.isWanted(name, only: Self.only) {
            let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                width: Self.width, height: Self.height, samples: Self.samples, scene: scene, debugView: .shaded))
            try picture.writePNG(to: Self.output.appending(path: name + ".png"))
        }
        print("DOCS PICTURES: \(Self.output.path)")
    }

    /// Half size: they sit three to a row in `docs/how-it-works.md`. A few samples smooth the edges;
    /// the views themselves have no noise.
    @Test func debugViewPictures() throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        let views: [DebugView] = [.normals, .steps, .depth, .distance, .albedo]
        for view in views where Self.isWanted("debug-" + Self.fileName(view.name), only: Self.only) {
            let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                width: Self.width / 2, height: Self.height / 2, samples: 16, scene: SceneModel(), debugView: view))
            try picture.writePNG(to: Self.output.appending(path: "debug-" + Self.fileName(view.name) + ".png"))
        }
    }

    /// The pictures on the feature pages in `docs/features/` (27c-3), half size like the debug
    /// views: each shows one setting changed on the default scene.
    @Test func featurePictures() async throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        var scenes: [(name: String, scene: SceneModel)] = []
        // Shape: how the detail builds up, one iteration at a time.
        for iterations in [1, 2, 3, 12] {
            var scene = SceneModel()
            scene.fractal.iterations = iterations
            scenes.append(("feature-shape-iterations-\(iterations)", scene))
        }
        // Per-plane fold offsets (step 49): negative offsets widen the default dodecahedron into
        // a hollow cratered mineral specimen, pulled back so it fits the frame.
        var offsetPlanes = SceneModel()
        offsetPlanes.fractal.planes[0].offset = -0.35
        offsetPlanes.fractal.planes[1].offset = -0.2
        offsetPlanes.camera.distance *= 2.0
        scenes.append(("feature-shape-plane-offsets", offsetPlanes))
        // Smooth folding (step 53): rounds sharp polyhedral mirror creases into organic coral/mineral curves.
        var smoothFolded = SceneModel()
        smoothFolded.fractal.foldSmoothness = 0.2
        scenes.append(("feature-shape-smooth-folding", smoothFolded))
        // Geode cutout (step 54): flat Slice and concave Sphere cavity on the default dodecahedron.
        var sliced = SceneModel()
        sliced.fractal.cutout.kind = .slice
        scenes.append(("feature-shape-cutout-slice", sliced))
        var scooped = SceneModel()
        scooped.fractal.cutout.kind = .sphere
        scenes.append(("feature-shape-cutout-sphere", scooped))
        // 4D Slice (step 55): two stages of a symmetric 0° → 360° Unfold loop on the default dodecahedron.
        var unfold60 = SceneModel()
        unfold60.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 60)
        scenes.append(("feature-shape-4d-unfold-60", unfold60))
        var unfold240 = SceneModel()
        unfold240.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 240)
        scenes.append(("feature-shape-4d-unfold-240", unfold240))
        // Menger fold, interleaved mid-fold split, and Hybrid Schedule (step 59).
        var mengerSponge = SceneModel()
        mengerSponge.fractal = mengerSponge.fractal.withSymmetry(.octahedral, centreAt: .vertex)
        mengerSponge.fractal.scale = 3
        mengerSponge.fractal.centre = [1, 1, 1]
        mengerSponge.fractal.shape = BaseShape(size: 1)
        mengerSponge.fractal.mengerFold = true
        mengerSponge.camera.distance *= 1.35
        scenes.append(("feature-shape-menger-fold", mengerSponge))
        var midFoldSplit = mengerSponge
        midFoldSplit.fractal.scale = 2.6
        midFoldSplit.fractal.foldsTwice = true
        midFoldSplit.fractal.midFoldSplit = 3
        midFoldSplit.fractal.rotateBetweenFolds = [-18, 12, 0]
        scenes.append(("feature-shape-mid-fold-split", midFoldSplit))
        var hybridSchedule = SceneModel()
        hybridSchedule.fractal.schedule = IterationSchedule(
            isEnabled: true, startIteration: 3, fold: .octahedral,
            scale: 2.5, centre: [1, 1, 1], mengerFold: true
        )
        scenes.append(("feature-shape-hybrid-schedule", hybridSchedule))
        // Space Warp (step 60): off-center sphere inversion, global Twist & Bend, and infinite Mirror XZ landscape.
        var sphereInversion = SceneModel()
        sphereInversion.fractal.warp.inversionEnabled = true
        sphereInversion.fractal.warp.inversionCenter = [0, -2.0, 0]
        sphereInversion.fractal.warp.inversionRadius = 1.5
        scenes.append(("feature-shape-sphere-inversion", sphereInversion))
        var twistBend = SceneModel()
        twistBend.fractal.warp.twist = 50
        twistBend.fractal.warp.bend = 25
        scenes.append(("feature-shape-twist-bend", twistBend))
        var mirrorLandscape = SceneModel()
        mirrorLandscape.fractal.warp.repeatMode = .mirror
        mirrorLandscape.fractal.warp.repeatSpacing = [3.6, 3.6, 3.6]
        mirrorLandscape.fractal.warp.maxMarchDistance = 90
        mirrorLandscape.camera.distance *= 2.4
        mirrorLandscape.camera.pitch = 22
        mirrorLandscape.lighting.fog = Fog(isShown: true, distance: 35, hug: 0, amount: 1)
        scenes.append(("feature-shape-mirror-tiling", mirrorLandscape))
        // Box and sphere folds (step 47a): both on at their starting values on the default shape,
        // and the Mandelbox-like cube (Octahedral planes, scale 2.5, center (1, 1, 1)), pulled back
        // so it fits the frame.
        var folded = SceneModel()
        folded.fractal.boxFold = true
        folded.fractal.sphereFold = true
        scenes.append(("feature-shape-box-and-sphere-folds", folded))
        var mandelbox = folded
        mandelbox.fractal.planes = FoldPlane.mengerStyle
        mandelbox.fractal.foldPasses = 1
        mandelbox.fractal.scale = 2.5
        mandelbox.fractal.centre = [1, 1, 1]
        mandelbox.camera.distance *= 2.2
        scenes.append(("feature-shape-mandelbox-like", mandelbox))
        // Placement: the same shape turned, made smaller and moved aside; camera and sun unchanged.
        var placed = SceneModel()
        placed.placement = Placement(position: [0.6, 0.3, 0], rotation: [30, 40, 0], size: 0.6)
        scenes.append(("feature-placement-unplaced", SceneModel()))
        scenes.append(("feature-placement-placed", placed))
        // Surface: the default gradient, and the gradient repeated four times as often.
        var narrow = SceneModel()
        narrow.material.gradientRepeat = 4
        scenes.append(("feature-surface-gradient", SceneModel()))
        scenes.append(("feature-surface-gradient-repeat-4", narrow))
        // The shine (step 30a): the default scene polished, then as a metal, then a metal in one
        // plain gold colour (a metal takes the surface colour, so gold needs a gold surface).
        var polished = SceneModel()
        polished.material.roughness = 0.3
        var metal = polished
        metal.material.metal = 1
        let gold = MaterialSheets.plain([1.0, 0.77, 0.34], in: metal)
        scenes.append(("feature-surface-roughness-03", polished))
        scenes.append(("feature-surface-metal", metal))
        scenes.append(("feature-surface-gold", gold))
        // Glitter smoothing (step 31c): a polished metal shape on a mirror ground, seen close
        // with a low sun (the default scene shows too little glitter at this size).
        scenes.append(("feature-surface-glitter-smoothing-0", GlossRenderTests.glitteringShape(smoothing: 0)))
        scenes.append(("feature-surface-glitter-smoothing-05", GlossRenderTests.glitteringShape(smoothing: 0.5)))
        // A clear coat (step 32): the default scene seen close, bare and under a full coat, and
        // the gold at Roughness 0.5 under one (a sharp coat over a rough metal).
        var close = SceneModel()
        close.camera.distance *= 0.45
        var coated = close
        coated.material.coat = 1
        var coatedGold = gold
        coatedGold.camera.distance *= 0.45
        coatedGold.material.roughness = 0.5
        coatedGold.material.coat = 1
        scenes.append(("feature-surface-coat-0", close))
        scenes.append(("feature-surface-coat-1", coated))
        scenes.append(("feature-surface-coat-gold", coatedGold))
        // Subsurface's Directionality (step 89): the Megastructure's thin plates with the sun
        // straight behind them and a dim sky (the default scene's parts are too thick for its
        // Depth to show it), scattering evenly and mostly straight on.
        var backlit = try SceneModel.megastructureFixture()
        backlit.lighting.sunAzimuth = backlit.camera.yaw + 180
        backlit.lighting.sunElevation = -backlit.camera.pitch + 8
        backlit.lighting.sunFollowsCamera = false
        backlit.lighting.skyBrightness *= 0.2
        backlit.material.roughness = 0.3
        backlit.material.subsurface = 1
        backlit.material.subsurfaceDepth = 0.4
        var forward = backlit
        forward.material.subsurfaceAnisotropy = 0.75
        scenes.append(("feature-surface-directionality-0", backlit))
        scenes.append(("feature-surface-directionality-075", forward))
        scenes += try await lightSkyGroundScenes()
        scenes += cameraLensScenes()
        scenes += try mixerTimelineScenes()
        for (name, scene) in scenes where Self.isWanted(name, only: Self.only) {
            let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                width: Self.width / 2, height: Self.height / 2, samples: 256, scene: scene, debugView: .shaded))
            try picture.writePNG(to: Self.output.appending(path: name + ".png"))
        }
        try renderingPictures()
    }

    /// The Mixer and Timeline and video pages (27c-3, fourth session).
    private func mixerTimelineScenes() throws -> [(name: String, scene: SceneModel)] {
        var scenes: [(name: String, scene: SceneModel)] = []
        // Mixer: the default scene as A, Brain Coral as B, half way and all the way; A's camera stays.
        let coral = try SceneModel.builtInPreset("Brain Coral")
        for amount in [0.5, 1.0] {
            let mixer = Mixer(b: Mixer.Channel(name: "Brain Coral", from: coral), amount: amount)
            scenes.append(("feature-mixer-coral-\(Int(amount * 100))", mixer.applied(to: SceneModel())))
        }
        // Step 49: cross-symmetry mix (default Icosahedral halfway to Sierpinski Octahedron),
        // staying solid through nearest-normal plane matching and wedge-safe centre folding.
        let octahedron = try SceneModel.builtInPreset("Sierpinski Octahedron")
        let octaMix = Mixer(b: Mixer.Channel(name: "Sierpinski Octahedron", from: octahedron), amount: 0.5)
        scenes.append(("feature-mixer-octahedron-50", octaMix.applied(to: SceneModel())))
        // Step 39: Brain Coral's colors and light on the default shape (Shape's weight at 0).
        var colorsOnly = Mixer(b: Mixer.Channel(name: "Brain Coral", from: coral), amount: 1)
        colorsOnly.weights.shape = 0
        scenes.append(("feature-mixer-coral-colors", colorsOnly.applied(to: SceneModel())))
        // Timeline: two keys 4 s apart, the second orbited 60° with the Warm light; halfway and the
        // second key (the first key is the default scene, already rendered as feature-lights-sun).
        var second = SceneModel()
        second.camera.yaw += 60
        second.lighting.colours = .warm
        var timeline = Timeline()
        timeline.addKey(SceneModel(), at: 0)
        timeline.addKey(second, at: 4)
        for time in [2.0, 4.0] {
            if let scene = timeline.scene(at: time) { scenes.append(("feature-timeline-\(Int(time))s", scene)) }
        }
        return scenes
    }

    /// The Camera and Lens and post pages (27c-3, third session).
    private func cameraLensScenes() -> [(name: String, scene: SceneModel)] {
        var scenes: [(name: String, scene: SceneModel)] = []
        // Camera: a narrow and a wide field of view, the distance changed with it so the shape
        // stays about the same size (the height seen at the target is distance × tan(½ field of view)).
        let heightSeen = OrbitCamera().visibleHeightAtTarget
        for fieldOfView in [20.0, 80.0] {
            var scene = SceneModel()
            scene.camera.fieldOfView = fieldOfView
            scene.camera.distance = heightSeen / (2 * scene.camera.tanHalfFieldOfView)
            scenes.append(("feature-camera-fov-\(Int(fieldOfView))", scene))
        }
        // Lens: depth of field, focused on the nearest part (the target is the middle, 5.6 away).
        var blur = SceneModel()
        blur.lens = Lens(aperture: 0.02, focus: 0.72)
        scenes.append(("feature-lens-depth-of-field", blur))
        // Post: the reference shader's look (step 9).
        var reference = SceneModel()
        reference.post.chromaticAberration = 0.0015
        reference.post.vignette = 1
        reference.post.grain = 0.02
        reference.post.grade.red.gain = 1.03
        reference.post.grade.blue.gain = 0.95
        scenes.append(("feature-post-reference-look", reference))
        return scenes
    }

    /// The Rendering page (27c-3, third session): the default scene raw at 1 and 16 samples, and
    /// one sample through the denoiser, presented as the window shows it while moving (as
    /// `DenoiserTests` does; 256 samples is the default picture). MetalFX is Apple's code, so the
    /// denoised picture may change a little with macOS.
    private func renderingPictures() throws {
        let width = Self.width / 2, height = Self.height / 2
        for samples in [1, 16] where Self.isWanted("feature-rendering-samples-\(samples)", only: Self.only) {
            let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                width: width, height: height, samples: samples, scene: SceneModel(), debugView: .shaded))
            try picture.writePNG(to: Self.output.appending(path: "feature-rendering-samples-\(samples).png"))
        }
        guard Self.isWanted("feature-rendering-denoised-1", only: Self.only) else { return }
        let renderer = Self.renderer
        let scene = SceneModel()
        let denoiser = try #require(Denoiser(device: renderer.device, inputWidth: width, inputHeight: height, outputWidth: width, outputHeight: height))
        let commandBuffer = try #require(renderer.commandQueue.makeCommandBuffer())
        let accumulation = renderer.makeAccumulation(width: width, height: height)
        let output = try #require(renderer.device.makeTexture2D(Renderer.pixelFormat, width: width, height: height,
            usage: .shaderWrite, storageMode: .shared))
        renderer.encodeSample(into: accumulation, sampleIndex: 0, on: commandBuffer, scene: scene, debugView: .shaded,
                              guides: denoiser.guides)
        denoiser.encode(colour: accumulation, sampleCount: 1, camera: scene.camera, jitter: SIMD2(0.5, 0.5),
                        resetHistory: true, exposureScale: Float(scene.post.exposureScale), on: commandBuffer)
        renderer.encodePresent(from: accumulation, sampleCount: 1, into: output, on: commandBuffer,
                               debugView: .shaded, post: scene.post, denoised: denoiser.output)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        try PixelImage(texture: output).writePNG(to: Self.output.appending(path: "feature-rendering-denoised-1.png"))
    }

    /// The Lights, Sky and fog, and Ground pages (27c-3, second session). The halo and fog need
    /// the sun or the horizon in view, so those pictures also lower the camera; the captions say so.
    private func lightSkyGroundScenes() async throws -> [(name: String, scene: SceneModel)] {
        var scenes: [(name: String, scene: SceneModel)] = []
        // Lights: the sun alone (the default), plus a fill light, plus a headlight. (The sun
        // flipped to the front was tried and dropped: on the default scene it looked the same.)
        var fill = SceneModel()
        fill.lighting.lights = [Light.fill(for: fill.lighting)]
        var headlight = SceneModel()
        headlight.lighting.lights = [Light.headlight]
        // The two macro moods (step 90), on presets of the kind they are for. Backlit Coral
        // glows through thin parts, so its picture has Subsurface on (the caption says so).
        var softbox = try SceneModel.builtInPreset("Fossil Reliquary")
        softbox.lighting = softbox.lighting.applying(.macroSoftbox)
        var backlit = try SceneModel.builtInPreset("Undertow")
        backlit.material.roughness = 0.3
        backlit.material.subsurface = 1
        backlit.material.subsurfaceDepth = 0.4
        backlit.material.subsurfaceAnisotropy = 0.75
        backlit.lighting = backlit.lighting.applying(.backlitCoral)
        scenes.append(("feature-lights-mood-macro-softbox", softbox))
        scenes.append(("feature-lights-mood-backlit-coral", backlit))
        scenes.append(("feature-lights-sun", SceneModel()))
        scenes.append(("feature-lights-fill", fill))
        scenes.append(("feature-lights-headlight", headlight))
        // The headlight where it is for: inside a hollow of a sunlit shape (the first of
        // `HeadlightSheets`' views), without one, with a new one, and narrowed to a bright spot.
        var hollow = try SceneModel.builtInPreset("Sierpinski Octahedron")
        hollow.camera.distance *= 0.25
        hollow.camera.fieldOfView = 60
        var filled = hollow
        filled.lighting.lights = [Light.headlight]
        var spot = filled
        spot.lighting.lights[0].beamWidth = 45
        spot.lighting.lights[0].brightness = 1
        scenes.append(("feature-lights-hollow", hollow))
        scenes.append(("feature-lights-hollow-headlight", filled))
        scenes.append(("feature-lights-hollow-spot", spot))
        // Carried ahead of the camera, as a lantern: its shadows show, softened by its size.
        var lantern = filled
        lantern.lighting.lights[0].distanceAhead = 0.3
        lantern.lighting.lights[0].falloff = 0.5
        scenes.append(("feature-lights-hollow-ahead", lantern))
        // Free-standing local lights (step 65b): close warm studio wrap on the default specimen,
        // and a warm local bulb parked inside a scooped Sphere Cutout hollow glowing outward.
        var localWrap = SceneModel()
        localWrap.lighting.sunBrightness = 0.25
        localWrap.lighting.skyBrightness = 0.12
        localWrap.lighting.lights = [Light(kind: .local, azimuth: 40, elevation: 22, brightness: 4.0,
                                           colour: [1.0, 0.72, 0.42], followsCamera: true, falloff: 1.0,
                                           localDistance: 2.4, localRadius: 0.3)]
        scenes.append(("feature-lights-local-wrap", localWrap))
        var localCavity = SceneModel()
        localCavity.fractal.cutout = Cutout(kind: .sphere, center: [0, 0, 0], radius: 1.05)
        localCavity.lighting.sunBrightness = 0.3
        localCavity.lighting.skyBrightness = 0.1
        localCavity.lighting.lights = [Light(kind: .local, azimuth: 0, elevation: 0, brightness: 1.4,
                                             colour: [1.0, 0.52, 0.14], followsCamera: true, falloff: 1.0,
                                             localDistance: 0.25, localRadius: 0.15)]
        scenes.append(("feature-lights-local-cavity", localCavity))
        // The same bulb as the wrap picture's, further out and narrowed to a beam (step 81-1),
        // aimed at the shape's middle, where a light's aim starts.
        var localSpot = localWrap
        localSpot.lighting.lights[0].localDistance = 4
        localSpot.lighting.lights[0].localRadius = 0.1
        localSpot.lighting.lights[0].brightness = 6
        localSpot.lighting.lights[0].beamWidth = 28
        localSpot.lighting.lights[0].beamEdge = 0.5
        scenes.append(("feature-lights-local-spot", localSpot))
        // Sky: the Warm colors (Cool is the default, the picture above).
        var warm = SceneModel()
        warm.lighting.colours = .warm
        scenes.append(("feature-sky-warm", warm))
        // The sky's Below colour (step 85), seen from under the shape so its underside shows,
        // against a plain separate backdrop so only the light on the shape changes.
        var fromBelow = SceneModel()
        fromBelow.camera.pitch = -20
        fromBelow.lighting.separateBackground = true
        fromBelow.lighting.backgroundBrightness = 1
        fromBelow.lighting.backgroundHorizon = [0.08, 0.08, 0.08]
        fromBelow.lighting.backgroundZenith = [0.08, 0.08, 0.08]
        var shadedBelow = fromBelow
        shadedBelow.lighting.skyBelowAmount = 1
        scenes.append(("feature-sky-below-off", fromBelow))
        scenes.append(("feature-sky-below-on", shadedBelow))
        // A radial backdrop (step 85): a warm grey pool on near black.
        var pool = SceneModel()
        pool.lighting.separateBackground = true
        pool.lighting.backgroundBrightness = 1
        pool.lighting.backgroundHorizon = [0.01, 0.01, 0.012]
        pool.lighting.backgroundZenith = [0.3, 0.29, 0.27]
        pool.lighting.backgroundRadial = 1
        scenes.append(("feature-backdrop-pool", pool))
        // Ground: shown at the shape's lowest point, measured as Show ground does.
        var ground = SceneModel()
        ground.ground.isShown = true
        ground.ground.height = try #require(await Self.renderer.lowestPoint(scene: ground))
        var disc = ground
        disc.ground.shape = .disc
        scenes.append(("feature-ground-endless", ground))
        scenes.append(("feature-ground-disc", disc))
        // Edge fade (step 86): the same disc with its outer half fading out.
        var softDisc = disc
        softDisc.ground.edgeFade = 0.5
        scenes.append(("feature-ground-edge-fade", softDisc))
        // The ground's shine (step 30b), from lower down so the reflection shows: a mirror
        // (a light metal, polished), the same brushed, and dark and polished like still water.
        var mirror = ground
        mirror.camera.pitch = 12
        mirror.ground.colour = SIMD3(repeating: 0.8)
        mirror.ground.roughness = 0
        mirror.ground.metal = 1
        var brushed = mirror
        brushed.ground.roughness = 0.3
        var water = mirror
        water.ground.colour = [0.02, 0.04, 0.05]
        water.ground.metal = 0
        scenes.append(("feature-ground-mirror", mirror))
        scenes.append(("feature-ground-brushed", brushed))
        scenes.append(("feature-ground-water", water))
        // Ripples (step 30c) on that dark polished ground: the three patterns at Ripples 0.1.
        for pattern in Ground.RipplePattern.allCases {
            var rippled = water
            rippled.ground.ripples = 0.1
            rippled.ground.ripplePattern = pattern
            scenes.append(("feature-ground-ripples-\(pattern.rawValue)", rippled))
        }
        // Fog: the ground seen from a level camera further out (step 25a's try), without and with fog.
        var horizon = ground
        horizon.camera.pitch = 8
        horizon.camera.distance = 14
        var fog = horizon
        fog.lighting.fog.isShown = true
        scenes.append(("feature-fog-off", horizon))
        scenes.append(("feature-fog-on", fog))
        // Fog's Start (step 87): the default scene on its ground in thick fog (Distance 2.8,
        // half the camera's distance), beginning at the lens and at the orbit target.
        var thick = ground
        thick.lighting.fog.isShown = true
        thick.lighting.fog.distance = 2.8
        var started = thick
        started.lighting.fog.start = 1
        scenes.append(("feature-fog-start-off", thick))
        scenes.append(("feature-fog-start-on", started))
        // Fog's Tint (step 87): on a separate black backdrop, fog that begins just in front of
        // the shape (Distance 1.7, Start 0.75) fades its far side to black, or to a warm tint.
        var onBlack = SceneModel()
        onBlack.lighting.separateBackground = true
        onBlack.lighting.backgroundBrightness = 0
        onBlack.lighting.fog.isShown = true
        onBlack.lighting.fog.distance = 1.7
        onBlack.lighting.fog.start = 0.75
        var tinted = onBlack
        tinted.lighting.fog.tintAmount = 1
        tinted.lighting.fog.tint = [1, 0.7, 0.4]
        tinted.lighting.fog.tintBrightness = 0.5
        scenes.append(("feature-fog-tint-off", onBlack))
        scenes.append(("feature-fog-tint-on", tinted))
        // Scale with camera (step 88): a fog set up on the whole shape (Distance 30, the camera
        // 5.6 away), then the camera moved in to 0.3 from a point on the shape's near side.
        // In world units the haze is gone; switched on before the move in, it is as it was.
        var hazy = SceneModel()
        hazy.lighting.fog.isShown = true
        hazy.lighting.fog.distance = 30
        var scaledHaze = hazy
        scaledHaze.lighting.fog = hazy.lighting.fog.scalingWithCamera(true, cameraDistance: hazy.camera.distance)
        for (name, scene) in [("feature-fog-scale-off", hazy), ("feature-fog-scale-on", scaledHaze)] {
            var close = scene
            close.camera.target = [-1.08481, 0.59701, -0.78816]
            close.camera.distance = 0.3
            scenes.append((name, close))
        }
        // Halo: the foggy view above with a low sun ahead and to one side, following the camera
        // (like step 25a's on-screen try), with the default halo and a strong, wide one. In the
        // default view the sun is off to the side (about 70° from where the camera looks), out of
        // the picture, so its halo doesn't show.
        var sunAhead = fog
        sunAhead.lighting.sunFollowsCamera = true
        sunAhead.lighting.sunAzimuth = 160
        sunAhead.lighting.sunElevation = 6
        var bigHalo = sunAhead
        bigHalo.lighting.haloStrength = 6
        bigHalo.lighting.haloSize = 35
        scenes.append(("feature-sky-halo-default", sunAhead))
        scenes.append(("feature-sky-halo-big", bigHalo))
        return scenes
    }
}
