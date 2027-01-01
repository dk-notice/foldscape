import Foundation
import Testing
@testable import Foldscape

/// A partial scene edit merged onto a whole scene (`ScenePatch`, the control channel's `patch`).
@Suite(.tags(.model))
nonisolated struct ScenePatchTests {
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

    /// A light a patch writes is a new one: its beam is kept though the patch names no aim,
    /// where a file's light without one is an older file's and opens all round (step 81-1).
    @Test func aPatchedLocalLightKeepsItsBeamWithoutNamingAnAim() throws {
        let patched = try Self.patched(#"{"lighting":{"lights":[{"kind":"local","beamWidth":30},{"kind":"local","beamWidth":40,"aimOffset":[1,2,3]}]}}"#)
        #expect(patched.lighting.lights.map(\.beamWidth) == [30, 40])
        #expect(patched.lighting.lights.map(\.aimOffset) == [.zero, [1, 2, 3]])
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
        // A misspelling inside a list's entry (the outside review's #16).
        #"{"lighting":{"lights":[{"brightnes":2}]}}"#,
        #"{"fractal":{"planes":[{"normal":[0,1,0]},{"normal":[1,0,0],"ofset":0.1}]}}"#,
    ])
    func aPatchThatCannotApplyIsRefused(json: String) {
        #expect(throws: ScenePatch.PatchError.self) { try Self.patched(json) }
    }

    /// The error names the entry, so an agent can find its misspelling in a long list.
    @Test func aMisspeltKeyInAListIsNamedWithItsEntry() {
        let json = #"{"fractal":{"planes":[{"normal":[0,1,0]},{"normal":[1,0,0],"ofset":0.1}]}}"#
        #expect(throws: ScenePatch.PatchError("unknown key 'fractal.planes[1].ofset'")) {
            try Self.patched(json)
        }
    }

    /// The list check must not refuse what the scene itself writes: every list of a scene with
    /// lights, sent back as a patch over another scene, arrives whole. (As many lights as a
    /// scene keeps, and one more, which clamping drops: the check has no entry to compare it with.)
    @Test func aScenesOwnListsAreAcceptedAsAPatch() throws {
        var source = Self.scene
        source.lighting.lights = [.headlight, Light(kind: .local, brightness: 2), Light(elevation: 10)]
        source.fractal.planes = FoldPlane.mengerStyle.map { FoldPlane(normal: $0.normal, offset: 0.05) }
        source = source.clamped()
        let written = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(source)) as? [String: Any])
        let lighting = try #require(written["lighting"] as? [String: Any])
        let fractal = try #require(written["fractal"] as? [String: Any])
        var lights = try #require(lighting["lights"] as? [Any])
        lights.append(lights[0])
        #expect(lights.count > Lighting.maxExtraLights)
        let patch: [String: Any] = ["lighting": ["lights": lights], "fractal": ["planes": try #require(fractal["planes"])]]

        let patched = try ScenePatch.apply(patch, to: Self.scene)
        #expect(patched.lighting.lights == source.lighting.lights)
        #expect(patched.fractal.planes == source.fractal.planes)
    }

    /// `ScenePatch.apply` hands back, part by part, only what the patch names: a part of the
    /// scene missing from that list would pass the unknown-key check and then be dropped, with
    /// the reply "ok patch (no change)". So every part a scene is written with must change when
    /// a patch changes a value in it. A new part fails here until `apply` copies it back.
    @Test func aPatchReachesEveryPartOfTheScene() throws {
        let written = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(Self.scene)) as? [String: Any])
        let other = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(SceneModel())) as? [String: Any])
        for part in written.keys.sorted() {
            // The whole part as another scene has it: `scene` differs from it in every part.
            let patch: [String: Any] = [part: try #require(other[part])]
            // A Bool, so a failure prints the part's name and not two whole scenes.
            let changed = try ScenePatch.apply(patch, to: Self.scene) != Self.scene
            #expect(changed, "a patch of '\(part)' changed nothing")
        }
    }
}
