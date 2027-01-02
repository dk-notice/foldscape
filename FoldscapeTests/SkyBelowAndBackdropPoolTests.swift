import Foundation
import simd
import Testing
@testable import Foldscape

/// Step 85: the sky's Below colour (less light from under the horizon) and the separate
/// backdrop as a pool of light behind the shape. The model's rules, then what the path tracer
/// draws.
@MainActor
struct SkyBelowAndBackdropPoolTests {
    private static var renderer: Renderer { ReferenceImageTests.renderer }
    private static let size = 32
    private static let samples = 16
    private static let yaws = (a: 0.0, b: 0.0, mix: 0.0)

    /// A matte white box seen level, lit by an even white sky alone: what is above the horizon
    /// and what is below it then differ only by the Below colour.
    private static func whiteBoxUnderAWhiteSky() -> SceneModel {
        var scene = SceneModel.reference
        scene.fractal.iterations = 0
        scene.fractal.shape = BaseShape(kind: .box, size: 0.7)
        scene.camera = OrbitCamera(target: .zero, distance: 3.0, yaw: 0, pitch: 0, fieldOfView: 45)
        scene.material = Material()
        scene.material.slopeAmount = 0
        scene.material.gradientColours = Array(repeating: [1, 1, 1], count: Material.gradientColourCount)
        scene.lighting.sunBrightness = 0
        scene.lighting.haloStrength = 0
        scene.lighting.lights = []
        scene.lighting.bounces = 2
        scene.lighting.skyBrightness = 1
        scene.lighting.skyHorizon = [1, 1, 1]
        scene.lighting.skyZenith = [1, 1, 1]
        return scene
    }

    /// The mean colour of each pixel, row by row from the top.
    private static func picture(_ scene: SceneModel) -> [SIMD3<Float>] {
        let floats = renderer.renderAccumulation(width: size, height: size, samples: samples, scene: scene,
                                                 debugView: .shaded).rgbaFloats()
        #expect(floats.count { !$0.isFinite } == 0)
        return (0..<size * size).map {
            SIMD3(floats[4 * $0], floats[4 * $0 + 1], floats[4 * $0 + 2]) / Float(samples)
        }
    }

    private static func pixel(_ picture: [SIMD3<Float>], x: Int, y: Int) -> SIMD3<Float> { picture[y * size + x] }

    // MARK: Model

    /// A Below colour used at one end only fades in by its amount and keeps its colour: it
    /// never drifts towards the other end's, which shows nowhere. A mood takes the amount
    /// back to 0, and is not matched while a Below colour shows.
    @Test(.tags(.model)) func theBelowColourFadesInByItsAmountAndAMoodSwitchesItOff() {
        var plain = Lighting()
        plain.skyBelow = [1, 0, 0]
        var shaded = Lighting()
        shaded.skyBelowAmount = 0.8
        shaded.skyBelow = [0, 0.1, 0.2]

        let mix = Lighting.blend(plain, shaded, 0.25, cameraYaws: Self.yaws)
        #expect(abs(mix.skyBelowAmount - 0.2) < 1e-12)
        #expect(mix.skyBelow == shaded.skyBelow)
        let back = Lighting.blend(shaded, plain, 0.75, cameraYaws: Self.yaws)
        #expect(abs(back.skyBelowAmount - 0.2) < 1e-12 && back.skyBelow == shaded.skyBelow)

        var mood = Lighting().applying(.charcoal)
        #expect(mood.matches(.charcoal))
        mood.skyBelowAmount = 0.5
        #expect(!mood.matches(.charcoal), "the sky is no longer the mood's")
        #expect(mood.applying(.charcoal).skyBelowAmount == 0)
    }

    /// A pool of light grows out of a backdrop that has none at the pool's own size, whether
    /// the other end is a separate backdrop that fades from below to above or the sky itself;
    /// Match Sky leaves a fade, as the sky is.
    @Test(.tags(.model)) func aPoolGrowsInAtItsOwnSize() {
        var pool = Lighting()
        pool.separateBackground = true
        pool.backgroundBrightness = 1
        pool.backgroundRadial = 1
        pool.backgroundRadialSize = 0.8
        var fade = pool
        fade.backgroundRadial = 0
        fade.backgroundRadialSize = 0.2
        var sky = fade
        sky.separateBackground = false

        for other in [fade, sky] {
            let mix = Lighting.blend(other, pool, 0.25, cameraYaws: Self.yaws)
            #expect(abs(mix.backgroundRadial - 0.25) < 1e-12)
            #expect(mix.backgroundRadialSize == 0.8)
            let back = Lighting.blend(pool, other, 0.75, cameraYaws: Self.yaws)
            #expect(abs(back.backgroundRadial - 0.25) < 1e-12 && back.backgroundRadialSize == 0.8)
        }
        #expect(pool.withBackdropMatchingSky().backgroundRadial == 0)
    }

    // MARK: On the GPU

    /// With the Below colour black, the sky above the horizon is untouched, the sky well
    /// below it is all but black (half way there at amount 0.5), and the box, lit from above only, is
    /// dimmer but still lit.
    @Test(.tags(.gpu)) func theBelowColourDarkensTheSkyUnderTheHorizonOnly() {
        let plain = Self.picture(Self.whiteBoxUnderAWhiteSky())
        var scene = Self.whiteBoxUnderAWhiteSky()
        scene.lighting.skyBelowAmount = 1
        let shaded = Self.picture(scene)
        scene.lighting.skyBelowAmount = 0.5
        let half = Self.picture(scene)

        let top = (x: 1, y: 1), bottom = (x: 1, y: Self.size - 2), middle = (x: Self.size / 2, y: Self.size / 2)
        #expect(Self.pixel(plain, x: bottom.x, y: bottom.y).x > 0.99, "the sky as it was: white all the way down")
        #expect(Self.pixel(shaded, x: top.x, y: top.y) == Self.pixel(plain, x: top.x, y: top.y))
        // The corner is 19° under the horizon, where the fade is all but through.
        let dark = Self.pixel(shaded, x: bottom.x, y: bottom.y).max()
        #expect(dark < 0.02)
        #expect(abs(Self.pixel(half, x: bottom.x, y: bottom.y).x - (1 + dark) / 2) < 1e-3, "half way at amount 0.5")
        let lit = Self.pixel(plain, x: middle.x, y: middle.y).x, less = Self.pixel(shaded, x: middle.x, y: middle.y).x
        #expect(less < lit * 0.8 && less > lit * 0.2, "the box's face lost the light from below only: \(lit) → \(less)")
    }

    /// A radial backdrop is its Center colour behind the shape and half way to its Edge
    /// colour at Pool size, a share of the picture's height; the pool follows a shape moved
    /// off the picture's middle; and the light on the shape is the sky's either way.
    @Test(.tags(.gpu)) func thePoolIsBehindTheShapeAndHalfWayToItsEdgeAtItsSize() throws {
        var scene = Self.whiteBoxUnderAWhiteSky()
        scene.lighting.separateBackground = true
        scene.lighting.backgroundBrightness = 1
        scene.lighting.backgroundHorizon = [1, 0, 0]
        scene.lighting.backgroundZenith = [0, 1, 0]
        let fade = Self.picture(scene)
        // The middle of the top row but one is this far from the picture's middle, in heights.
        let row = 1
        let reach = 0.5 - (Double(row) + 0.5) / Double(Self.size)
        scene.lighting.backgroundRadial = 1
        scene.lighting.backgroundRadialSize = reach
        let pool = Self.picture(scene)

        let above = (Self.pixel(pool, x: Self.size / 2 - 1, y: row) + Self.pixel(pool, x: Self.size / 2, y: row)) / 2
        #expect(abs(above.x - 0.5) < 0.03 && abs(above.y - 0.5) < 0.03 && above.z < 1e-4,
                "half way from Center to Edge at the pool's size, got \(above)")
        let middle = Self.size / 2
        #expect(Self.pixel(pool, x: middle, y: middle) == Self.pixel(fade, x: middle, y: middle),
                "the backdrop's shape doesn't change the light on the box")

        // The shape moved to one side, small enough to see the backdrop beside it: the row's
        // greenest pixel is in the column its middle is seen in.
        scene.placement.position = [0.9, 0, 0]
        scene.placement.size = 0.3
        scene.lighting.backgroundRadialSize = 0.15
        let moved = Self.picture(scene)
        let towardsShape = normalize(scene.placement.position - scene.camera.position)
        let camera = scene.camera, size = Self.size
        let alongs = (0..<size).map {
            dot(camera.rayDirection(throughImageX: (Double($0) + 0.5) / Double(size), y: 0.5, aspect: 1), towardsShape)
        }
        let column = try #require(alongs.indices.max { alongs[$0] < alongs[$1] })
        #expect(abs(column - middle) > 4, "the shape is well off the middle")
        let greens = (0..<size).map { Self.pixel(moved, x: $0, y: row).y }
        let greenest = try #require(greens.indices.max { greens[$0] < greens[$1] })
        #expect(abs(greenest - column) <= 1, "the pool is behind the shape: column \(greenest), the shape's \(column)")
    }
}
