import Foundation
import simd
import Testing
@testable import Foldscape

struct SceneModelTests {
    /// Every field changed from its default, so a field the encoder dropped would show up.
    static let edited = SceneModel(
        camera: OrbitCamera(target: [0.5, -1, 2], distance: 0.01, yaw: 33, pitch: -12, fieldOfView: 70),
        fractal: Fractal(iterations: 7,
                         planes: [FoldPlane(normal: [0, 1, 0]), FoldPlane(normal: [0.6, 0, 0.8]),
                                  FoldPlane(normal: [0, -0.8, 0.6])],
                         preTransform: FractalTransform(rotation: [5, -10, 3], translation: [0.1, 0, -0.2]),
                         postTransform: FractalTransform(rotation: [-8, 4, 15], translation: [0, 0.3, 0]),
                         scale: 2.4, centre: [0.9, 1.2, -0.3], shapeSize: 0.8))

    @Test func codableRoundTrip() throws {
        let data = try JSONEncoder().encode(Self.edited)
        #expect(try JSONDecoder().decode(SceneModel.self, from: data) == Self.edited)
    }

    @Test func editedSceneDiffersFromDefault() {
        #expect(Self.edited.camera != OrbitCamera())
        #expect(Self.edited.fractal != Fractal())
    }
}

/// The inspector edits a plane as azimuth and elevation; those must describe the stored normal.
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

    @Test func axisAnglesGiveExactAxes() {
        #expect(FoldPlane(azimuth: 90, elevation: 0).normal == [1, 0, 0])
        #expect(FoldPlane(azimuth: 0, elevation: 90).normal == [0, 1, 0])
        #expect(FoldPlane(azimuth: 180, elevation: 0).normal == [0, 0, -1])
    }

    @Test func editingOneAngleKeepsTheOther() {
        var plane = FoldPlane(azimuth: 30, elevation: 20)
        plane.azimuth = -60
        #expect(abs(plane.elevation - 20) < 1e-9)
        plane.elevation = -10
        #expect(abs(plane.azimuth + 60) < 1e-9)
    }
}
