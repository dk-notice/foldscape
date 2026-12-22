import Foundation
import Testing
@testable import Foldscape

/// A partial scene edit merged onto a whole scene (`ScenePatch`, the control channel's `patch`).
@Suite(.tags(.model))
struct ScenePatchTests {
    /// A scene away from the defaults in every section, so a section that came back as a default
    /// (or as what older files meant) would show.
    static let scene: SceneModel = {
        var scene = SceneModel()
        scene.camera.yaw += 33
        scene.fractal.iterations -= 3
        scene.placement.size *= 1.5
        scene.lighting.sunSize += 1
        scene.ground.isShown.toggle()
        scene.material.metal = 0.5
        scene.lens.aperture += 0.01
        scene.post.exposure += 0.5
        return scene.clamped()
    }()

    private static func patched(_ json: String) throws -> SceneModel {
        try ScenePatch.apply(Data(json.utf8), to: scene)
    }

    @Test func aPatchChangesOnlyWhatItNames() throws {
        var expected = Self.scene
        expected.material.roughness = 0.25
        expected.fractal.iterations = Self.scene.fractal.iterations + 1
        let json = #"{"material": {"roughness": 0.25}, "fractal": {"iterations": \#(expected.fractal.iterations)}}"#
        #expect(try Self.patched(json) == expected)
    }

    @Test func aPatchedValueIsClampedLikeALoadedOne() throws {
        var expected = Self.scene
        expected.material.roughness = 99
        #expect(try Self.patched(#"{"material":{"roughness":99}}"#) == expected.clamped())
        #expect(expected.clamped() != expected)
    }

    /// Each of these would otherwise do nothing, or something else, without a word.
    @Test(arguments: [
        "roughness 0.2",
        "[1, 2]",
        #"{"camera":{"yaw":10}}"#,
        #"{"material":{"roughnes":0.2}}"#,
        #"{"surface":{"roughness":0.2}}"#,
        #"{"material":{"roughness":"shiny"}}"#,
        // A null reads as a missing key, which takes what older files meant: the trap again.
        #"{"material":null}"#,
        #"{"material":{"roughness":null}}"#,
        #"{"material":{"gradientColours":[null]}}"#,
        // Too big for a Double: must be an error, not an exception while writing JSON.
        #"{"post":{"exposure":1e999}}"#,
    ])
    func aPatchThatCannotApplyIsRefused(json: String) {
        #expect(throws: ScenePatch.PatchError.self) { try Self.patched(json) }
    }
}
