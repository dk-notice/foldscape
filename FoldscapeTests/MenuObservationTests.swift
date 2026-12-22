import Foundation
import Observation
import Testing
@testable import Foldscape

/// What the menus and the strips ask about keys and the mixer doesn't depend on the scene's
/// settings, so a slider drag must not make SwiftUI rebuild them at every step.
@Suite(.tags(.model))
@MainActor
struct MenuObservationTests {
    let state = AppState.forTests()

    /// Set from `withObservationTracking`'s callback, which runs during the change, on this actor.
    private nonisolated final class Flag: @unchecked Sendable { var isSet = false }

    /// Whether `edit` would redraw a view that reads `read`.
    private func redraws(_ read: () -> Void, on edit: () -> Void) -> Bool {
        let flag = Flag()
        withObservationTracking(read) { flag.isSet = true }
        edit()
        return flag.isSet
    }

    private func readMenuState() {
        _ = (state.canAddKey, state.canDeleteKey, state.canKeepMix, state.canSwapMixerEnds, state.canShuffleMixerB)
        _ = (state.isBetweenKeys, state.keyIndexAtCursor)
        _ = Timeline.QuickLoop.allCases.map(state.canApplyQuickLoop)
    }

    @Test func aSceneEditDoesNotRebuildTheMenus() {
        var mixer = Mixer(b: Mixer.Channel(name: "B", from: SceneModelTests.edited))
        mixer.amount = 0.5
        state.setMixer(mixer, actionName: "Change Mix")
        #expect(state.canKeepMix)
        #expect(!redraws(readMenuState) { state.set(\.fractal.scale, to: 2.7, actionName: "Change Scale") })
        #expect(state.scene.fractal.scale == 2.7)
        // The tracking works: a key does change them.
        #expect(redraws(readMenuState) { state.addKey() })
    }

    /// They answer as the whole document does: no keys, on a key of every track, on a key of one
    /// track, and between keys.
    @Test func theAnswersMatchTheDocuments() {
        func check(_ place: Comment) {
            let time = state.currentTime
            #expect(state.keyIndexAtCursor == state.document.keyIndex(at: time), place)
            #expect(state.isBetweenKeys == state.document.isBetweenKeys(at: time), place)
            for row in [KeyRow.allKeys, .track(.shape), .track(.camera)] {
                #expect(state.canAddKey(in: row) == state.document.canAddKey(at: time, in: row.tracks), place)
            }
        }
        check("no keys")
        state.addKey()
        check("on a key of every track")
        state.currentTime = 4
        state.addKey(in: .track(.shape))
        check("on a key of one track")
        state.currentTime = 2
        check("between keys")
        #expect(state.isBetweenKeys)
    }
}
