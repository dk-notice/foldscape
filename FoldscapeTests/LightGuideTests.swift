import Foundation
import Testing
import simd
@testable import Foldscape

/// Step 83: the Light Guide, the shown Local light's outline over the window's picture
/// (`LightGuide`): where its bulb, aim, aim line and beam rim fall in the picture, and when
/// the window draws it. The drawing itself (`ViewportView`'s layers) was looked at in the app.
nonisolated struct LightGuideTests {
    static let camera = TravellingLightTests.camera
    static let centre = TravellingLightTests.centre
    /// A wide window and an upright phone frame.
    static let aspects = [1.6, 9.0 / 16]
    /// None, and both ends of Lens Distortion's range.
    static let bends = [0, Post.lensDistortionRange.upperBound, Post.lensDistortionRange.lowerBound]
    /// Points of the picture, its middle and near its edges, 0…1 across and down.
    static let picturePoints: [SIMD2<Double>] = [[0.5, 0.5], [0.3, 0.4], [0.9, 0.12], [0.05, 0.95], [0.62, 0.8]]

    /// The way a camera ray goes through a point of the rendered picture, as `generateRay`
    /// in CameraRay.h sends it: not a unit vector, its part along the view is 1.
    static func ray(through at: SIMD2<Double>, aspect: Double) -> SIMD3<Double> {
        let across = (2 * at.x - 1) * camera.tanHalfFieldOfView * aspect
        let upwards = (1 - 2 * at.y) * camera.tanHalfFieldOfView
        return camera.forward + across * camera.right + upwards * camera.up
    }

    /// The world point `depth` ahead of the camera that the window shows at `at`: the present
    /// pass reads the rendered picture there at `ViewportRenderer.distorted` of it.
    static func point(shownAt at: SIMD2<Double>, depth: Double, aspect: Double, bend: Double) -> SIMD3<Double> {
        let read = ViewportRenderer.distorted(at, aspect: aspect, amount: bend)
        return camera.position + depth * ray(through: read, aspect: aspect)
    }

    static func guide(_ light: Light, aspect: Double = 1.6, bend: Double = 0) -> LightGuide? {
        LightGuide(light: light, camera: camera, around: centre, aspect: aspect, lensDistortion: bend)
    }

    /// A light standing at one world point and aimed at another, held each way in turn.
    static func lights(at position: SIMD3<Double>, aimedAt aim: SIMD3<Double>) -> [Light] {
        LightSpotTests.placements.map { placement in
            var light = TravellingLightTests.light(placement)
            light.stand(at: position, aimedAt: aim, camera: camera, around: centre)
            return light
        }
    }

    // MARK: Where the parts fall

    /// The fault this catches: a guide that sits beside what it marks, in a bent picture or an
    /// upright one above all (the present pass's mapping the wrong way round, or the aspect
    /// on the wrong axis).
    @Test(.tags(.model)) func theBulbAndTheAimAreDrawnWhereThePictureShowsThem() throws {
        var misses: [String] = []
        for aspect in Self.aspects {
            for bend in Self.bends {
                for (index, at) in Self.picturePoints.enumerated() {
                    let other = Self.picturePoints[(index + 2) % Self.picturePoints.count]
                    let bulb = Self.point(shownAt: at, depth: 1.7, aspect: aspect, bend: bend)
                    let aim = Self.point(shownAt: other, depth: 5.2, aspect: aspect, bend: bend)
                    for light in Self.lights(at: bulb, aimedAt: aim) {
                        let guide = try #require(Self.guide(light, aspect: aspect, bend: bend))
                        let bulbOff = guide.bulb.map { simd_distance($0, at) } ?? .infinity
                        let aimOff = guide.aim.map { simd_distance($0, other) } ?? .infinity
                        // The line joins them, whatever bend it takes on the way.
                        let ends = guide.aimLine.count == 1
                            ? max(simd_distance(guide.aimLine[0][0], at), simd_distance(guide.aimLine[0].last!, other))
                            : .infinity
                        if max(bulbOff, aimOff, ends) > 1e-6 {
                            misses.append("aspect \(aspect) bend \(bend) \(light.placement): bulb \(bulbOff) aim \(aimOff) line \(ends)")
                        }
                    }
                }
            }
        }
        #expect(misses.isEmpty, "\(misses.count) misplaced: \(misses.prefix(3))")
    }

    @Test(.tags(.model)) func aLightNeverAimedHasItsCrossOnTheMiddleItStandsAround() throws {
        // A travelling light stands around the camera's target, which is the picture's middle.
        let travelling = try #require(Self.guide(TravellingLightTests.light(.travels), bend: 0.3))
        #expect(simd_distance(try #require(travelling.aim), [0.5, 0.5]) < 1e-9)
        // A fixed one around the shape's placed middle.
        let fixed = try #require(Self.guide(TravellingLightTests.light(.fixed)))
        let picture = LightGuide.Picture(camera: Self.camera, aspect: 1.6, lensDistortion: 0)
        #expect(simd_distance(try #require(fixed.aim), try #require(picture.shown(Self.centre))) < 1e-9)
    }

    /// Straight lines bow in a bent picture: a line drawn straight between its two ends would
    /// leave the beam it follows.
    @Test(.tags(.model)) func theAimLineBendsWithThePicture() throws {
        let aspect = 1.6
        let (from, to) = (SIMD2<Double>(0.08, 0.1), SIMD2<Double>(0.92, 0.15))
        func middleSag(bend: Double) throws -> Double {
            let bulb = Self.point(shownAt: from, depth: 2, aspect: aspect, bend: bend)
            let aim = Self.point(shownAt: to, depth: 2, aspect: aspect, bend: bend)
            let line = try #require(Self.guide(Self.lights(at: bulb, aimedAt: aim)[0], aspect: aspect, bend: bend)?.aimLine.first)
            let middle = line[line.count / 2]
            return middle.y - (from.y + to.y) / 2
        }
        #expect(abs(try middleSag(bend: 0)) < 1e-9, "unbent, it is straight")
        // Barrel distortion pushes the middle of a line near the top edge towards that edge.
        #expect(try middleSag(bend: 0.5) < -0.01)
        #expect(try middleSag(bend: -0.5) > 0.01)
    }

    // MARK: The bulb's outline

    @Test(.tags(.model)) func theOutlineIsTheRimOfTheBulbsBallAsTheCameraSeesIt() throws {
        let aspect = 1.6
        let position = Self.point(shownAt: [0.35, 0.4], depth: 1.2, aspect: aspect, bend: 0)
        var light = Self.lights(at: position, aimedAt: Self.camera.target)[0]
        light.localRadius = 0.4
        let outline = try #require(Self.guide(light, aspect: aspect)?.bulbOutline)
        #expect(outline.count == 1)
        let run = try #require(outline.first)
        #expect(run.first == run.last, "closed")
        // Every point's ray from the camera just touches the ball: it passes its middle at
        // the radius. (A circle of the radius's size about the middle would pass outside.)
        let worst = run.map { at -> Double in
            let way = simd_normalize(Self.ray(through: at, aspect: aspect))
            return abs(simd_length(simd_cross(position - Self.camera.position, way)) - 0.4)
        }.max() ?? .infinity
        #expect(worst < 1e-9)
    }

    @Test(.tags(.model)) func aPointLightAndABulbTheCameraIsInsideHaveNoOutline() throws {
        let position = Self.point(shownAt: [0.35, 0.4], depth: 1.2, aspect: 1.6, bend: 0)
        var light = Self.lights(at: position, aimedAt: Self.camera.target)[0]
        light.localRadius = 0
        let point = try #require(Self.guide(light))
        #expect(point.bulbOutline.isEmpty)
        #expect(point.bulb != nil, "its middle is still marked")
        light.localRadius = 5
        #expect(try #require(Self.guide(light)).bulbOutline.isEmpty)
    }

    // MARK: Behind the camera

    @Test(.tags(.model)) func aBulbBehindTheCameraKeepsItsCrossAndALineThatLeavesThePictureTowardsIt() throws {
        // Behind the camera and to its right.
        let behind = Self.camera.position - 0.5 * Self.camera.forward + 0.4 * Self.camera.right
        for light in Self.lights(at: behind, aimedAt: Self.camera.target) {
            let guide = try #require(Self.guide(light))
            #expect(guide.bulb == nil)
            #expect(guide.bulbOutline.isEmpty)
            #expect(simd_distance(try #require(guide.aim), [0.5, 0.5]) < 1e-9)
            let line = try #require(guide.aimLine.first)
            #expect(simd_distance(try #require(line.last), [0.5, 0.5]) < 1e-9, "it ends on the aim")
            #expect(try #require(line.first).x > 1, "and comes in over the right edge: \(line.first!)")
            #expect(abs(try #require(line.first).y - 0.5) < 1e-6, "level with the camera")
        }
        // Both ends behind the camera: nothing of the line shows.
        let alsoBehind = Self.camera.position - 2 * Self.camera.forward
        let guide = try #require(Self.guide(Self.lights(at: behind, aimedAt: alsoBehind)[0]))
        #expect(guide.isEmpty)
    }

    /// The fault this catches: a line cut into pieces all the way to an end far off the
    /// picture, which left one straight piece across a bent picture, or under pincushion (whose
    /// far points can't be placed) no line at all.
    @Test(.tags(.model)) func theLineToABulbBehindTheCameraFollowsABentPictureToItsEdge() throws {
        let aspect = 1.6
        let behind = Self.camera.position - 0.5 * Self.camera.forward + 0.4 * Self.camera.right + 0.1 * Self.camera.up
        for bend in [Post.lensDistortionRange.upperBound, Post.lensDistortionRange.lowerBound] {
            let shownAim = SIMD2<Double>(0.35, 0.2)
            let aim = Self.point(shownAt: shownAim, depth: 3, aspect: aspect, bend: bend)
            let light = Self.lights(at: behind, aimedAt: aim)[0]
            // The same line in the picture before it is bent: straight, through these two points.
            let straight = try #require(Self.guide(light, aspect: aspect, bend: 0)?.aimLine.first)
            let (from, along) = (straight[0], simd_normalize(try #require(straight.last) - straight[0]))

            let line = try #require(Self.guide(light, aspect: aspect, bend: bend)?.aimLine.first, "bend \(bend)")
            #expect(simd_distance(try #require(line.last), shownAim) < 1e-6, "it ends on the aim")
            let inPicture = line.filter { (0...1).contains($0.x) && (0...1).contains($0.y) }
            #expect(inPicture.count >= 10, "bend \(bend): \(inPicture.count) points across the picture")
            #expect(line.contains { !(0...1).contains($0.x) || !(0...1).contains($0.y) }, "bend \(bend): it runs off the picture")
            // Each point shows a point of the straight line: where the present pass reads it.
            let worst = inPicture.map { at -> Double in
                let read = ViewportRenderer.distorted(at, aspect: aspect, amount: bend) - from
                return abs(read.x * along.y - read.y * along.x)
            }.max() ?? .infinity
            #expect(worst < 1e-9, "bend \(bend)")
        }
    }

    // MARK: The beam's rim

    @Test(.tags(.model)) func aNarrowedBeamsRimIsRingedAtItsAim() throws {
        // A bulb at the camera itself, its beam along the view: the rim is then a circle in
        // the picture, as far from the middle as half the beam's angle.
        var light = Light.restingTravellingBulb
        light.azimuth = 0
        light.elevation = 0
        light.localRadius = 0
        #expect(try #require(Self.guide(light)).beamRing.isEmpty, "an all-round bulb has no rim")
        light.beamWidth = 30
        let aspect = 1.6
        let ring = try #require(Self.guide(light, aspect: aspect)?.beamRing.first)
        let worst = ring.map { at -> Double in
            let offAxis = (at - 0.5) * SIMD2(aspect, 1) * 2 * Self.camera.tanHalfFieldOfView
            return abs(atan(simd_length(offAxis)) - (15.0).radians)
        }.max() ?? .infinity
        #expect(worst < 1e-9)
        // Up to the widest beam that gets one.
        light.beamWidth = LightGuide.widestRingedBeam
        #expect(try #require(Self.guide(light)).beamRing.isEmpty == false)
        light.beamWidth = LightGuide.widestRingedBeam + 1
        #expect(try #require(Self.guide(light)).beamRing.isEmpty)
    }

    // MARK: When the window draws it

    @Test(.tags(.model)) func onlyALocalLightHasAGuide() {
        #expect(Self.guide(Light(kind: .directional)) == nil)
        #expect(Self.guide(.headlight) == nil)
        #expect(Self.guide(TravellingLightTests.light(.fixed)) != nil)
    }

    @MainActor @Test func itIsDrawnWhileLightsAreWorkedOnAndItsSwitchIsOn() async {
        let state = AppState.forTests()
        state.workspace.showsInspector = true
        state.workspace.inspectorTab = .light
        #expect(state.lightGuideNow == nil, "the sun has no guide")
        #expect(await state.respondToControl("state").contains(" light-guide=none "))
        state.addLight()
        #expect(state.lightGuideNow != nil)
        #expect(await state.respondToControl("state").contains(" light-guide=bulb:"))

        state.workspace.inspectorTab = .post
        #expect(state.lightGuideNow == nil, "in another tab it is out of the way")
        state.viewport.moveTarget = .light
        #expect(state.lightGuideNow != nil, "Move: Light")
        state.viewport.moveTarget = .camera
        state.viewport.lightClickTool = .aim
        #expect(state.lightGuideNow != nil, "an In picture tool")
        state.viewport.lightClickTool = nil
        state.workspace.inspectorTab = .light
        state.workspace.showsInspector = false
        #expect(state.lightGuideNow == nil, "the Light tab hidden with its panel")
        state.workspace.showsInspector = true

        state.viewport.lightGuideIsOn = false
        #expect(state.lightGuideNow == nil, "switched off")
        state.viewport.moveTarget = .light
        #expect(state.lightGuideNow == nil)
    }

    @MainActor @Test func theSwitchIsRememberedAndStartsOn() {
        let defaults = UserDefaults.ephemeral()
        #expect(ViewportState(userDefaults: defaults).lightGuideIsOn)
        ViewportState(userDefaults: defaults).lightGuideIsOn = false
        #expect(ViewportState(userDefaults: defaults).lightGuideIsOn == false)
    }
}
