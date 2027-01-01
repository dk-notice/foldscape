import Foundation
import Testing
@testable import Foldscape

/// The inspector's marks (step 38c): which values a key changes, which change anywhere in the
/// clip, and which rows a path marks (`SettingMarks`).
@Suite(.tags(.model))
nonisolated struct SettingMarksTests {
    /// One axis of a vector is named by its index, so only that axis's row is marked; a color's
    /// row is tagged by the whole color and matches any of its channels.
    @Test func aKeyNamesEachChangedAxis() {
        var after = SceneModel()
        after.placement.position.y = 1
        after.placement.size = 2
        #expect(Track.Name.placement.changedPaths(from: SceneModel(), to: after)
                == ["placement.position[1]", "placement.size"])

        after = SceneModel()
        after.material.gradientColours[2] = [0.1, 0.2, 0.3]
        let paths = Track.Name.surface.changedPaths(from: SceneModel(), to: after)
        #expect(SettingMarks.covers(paths, "material.gradientColours"))
        #expect(SettingMarks.covers(paths, "material.gradientColours[2]"))
        #expect(SettingMarks.covers(paths, "material.gradientColours[1]") == false)
    }

    /// A path covers itself and what is under it, never a longer name that starts the same way.
    @Test func aPathCoversOnlyWhatIsUnderIt() {
        let paths: Set<String> = ["post.grade.red.gain", "lights[1].brightness", "fog.hugGround"]
        #expect(SettingMarks.covers(paths, "post.grade.red.gain"))
        #expect(SettingMarks.covers(paths, "post.grade.red"))
        #expect(SettingMarks.covers(paths, "post.grade"))
        #expect(SettingMarks.covers(paths, "lights[1]"))
        #expect(SettingMarks.covers(paths, "lights"))
        #expect(SettingMarks.covers(paths, "lights[0]") == false)
        #expect(SettingMarks.covers(paths, "fog.hug") == false)
        #expect(SettingMarks.covers(paths, "post.grade.r") == false)
        #expect(SettingMarks.covers(paths, any: ["camera", "post.grade"]))
        #expect(SettingMarks.covers([], any: ["camera"]) == false)
    }

    /// An added light names its values, so its rows are marked; the count changes too.
    @Test func anAddedLightMarksItsRows() {
        var after = SceneModel()
        after.lighting.lights = [Light(brightness: 1)]
        let paths = Track.Name.lights.changedPaths(from: SceneModel(), to: after)
        #expect(paths.contains("lights"))
        #expect(SettingMarks.covers(paths, "lights[0].brightness"))
    }

    /// The keys at a time mark what they change against each track's key before; a first key
    /// and an unchanged key mark nothing; a lane's tracks limit it.
    @Test func aKeyMarksWhatItChanges() {
        var document = SceneDocument()
        var moved = SceneModel()
        moved.camera.yaw = 40
        moved.material.roughness = 0.25
        document.addKey(SceneModel(), at: 0)
        document.addKey(moved, at: 2)
        document.addKey(moved, at: 4)
        let timeline = document.timeline
        #expect(timeline.changedPaths(at: 0, in: Track.Name.allCases).isEmpty)
        #expect(timeline.changedPaths(at: 2, in: Track.Name.allCases) == ["camera.yaw", "material.roughness"])
        #expect(timeline.changedPaths(at: 2, in: Lane.camera.tracks) == ["camera.yaw"])
        #expect(timeline.changedPaths(at: 4, in: Track.Name.allCases).isEmpty)
        #expect(timeline.changedPaths(at: 1, in: Track.Name.allCases).isEmpty, "no key there")
    }

    /// Every value that differs between neighbouring keys of a track is animated; a track with
    /// one key pins its value, so it animates nothing.
    @Test func theClipMarksWhatItAnimates() {
        var document = SceneDocument()
        var moved = SceneModel()
        moved.camera.distance = 3
        document.addKey(SceneModel(), at: 0, in: [.camera])
        document.addKey(moved, at: 2, in: [.camera])
        var coloured = SceneModel()
        coloured.material.metal = 1
        document.addKey(coloured, at: 1, in: [.surface])  // a single Surface key
        #expect(document.timeline.animatedPaths() == ["camera.distance"])
        #expect(SceneDocument().timeline.animatedPaths().isEmpty)
    }
}
