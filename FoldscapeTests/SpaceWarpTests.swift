import Foundation
import Metal
import simd
import Testing
@testable import Foldscape

/// Step 60: Space warps & infinite spatial mirroring (off-center sphere inversion, global Twist
/// & Bend, and infinite Mirror / Tile domain repetition with max march distance).
@Suite(.tags(.model))
struct SpaceWarpModelTests {
    @Test func defaultsAreOffAndDoNotActivateSpaceWarpPipeline() {
        let fractal = Fractal()
        #expect(!fractal.warp.isActive)
        #expect(!fractal.warp.isTiled)
        #expect(!fractal.usesSpaceWarp)
        #expect(!fractal.isUnbounded)
        #expect(!PipelineKey(for: fractal).spaceWarp)
    }

    @Test func decodingMissingWarpKeepsDefaultsAndClampsOutOfRangeValues() throws {
        let json = """
        {"iterations": 6, "warp": {
            "inversionEnabled": true,
            "inversionCenter": [99, -99, 1],
            "inversionRadius": -5,
            "twist": 999,
            "bend": -999,
            "repeatMode": "mirror",
            "repeatSpacing": [0.01, 999, 4],
            "maxMarchDistance": 0.1
        }}
        """
        let decoded = try JSONDecoder().decode(Fractal.self, from: Data(json.utf8)).clamped()
        #expect(decoded.warp.inversionCenter == [20, -20, 1])
        #expect(decoded.warp.inversionRadius == SpaceWarp.inversionRadiusRange.lowerBound)
        #expect(decoded.warp.twist == SpaceWarp.twistRange.upperBound)
        #expect(decoded.warp.bend == SpaceWarp.bendRange.lowerBound)
        #expect(decoded.warp.repeatSpacing == [SpaceWarp.repeatSpacingRange.lowerBound,
                                               SpaceWarp.repeatSpacingRange.upperBound, 4])
        #expect(decoded.warp.maxMarchDistance == SpaceWarp.maxMarchDistanceRange.lowerBound)

        let olderJSON = #"{"iterations": 8}"#
        let older = try JSONDecoder().decode(Fractal.self, from: Data(olderJSON.utf8)).clamped()
        #expect(older.warp == SpaceWarp())

        let unknownEnumJSON = #"{"warp": {"warpAxis": "w", "repeatMode": "hexagonal"}}"#
        let unknownEnum = try JSONDecoder().decode(Fractal.self, from: Data(unknownEnumJSON.utf8)).clamped()
        #expect(unknownEnum.warp.warpAxis == .y)
        #expect(unknownEnum.warp.repeatMode == .off)
    }

    @Test func repeatWithNoAxesCheckedStaysInactiveAndBounded() {
        var fractal = Fractal()
        fractal.warp.repeatMode = .mirror
        fractal.warp.repeatX = false
        fractal.warp.repeatY = false
        fractal.warp.repeatZ = false
        #expect(!fractal.warp.isTiled)
        #expect(!fractal.warp.isActive)
        #expect(!fractal.isUnbounded)
    }

    @Test func blendingIsSymmetricAndRetainsActiveAxisWhenBlendingFromZero() {
        let off = SpaceWarp()
        var active = SpaceWarp()
        active.twist = 60
        active.bend = -30
        active.warpAxis = .x
        active.maxMarchDistance = 120
        let mid = SpaceWarp.blend(off, active, 0.5)
        #expect(mid.warpAxis == .x)
        #expect(abs(mid.twist - 30) < 1e-9)
        #expect(abs(mid.bend - (-15)) < 1e-9)
        #expect(abs(mid.maxMarchDistance - (60.0 * 120.0).squareRoot()) < 1e-9)

        let swapped = SpaceWarp.blend(active, off, 0.5)
        #expect(swapped.warpAxis == .x)
        #expect(abs(swapped.twist - mid.twist) < 1e-9)
        #expect(abs(swapped.bend - mid.bend) < 1e-9)
        #expect(abs(swapped.maxMarchDistance - mid.maxMarchDistance) < 1e-9)

        // A side with `repeatMode != .off` but all axis checkboxes off (`!isTiled`) must not
        // pollute an actually tiled end's spacing.
        var inactiveRepeat = SpaceWarp()
        inactiveRepeat.repeatMode = .mirror
        inactiveRepeat.repeatX = false; inactiveRepeat.repeatY = false; inactiveRepeat.repeatZ = false
        inactiveRepeat.repeatSpacing = [10, 10, 10]
        var activeRepeat = SpaceWarp()
        activeRepeat.repeatMode = .mirror
        activeRepeat.repeatSpacing = [3, 3, 3]
        #expect(SpaceWarp.blend(inactiveRepeat, activeRepeat, 0.5).repeatSpacing == [3, 3, 3])
    }

    @Test func inspectorStatusSummarizesActiveWarpsQuietly() {
        #expect(InspectorStatus.spaceWarp(SpaceWarp()) == nil)
        var w = SpaceWarp()
        w.inversionEnabled = true
        #expect(InspectorStatus.spaceWarp(w) == "Invert")
        w.twist = 40
        w.repeatMode = .mirror
        #expect(InspectorStatus.spaceWarp(w) == "Invert · Twist · Mirror XZ")
        w.repeatMode = .tile
        w.repeatY = true
        #expect(InspectorStatus.spaceWarp(w) == "Invert · Twist · Tile XYZ")
    }
}

@Suite(.tags(.gpu))
@MainActor
struct SpaceWarpGPUTests {
    @Test func sphereInversionTwistBendAndTilingEachAlterTheRenderedShape() {
        let base = SceneModel()
        let baseImage = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 96, height: 64, samples: 4, scene: base, debugView: .shaded))

        var pulledBackBase = base
        pulledBackBase.camera.distance *= 2.5
        pulledBackBase.camera.pitch = 25
        let pulledBackImage = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 96, height: 64, samples: 4, scene: pulledBackBase, debugView: .shaded))

        var inverted = base
        inverted.fractal.warp.inversionEnabled = true

        var twisted = base
        twisted.fractal.warp.twist = 60

        var bent = base
        bent.fractal.warp.bend = 30

        var mirrored = pulledBackBase
        mirrored.fractal.warp.repeatMode = .mirror

        var tiled = pulledBackBase
        tiled.fractal.warp.repeatMode = .tile

        for (label, scene, reference) in [
            ("inversion", inverted, baseImage),
            ("twist", twisted, baseImage),
            ("bend", bent, baseImage),
            ("mirror", mirrored, pulledBackImage),
            ("tile", tiled, pulledBackImage),
        ] {
            let rendered = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
                width: 96, height: 64, samples: 4, scene: scene, debugView: .shaded))
            let diff = ImageComparison(reference, rendered).meanDifference
            #expect(diff > 2.0, "\(label) should visibly change the rendered scene (diff \(diff))")
        }
    }

    @Test func mirrorAndTileProduceDistinctImagesOnAsymmetricFractals() {
        var mirror = SceneModel()
        mirror.fractal.preTransform.rotation = [22, 18, 10]
        mirror.fractal.warp.repeatMode = .mirror
        mirror.fractal.warp.repeatSpacing = [4.5, 4.5, 4.5]
        mirror.camera.distance *= 2.4
        mirror.camera.pitch = 25

        var tile = mirror
        tile.fractal.warp.repeatMode = .tile

        let mirrorImg = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 96, height: 64, samples: 4, scene: mirror, debugView: .shaded))
        let tileImg = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 96, height: 64, samples: 4, scene: tile, debugView: .shaded))
        let diff = ImageComparison(mirrorImg, tileImg).meanDifference
        #expect(diff > 1.0, "Mirror and Tile should differ on an asymmetric fractal (diff \(diff))")
    }

    @Test func rayAimedThroughInversionCenterDoesNotHitPhantomSingularity() async {
        // Aim a camera ray straight through inversionCenter = (0, 0, 0) from inside the empty hole
        // ball (`rMin = R² / B ≈ 4 / 1.78 ≈ 2.24`). The ray must pass cleanly through the center at
        // t = 0.4 without hitting a phantom singularity dot (any hit must lie beyond the hole ball).
        var scene = SceneModel()
        scene.fractal.warp.inversionEnabled = true
        scene.fractal.warp.inversionCenter = [0, 0, 0]
        scene.fractal.warp.inversionRadius = 2.0
        scene.camera = OrbitCamera(target: [0, 0, 0], distance: 0.4, yaw: 0, pitch: 0, fieldOfView: 45)
        let inside = await ReferenceImageTests.renderer.isCameraInside(scene: scene)
        #expect(!inside, "Camera inside the empty hole ball around inversionCenter should be outside the fractal")
        let probe = await ReferenceImageTests.renderer.probePicture(
            scene: scene, camera: scene.camera, width: 1, height: 1,
            detailHeight: ThumbnailRenderer.detailHeight)
        #expect(!probe.startedInside && !probe.probeFailed)
        if let hit = probe.hits.first {
            let hitDistance = simd_length(hit - scene.camera.position)
            let rMin = 4.0 / scene.fractal.unwarpedEstimatedBoundingRadius
            #expect(hitDistance > scene.camera.distance + rMin * 0.9,
                    "Center ray hit phantom singularity at t = \(hitDistance) (expected > \(scene.camera.distance + rMin * 0.9))")
        }
        let values = ReferenceImageTests.renderer.renderAccumulation(
            width: 64, height: 64, samples: 1, scene: scene, debugView: .shaded).rgbaFloats()
        let nonFinite = values.count { !$0.isFinite }
        #expect(nonFinite == 0, "Rendering from near inversionCenter produced \(nonFinite) non-finite floats")
    }

    @Test func boundedSphereInversionCPUBoundingRadiusMatchesGPU() throws {
        let gpu = try BoundingBallTests.GPU()
        var fractal = Fractal()
        fractal.warp.inversionEnabled = true
        fractal.warp.inversionCenter = [0, -2.5, 0]
        fractal.warp.inversionRadius = 1.6
        #expect(!fractal.isUnbounded)
        let function = try gpu.library.makeFunction(name: "boundingRadiusCheck",
                                                    constantValues: PipelineKey(for: fractal).constantValues)
        let pipeline = try gpu.device.makeComputePipelineState(function: function)
        let output = try #require(gpu.device.makeBuffer(length: MemoryLayout<Float>.stride, options: .storageModeShared))
        let commandBuffer = try #require(gpu.queue.makeCommandBuffer())
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
        var uniforms = FractalUniforms(fractal)
        encoder.setComputePipelineState(pipeline)
        encoder.setBytes(&uniforms, length: MemoryLayout<FractalUniforms>.stride, index: 0)
        encoder.setBuffer(output, offset: 0, index: 1)
        encoder.dispatchThreads(MTLSize(width: 1, height: 1, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: 1, height: 1, depth: 1))
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        let gpuRadius = Double(output.contents().bindMemory(to: Float.self, capacity: 1).pointee)
        #expect(abs(fractal.estimatedBoundingRadius - gpuRadius) < 1e-4,
                "CPU estimatedBoundingRadius (\(fractal.estimatedBoundingRadius)) != GPU boundingRadius (\(gpuRadius))")
    }

    /// Randomized CPU↔GPU parity check for `Fractal.estimatedBoundingRadius` and `isUnbounded`
    /// across morphs, negative plane offsets, smooth folds, box/sphere folds, low scales, 4D Slice,
    /// Menger fold, split/rotated mid-fold, Hybrid Schedule, and bounded/unbounded Space Warps.
    @Test func randomFractalsMatchGPUBoundingRadiusAndUnbounded() throws {
        let gpu = try BoundingBallTests.GPU()
        var random = SplitMix64(seed: 6001)
        let detailFolds = IterationSchedule.Fold.allCases
        let repeatModes = SpaceWarp.RepeatMode.allCases
        let baseKinds = BaseShape.Kind.allCases
        let output = try #require(gpu.device.makeBuffer(length: MemoryLayout<SIMD2<Float>>.stride,
                                                        options: .storageModeShared))
        var pipelines: [PipelineKey: MTLComputePipelineState] = [:]
        for trial in 0..<40 {
            var fractal = BoundingBallTests.randomFractal(using: &random)
            if trial % 4 == 0 { fractal.scale = Double.random(in: 1.0...1.09, using: &random) }
            if trial % 3 == 0 {
                for i in fractal.planes.indices {
                    fractal.planes[i].offset = Double.random(in: -0.5...0.3, using: &random)
                }
            }
            if trial % 5 == 0 {
                var other = BaseShape(kind: baseKinds[(trial / 5) % baseKinds.count])
                other.size = Double.random(in: 0.4...1.5, using: &random)
                other.thickness = Double.random(in: 0.1...0.8, using: &random)
                fractal.shapeMorph = ShapeMorph(shape: other, amount: 0.4)
            }
            if trial % 3 == 1 { fractal.foldSmoothness = Double.random(in: 0.05...0.5, using: &random) }
            if trial % 4 == 1 {
                fractal.boxFold = true
                fractal.boxFoldLimit = Double.random(in: 0.5...1.5, using: &random)
            }
            if trial % 5 == 1 { fractal.mengerFold = true }
            if trial % 4 == 2 {
                fractal.foldsTwice = true
                fractal.midFoldSplit = trial % 8 == 2 ? 0 : Int.random(in: 1..<fractal.planes.count, using: &random)
                fractal.shiftBetweenFolds = [
                    Double.random(in: -0.3...0.3, using: &random),
                    Double.random(in: -0.3...0.3, using: &random),
                    Double.random(in: -0.3...0.3, using: &random),
                ]
            }
            if trial % 3 == 2 {
                fractal.slice4D = Slice4D(
                    isEnabled: true,
                    foldAngle: Double.random(in: 0...360, using: &random),
                    sliceW: Double.random(in: -1...1, using: &random),
                    centreW: Double.random(in: 0...1.5, using: &random)
                )
            }
            if trial % 2 == 0 {
                fractal.schedule = IterationSchedule(
                    isEnabled: true,
                    startIteration: Int.random(in: 1...max(1, fractal.iterations - 1), using: &random),
                    fold: detailFolds[trial % detailFolds.count],
                    scale: Double.random(in: 1.0...3.0, using: &random),
                    centre: [
                        Double.random(in: -1.5...1.5, using: &random),
                        Double.random(in: -1.5...1.5, using: &random),
                        Double.random(in: -1.5...1.5, using: &random),
                    ],
                    mengerFold: trial % 4 == 0,
                    boxFold: trial % 6 == 0,
                    sphereFold: false
                )
            }
            if trial % 2 == 1 {
                fractal.warp.inversionEnabled = trial % 4 == 1
                fractal.warp.inversionCenter = [
                    Double.random(in: -4...4, using: &random),
                    Double.random(in: -4...4, using: &random),
                    Double.random(in: -4...4, using: &random),
                ]
                fractal.warp.inversionRadius = Double.random(in: 0.5...3.0, using: &random)
                fractal.warp.repeatMode = repeatModes[(trial / 2) % repeatModes.count]
                fractal.warp.repeatX = trial % 6 != 1
                fractal.warp.repeatY = trial % 10 == 1
                fractal.warp.repeatZ = trial % 8 != 3
                fractal.warp.maxMarchDistance = Double.random(in: 10...120, using: &random)
            }
            fractal = fractal.clamped()

            let key = PipelineKey(for: fractal)
            let pipeline: MTLComputePipelineState
            if let cached = pipelines[key] {
                pipeline = cached
            } else {
                let function = try gpu.library.makeFunction(name: "boundingInfoCheck",
                                                            constantValues: key.constantValues)
                pipeline = try gpu.device.makeComputePipelineState(function: function)
                pipelines[key] = pipeline
            }
            let commandBuffer = try #require(gpu.queue.makeCommandBuffer())
            let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
            var uniforms = FractalUniforms(fractal)
            encoder.setComputePipelineState(pipeline)
            encoder.setBytes(&uniforms, length: MemoryLayout<FractalUniforms>.stride, index: 0)
            encoder.setBuffer(output, offset: 0, index: 1)
            encoder.dispatchThreads(MTLSize(width: 1, height: 1, depth: 1),
                                    threadsPerThreadgroup: MTLSize(width: 1, height: 1, depth: 1))
            encoder.endEncoding()
            commandBuffer.commit()
            commandBuffer.waitUntilCompleted()

            let info = output.contents().bindMemory(to: SIMD2<Float>.self, capacity: 1).pointee
            let gpuRadius = Double(info.x)
            let gpuUnbounded = info.y > 0.5
            #expect(fractal.isUnbounded == gpuUnbounded,
                    "trial \(trial): CPU isUnbounded (\(fractal.isUnbounded)) != GPU (\(gpuUnbounded))")
            #expect(abs(fractal.estimatedBoundingRadius - gpuRadius) < 1e-3 * max(1, gpuRadius),
                    "trial \(trial): CPU estimatedBoundingRadius (\(fractal.estimatedBoundingRadius)) != GPU (\(gpuRadius))")
        }
    }

    @Test func frameShapeAndGetOutStayBoundedOnInfiniteTiledLandscapes() async {
        var scene = SceneModel()
        scene.fractal.warp.repeatMode = .mirror
        scene.fractal.warp.repeatSpacing = [4.5, 4.5, 4.5]
        let framed = await ReferenceImageTests.renderer.frameShape(scene: scene, aspect: 1.5)
        #expect(framed != nil)
        if let framed {
            #expect(framed.distance < 20, "Frame Shape on tiled scene backed off too far: \(framed.distance)")
        }

        // Start inside the central tile and ensure Get Out backs out cleanly without flying past maxMarchDistance.
        scene.camera.distance = 0.01
        let backedOut = await ReferenceImageTests.renderer.getOut(scene: scene)
        #expect(backedOut != nil)
        if let backedOut {
            #expect(backedOut.distance < 20, "Get Out on tiled scene backed off too far: \(backedOut.distance)")
            var after = scene
            after.camera = backedOut
            let stillInside = await ReferenceImageTests.renderer.isCameraInside(scene: after)
            #expect(!stillInside, "Get Out on tiled scene should leave camera outside the solid")
        }
    }

    @Test func spaceWarpsComposeCleanlyWith4DSliceMengerAndCutout() {
        var scene = SceneModel()
        scene.fractal.mengerFold = true
        scene.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 45)
        scene.fractal.cutout.kind = .slice
        scene.fractal.warp.inversionEnabled = true
        scene.fractal.warp.twist = 30
        scene.fractal.warp.bend = 15
        scene.fractal.warp.repeatMode = .mirror
        scene.fractal.warp.repeatSpacing = [5, 5, 5]
        let values = ReferenceImageTests.renderer.renderAccumulation(
            width: 64, height: 48, samples: 2, scene: scene, debugView: .shaded).rgbaFloats()
        let nonFinite = values.count { !$0.isFinite }
        #expect(nonFinite == 0, "Composed 4D + Menger + Cutout + SpaceWarp produced \(nonFinite) non-finite floats")
    }
}
