import Foundation
import Testing
@testable import Foldscape

/// Final renders suggest a dated name, screenshot style (step 27a).
@Suite(.tags(.model))
nonisolated struct RenderFileNameTests {
    @Test func namesLikeAScreenshot() throws {
        let date = Date(timeIntervalSince1970: 1_796_150_527)  // 2026-12-01 18:42:07 UTC
        let utc = try #require(TimeZone(identifier: "UTC"))
        #expect(RenderFileName.stem("Megastructure", at: date, timeZone: utc) == "Megastructure 2026-12-01 at 18.42.07")
    }

    @Test func aSecondLaterIsAnotherName() {
        let date = Date.now
        #expect(RenderFileName.stem("Foldscape", at: date) != RenderFileName.stem("Foldscape", at: date + 1))
    }
}
