import Foundation
import Testing
import simd
@testable import Foldscape

/// Step 82: lighting a spot picked in the picture. A click aims the picked light's beam at the
/// surface there, places its bulb off it, or moves the light so its highlight lands on it
/// (`Light+Spot`, `AppState+LightClick`), and Distance to Aim slides a bulb along the line to
/// its aim. The spot's own measurement is `SurfaceProbeTests`'.
nonisolated struct LightSpotTests {
    static let camera = TravellingLightTests.camera
    static let centre = TravellingLightTests.centre
    /// A spot in front of the camera, on a surface tilted away from it to one side.
    static let spot: SurfaceSpot = {
        let point = camera.target + SIMD3<Double>(0.2, 0.1, -0.15)
        let view = simd_normalize(camera.position - point)
        return SurfaceSpot(point: point, normal: simd_normalize(view + 0.6 * camera.right + 0.2 * camera.up))
    }()
    static let placements: [Light.Placement] = [.fixed, .turns, .travels]

    static func light(_ placement: Light.Placement) -> Light { TravellingLightTests.light(placement) }
    static func place(_ light: Light) -> SIMD3<Double> { light.localPosition(camera: camera, around: centre) }
    static func aim(_ light: Light) -> SIMD3<Double> { light.aimPoint(camera: camera, around: centre) }

    // MARK: The spot

    @Test(.tags(.model)) func aNormalThatPointsAwayIsTurnedToFaceTheCamera() {
        let view = simd_normalize(Self.camera.position - Self.spot.point)
        #expect(simd_distance(Self.spot.normal(facing: Self.camera.position), Self.spot.normal) < 1e-12,
                "one that faces the camera is left as it is")
        for away in [-view, simd_normalize(-view + 0.5 * Self.camera.right), Self.camera.right - simd_dot(Self.camera.right, view) * view] {
            let turned = SurfaceSpot(point: Self.spot.point, normal: away).normal(facing: Self.camera.position)
            #expect(abs(simd_length(turned) - 1) < 1e-12)
            #expect(simd_dot(turned, view) >= 0.05 - 1e-12, "facing \(simd_dot(turned, view))")
        }
    }

    /// The mirrored way is the law of reflection: as steep to the surface as the line of
    /// sight, on its other side, in one plane with it.
    @Test(.tags(.model)) func theMirroredWayReflectsTheLineOfSight() {
        let view = simd_normalize(Self.camera.position - Self.spot.point)
        let way = Self.spot.mirrored(from: Self.camera.position)
        #expect(abs(simd_dot(way, Self.spot.normal) - simd_dot(view, Self.spot.normal)) < 1e-12)
        #expect(simd_length(simd_cross(simd_normalize(way + view), Self.spot.normal)) < 1e-12)
        #expect(simd_distance(way, view) > 0.5, "not the line of sight itself")
    }

    // MARK: Place

    @Test(.tags(.model), arguments: placements)
    func placePutsTheBulbOffTheSurfaceFixedAndAimedAtTheSpot(placement: Light.Placement) {
        let before = Self.light(placement)
        var light = before
        light.place(off: Self.spot, by: 0.4, camera: Self.camera, around: Self.centre)
        #expect(light.placement == .fixed)
        #expect(simd_distance(Self.place(light), Self.spot.point + 0.4 * Self.spot.normal) < 1e-9)
        #expect(simd_distance(Self.aim(light), Self.spot.point) < 1e-9)
        #expect(abs(light.distanceToAim(camera: Self.camera, around: Self.centre) - 0.4) < 1e-9)
        #expect(abs(light.worldRadius(camera: Self.camera) - before.worldRadius(camera: Self.camera)) < 1e-9)
        #expect(abs(light.worldReferenceDistance(camera: Self.camera)
                    - before.worldReferenceDistance(camera: Self.camera)) < 1e-9)
    }

    /// A bulb still aimed at its middle starts a tenth of the way to the camera, clear of its
    /// own bulb; one with an aim of its own keeps its distance to it, so the next Place
    /// stands as far off as the tile was set.
    @Test(.tags(.model)) func theFirstPlaceStartsFromTheFramingAndLaterOnesKeepTheDistanceSet() {
        var light = Self.light(.fixed)
        let toCamera = simd_distance(Self.camera.position, Self.spot.point)
        #expect(abs(light.standOff(for: Self.spot, camera: Self.camera, around: Self.centre)
                    - max(0.1 * toCamera, 1.5 * 0.3)) < 1e-12)
        light.localRadius = 0.01
        #expect(abs(light.standOff(for: Self.spot, camera: Self.camera, around: Self.centre) - 0.1 * toCamera) < 1e-12)

        light.place(off: Self.spot, by: 0.4, camera: Self.camera, around: Self.centre)
        light.setDistanceToAim(0.07, camera: Self.camera, around: Self.centre)
        let other = SurfaceSpot(point: Self.spot.point + [0.3, 0, 0.1], normal: Self.spot.normal)
        #expect(abs(light.standOff(for: other, camera: Self.camera, around: Self.centre) - 0.07) < 1e-9)

        // A bulb brought onto its aim has no distance to keep: it starts from the framing again,
        // not on the surface itself.
        light.setDistanceToAim(0, camera: Self.camera, around: Self.centre)
        let otherToCamera = simd_distance(Self.camera.position, other.point)
        #expect(abs(light.standOff(for: other, camera: Self.camera, around: Self.centre) - 0.1 * otherToCamera) < 1e-12)
    }

    // MARK: Distance to Aim

    @Test(.tags(.model), arguments: placements)
    func distanceToAimSlidesTheBulbAlongTheLineToItsAim(placement: Light.Placement) {
        var light = Self.light(placement)
        light.aim(at: Self.spot.point, camera: Self.camera, around: Self.centre)
        let before = light
        let way = simd_normalize(Self.place(before) - Self.spot.point)
        let unit = before.unit(for: Self.camera)

        light.setDistanceToAim(0.25, camera: Self.camera, around: Self.centre)
        #expect(light.placement == placement, "held as it was")
        #expect(simd_distance(Self.aim(light), Self.spot.point) < 1e-9, "the aim stays")
        #expect(simd_distance(Self.place(light), Self.spot.point + 0.25 * unit * way) < 1e-9)
        #expect(abs(light.distanceToAim(camera: Self.camera, around: Self.centre) - 0.25) < 1e-9)
        #expect(abs(light.worldRadius(camera: Self.camera) - before.worldRadius(camera: Self.camera)) < 1e-9)
    }

    /// A bulb standing on its aim has no line to slide along: it leaves the way it is placed.
    @Test(.tags(.model)) func aBulbOnItsAimLeavesAlongItsOwnDirection() {
        var light = Self.light(.fixed)
        light.localDistance = 0
        let way = light.direction(seenBy: Self.camera)
        light.setDistanceToAim(2, camera: Self.camera, around: Self.centre)
        #expect(simd_distance(Self.place(light), Self.centre + 2 * way) < 1e-9)
    }

    // MARK: Highlight

    /// A directional light, fixed or following the camera, shines from the mirrored way.
    @Test(.tags(.model), arguments: [false, true])
    func aDirectionalLightTurnsToTheMirroredWay(followsCamera: Bool) {
        var light = Light(kind: .directional, azimuth: -120, elevation: 10, followsCamera: followsCamera)
        light.putHighlight(on: Self.spot, camera: Self.camera, around: Self.centre)
        #expect(light.followsCamera == followsCamera)
        #expect(simd_distance(light.direction(cameraYaw: Self.camera.yaw),
                              Self.spot.mirrored(from: Self.camera.position)) < 1e-9)
    }

    @Test(.tags(.model), arguments: placements)
    func aLocalBulbGoesOntoTheMirroredLineAsFarFromTheSpotAsItWas(placement: Light.Placement) {
        let before = Self.light(placement)
        let apart = simd_distance(Self.place(before), Self.spot.point)
        var light = before
        light.putHighlight(on: Self.spot, camera: Self.camera, around: Self.centre)
        #expect(light.placement == placement)
        let expected = Self.spot.point + apart * Self.spot.mirrored(from: Self.camera.position)
        #expect(simd_distance(Self.place(light), expected) < 1e-9)
        #expect(simd_distance(Self.aim(light), Self.spot.point) < 1e-9, "aimed at the spot")
    }

    @Test(.tags(.model)) func aHeadlightIsLeftAlone() {
        var light = Light.headlight
        light.putHighlight(on: Self.spot, camera: Self.camera, around: Self.centre)
        #expect(light == Light.headlight)
        #expect(!LightClickTool.highlight.works(on: light) && !LightClickTool.aim.works(on: light))
        #expect(LightClickTool.highlight.works(on: Light()) && !LightClickTool.place.works(on: Light()))
    }

    // MARK: The click

    /// An app state whose picture "shows" `spot` wherever it is clicked (nil: the sky).
    @MainActor static func state(showing spot: SurfaceSpot?) -> (AppState, UndoManager) {
        let (state, undoManager) = AppState.forTestsWithUndo()
        state.scene.camera = camera
        state.scene.placement = Placement(position: centre)
        state.scene.lighting.lights = [light(.travels)]
        state.viewport.selectedLight = .extra(0)
        state.measureSurfaceSpot = { _, _, _ in spot }
        return (state, undoManager)
    }

    @Test(.tags(.model)) @MainActor func eachToolsClickIsOneUndoStep() async {
        for (tool, name) in [(LightClickTool.aim, "Aim Light"), (.place, "Place Light"), (.highlight, "Place Highlight")] {
            let (state, undoManager) = Self.state(showing: Self.spot)
            let before = state.scene.lighting
            undoManager.beginUndoGrouping()
            let click = await state.clickLight(tool, atImageX: 0.5, y: 0.5)
            undoManager.endUndoGrouping()
            #expect(click == .done(Self.spot))
            #expect(undoManager.undoActionName == name)
            let light = state.scene.lighting.lights[0]
            #expect(simd_distance(Self.aim(light), Self.spot.point) < 1e-9, "\(tool) aims at the spot")
            #expect((light.placement == .fixed) == (tool == .place))
            undoManager.undo()
            #expect(state.scene.lighting == before && !undoManager.canUndo)
        }
    }

    @Test(.tags(.model)) @MainActor func aClickOnTheSkyOrWithTheWrongLightChangesNothing() async {
        let (sky, skyUndo) = Self.state(showing: nil)
        #expect(await sky.clickLight(.place, atImageX: 0.5, y: 0.5) == .noSurface)
        #expect(sky.viewport.lastNotice == "No surface under the pointer" && !skyUndo.canUndo)

        let (state, undoManager) = Self.state(showing: Self.spot)
        state.viewport.selectedLight = .sun
        #expect(await state.clickLight(.place, atImageX: 0.5, y: 0.5) == .notForThisLight)
        #expect(state.viewport.lastNotice == "Place works on a Local light" && !undoManager.canUndo)
        // The sun takes a highlight.
        undoManager.beginUndoGrouping()
        #expect(await state.clickLight(.highlight, atImageX: 0.5, y: 0.5) == .done(Self.spot))
        undoManager.endUndoGrouping()
        #expect(simd_distance(state.scene.lighting.sun.direction(cameraYaw: Self.camera.yaw),
                              Self.spot.mirrored(from: Self.camera.position)) < 1e-9)
    }

    /// A camera moved while the spot was measured: the answer is about another picture.
    @Test(.tags(.model)) @MainActor func anAnswerAboutAnOlderPictureIsDropped() async {
        let (state, undoManager) = Self.state(showing: Self.spot)
        state.measureSurfaceSpot = { [state] _, _, _ in
            state.scene.camera.yaw += 10
            return Self.spot
        }
        #expect(await state.clickLight(.aim, atImageX: 0.5, y: 0.5) == .outOfDate)
        #expect(state.scene.lighting.lights[0] == Self.light(.travels) && !undoManager.canUndo)
    }

    @Test(.tags(.model)) @MainActor func theDistanceToAimTileIsOneUndoStep() {
        let (state, undoManager) = Self.state(showing: Self.spot)
        let before = state.scene.lighting
        undoManager.asOneEvent {
            state.setLightDistanceToAim(.extra(0), 0.5, actionName: "Change Light Distance to Aim")
        }
        let light = state.scene.lighting.lights[0]
        #expect(abs(light.distanceToAim(camera: Self.camera, around: Self.centre) - 0.5) < 1e-9)
        #expect(undoManager.undoActionName == "Change Light Distance to Aim")
        undoManager.undo()
        #expect(state.scene.lighting == before)
    }

    /// One tool takes the picture's clicks at a time: a light's tool and the eyedroppers
    /// switch each other off.
    @Test(.tags(.model)) @MainActor func aLightsToolAndTheEyedroppersSwitchEachOtherOff() {
        let viewport = AppState.forTests().viewport
        viewport.eyedropperIsOn = true
        viewport.lightClickTool = .place
        #expect(!viewport.eyedropperIsOn && viewport.lightClickTool == .place)
        viewport.maskEyedropperIsOn = true
        #expect(viewport.lightClickTool == nil && viewport.maskEyedropperIsOn)
        viewport.lightClickTool = .aim
        viewport.eyedropperIsOn = true
        #expect(viewport.lightClickTool == nil && !viewport.maskEyedropperIsOn)
    }

    @Test(.tags(.model)) @MainActor func theControlChannelClicksLikeTheMouse() async throws {
        #expect(try ControlCommand.parse("light-click place 0.25 0.75").get() == .lightClick(tool: .place, x: 0.25, y: 0.75))
        for wrong in ["light-click", "light-click place", "light-click place 0.5", "light-click place 2 0.5",
                      "light-click move 0.5 0.5", "light-click aim 0.5 0.5 now"] {
            #expect(throws: ControlError.self) { try ControlCommand.parse(wrong).get() }
        }
        let (state, _) = Self.state(showing: Self.spot)
        let reply = await state.respondToControl("light-click place 0.5 0.5")
        #expect(reply.hasPrefix("ok place point="), "\(reply)")
        #expect(reply.contains(" normal=") && reply.contains(" distance-to-aim="), "\(reply)")
        #expect(state.scene.lighting.lights[0].placement == .fixed)

        state.viewport.selectedLight = .sun
        #expect(await state.respondToControl("light-click aim 0.5 0.5") == "error: Aim works on a Local light")
        let (sky, _) = Self.state(showing: nil)
        #expect(await sky.respondToControl("light-click aim 0.5 0.5").hasPrefix("error: no surface at that point"))
    }
}
