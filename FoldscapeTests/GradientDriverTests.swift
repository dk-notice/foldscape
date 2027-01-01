import AppKit
import Metal
import simd
import Testing
@testable import Foldscape

/// The gradient ramp's histogram, eyedropper and band highlight (step 70b-2) all rest on one
/// claim: a driver value, put through the material's mapping, lands on the ramp where the
/// picture's color at that pixel comes from. These hold the pieces of that claim on the CPU.
@Suite(.tags(.model))
nonisolated struct GradientDriverModelTests {
    /// A ramp that is nothing like the default: moved stops, biased midpoints.
    static func unevenMaterial(curve: Material.GradientCurve, clamp: Bool) -> Material {
        var material = Material()
        material.gradientCount = 4
        material.gradientPositions[0] = 0.1
        material.gradientPositions[1] = 0.15
        material.gradientPositions[2] = 0.6
        material.gradientPositions[3] = 0.9
        material.gradientMidpoints[1] = 0.2
        material.gradientMidpoints[3] = 0.8
        material.gradientCurve = curve
        material.setGradientClamp(clamp)
        return material.clamped()
    }

    @Test func aDriverValueLandsOnTheRampAsTheMappingSays() {
        var wrap = Material()
        wrap.gradientRepeat = 2
        wrap.gradientOffset = 0.25
        let wrapped = GradientRamp.barPosition(ofDriver: 0.7, material: wrap)
        #expect(abs(wrapped.u - 0.65) < 1e-9)  // 0.7 × 2 + 0.25 = 1.65, once around the loop
        #expect(wrapped.side == 0)

        var clamp = Material()
        clamp.setGradientClamp(true)
        clamp.gradientMin = 1
        clamp.gradientMax = 3
        #expect(abs(GradientRamp.barPosition(ofDriver: 1.5, material: clamp).u - 0.25) < 1e-9)
        #expect(GradientRamp.barPosition(ofDriver: 0.5, material: clamp) == (0, -1))
        #expect(GradientRamp.barPosition(ofDriver: 3.5, material: clamp) == (1, 1))
    }

    /// The band highlight shows each stop's share of the color. Shares that didn't add up to
    /// the whole color would light a band too wide or leave a gap between two neighbors.
    @Test(arguments: Material.GradientCurve.allCases, [false, true])
    func theStopsWeightsShareTheWholeColor(curve: Material.GradientCurve, clamp: Bool) {
        let material = Self.unevenMaterial(curve: curve, clamp: clamp)
        let ramp = GradientRamp(material)
        for step in 0...200 {
            let u = Double(step) / 200
            let sum = (0..<material.gradientCount).reduce(0) { $0 + ramp.weight(ofStop: $1, at: u) }
            #expect(abs(sum - 1) < 1e-9, "\(curve), clamp \(clamp): the weights at \(u) add up to \(sum)")
        }
        for stop in 0..<material.gradientCount {
            #expect(ramp.weight(ofStop: stop, at: material.gradientPositions[stop]) == 1)
        }
    }

    @Test func aHighlightsTableIsFullAtItsStopAndEmptyAtTheOthers() throws {
        let material = Self.unevenMaterial(curve: .smooth, clamp: true)
        let highlight = try #require(BandHighlight(material: material, stop: 2))
        func weight(at u: Double) -> UInt8 { highlight.weights[Int(u * Double(BandHighlight.tableSize))] }
        #expect(weight(at: 0.6) >= 250)
        #expect(weight(at: 0.15) == 0)
        #expect(weight(at: 0.9) == 0)
        #expect(weight(at: 0.75) > 0 && weight(at: 0.75) < 255)
        #expect(highlight.isClamped)
        #expect(BandHighlight(material: material, stop: 4) == nil)
    }

    @Test func theHistogramCountsEachValueWhereItLandsAndClampedOnesApart() {
        var material = Material()
        material.setGradientClamp(true)
        material.gradientMin = 0
        material.gradientMax = 1
        // (driver, share): two whole pixels near the ramp's middle, half a pixel at a quarter,
        // one below Min, two above Max, and one the gradient doesn't color at all.
        let samples: [SIMD2<Float>] = [[0.5, 1], [0.5, 1], [0.25, 0.5], [-0.2, 1], [1.5, 1], [1.5, 1], [0.5, 0]]
        let histogram = DriverHistogram(samples: samples, material: material)
        #expect(histogram.bins[DriverHistogram.binCount / 2] == 2)
        #expect(histogram.bins[DriverHistogram.binCount / 4] == 0.5)
        #expect(histogram.below == 1)
        #expect(histogram.above == 2)
        #expect(histogram.total == 5.5)
        let heights = histogram.heights
        #expect(heights.bins.max() == 1)
        #expect(heights.bins[DriverHistogram.binCount / 4] == 0.5)  // √(0.5 ÷ 2): a small share still shows

        // Wrap has no outside: the same values all land on the loop.
        material.setGradientClamp(false)
        let wrapped = DriverHistogram(samples: samples, material: material)
        #expect(wrapped.below == 0 && wrapped.above == 0)
        #expect(wrapped.total == 5.5)
    }
}

/// What a click with the gradient ramp's eyedropper does (`AppState+Eyedropper`), with the
/// picture's driver value handed in by the test instead of read from a render.
@Suite(.tags(.model))
@MainActor
struct EyedropperTests {
    let state: AppState
    let undoManager: UndoManager
    /// The driver value "under the pointer": nil is the sky.
    final class Pointer { var value: Double? }
    let pointer = Pointer()

    init() {
        (state, undoManager) = AppState.forTestsWithUndo()
        state.readDriverValue = { [pointer] _, _ in pointer.value }
        state.readMaskValue = { [pointer] _, _ in pointer.value }
    }

    @Test func aClickAddsAStopWhereTheSurfaceGetsItsColorAndKeepsThePicture() throws {
        let before = state.scene.material.clamped()
        let ramp = GradientRamp(before)
        pointer.value = 1.31  // Wrap, Repeat 1: 31 % along, between two of the default's stops
        #expect(try #require(state.rampPosition(atImageX: 0.5, y: 0.5)).isApproximately(0.31))

        var pick = AppState.EyedropperPick.nothing
        undoManager.asOneEvent { pick = state.pickGradientStop(atImageX: 0.5, y: 0.5, forcingNew: false) }
        let after = state.scene.material.clamped()
        guard case .added(let stop) = pick else {
            Issue.record("the click \(pick) instead of adding a stop")
            return
        }
        #expect(after.gradientCount == before.gradientCount + 1)
        #expect(after.gradientPositions[stop].isApproximately(0.31))
        #expect(state.viewport.highlightedStop == stop)
        // The new stop takes the color the ramp already had there.
        #expect(simd_distance(after.gradientColours[stop], ramp.colour(at: 0.31)) < 1e-6)

        #expect(undoManager.undoActionName == "Add Gradient Color")
        undoManager.undo()
        #expect(state.scene.material == before)
        #expect(!undoManager.canUndo)
    }

    @Test func aClickOnAStopFindsItAndShiftClickAddsAnyway() {
        let before = state.scene.material.clamped()
        pointer.value = before.gradientPositions[2] + 0.01
        #expect(state.pickGradientStop(atImageX: 0.5, y: 0.5, forcingNew: false) == .found(2))
        #expect(state.scene.material.clamped() == before)
        #expect(state.viewport.highlightedStop == 2)

        var pick = AppState.EyedropperPick.nothing
        undoManager.asOneEvent { pick = state.pickGradientStop(atImageX: 0.5, y: 0.5, forcingNew: true) }
        #expect(pick == .added(3))
        #expect(state.scene.material.clamped().gradientCount == before.gradientCount + 1)
    }

    /// A Wrap ramp is a loop: a value just short of its end is beside the stop at its start.
    @Test func aWrapRampsEndsAreNeighborsAndAClampRampsAreNot() {
        var material = Material()
        #expect(material.gradientPositions[0] == 0)
        #expect(AppState.stop(near: 0.995, in: material) == 0)
        material.setGradientClamp(true)
        material.gradientPositions[material.gradientCount - 1] = 0.5
        #expect(AppState.stop(near: 0.995, in: material) == nil)
    }

    /// A click while a clip plays stops it before the ramp is read: the value under the pointer
    /// is the playing picture's, and the ramp it is looked up on must be that picture's too.
    @Test func aClickWhilePlayingPausesBeforeReadingTheRamp() {
        undoManager.asOneEvent { state.addKey() }
        pointer.value = 1 + state.scene.material.clamped().gradientPositions[1]
        state.play()
        #expect(state.isPlaying)
        #expect(state.pickGradientStop(atImageX: 0.5, y: 0.5, forcingNew: false) == .found(1))
        #expect(state.isPlaying == false)
    }

    @Test func nothingIsAddedOverTheSkyOrToAFullRamp() {
        pointer.value = nil
        #expect(state.pickGradientStop(atImageX: 0.5, y: 0.5, forcingNew: false) == .nothing)
        #expect(state.viewport.highlightedStop == nil)

        undoManager.asOneEvent {
            state.change(\.material, actionName: "Fill") {
                $0.gradientCount = Material.gradientCountRange.upperBound
                $0.distributeGradientStopsEvenly()
            }
        }
        undoManager.removeAllActions()
        let full = state.scene.material
        pointer.value = 1.31
        #expect(state.pickGradientStop(atImageX: 0.5, y: 0.5, forcingNew: true) == .full)
        #expect(state.scene.material == full)
        #expect(!undoManager.canUndo)
    }

    /// The mouse in the picture, as `ViewportView` reads it: moving shows where the surface gets
    /// its color, a press and release in one place is the eyedropper's click, a drag still
    /// belongs to the camera, and Escape switches the eyedropper off.
    @Test func theMouseInThePictureShowsClicksAndStillDrags() async throws {
        let state = AppState.forTests()  // no hand-grouped undo: the click lands a main-queue turn later
        state.readDriverValue = { [pointer] _, _ in pointer.value }
        let view = ViewportView(state: state)
        view.frame = CGRect(x: 0, y: 0, width: 400, height: 300)
        func mouse(_ type: NSEvent.EventType, x: Double) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(with: type, location: CGPoint(x: x, y: 100), modifierFlags: [], timestamp: 0,
                                            windowNumber: 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        }
        func aMainQueueTurn() async {
            await withCheckedContinuation { turn in DispatchQueue.main.async { turn.resume() } }
        }
        let count = state.scene.material.clamped().gradientCount
        pointer.value = 1.31

        // Off: the pointer shows nothing and a click is no click of the eyedropper's.
        view.mouseMoved(with: try mouse(.mouseMoved, x: 100))
        #expect(state.viewport.probedRampPosition == nil)

        state.viewport.eyedropperIsOn = true
        view.eyedropperIsOn = true  // as `MetalViewport` mirrors it
        view.mouseMoved(with: try mouse(.mouseMoved, x: 100))
        #expect(try #require(state.viewport.probedRampPosition).isApproximately(0.31))

        // A drag moves the camera and adds nothing.
        let camera = state.shownScene.camera
        view.mouseDown(with: try mouse(.leftMouseDown, x: 100))
        view.mouseDragged(with: try mouse(.leftMouseDragged, x: 140))
        view.mouseDragged(with: try mouse(.leftMouseDragged, x: 180))
        view.mouseUp(with: try mouse(.leftMouseUp, x: 180))
        await aMainQueueTurn()
        #expect(state.shownScene.camera != camera)
        #expect(state.scene.material.clamped().gradientCount == count)

        // A press and release in one place (a hand's small tremor included) adds the stop.
        view.mouseDown(with: try mouse(.leftMouseDown, x: 100))
        view.mouseDragged(with: try mouse(.leftMouseDragged, x: 101))
        view.mouseUp(with: try mouse(.leftMouseUp, x: 101))
        await aMainQueueTurn()
        #expect(state.scene.material.clamped().gradientCount == count + 1)
        #expect(state.viewport.highlightedStop != nil)
        // The lit stop goes dark again as soon as the pointer moves on.
        view.mouseMoved(with: try mouse(.mouseMoved, x: 120))
        #expect(state.viewport.highlightedStop == nil)

        // Escape straight after a click, the pointer not moved: the stop it lit goes dark too.
        view.mouseDown(with: try mouse(.leftMouseDown, x: 120))
        view.mouseUp(with: try mouse(.leftMouseUp, x: 120))
        await aMainQueueTurn()
        #expect(state.viewport.highlightedStop != nil)

        let escape = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                   windowNumber: 0, context: nil, characters: "\u{1B}",
                                                   charactersIgnoringModifiers: "\u{1B}", isARepeat: false, keyCode: 53))
        view.keyDown(with: escape)
        #expect(!state.viewport.eyedropperIsOn)
        #expect(state.viewport.probedRampPosition == nil)
        #expect(state.viewport.highlightedStop == nil)
    }

    @Test func theControlChannelReadsAndClicksLikeTheMouse() async throws {
        #expect(try ControlCommand.parse("eyedropper pick 0.25 0.75 new").get()
                == .eyedropper(.pick(x: 0.25, y: 0.75, forcingNew: true)))
        #expect(try ControlCommand.parse("eyedropper highlight 3").get() == .eyedropper(.highlight(stop: 2)))
        for wrong in ["eyedropper", "eyedropper at 0.5", "eyedropper at 2 0.5", "eyedropper pick 0.5 0.5 old",
                      "eyedropper highlight 0", "eyedropper highlight 9", "eyedropper histogram now"] {
            #expect(throws: ControlError.self) { try ControlCommand.parse(wrong).get() }
        }

        pointer.value = nil
        #expect(await state.respondToControl("eyedropper at 0.5 0.5") == "ok none")
        pointer.value = 1.31
        #expect(await state.respondToControl("eyedropper at 0.5 0.5") == "ok value=1.3100 position=0.3100")
        #expect(await state.respondToControl("eyedropper highlight 2") == "ok highlight 2")
        #expect(state.viewport.highlightedStop == 1)
        #expect(await state.respondToControl("eyedropper highlight 8") == "error: the gradient has 5 colors")
        #expect(await state.respondToControl("eyedropper highlight off") == "ok highlight off")
        #expect(state.viewport.highlightedStop == nil)
        #expect(await state.respondToControl("eyedropper histogram") == "ok none")  // no picture in a test
    }

    /// The Material Mask's eyedropper (step 70e-2): a click centers the band on the value its
    /// pattern has there, as one undo step that keeps the band's width; off the fractal it
    /// changes nothing. The control channel's click is the same one.
    @Test func aClickCentersTheMasksBandOnTheValueThere() async throws {
        #expect(try ControlCommand.parse("eyedropper mask pick 0.25 0.75").get() == .eyedropper(.maskPick(x: 0.25, y: 0.75)))
        for wrong in ["eyedropper mask", "eyedropper mask at 0.5", "eyedropper mask pick 0.5 0.5 new",
                      "eyedropper mask highlight 2", "eyedropper mask histogram now"] {
            #expect(throws: ControlError.self) { try ControlCommand.parse(wrong).get() }
        }

        pointer.value = 0.8
        #expect(await state.respondToControl("eyedropper mask pick 0.5 0.5") == "error: the Material Mask is off")
        #expect(!state.centerMaskBand(atImageX: 0.5, y: 0.5))
        #expect(!undoManager.canUndo)

        undoManager.asOneEvent {
            state.set(\.material.mask, to: MaterialMask(source: .curvature, position: 0.3, width: 0.2, feather: 0),
                      actionName: "Set Mask")
        }
        undoManager.asOneEvent { #expect(state.centerMaskBand(atImageX: 0.5, y: 0.5)) }
        #expect(state.scene.material.mask.position == 0.8)
        #expect(state.scene.material.mask.width == 0.2)
        #expect(undoManager.undoActionName == "Change Mask Position")
        undoManager.undo()
        #expect(state.scene.material.mask.position == 0.3)

        #expect(await state.respondToControl("eyedropper mask at 0.5 0.5") == "ok value=0.8000 weight=0.0000")
        undoManager.beginUndoGrouping()  // the click's undo step, as the run loop would group it
        #expect(await state.respondToControl("eyedropper mask pick 0.5 0.5") == "ok position=0.8000")
        undoManager.endUndoGrouping()
        #expect(await state.respondToControl("eyedropper mask at 0.5 0.5") == "ok value=0.8000 weight=1.0000")
        pointer.value = nil  // the sky
        #expect(await state.respondToControl("eyedropper mask pick 0.5 0.5") == "ok none")
        #expect(state.scene.material.mask.position == 0.8)
        #expect(await state.respondToControl("eyedropper mask histogram") == "ok none")  // no picture in a test
    }

    /// One pointer over the picture: switching one eyedropper on switches the other off.
    @Test func onlyOneEyedropperIsOnAtATime() {
        state.viewport.eyedropperIsOn = true
        state.viewport.maskEyedropperIsOn = true
        #expect(!state.viewport.eyedropperIsOn && state.viewport.maskEyedropperIsOn)
        state.viewport.eyedropperIsOn = true
        #expect(state.viewport.eyedropperIsOn && !state.viewport.maskEyedropperIsOn)
    }
}

private extension Double {
    func isApproximately(_ other: Double) -> Bool { abs(self - other) < 1e-9 }
}

/// The driver image itself, on the GPU: what the main kernel writes for a picture.
@Suite(.tags(.gpu))
@MainActor
struct GradientDriverImageTests {
    static let width = 96, height = 72

    /// One sample of the Albedo view (the surface's own color at each pixel's first hit, no
    /// light) with the driver image written beside it, both read back.
    static func albedoAndDriver(_ scene: SceneModel, debugView: DebugView = .albedo) async throws
        -> (albedo: [SIMD4<Float>], driver: [DriverImage.Pixel]) {
        let renderer = ReferenceImageTests.renderer
        await renderer.ensurePipeline(for: scene.fractal)
        let accumulation = renderer.makeAccumulation(width: width, height: height, storageMode: .shared)
        let image = try #require(DriverImage(device: renderer.device, width: width, height: height))
        let commandBuffer = try #require(renderer.commandQueue.makeCommandBuffer())
        renderer.encodeSample(into: accumulation, sampleIndex: 0, on: commandBuffer, scene: scene,
                              debugView: debugView, driver: image.texture)
        #expect(await commandBuffer.commitAndWait().error == nil)
        var albedo = [SIMD4<Float>](repeating: .zero, count: width * height)
        albedo.withUnsafeMutableBytes {
            accumulation.getBytes($0.baseAddress!, bytesPerRow: width * MemoryLayout<SIMD4<Float>>.stride,
                                  from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        }
        var driver = [DriverImage.Pixel](repeating: .zero, count: width * height)
        driver.withUnsafeMutableBytes {
            image.texture.getBytes($0.baseAddress!, bytesPerRow: width * MemoryLayout<DriverImage.Pixel>.stride,
                                   from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        }
        return (albedo, driver)
    }

    /// The claim everything rests on: put through the mapping, a pixel's driver value lands on
    /// the ramp at that pixel's color. The shader's mapping and ramp (`gradientSample()`) and the
    /// CPU's (`GradientRamp`) are two pieces of code, and the driver image carries a value from
    /// one to the other; if they drift apart, the histogram, the eyedropper and the highlight
    /// all point at the wrong color, and only this notices.
    @Test(arguments: [Material.GradientSource.orbit, .cavity, .curvature, .radial], [false, true])
    func aPixelsDriverValueLandsOnItsColor(source: Material.GradientSource, clamp: Bool) async throws {
        var scene = SceneModel.reference
        scene.material = GradientDriverModelTests.unevenMaterial(curve: .smooth, clamp: clamp)
        scene.material.gradientSource = source
        scene.material.slopeAmount = 0
        scene.material.gradientRepeat = 3
        scene.material.gradientMin = 0.2
        scene.material.gradientMax = 0.9
        let (albedo, driver) = try await Self.albedoAndDriver(scene)
        let ramp = GradientRamp(scene.material)
        var coloured = 0, far = 0
        for (pixel, value) in zip(albedo, driver) where value.y > 0 {
            coloured += 1
            let u = GradientRamp.barPosition(ofDriver: Double(value.x), material: scene.material).u
            let expected = SIMD3<Float>(simd_clamp(ramp.colour(at: u), .zero, .one))
            if simd_distance(expected, SIMD3(pixel.x, pixel.y, pixel.z)) > 0.02 { far += 1 }
        }
        #expect(coloured > Self.width * Self.height / 10, "the shape fills too little of the test picture")
        // A float's last bits can put a value on the other side of a segment's edge.
        #expect(far <= coloured / 200, "\(far) of \(coloured) pixels show another color than their driver value says")
    }

    @Test func theSkyTheGroundAndATintedTopCountForLess() async throws {
        // From further back and above, so sky shows around the shape and a ground below it.
        var scene = SceneModel.reference
        scene.camera.distance = 6
        scene.camera.pitch = 35
        scene.material.slopeAmount = 0
        let plain = try await Self.albedoAndDriver(scene)
        #expect(plain.driver[0].y == 0, "the picture's corner is sky")
        let surface = plain.driver.count { $0.y == 1 }
        #expect(surface > plain.driver.count / 30)
        #expect(plain.driver.allSatisfy { $0.y == 0 || $0.y == 1 })

        // Upward Tint takes over the faces that look up: the gradient's share falls there.
        scene.material.slopeAmount = 1
        let tinted = try await Self.albedoAndDriver(scene).driver
        #expect(tinted.count { $0.y == 1 } < surface)
        #expect(tinted.contains { $0.y > 0 && $0.y < 1 })

        // A ground covers what was sky with a color of its own, which is no part of the gradient.
        scene.material.slopeAmount = 0
        scene.ground.isShown = true
        let grounded = try await Self.albedoAndDriver(scene)
        var ground = 0, counted = 0
        for pixel in plain.driver.indices where plain.driver[pixel].y == 0 {
            if grounded.albedo[pixel] != plain.albedo[pixel] { ground += 1 }
            if grounded.driver[pixel].y != 0 { counted += 1 }
        }
        #expect(ground > plain.driver.count / 10, "the test picture shows too little ground")
        #expect(counted == 0, "\(counted) pixels of ground or sky count as colored by the gradient")
    }

    /// What the mask's band bar rests on (step 70e-2): the value the image holds for a pixel,
    /// put through the band on the CPU (`MaterialMask.weight(at:)`), is the weight Show mask
    /// draws there. A histogram or a click that read another value than the shader placed the
    /// accent by would put the band beside what it shows. Orbit is also the gradient's own
    /// pattern here, whose value the shader hands on instead of working it out again; Radial's
    /// values aren't held to 0…1. The ground and the sky hold no value.
    @Test(arguments: [Material.GradientSource.orbit, .curvature, .radial])
    func theMasksValueGivesTheWeightShowMaskDraws(source: Material.GradientSource) async throws {
        var scene = SceneModel.reference
        scene.camera.distance = 4
        scene.camera.pitch = 25
        scene.ground.isShown = true
        scene.material.gradientSource = .orbit
        scene.material.mask = MaterialMask(source: source)
        // A band all feather, laid over the values this view has (a first picture finds them),
        // so most of the fractal is some shade of gray: a sharp band would be all black and
        // white, and agree by chance wherever the value is far from an edge.
        let values = try await Self.albedoAndDriver(scene, debugView: .mask).driver
            .filter { $0.w == 1 }.map { Double($0.z) }.sorted()
        let low = try #require(values.first.map { _ in values[values.count / 10] })
        let high = values[values.count * 9 / 10]
        scene.material.mask.position = (low + high) / 2
        scene.material.mask.width = max(high - low, 0.01) * 1.5
        scene.material.mask.feather = scene.material.mask.width / 2
        let (view, pixels) = try await Self.albedoAndDriver(scene, debugView: .mask)
        var fractal = 0, gray = 0, far = 0, strays = 0
        for (shown, pixel) in zip(view, pixels) {
            let isBackground = shown.z > shown.x + 0.01  // Show mask's dark blue
            guard pixel.w == 1 else {
                if !isBackground || pixel.z != 0 { strays += 1 }
                continue
            }
            fractal += 1
            let weight = Float(scene.material.mask.weight(at: Double(pixel.z)))
            if weight > 0.05 && weight < 0.95 { gray += 1 }
            // The view holds the weight as light (decoded sRGB); back to the weight itself.
            let drawn = shown.x <= 0.0031308 ? shown.x * 12.92 : 1.055 * pow(shown.x, 1 / 2.4) - 0.055
            if isBackground || abs(drawn - weight) > 0.01 { far += 1 }
        }
        #expect(fractal > Self.width * Self.height / 10, "the shape fills too little of the test picture")
        #expect(gray > fractal / 20, "too little of the feather is in view to tell: \(gray) of \(fractal) pixels")
        #expect(far == 0, "\(far) of \(fractal) pixels show another weight than their value in the image gives")
        #expect(strays == 0, "\(strays) pixels of sky or ground hold a mask value")
    }
}

/// The driver image in the window: reported as a histogram, and lit up without a restart.
@Suite(.tags(.gpu))
@MainActor
struct GradientDriverViewportTests {
    typealias Viewport = ViewportRendererTests.Viewport

    @Test func lightingUpAStopDimsTheRestAndKeepsEverySample() async throws {
        let viewport = await Viewport.compiled(debugView: .shaded, sampleTarget: 4, scene: .reference)
        defer { viewport.close() }
        let settled = try await viewport.drawUntilSettled().get()
        let plain = try await viewport.picture()

        // One more frame, as the woken view would draw: it can only be the present pass again.
        viewport.highlightedStop = 2
        await viewport.drawOneFrame()
        let after = try await viewport.drawUntilSettled().get()
        #expect(after.samples == settled.samples, "the highlight restarted the picture")
        let lit = try await viewport.picture()
        // Per pixel: B, G, R, A. Count the pixels that lost light, and those that kept every bit.
        var darker = 0, same = 0
        for pixel in 0..<(plain.bytes.count / 4) {
            let before = plain.bytes[(pixel * 4)..<(pixel * 4 + 3)], now = lit.bytes[(pixel * 4)..<(pixel * 4 + 3)]
            if before.reduce(0, { $0 + Int($1) }) > now.reduce(0, { $0 + Int($1) }) + 12 { darker += 1 }
            if before.elementsEqual(now) { same += 1 }
        }
        #expect(darker > plain.bytes.count / 16, "the picture outside the stop's band didn't dim")
        #expect(same > 0, "nothing kept its color: the stop's own band should")

        // `capture` shows the stop lit now, not the one of the last frame drawn (none is drawn
        // here; outside review T2 #3).
        viewport.highlightedStop = nil
        #expect(try await viewport.picture().bytes == plain.bytes, "the capture still shows the stop lit a frame ago")
        await viewport.drawOneFrame()
        #expect(try await viewport.picture().bytes == plain.bytes)
    }

    /// A change that lands while the last frame is still on the GPU restarts the picture at
    /// once, but the screen shows the old one until the next frame: the histogram must not go
    /// blank in between (it did, on every mouse move of a drag).
    @Test func theHistogramStaysWhileThePictureRestarts() async throws {
        let viewport = await Viewport.compiled(debugView: .shaded, sampleTarget: 2, scene: .reference)
        defer { viewport.close() }
        _ = try await viewport.drawUntilSettled().get()
        viewport.driverReadout.isWanted = true
        #expect(viewport.driverReadout.histogram != nil)

        var completed = false
        viewport.renderer.onFrameCompleted = { completed = true }
        let deadline = ContinuousClock.now + .seconds(30)
        viewport.scene.camera.yaw += 5
        while !viewport.renderer.frameInFlight, ContinuousClock.now < deadline {
            viewport.renderer.draw(in: viewport.view)  // now and then the view has no drawable to give
            if !viewport.renderer.frameInFlight { try? await Task.sleep(for: .milliseconds(5)) }
        }
        try #require(viewport.renderer.frameInFlight)
        // With no wait in between, that frame is still out when the next change arrives.
        viewport.scene.camera.yaw += 5
        viewport.renderer.draw(in: viewport.view)
        while !completed, ContinuousClock.now < deadline { try? await Task.sleep(for: .milliseconds(5)) }
        #expect(completed)
        #expect(viewport.driverReadout.histogram != nil, "the histogram went blank between two pictures")
    }

    @Test func theHistogramIsReportedOnceAViewShowsIt() async throws {
        let viewport = await Viewport.compiled(debugView: .shaded, sampleTarget: 2, scene: .reference)
        defer { viewport.close() }
        _ = try await viewport.drawUntilSettled().get()
        #expect(viewport.driverReadout.histogram == nil, "worked out with nothing showing it")

        viewport.driverReadout.isWanted = true  // the picture is finished: no frame will come by itself
        let histogram = try #require(viewport.driverReadout.histogram)
        #expect(histogram.total > 0)
        #expect(histogram.bins.count { $0 > 0 } > 8, "the shape's colors land in only a few places")
    }

    /// A view that starts showing the histogram while the picture's first frame is still on the
    /// GPU must wait for that frame: counted at once, it read an image half written, and the
    /// count the finished frame owed was cancelled, so the wrong histogram stayed up (seen on
    /// opening the Color tab a fifth of a second after loading a preset, 2026-12-30).
    @Test func aHistogramAskedForMidFrameIsCountedWhenTheFrameIsDone() async throws {
        let viewport = await Viewport.compiled(debugView: .shaded, sampleTarget: 2, scene: .reference)
        defer { viewport.close() }
        _ = try await viewport.drawUntilSettled().get()

        var completed = false
        viewport.renderer.onFrameCompleted = { completed = true }
        let deadline = ContinuousClock.now + .seconds(30)
        viewport.scene.camera.yaw += 40
        while !viewport.renderer.frameInFlight, ContinuousClock.now < deadline {
            viewport.renderer.draw(in: viewport.view)  // now and then the view has no drawable to give
            if !viewport.renderer.frameInFlight { try? await Task.sleep(for: .milliseconds(5)) }
        }
        try #require(viewport.renderer.frameInFlight)
        viewport.driverReadout.isWanted = true
        #expect(viewport.driverReadout.histogram == nil, "counted from a picture the GPU was still drawing")

        while !completed, ContinuousClock.now < deadline { try? await Task.sleep(for: .milliseconds(5)) }
        try #require(completed)
        let reported = try #require(viewport.driverReadout.histogram, "the finished frame reported nothing")
        // No frame is out now: asking again counts the finished picture.
        viewport.driverReadout.isWanted = false
        viewport.driverReadout.isWanted = true
        #expect(reported == viewport.driverReadout.histogram)
        #expect(reported.total > 0)
    }

    /// With Show mask on (step 70e-2) the mask's band bar has its histogram and its value under
    /// the pointer, along a span fitted to the view, and the gradient ramp's readers stay
    /// silent as in every debug view: a click on the black-and-white mask adds no gradient stop.
    @Test func inTheMaskViewTheBandBarReadsThePictureAndTheRampDoesNot() async throws {
        var scene = SceneModel.reference
        scene.material.mask = MaterialMask(source: .radial)
        let viewport = await Viewport.compiled(debugView: .mask, sampleTarget: 2, scene: scene)
        defer { viewport.close() }
        _ = try await viewport.drawUntilSettled().get()
        viewport.driverReadout.isWanted = true
        viewport.driverReadout.maskIsWanted = true
        let histogram = try #require(viewport.driverReadout.maskHistogram)
        #expect(histogram.total > 0)
        #expect(histogram.below + histogram.above <= histogram.total / 50, "the span doesn't fit the values in view")
        let value = try #require(viewport.renderer.maskValue(atImageX: 0.5, y: 0.5))
        #expect(histogram.span.contains(value))
        #expect(viewport.driverReadout.histogram == nil)
        #expect(viewport.renderer.driverValue(atImageX: 0.5, y: 0.5) == nil)
    }
}
