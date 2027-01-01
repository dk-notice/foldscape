import Foundation
import Metal
import Testing
@testable import Foldscape

/// Guards the conservative coarse beam prepass (`beamPrepass` in `Shaders/Render.metal`):
/// every coarse block's starting distance `tBeam` must stay strictly `<=` the un-beamed primary
/// hit distance (zero overshoots), and scenes where a pinhole beam is unsafe (DOF, sphere fold,
/// debug views, tiny renders) must bypass it.
@MainActor
@Suite(.tags(.gpu))
struct BeamPrepassTests {
    @Test func skipsUnsafeOrSmallRenders() {
        let renderer = ReferenceImageTests.renderer
        let plain = SceneModel()
        #expect(renderer.canUseBeamPrepass(scene: plain, debugView: .shaded, width: 256, height: 256))
        #expect(!renderer.canUseBeamPrepass(scene: plain, debugView: .steps, width: 256, height: 256))
        #expect(!renderer.canUseBeamPrepass(scene: plain, debugView: .focusProbe, width: 256, height: 256))
        #expect(!renderer.canUseBeamPrepass(scene: plain, debugView: .shaded, width: 32, height: 32))

        var dof = plain
        dof.lens.aperture = 0.02
        #expect(!renderer.canUseBeamPrepass(scene: dof, debugView: .shaded, width: 256, height: 256))

        var sphereFold = plain
        sphereFold.fractal.sphereFold = true
        #expect(!renderer.canUseBeamPrepass(scene: sphereFold, debugView: .shaded, width: 256, height: 256))

        var mirrored = plain
        mirrored.fractal.warp.repeatMode = .mirror
        #expect(renderer.canUseBeamPrepass(scene: mirrored, debugView: .shaded, width: 256, height: 256))
    }

    @Test func beamDepthNeverExceedsUnbeamedPrimaryHit() throws {
        let renderer = ReferenceImageTests.renderer
        var mirrorLandscape = SceneModel()
        mirrorLandscape.fractal.warp.repeatMode = .mirror
        mirrorLandscape.fractal.warp.repeatSpacing = [4.5, 4.5, 4.5]
        mirrorLandscape.camera.distance *= 2.4
        mirrorLandscape.camera.pitch = 25

        // `focusProbe` reports the nearest of fractal and ground, while `beamPrepass` tracks the
        // fractal alone, so every test scene below keeps the ground off.
        let scenes: [(String, SceneModel, Int, Int)] = [
            ("reference", ReferenceImageTests.scene, 200, 150),
            ("cavern", try SceneModel.builtInPreset("Bioluminescent Cavern"), 160, 100),
            ("mirror landscape", mirrorLandscape, 160, 100),
        ]

        for (label, scene, width, height) in scenes {
            let blockSize = Renderer.beamBlockSize
            let bw = (width + blockSize - 1) / blockSize
            let bh = (height + blockSize - 1) / blockSize
            let beam = try #require(renderer.device.makeTexture2D(
                .r32Float, width: bw, height: bh, usage: [.shaderRead, .shaderWrite], storageMode: .shared))
            let unbeamed = renderer.makeAccumulation(width: width, height: height, storageMode: .shared)
            let cb = try #require(renderer.commandQueue.makeCommandBuffer())
            renderer.encodeBeamPrepass(into: beam, width: width, height: height, on: cb, scene: scene)
            renderer.encodeSample(into: unbeamed, sampleIndex: 0, on: cb, scene: scene,
                                  debugView: .focusProbe, beamDepth: nil)
            cb.commit()
            cb.waitUntilCompleted()
            #expect(cb.status == .completed, "the GPU job failed: \(String(describing: cb.error))")

            var beamValues = [Float](repeating: 0, count: bw * bh)
            beam.getBytes(&beamValues, bytesPerRow: bw * 4,
                          from: MTLRegionMake2D(0, 0, bw, bh), mipmapLevel: 0)
            var hitValues = [Float](repeating: 0, count: width * height * 4)
            unbeamed.getBytes(&hitValues, bytesPerRow: width * 16,
                              from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)

            var overshoots = 0
            var advancedBlocks = 0
            for value in beamValues where value > 0 && value < 1e20 { advancedBlocks += 1 }
            for y in 0..<height {
                for x in 0..<width {
                    let tHit = hitValues[(y * width + x) * 4]
                    guard tHit > 0 else { continue }
                    let tBeam = beamValues[(y / blockSize) * bw + (x / blockSize)]
                    if tBeam > tHit { overshoots += 1 }
                }
            }
            #expect(overshoots == 0, "\(label): \(overshoots) pixels had tBeam > unbeamed hit distance")
            #expect(advancedBlocks > 0, "\(label): beam prepass did not advance any coarse blocks")
        }

        // Camera inside a solid box must leave every block at tBeam == 0 so `startedInside` fires.
        var insideBox = SceneModel()
        insideBox.fractal.iterations = 0
        insideBox.fractal.shape = BaseShape(kind: .box, size: 1.0)
        insideBox.camera = OrbitCamera(target: [0, 0, 0], distance: 0.2, yaw: 0, pitch: 0, fieldOfView: 45)
        let blockSize = Renderer.beamBlockSize
        let bw = (64 + blockSize - 1) / blockSize
        let bh = (64 + blockSize - 1) / blockSize
        let insideBeam = try #require(renderer.device.makeTexture2D(
            .r32Float, width: bw, height: bh, usage: [.shaderRead, .shaderWrite], storageMode: .shared))
        // Filled with another value first: a new texture reads as zeros, so a prepass that
        // wrote nothing would pass as one that wrote 0 everywhere.
        let unwritten = [Float](repeating: 7, count: bw * bh)
        insideBeam.replace(region: MTLRegionMake2D(0, 0, bw, bh), mipmapLevel: 0, withBytes: unwritten, bytesPerRow: bw * 4)
        let cb = try #require(renderer.commandQueue.makeCommandBuffer())
        renderer.encodeBeamPrepass(into: insideBeam, width: 64, height: 64, on: cb, scene: insideBox)
        cb.commit()
        cb.waitUntilCompleted()
        #expect(cb.status == .completed, "the GPU job failed: \(String(describing: cb.error))")
        var insideValues = [Float](repeating: -1, count: bw * bh)
        insideBeam.getBytes(&insideValues, bytesPerRow: bw * 4,
                            from: MTLRegionMake2D(0, 0, bw, bh), mipmapLevel: 0)
        #expect(insideValues.allSatisfy { $0 == 0 }, "camera inside shape must leave beamDepth == 0")
    }
}
