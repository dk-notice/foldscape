import Foundation
import Testing
@testable import Foldscape

/// The Light tab's camera-relative studio and outdoor lighting moods (step 52c; the two macro
/// moods, step 90): clamping, preserving fog and bounces, active-chip matching, and undo.
@Suite(.tags(.model))
@MainActor
struct LightingMoodTests {
    @Test(arguments: LightingMood.all)
    func valuesAreInRangeAndFollowCamera(_ mood: LightingMood) {
        let lighting = Lighting().applying(mood)
        #expect(lighting.clamped() == lighting)
        #expect(lighting.sun.followsCamera == true)
        // A mood reads the same from any view: each light turns with the camera or, a local
        // one, travels with it (step 90).
        let allExtraFollow = lighting.lights.allSatisfy { $0.placement != .fixed }
        #expect(allExtraFollow == true)
        #expect(mood.extraLights.allSatisfy { $0.kind != .local || $0.placement == .travels },
                "a bulb placed in world units would miss a shape of another size")
    }

    /// The first moods with a local light (step 90): the chip goes out when what only a local
    /// light reads changes, which the match did not compare until then.
    @Test(arguments: [LightingMood.macroSoftbox, .backlitCoral])
    func aChangedLocalLightUnmatchesItsMood(_ mood: LightingMood) throws {
        let applied = Lighting().applying(mood)
        let index = try #require(applied.lights.firstIndex { $0.kind == .local })
        let changes: [(String, (inout Light) -> Void)] = [
            ("distance", { $0.localDistance += 0.2 }), ("radius", { $0.localRadius += 0.1 }),
            ("full at", { $0.referenceDistance += 0.5 }), ("fall-off", { $0.falloff = 0.25 }),
            ("beam", { $0.beamWidth = 60 }), ("aim", { $0.aimOffset.x = 0.2 }),
            ("placement", { $0.travelsWithCamera = false }),
        ]
        for (name, change) in changes {
            var lighting = applied
            change(&lighting.lights[index])
            #expect(lighting.clamped().matches(mood) == false, "\(name) changed")
        }
    }

    /// Backlit Coral is made for light through thin parts: on a shape with no Subsurface the
    /// window says where to switch it on; with Subsurface on, or for another mood, it says
    /// nothing, and a backdrop switched off is said in the same notice (most saved scenes
    /// have a backdrop, which hid the hint when the backdrop's notice came alone).
    @Test func backlitCoralPointsToSubsurfaceWhenTheShapeHasNone() {
        let (state, undoManager) = AppState.forTestsWithUndo()
        state.applyLightingMood(.backlitCoral)
        #expect(state.viewport.lastNotice == AppState.moodWantsSubsurfaceNotice)

        state.viewport.clearNoticeHistory()
        state.applyLightingMood(.macroSoftbox)
        #expect(state.viewport.lastNotice == nil)

        state.viewport.clearNoticeHistory()
        undoManager.asOneEvent { state.change(\.material, actionName: "Subsurface") { $0.subsurface = 0.5 } }
        state.applyLightingMood(.backlitCoral)
        #expect(state.viewport.lastNotice == nil)

        undoManager.asOneEvent {
            state.change(\.material, actionName: "Subsurface") { $0.subsurface = 0 }
            state.change(\.lighting, actionName: "Backdrop") { $0.separateBackground = true }
        }
        state.applyLightingMood(.backlitCoral)
        #expect(state.viewport.lastNotice == AppState.backdropRelinkedAndSubsurfaceNotice)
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

    /// The headlight is the camera's own lamp (step 71b-1): a mood sets the sun (switched on)
    /// and the lights around the shape, and leaves the headlight as it is, on or off, with the
    /// mood's chip lit. Until then a mood removed it.
    @Test(arguments: LightingMood.all)
    func aMoodSwitchesTheSunOnAndLeavesTheHeadlight(_ mood: LightingMood) {
        var before = Lighting()
        before.sunIsOn = false
        before.skyIsOn = false
        before.emissiveIsOn = false
        var headlight = Light.headlight
        headlight.beamWidth = 40
        headlight.isOn = false
        before.lights = [Light.bulb(for: before, reach: 4), headlight, Light.fill(for: before)]

        let after = before.applying(mood)
        #expect(after.sunIsOn)
        #expect(after.skyIsOn, "a mood sets the sky, so it switches it on (step 71b-2b)")
        #expect(!after.emissiveIsOn, "glowing surfaces are not a mood's")
        #expect(after.lights == mood.extraLights + [headlight])
        #expect(after.matches(mood))

        var switchedOff = after
        switchedOff.sunIsOn = false
        #expect(switchedOff.matches(mood) == false, "the mood's sun is on")
        var skyOff = after
        skyOff.skyIsOn = false
        #expect(skyOff.matches(mood) == false, "the mood's sky is on")
    }

    @Test func applyingAMoodIsOneUndoStep() {
        let (state, undoManager) = AppState.forTestsWithUndo()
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

    /// Keep when applying a Mood (step 71-2): on, a mood changes the lights and the sky and
    /// leaves a separate backdrop as it was, its chip still lit; off, it makes the backdrop
    /// the sky again and says so, the switch being on another tab.
    @Test func aMoodKeepsASeparateBackdropOnlyWhenAsked() {
        let (state, undoManager) = AppState.forTestsWithUndo()
        undoManager.asOneEvent {
            state.change(\.lighting, actionName: "Backdrop") {
                $0.separateBackground = true
                $0.backgroundBrightness = 0.7
                $0.backgroundHorizon = [0.2, 0.1, 0.4]
            }
        }
        let backdrop = state.scene.lighting

        state.workspace.keepsBackdropWithMood = true
        undoManager.asOneEvent { state.applyLightingMood(.rimLit) }
        let kept = state.scene.lighting
        #expect(kept.separateBackground)
        #expect(kept.backgroundBrightness == backdrop.backgroundBrightness)
        #expect(kept.backgroundHorizon == backdrop.backgroundHorizon)
        #expect(kept.sun == LightingMood.rimLit.sun, "the mood still set the lights")
        #expect(kept.matches(.rimLit))
        #expect(state.viewport.lastNotice == nil, "nothing was switched off, so nothing to say")

        state.workspace.keepsBackdropWithMood = false
        undoManager.asOneEvent { state.applyLightingMood(.goldenHour) }
        #expect(!state.scene.lighting.separateBackground)
        #expect(state.viewport.lastNotice == AppState.backdropRelinkedNotice)
        undoManager.undo()
        #expect(state.scene.lighting == kept, "the relink is part of the mood's one undo step")
    }

    /// A mood applied with no separate backdrop has nothing to relink, and says nothing.
    @Test func aMoodWithoutASeparateBackdropShowsNoNotice() {
        let state = AppState.forTests()
        state.applyLightingMood(.charcoal)
        #expect(state.viewport.lastNotice == nil)
    }

    /// Match Sky (step 71-2): the backdrop takes the sky's brightness and colors and stays a
    /// separate one, so a later change to the sky leaves it; one undo step.
    @Test func matchSkyCopiesTheSkyIntoASeparateBackdropAsOneUndoStep() {
        let (state, undoManager) = AppState.forTestsWithUndo()
        undoManager.asOneEvent {
            state.change(\.lighting, actionName: "Sky") {
                $0.separateBackground = true
                $0.skyBrightness = 1.3
                $0.skyHorizon = [0.9, 0.5, 0.2]
                $0.skyZenith = [0.1, 0.2, 0.6]
            }
        }
        undoManager.removeAllActions()
        let before = state.scene.lighting

        undoManager.asOneEvent { state.matchBackdropToSky() }
        let matched = state.scene.lighting
        #expect(matched.separateBackground)
        #expect(matched.backgroundBrightness == before.skyBrightness)
        #expect(matched.backgroundHorizon == before.skyHorizon)
        #expect(matched.backgroundZenith == before.skyZenith)
        var expected = before
        expected.backgroundBrightness = before.skyBrightness
        expected.backgroundHorizon = before.skyHorizon
        expected.backgroundZenith = before.skyZenith
        #expect(matched == expected, "nothing but the backdrop's three values changed")

        undoManager.undo()
        #expect(state.scene.lighting == before)
        #expect(undoManager.canUndo == false)
    }
}
