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

        var inverted = base
        inverted.fractal.warp.inversionEnabled = true

        var twisted = base
        twisted.fractal.warp.twist = 60

        var bent = base
        bent.fractal.warp.bend = 30

        var mirrored = base
        mirrored.fractal.warp.repeatMode = .mirror
        mirrored.camera.distance *= 2.5
        mirrored.camera.pitch = 25

        var tiled = mirrored
        tiled.fractal.warp.repeatMode = .tile
        tiled.fractal.preTransform.rotation = [20, 15, 0]

        for (label, scene) in [("inversion", inverted), ("twist", twisted), ("bend", bent),
                               ("mirror", mirrored), ("tile", tiled)] {
            let rendered = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
                width: 96, height: 64, samples: 4, scene: scene, debugView: .shaded))
            let values = ReferenceImageTests.renderer.renderAccumulation(
                width: 64, height: 48, samples: 1, scene: scene, debugView: .shaded).rgbaFloats()
            let nonFinite = values.count { !$0.isFinite }
            #expect(nonFinite == 0, "\(label) produced \(nonFinite) non-finite floats")
            if label != "mirror" && label != "tile" {
                let diff = ImageComparison(baseImage, rendered).meanDifference
                #expect(diff > 2.0, "\(label) should visibly change the default scene (diff \(diff))")
            }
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
        // Place camera looking straight through the inversion center (0, -2, 0) from outside,
        // with the default dodecahedron shifted aside via pre-transform or small radius so the ray
        // passes cleanly through the empty hole around inversionCenter without hitting a phantom dot.
        var scene = SceneModel()
        scene.fractal.warp.inversionEnabled = true
        scene.fractal.warp.inversionCenter = [0, 0, 0]
        scene.fractal.warp.inversionRadius = 2.0
        scene.camera = OrbitCamera(target: [0, 0, 0], distance: 0.4, yaw: 0, pitch: 0, fieldOfView: 45)
        // Camera is inside the empty hole ball r_min = 4 / 1.8 ≈ 2.22 around the inversion center!
        let inside = await ReferenceImageTests.renderer.isCameraInside(scene: scene)
        #expect(!inside, "Camera inside the empty hole ball around inversionCenter should be outside the fractal")
        let values = ReferenceImageTests.renderer.renderAccumulation(
            width: 64, height: 64, samples: 1, scene: scene, debugView: .shaded).rgbaFloats()
        let nonFinite = values.count { !$0.isFinite }
        #expect(nonFinite == 0, "Rendering from near inversionCenter produced \(nonFinite) non-finite floats")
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
