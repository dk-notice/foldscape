import Testing
@testable import Foldscape

/// The remembered inspector tab (step 22c split Look into Surface and Light).
@Suite(.tags(.model))
@MainActor struct InspectorTabTests {
    @Test(arguments: InspectorTab.allCases)
    func rememberedChoiceComesBack(_ tab: InspectorTab) {
        #expect(InspectorTab(remembered: tab.rawValue) == tab)
    }

    @Test func oldLookTabOpensSurface() {
        #expect(InspectorTab(remembered: "look") == .surface)
    }

    @Test func nothingOrUnknownOpensShape() {
        #expect(InspectorTab(remembered: nil) == .shape)
        #expect(InspectorTab(remembered: "nonsense") == .shape)
    }
}
