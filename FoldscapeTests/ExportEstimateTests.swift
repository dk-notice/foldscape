import Foundation
import Testing
@testable import Foldscape

/// The export dialogs' time estimate (export timing a): which frames a video's trial renders,
/// the arithmetic from a trial's cost to a whole export, and the trial itself on the GPU.
/// How close the estimate comes to real renders was measured once, not tested (timing on a
/// busy test machine isn't repeatable): `docs/features/final-render.md`, Decisions.
@MainActor
struct ExportEstimateTests {
    @Test(.tags(.model)) func aLongClipsTrialSpreadsFromFirstToLastFrame() throws {
        let frames = ExportEstimate.trialFrames(60..<300)
        #expect(frames.count == ExportEstimate.trialFrameCount)
        #expect(frames.first == 60 && frames.last == 299)
        #expect(frames == frames.sorted() && Set(frames).count == frames.count)
        // Evenly: no gap more than one frame longer than another.
        let gaps = zip(frames.dropFirst(), frames).map { $0 - $1 }
        #expect(try #require(gaps.max()) - #require(gaps.min()) <= 1)
    }

    @Test(.tags(.model)) func aShortClipsTrialRendersEveryFrame() {
        #expect(ExportEstimate.trialFrames(3..<8) == [3, 4, 5, 6, 7])
        #expect(ExportEstimate.trialFrames(0..<1) == [0])
    }

    @Test(.tags(.model)) func theEstimateScalesWithPixelsSamplesAndFrames() {
        let cost = 8e-9
        let one = ExportEstimate.seconds(secondsPerPixelSample: cost, pixels: SIMD2(1000, 1000), samples: 100,
                                         sixteenBit: false)
        // 1 Mpx × 100 samples × 8 ns = 0.8 s to render, plus an 8-bit save.
        #expect(abs(one - (0.8 + ExportEstimate.saveSecondsPerMegapixel(sixteenBit: false))) < 1e-9)
        // Ten frames: each save runs while the next frame renders, so only the last one adds.
        let ten = ExportEstimate.seconds(secondsPerPixelSample: cost, pixels: SIMD2(1000, 1000), samples: 100,
                                         frames: 10, sixteenBit: false)
        #expect(abs(ten - (10 * 0.8 + ExportEstimate.saveSecondsPerMegapixel(sixteenBit: false))) < 1e-9)
        let doubleSamples = ExportEstimate.seconds(secondsPerPixelSample: cost, pixels: SIMD2(1000, 1000),
                                                   samples: 200, sixteenBit: false)
        #expect(abs(doubleSamples - one - 0.8) < 1e-9)
    }

    @Test(.tags(.model)) func sixteenBitFramesAndMoviesAddTheirTime() {
        let base = ExportEstimate.seconds(secondsPerPixelSample: 1e-8, pixels: SIMD2(1920, 1080), samples: 32,
                                          frames: 30, sixteenBit: false)
        let sixteen = ExportEstimate.seconds(secondsPerPixelSample: 1e-8, pixels: SIMD2(1920, 1080), samples: 32,
                                             frames: 30, sixteenBit: true)
        let movie = ExportEstimate.seconds(secondsPerPixelSample: 1e-8, pixels: SIMD2(1920, 1080), samples: 32,
                                           frames: 30, sixteenBit: false, movie: true)
        #expect(sixteen > base && movie > base)
        #expect(abs(movie - base - 30 * 1920 * 1080 / 1e6 * ExportEstimate.movieSecondsPerMegapixel) < 1e-9)
    }

    /// When a save takes longer than a render (a 4K 16-bit draft), saves running side by side
    /// set the pace: each frame costs its share of them (export timing b).
    @Test(.tags(.model)) func savesLongerThanRendersOverlapEachOther() {
        let pixels = SIMD2(1000, 1000)
        let save = ExportEstimate.saveSecondsPerMegapixel(sixteenBit: true)  // 0.07 s a frame
        let render = 0.01
        let cost = render / 1e6 / 4  // 4 samples
        func seconds(_ savesAtOnce: Int) -> Double {
            ExportEstimate.seconds(secondsPerPixelSample: cost, pixels: pixels, samples: 4, frames: 20,
                                   sixteenBit: true, savesAtOnce: savesAtOnce)
        }
        #expect(abs(seconds(1) - (render + save + 19 * save)) < 1e-9)
        #expect(abs(seconds(3) - (render + save + 19 * save / 3)) < 1e-9)
        // A still never overlaps: render then save, whatever the setting.
        let still = ExportEstimate.seconds(secondsPerPixelSample: cost, pixels: pixels, samples: 4,
                                           sixteenBit: true, savesAtOnce: 3)
        #expect(abs(still - (render + save)) < 1e-9)
    }

    @Test(.tags(.model)) func theTrialPictureHasTheExportsShapeAndAboutTheSameSize() {
        for aspect in [16.0 / 9, 1, 0.5, 3] {
            let size = ExportTrial.size(aspect: aspect)
            #expect(abs(Double(size.x) / Double(size.y) - aspect) < 0.01)
            #expect(abs(Double(size.x * size.y) / ExportTrial.pixels - 1) < 0.01)
        }
    }

    /// The trial runs on the GPU and gives a plausible cost: a scene seen from close up (more
    /// marching per pixel) costs more than the same scene from far away.
    @Test(.tags(.gpu)) func theTrialCostsMoreForACloserView() async throws {
        let scene = SceneModel()
        var far = scene, near = scene
        far.camera.distance *= 2
        near.camera.distance *= 0.25
        let renderer = PostTests.renderer
        let farCost = try #require(try await ExportTrial.secondsPerPixelSample(renderer: renderer, scenes: [(far, 0)], aspect: 16.0 / 9))
        let nearCost = try #require(try await ExportTrial.secondsPerPixelSample(renderer: renderer, scenes: [(near, 0)], aspect: 16.0 / 9))
        #expect(farCost > 0 && farCost.isFinite)
        #expect(nearCost > farCost)
    }

    /// No scenes is no estimate, not "about 0 s".
    @Test(.tags(.gpu)) func aTrialOfNoScenesGivesNoCost() async throws {
        #expect(try await ExportTrial.secondsPerPixelSample(renderer: PostTests.renderer, scenes: [], aspect: 1) == nil)
    }
}
