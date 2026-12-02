import Foundation
import Testing
import simd
@testable import Foldscape

/// The fractal's placement in the world (step 23c): the model side. The picture side is in
/// `PlacementPictureTests`.
@MainActor
struct PlacementTests {
    let state = AppState(presetLibrary: PresetLibrary(
        builtInFolder: FileManager.default.temporaryDirectory.appending(path: "FoldscapeNoPresets"),
        userFolder: FileManager.default.temporaryDirectory.appending(path: "FoldscapeNoPresets")))
    let undoManager = UndoManager()

    init() {
        undoManager.groupsByEvent = false
        state.undoManager = undoManager
    }

    private func asOneEvent(_ edit: () -> Void) {
        undoManager.beginUndoGrouping()
        edit()
        undoManager.endUndoGrouping()
    }

    static func isClose(_ a: SIMD3<Double>, _ b: SIMD3<Double>, within tolerance: Double = 1e-9) -> Bool {
        simd_length(a - b) < tolerance
    }

    /// The same turn: matrices compared, since the angles of one turn aren't unique.
    static func isSameTurn(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Bool {
        let difference = Rotation.matrix(degrees: a) - Rotation.matrix(degrees: b)
        return [difference.columns.0, difference.columns.1, difference.columns.2].allSatisfy { simd_length($0) < 1e-9 }
    }

    // MARK: Angles

    @Test(arguments: [SIMD3<Double>(0, 0, 0), [10, -35, 120], [-170, 80, 45], [90, -60, -150], [5, 0, 179]])
    func anglesSurviveTheMatrix(_ angles: SIMD3<Double>) {
        #expect(Self.isClose(Rotation.degrees(of: Rotation.matrix(degrees: angles)), angles))
    }

    /// At y = ±90° only x and z together show: the angles come back different, the turn the same.
    @Test func straightUpKeepsTheTurn() {
        let angles = SIMD3<Double>(30, 90, 20)
        #expect(Self.isSameTurn(Rotation.degrees(of: Rotation.matrix(degrees: angles)), angles))
    }

    // MARK: Files

    @Test func fileWithoutPlacementStandsAtTheOrigin() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "fractal": { "scale": 2.5 } } }"#
        #expect(try SceneFile.scene(from: Data(json.utf8)).placement == Placement())
    }

    @Test func badPlacementIsClampedOnLoad() throws {
        let json = #"""
        { "format": "foldscape-scene", "version": 1,
          "scene": { "placement": { "position": [9, -9, 1], "rotation": [400, 0, -200], "size": 100 } } }
        """#
        let placement = try SceneFile.scene(from: Data(json.utf8)).placement
        #expect(placement == Placement(position: [5, -5, 1], rotation: [180, 0, -180], size: 4))
    }

    // MARK: Blending

    @Test func blendTurnsTheShortWayRound() {
        let a = Placement(rotation: [0, 170, 0]), b = Placement(rotation: [0, -170, 0])
        // About y alone, but y beyond ±90 comes back as x and z of 180: compare the turns.
        #expect(Self.isSameTurn(Placement.blend(a, b, 0.5).rotation, [0, 180, 0]))
        #expect(Self.isSameTurn(Placement.blend(a, b, 0.25).rotation, [0, 175, 0]))
    }

    @Test func blendOfTwoTurnsIsOneTurnBetweenThem() {
        // A quarter turn about x and one about z: halfway is the sum of their quaternions,
        // (√2, ½√2, 0, ½√2) / √3, a turn of 2 acos √⅔ ≈ 70.5°. The angles one by one, 45° and
        // 45°, would give 62.8°.
        let a = Placement(rotation: [90, 0, 0]), b = Placement(rotation: [0, 0, 90])
        let half = simd_quatd(Rotation.matrix(degrees: Placement.blend(a, b, 0.5).rotation))
        #expect(abs(half.angle * 180 / .pi - 2 * acos(sqrt(2.0 / 3)) * 180 / .pi) < 1e-6)
    }

    @Test func sizeBlendsOnALogScale() {
        let a = Placement(size: 0.5), b = Placement(size: 2)
        #expect(abs(Placement.blend(a, b, 0.5).size - 1) < 1e-12)
        #expect(Placement.blend(a, b, 0.5).position == .zero)
    }

    @Test func equalEndsStayExact() {
        let a = Placement(position: [0.1, 0.2, 0.3], rotation: [10, 20, 30], size: 1.3)
        var b = a
        b.position = [1, 1, 1]
        let mix = Placement.blend(a, b, 0.3)
        #expect(mix.rotation == a.rotation && mix.size == a.size)
    }

    @Test func sceneBlendCarriesThePlacement() {
        var b = SceneModel()
        b.placement.position = [2, 0, 0]
        #expect(SceneModel.blend(SceneModel(), b, 0.5).placement.position == [1, 0, 0])
    }

    // MARK: Moving with the mouse

    /// A drag right brings the near side right; a drag up brings it up.
    @Test func turningFollowsThePointer() {
        let camera = OrbitCamera(target: .zero, distance: 5, yaw: 30, pitch: 20, fieldOfView: 40)
        let nearPoint = -camera.forward  // the shape's point facing the camera, in its own space
        func moved(_ placement: Placement) -> SIMD3<Double> { Rotation.matrix(degrees: placement.rotation) * nearPoint }
        let right = moved(Placement().turned(right: 10, up: 0, seenFrom: camera))
        #expect(dot(right, camera.right) > 0.17 && abs(dot(right, camera.up)) < 1e-9)
        let up = moved(Placement().turned(right: 0, up: 10, seenFrom: camera))
        #expect(dot(up, camera.up) > 0.17 && abs(dot(up, camera.right)) < 1e-9)
    }

    /// Sliding by the picture's height moves the middle that far at its depth, across the picture.
    @Test func slidingFollowsThePointer() {
        let camera = OrbitCamera(target: .zero, distance: 5, yaw: 30, pitch: 20, fieldOfView: 40)
        let slid = Placement().slid(rightFraction: 0.1, upFraction: -0.05, seenFrom: camera)
        let height = camera.visibleHeightAtTarget
        #expect(Self.isClose(slid.position, (0.1 * camera.right - 0.05 * camera.up) * height))
    }

    @Test func aFractalDragIsOneUndoStep() {
        state.turnFractal(right: 10, up: 0)
        state.turnFractal(right: 10, up: 5)
        #expect(state.shownScene.placement != Placement())  // the picture follows
        #expect(state.savedScene.placement == Placement())
        state.slideFractal(rightFraction: 0.1, upFraction: 0)
        asOneEvent { state.commitMovingPlacement() }
        #expect(state.movingPlacement == nil)
        #expect(undoManager.undoActionName == "Move Fractal")
        let moved = state.scene.placement
        #expect(moved.rotation != .zero && moved.position != .zero)
        undoManager.undo()
        #expect(state.scene.placement == Placement())
        #expect(!undoManager.canUndo)
        undoManager.redo()
        #expect(state.scene.placement == moved)
    }
}
