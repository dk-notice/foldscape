import Foundation
import simd
import Testing
@testable import Foldscape

/// Geode cutout (step 54): post-iteration Slice and Sphere cavity cutouts (`Fractal.cutout`).
/// Guards decoding defaults, clamping, Flip / Face Camera / Scoop Front helpers, Mutation
/// preservation, pop-free Swap-symmetric Mixer/Timeline blending, pipeline gating, bit-identity
/// when off, and GPU geometry / cross-section normals / emissive interior exposure.
nonisolated struct CutoutTests {
    // MARK: Model & helpers

    @Test(.tags(.model)) func missingOrUnknownCutoutDecodesAsOff() throws {
        let missing = try JSONDecoder().decode(Fractal.self, from: Data(#"{"iterations": 8, "scale": 2.0}"#.utf8))
        #expect(missing.cutout == Cutout())
        #expect(missing.cutout.kind == .off)

        let unknown = try JSONDecoder().decode(Cutout.self, from: Data(#"{"kind": "pyramid", "offset": 0.4}"#.utf8))
        #expect(unknown.kind == .off)
        #expect(unknown.offset == 0.4)
    }

    @Test(.tags(.model)) func clampingWrapsAzimuthAndBoundsRanges() {
        let raw = Cutout(kind: .slice, azimuth: 270, elevation: 120, offset: -99,
                         center: [50, -50, .nan], radius: -3)
        let clamped = raw.clamped()
        #expect(abs(clamped.azimuth - (-90)) < 1e-12)
        #expect(clamped.elevation == Cutout.elevationRange.upperBound)
        #expect(clamped.offset == Cutout.offsetRange.lowerBound)
        #expect(clamped.center.x == Cutout.centerRange.upperBound)
        #expect(clamped.center.y == Cutout.centerRange.lowerBound)
        #expect(clamped.center.z == Cutout.centerRange.lowerBound)
        #expect(clamped.radius == 0)

        let nanAzimuth = Cutout(azimuth: .nan).clamped()
        #expect(nanAzimuth.azimuth == 0)
    }

    @Test(.tags(.model)) func flippedReversesNormalAndOffset() {
        let original = Cutout(kind: .slice, azimuth: 35, elevation: 25, offset: 0.45)
        let flipped = original.flipped()
        #expect(simd_length(flipped.normal + original.normal) < 1e-12)
        #expect(abs(flipped.offset + original.offset) < 1e-12)
        let roundTrip = flipped.flipped()
        #expect(simd_length(roundTrip.normal - original.normal) < 1e-12)
        #expect(abs(roundTrip.offset - original.offset) < 1e-12)
    }

    @Test(.tags(.model)) func faceCameraAndScoopFrontRespectPlacementRotation() {
        let camera = OrbitCamera(target: .zero, distance: 5, yaw: 0, pitch: 0, fieldOfView: 42)
        // Camera is on +z; turning the fractal +90° about y maps fractal +x to world +z (so world +z is fractal −x).
        let placement = Placement(position: .zero, rotation: [0, 90, 0], size: 1)
        let expectedLocal = Rotation.matrix(degrees: placement.rotation).transpose * SIMD3<Double>(0, 0, 1)

        let aimed = Cutout(kind: .slice).facingCamera(camera, placement: placement)
        #expect(simd_length(aimed.normal - expectedLocal) < 1e-12)

        let scooped = Cutout(kind: .sphere).scoopingFront(of: Fractal(), camera: camera, placement: placement)
        #expect(simd_dot(simd_normalize(scooped.center), expectedLocal) > 0.999)
        #expect(simd_length(scooped.center) > 0.5)
    }

    @Test(.tags(.model)) func mutationLeavesUncutScenesAloneAndNudgesActiveCutouts() {
        let uncut = SceneModel()
        for strength in Mutation.Strength.allCases {
            for seed: UInt64 in 1...8 {
                let mutated = Mutation.apply(.shape, strength: strength, to: uncut, seed: seed)
                #expect(mutated.fractal.cutout == uncut.fractal.cutout)
            }
        }

        let strengthFactors: [(Mutation.Strength, Double)] = [(.gentle, 0.35), (.medium, 0.75), (.wild, 1.5)]

        var sliced = SceneModel()
        sliced.fractal.cutout = Cutout(kind: .slice, azimuth: 10, elevation: 15, offset: 0)
        for (strength, k) in strengthFactors {
            var offsetChanged = false, azimuthChanged = false, elevationChanged = false
            for seed: UInt64 in 1...16 {
                let c = Mutation.apply(.shape, strength: strength, to: sliced, seed: seed).fractal.cutout
                #expect(c.kind == .slice)
                #expect((-1.5...1.5).contains(c.offset), "\(strength) seed \(seed): offset \(c.offset) outside band")
                #expect(abs(c.offset - sliced.fractal.cutout.offset) <= 0.35 * k + 1e-9)
                if c.offset != sliced.fractal.cutout.offset { offsetChanged = true }
                if strength == .gentle {
                    #expect(c.azimuth == sliced.fractal.cutout.azimuth)
                    #expect(c.elevation == sliced.fractal.cutout.elevation)
                } else {
                    #expect(Cutout.azimuthRange.contains(c.azimuth))
                    #expect(Cutout.elevationRange.contains(c.elevation))
                    let azDelta = abs(Cutout.wrappedAzimuth(c.azimuth - sliced.fractal.cutout.azimuth))
                    #expect(azDelta <= 18 * k + 1e-9, "\(strength) seed \(seed): azimuth moved by \(azDelta)")
                    #expect(abs(c.elevation - sliced.fractal.cutout.elevation) <= 12 * k + 1e-9)
                    if c.azimuth != sliced.fractal.cutout.azimuth { azimuthChanged = true }
                    if c.elevation != sliced.fractal.cutout.elevation { elevationChanged = true }
                }
            }
            #expect(offsetChanged, "\(strength): slice offset never moved across 16 seeds")
            if strength != .gentle {
                #expect(azimuthChanged && elevationChanged, "\(strength): slice angles never moved across 16 seeds")
            }
        }

        var scooped = SceneModel()
        scooped.fractal.cutout = Cutout(kind: .sphere, center: [0.2, -0.3, 0.1], radius: 1.0)
        for (strength, k) in strengthFactors {
            var radiusChanged = false, centerChanged = false
            let minRatio = exp(-0.18 * k) - 1e-9
            let maxRatio = exp(0.18 * k) + 1e-9
            for seed: UInt64 in 1...16 {
                let c = Mutation.apply(.shape, strength: strength, to: scooped, seed: seed).fractal.cutout
                #expect(c.kind == .sphere)
                #expect((0.25...2.2).contains(c.radius), "\(strength) seed \(seed): radius \(c.radius) outside band")
                let ratio = c.radius / scooped.fractal.cutout.radius
                #expect(ratio >= minRatio && ratio <= maxRatio, "\(strength) seed \(seed): radius ratio \(ratio) exceeded step")
                if c.radius != scooped.fractal.cutout.radius { radiusChanged = true }
                let delta = c.center - scooped.fractal.cutout.center
                for coord in [c.center.x, c.center.y, c.center.z] {
                    #expect((-2.0...2.0).contains(coord))
                }
                for step in [abs(delta.x), abs(delta.y), abs(delta.z)] {
                    #expect(step <= 0.2 * k + 1e-9, "\(strength) seed \(seed): center moved by \(step)")
                }
                if c.center != scooped.fractal.cutout.center { centerChanged = true }
            }
            #expect(radiusChanged && centerChanged, "\(strength): sphere cutout never moved across 16 seeds")
        }
    }

    // MARK: Blending & Swap symmetry

    /// Step 69b-2: a Slice going out parks where it cuts nothing of the *blend's* shape. A shape
    /// with a slice against an endless (Repeat) one is endless itself from halfway on, with a
    /// Max distance between the two ends', so the ends' own clearances can both fall short: the
    /// slice then cut the far copies on one side for the rest of the blend.
    @Test(.tags(.model)) func aSliceLeavingForAnEndlessShapeParksPastItsReach() {
        var sliced = Fractal()
        sliced.warp.maxMarchDistance = 200       // stored, unused: the shape has an end
        sliced.cutout = Cutout(kind: .slice, azimuth: 30, elevation: 15, offset: 0)
        var endless = Fractal()
        endless.warp.repeatMode = .mirror
        endless.warp.maxMarchDistance = 20
        #expect(endless.isUnbounded && !sliced.isUnbounded)

        for t in [0.51, 0.75, 0.95] {
            let mix = Fractal.blend(sliced, endless, t)
            let swapped = Fractal.blend(endless, sliced, 1 - t)
            #expect(mix.isUnbounded)
            // Half way out or more, the plane is past what a ray from the middle can reach.
            #expect(mix.cutout.offset >= mix.warp.maxMarchDistance,
                    "at \(t) the slice at \(mix.cutout.offset) still cuts copies within \(mix.warp.maxMarchDistance)")
            #expect(abs(mix.cutout.offset - swapped.cutout.offset) < 1e-9)
        }
    }

    @Test(.tags(.model)) func offToSphereGrowsRadiusWithoutPoppingAndSwapsSymmetrically() {
        let a = Fractal()
        var b = Fractal()
        b.cutout = Cutout(kind: .sphere, center: [-0.5, 0.3, -0.4], radius: 1.2)

        for t in [0.25, 0.5, 0.75] {
            let forward = Fractal.blend(a, b, t).cutout
            let swapped = Fractal.blend(b, a, 1 - t).cutout
            #expect(forward.kind == .sphere && swapped.kind == .sphere)
            #expect(abs(forward.radius - b.cutout.radius * t) < 1e-12)
            #expect(abs(forward.radius - swapped.radius) < 1e-12)
            #expect(forward.center == b.cutout.center && swapped.center == b.cutout.center)
        }
    }

    @Test(.tags(.model)) func offToSliceSweepsFromBoundingBallAndSwapsSymmetrically() {
        let a = Fractal()
        var b = Fractal()
        b.cutout = Cutout(kind: .slice, azimuth: 30, elevation: 15, offset: -0.2)

        let early = Fractal.blend(a, b, 0.25).cutout
        let mid = Fractal.blend(a, b, 0.5).cutout
        let late = Fractal.blend(a, b, 0.75).cutout
        #expect(early.kind == .slice && mid.kind == .slice && late.kind == .slice)
        // Sweeps monotonically inward from outside the bounding ball down to b.offset.
        #expect(early.offset > mid.offset && mid.offset > late.offset && late.offset > b.cutout.offset)
        #expect(early.azimuth == b.cutout.azimuth && early.elevation == b.cutout.elevation)

        for t in [0.25, 0.5, 0.75] {
            let forward = Fractal.blend(a, b, t).cutout
            let swapped = Fractal.blend(b, a, 1 - t).cutout
            #expect(forward.kind == swapped.kind)
            #expect(abs(forward.offset - swapped.offset) < 1e-12)
            #expect(abs(forward.azimuth - swapped.azimuth) < 1e-12)
            #expect(abs(forward.elevation - swapped.elevation) < 1e-12)
        }
    }

    /// A tiled shape goes on far beyond one copy's bounding ball: a slice only just coming in must
    /// not take every copy in front of it at once. Keep Mix there keeps the picture.
    @MainActor
    @Test(.tags(.gpu)) func sliceComesInFromBeyondATiledShape() {
        var tiled = SceneModel()
        tiled.fractal.iterations = 5
        tiled.fractal.warp.repeatMode = .mirror
        var sliced = tiled
        sliced.fractal.cutout = Cutout(kind: .slice, azimuth: -126, elevation: 0, offset: 0)
        func picture(_ fractal: Fractal) -> PixelImage {
            var scene = tiled
            scene.fractal = fractal
            return PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
                width: 160, height: 120, samples: 1, scene: scene, debugView: .normals))
        }
        let whole = picture(tiled.fractal)
        #expect(ImageComparison(picture(sliced.fractal), whole).noticeableShare > 0.1)
        for early in [Fractal.blend(tiled.fractal, sliced.fractal, 0.001), Fractal.blend(sliced.fractal, tiled.fractal, 0.999)] {
            #expect(early.cutout.kind == .slice && early.cutout.offset > tiled.fractal.warp.maxMarchDistance)
            #expect(early.clamped().cutout == early.cutout)
            let comparison = ImageComparison(picture(early), whole)
            #expect(comparison.isWithinTolerance, "mean \(comparison.meanDifference), share \(comparison.noticeableShare)")
        }
    }

    @Test(.tags(.model)) func sliceToSphereRetractsThroughIntactAtHalfwayAndSwapsSymmetrically() {
        var a = Fractal()
        a.cutout = Cutout(kind: .slice, azimuth: 10, elevation: 5, offset: 0)
        var b = Fractal()
        b.cutout = Cutout(kind: .sphere, center: [0.2, 0.1, -0.3], radius: 1.4)

        let q1 = Fractal.blend(a, b, 0.25).cutout
        let q3 = Fractal.blend(a, b, 0.75).cutout
        #expect(q1.kind == .slice && q1.offset > a.cutout.offset)
        #expect(q3.kind == .sphere && abs(q3.radius - b.cutout.radius * 0.5) < 1e-12)

        for t in [0.2, 0.4, 0.6, 0.8] {
            let forward = Fractal.blend(a, b, t).cutout
            let swapped = Fractal.blend(b, a, 1 - t).cutout
            #expect(forward.kind == swapped.kind)
            #expect(abs(forward.offset - swapped.offset) < 1e-12)
            #expect(abs(forward.radius - swapped.radius) < 1e-12)
        }
    }

    // MARK: GPU pipeline, bit-identity & geometry

    @MainActor
    @Test(.tags(.gpu)) func offCutoutUsesUncutPipelineAndMatchesDefaultBitForBit() {
        let base = SceneModel()
        var offWithEditedValues = base
        offWithEditedValues.fractal.cutout = Cutout(kind: .off, azimuth: 45, elevation: -30, offset: 0.7,
                                                    center: [0.5, -0.5, 0.2], radius: 1.9)
        var sliced = base
        sliced.fractal.cutout.kind = .slice

        #expect(PipelineKey(for: base.fractal).cutout == false)
        #expect(PipelineKey(for: offWithEditedValues.fractal).cutout == false)
        #expect(PipelineKey(for: sliced.fractal).cutout == true)

        let a = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 64, height: 48, samples: 8, scene: base, debugView: .shaded))
        let b = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 64, height: 48, samples: 8, scene: offWithEditedValues, debugView: .shaded))
        #expect(a.bytes == b.bytes)
    }

    @MainActor
    @Test(.tags(.gpu)) func sliceRemovesFrontHalfAndExposesFlatNormal() async throws {
        // Camera on +z at distance 5 looking at the unit box (half-side 1: front face at z = +1).
        var scene = SceneModel(camera: OrbitCamera(target: .zero, distance: 5, yaw: 0, pitch: 0, fieldOfView: 42),
                               fractal: FurnaceTests.box)
        let uncutPic = await ReferenceImageTests.renderer.probePicture(
            scene: scene, camera: scene.camera, width: 3, height: 3, detailHeight: ThumbnailRenderer.detailHeight)
        let uncutCenter = try #require(uncutPic.hits.first { abs($0.x) < 0.1 && abs($0.y) < 0.1 })
        #expect(abs(uncutCenter.z - 1.0) < 0.02, "uncut front face should lie at z = 1, got \(uncutCenter.z)")

        // Slice at z <= 0 facing +z: front half removed, new exposed flat face at z = 0 with normal (0, 0, +1).
        scene.fractal.cutout = Cutout(kind: .slice, azimuth: 0, elevation: 0, offset: 0)
        let slicedPic = await ReferenceImageTests.renderer.probePicture(
            scene: scene, camera: scene.camera, width: 3, height: 3, detailHeight: ThumbnailRenderer.detailHeight)
        let slicedCenter = try #require(slicedPic.hits.first { abs($0.x) < 0.1 && abs($0.y) < 0.1 })
        #expect(abs(slicedCenter.z) < 0.02, "sliced face should lie at z = 0, got \(slicedCenter.z)")

        // Normals debug view at centre pixel (BGRA byte order): (0, 0, +1) encodes as RGB (128, 128, 255).
        let normals = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 33, height: 33, samples: 1, scene: scene, debugView: .normals))
        let offset = (16 * 33 + 16) * 4
        let b = normals.bytes[offset], g = normals.bytes[offset + 1], r = normals.bytes[offset + 2]
        #expect(abs(Int(r) - 128) <= 4 && abs(Int(g) - 128) <= 4 && b >= 250,
                "expected flat +z normal (128, 128, 255), got (\(r), \(g), \(b))")
    }

    @MainActor
    @Test(.tags(.gpu)) func sphereScoopCarvesConcaveBowlAndZeroRadiusMatchesUncut() async throws {
        var scene = SceneModel(camera: OrbitCamera(target: .zero, distance: 5, yaw: 0, pitch: 0, fieldOfView: 42),
                               fractal: FurnaceTests.box)
        // Scoop a sphere of radius 0.5 centred on the front face (0, 0, 1): the back of the bowl sits at z = 0.5.
        scene.fractal.cutout = Cutout(kind: .sphere, center: [0, 0, 1], radius: 0.5)
        let scoopedPic = await ReferenceImageTests.renderer.probePicture(
            scene: scene, camera: scene.camera, width: 3, height: 3, detailHeight: ThumbnailRenderer.detailHeight)
        let bowlCenter = try #require(scoopedPic.hits.first { abs($0.x) < 0.1 && abs($0.y) < 0.1 })
        #expect(abs(bowlCenter.z - 0.5) < 0.02, "sphere bowl back wall should lie at z = 0.5, got \(bowlCenter.z)")

        // Radius 0 removes nothing: front face returns to z = 1.0 with no pinhole at the centre.
        scene.fractal.cutout.radius = 0
        let zeroPic = await ReferenceImageTests.renderer.probePicture(
            scene: scene, camera: scene.camera, width: 3, height: 3, detailHeight: ThumbnailRenderer.detailHeight)
        let zeroCenter = try #require(zeroPic.hits.first { abs($0.x) < 0.1 && abs($0.y) < 0.1 })
        #expect(abs(zeroCenter.z - 1.0) < 0.02, "radius 0 should leave front face at z = 1, got \(zeroCenter.z)")
    }

    @MainActor
    @Test(.tags(.gpu)) func sliceExposesEmissiveInteriorLightAndStaysFinite() throws {
        var geode = PresetStudioSheets.obsidianGeodeCandidates()[1].1
        try #require(geode.material.hasActiveEmission)
        let uncutImage = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 96, height: 64, samples: 16, scene: geode, debugView: .shaded))

        geode.fractal.cutout = Cutout(kind: .slice, azimuth: -126, elevation: 22, offset: 0)
        let slicedAccum = ReferenceImageTests.renderer.renderAccumulation(
            width: 96, height: 64, samples: 16, scene: geode, debugView: .shaded)
        let nonFinite = slicedAccum.rgbaFloats().count { !$0.isFinite }
        #expect(nonFinite == 0, "\(nonFinite) non-finite floats in sliced emissive geode render")

        let slicedImage = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 96, height: 64, samples: 16, scene: geode, debugView: .shaded))
        let diff = ImageComparison(uncutImage, slicedImage)
        #expect(diff.meanDifference > 4.0, "expected slicing Obsidian Geode to visibly expose its interior (mean diff \(diff.meanDifference))")

        // Turn off external light (sun, sky, extra lights) so only emissive interior light remains:
        // slicing the geode open must expose brighter emissive interior glow than the closed shell.
        var darkUncut = PresetStudioSheets.obsidianGeodeCandidates()[1].1
        darkUncut.lighting.sunBrightness = 0
        darkUncut.lighting.skyBrightness = 0
        darkUncut.lighting.lights = []
        var darkSliced = darkUncut
        darkSliced.fractal.cutout = geode.fractal.cutout

        let uncutEmission = ReferenceImageTests.renderer.renderAccumulation(
            width: 96, height: 64, samples: 16, scene: darkUncut, debugView: .shaded
        ).averageBrightness(samples: 16)
        let slicedEmission = ReferenceImageTests.renderer.renderAccumulation(
            width: 96, height: 64, samples: 16, scene: darkSliced, debugView: .shaded
        ).averageBrightness(samples: 16)

        let uncutMean = uncutEmission.reduce(0, +) / Float(uncutEmission.count)
        let slicedMean = slicedEmission.reduce(0, +) / Float(slicedEmission.count)
        let slicedBrightPixels = slicedEmission.count { $0 > 0.1 }
        #expect(slicedBrightPixels > 20, "expected visible emissive interior glow after slicing (got \(slicedBrightPixels) bright pixels)")
        #expect(slicedMean > uncutMean * 1.15,
                "expected slicing Obsidian Geode to expose more emissive interior light (sliced mean \(slicedMean) vs uncut \(uncutMean))")
    }
}
