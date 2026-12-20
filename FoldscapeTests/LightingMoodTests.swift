import Foundation
import Testing
@testable import Foldscape

/// The Light tab's camera-relative studio and outdoor lighting moods (step 52c): clamping,
/// preserving fog and bounces, active-chip matching, and undo.
@Suite(.tags(.model))
@MainActor
struct LightingMoodTests {
    @Test(arguments: LightingMood.all)
    func valuesAreInRangeAndFollowCamera(_ mood: LightingMood) {
        let lighting = Lighting().applying(mood)
        #expect(lighting.clamped() == lighting)
        #expect(lighting.sun.followsCamera == true)
        let allExtraFollow = lighting.lights.allSatisfy { $0.followsCamera }
        #expect(allExtraFollow == true)
    }

    @Test func namesAreUnique() {
        #expect(Set(LightingMood.all.map(\.name)).count == LightingMood.all.count)
    }

    @Test(arguments: LightingMood.all)
    func applyingAMoodPreservesFogAndBouncesAndMatches(_ mood: LightingMood) {
        var before = Lighting()
        before.bounces = 7
        before.fog.isShown = true
        before.fog.distance = 18
        before.fog.hug = 1.5

        let after = before.applying(mood)
        #expect(after.bounces == before.bounces)
        #expect(after.fog == before.fog)
        #expect(after.matches(mood) == true)

        var tweaked = after
        tweaked.skyBrightness += 0.25
        #expect(tweaked.matches(mood) == false)
    }

    @Test func applyingAMoodIsOneUndoStep() {
        let state = AppState.forTests()
        let undoManager = UndoManager.groupedByHand()
        state.undoManager = undoManager
        state.addKey()
        state.currentTime = 2
        state.addKey()
        undoManager.removeAllActions()
        state.play()
        #expect(state.isPlaying)
        let before = state.scene.lighting

        undoManager.asOneEvent {
            state.applyLightingMood(.rimLit)
        }
        #expect(state.isPlaying == false)
        #expect(state.scene.lighting.matches(.rimLit) == true)
        #expect(undoManager.undoActionName == "Rim Lit Mood")

        undoManager.undo()
        #expect(state.scene.lighting == before)
        #expect(undoManager.canUndo == false)
    }
}
