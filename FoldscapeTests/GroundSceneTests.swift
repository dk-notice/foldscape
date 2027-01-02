import Foundation
import Metal
import Testing
import simd
@testable import Foldscape

/// Step 24b: the ground as a scene part (`Ground`): saved, clamped, blended, undone, placed at
/// the shape's lowest point, seen by the surface probe and the debug views but not by Frame
/// Shape, and still passing the furnace test. The renderer's own ground maths is `GroundTests`.
@Suite(.tags(.model))
nonisolated struct GroundModelTests {
    static let shown = Ground(isShown: true, height: -1.5, colour: [0.6, 0.4, 0.2], shape: .disc, radius: 4)

    @Test func roundTripKeepsEveryValue() throws {
        var scene = SceneModel()
        scene.ground = Ground(isShown: true, height: -1.5, colour: [0.6, 0.4, 0.2], roughness: 0.2, metal: 0.7,
                              shape: .disc, radius: 4, amount: 0.3, ripples: 0.15, rippleSize: 1.5, ripplePattern: .rings)
        let data = try SceneFile.data(for: scene)
        #expect(try SceneFile.scene(from: data).ground == scene.ground)
    }

    /// A file from before step 24b has no ground: it opens with the ground off.
    @Test func olderFilesHaveNoGround() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "fractal": { "scale": 2 } } }"#
        #expect(try SceneFile.scene(from: Data(json.utf8)).ground == Ground())
        #expect(Ground().isShown == false)
    }

    @Test func badValuesAreClampedOnLoad() throws {
        let json = #"""
        { "format": "foldscape-scene", "version": 1, "scene": {
            "ground": { "isShown": true, "height": 99, "colour": [2, -1, 0.5], "radius": 0, "amount": 3,
                        "roughness": -1, "metal": 4, "ripples": 7, "rippleSize": 0 } } }
        """#
        let ground = try SceneFile.scene(from: Data(json.utf8)).ground
        #expect(ground.height == Ground.heightRange.upperBound)
        #expect(ground.colour == [1, 0, 0.5])
        #expect(ground.radius == Ground.radiusRange.lowerBound)
        #expect(ground.amount == 1)
        #expect(ground.roughness == 0 && ground.metal == 1)
        #expect(ground.ripples == Ground.ripplesRange.upperBound && ground.rippleSize == Ground.rippleSizeRange.lowerBound)
    }

    /// Edge fade (step 86): saved, a hard edge (0) in a file from before it, clamped to 0…1,
    /// and blended straight.
    @Test func edgeFadeIsSavedClampedAndBlended() throws {
        var scene = SceneModel()
        scene.ground = Ground(isShown: true, shape: .disc, edgeFade: 0.4)
        #expect(try SceneFile.scene(from: try SceneFile.data(for: scene)).ground.edgeFade == 0.4)
        let older = #"{ "format": "foldscape-scene", "version": 1, "scene": { "ground": { "isShown": true, "shape": "disc" } } }"#
        #expect(try SceneFile.scene(from: Data(older.utf8)).ground.edgeFade == 0)
        let bad = #"{ "format": "foldscape-scene", "version": 1, "scene": { "ground": { "edgeFade": 7 } } }"#
        #expect(try SceneFile.scene(from: Data(bad.utf8)).ground.edgeFade == 1)
        var soft = Self.shown
        soft.edgeFade = 0.8
        #expect(abs(Ground.blend(Self.shown, soft, 0.25).edgeFade - 0.2) < 1e-12)
    }

    /// A file from before step 30b has a ground with no shine: it stays matte.
    @Test func anOlderGroundIsMatte() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "ground": { "isShown": true } } }"#
        let ground = try SceneFile.scene(from: Data(json.utf8)).ground
        #expect(ground.isShown && ground.roughness == 1 && ground.metal == 0)
        // …and, from before step 30c, no ripples: flat.
        #expect(ground.ripples == 0)
    }

    @Test func twoGroundsBlendStraight() {
        let a = Ground(isShown: true, height: -2, colour: [0, 0, 0], shape: .endless, radius: 2)
        let b = Ground(isShown: true, height: 0, colour: [1, 1, 1], shape: .disc, radius: 6)
        let quarter = Ground.blend(a, b, 0.25)
        #expect(quarter.height == -1.5 && quarter.colour == [0.25, 0.25, 0.25] && quarter.radius == 3)
        #expect(quarter.shape == .endless && Ground.blend(a, b, 0.75).shape == .disc)
        #expect(quarter.amount == 1)
        var polished = b
        polished.roughness = 0
        polished.metal = 1
        let shine = Ground.blend(a, polished, 0.25)
        #expect(shine.roughness == 0.75 && shine.metal == 0.25)
    }

    /// Ripples (step 30c): how steep blends straight, so a flat end's ripples die away; the size
    /// on a log scale (0.1 to 1.6 passes 0.4 halfway); the pattern switches at halfway.
    /// A flat end's size and pattern show nowhere: the blend keeps the rippled end's from the
    /// start, so its ripples grow in place and no other pattern shows on the way.
    @Test func ripplesBlend() {
        var a = Self.shown, b = Self.shown
        a.ripples = 0.1
        a.rippleSize = 0.1
        a.ripplePattern = .waves
        b.ripples = 0.3
        b.rippleSize = 1.6
        b.ripplePattern = .rings
        let quarter = Ground.blend(a, b, 0.25), half = Ground.blend(a, b, 0.5)
        #expect(abs(quarter.ripples - 0.15) < 1e-12 && quarter.ripplePattern == .waves)
        #expect(abs(half.rippleSize - 0.4) < 1e-12)
        #expect(Ground.blend(a, b, 0.75).ripplePattern == .rings)

        a.ripples = 0
        for (from, to, t) in [(a, b, 0.25), (b, a, 0.75)] {
            let mix = Ground.blend(from, to, t)
            #expect(abs(mix.ripples - 0.075) < 1e-12 && mix.rippleSize == 1.6 && mix.ripplePattern == .rings)
        }
    }

    /// A ground on one end only dissolves in: its own settings, `amount` the share of the way.
    @Test func aGroundOnOneEndDissolves() {
        let hidden = Ground()
        #expect(Ground.blend(Self.shown, hidden, 0.25) == { var g = Self.shown; g.amount = 0.75; return g }())
        #expect(Ground.blend(hidden, Self.shown, 0.25) == { var g = Self.shown; g.amount = 0.25; return g }())
        #expect(Ground.blend(hidden, hidden, 0.5) == hidden)
    }

    /// The mixer and the timeline both carry it.
    @Test func mixerAndTimelineBlendIt() {
        var a = SceneModel(), b = SceneModel()
        b.ground = Self.shown
        #expect(SceneModel.blend(a, b, 0.4).ground.amount == 0.4)
        let mixer = Mixer(b: Mixer.Channel(name: "B", from: b), amount: 0.4)
        #expect(mixer.applied(to: a).ground.amount == 0.4)
        a.ground = Self.shown
        #expect(mixer.applied(to: a).ground == Self.shown)
    }

    /// The GPU's copy: off when hidden or fully dissolved; a disc under the fractal's middle.
    @Test func uniforms() {
        var placement = Placement()
        placement.position = [1, 2, -3]
        let uniforms = GroundUniforms(Self.shown, placement: placement)
        #expect(uniforms.mode == .matte && uniforms.radius == 4 && uniforms.centre == [1, -3])
        var endless = Self.shown
        endless.shape = .endless
        #expect(GroundUniforms(endless, placement: placement).radius == 0)
        var gone = Self.shown
        gone.amount = 0
        #expect(GroundUniforms(gone, placement: placement).mode == .off)
        #expect(GroundUniforms(Ground(), placement: placement).mode == .off)
        // Any shine at all is the shiny mode; without one the matte lines run (step 30b).
        var satin = Self.shown, metal = Self.shown
        satin.roughness = 0.5
        metal.metal = 0.25
        let satinUniforms = GroundUniforms(satin, placement: placement)
        #expect(satinUniforms.mode == .shiny && satinUniforms.roughness == 0.5 && satinUniforms.metal == 0)
        // Ripples (step 30c) leave the mode alone: a matte ground can have them.
        var rippled = Self.shown
        rippled.ripples = 0.1
        rippled.rippleSize = 0.7
        rippled.ripplePattern = .rings
        let rippledUniforms = GroundUniforms(rippled, placement: placement)
        #expect(rippledUniforms.mode == .matte && rippledUniforms.ripples == 0.1 && rippledUniforms.rippleSize == 0.7)
        #expect(rippledUniforms.ripplePattern == .rings && uniforms.ripples == 0)
        // The shader divides by the size: a scene that was never clamped can't hand it 0.
        rippled.rippleSize = 0
        #expect(GroundUniforms(rippled, placement: placement).rippleSize == Float(Ground.rippleSizeRange.lowerBound))
        #expect(GroundUniforms(metal, placement: placement).mode == .shiny)
        var nearlyMatte = Self.shown
        nearlyMatte.roughness = 1 - 1e-12  // 1 as a Float
        #expect(GroundUniforms(nearlyMatte, placement: placement).mode == .matte)
    }
}

/// Show Ground, Touch Shape and editing the ground through `AppState`: one undo step each.
@Suite(.tags(.model))
@MainActor
struct GroundUndoTests {
    let state = AppState.forTests()
    let undoManager = UndoManager.groupedByHand()

    init() {
        state.undoManager = undoManager
    }

    private func settle() async {
        await waitByYielding { !state.isMeasuringGround }
    }

    /// Switching it on measures the shape and puts the ground there, as one step.
    @Test func showGroundTouchesTheShapeInOneStep() async {
        state.measureLowestPoint = { _ in -1.25 }
        state.setGroundShown(true)
        await settle()
        #expect(state.scene.ground.isShown && state.scene.ground.height == -1.25)
        undoManager.undo()
        #expect(state.scene.ground == Ground())
    }

    /// Touch Shape moves only the height; with no shape in sight the height stays.
    @Test func touchShape() async {
        state.measureLowestPoint = { _ in -1 }
        state.setGroundShown(true)
        await settle()
        state.set(\.ground.colour, to: [0.5, 0.5, 0.5], actionName: "Change Ground Color")
        state.measureLowestPoint = { _ in 0.75 }
        state.touchShape()
        await settle()
        #expect(state.scene.ground.height == 0.75 && state.scene.ground.colour == [0.5, 0.5, 0.5])
        state.measureLowestPoint = { _ in nil }
        state.touchShape()
        await settle()
        #expect(state.scene.ground.height == 0.75)
        undoManager.undo()
        #expect(state.scene.ground.height == -1)
    }

    /// Showing again after Keep Mix left it half dissolved brings it back whole.
    @Test func showingAgainMakesItWhole() async {
        state.set(\.ground, to: Ground(isShown: false, amount: 0.4), actionName: "Keep Mix")
        state.setGroundShown(true)
        await settle()
        #expect(state.scene.ground.amount == 1 && state.scene.ground.isShown)
        state.setGroundShown(false)
        #expect(state.scene.ground.isShown == false)
        undoManager.undo()
        #expect(state.scene.ground.isShown)
    }

    /// Switching files, scrubbing the timeline or undoing cancels a queued ground probe so its
    /// late result never applies onto a different scene or key.
    @Test func queuedGroundProbeIsCancelledOnFileSwitchAndScrub() async {
        var resume: CheckedContinuation<Double?, Never>?
        state.measureLowestPoint = { _ in
            await withCheckedContinuation { resume = $0 }
        }
        state.setGroundShown(true)
        await waitByYielding { resume != nil }
        // Switch files while the probe is in flight.
        var other = SceneModelTests.edited
        other.ground = Ground()
        state.load(other, from: URL(filePath: "/nowhere/Other.foldscape"),
                   actionName: "Open Scene", countsAsSaved: true)
        resume?.resume(returning: -2.5)
        await settle()
        #expect(state.scene.ground.isShown == false)
    }

    /// A photo being read for a palette is dropped the same way: its colors belong to the
    /// scene and the moment it was chosen for, so another file, another moment on the timeline
    /// or an undo leaves it out, and so does choosing a second photo. Left alone, it is applied.
    @Test func aPhotoReadForAPaletteIsDroppedWhenTheSceneOrTheMomentChanges() {
        let undisturbed = state.beginPhotoPaletteRead()
        #expect(state.isCurrentPhotoPaletteRead(undisturbed))

        let beforeSecondPhoto = state.beginPhotoPaletteRead()
        let secondPhoto = state.beginPhotoPaletteRead()
        #expect(!state.isCurrentPhotoPaletteRead(beforeSecondPhoto) && state.isCurrentPhotoPaletteRead(secondPhoto))

        let beforeOpening = state.beginPhotoPaletteRead()
        state.load(SceneModelTests.edited, timeline: VideoRenderTests.timeline,
                   from: URL(filePath: "/nowhere/Other.foldscape"), actionName: "Open Scene", countsAsSaved: true)
        #expect(!state.isCurrentPhotoPaletteRead(beforeOpening))

        let beforeScrubbing = state.beginPhotoPaletteRead()
        state.currentTime = state.timeline.length / 2
        #expect(!state.isCurrentPhotoPaletteRead(beforeScrubbing))

        state.setScale(1.7, asOneEventIn: undoManager)
        let beforeUndo = state.beginPhotoPaletteRead()
        undoManager.undo()
        #expect(!state.isCurrentPhotoPaletteRead(beforeUndo))

        // Chosen while the clip plays, it stops the clip first, as an edit does: the colors are
        // for the moment shown then, and stopping later would count as leaving it.
        state.currentTime = 0
        state.play()
        #expect(state.isPlaying)
        let whilePlaying = state.beginPhotoPaletteRead()
        #expect(!state.isPlaying && state.isCurrentPhotoPaletteRead(whilePlaying))
    }
}

/// The ground on the GPU through the scene: probes, debug views, the furnace, the dissolve.
@Suite(.tags(.gpu))
@MainActor
struct GroundRenderTests {
    static let renderer = ReferenceImageTests.renderer

    /// The bare box (half-side 1), lifted by 0.5 and doubled in size: its lowest point is at
    /// 0.5 − 2 = −1.5.
    @Test func lowestPointOfAPlacedBox() async throws {
        var scene = SceneModel(fractal: FurnaceTests.box)
        scene.placement = Placement(position: [0.3, 0.5, -0.2], rotation: .zero, size: 2)
        let lowest = try #require(await Self.renderer.lowestPoint(scene: scene))
        #expect(abs(lowest - -1.5) < 0.003, "lowest \(lowest)")
        // A ground already there doesn't change the answer.
        scene.ground = Ground(isShown: true, height: 0)
        #expect(await Self.renderer.lowestPoint(scene: scene) == lowest)
    }

    /// Turned 20° about z, the box stands on an edge at −(cos 20° + sin 20°): its bottom faces slope
    /// away, so the lowest spot must be found, not just any point of the bottom.
    @Test func lowestPointOfATiltedBox() async throws {
        var scene = SceneModel(fractal: FurnaceTests.box)
        scene.placement = Placement(position: .zero, rotation: [0, 0, 20], size: 1)
        let lowest = try #require(await Self.renderer.lowestPoint(scene: scene))
        let expected = -(cos(20 * Double.pi / 180) + sin(20 * Double.pi / 180))
        #expect(abs(lowest - expected) < 0.003, "lowest \(lowest), expected \(expected)")
    }

    /// The box over a ground at y = −2, seen from above.
    static func boxOverGround() -> SceneModel {
        var scene = GroundTests.skyLitScene()
        scene.ground = GroundTests.ground()
        return scene
    }

    /// Pointing at the ground finds the ground; Frame Shape ignores it.
    @Test func surfaceProbeSeesTheGroundButFrameShapeDoesNot() async throws {
        let scene = Self.boxOverGround()
        let size = SIMD2(GroundTests.width, GroundTests.height)
        let pixel = GroundTests.pixel(of: GroundTests.onGround(-6, 3), camera: scene.camera)
        let x = (Double(pixel % size.x) + 0.5) / Double(size.x), y = (Double(pixel / size.x) + 0.5) / Double(size.y)
        await Self.renderer.ensurePipeline(for: scene.fractal)  // the probe never compiles one
        let point = try #require(await withCheckedContinuation { continuation in
            Self.renderer.probeSurface(scene: scene, imageX: x, y: y, pixelSize: size) { continuation.resume(returning: $0) }
        })
        #expect(abs(point.y - Double(GroundTests.groundHeight)) < 1e-3, "probed \(point)")

        var without = scene
        without.ground = Ground()
        let framed = await Self.renderer.frameShape(scene: scene, aspect: 1.5)
        let framedWithout = await Self.renderer.frameShape(scene: without, aspect: 1.5)
        #expect(framed != nil && framed == framedWithout)
    }

    /// Normals: the ground faces straight up (green). Depth: not the background.
    @Test func debugViewsShowTheGround() {
        let scene = Self.boxOverGround()
        let pixel = GroundTests.pixel(of: GroundTests.onGround(-6, 3), camera: scene.camera)
        func colour(_ view: DebugView, _ scene: SceneModel) -> SIMD3<Float> {
            let texture = Self.renderer.renderAccumulation(width: GroundTests.width, height: GroundTests.height,
                                                           samples: 1, scene: scene, debugView: view)
            let values = texture.rgbaFloats()
            return SIMD3(values[4 * pixel], values[4 * pixel + 1], values[4 * pixel + 2])
        }
        let normal = colour(.normals, scene)
        #expect(abs(normal.y - 1) < 1e-3 && abs(normal.x - normal.z) < 1e-4 && normal.x < 0.3, "\(normal)")
        var without = scene
        without.ground = Ground()
        #expect(colour(.depth, scene) != colour(.depth, without))
    }

    /// A white box on a white ground under a white sky nearly disappears. The ground and the box's
    /// sides make a corner where a few paths bounce back and forth until the 8-bounce limit and are
    /// lost, as in the fractal's crevices: measured, about 10 pixels of 19 200 lose one sample of 16
    /// (also with the ground 2 below the box; none with it 40 below). None may come out brighter.
    @Test func furnaceWithAWhiteGround() throws {
        var scene = FurnaceTests.furnace(FurnaceTests.box)
        scene.ground = Ground(isShown: true, height: -1, colour: [1, 1, 1])
        let values = FurnaceTests.averages(scene)
        let mean = values.reduce(0, +) / Float(values.count)
        try FurnaceTests.expectNoLightCreated(values)
        #expect(mean >= 0.999, "light lost: mean \(mean), darkest pixel \(values.min() ?? .nan)")
        #expect(values.filter { $0 < 0.999 }.count <= values.count / 1000)
    }

    /// Far below the box nothing traps paths, so a white ground disappears exactly: the ground's
    /// own shading loses and creates no light.
    @Test func furnaceWithAFarWhiteGroundIsExact() throws {
        var scene = FurnaceTests.furnace(FurnaceTests.box)
        scene.ground = Ground(isShown: true, height: -19, colour: [1, 1, 1])
        let values = FurnaceTests.averages(scene)
        try FurnaceTests.expectDisappears(values)
    }

    /// The same with a shine on the ground, from a rough metal to a mirror: a white
    /// ground far below still disappears exactly (the ground's shine creates and loses no light),
    /// and close under the box no pixel comes out brighter than the sky.
    @Test(arguments: [(1.0, 1.0), (0.6, 0.0), (0.5, 0.5), (0.2, 1.0), (0.0, 1.0), (0.0, 0.0)])
    func furnaceWithAShinyWhiteGround(roughness: Double, metal: Double) throws {
        var scene = FurnaceTests.furnace(FurnaceTests.box)
        scene.ground = Ground(isShown: true, height: -19, colour: [1, 1, 1], roughness: roughness, metal: metal)
        try FurnaceTests.expectDisappears(FurnaceTests.averages(scene))
        scene.ground.height = -1
        let values = FurnaceTests.averages(scene)
        try FurnaceTests.expectNoLightCreated(values)
        let mean = values.reduce(0, +) / Float(values.count)
        #expect(mean >= 0.995, "light lost: mean \(mean)")
    }

    /// Half dissolved, a far ground point under a white sky (0.5 when whole, 1 when gone) averages
    /// about 0.75, and the picture still repeats exactly.
    @Test func halfDissolvedGround() {
        var scene = Self.boxOverGround()
        scene.ground.amount = 0.5
        let values = GroundTests.averages(scene, ground: scene.ground, samples: 128)
        let far = values[GroundTests.pixel(of: GroundTests.onGround(-6, 3), camera: scene.camera)]
        #expect(abs(far - 0.75) < 0.08, "far ground \(far)")
        #expect(values == GroundTests.averages(scene, ground: scene.ground, samples: 128))
    }

    // MARK: Ripples (step 30c)

    /// The Normals view shows the ripples: near the camera the ground no longer faces straight
    /// up everywhere, and its tilts average out (waves lean both ways). Ripples far too small
    /// for a pixel are faded away: the ground faces straight up again.
    @Test(arguments: Ground.RipplePattern.allCases)
    func theNormalsViewShowsRipples(pattern: Ground.RipplePattern) {
        var scene = Self.boxOverGround()
        scene.ground.ripples = 0.2
        scene.ground.rippleSize = 1
        scene.ground.ripplePattern = pattern
        // The Normals view stores each axis as a screen value: up is 1 in green, and level is
        // sRGB 0.5 (0.214 linear) in red and blue.
        let level: Float = 0.214
        func tilts(_ scene: SceneModel) -> (most: Float, mean: Float) {
            let values = Self.renderer.renderAccumulation(width: GroundTests.width, height: GroundTests.height,
                                                           samples: 1, scene: scene, debugView: .normals).rgbaFloats()
            var most: Float = 0, sum: Float = 0, count: Float = 0
            // The bottom rows of the picture: ground, clear of the box.
            for pixel in (GroundTests.width * (GroundTests.height - 10))..<(GroundTests.width * GroundTests.height) {
                let tilt = values[4 * pixel] - level
                most = max(most, abs(tilt))
                sum += tilt
                count += 1
            }
            return (most, sum / count)
        }
        let rippled = tilts(scene)
        #expect(rippled.most > 0.05, "no tilt: \(rippled)")
        #expect(abs(rippled.mean) < 0.03, "the tilts lean one way: \(rippled)")
        scene.ground.rippleSize = Ground.rippleSizeRange.lowerBound
        let tiny = tilts(scene)
        #expect(tiny.most < 0.002, "ripples smaller than a pixel still show: \(tiny)")
    }

    /// A white ground with ripples, far below the box under a white sky, still disappears
    /// exactly, matte, satin or a mirror: tilting the way it faces, and turning a ray that
    /// leaves downwards back up, creates and loses no light. Close under the box no pixel
    /// comes out brighter than the sky.
    @Test(arguments: Ground.RipplePattern.allCases, [(1.0, 0.0), (0.4, 0.5), (0.0, 1.0)])
    func furnaceWithARippledWhiteGround(pattern: Ground.RipplePattern, shine: (roughness: Double, metal: Double)) throws {
        var scene = FurnaceTests.furnace(FurnaceTests.box)
        scene.ground = Ground(isShown: true, height: -19, colour: [1, 1, 1], roughness: shine.roughness, metal: shine.metal,
                              ripples: 0.3, rippleSize: 0.5, ripplePattern: pattern)
        try FurnaceTests.expectDisappears(FurnaceTests.averages(scene))
        scene.ground.height = -1
        let values = FurnaceTests.averages(scene)
        try FurnaceTests.expectNoLightCreated(values)
        let mean = values.reduce(0, +) / Float(values.count)
        #expect(mean >= 0.995, "light lost: mean \(mean)")
    }
}
