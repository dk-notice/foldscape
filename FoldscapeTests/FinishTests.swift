import Foundation
import Testing
@testable import Foldscape

/// Surface shine detection (`Material.hasShine`) controlling when Glitter smoothing is active.
@Suite(.tags(.model))
struct FinishTests {
    /// Glitter smoothing is greyed out unless something on the surface shines: roughness below 1,
    /// metal above 0, a clear coat, an active finish driver, or an active shiny Cut Face.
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
