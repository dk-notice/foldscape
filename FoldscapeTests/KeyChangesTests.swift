import Foundation
import Testing
@testable import Foldscape

/// The hover list of a key (step 38b): what it changes against its track's key before, and the
/// names it uses (`SettingName`). Numbers are written in US English here, whatever the Mac's
/// language.
@Suite(.tags(.model))
nonisolated struct KeyChangesTests {
    static let us = Locale(identifier: "en_US")

    static func changes(_ name: Track.Name, _ before: SceneModel, _ after: SceneModel) -> [String] {
        name.changes(from: before, to: after, locale: us)
    }

    /// Every value a key saves has an on-screen name, read from the saved form of a scene with
    /// every setting changed (as `EverySettingTests` does), so a setting added to the model fails
    /// here until it is named in `SettingName`.
    @Test func everySavedValueHasAName() {
        var unnamed: [String] = []
        for scene in [EverySettingTests.changed, EverySettingTests.other, SceneModel()] {
            var scene = scene
            scene.fractal.shapeMorph = ShapeMorph(shape: BaseShape(kind: .ring), amount: 0.5)
            for name in Track.Name.allCases {
                for path in name.savedValues(of: scene).keys where SettingName.named(path) == nil {
                    // A fixed-length list's own length is never shown, so it needs no name.
                    if case .count = name.savedValues(of: scene)[path] { continue }
                    unnamed.append(path)
                }
            }
        }
        #expect(Set(unnamed).isEmpty, "name these in SettingName.all: \(Set(unnamed).sorted())")
    }

    /// Each name in the table is one a key saves: a mistyped path would never be shown.
    @Test func everyNameIsOfASavedValue() {
        var scene = EverySettingTests.changed
        scene.fractal.shapeMorph = ShapeMorph(shape: BaseShape(kind: .ring), amount: 0.5)
        let paths = Track.Name.allCases.flatMap { name in
            name.savedValues(of: scene).keys.map { path in
                path.replacing(/\[\d+\]/) { _ in "[#]" }
            }
        }
        let saved = Set(paths)
        let unused = SettingName.all.map(\.path).filter { path in
            !saved.contains(path) && !saved.contains { $0.hasPrefix(path + ".") }
        }
        #expect(unused.isEmpty, "not a saved value: \(unused)")
        #expect(Set(SettingName.all.map(\.path)).count == SettingName.all.count, "a path is named twice")
    }

    @Test func aCameraKeyListsWhatMoved() {
        var before = SceneModel(), after = SceneModel()
        before.camera.yaw = -126
        before.camera.distance = 5.6
        after.camera.yaw = -66
        after.camera.distance = 4
        #expect(Self.changes(.camera, before, after) == ["Distance 5.6 → 4", "Yaw -126° → -66°"])
    }

    @Test func aColorSaysOnlyChangedAndAVectorListsItsAxes() {
        var after = SceneModel()
        after.material.gradientColours[2] = [0.1, 0.2, 0.3]
        after.material.roughness = 0.25
        #expect(Self.changes(.surface, SceneModel(), after) == ["Gradient color 3 changed", "Roughness 1 → 0.25"])

        after = SceneModel()
        after.placement.rotation.y = 30
        #expect(Self.changes(.placement, SceneModel(), after) == ["Rotation y 0° → 30°"])
    }

    @Test func lightsAreNumberedAndCounted() {
        var before = SceneModel()
        before.lighting.lights = [Light(brightness: 1)]
        var after = before
        after.lighting.lights[0].brightness = 2
        after.lighting.lights.append(Light())
        after.lighting.sunFollowsCamera = true
        #expect(Self.changes(.lights, before, after)
                == ["Sun follows camera off → on", "Extra lights 1 → 2", "Light 1 brightness 1 → 2"])
    }

    @Test func choicesAndPercentagesUseTheInspectorsWords() {
        var after = SceneModel()
        after.post.toneMap = .filmic
        after.post.grain = 0.5
        let before = SceneModel()
        #expect(Self.changes(.post, before, after)
                == ["Tone map \(before.post.toneMap.name) → Filmic", "Grain \((before.post.grain * 100).formatted())% → 50%"])
    }

    /// A morph is one line, however many of its values change.
    @Test func aShapeMorphIsOneLine() {
        var after = SceneModel()
        after.fractal.shapeMorph = ShapeMorph(shape: BaseShape(kind: .ring), amount: 0.5)
        #expect(Self.changes(.shape, SceneModel(), after) == ["Shape morph changed"])
    }

    @Test func aChangeTooSmallToShowIsLeftOut() {
        var after = SceneModel()
        after.camera.yaw += 1e-9
        #expect(Self.changes(.camera, SceneModel(), after).isEmpty)
    }

    // MARK: A mark's tooltip

    /// On a one-track row the lines stand alone; a first key says so; an unchanged key lists nothing.
    @Test func aMarkListsItsTracksChanges() {
        var document = SceneDocument()
        var moved = SceneModel()
        moved.camera.yaw = 40
        document.addKey(SceneModel(), at: 0, in: [.camera])
        document.addKey(moved, at: 2, in: [.camera])
        document.addKey(moved, at: 4, in: [.camera])
        let timeline = document.timeline
        let camera = Lane.camera.tracks
        #expect(timeline.changeSummary(at: timeline.moments[0].time, in: camera, locale: Self.us) == ["First key: where this track starts"])
        #expect(timeline.changeSummary(at: timeline.moments[1].time, in: camera, locale: Self.us) == ["Yaw \(SceneModel().camera.yaw.formatted())° → 40°"])
        #expect(timeline.changeSummary(at: timeline.moments[2].time, in: camera, locale: Self.us).isEmpty)
    }

    /// On a row of several tracks each track's lines are headed by its name, and a track keyed
    /// there that changes nothing is left out.
    @Test func aMarkOfSeveralTracksHeadsEachTrack() {
        var document = SceneDocument()
        document.addKey(SceneModel(), at: 0, in: [.placement, .shape])
        var changed = SceneModel()
        changed.fractal.scale = 3
        document.addKey(changed, at: 2, in: [.placement, .shape])
        #expect(document.timeline.changeSummary(at: document.timeline.moments[0].time, in: Lane.shape.tracks, locale: Self.us)
                == ["First key: Placement, Shape"])
        #expect(document.timeline.changeSummary(at: 0, locale: Self.us) == ["First key: Placement, Shape"])
        var all = document
        all.addKey(SceneModel(), at: 0)
        #expect(all.timeline.changeSummary(at: 0, locale: Self.us) == ["First key of every track"])
        #expect(document.timeline.changeSummary(at: document.timeline.moments[1].time, in: Lane.shape.tracks, locale: Self.us)
                == ["Shape:", "   Scale \(SceneModel().fractal.scale.formatted()) → 3"])
    }

    @Test func aLongListIsCutShort() {
        var document = SceneDocument()
        document.addKey(SceneModel(), at: 0, in: [.surface])
        var changed = SceneModel()
        for i in changed.material.gradientColours.indices { changed.material.gradientColours[i] = [0.1, 0.1, Double(i) / 10] }
        changed.material.roughness = 0.5
        changed.material.metal = 0.5
        document.addKey(changed, at: 2, in: [.surface])
        let lines = document.timeline.changeSummary(at: document.timeline.moments[1].time, in: [.surface], limit: 4, locale: Self.us)
        let all = Self.changes(.surface, SceneModel(), changed)
        #expect(all.count > 4)
        #expect(lines == Array(all.prefix(3)) + ["and \(all.count - 3) more"])
    }

    /// The cut never leaves a track's heading without its lines.
    @Test func theCutNeverEndsOnAHeading() {
        var document = SceneDocument()
        document.addKey(SceneModel(), at: 0)
        var changed = SceneModel()
        changed.camera.yaw = 10
        changed.camera.pitch = 5
        changed.fractal.scale = 2
        changed.fractal.iterations = 6
        document.addKey(changed, at: 2)
        let all = document.timeline.changeSummary(at: 2, locale: Self.us)
        #expect(all == ["Camera:", "   Yaw \(SceneModel().camera.yaw.formatted())° → 10°",
                        "   Pitch \(SceneModel().camera.pitch.formatted())° → 5°",
                        "Shape:", "   Iterations \(SceneModel().fractal.iterations) → 6",
                        "   Scale \(SceneModel().fractal.scale.formatted()) → 2"])
        // A limit of 5 would keep "Shape:" last; it goes with the rest instead.
        #expect(document.timeline.changeSummary(at: 2, limit: 5, locale: Self.us)
                == Array(all.prefix(3)) + ["and 3 more"])
        // Bug fix (2026-12-24): a limit of 1 leaves no line to look back at, and read before the
        // list's start.
        #expect(document.timeline.changeSummary(at: 2, limit: 1, locale: Self.us) == ["and 6 more"])
    }

    /// During a slider drag (`deferUpdates: true`), `KeyChangeCache` keeps returning the last
    /// cached paths/lines without recomputing JSON diffs, and updates once the drag ends.
    @Test @MainActor func keyChangeCacheDefersUpdatesDuringSliderDrag() {
        let cache = KeyChangeCache()
        let before = Track.Key(time: 0, scene: SceneModel())
        var edited = SceneModel()
        edited.fractal.scale = 2
        let key = Track.Key(time: 2, scene: edited)

        let initialPaths = cache.changedPaths(.shape, before: before, key: key)
        let initialLines = cache.changes(.shape, before: before, key: key)
        #expect(initialPaths == ["fractal.scale"])
        #expect(initialLines.isEmpty == false)

        // While dragging: scene changes again, but cached results stay put until drag ends.
        var dragged = key
        dragged.scene.fractal.iterations = 6
        #expect(cache.changedPaths(.shape, before: before, key: dragged, deferUpdates: true) == initialPaths)
        #expect(cache.changes(.shape, before: before, key: dragged, deferUpdates: true) == initialLines)

        // Once the drag ends (`deferUpdates: false`): cache recomputes and picks up the new change.
        #expect(cache.changedPaths(.shape, before: before, key: dragged, deferUpdates: false) == ["fractal.iterations", "fractal.scale"])
    }

    /// A clip of more keys than the cache once held (it emptied itself past 500 lists, so a
    /// long clip had its keys compared again at every redraw): each pair of neighbouring keys
    /// is compared once however many there are, and a pair that is no longer one (a key gone,
    /// or a new key between the two) takes its lists with it.
    @Test @MainActor func everyPairOfALongClipIsComparedOnce() {
        var timeline = Timeline(length: 60)
        timeline.setKeys((0..<520).map { n in
            var scene = SceneModel()
            scene.camera.yaw = Double(n % 300)
            return Track.Key(time: Double(n) * 0.05, scene: scene)
        }, of: .camera)
        let cache = KeyChangeCache()
        /// Asks for every pair's lists, as a redraw does; how many came back wrong.
        func wrongAnswers() -> Int {
            let keys = timeline.track(.camera).keys
            return keys.indices.dropFirst().count { k in
                cache.changes(.camera, before: keys[k - 1], key: keys[k]).isEmpty
                    || cache.changedPaths(.camera, before: keys[k - 1], key: keys[k]) != ["camera.yaw"]
            }
        }
        #expect(wrongAnswers() == 0 && cache.comparisons == 2 * 519)
        #expect(wrongAnswers() == 0 && cache.comparisons == 2 * 519, "the second redraw compares nothing again")

        // A key between two others: the pair it split is forgotten at the next tidy, with the
        // pairs of the keys that go; the pairs left are not compared again.
        var keys = Array(timeline.track(.camera).keys.prefix(260))
        var between = SceneModel()
        between.camera.yaw = 150
        keys.insert(Track.Key(time: 0.025, scene: between), at: 1)
        timeline.setKeys(keys, of: .camera)
        #expect(wrongAnswers() == 0 && cache.comparisons == 2 * 519 + 4)
        cache.forgetKeys(notIn: timeline)
        #expect(cache.count == 2 * 260)
        #expect(wrongAnswers() == 0 && cache.comparisons == 2 * 519 + 4)
    }
}
