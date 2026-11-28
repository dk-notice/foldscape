import Foundation
import Testing
@testable import Foldscape

struct SceneModelTests {
    /// Every field changed from its default, so a field the encoder dropped would show up.
    static let edited = SceneModel(
        camera: OrbitCamera(target: [0.5, -1, 2], distance: 0.01, yaw: 33, pitch: -12, fieldOfView: 70),
        fractal: Fractal(iterations: 7, scale: 2.4, centre: [0.9, 1.2, -0.3],
                         rotationAboutZ: 15, rotationAboutX: -8))

    @Test func codableRoundTrip() throws {
        let data = try JSONEncoder().encode(Self.edited)
        #expect(try JSONDecoder().decode(SceneModel.self, from: data) == Self.edited)
    }

    @Test func editedSceneDiffersFromDefault() {
        #expect(Self.edited.camera != OrbitCamera())
        #expect(Self.edited.fractal != Fractal())
    }
}
