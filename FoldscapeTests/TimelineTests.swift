import Foundation
import Testing
import simd
@testable import Foldscape

/// The timeline (step 12d): the picture at a time, easing, the 12d blending rules (camera,
/// lens, post), editing keys, and saving beside the scene. Tracks and old files: `TrackTests`.
@Suite(.tags(.model))
nonisolated struct TimelineTests {
    static let a = SceneModel()
    static let b = SceneModelTests.edited

    static func twoKeys(_ easingA: Timeline.Easing = .steady, _ easingB: Timeline.Easing = .steady) -> Timeline {
        var timeline = Timeline()
        timeline.addKey(a, at: 1, easing: easingA)
        timeline.addKey(b, at: 3, easing: easingB)
        return timeline
    }

    // MARK: The picture at a time

    @Test func emptyTimelineHasNoPicture() {
        #expect(Timeline().scene(at: 0) == nil)
    }

    @Test func keysAreExactAndTheEndsHold() {
        let timeline = Self.twoKeys()
        #expect(timeline.scene(at: 0) == Self.a)
        #expect(timeline.scene(at: 1) == Self.a)
        #expect(timeline.scene(at: 3) == Self.b)
        #expect(timeline.scene(at: 9) == Self.b)
    }

    @Test func halfwayIsTheHalfBlend() {
        #expect(Self.twoKeys().scene(at: 2) == SceneModel.blend(Self.a, Self.b, 0.5))
    }

    @Test func holdWaitsForTheNextKey() {
        let timeline = Self.twoKeys(.hold)
        #expect(timeline.scene(at: 2.99) == Self.a)
        #expect(timeline.scene(at: 3) == Self.b)
    }

    @Test func easingShapes() {
        // Steady both ends: straight.
        #expect(Timeline.shaped(0.25, leaving: .steady, arriving: .steady) == 0.25)
        // Ease both ends: smoothstep, symmetric, halfway at halfway.
        #expect(Timeline.shaped(0.5, leaving: .ease, arriving: .ease) == 0.5)
        #expect(Timeline.shaped(0.1, leaving: .ease, arriving: .ease) < 0.1)
        // Ease leaving: slow start; ease arriving: slow finish.
        #expect(Timeline.shaped(0.1, leaving: .ease, arriving: .steady) < 0.1)
        #expect(Timeline.shaped(0.9, leaving: .steady, arriving: .ease) > 0.9)
        // Every curve runs exactly from 0 to 1.
        for leaving in Timeline.Easing.allCases where leaving != .hold {
            for arriving in Timeline.Easing.allCases {
                #expect(Timeline.shaped(0, leaving: leaving, arriving: arriving) == 0)
                #expect(Timeline.shaped(1, leaving: leaving, arriving: arriving) == 1)
            }
        }
    }

    // MARK: 12d blending rules

    /// Halfway from distance 0.01 to 10 is 0.316 (the geometric mean), not 5.
    @Test func cameraDistanceBlendsOnALogScale() {
        let near = OrbitCamera(distance: 0.01), far = OrbitCamera(distance: 10)
        #expect(abs(OrbitCamera.blend(near, far, 0.5).distance - 0.1 * 10.0.squareRoot()) < 1e-12)
    }

    @Test func cameraYawGoesTheShortWayRound() {
        let a = OrbitCamera(yaw: 170), b = OrbitCamera(yaw: -170)
        #expect(abs(OrbitCamera.blend(a, b, 0.5).yaw) == 180)
    }

    /// Zooming closely onto a surface between keys (`dolly(by:towards:)`) couples `target` to
    /// log-distance progress so the camera flies straight along the ray instead of plunging past
    /// the surface at mid-blend, and falls back smoothly to linear when distances match.
    @Test func cameraZoomBlendFliesAlongRayWithoutPlunging() {
        let start = OrbitCamera(target: [0, 0, 0], distance: 5.6, yaw: -126, pitch: 24, fieldOfView: 42)
        let ray = start.rayDirection(throughImageX: 0.72, y: 0.35, aspect: 1.5)
        let surface = start.position + 3.8 * ray
        var close = start
        close.dolly(by: 0.01, towards: surface)
        let expectedDir = normalize(surface - start.position)
        for t in stride(from: 0.05, through: 0.95, by: 0.05) {
            let mid = OrbitCamera.blend(start, close, t)
            let toSurface = surface - mid.position
            #expect(dot(toSurface, expectedDir) > 0, "camera plunged past surface at t=\(t)")
            #expect(length(cross(normalize(toSurface), expectedDir)) < 1e-9, "camera drifted off ray at t=\(t)")
            // Symmetric under swapping A and B.
            let rev = OrbitCamera.blend(close, start, 1 - t)
            #expect(isClose(mid.target, rev.target, within: 1e-9))
            #expect(abs(mid.distance - rev.distance) < 1e-9)
        }
        // Equal distances fall back to linear target interpolation.
        let panned = OrbitCamera(target: [2, -1, 0.5], distance: start.distance, yaw: start.yaw, pitch: start.pitch)
        let half = OrbitCamera.blend(start, panned, 0.5)
        #expect(isClose(half.target, [1, -0.5, 0.25], within: 1e-12))
    }

    @Test func toneMapSwitchesAtHalfway() {
        let a = Post(toneMap: .aces), b = Post(toneMap: .agx)
        #expect(Post.blend(a, b, 0.49).toneMap == .aces)
        #expect(Post.blend(a, b, 0.5).toneMap == .agx)
    }

    /// Every in-between scene is still inside the allowed ranges.
    @Test func blendsStayClamped() {
        for t in stride(from: 0.0, through: 1, by: 0.125) {
            let mixed = SceneModel.blend(Self.a, Self.b, t)
            #expect(mixed.camera == mixed.camera.clamped())
            #expect(mixed.lens == mixed.lens.clamped())
            #expect(mixed.post == mixed.post.clamped())
        }
    }

    // MARK: Editing keys

    @Test func addingAtAKeyReplacesItsScene() {
        var timeline = Self.twoKeys()
        let id = timeline.moments[0].id
        #expect(timeline.addKey(Self.b, at: 1.005) == 1)
        #expect(timeline.moments.count == 2 && timeline.moments[0].id == id && timeline.sceneAtKey(0) == Self.b)
    }

    @Test func keysStayInOrder() {
        var timeline = Self.twoKeys()
        #expect(timeline.addKey(Self.b, at: 2) == 2)
        #expect(timeline.addKey(Self.b, at: 0) == 0)
        #expect(timeline.moments.map(\.time) == [0, 1, 2, 3])
        for track in Track.Name.allCases { #expect(timeline.track(track).keys.map(\.time) == [0, 1, 2, 3]) }
    }

    /// At the clip's very end or start there may be no room a gap away from a key just inside
    /// it: the new key joins that key's moment instead of sitting closer than a gap, which
    /// couldn't be dragged and moved on the next open (`clamped()`).
    @Test func addingWithNoRoomJoinsTheNeighbour() {
        var timeline = Timeline()
        timeline.addKey(Self.a, at: 9.985)
        #expect(timeline.addKey(Self.b, at: 10) == 9.985)
        #expect(timeline.moments.count == 1 && timeline.sceneAtKey(0) == Self.b)
        timeline.addKey(Self.a, at: 0.015)
        #expect(timeline.addKey(Self.b, at: 0) == 0.015)
        #expect(timeline.moments.map(\.time) == [0.015, 9.985])
        #expect(timeline.clamped() == timeline)
    }

    @Test func keysNeverPassEachOther() {
        var timeline = Self.twoKeys()
        timeline.retimeMoment(at: 0, to: 5)
        #expect(timeline.moments[0].time == 3 - Timeline.minimumGap)
        timeline.retimeMoment(at: 1, to: -4)
        #expect(abs(timeline.moments[1].time - 3) < 1e-9)  // can't go back: its neighbour is right there
        timeline.retimeMoment(at: 1, to: 50)
        #expect(timeline.moments[1].time == timeline.length)
        for track in Track.Name.allCases { #expect(timeline.track(track).keys.map(\.time) == timeline.moments.map(\.time)) }
    }

    @Test func lengthNeverCutsOffTheLastKey() {
        var timeline = Self.twoKeys()
        timeline.length = 2
        #expect(timeline.length == 3)
        timeline.length = .nan
        #expect(timeline.length == 10)
    }

    // MARK: Smooth camera path

    /// Four keys swinging the camera round and back out: yaw −90, 0, 90, 90; distance 1, 4, 2, 2.
    static func swing(_ path: Timeline.CameraPath) -> Timeline {
        var timeline = Timeline(cameraPath: path)
        for (i, (yaw, distance)) in [(-90.0, 1.0), (0, 4), (90, 2), (90, 2)].enumerated() {
            var scene = SceneModel()
            scene.camera.yaw = yaw
            scene.camera.distance = distance
            timeline.addKey(scene, at: Double(i) * 2)
        }
        return timeline
    }

    @Test func smoothPathPassesExactlyThroughKeys() {
        let timeline = Self.swing(.smooth)
        for key in timeline.track(.camera).keys { #expect(timeline.scene(at: key.time)?.camera == key.scene.camera) }
    }

    /// The point of a monotone curve: between two keys no value goes beyond theirs.
    @Test func smoothPathNeverOvershoots() throws {
        let timeline = Self.swing(.smooth)
        for time in stride(from: 0.0, through: 6, by: 0.05) {
            let camera = try #require(timeline.scene(at: time)).camera
            let i = min(Int(time / 2), 2)
            let a = timeline.sceneAtKey(i).camera, b = timeline.sceneAtKey(i + 1).camera
            #expect(camera.distance >= min(a.distance, b.distance) - 1e-9 && camera.distance <= max(a.distance, b.distance) + 1e-9)
            #expect(camera.yaw >= min(a.yaw, b.yaw) - 1e-9 && camera.yaw <= max(a.yaw, b.yaw) + 1e-9)
        }
    }

    /// With the second key moved to 1 s, straight yaw runs at 90°/s before it and 30°/s after
    /// (a corner); smooth keeps the same speed on both sides.
    @Test func smoothPathHasNoCornerAtAKey() throws {
        func yawSpeed(_ timeline: Timeline, _ time: Double) throws -> Double {
            let after = try #require(timeline.scene(at: time + 0.0001)).camera.yaw
            let before = try #require(timeline.scene(at: time - 0.0001)).camera.yaw
            return (after - before) / 0.0002
        }
        var timeline = Self.swing(.smooth)
        timeline.retimeMoment(at: 1, to: 1)  // uneven gaps: straight speeds differ on each side
        // Close either side of the key, so the curve's ordinary bending hardly counts.
        let before = try yawSpeed(timeline, 0.999), after = try yawSpeed(timeline, 1.001)
        #expect(abs(before - after) < 1)
        timeline.cameraPath = .straight
        #expect(abs(try yawSpeed(timeline, 0.999) - yawSpeed(timeline, 1.001)) > 30)
    }

    /// Smooth path keeps a deep zoom-in along the ray (never plunging past the surface) while
    /// preserving smooth target velocity on constant-distance pans.
    @Test func smoothPathZoomStaysAlongRayAndConstantDistancePanStaysSmooth() throws {
        let start = OrbitCamera(target: [0, 0, 0], distance: 5.6, yaw: 0, pitch: 0, fieldOfView: 42)
        let surface = SIMD3<Double>(0, 0, 1.6)
        var mid = start
        mid.dolly(by: 0.1, towards: surface)
        var close = start
        close.dolly(by: 0.01, towards: surface)
        var zoomTimeline = Timeline(cameraPath: .smooth)
        for (i, cam) in [start, mid, close].enumerated() {
            var s = SceneModel()
            s.camera = cam
            zoomTimeline.addKey(s, at: Double(i) * 2)
        }
        for time in stride(from: 0.1, through: 3.9, by: 0.1) {
            let c = try #require(zoomTimeline.scene(at: time)).camera
            #expect(c.position.z > surface.z, "smooth path plunged inside surface at t=\(time): z=\(c.position.z)")
            #expect(abs(c.position.x) < 1e-9 && abs(c.position.y) < 1e-9)
        }

        // Constant-distance pan across uneven gaps keeps matching target speed across the middle key.
        var panTimeline = Timeline(cameraPath: .smooth)
        for (time, x) in [(0.0, 0.0), (1.0, 2.0), (4.0, 4.0)] {
            var s = SceneModel()
            s.camera = OrbitCamera(target: [x, 0, 0], distance: 5, yaw: 0, pitch: 0)
            panTimeline.addKey(s, at: time)
        }
        let atMid = try #require(panTimeline.scene(at: 1.0)).camera.target.x
        let beforeMid = try #require(panTimeline.scene(at: 0.999)).camera.target.x
        let afterMid = try #require(panTimeline.scene(at: 1.001)).camera.target.x
        let beforeSpeed = (atMid - beforeMid) / 0.001
        let afterSpeed = (afterMid - atMid) / 0.001
        #expect(abs(beforeSpeed - afterSpeed) < 0.05)
    }

    /// Yaw from 170° to −170° and on: the curve goes the short way through 180°, never back round.
    @Test func smoothYawGoesTheShortWayRound() throws {
        var timeline = Timeline(cameraPath: .smooth)
        for (i, yaw) in [150.0, 170, -170, -150].enumerated() {
            var scene = SceneModel()
            scene.camera.yaw = yaw
            timeline.addKey(scene, at: Double(i))
        }
        let midYaw = try #require(timeline.scene(at: 1.5)).camera.yaw
        #expect(abs(abs(midYaw) - 180) < 1)
    }

    /// Keys at one time (a hand-edited file) are pushed apart, so the smooth path never divides by zero.
    @Test func keysAtOneTimeArePushedApart() throws {
        let json = #"{ "format": "foldscape-scene", "version": 2, "scene": {}, "timeline": { "tracks": { "camera": ["#
            + #"{ "time": 1, "settings": {} }, { "time": 2, "settings": {} }, { "time": 2, "settings": { "camera": { "yaw": 40 } } }, { "time": 3, "settings": {} } ] } } }"#
        let timeline = try SceneFile.contents(from: Data(json.utf8)).timeline
        #expect(timeline.moments.map(\.time) == [1, 2, 2 + Timeline.minimumGap, 3])
        let camera = try #require(timeline.scene(at: 1.5)).camera
        #expect(camera.position.x.isFinite && camera.yaw.isFinite)
    }

    // MARK: Files

    // MARK: Moving the cursor (step 35)

    @Test func previousAndNextKeySkipTheKeyUnderTheCursor() {
        let timeline = Self.twoKeys()  // keys at 1 s and 3 s, 10 s long
        #expect(timeline.previousKeyTime(before: 3) == 1)
        #expect(timeline.previousKeyTime(before: 3.005) == 1)  // within half a gap: on the 3 s key
        #expect(timeline.previousKeyTime(before: 1) == 0)       // the start
        #expect(timeline.nextKeyTime(after: 1) == 3)
        #expect(timeline.nextKeyTime(after: 2) == 3)
        #expect(timeline.nextKeyTime(after: 3) == 10)           // the end
        #expect(Timeline().nextKeyTime(after: 0) == 10 && Timeline().previousKeyTime(before: 5) == 0)
    }

    /// The lookups take a list of moments made without comparing keys (step 68b-2): they must
    /// find what the strip's full list shows, `changes` included, on every row.
    @Test func lookingUpAMomentAgreesWithTheStripsList() {
        var timeline = Timeline()
        timeline.addKey(Self.a, at: 1)
        timeline.addKey(Self.b, at: 3)
        timeline.addKey(Self.b, at: 5)                    // changes nothing from the key before
        timeline.addKey(Self.a, at: 5, in: [.camera])     // but for the camera
        timeline.addKey(Self.a, at: 7, in: [.shape, .lens])
        let rows = [Track.Name.allCases] + Track.Name.allCases.map { [$0] } + Lane.allCases.map(\.tracks)
        var changes = Set<Bool>()
        for row in rows {
            let moments = timeline.moments(in: row)
            for (i, moment) in moments.enumerated() {
                changes.insert(moment.changes)
                for time in [moment.time, moment.time + 0.004, moment.time - 0.004] {
                    #expect(timeline.moment(at: time, in: row) == moment)
                    #expect(timeline.momentIndex(at: time, in: row) == i)
                }
                #expect(timeline.index(of: moment.id, in: row) == i)
            }
            #expect(timeline.moment(at: 2, in: row) == nil && timeline.momentIndex(at: 2, in: row) == nil)
        }
        #expect(changes == [true, false])  // the clip has both kinds of mark
    }

    @Test func playbackKeepsToTheClockAndLoopsOrStops() {
        let start = ContinuousClock.now
        let run = Playback(startTime: 1, startInstant: start)
        #expect(abs(run.time(at: start.advanced(by: .seconds(2)), length: 10, loops: true) - 3) < 1e-9)
        #expect(abs(run.time(at: start.advanced(by: .seconds(11)), length: 10, loops: true) - 2) < 1e-9)  // 12 s wraps
        #expect(run.time(at: start.advanced(by: .seconds(11)), length: 10, loops: false) == 10)  // stops
        // Even an instant earlier than start never yields a negative timestamp.
        #expect(run.time(at: start.advanced(by: .seconds(-5)), length: 10, loops: true) == 1)
    }

    @Test func savedBesideTheSceneAndReadBack() throws {
        var timeline = Self.twoKeys(.ease, .hold)
        timeline.length = 12
        timeline.cameraPath = .straight
        let data = try SceneFile.data(for: Self.b, timeline: timeline)
        #expect(try SceneFile.contents(from: data) == SceneFile.Contents(scene: Self.b, timeline: timeline))
    }

    /// A key block copied by hand in a file keeps its "id": loading gives the copy one of its own,
    /// or the first edit (which matches cameras by id) would give both keys the first one's camera.
    /// The new id is the same on every load, or a video folder would not recognise its own video.
    @Test func aCopiedKeyInAFileGetsAnIdOfItsOwn() throws {
        let id = "11111111-2222-3333-4444-555555555555"
        func key(_ time: Int, _ settings: String) -> String {
            #"{ "id": "\#(id)", "time": \#(time), "settings": { \#(settings) } }"#
        }
        let camera = [(0, 10), (2, 50), (4, 90)].map { key($0, #""camera": { "yaw": \#($1) }"#) }.joined(separator: ", ")
        // Ids are looked up across tracks too: a mark on the All keys row has its first key's.
        let json = #"{ "format": "foldscape-scene", "version": 2, "scene": {}, "timeline": { "tracks": { "camera": ["#
            + camera + #"], "sky": ["# + key(6, "") + "] } } }"
        let contents = try SceneFile.contents(from: Data(json.utf8))
        let timeline = contents.timeline
        #expect(contents.leftOut.isEmpty)
        #expect(Set(timeline.tracks.flatMap(\.keys).map(\.id)).count == 4)
        #expect(timeline.track(.camera).keys[0].id.uuidString == id)
        #expect(timeline.moments.map { timeline.index(of: $0.id) } == [0, 1, 2, 3])

        var edited = timeline
        edited.keepCameras(from: timeline)
        #expect(edited.track(.camera).keys.map(\.scene.camera.yaw) == [10, 50, 90])

        #expect(try SceneFile.contents(from: Data(json.utf8)).timeline == timeline)
        #expect(try #require(VideoFolder.asSaved(timeline)).timeline == timeline)
    }

    /// Single scenes write no timeline, so presets and older files read as before.
    @Test func emptyTimelineIsNotWritten() throws {
        let json = String(decoding: try SceneFile.data(for: Self.b), as: UTF8.self)
        #expect(json.contains("timeline") == false)
    }

    @Test func badTimelineIsClampedOrDropped() throws {
        let clamped = #"{ "format": "foldscape-scene", "version": 2, "scene": {}, "timeline": { "length": 0, "tracks": { "camera": ["#
            + #"{ "time": 9000, "easing": "bounce", "settings": { "camera": { "pitch": 400 } } }, { "time": -3, "settings": {} } ] } } }"#
        let timeline = try SceneFile.contents(from: Data(clamped.utf8)).timeline
        #expect(timeline.moments.map(\.time) == [0, Timeline.lengthRange.upperBound])
        #expect(timeline.length == Timeline.lengthRange.upperBound)
        #expect(timeline.moments[1].easing == .steady)
        #expect(timeline.sceneAtKey(1).camera.pitch == OrbitCamera.pitchLimit)

        let damaged = #"{ "format": "foldscape-scene", "version": 2, "scene": { "fractal": { "scale": 2.5 } }, "timeline": { "tracks": 3 } }"#
        let contents = try SceneFile.contents(from: Data(damaged.utf8))
        #expect(contents.scene.fractal.scale == 2.5 && contents.timeline == Timeline())
    }
}
