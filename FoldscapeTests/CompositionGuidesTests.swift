import Foundation
import Testing
@testable import Foldscape

/// The composition guides (step 76): where their lines fall, which frame offers which, and
/// what is remembered.
@Suite(.tags(.model))
nonisolated struct CompositionGuidesTests {
    private typealias Guide = CompositionGuides.Guide

    /// The ratio of a lock set to `shape`, upright or not.
    private static func ratio(_ shape: AspectLock.Shape, portrait: Bool) -> Double? {
        var lock = AspectLock()
        lock.choose(shape)
        lock.isPortrait = portrait
        return lock.ratio
    }

    @Test func theLinesCutThePictureWhereEachGuidesRuleSays() {
        // Thirds: three equal parts each way. Golden ratio: the small part is to the large as
        // the large is to the whole.
        for (guide, cut) in [(Guide.thirds, 1.0 / 3), (.goldenRatio, CompositionGuides.goldenCut)] {
            let lines = CompositionGuides.lines(of: guide, ratio: 1.5)
            let upright = lines.filter { $0.fromX == $0.toX }.map(\.fromX).sorted()
            let level = lines.filter { $0.fromY == $0.toY }.map(\.fromY).sorted()
            #expect(upright.count == 2 && level.count == 2, "\(guide)")
            #expect(upright == level, "\(guide): the same cuts both ways")
            #expect(abs(upright[0] - cut) < 1e-12 && abs(upright[0] + upright[1] - 1) < 1e-12, "\(guide)")
            // Each line runs edge to edge.
            #expect(lines.allSatisfy { ($0.fromX == 0 && $0.toX == 1) || ($0.fromY == 0 && $0.toY == 1) }, "\(guide)")
        }
        let small = CompositionGuides.goldenCut
        #expect(abs(small / (1 - small) - (1 - small)) < 1e-12)

        // Diagonals: every corner is an end of one, and each passes through the middle.
        let diagonals = CompositionGuides.lines(of: .diagonals, ratio: 0.5)
        let ends = Set(diagonals.flatMap { [[$0.fromX, $0.fromY], [$0.toX, $0.toY]] })
        #expect(ends == [[0, 0], [1, 1], [0, 1], [1, 0]])
        #expect(diagonals.allSatisfy { $0.fromX + $0.toX == 1 && $0.fromY + $0.toY == 1 })
    }

    /// The fault this catches: arms given as the same fraction both ways, a cross that is
    /// stretched in every frame but a square one.
    @Test func theCenterCrossHasEqualArmsOnScreenInAWideFrameAndAnUprightOne() throws {
        for ratio in [2.39, 1, 9 / 19.5] {
            let lines = CompositionGuides.lines(of: .centerCross, ratio: ratio)
            let level = try #require(lines.first { $0.fromY == $0.toY })
            let upright = try #require(lines.first { $0.fromX == $0.toX })
            // On a picture `ratio` wide and 1 high.
            let width = (level.toX - level.fromX) * ratio
            let height = upright.toY - upright.fromY
            #expect(abs(width - height) < 1e-12, "ratio \(ratio)")
            #expect(width > 0 && width < 0.1 * min(ratio, 1) + 1e-12, "a small mark, ratio \(ratio)")
            #expect(abs(level.fromX + level.toX - 1) < 1e-12 && level.fromY == 0.5 && upright.fromX == 0.5)
        }
    }

    @Test func aPhonesGuideIsDrawnOnlyInThatPhonesFrame() {
        var guides = CompositionGuides()
        for guide in Guide.allCases { guides.set(guide, on: true) }
        let anyFrame: [Guide] = [.thirds, .goldenRatio, .diagonals, .centerCross]

        #expect(guides.drawn(ratio: nil) == anyFrame, "a free picture")
        #expect(guides.drawn(ratio: Self.ratio(.sixteenByNine, portrait: false)) == anyFrame)
        #expect(guides.drawn(ratio: Self.ratio(.iPhone, portrait: false)) == anyFrame, "a phone on its side")
        #expect(guides.drawn(ratio: Self.ratio(.iPhone, portrait: true)) == anyFrame + [.lockScreenClock])
        #expect(guides.drawn(ratio: Self.ratio(.sixteenByNine, portrait: true)) == anyFrame + [.reelsSafeArea])
        // A Custom lock typed as the same shape counts.
        var custom = AspectLock()
        custom.choose(.custom)
        custom.setCustom(width: 1080, height: 1920)
        #expect(guides.drawn(ratio: custom.ratio) == anyFrame + [.reelsSafeArea])
        #expect(guides.shortName(ratio: custom.ratio) == "thirds,golden-ratio,diagonals,center-cross,reels-safe-area")

        // No listed shape but a phone's own offers a phone's guide.
        for shape in AspectLock.Shape.allCases where shape != .custom {
            for portrait in [false, true] {
                let ratio = Self.ratio(shape, portrait: portrait)
                #expect(CompositionGuides.isOffered(.lockScreenClock, ratio: ratio) == (shape == .iPhone && portrait))
                #expect(CompositionGuides.isOffered(.reelsSafeArea, ratio: ratio) == (shape == .sixteenByNine && portrait))
            }
        }
    }

    @Test func whatAPhoneCoversIsInsideThePictureAndLeavesItsMiddleClear() {
        for guide in Guide.allCases {
            let areas = CompositionGuides.coveredAreas(of: guide)
            #expect(areas.isEmpty == (guide.frameRatio == nil), "\(guide)")
            for area in areas {
                #expect(area.x >= 0 && area.y >= 0 && area.width > 0 && area.height > 0, "\(guide)")
                #expect(area.x + area.width <= 1 + 1e-12 && area.y + area.height <= 1 + 1e-12, "\(guide)")
                #expect(!area.label.isEmpty)
                // The middle third of the height is where the subject goes.
                #expect(area.y + area.height <= 1.0 / 3 || area.y >= 2.0 / 3, "\(guide)")
            }
        }
    }

    @Test func hidingKeepsTheChoiceAndATickShowsThemAgain() {
        var guides = CompositionGuides()
        #expect(guides.drawn(ratio: nil).isEmpty && guides.shortName(ratio: nil) == "none")

        guides.set(.diagonals, on: true)
        guides.set(.centerCross, on: true)
        guides.show(false, ratio: nil)
        #expect(guides.drawn(ratio: nil).isEmpty)
        #expect(guides.chosen == [.diagonals, .centerCross])
        guides.show(true, ratio: nil)
        #expect(guides.drawn(ratio: nil) == [.diagonals, .centerCross])

        // A tick made while they are hidden shows them: it would look broken otherwise.
        guides.show(false, ratio: nil)
        guides.set(.thirds, on: true)
        #expect(guides.drawn(ratio: nil) == [.thirds, .diagonals, .centerCross])

        // Shown with nothing chosen, the switch still puts something on the picture.
        var empty = CompositionGuides()
        empty.show(true, ratio: nil)
        #expect(!empty.drawn(ratio: nil).isEmpty)

        // The same with only a phone's guide chosen, in a frame that isn't that phone's: the
        // switch would otherwise be on with nothing to see. The phone's guide stays chosen.
        var phoneOnly = CompositionGuides()
        phoneOnly.set(.lockScreenClock, on: true)
        #expect(phoneOnly.drawn(ratio: 1.5).isEmpty)
        phoneOnly.show(true, ratio: 1.5)
        #expect(!phoneOnly.drawn(ratio: 1.5).isEmpty)
        #expect(phoneOnly.chosen.contains(.lockScreenClock))
        // In its own frame it had something to draw, and nothing is added.
        var inItsFrame = CompositionGuides()
        inItsFrame.set(.lockScreenClock, on: true)
        inItsFrame.show(true, ratio: Self.ratio(.iPhone, portrait: true))
        #expect(inItsFrame.chosen == [.lockScreenClock])
    }

    @Test @MainActor func theGuidesAreRememberedAcrossLaunchesAndNotSavedWithTheScene() {
        let defaults = UserDefaults.ephemeral()
        let state = AppState.forTests(userDefaults: defaults)
        #expect(state.viewport.compositionGuides == CompositionGuides())
        let sceneBefore = state.scene

        state.viewport.compositionGuides.set(.goldenRatio, on: true)
        state.viewport.compositionGuides.set(.lockScreenClock, on: true)
        state.viewport.compositionGuides.show(false, ratio: nil)
        let relaunched = AppState.forTests(userDefaults: defaults).viewport.compositionGuides
        #expect(relaunched == state.viewport.compositionGuides)
        #expect(relaunched.chosen == [.goldenRatio, .lockScreenClock] && !relaunched.isShown)

        // A viewing choice: the scene is untouched and nothing is there to undo.
        #expect(state.scene == sceneBefore)
        #expect(!state.hasUnsavedChanges)

        // A name this version doesn't know is left out; the rest is kept.
        defaults.set(["spiral", "thirds"], forKey: "compositionGuides")
        #expect(AppState.forTests(userDefaults: defaults).viewport.compositionGuides.chosen == [.thirds])
    }
}
