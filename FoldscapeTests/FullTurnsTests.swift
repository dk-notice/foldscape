import Foundation
import simd
import Testing
@testable import Foldscape

/// Full turns between keys (step 38d): a Camera or Placement key adds whole turns on the way to
/// the next, so two equal keys make a perfect spin.
@Suite(.tags(.model))
nonisolated struct FullTurnsTests {
    /// Two keys in every track holding the same scene, at 0 s and 4 s, Steady; the first key of
    /// `tracks` adds `turns`.
    static func spin(_ turns: Int, in tracks: [Track.Name], scene: SceneModel = SceneModel()) -> Timeline {
        var timeline = Timeline()
        timeline.addKey(scene, at: 0)
        timeline.addKey(scene, at: 4)
        timeline.setTurns(turns, ofMomentAt: 0, in: tracks)
        return timeline
    }

    static func yaw(_ timeline: Timeline, at time: Double) throws -> Double {
        try #require(timeline.scene(at: time)).camera.yaw
    }

    /// Degrees from `a` to `b` the short way, for comparing yaws across ±180°.
    static func turned(from a: Double, to b: Double) -> Double { remainder(b - a, 360) }

    // MARK: Playback

    @Test(arguments: [1, -1, 3])
    func twoEqualCameraKeysOrbitEvenly(turns: Int) throws {
        let timeline = Self.spin(turns, in: [.camera])
        let start = SceneModel().camera.yaw
        // A quarter of the time, a quarter of each turn: with one turn, 90°; with three, 270°.
        #expect(abs(Self.turned(from: start, to: try Self.yaw(timeline, at: 1)) - remainder(Double(turns) * 90, 360)) < 1e-9)
        // The keys stay exact.
        #expect(timeline.scene(at: 0) == SceneModel())
        #expect(timeline.scene(at: 4) == SceneModel())
    }

    @Test func turnsAddToTheShortWay() throws {
        var a = SceneModel(), b = SceneModel()
        a.camera.yaw = 0
        b.camera.yaw = 90
        var timeline = Timeline()
        timeline.addKey(a, at: 0)
        timeline.addKey(b, at: 4)
        timeline.setTurns(1, ofMomentAt: 0, in: [.camera])
        // 90° + 360° in 4 s: 112.5° a second.
        #expect(abs(try Self.yaw(timeline, at: 2) - remainder(225, 360)) < 1e-9)
    }

    @Test func theSmoothPathSpinsOneWayWithoutOvershoot() throws {
        var timeline = Timeline(length: 8)
        for time in [0.0, 4, 8] { timeline.addKey(SceneModel(), at: time) }
        timeline.setTurns(1, ofMomentAt: 0, in: [.camera])
        timeline.setTurns(1, ofMomentAt: 1, in: [.camera])
        #expect(timeline.cameraPath == .smooth)
        // Unrolled yaw keeps rising, a turn per 4 s, with no step backwards.
        var unrolled = SceneModel().camera.yaw, previous = unrolled
        for step in 1...160 {
            let yaw = try Self.yaw(timeline, at: Double(step) * 0.05)
            unrolled += Self.turned(from: previous, to: yaw)
            previous = yaw
            if step == 80 { #expect(abs(unrolled - SceneModel().camera.yaw - 360) < 1e-6) }
        }
        #expect(abs(unrolled - SceneModel().camera.yaw - 720) < 1e-6)
    }

    @Test func theSmoothPathNeverTurnsBack() throws {
        var timeline = Timeline(length: 8)
        for time in [0.0, 4, 8] { timeline.addKey(SceneModel(), at: time) }
        timeline.setTurns(1, ofMomentAt: 0, in: [.camera])
        var previous = try Self.yaw(timeline, at: 0)
        for step in 1...160 {
            let yaw = try Self.yaw(timeline, at: Double(step) * 0.05)
            // Never backwards (the second stretch stands still, its keys being equal).
            #expect(Self.turned(from: previous, to: yaw) >= -1e-9)
            previous = yaw
        }
    }

    @Test func aTiltedShapeSpinsAboutTheUpAxis() throws {
        var scene = SceneModel()
        scene.placement.rotation = [30, 0, 10]
        let timeline = Self.spin(1, in: [.placement], scene: scene)
        let tilt = Rotation.matrix(degrees: scene.placement.rotation)
        for (time, degrees) in [(1.0, 90.0), (2, 180), (3, 270)] {
            let spin = simd_double3x3(simd_quatd(angle: degrees * .pi / 180, axis: [0, 1, 0]))
            let played = Rotation.matrix(degrees: try #require(timeline.scene(at: time)).placement.rotation)
            let expected = spin * tilt
            for column in 0..<3 { #expect(isClose(played[column], expected[column], within: 1e-9)) }
        }
        #expect(timeline.scene(at: 4) == scene)
    }

    @Test func otherTracksAndTheLastKeyNeverTurn() {
        let timeline = Self.spin(2, in: Track.Name.allCases)
        for name in Track.Name.allCases {
            #expect(timeline.track(name).keys[0].turns == (name.canTurn ? 2 : 0))
            #expect(timeline.track(name).keys[1].turns == 0)
        }
        #expect(timeline.canTurn(momentAt: 0, in: [.camera]))
        #expect(timeline.canTurn(momentAt: 1, in: [.camera]) == false)
        #expect(timeline.canTurn(momentAt: 0, in: [.surface]) == false)
        #expect(timeline.turns(ofMomentAt: 0, in: Lane.shape.tracks) == 2)
    }

    // MARK: Editing

    /// A key added anywhere inside a spin, holding the picture there, leaves the motion as it was.
    @Test(arguments: [Track.Name.camera, .placement])
    func aKeyAddedInsideASpinKeepsTheMotion(track: Track.Name) throws {
        var scene = SceneModel()
        scene.camera.yaw = 20
        let before = Self.spin(3, in: [track], scene: scene)
        for time in [0.7, 1.3, 2, 3.6] {
            var after = before
            after.addKey(try #require(before.scene(at: time)), at: time, in: [track])
            let keys = after.track(track).keys
            #expect(keys.count == 3)
            #expect(keys[0].turns + keys[1].turns == 3)
            for step in 1..<40 {
                let t = Double(step) * 0.1
                let a = try #require(before.scene(at: t)), b = try #require(after.scene(at: t))
                #expect(abs(Self.turned(from: a.camera.yaw, to: b.camera.yaw)) < 1e-6)
                let ma = Rotation.matrix(degrees: a.placement.rotation), mb = Rotation.matrix(degrees: b.placement.rotation)
                for column in 0..<3 { #expect(isClose(ma[column], mb[column], within: 1e-6)) }
            }
        }
    }

    /// On the smooth path the yaw doesn't grow evenly between keys: here it is up to 213° ahead of
    /// an even spin. A key added there must still keep the turns before and after it as played.
    /// At the key the count is exact. Around it the curve through one more key bends differently
    /// (51° at most here, over four turns), so there it only has to stay well inside a turn: a turn
    /// on the wrong side of the key would show as 360°.
    @Test(arguments: [4, -4])
    func aKeyAddedInsideASmoothSpinKeepsTheMotion(turns: Int) throws {
        var before = Timeline(length: 10)
        for time in [0.0, 5, 10] { before.addKey(SceneModel(), at: time) }
        before.setTurns(turns, ofMomentAt: 0, in: [.camera])
        #expect(before.cameraPath == .smooth)
        /// Degrees turned since the start, every 0.05 s, followed across ±180°.
        func turnedSoFar(_ timeline: Timeline) throws -> [Double] {
            var total = 0.0, previous = try Self.yaw(timeline, at: 0)
            return try (1...200).map { step in
                let yaw = try Self.yaw(timeline, at: Double(step) * 0.05)
                total += Self.turned(from: previous, to: yaw)
                previous = yaw
                return total
            }
        }
        let played = try turnedSoFar(before)
        for step in [20, 50, 67, 84] {
            let time = Double(step) * 0.05
            var after = before
            after.addKey(try #require(before.scene(at: time)), at: time, in: [.camera])
            let now = try turnedSoFar(after)
            #expect(abs(now[step - 1] - played[step - 1]) < 1e-6, "key added at \(time) s")
            let furthest = zip(played, now).map { abs($0 - $1) }.max() ?? 0
            #expect(furthest < 90, "key added at \(time) s: \(furthest)° off")
        }
    }

    /// Between differently tilted keys the new stretches can't follow the old path exactly, but
    /// they must keep spinning the same way: halfway along each, the shape stays near where it was.
    @Test func aKeyAddedBetweenTiltedKeysKeepsTheSpinsWay() throws {
        var a = SceneModel(), b = SceneModel()
        a.placement.rotation = [40, 0, 0]
        b.placement.rotation = [0, 150, 60]
        var before = Timeline()
        before.addKey(a, at: 0)
        before.addKey(b, at: 4)
        before.setTurns(1, ofMomentAt: 0, in: [.placement])
        func angleBetween(_ x: SceneModel, _ y: SceneModel) -> Double {
            let qx = Rotation.quaternion(degrees: x.placement.rotation), qy = Rotation.quaternion(degrees: y.placement.rotation)
            return (qy * qx.inverse).angle * 180 / .pi
        }
        for step in 1..<40 {
            let time = Double(step) * 0.1
            var after = before
            after.addKey(try #require(before.scene(at: time)), at: time, in: [.placement])
            for check in [time / 2, (time + 4) / 2] {
                let angle = angleBetween(try #require(before.scene(at: check)), try #require(after.scene(at: check)))
                #expect(min(angle, 360 - angle) < 45, "added at \(time) s, checked at \(check) s")
            }
        }
    }

    @Test func deletingAKeyKeepsItsTurns() {
        var timeline = Timeline(length: 8)
        for time in [0.0, 4, 8] { timeline.addKey(SceneModel(), at: time) }
        timeline.setTurns(1, ofMomentAt: 0, in: [.camera])
        timeline.setTurns(2, ofMomentAt: 1, in: [.camera])
        var middle = timeline
        middle.removeMoment(at: 1, in: [.camera])
        #expect(middle.track(.camera).keys.map(\.turns) == [3, 0])
        // A key left last has nothing to turn towards.
        var last = timeline
        last.removeMoment(at: 2, in: [.camera])
        #expect(last.track(.camera).keys.map(\.turns) == [1, 0])
    }

    // MARK: Showing it

    @Test func theEndOfASpinIsNotHollowAndSaysSo() {
        let timeline = Self.spin(1, in: [.camera])
        #expect(timeline.moments(in: [.camera]).map(\.changes) == [true, true])
        #expect(Self.spin(0, in: [.camera]).moments(in: [.camera]).map(\.changes) == [true, false])
        #expect(timeline.changeSummary(at: 0, in: [.camera]) == ["First key: where this track starts",
                                                                 "Then +1 full turn to the next key"])
        #expect(timeline.changeSummary(at: 4, in: [.camera]) == ["+1 full turn on the way here"])
        #expect(Self.spin(-2, in: [.camera]).changeSummary(at: 4, in: [.camera]) == ["−2 full turns on the way here"])
    }

    @Test func aSpinMarksItsTurnInTheInspector() {
        #expect(Self.spin(1, in: [.camera]).animatedPaths() == ["camera.yaw"])
        #expect(Self.spin(1, in: [.camera]).changedPaths(at: 4, in: [.camera]) == ["camera.yaw"])
        #expect(Self.spin(1, in: [.placement]).animatedPaths() == ["placement.rotation[1]"])
        var tilted = SceneModel()
        tilted.placement.rotation = [30, 0, 0]
        #expect(Self.spin(1, in: [.placement], scene: tilted).animatedPaths().count == 3)
        #expect(Self.spin(0, in: [.camera]).animatedPaths().isEmpty)
    }

    // MARK: Saving

    @Test func turnsAreSavedOnlyWhereTheyAre() throws {
        let timeline = Self.spin(-2, in: [.camera, .placement])
        let data = try JSONEncoder().encode(timeline)
        #expect(try JSONDecoder().decode(Timeline.self, from: data) == timeline)
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.components(separatedBy: "\"turns\"").count - 1 == 2)
        let plain = String(decoding: try JSONEncoder().encode(Self.spin(0, in: [.camera])), as: UTF8.self)
        #expect(plain.contains("turns") == false)
    }

    @Test func aLoadedFileKeepsTurnsInRangeAndOffTheLastKey() throws {
        var timeline = Self.spin(1, in: [.camera])
        // As a hand-edited file might hold them.
        var object = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(timeline)) as? [String: Any])
        var tracks = try #require(object["tracks"] as? [String: Any])
        var camera = try #require(tracks["camera"] as? [[String: Any]])
        camera[0]["turns"] = 99
        camera[1]["turns"] = 5
        var surface = try #require(tracks["surface"] as? [[String: Any]])
        surface[0]["turns"] = 4
        tracks["camera"] = camera
        tracks["surface"] = surface
        object["tracks"] = tracks
        timeline = try JSONDecoder().decode(Timeline.self, from: JSONSerialization.data(withJSONObject: object)).clamped()
        #expect(timeline.track(.camera).keys.map(\.turns) == [20, 0])
        #expect(timeline.track(.surface).keys[0].turns == 0)
    }
}
