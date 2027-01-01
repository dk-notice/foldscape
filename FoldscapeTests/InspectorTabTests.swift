import Testing
@testable import Foldscape

/// The remembered inspector tab and the old names it still answers to (step 22c split Look
/// into Surface and Light; step 70a split Shape into Fractal and Transform).
@Suite(.tags(.model))
nonisolated struct InspectorTabTests {
    @Test(arguments: InspectorTab.allCases)
    func rememberedChoiceComesBack(_ tab: InspectorTab) {
        #expect(InspectorTab(remembered: tab.rawValue) == tab)
    }

    @Test func oldLookTabOpensSurface() {
        #expect(InspectorTab(remembered: "look") == .surface)
    }

    /// Step 70a split Shape into Fractal and Transform: the old name, remembered or sent
    /// through the control channel, is Fractal.
    @Test func oldShapeTabOpensFractal() {
        #expect(InspectorTab(remembered: "shape") == .fractal)
        #expect(InspectorTab(named: "shape") == .fractal)
    }

    @Test func theColorTabIsNamedInUSSpelling() {
        #expect(InspectorTab(named: "color") == .colour)
        #expect(InspectorTab(named: "colour") == nil)
    }

    @Test func nothingOrUnknownOpensFractal() {
        #expect(InspectorTab(remembered: nil) == .fractal)
        #expect(InspectorTab(remembered: "nonsense") == .fractal)
        #expect(InspectorTab(named: "nonsense") == nil)
    }

    /// Both halves of a split tab mutate the same scope; the tabs without a Mutate bar, none.
    @Test func bothHalvesOfASplitTabShareAMutationScope() {
        #expect(InspectorTab.fractal.mutationScope == .shape)
        #expect(InspectorTab.transform.mutationScope == .shape)
        #expect(InspectorTab.colour.mutationScope == .surface)
        #expect(InspectorTab.surface.mutationScope == .surface)
        #expect(InspectorTab.light.mutationScope == .light)
        #expect(InspectorTab.world.mutationScope == nil)
    }

    /// The tab bar's two rows are full, so ⌥⌘1–8 read left to right, top row first.
    @Test func theTabsFillWholeRows() {
        #expect(InspectorTab.allCases.count % InspectorTab.perRow == 0)
    }
}
