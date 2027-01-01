import Metal
import Testing
@testable import Foldscape

/// The thin lens (CameraRay.h, docs/math.md "Depth of field"): rays from anywhere on the lens
/// meet on the focus plane, a pinhole (aperture 0) is exactly the picture without a lens, and
/// a wide-aperture render still repeats exactly.
@Suite(.tags(.gpu))
nonisolated struct LensTests {
    @MainActor static let renderer = ReferenceImageTests.renderer

    /// A double-click focuses at the surface's distance ahead, as a multiple of the camera's
    /// distance, within `focusRange` (step 35).
    @Test func focusingAtADistance() {
        var lens = Lens()
        lens.setFocusDistance(6, cameraDistance: 3)
        #expect(lens.focus == 2 && lens.focusDistance(cameraDistance: 3) == 6)
        lens.setFocusDistance(1e-9, cameraDistance: 3)
        #expect(lens.focus == Lens.focusRange.lowerBound)
    }

    /// For 64 pixels and 8 lens points, every ray crosses the focus plane where the pinhole
    /// ray of its pixel does, and starts on the lens.
    @Test(arguments: [Lens(aperture: 0.05, focus: 1), Lens(aperture: 0.5, focus: 0.2), Lens(aperture: 0.01, focus: 40)])
    func lensRaysMeetOnTheFocusPlane(lens: Lens) throws {
        let gpu = try TestGPU()
        let camera = OrbitCamera(target: [0.2, -0.1, 0.3], distance: 3, yaw: 40, pitch: -20, fieldOfView: 60)
        let pixels = 64, lensPoints = 8
        let crossings: [SIMD4<Float>] = try gpu.run(
            try gpu.kernel("cameraRayCheck"),
            [.value(CameraUniforms(camera, lens: lens, aspect: 4.0 / 3.0)), .value(SIMD2<UInt32>(400, 300))],
            width: pixels, height: lensPoints)

        let focusDistance = Float(lens.focusDistance(cameraDistance: camera.distance))
        let lensRadius = Float(lens.lensRadius(cameraDistance: camera.distance))
        for pixel in 0..<pixels {
            let pinhole = crossings[pixel]
            #expect(pinhole.w == 0, "the lens centre is the camera position")
            for point in 1..<lensPoints {
                let crossing = crossings[point * pixels + pixel]
                let miss = simd_length(SIMD3(crossing.x, crossing.y, crossing.z) - SIMD3(pinhole.x, pinhole.y, pinhole.z))
                #expect(miss < 2e-5 * focusDistance, "pixel \(pixel), lens point \(point): \(miss) from the pinhole ray")
                #expect(crossing.w <= lensRadius * 1.0001 && crossing.w > 0)
            }
        }
    }

    /// With aperture 0 the focus does nothing and no lens sample is drawn, so the picture is
    /// bit-for-bit the pinhole one (the Shaded reference image checks it against step 7).
    @Test @MainActor func pinholeIgnoresFocus() {
        var near = ReferenceImageTests.scene
        near.lens = Lens(aperture: 0, focus: 0.3)
        #expect(Self.sums(near) == Self.sums(ReferenceImageTests.scene))
    }

    /// Lens samples come from the pixel's own random stream: the same scene renders the same,
    /// and a wide aperture really changes the picture.
    @Test @MainActor func wideApertureRepeatsExactly() {
        var wide = ReferenceImageTests.scene
        wide.lens = Lens(aperture: 0.05, focus: 0.6)
        let first = Self.sums(wide)
        #expect(Self.sums(wide) == first)
        #expect(first != Self.sums(ReferenceImageTests.scene))
    }

    /// Debug views look through the lens centre: a wide aperture leaves them exactly as they were.
    @Test @MainActor func debugViewsIgnoreTheLens() {
        var wide = ReferenceImageTests.scene
        wide.lens = Lens(aperture: 0.05, focus: 0.6)
        #expect(Self.sums(wide, samples: 1, view: .normals) == Self.sums(ReferenceImageTests.scene, samples: 1, view: .normals))
    }

    /// The shaded view takes a lens sample from sample 0, so the guide images (written by
    /// sample 0) blur like the colour; through the lens centre the denoiser re-sharpens the blur.
    @Test @MainActor func firstShadedSampleUsesTheLens() {
        var wide = ReferenceImageTests.scene
        wide.lens = Lens(aperture: 0.05, focus: 0.6)
        #expect(Self.sums(wide, samples: 1) != Self.sums(ReferenceImageTests.scene, samples: 1))
    }

    /// Polygonal bokeh clamps invalid blade counts to circular (0) or 5…9, repeats
    /// deterministically, differs from circular bokeh, and responds to blade rotation.
    @Test @MainActor func polygonalBokehShapesBlurAndClampsBlades() {
        #expect(Lens(bokehBlades: 3).clamped().bokehBlades == 0)
        #expect(Lens(bokehBlades: 12).clamped().bokehBlades == Lens.bokehBladeMax)
        #expect(Lens(bokehBlades: 6).clamped().bokehBlades == 6)

        var circular = ReferenceImageTests.scene
        circular.lens = Lens(aperture: 0.05, focus: 0.6, bokehBlades: 0, bokehRotation: 0)
        var hex = circular
        hex.lens.bokehBlades = 6
        var rotated = hex
        rotated.lens.bokehRotation = 30

        let hexFirst = Self.sums(hex, samples: 4)
        #expect(Self.sums(hex, samples: 4) == hexFirst)
        #expect(hexFirst != Self.sums(circular, samples: 4))
        #expect(Self.sums(rotated, samples: 4) != hexFirst)
    }

    @MainActor static func sums(_ scene: SceneModel, samples: Int = 8, view: DebugView = .shaded) -> [Float] {
        let width = 160, height = 120
        let texture = renderer.renderAccumulation(width: width, height: height, samples: samples,
                                                  scene: scene, debugView: view)
        return texture.rgbaFloats()
    }
}
