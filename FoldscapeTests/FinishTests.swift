import Foundation
import Testing
@testable import Foldscape

/// Surface shine detection (`Material.hasShine`) controlling when Glitter smoothing is active.
@Suite(.tags(.model))
nonisolated struct FinishTests {
    /// Glitter smoothing is greyed out unless something on the surface shines: roughness below 1,
    /// metal above 0, a clear coat, an active finish driver, or an active shiny Cut Face.
    /// Switching Micro-bump's pattern takes the new pattern's starting size only while Size is
    /// still the old pattern's: a size someone chose stays, and so does a saved scene's.
    @Test func aBumpSizeFollowsThePatternUntilItIsChanged() {
        var material = Material()
        #expect(material.bumpSize == material.bumpPattern.startingSize)
        material = material.withBumpPattern(.grooves)
        #expect(material.bumpSize == Material.BumpPattern.grooves.startingSize)
        material = material.withBumpPattern(.pores)
        #expect(material.bumpSize == Material.BumpPattern.pores.startingSize)

        material.bumpSize = 0.3
        material = material.withBumpPattern(.strata)
        #expect(material.bumpPattern == .strata)
        #expect(material.bumpSize == 0.3)
    }

    /// Micro-bump's Amount alone may pass 1, and its Size reaches 2 (step 70-2b).
    @Test func microBumpIsKeptInsideItsOwnRanges() {
        var material = Material()
        material.bump = 5
        material.bumpSize = 5
        material.roughness = 5
        let clamped = material.clamped()
        #expect(clamped.bump == Material.bumpRange.upperBound)
        #expect(clamped.bump > clamped.roughness)
        #expect(clamped.bumpSize == Material.bumpSizeRange.upperBound)
    }

    @Test func whatCountsAsShiny() {
        var material = Material()
        #expect(material.hasShine == false)
        material.roughness = 0.5
        #expect(material.hasShine)
        material.roughness = 1
        material.coat = 0.3
        #expect(material.hasShine)
        material.coat = 0
        material.roughnessDriver = MaterialDriver(source: .curvature, low: 1, high: 0.2)
        #expect(material.hasShine)
        material.roughnessDriver.source = nil
        material.cutFace.isEnabled = true
        material.cutFace.roughness = 0.15
        #expect(material.hasShine)
    }
}
