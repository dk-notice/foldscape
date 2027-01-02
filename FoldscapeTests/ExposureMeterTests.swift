import Foundation
import Metal
import Testing
@testable import Foldscape

/// The Meter (step 80): its maths (`ExposureMeter`, and the tone curves written again in Swift
/// for it), its reading of the window's picture, and the press itself through the control
/// channel.
nonisolated struct ExposureMeterTests {
    // MARK: The maths

    /// A handful of sparkles far over white don't set the bright end; a picture that is nearly
    /// all black is metered by its lit part, sparkles aside; one with none has nothing to meter; and
    /// not-a-numbers count for nothing.
    @Test(.tags(.model)) func theBrightEndIsAHighPercentileNotTheMaximum() {
        let lit = [Float](repeating: 0.5, count: 1000)
        #expect(ExposureMeter.brightEnd(of: lit + [100, 200, 400]) == 0.5)
        #expect(ExposureMeter.brightEnd(of: lit + [.nan, .infinity, -1]) == 0.5)
        let specimen = [Float](repeating: 0, count: 100_000) + [Float](repeating: 2, count: 500) + [90]
        #expect(ExposureMeter.brightEnd(of: specimen) == 2)
        #expect(ExposureMeter.brightEnd(of: [Float](repeating: 0, count: 100)) == nil)
        #expect(ExposureMeter.brightEnd(of: []) == nil)
    }

    /// Pure black is no part of what is metered: a lit shape on a black picture has the same
    /// bright end whatever its share of the picture, so a slight zoom can't move Exposure by
    /// stops. (The percentile was once taken of every pixel, and of the lit ones only when it
    /// fell on black: a shape covering just over 1 % of the picture was read at its dark end.)
    /// And a picture with no black in it reads as the plain percentile of all of it.
    @Test(.tags(.model)) func aShapeOnBlackIsMeteredTheSameAtAnySize() throws {
        let pixels = 100_000
        // A shape shaded evenly from 0.02 to 2, not in order.
        func shape(_ count: Int) -> [Float] { (1...count).map { 0.02 + 1.98 * Float($0) / Float(count) }.shuffled() }
        var readings: [Double] = []
        for share in [0.005, 0.009, 0.011, 0.02, 0.1, 0.5, 1] {
            let count = Int(Double(pixels) * share)
            let picture = shape(count) + [Float](repeating: 0, count: pixels - count)
            readings.append(try #require(ExposureMeter.brightEnd(of: picture)))
        }
        // Within a fiftieth of a stop of each other (the shape's own steps), and near its top.
        let lowest = try #require(readings.min()), highest = try #require(readings.max())
        #expect(log2(highest / lowest) < 0.02, "bright ends by share of the picture: \(readings)")
        #expect(lowest > 1.9 && highest < 2)

        // No black: value number 990 of 1000, the one 99 % of them are at or below.
        let full = (1...1000).map { Float($0) }.shuffled()
        #expect(ExposureMeter.brightEnd(of: full) == 990)
        #expect(ExposureMeter.brightEnd(of: full, percentile: 0.5) == 501)
    }

    /// A pixel is as bright as its brightest channel, and one that isn't a number is left out.
    @Test(.tags(.model)) func aPixelIsAsBrightAsItsBrightestChannel() {
        let rgba: [Float] = [0.1, 0.8, 0.2, 9,  3, 0, 0, 0,  .nan, 1, 1, 0,  0, 0, 0, 1]
        #expect(ExposureMeter.brightnesses(rgba: rgba) == [0.8, 3, 0])
    }

    /// Whatever the tone curve, light moved by the stops the Meter gives is shown at the
    /// landing level.
    @Test(.tags(.model), arguments: Post.ToneMap.allCases)
    func theBrightEndLandsJustUnderWhite(_ toneMap: Post.ToneMap) throws {
        let landing = ExposureMeter.linear(fromScreen: ExposureMeter.landing)
        #expect(landing < 1 && landing > 0.5)
        for brightEnd in [0.001, 0.4, 7, 900] {
            let stops = ExposureMeter.stops(toLand: brightEnd, toneMap: toneMap)
            #expect(abs(toneMap.curve(grey: brightEnd * exp2(stops)) - landing) < 1e-6, "\(toneMap) at \(brightEnd)")
        }
    }

    /// Exposure moves in hundredths, stays in its range, and is left alone by a change too
    /// small to show.
    @Test(.tags(.model)) func exposureMovesInHundredthsWithinItsRange() {
        #expect(ExposureMeter.exposure(1.2, movedBy: 0.004) == nil)
        #expect(ExposureMeter.exposure(1.2, movedBy: -0.5049) == 0.7)
        #expect(ExposureMeter.exposure(9.5, movedBy: 30) == Post.exposureRange.upperBound)
        #expect(ExposureMeter.exposure(Post.exposureRange.upperBound, movedBy: 30) == nil)
    }

    // MARK: The tone curves in Swift

    /// The curves the Meter reckons with are the ones the present pass draws with: a strip of
    /// greys from deep shadow to far over white, and a few colours, shown by the shader under
    /// each curve, match `Post.ToneMap.curve`. Fails when a curve changes in one place only.
    @MainActor
    @Test(.tags(.gpu), arguments: Post.ToneMap.allCases)
    func theSwiftToneCurveMatchesTheShaders(_ toneMap: Post.ToneMap) throws {
        let renderer = ReferenceImageTests.renderer
        var light: [SIMD3<Float>] = (0..<56).map { SIMD3(repeating: exp2(Float($0) * 0.3 - 10)) }
        light += [SIMD3(4, 0.5, 0.1), SIMD3(0.02, 0.3, 9), SIMD3(0, 1, 0), SIMD3(30, 30, 0.5),
                  SIMD3(0.18, 0.18, 0.18), SIMD3(1, 1, 1), SIMD3(0, 0, 0), SIMD3(0.5, 0.01, 0.01)]
        let width = light.count, height = 1
        let accumulation = renderer.makeAccumulation(width: width, height: height, storageMode: .shared)
        // Typed: left to itself the compiler makes this an array of `Any`, and the texture
        // would be filled with whatever those are in memory.
        let sums: [Float] = light.flatMap { light -> [Float] in [light.x, light.y, light.z, 0] }
        sums.withUnsafeBytes { bytes in
            accumulation.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0,
                                 withBytes: bytes.baseAddress!, bytesPerRow: width * 4 * MemoryLayout<Float>.stride)
        }
        // A float image keeps the curve's own linear output: nothing encodes or rounds it.
        let output = try #require(renderer.device.makeTexture2D(Renderer.accumulationPixelFormat, width: width, height: height,
                                                                usage: .shaderWrite, storageMode: .shared))
        let commandBuffer = try #require(renderer.commandQueue.makeCommandBuffer())
        renderer.encodePresent(from: accumulation, sampleCount: 1, into: output, on: commandBuffer,
                               debugView: .shaded, post: Post(exposure: 0, toneMap: toneMap))
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        #expect(commandBuffer.status == .completed)
        let shown = output.rgbaFloats()
        var worst = 0.0, worstAt = ""
        for (index, light) in light.enumerated() {
            let expected = toneMap.curve(SIMD3<Double>(light))
            for channel in 0..<3 {
                let value = Double(shown[4 * index + channel])
                let difference = value.isFinite ? abs(value - expected[channel]) : .infinity
                if difference > worst { (worst, worstAt) = (difference, "\(light): \(value), not \(expected[channel])") }
            }
        }
        #expect(worst < 2e-3, "\(toneMap) shows \(worstAt)")
    }

    // MARK: Reading the window's picture

    /// The window's picture is metered as it is shown: the reading rises with Exposure stop
    /// for stop, so the stops the Meter gives put the bright end on the landing level, and a
    /// debug view has no light to read.
    @MainActor
    @Test(.tags(.gpu)) func theWindowsPictureIsMeteredAsShown() async throws {
        let viewport = await ViewportRendererTests.Viewport.compiled(debugView: .shaded, sampleTarget: 4)
        defer { viewport.close() }
        _ = try await viewport.drawUntilSettled().get()
        let first = try #require(ExposureMeter.brightEnd(of: try await viewport.renderer.meteredLight().get()))
        #expect(first.isFinite && first > 0)

        let toneMap = viewport.scene.post.toneMap
        viewport.scene.post.exposure += ExposureMeter.stops(toLand: first, toneMap: toneMap)
        let landed = try #require(ExposureMeter.brightEnd(of: try await viewport.renderer.meteredLight().get()))
        #expect(abs(ExposureMeter.stops(toLand: landed, toneMap: toneMap)) < 1e-3)

        let normals = await ViewportRendererTests.Viewport.compiled(debugView: .normals)
        defer { normals.close() }
        _ = try await normals.drawUntilSettled().get()
        await #expect(throws: ViewportRenderer.ControlFailure.self) { try await normals.renderer.meteredLight().get() }
    }

    // MARK: The press

    /// One press sets Exposure from the light read, as one undo step; a second press on the
    /// same picture changes nothing; a picture without light, or a debug view, leaves Exposure
    /// alone and says why.
    @MainActor
    @Test(.tags(.model)) func aPressSetsExposureAsOneUndoStep() async throws {
        let state = AppState.forTests()
        state.undoManager = UndoManager.groupedByHand()
        #expect(await state.respondToControl("meter") == "error: renderer meter reading is not ready")

        let start = state.scene.post.exposure
        state.measureLight = Self.picture(of: state)
        let reply = await state.respondToControl("meter")
        #expect(reply.hasPrefix("ok exposure="))
        let metered = state.scene.post.exposure
        #expect(metered != start)
        #expect(abs(Self.shownBrightEnd(of: state) - ExposureMeter.linear(fromScreen: ExposureMeter.landing)) < 0.01)

        _ = await state.respondToControl("meter")
        #expect(state.scene.post.exposure == metered)
        #expect(await state.respondToControl("undo") == "ok undo Meter Exposure")
        #expect(state.scene.post.exposure == start)
        #expect(await state.respondToControl("undo") == "error: nothing to undo")

        state.measureLight = { .success([Float](repeating: 0, count: 400)) }
        #expect(await state.respondToControl("meter") == "error: nothing bright to meter")
        state.viewport.debugView = .normals
        #expect(await state.respondToControl("meter") == "error: the Meter reads the Shaded view")
        #expect(state.scene.post.exposure == start)

        // The button and the menu command say it on the picture instead.
        var beeps = 0
        state.onBeep = { beeps += 1 }
        state.meterExposure()
        await waitByYielding { state.viewport.notice != nil }
        #expect(state.viewport.notice == "The Meter reads the Shaded view")
        #expect(beeps == 1)
    }

    /// The Mixer blends no post setting, so with all of B in the picture a press still
    /// lands the picture's bright end by moving A's Exposure. Fails when post joins a Mixer
    /// track: the Meter must then count A's share of the Exposure shown.
    @MainActor
    @Test(.tags(.model)) func underTheMixerThePictureStillLands() async throws {
        let state = AppState.forTests()
        state.undoManager = UndoManager.groupedByHand()
        var other = SceneModel()
        other.post.exposure = -1
        state.setMixer(MixerTests.mixer(towards: other, 1), actionName: "Mix")
        state.measureLight = Self.picture(of: state)
        #expect(await state.respondToControl("meter").hasPrefix("ok exposure="))
        #expect(abs(Self.shownBrightEnd(of: state) - ExposureMeter.linear(fromScreen: ExposureMeter.landing)) < 0.01)
    }

    /// A flat picture's light before Exposure, in these tests.
    static let lightAtZero = 0.02

    /// A stand-in for the window's reading: a flat picture whose light doubles with each stop
    /// of the Exposure shown, as the window's does.
    @MainActor
    static func picture(of state: AppState) -> () async -> Result<[Float], ViewportRenderer.ControlFailure> {
        { [unowned state] in
            .success([Float](repeating: Float(lightAtZero * state.shownScene.post.exposureScale), count: 400))
        }
    }

    /// The screen light that picture's bright end is shown at now.
    @MainActor
    static func shownBrightEnd(of state: AppState) -> Double {
        let post = state.shownScene.post
        return post.toneMap.curve(grey: lightAtZero * post.exposureScale)
    }
}
