import Foundation
import Metal
import Testing
@testable import Foldscape

/// The furnace test: a white object in a uniform white sky must disappear. Every path that
/// leaves a white (albedo 1) surface carries all of its light on, and every one that escapes
/// sees a sky of exactly 1, so the object comes out exactly as bright as the sky behind it.
/// Brighter than 1 means the renderer creates light (a wrong weight, light counted twice);
/// darker means it loses light (paths wrongly cut off, rays escaping into the surface).
/// A classic check for path tracers; see docs/references.md.
///
/// The scenes are built in code and the values read straight from the accumulation image
/// (linear, before tone mapping); nothing touches the disk.
@Suite(.tags(.gpu))
@MainActor
struct FurnaceTests {
    static let renderer = ReferenceImageTests.renderer
    static let width = 160
    static let height = 120
    static let samples = 16

    /// The reference shape's bare box, half-side 1.
    static let box: Fractal = { var box = Fractal.reference; box.iterations = 0; return box }()

    /// Sun off, sky 1 in every direction, the most bounces, uniform surface reflectance `albedo`.
    static func furnace(_ fractal: Fractal, albedo: Double = 1) -> SceneModel {
        let white = SIMD3<Double>(repeating: 1)
        let surface = SIMD3<Double>(repeating: albedo)
        return SceneModel(
            camera: OrbitCamera(target: [0, 0, 0], distance: 5, yaw: -126, pitch: 24, fieldOfView: 42),
            fractal: fractal,
            lighting: Lighting(sunBrightness: 0, skyBrightness: 1, skyHorizon: white, skyZenith: white,
                               bounces: Lighting.bounceRange.upperBound),
            material: Material(top: surface,
                               gradientColours: Array(repeating: surface, count: Material.gradientColourCount)))
    }

    /// The average brightness (mean of red, green, blue) of every pixel.
    static func averages(_ scene: SceneModel) -> [Float] {
        let texture = renderer.renderAccumulation(width: width, height: height, samples: samples,
                                                  scene: scene, debugView: .shaded)
        return texture.averageBrightness(samples: samples)
    }

    /// No pixel brighter than the white sky: the renderer created no light.
    static func expectNoLightCreated(_ values: [Float], sourceLocation: SourceLocation = #_sourceLocation) throws {
        let brightest = try #require(values.max(), sourceLocation: sourceLocation)
        #expect(brightest <= 1.0001, "light created: brightest pixel \(brightest)", sourceLocation: sourceLocation)
    }

    /// Every pixel exactly as bright as the white sky: the object disappears.
    static func expectDisappears(_ values: [Float], sourceLocation: SourceLocation = #_sourceLocation) throws {
        try expectNoLightCreated(values, sourceLocation: sourceLocation)
        let darkest = try #require(values.min(), sourceLocation: sourceLocation)
        #expect(darkest >= 0.999, "light lost: darkest pixel \(darkest)", sourceLocation: sourceLocation)
    }

    /// 0 iterations is a plain box. It's convex, so a path that leaves it can't hit it
    /// again: every pixel, box or sky, is exactly 1.
    @Test func whiteBoxDisappears() throws {
        let values = Self.averages(Self.furnace(Self.box))
        try Self.expectDisappears(values)
    }

    /// A box reflecting half the light shows as 0.5 against the sky's 1: the albedo is
    /// applied exactly once per bounce. Edge pixels mix the two.
    /// Within a pixel of an edge the normal (a finite difference) blends the two faces, so an
    /// occasional bounce ray hits the next face and the path reflects twice (0.25). Measured:
    /// 9 pixels of 19 200, each with one such sample of 16. A small share is allowed; nothing
    /// may come out above 1.
    @Test func greyBoxReflectsHalf() throws {
        let values = Self.averages(Self.furnace(Self.box, albedo: 0.5))
        let onBox = values.filter { abs($0 - 0.5) < 0.0005 }.count
        #expect(onBox > values.count / 10, "only \(onBox) pixels at 0.5")
        try Self.expectNoLightCreated(values)
        let doubleBounced = values.filter { $0 <= 0.4995 }
        #expect(doubleBounced.count <= values.count / 1000 && doubleBounced.allSatisfy { $0 >= 0.25 },
                "\(doubleBounced.count) pixels below 0.5: \(doubleBounced.sorted().prefix(10))")
    }

    /// The gradient path gives exactly its colour: grey 0.5 gradient colours on a box reflect half
    /// (Oklab there and back loses nothing that shows).
    @Test func greyGradientReflectsHalf() throws {
        var scene = Self.furnace(Self.box)
        scene.material.gradientColours = Array(repeating: [0.5, 0.5, 0.5], count: Material.gradientColourCount)
        scene.material.slopeAmount = 0
        let values = Self.averages(scene)
        let onBox = values.filter { abs($0 - 0.5) < 0.0005 }.count
        #expect(onBox > values.count / 10, "only \(onBox) pixels at 0.5")
        try Self.expectNoLightCreated(values)
    }

    /// The real fractal traps paths in its crevices; some don't escape within 8 bounces, so
    /// it can come out slightly darker than the sky, but never brighter.
    @Test func whiteFractalNearlyDisappears() throws {
        let values = Self.averages(Self.furnace(.reference))
        let mean = values.reduce(0, +) / Float(values.count)
        try Self.expectNoLightCreated(values)
        #expect(mean >= 0.98, "light lost: mean \(mean), darkest pixel \(values.min() ?? .nan)")
    }

    /// A white box with a shine still disappears (step 30a): Roughness and Metal change where a
    /// white surface sends the light, never how much, and the box is convex. Matte with Metal,
    /// satin, a polished non-metal and a mirror.
    @Test(arguments: [(1.0, 1.0), (0.5, 0.0), (0.5, 0.5), (0.1, 0.0), (0.0, 1.0)])
    func aWhiteBoxWithAShineDisappears(roughness: Double, metal: Double) throws {
        var scene = Self.furnace(Self.box)
        scene.material.roughness = roughness
        scene.material.metal = metal
        let values = Self.averages(scene)
        try Self.expectNoLightCreated(values)
        // An edge pixel's blended normal can mirror a ray into the next face, where the 8-bounce
        // limit may end it. A small share of pixels may come out darker; none brighter.
        let darker = values.filter { $0 < 0.999 }
        #expect(darker.count <= values.count / 200, "\(darker.count) pixels darker: \(darker.sorted().prefix(5))")
    }

    /// A white box under a clear coat still disappears (step 32): the coat splits the light
    /// between itself and the surface below, and the darkening under it leaves white white.
    /// A coat over matte, over satin and over a rough metal.
    @Test(arguments: [(1.0, 0.0, 0.0), (0.5, 0.0, 0.3), (0.6, 1.0, 0.1)])
    func aWhiteBoxUnderACoatDisappears(roughness: Double, metal: Double, coatRoughness: Double) throws {
        var scene = Self.furnace(Self.box)
        scene.material.roughness = roughness
        scene.material.metal = metal
        scene.material.coat = 1
        scene.material.coatRoughness = coatRoughness
        let values = Self.averages(scene)
        try Self.expectNoLightCreated(values)
        let darker = values.filter { $0 < 0.999 }  // edge pixels, as above
        #expect(darker.count <= values.count / 200, "\(darker.count) pixels darker: \(darker.sorted().prefix(5))")
    }

    /// The fractal with a shine creates no light either, and keeps nearly all of it.
    @Test func aPolishedWhiteFractalCreatesNoLight() throws {
        var scene = Self.furnace(.reference)
        scene.material.roughness = 0.3
        scene.material.metal = 1
        let values = Self.averages(scene)
        let mean = values.reduce(0, +) / Float(values.count)
        try Self.expectNoLightCreated(values)
        #expect(mean >= 0.97, "light lost: mean \(mean)")
    }

    /// Velvet / mineral sheen splits energy with the surface below (step 66b): a white box with
    /// full white sheen over matte, satin, or coated surfaces still disappears cleanly.
    @Test(arguments: [(1.0, 0.0, 0.0, 0.3), (0.4, 0.0, 0.0, 0.7), (0.5, 0.8, 0.8, 0.5)])
    func aWhiteBoxWithSheenDisappears(roughness: Double, metal: Double, coat: Double, sheenRoughness: Double) throws {
        var scene = Self.furnace(Self.box)
        scene.material.roughness = roughness
        scene.material.metal = metal
        scene.material.coat = coat
        scene.material.sheen = 1
        scene.material.sheenRoughness = sheenRoughness
        scene.material.sheenColour = [1, 1, 1]
        let values = Self.averages(scene)
        try Self.expectNoLightCreated(values)
        let darker = values.filter { $0 < 0.999 }
        #expect(darker.count <= values.count / 200, "\(darker.count) pixels darker: \(darker.sorted().prefix(5))")
    }

    /// Micro-surface bump tilts normals without creating light (step 66b). `.grooves` uses a
    /// folded fractal so `colourSources().orbit` varies across the surface.
    @Test(arguments: Material.BumpPattern.allCases)
    func aWhiteBoxWithMicroBumpCreatesNoLight(pattern: Material.BumpPattern) throws {
        var fractal = Self.box
        if pattern == .grooves { fractal.iterations = 4 }
        var scene = Self.furnace(fractal)
        scene.material.bump = 0.8
        scene.material.bumpSize = 0.1
        scene.material.bumpPattern = pattern
        let values = Self.averages(scene)
        try Self.expectNoLightCreated(values)
        let mean = values.reduce(0, +) / Float(values.count)
        let floor: Float = pattern == .grooves ? 0.97 : 0.99
        #expect(mean >= floor, "light lost with \(pattern): mean \(mean)")

        // The top of Amount, past 1 since step 70-2b: the steepest tilt there is.
        scene.material.bump = Material.bumpRange.upperBound
        try Self.expectNoLightCreated(Self.averages(scene))
    }

    /// Clear and frosted white dielectric glass creates no light in a white furnace (step 67b).
    @Test(arguments: [(0.0, 1.5), (0.25, 1.5), (0.05, 2.4)])
    func aWhiteGlassBoxCreatesNoLight(roughness: Double, ior: Double) throws {
        var scene = Self.furnace(Self.box)
        scene.material.roughness = roughness
        scene.material.transmission = 1
        scene.material.ior = ior
        let values = Self.averages(scene)
        try Self.expectNoLightCreated(values)
        let mean = values.reduce(0, +) / Float(values.count)
        #expect(mean >= 0.94, "too much light lost in white glass (r=\(roughness), ior=\(ior)): mean \(mean)")
    }

    /// Volumetric random-walk subsurface scattering with white scatter color creates no light
    /// in a white furnace (step 67b). Matte, satin, and a half-metal, where Subsurface shares
    /// the matte light with the metal.
    @Test(arguments: [(1.0, 0.0, 0.2), (0.3, 0.0, 0.15), (0.6, 0.5, 0.15)])
    func aWhiteSubsurfaceBoxCreatesNoLight(roughness: Double, metal: Double, depth: Double) throws {
        var scene = Self.furnace(Self.box)
        scene.material.roughness = roughness
        scene.material.metal = metal
        scene.material.subsurface = 1
        scene.material.subsurfaceDepth = depth
        scene.material.subsurfaceColour = [1, 1, 1]
        let values = Self.averages(scene)
        try Self.expectNoLightCreated(values)
        let mean = values.reduce(0, +) / Float(values.count)
        #expect(mean >= 0.90, "too much light lost in white SSS: mean \(mean)")
    }

    /// Subsurface takes the whole non-metal half of a half-metal surface (outside review T2 #1).
    /// With a black scatter color every path that goes under the surface is lost, so how much
    /// darker than the sky the white box comes out is the share that scattered. Metal blends
    /// the two materials, so at Metal 0.5 that share is half of Metal 0's, and none is lost at
    /// Metal 1. Before the fix Metal was counted twice and only a quarter scattered (the
    /// picture came out about halfway between the Metal 0.5 and Metal 1 it should be).
    /// A satin surface and a fully rough one, whose metal half keeps light caught between facets.
    @Test(arguments: [0.3, 1.0])
    func subsurfaceTakesTheWholeNonMetalHalfOfAHalfMetal(roughness: Double) throws {
        func mean(metal: Double) -> Float {
            var scene = Self.furnace(Self.box)
            scene.material.roughness = roughness
            scene.material.metal = metal
            scene.material.subsurface = 1
            scene.material.subsurfaceColour = [0, 0, 0]
            let values = Self.averages(scene)
            return values.reduce(0, +) / Float(values.count)
        }
        let nonMetal = mean(metal: 0), half = mean(metal: 0.5), metal = mean(metal: 1)
        #expect(metal >= 0.999, "Subsurface took light from a full metal: mean \(metal)")
        #expect(nonMetal < 0.9, "the box should cover enough of the picture to measure: mean \(nonMetal)")
        let expected = (nonMetal + metal) / 2
        #expect(abs(half - expected) < 0.01 * (metal - nonMetal) + 0.002,
                "Metal 0.5 lost \(1 - half) of the light; half of Metal 0's \(1 - nonMetal) is \(1 - expected)")
    }
}
