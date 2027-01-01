import AppKit
import Observation
import Testing
@testable import Foldscape

/// `AppState.scene` and the key at the cursor are kept between redraws (step 68b-2): neither
/// may ever be a stale one, and a view that read the scene must still be redrawn by whatever
/// changes it (`MenuObservationTests` checks that for the key at the cursor).
@Suite(.tags(.model))
@MainActor
struct SceneAtCursorTests {
    let state = AppState.forTests()
    let undoManager = UndoManager.groupedByHand()

    init() {
        state.undoManager = undoManager
    }

    /// The scene at the cursor worked out afresh from the document, as it was before it was kept.
    private var fresh: SceneModel {
        var scene = state.document.scene(at: state.currentTime)
        for (track, preview) in state.unkeyedPreview { track.copy(from: preview, into: &scene) }
        return scene
    }

    /// Reads the scene (so it is kept), makes the change, and checks the scene read after it.
    private func check(_ what: Comment, _ change: () -> Void) {
        _ = (state.scene, state.keyIndexAtCursor, state.moments(in: Track.Name.allCases), state.animatedCurveParameters,
             marks.animatedPaths(of: state.timeline, changes: state.timelineChanges),
             state.curvePlot(for: Self.plotted, sampleSpacing: 0.1))
        change()
        // Compared outside `#expect`, which would print both scenes in full on a failure.
        let isFresh = state.scene == fresh
        #expect(isFresh, what)
        #expect(state.keyIndexAtCursor == state.document.keyIndex(at: state.currentTime), what)
        #expect(state.isBetweenKeys == state.document.isBetweenKeys(at: state.currentTime), what)
        // The strip's rows and the inspector's animated marks, kept until the timeline changes.
        for row in [Track.Name.allCases, Lane.camera.tracks, [Track.Name.shape]] {
            #expect(state.moments(in: row) == state.timeline.moments(in: row), what)
        }
        #expect(marks.animatedPaths(of: state.timeline, changes: state.timelineChanges) == state.timeline.animatedPaths(), what)
        #expect(state.animatedCurveParameters.map(\.id) == CurveParameter.animated(in: state.timeline).map(\.id), what)
        // The Curve Editor's plot, kept until the timeline or the live scene changes.
        let plotIsFresh = state.curvePlot(for: Self.plotted, sampleSpacing: 0.1)
            == state.timeline.curvePlot(for: Self.plotted, over: state.liveScene, sampleSpacing: 0.1)
        #expect(plotIsFresh, what)
    }

    /// The setting the checks plot: Scale, which the edits below change.
    private static let plotted = CurveParameter.parameter(id: "fractal.scale")!

    /// The inspector's own: its animated marks are kept against the timeline's count of changes.
    private let marks = KeyChangeCache()

    private func setScale(_ scale: Double) {
        undoManager.asOneEvent { state.set(\.fractal.scale, to: scale, actionName: "Change Scale") }
    }

    @Test func theKeptSceneFollowsEveryChange() {
        check("an edit without keys") { setScale(2.2) }
        #expect(state.scene.fractal.scale == 2.2)
        check("a first key") { undoManager.asOneEvent { state.addKey() } }
        check("the cursor moved off the key") { state.currentTime = 4 }
        check("an edit that adds a key") { setScale(2.6) }
        #expect(state.timeline.track(.shape).keys.count == 2)
        check("the cursor between keys") { state.currentTime = 2 }
        #expect(state.isBetweenKeys && state.scene.fractal.scale > 2.2 && state.scene.fractal.scale < 2.6)
        check("the cursor between other values") { state.currentTime = 3 }
        check("an edit on a key") { state.currentTime = 4; setScale(2.8) }
        #expect(state.scene.fractal.scale == 2.8)
        check("undo") { undoManager.undo() }
        #expect(state.scene.fractal.scale == 2.6)
        check("redo") { undoManager.redo() }
        check("a tweak not keyed") {
            state.autoKey = false
            state.currentTime = 1
            state.set(\.fractal.scale, to: 2.4, actionName: "Change Scale")
        }
        #expect(state.hasUnkeyedPreview && state.scene.fractal.scale == 2.4)
        check("the tweak dropped") { state.clearUnkeyedPreview() }
        #expect(state.scene.fractal.scale != 2.4)
        check("a key deleted") {
            state.currentTime = 4
            let key = state.timeline.moments[1]
            undoManager.asOneEvent { state.deleteKey(id: key.id) }
        }
        check("another scene loaded") {
            undoManager.asOneEvent { state.load(SceneModelTests.edited, timeline: Timeline(), from: nil, actionName: "Open") }
        }
        #expect(state.scene == SceneModelTests.edited)
    }

    /// Moving the cursor asks the inspector's animated marks again at every redraw, and the
    /// answer depends on the keys alone: the clip is walked once, then only after a key changes
    /// (walked at every cursor move, it was the cost of a hidden Timeline on a clip of many keys).
    @Test func aCursorMoveDoesNotWalkTheClipForItsAnimatedMarks() {
        undoManager.asOneEvent { state.addKey() }
        state.currentTime = 4
        setScale(2.6)
        func animated() -> Set<String> { marks.animatedPaths(of: state.timeline, changes: state.timelineChanges) }
        #expect(animated() == ["fractal.scale"])
        let walks = marks.clipWalks
        for time in [1.0, 2, 3, 4] {
            state.currentTime = time
            #expect(animated() == ["fractal.scale"])
        }
        #expect(marks.clipWalks == walks)
        setScale(2.8)
        #expect(animated() == ["fractal.scale"] && marks.clipWalks == walks + 1)
    }

    /// A camera, light or placement still being dragged is laid over the kept scene, not kept in it.
    @Test func aMovingCameraIsNotKept() {
        var camera = state.scene.camera
        camera.yaw += 30
        state.movingCamera = camera
        #expect(state.scene.camera == camera)
        state.movingCamera = nil
        #expect(state.scene.camera != camera && state.scene == fresh)
    }

    /// Set from `withObservationTracking`'s callback (as in `MenuObservationTests`).
    private nonisolated final class Flag: @unchecked Sendable { var isSet = false }

    /// Whether `change` would redraw a view that read the scene, when the kept scene answered it.
    private func redraws(_ change: () -> Void) -> Bool {
        _ = state.scene  // kept now, so the tracked read below is answered from it
        let flag = Flag()
        withObservationTracking({ _ = state.scene }, onChange: { flag.isSet = true })
        change()
        return flag.isSet
    }

    @Test func aViewThatReadTheKeptSceneIsStillRedrawn() {
        #expect(redraws { state.set(\.fractal.scale, to: 2.3, actionName: "Change Scale") })
        #expect(redraws { undoManager.asOneEvent { state.addKey() } })
        #expect(redraws { state.currentTime = 5 })
        state.autoKey = false
        #expect(redraws { state.set(\.fractal.scale, to: 2.5, actionName: "Change Scale") })  // a tweak not keyed
        #expect(state.hasUnkeyedPreview)
    }
}
