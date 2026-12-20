import Foundation
import simd
import Testing
@testable import Foldscape

@Suite(.tags(.model))
struct SceneModelTests {
    /// A scene with many fields changed from their defaults, used across the tests as "an edited
    /// scene". Not every field: the scene with every setting changed, and a test that says so,
    /// is `EverySettingTests.changed`.
    static let edited = SceneModel(
        camera: OrbitCamera(target: [0.5, -1, 2], distance: 0.01, yaw: 33, pitch: -12, fieldOfView: 70),
        fractal: Fractal(iterations: 7,
                         planes: [FoldPlane(normal: [0, 1, 0]), FoldPlane(normal: [0.6, 0, 0.8]),
                                  FoldPlane(normal: [0, -0.8, 0.6])],
                         preTransform: FractalTransform(rotation: [5, -10, 3], translation: [0.1, 0, -0.2]),
                         rotationStep: [2, 0, -7], foldsTwice: true, shiftBetweenFolds: [0.4, -1, 0.2],
                         postTransform: FractalTransform(rotation: [-8, 4, 15], translation: [0, 0.3, 0]),
                         scale: 2.4, centre: [0.9, 1.2, -0.3],
                         shape: BaseShape(kind: .ring, size: 0.8, thickness: 0.3, rounding: 0.1,
                                          cutRadius: 0.5, cutAxis: .z),
                         shapeMorph: ShapeMorph(shape: BaseShape(kind: .slab, size: 1.1, thickness: 0.2),
                                                amount: 0.35)),
        placement: Placement(position: [0.5, -1.25, 2], rotation: [10, -35, 120], size: 1.5),
        lighting: Lighting(sunAzimuth: -40, sunElevation: 55, sunSize: 0.5, sunBrightness: 4,
                           sunColour: [1, 0.9, 0.8], skyBrightness: 1.2, skyHorizon: [0.9, 0.8, 0.7],
                           skyZenith: [0.2, 0.3, 0.6], haloStrength: 2.5, haloSize: 20, bounces: 5,
                           fog: Fog(isShown: true, distance: 8, hug: 1.5, amount: 0.7)),
        ground: Ground(isShown: true, height: -1.75, colour: [0.3, 0.35, 0.4], roughness: 0.4, metal: 0.6, shape: .disc, radius: 5, amount: 0.8,
                       ripples: 0.2, rippleSize: 0.8, ripplePattern: .rings),
        material: Material(dark: [0.3, 0.3, 0.3], light: [0.7, 0.6, 0.5], top: [1, 1, 1],
                           gradientAmount: 1, gradientColours: [[0.1, 0.2, 0.3], [0.4, 0.5, 0.6], [0.7, 0.8, 0.9],
                                                                 [0.2, 0.2, 0.2], [0.6, 0.6, 0.6]],
                           gradientCount: 3, gradientRepeat: 3.5, gradientOffset: 0.25),
        lens: Lens(aperture: 0.02, focus: 0.6),
        post: Post(exposure: 1.5, toneMap: .agx, vignette: 0.7, grain: 0.03, chromaticAberration: 0.002,
                   grade: Grade(all: .init(lift: 0.02, gamma: 1.1, gain: 0.9), red: .init(gain: 1.03),
                                green: .init(gamma: 0.95), blue: .init(lift: -0.01, gain: 0.95))))

    @Test func codableRoundTrip() throws {
        let data = try JSONEncoder().encode(Self.edited)
        #expect(try JSONDecoder().decode(SceneModel.self, from: data) == Self.edited)
    }

    @Test func editedSceneDiffersFromDefault() {
        #expect(Self.edited.camera != OrbitCamera())
        #expect(Self.edited.fractal != Fractal())
        #expect(Self.edited.placement != Placement())
        #expect(Self.edited.lighting != Lighting())
        #expect(Self.edited.ground != Ground())
        #expect(Self.edited.material != Material())
        #expect(Self.edited.lens != Lens())
        #expect(Self.edited.post != Post())
    }

    /// A choice a later version added (an unknown ground shape or ripple pattern) takes its
    /// default instead of refusing the whole file, as the other choices do (step 40d).
    @Test func anUnknownGroundChoiceKeepsItsDefault() throws {
        let file = #"{ "format": "foldscape-scene", "version": 1, "scene": { "ground": { "isShown": true, "shape": "hexagon", "ripplePattern": "spiral", "ripples": 0.2 } } }"#
        let ground = try SceneFile.scene(from: Data(file.utf8)).ground
        var expected = Ground()
        expected.isShown = true
        expected.ripples = 0.2
        #expect(ground == expected)
    }

    /// A material with too few plane colours (not yet clamped) shows the defaults, and setting
    /// one keeps the planes before it as shown (step 35).
    @Test func settingAPlaneColourTopsUpAShortList() {
        var material = Material()
        material.planeColours = [[0.1, 0.2, 0.3]]
        #expect(material.planeColour(at: 4) == Material.defaultPlaneColours[4])
        material.setPlaneColour([2, 0.5, -1], at: 4)
        #expect(material.planeColours.count == Material.planeColourCount)
        #expect(material.planeColours[0] == [0.1, 0.2, 0.3])
        #expect(material.planeColours[2] == Material.defaultPlaneColours[2])
        #expect(material.planeColour(at: 4) == SIMD3(2, 0.5, -1).clampedComponents(to: Material.colourRange))
    }
}

/// The default sun is the reference shader's direction, normalize(0.75, 0.32, −0.55).
@Suite(.tags(.model))
struct LightingTests {
    @Test func defaultSunMatchesReference() {
        let reference = SIMD3<Double>(0.75, 0.32, -0.55)
        let expected: SIMD3<Double> = reference / (reference * reference).sum().squareRoot()
        let difference: SIMD3<Double> = Lighting().sunDirection(cameraYaw: 0) - expected
        #expect((difference * difference).sum() < 1e-20)
    }
}

/// The inspector edits a plane as azimuth and elevation; those must describe the stored normal.
@Suite(.tags(.model))
struct FoldPlaneAngleTests {
    @Test func defaultPlanesReadAsExpectedAngles() {
        let planes = FoldPlane.mengerStyle
        #expect(abs(planes[0].azimuth - 90) < 1e-9 && abs(planes[0].elevation) < 1e-9)   // +x
        #expect(abs(planes[1].elevation - 90) < 1e-9)                                     // +y
        #expect(abs(planes[2].azimuth) < 1e-9 && abs(planes[2].elevation) < 1e-9)         // +z
        #expect(abs(planes[3].azimuth - 90) < 1e-9 && abs(planes[3].elevation + 45) < 1e-9)
    }

    @Test func anglesRoundTripToTheSameNormal() {
        for plane in FoldPlane.mengerStyle + [FoldPlane.added] {
            let rebuilt = FoldPlane(azimuth: plane.azimuth, elevation: plane.elevation)
            #expect(simd_distance(rebuilt.normal, plane.normal) < 1e-12)
        }
    }

    @Test func axisAnglesGiveTheAxes() {
        #expect(simd_distance(FoldPlane(azimuth: 90, elevation: 0).normal, [1, 0, 0]) < 1e-15)
        #expect(simd_distance(FoldPlane(azimuth: 0, elevation: 90).normal, [0, 1, 0]) < 1e-15)
        #expect(simd_distance(FoldPlane(azimuth: 180, elevation: 0).normal, [0, 0, -1]) < 1e-15)
    }

    /// Dragging elevation to the pole and back must not lose the azimuth.
    @Test func poleKeepsTheAzimuth() {
        var plane = FoldPlane(azimuth: 60, elevation: 0)
        plane.elevation = 90
        plane.elevation = 0
        #expect(abs(plane.azimuth - 60) < 1e-6)
    }

    @Test func editingOneAngleKeepsTheOther() {
        var plane = FoldPlane(azimuth: 30, elevation: 20)
        plane.azimuth = -60
        #expect(abs(plane.elevation - 20) < 1e-9)
        plane.elevation = -10
        #expect(abs(plane.azimuth + 60) < 1e-9)
    }
}

/// The Warm and Neutral buttons set the sun and sky colours together, nothing else (step 13a).
@Suite(.tags(.model))
struct LightColoursTests {
    @Test func coloursSetSunAndSkyOnly() {
        var lighting = Lighting()
        #expect(lighting.colours == .cool)
        lighting.sunBrightness = 5
        lighting.colours = .warm
        #expect(lighting.sunColour == [1, 0.82, 0.62] && lighting.skyHorizon == [0.78, 0.70, 0.62])
        #expect(lighting.skyZenith == Lighting.Colours.warm.skyZenith && lighting.sunBrightness == 5)
    }
}
