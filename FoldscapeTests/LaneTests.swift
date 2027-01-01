import Foundation
import Testing
@testable import Foldscape

/// The strip's lanes (step 38a): which tracks each shows, and key edits that act on one lane's
/// tracks only (move, easing, delete, add, clear), plus which keys change nothing (drawn hollow).
/// `TimelineUndoTests` checks the same edits through `AppState`.
@Suite(.tags(.model))
nonisolated struct LaneTests {
    static let a = SceneModel()
    static let b = SceneModelTests.edited

    /// Camera keys at 0 and 4 s, Surface keys at 1 and 3 s (from `a` to `b`).
    static func twoSchedules() -> SceneDocument {
        var document = SceneDocument()
        document.addKey(a, at: 0, in: [.camera])
        document.addKey(b, at: 4, in: [.camera])
        document.addKey(a, at: 1, in: [.surface])
        document.addKey(b, at: 3, in: [.surface])
        return document
    }

    static func keyTimes(_ document: SceneDocument, _ name: Track.Name) -> [Double] {
        document.timeline.track(name).keys.map(\.time)
    }

    @Test func everyTrackIsInExactlyOneLane() {
        let shown = Lane.allCases.flatMap(\.tracks)
        #expect(shown.sorted { $0.rawValue < $1.rawValue } == Track.Name.allCases.sorted { $0.rawValue < $1.rawValue })
    }

    /// Only a lane of two tracks opens, into its tracks right under it (step 40a).
    @Test func anOpenedLaneShowsItsTracksUnderIt() {
        #expect(KeyRow.shown(lanes: false, open: [.shape]) == [.allKeys])
        #expect(KeyRow.shown(lanes: true, open: []) == [.allKeys] + Lane.allCases.map { .lane($0) })
        #expect(KeyRow.shown(lanes: true, open: [.camera, .light]) ==
                [.allKeys, .lane(.camera), .lane(.shape), .lane(.surface), .lane(.light),
                 .track(.lights), .track(.sky), .lane(.look)])
        #expect(Lane.allCases.filter(\.opens) == [.shape, .light, .look])
        #expect(Track.Name.allCases.allSatisfy { Lane.showing($0).tracks.contains($0) })
    }

    @Test func aLaneShowsItsTracksKeysMerged() {
        var document = Self.twoSchedules()
        document.addKey(Self.b, at: 2, in: [.lights])
        document.addKey(Self.a, at: 3, in: [.sky])
        #expect(document.timeline.moments(in: Lane.light.tracks).map(\.time) == [2, 3])
        #expect(document.timeline.moments(in: Lane.camera.tracks).map(\.time) == [0, 4])
        #expect(document.timeline.moments.map(\.time) == [0, 1, 2, 3, 4])
        #expect(document.timeline.moments(in: Lane.shape.tracks).isEmpty)
    }

    /// A lane's key passes other lanes' keys, but stops short of its own lane's.
    @Test func movingALaneKeyMovesOnlyItsTracks() {
        var timeline = Self.twoSchedules().timeline
        let surface = Lane.surface.tracks
        // The Surface key at 3 s past the Camera key at 4 s; its own neighbour is the one at 1 s.
        #expect(timeline.retimeMoment(at: 1, in: surface, to: 5) == 5)
        #expect(timeline.track(.surface).keys.map(\.time) == [1, 5])
        #expect(timeline.track(.camera).keys.map(\.time) == [0, 4])
        timeline.retimeMoment(at: 1, in: surface, to: 0)
        #expect(timeline.track(.surface).keys.map(\.time) == [1, 1 + Timeline.minimumGap])
    }

    /// Within a gap of another lane's key it joins that moment, so the All keys row never has two
    /// marks closer than a gap.
    @Test func aMovedLaneKeyJoinsANearbyMoment() {
        var timeline = Self.twoSchedules().timeline
        let new = timeline.retimeMoment(at: 1, in: Lane.surface.tracks, to: 4 - Timeline.minimumGap * 0.7)
        #expect(new == 4)
        #expect(timeline.moments.map(\.time) == [0, 1, 4])
    }

    @Test func easingAndDeleteActOnOneLane() {
        var document = Self.twoSchedules()
        document.addKey(Self.b, at: 2, in: [.camera, .surface])
        let surface = Lane.surface.tracks
        document.timeline.setEasing(.hold, ofMomentAt: 1, in: surface)  // the Surface key at 2 s
        #expect(document.timeline.track(.surface).keys[1].easing == .hold)
        #expect(document.timeline.track(.camera).keys[1].easing == .steady)
        document.deleteKey(at: 1, in: surface)
        #expect(Self.keyTimes(document, .surface) == [1, 3])
        #expect(Self.keyTimes(document, .camera) == [0, 2, 4])
    }

    /// Deleting a lane's last key hands its settings, as they were there, to the live scene.
    @Test func deletingALanesLastKeyKeepsItsSettings() {
        var document = Self.twoSchedules()
        let before = document.scene(at: 3)
        document.deleteKey(at: 1, in: Lane.surface.tracks)
        document.deleteKey(at: 0, in: Lane.surface.tracks)
        #expect(document.timeline.track(.surface).keys.isEmpty)
        #expect(document.liveScene.material == SceneModel().material)  // the 1 s key held `a`'s
        #expect(Self.keyTimes(document, .camera) == [0, 4])
        #expect(document.scene(at: 3).camera == before.camera)
    }

    @Test func aLanesPlusKeysOnlyItsTracks() {
        var document = Self.twoSchedules()
        let look = Lane.look.tracks
        #expect(document.canAddKey(at: 1, in: look) && !document.canAddKey(at: 1, in: Lane.surface.tracks))
        let scene = document.scene(at: 2)
        document.addKey(scene, at: 2, in: look)
        #expect(Self.keyTimes(document, .lens) == [2] && Self.keyTimes(document, .post) == [2])
        #expect(Self.keyTimes(document, .surface) == [1, 3])
        #expect(document.scene(at: 2) == scene)
        #expect(document.canAddKey(at: 2, in: look) == false && document.canAddKey(at: 2))
    }

    @Test func clearingALaneKeepsThePictureAtTheCursor() {
        var document = Self.twoSchedules()
        document.addKey(Self.b, at: 1, in: Lane.light.tracks)
        document.addKey(Self.a, at: 3, in: Lane.light.tracks)
        let before = document.scene(at: 2)
        document.clearTracks(Lane.light.tracks, at: 2)
        #expect(document.timeline.moments(in: Lane.light.tracks).isEmpty)
        #expect(document.scene(at: 2) == before)
        #expect(document.scene(at: 3).lighting.sunAzimuth == before.lighting.sunAzimuth)
        #expect(document.scene(at: 3).lighting.skyZenith == before.lighting.skyZenith)
    }

    /// A key equal to its track's key before it changes nothing; a track's first key always counts.
    @Test func aKeyThatChangesNothingIsMarked() {
        var document = SceneDocument()
        document.addKey(Self.a, at: 0, in: [.camera, .surface])
        document.addKey(Self.a, at: 2, in: [.camera, .surface])
        document.addKey(Self.b, at: 4, in: [.surface])
        #expect(document.timeline.moments(in: Lane.surface.tracks).map(\.changes) == [true, false, true])
        #expect(document.timeline.moments(in: Lane.camera.tracks).map(\.changes) == [true, false])
        #expect(document.timeline.moments.map(\.changes) == [true, false, true])
        // One changed track is enough to fill the All keys mark.
        document.addKey(Self.b, at: 2, in: [.camera])
        #expect(document.timeline.moments.map(\.changes) == [true, true, true])
    }

    /// Empty lanes are omitted when `showEmptyLanes` is false, keeping only active lanes (plus
    /// both tracks of any explicitly opened active lane); enabling `showEmptyLanes` shows all five.
    @Test func emptyLanesAreHiddenByDefaultAndShownWhenEnabled() {
        let document = Self.twoSchedules()  // Camera and Surface only
        let hidden = KeyRow.shown(lanes: true, open: [.shape], timeline: document.timeline, showEmptyLanes: false)
        #expect(hidden == [.allKeys, .lane(.camera), .lane(.surface)])

        var withShape = document
        withShape.addKey(Self.a, at: 2, in: [.shape])
        let openShape = KeyRow.shown(lanes: true, open: [.shape], timeline: withShape.timeline, showEmptyLanes: false)
        #expect(openShape == [.allKeys, .lane(.camera), .lane(.shape), .track(.placement), .track(.shape), .lane(.surface)])

        let all = KeyRow.shown(lanes: true, open: [], timeline: document.timeline, showEmptyLanes: true)
        #expect(all == [.allKeys] + Lane.allCases.map { .lane($0) })

        let empty = KeyRow.shown(lanes: true, open: [], timeline: Timeline(), showEmptyLanes: false)
        #expect(empty == [.allKeys])
    }

    /// A lane's key moved a little way off a moment it shared: the other lane's key is still
    /// there, so it rejoins it rather than standing closer than a gap.
    @Test func aLaneKeyMovedALittleOffASharedMomentRejoinsIt() {
        var document = Self.twoSchedules()
        document.addKey(Self.a, at: 2, in: [.camera, .surface])
        var timeline = document.timeline
        let surface = Lane.surface.tracks
        #expect(timeline.retimeMoment(at: 1, in: surface, to: 2 + Timeline.minimumGap * 0.6) == 2)
        #expect(timeline.moments.map(\.time) == [0, 1, 2, 3, 4])
        // A full gap away it stands on its own.
        let apart = 2 + Timeline.minimumGap * 1.5
        #expect(timeline.retimeMoment(at: 1, in: surface, to: apart) == apart)
        #expect(timeline.track(.camera).keys.map(\.time) == [0, 2, 4])
    }

    /// What a dragged lane key snaps to: the other lanes' keys (the one it shared a moment
    /// with too) and its own lane's other keys, never the place it started from.
    @Test func aDraggedLaneKeySnapsToOtherKeysNotToItself() {
        var document = Self.twoSchedules()
        document.addKey(Self.a, at: 2, in: [.camera, .surface])
        let surface = Lane.surface.tracks
        #expect(Set(document.timeline.snapTimes(forKeyAt: 2, in: surface)) == [0, 1, 2, 3, 4])
        #expect(Set(document.timeline.snapTimes(forKeyAt: 1, in: surface)) == [0, 2, 3, 4])
    }
}
