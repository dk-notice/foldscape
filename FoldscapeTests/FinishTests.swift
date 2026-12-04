import Foundation
import Testing
@testable import Foldscape

/// A Roughness and Metal per color (step 33b, `Material.finishPerColour`), checked in short
/// renders of the default shape. With per-color finishes off the picture is the one before
/// 33b to the bit (checked once by `scripts/docs-pictures.sh`); these check the switch on.
@MainActor
struct FinishTests {
    static let polishedMetal = Finish(roughness: 0.3, metal: 1)

    /// The default shape in Planes coloring (Fold color 1) or Gradient, the top color on.
    static func scene(gradient: Bool) -> SceneModel {
        var scene = SceneModel()
        scene.material.gradientAmount = gradient ? 1 : 0
        scene.material.foldAmount = 1
        return scene
    }

    /// The scene with `finish` for every color and the banding, but per-color finishes off.
    static func wholeSurface(_ base: SceneModel, _ finish: Finish) -> SceneModel {
        var scene = base
        scene.material.roughness = finish.roughness
        scene.material.metal = finish.metal
        return scene
    }

    /// The scene with per-color finishes on, the banding matte, and `finish(i)` for plane or
    /// gradient color `i` and `top` for the top color.
    static func perColour(_ base: SceneModel, top: Finish, _ finish: (Int) -> Finish) -> SceneModel {
        var scene = base
        scene.material.finishPerColour = true
        scene.material.planeFinishes = (0..<Material.planeColourCount).map(finish)
        scene.material.gradientFinishes = (0..<Material.gradientColourCount).map(finish)
        scene.material.topFinish = top
        return scene
    }

    /// Pixels of two renders whose brightness differs by more than `by` (relative, plus a little).
    static func differing(_ a: [Float], _ b: [Float], by: Float = 0.02) -> Int {
        zip(a, b).filter { abs($0 - $1) > by * max($0, $1) + 0.002 }.count
    }

    /// Every color with the same finish looks as that finish on the whole surface: the per-color
    /// path picks each point's finish from the weights that pick its color, and with one finish
    /// everywhere there is nothing to tell apart.
    @Test(arguments: [false, true])
    func oneFinishOnEveryColourIsTheWholeSurfaces(gradient: Bool) {
        let base = Self.scene(gradient: gradient)
        var everywhere = Self.perColour(base, top: Self.polishedMetal) { _ in Self.polishedMetal }
        // The banding too: Fold color 1 leaves it no share, but Gradient doesn't read it at all.
        everywhere.material.roughness = Self.polishedMetal.roughness
        everywhere.material.metal = Self.polishedMetal.metal
        let perColour = GlossRenderTests.brightness(everywhere)
        let whole = GlossRenderTests.brightness(Self.wholeSurface(base, Self.polishedMetal))
        let off = Self.differing(perColour, whole)
        #expect(off == 0, "\(off) of \(whole.count) pixels differ")
    }

    /// The first plane (or gradient) color in polished metal, the rest matte: the picture is
    /// neither the all-matte one nor the all-metal one, so the metal is on some patches and
    /// not on others. In Planes the first plane covers nearly all of the default view (the
    /// rest is mostly the third plane's green), so the share apart from all metal is small.
    @Test(arguments: [false, true])
    func aMetalColourShinesOnlyOnItsOwnPart(gradient: Bool) {
        let base = Self.scene(gradient: gradient)
        let mixed = GlossRenderTests.brightness(Self.perColour(base, top: .matte) { $0 == 0 ? Self.polishedMetal : .matte })
        let matte = GlossRenderTests.brightness(Self.wholeSurface(base, .matte))
        let metal = GlossRenderTests.brightness(Self.perColour(base, top: .matte) { _ in Self.polishedMetal })
        let share = { (count: Int) in Double(count) / Double(matte.count) }
        let fromMatte = share(Self.differing(mixed, matte, by: 0.2)), fromMetal = share(Self.differing(mixed, metal, by: 0.2))
        // Measured (160 × 120, 16 samples): Planes 10 % from matte, 2.1 % from metal; Gradient
        // 0.9 % and 12 %, the first of its five stops showing in a narrow band.
        #expect(fromMatte > 0.004, "only \(fromMatte) of the picture changed from all matte")
        #expect(fromMetal > 0.004, "only \(fromMetal) of the picture differs from all metal")
    }

    /// A matte top color over a metal shape: the up-facing parts go back towards matte, so the
    /// picture differs from the all-metal one.
    @Test func theTopColourHasItsOwnFinish() {
        let base = Self.scene(gradient: true)
        let snowy = GlossRenderTests.brightness(Self.perColour(base, top: .matte) { _ in Self.polishedMetal })
        let metal = GlossRenderTests.brightness(Self.perColour(base, top: Self.polishedMetal) { _ in Self.polishedMetal })
        let share = Double(Self.differing(snowy, metal, by: 0.2)) / Double(metal.count)
        #expect(share > 0.02, "only \(share) of the picture changed")
    }
}
