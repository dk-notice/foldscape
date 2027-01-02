import Foundation
import Testing
import simd
@testable import Foldscape

/// Step 86: a disc's Edge fade. The rim dissolves ray by ray, as a ground does during a blend,
/// by a share that depends on how far from the disc's middle the ray meets it. Three shader
/// functions answer for it (`groundDistance`, `groundLetsBy`, `groundSeen` in `Ground.h`) and
/// must agree; `GroundCheck.metal` asks all three about the same rays.
@Suite(.tags(.gpu))
nonisolated struct GroundEdgeFadeTests {
    /// A disc of radius 4 about (1, −3) at height −2: off the origin, so a fade measured from
    /// the world's middle instead of the disc's would fail.
    static let centre = SIMD2<Double>(1, -3)
    static func disc(edgeFade: Double, amount: Double = 1) -> Ground {
        Ground(isShown: true, height: -2, shape: .disc, radius: 4, edgeFade: edgeFade, amount: amount)
    }

    static let placement = Placement(position: [centre.x, 0, centre.y])

    /// Rays that come down at a slant and meet the plane at each share of the radius from the
    /// disc's middle, as the check kernels take them (origin, direction).
    static func rays(_ ground: Ground, fromMiddle: [Double]) -> [SIMD4<Float>] {
        let direction = simd_normalize(SIMD3<Double>(0.3, -1, 0.2))
        return fromMiddle.flatMap { share -> [SIMD4<Float>] in
            let meets = SIMD3(centre.x + share * ground.radius * 0.6, ground.height, centre.y + share * ground.radius * 0.8)
            let origin = meets - 5 * direction
            return [SIMD4(SIMD3<Float>(origin), 0), SIMD4(SIMD3<Float>(direction), 0)]
        }
    }

    /// What the shader says about those rays: (how much is there or −1 for a miss,
    /// the share of light let by, seen in a one-look view, the share of 4096 tries that met it).
    static func answers(_ ground: Ground, fromMiddle: [Double]) throws -> [SIMD4<Float>] {
        let gpu = try TestGPU()
        let out = try gpu.run(try gpu.kernel("groundEdgeCheck"),
                              [.value(GroundUniforms(ground, placement: placement)), .list(rays(ground, fromMiddle: fromMiddle))],
                              width: fromMiddle.count, as: SIMD4<Float>.self)
        #expect(out.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite && $0.w.isFinite })
        return out
    }

    /// 1 − smoothstep(1 − fade, 1, share): whole up to 1 − fade of the radius, gone at the rim.
    static func expectedThere(fade: Double, fromMiddle share: Double) -> Double {
        let x = ((share - (1 - fade)) / fade).clamped(to: 0...1)
        return 1 - x * x * (3 - 2 * x)
    }

    /// Edge fade 0.5 on radius 4: whole to half the radius, then 0.84375 at 0.625, a half at
    /// 0.75, 0.15625 at 0.875, nothing at the rim; beyond it the ray misses.
    @Test func theRimFadesByItsShareOfTheRadius() throws {
        let shares = [0.0, 0.3, 0.5, 0.625, 0.75, 0.875, 0.999, 1.05]
        let byHand: [Float] = [1, 1, 1, 0.84375, 0.5, 0.15625, 0, -1]
        let answers = try Self.answers(Self.disc(edgeFade: 0.5), fromMiddle: shares)
        for (index, answer) in answers.enumerated() {
            #expect(abs(answer.x - byHand[index]) < 1e-3, "at \(shares[index]) of the radius: \(answer.x)")
        }
    }

    /// The path tracer's yes-or-no averages to the share (4096 tries: within 0.03), the light
    /// let by is what is left of it, and a one-look view sees the ground where it is half there.
    @Test(arguments: [0.25, 0.5, 1.0])
    func theThreeFunctionsAgree(_ fade: Double) throws {
        let shares = stride(from: 0.0, through: 1.1, by: 0.05).map { $0 }
        let answers = try Self.answers(Self.disc(edgeFade: fade), fromMiddle: shares)
        var wrong: [String] = []
        for (share, answer) in zip(shares, answers) {
            let there = share > 1 ? 0 : Float(Self.expectedThere(fade: fade, fromMiddle: share))
            let isSeen = share <= 1 && there >= 0.5
            // Right at the half-way radius a last digit decides what a one-look view sees.
            let seenIsClear = abs(there - 0.5) > 0.01
            if abs(answer.w - there) > 0.03 || abs(answer.y - (1 - there)) > 1e-3
                || (seenIsClear && (answer.z == 1) != isSeen) {
                wrong.append("\(share): there \(there), got \(answer)")
            }
        }
        #expect(wrong.isEmpty, "\(wrong)")
    }

    /// Where the camera's ray can't be mixed with the sky (the shape behind the ground, or
    /// light shafts along the ray) it passes or not by a stratified sample of the pixel's: of
    /// 32 samples the share that meet the ground is the share there to within one sample,
    /// where independent draws are off by up to three.
    @Test func theCamerasRayMeetsAFadedRimByStratifiedSamples() throws {
        let shares = stride(from: 0.0, through: 1.0, by: 0.025).map { $0 }
        let ground = Self.disc(edgeFade: 1)
        let gpu = try TestGPU()
        let met = try gpu.run(try gpu.kernel("groundCameraRayCheck"),
                              [.value(GroundUniforms(ground, placement: Self.placement)),
                               .list(Self.rays(ground, fromMiddle: shares))],
                              width: shares.count, as: Float.self)
        var wrong: [String] = []
        for (share, met) in zip(shares, met) {
            let there = Float(Self.expectedThere(fade: 1, fromMiddle: share))
            if !met.isFinite || abs(met - there) > 1 / 32 + 1e-3 { wrong.append("\(share): there \(there), met \(met)") }
        }
        #expect(wrong.isEmpty, "\(wrong)")
    }

    /// A very small Edge fade is a hard edge, not a division by zero: 1 − 1e-9 is 1 as a Float.
    @Test func aTinyFadeIsAHardEdge() throws {
        let answers = try Self.answers(Self.disc(edgeFade: 1e-9), fromMiddle: [0.5, 0.999, 1.0, 1.05])
        #expect(answers.map(\.x) == [1, 1, 1, -1] || answers.map(\.x) == [1, 1, -1, -1], "\(answers.map(\.x))")
    }

    /// A disc dissolving in during a blend (amount 0.5) with a faded rim: the two shares multiply.
    @Test func aDissolvingDiscFadesFromItsAmount() throws {
        let answers = try Self.answers(Self.disc(edgeFade: 0.5, amount: 0.5), fromMiddle: [0.2, 0.75])
        #expect(abs(answers[0].x - 0.5) < 1e-4 && abs(answers[1].x - 0.25) < 1e-3)
        #expect(abs(answers[0].w - 0.5) < 0.03 && abs(answers[1].w - 0.25) < 0.03)
    }

    /// Without an Edge fade the disc is whole to its rim, and an endless ground has no rim to fade.
    @Test func noFadeIsAHardEdgeAndAnEndlessGroundHasNone() throws {
        let hard = try Self.answers(Self.disc(edgeFade: 0), fromMiddle: [0.5, 0.999, 1.05])
        #expect(hard.map(\.x) == [1, 1, -1] && hard.map(\.w) == [1, 1, 0])
        var endless = Self.disc(edgeFade: 0.8)
        endless.shape = .endless
        let far = try Self.answers(endless, fromMiddle: [0.5, 0.9, 3])
        #expect(far.map(\.x) == [1, 1, 1] && far.map(\.w) == [1, 1, 1])
    }

    /// In the picture: along a faded rim a pixel is the whole disc's picture and the sky
    /// behind it, mixed by the share there (a white sky of 1 behind a grey ground of 0.5).
    @MainActor @Test func thePictureFadesFromTheDiscToWhatIsBehindIt() {
        let scene = GroundTests.skyLitScene()
        let hard = GroundTests.ground(radius: 6)
        var faded = hard
        faded.edgeFade = 0.5
        let whole = GroundTests.averages(scene, ground: hard, samples: 256)
        let soft = GroundTests.averages(scene, ground: faded, samples: 256)
        #expect(soft.allSatisfy { $0.isFinite })
        var wrong: [String] = []
        // Out along a line to one side, clear of the box.
        for share in [0.55, 0.65, 0.75, 0.85, 0.95] {
            let point = GroundTests.onGround(-6 * share * 0.8, 6 * share * 0.6)
            let pixel = GroundTests.pixel(of: point, camera: scene.camera)
            let there = Float(Self.expectedThere(fade: 0.5, fromMiddle: share))
            let expected = there * whole[pixel] + (1 - there) * 1
            // A pixel spans about 0.03 of the radius here, so up to 0.04 of the share.
            if abs(soft[pixel] - expected) > 0.05 { wrong.append("\(share): \(soft[pixel]), expected \(expected)") }
        }
        #expect(wrong.isEmpty, "\(wrong)")
        // Inside the fade nothing changed, bit for bit: no random number is drawn there.
        let inside = GroundTests.pixel(of: GroundTests.onGround(-2, 1.5), camera: scene.camera)
        #expect(soft[inside] == whole[inside])
    }

    /// With only the sky behind it, a faded rim is smooth at a video's 32 samples: the camera's
    /// ray meets the ground every time and is mixed with the sky. Against a 1024-sample
    /// picture the fade's pixels are off by 0.005 (root mean square), where a yes or no
    /// drawn for each sample gave 0.044 and a stratified one 0.014 (measured, step 86).
    @MainActor @Test func theFadeIsSmoothAtAVideosSamples() {
        let scene = GroundTests.skyLitScene()
        let hard = GroundTests.ground(radius: 6)
        var faded = hard
        faded.edgeFade = 0.5
        let whole = GroundTests.averages(scene, ground: hard, samples: 256)
        let settled = GroundTests.averages(scene, ground: faded, samples: 1024)
        let quick = GroundTests.averages(scene, ground: faded, samples: 32)
        var squares = 0.0, count = 0
        for index in settled.indices where settled[index] - whole[index] > 0.1 && 1 - settled[index] > 0.1 {
            squares += Double((quick[index] - settled[index]) * (quick[index] - settled[index]))
            count += 1
        }
        let error = (squares / Double(max(count, 1))).squareRoot()
        #expect(count > 300, "the fade's band has \(count) pixels")
        #expect(error.isFinite && error < 0.010, "off by \(error) over \(count) pixels")
    }

    /// A mirror's reflection of the shape settles nearly as fast on a faded rim as on a whole
    /// disc: the camera's ray meets a partly-there ground every time and is mixed with the sky
    /// behind it, so the reflection gets every sample. The default shape on black over a
    /// mirror disc, from low down; 32 samples against 512, over the pixels the fade changes.
    @MainActor @Test func aFadedMirrorSettlesNearlyAsFastAsAWholeOne() {
        var scene = SceneModel()
        scene.lighting = scene.lighting.applying(.pureBlack)
        scene.camera.pitch = 9
        scene.camera.distance = 7
        let whole = Ground(isShown: true, height: -1.618, shape: .disc, radius: 2.2).made(of: .mirror)
        var faded = whole
        faded.edgeFade = 0.6
        func picture(_ ground: Ground, _ samples: Int) -> [Float] {
            var scene = scene
            scene.ground = ground
            return GroundTests.renderer.renderAccumulation(width: 240, height: 136, samples: samples,
                                                           scene: scene, debugView: .shaded)
                .averageBrightness(samples: samples)
        }
        let wholeSettled = picture(whole, 512), wholeQuick = picture(whole, 32)
        let fadedSettled = picture(faded, 512), fadedQuick = picture(faded, 32)
        #expect(fadedQuick.allSatisfy { $0.isFinite })
        // Where the fade leaves a twentieth to a half of a reflection that is there to see:
        // the faded picture's error, scaled back up by the share left, beside the whole
        // disc's in the same pixels, both as a share of the whole disc's brightness.
        var fadedSquares = 0.0, wholeSquares = 0.0, wholeLight = 0.0, count = 0
        for index in fadedSettled.indices where wholeSettled[index] > 0.02 {
            let share = Double(fadedSettled[index] / wholeSettled[index])
            guard share > 0.05 && share < 0.5 else { continue }
            let fadedOff = Double(fadedQuick[index] - fadedSettled[index]) / share
            let wholeOff = Double(wholeQuick[index] - wholeSettled[index])
            fadedSquares += fadedOff * fadedOff
            wholeSquares += wholeOff * wholeOff
            wholeLight += Double(wholeSettled[index] * wholeSettled[index])
            count += 1
        }
        let fadedError = (fadedSquares / max(wholeLight, 1e-12)).squareRoot()
        let wholeError = (wholeSquares / max(wholeLight, 1e-12)).squareRoot()
        #expect(count > 300, "the fade changes \(count) pixels")
        // Measured (step 86): the whole disc 0.194, the faded one 0.266 (1.4 times); with one
        // sample in so many passing through the ground instead, 0.529 (2.7 times).
        #expect(fadedError < 1.8 * wholeError, "faded \(fadedError), whole \(wholeError), over \(count) pixels")
    }
}
