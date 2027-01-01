import Foundation
import Metal
import Testing
@testable import Foldscape

/// Step 24a: the ground in the renderer (`Ground.h`), set through the model's `Ground` since 24b.
/// A bare box of half-side 1 over a ground 1 below its bottom (y = −2), grey 0.5 everywhere, so
/// every expected value is simple arithmetic.
@Suite(.tags(.gpu))
@MainActor
struct GroundTests {
    static let renderer = ExtraLightTests.renderer
    static let width = 120, height = 90
    static let groundHeight: Float = -2
    static let albedo: Float = 0.5

    /// A grey ground at y = −2, shown, endless or (with a radius) a disc under the box.
    static func ground(shown: Bool = true, radius: Double? = nil) -> Ground {
        Ground(isShown: shown, height: Double(groundHeight), colour: SIMD3(repeating: Double(albedo)),
               shape: radius == nil ? .endless : .disc, radius: radius ?? 3)
    }

    /// The box seen from high up (pitch 70), under a white sky of brightness 1 (the same in
    /// every direction) and no sun. Two bounces (the ground, then the sky), so a ground point
    /// gets exactly 0.5 × the share of the sky it sees.
    static func skyLitScene() -> SceneModel {
        var scene = ExtraLightTests.boxScene()
        scene.camera = OrbitCamera(target: [0, -1, 0], distance: 14, yaw: -30, pitch: 70, fieldOfView: 50)
        scene.lighting.bounces = 2
        scene.lighting.skyBrightness = 1
        scene.lighting.skyHorizon = [1, 1, 1]
        scene.lighting.skyZenith = [1, 1, 1]
        return scene
    }

    /// The same box lit by a white point sun only (no sky, one bounce), from 45° up and 90°
    /// round from the camera, so shadows are hard and lie beside the box as the camera sees it.
    static func sunLitScene() -> SceneModel {
        var scene = skyLitScene()
        scene.lighting.bounces = 1
        scene.lighting.skyBrightness = 0
        scene.lighting.sunBrightness = 2
        scene.lighting.sunColour = [1, 1, 1]
        scene.lighting.sunSize = 0
        scene.lighting.sunElevation = 45
        scene.lighting.sunAzimuth = 60
        scene.lighting.sunFollowsCamera = false
        return scene
    }

    /// Mean of red, green and blue per pixel, linear, before tone mapping.
    static func averages(_ scene: SceneModel, ground: Ground?, samples: Int) -> [Float] {
        var scene = scene
        scene.ground = ground ?? Ground()
        let texture = renderer.renderAccumulation(width: width, height: height, samples: samples,
                                                  scene: scene, debugView: .shaded)
        return texture.averageBrightness(samples: samples)
    }

    private struct Asked: Equatable {
        var scene: SceneModel
        var samples: Int
    }
    private static let rendered = RenderedOnce<Asked, [Float]>()

    /// `averages`, rendered once in a run for the same scene, ground and samples: for a picture
    /// several tests (or several cases of one) start from.
    static func sharedAverages(_ scene: SceneModel, ground: Ground?, samples: Int) -> [Float] {
        var shown = scene
        shown.ground = ground ?? Ground()
        return rendered.picture(for: Asked(scene: shown, samples: samples)) {
            averages(scene, ground: ground, samples: samples)
        }
    }

    /// The pixel a world point lands on (the inverse of `generateRay`, as in `Guides.h`).
    static func pixel(of point: SIMD3<Double>, camera: OrbitCamera) -> Int {
        let fromCamera = point - camera.position
        let ahead = simd_dot(fromCamera, camera.forward)
        let tanHalf = tan((camera.fieldOfView / 2).radians)
        let aspect = Double(width) / Double(height)
        let x = simd_dot(fromCamera, camera.right) / (aspect * ahead * tanHalf)
        let y = simd_dot(fromCamera, camera.up) / (ahead * tanHalf)
        let column = Int((x * 0.5 + 0.5) * Double(width)), row = Int((0.5 - y * 0.5) * Double(height))
        precondition((0..<width).contains(column) && (0..<height).contains(row), "\(point) is off the picture")
        return row * width + column
    }

    /// A point on the ground.
    static func onGround(_ x: Double, _ z: Double) -> SIMD3<Double> { [x, Double(groundHeight), z] }

    /// A point `height` up on the middle of the box's side that faces the camera most.
    static func onFacingSide(_ camera: OrbitCamera, height: Double) -> SIMD3<Double> {
        let p = camera.position
        return abs(p.x) > abs(p.z) ? [p.x.sign == .minus ? -1 : 1, height, 0] : [0, height, p.z.sign == .minus ? -1 : 1]
    }

    /// Where the sun's shadow of the box's middle falls, and the same distance on the sun's side.
    static func shadowAndLitPoints(_ scene: SceneModel) -> (shadow: SIMD3<Double>, lit: SIMD3<Double>) {
        let sun = scene.lighting.sunDirection(cameraYaw: scene.camera.yaw)
        let reach = Double(-groundHeight) / sun.y  // from the box's middle down to the ground, against the sun
        let shadow = -reach * sun
        return (onGround(shadow.x, shadow.z), onGround(-shadow.x, -shadow.z))
    }

    // MARK: Matte

    /// Far from the box a ground point sees nearly the whole sky: 0.5. Near the box's foot less.
    @Test func matteGroundUnderAWhiteSkyShowsItsColour() {
        let scene = Self.skyLitScene()
        let values = Self.averages(scene, ground: Self.ground(), samples: 64)
        let far = values[Self.pixel(of: Self.onGround(-6, 3), camera: scene.camera)]
        #expect(abs(far - Self.albedo) < 0.02, "far ground \(far)")
        var nearFoot = Self.onFacingSide(scene.camera, height: Double(Self.groundHeight))
        nearFoot.x *= 1.3; nearFoot.z *= 1.3
        let foot = values[Self.pixel(of: nearFoot, camera: scene.camera)]
        #expect(foot < far - 0.03, "the box should shade the ground at its foot: \(foot) vs \(far)")
    }

    /// The box casts a hard shadow (no sky, a point sun): black there, albedo × sun × sin 45°
    /// on the sun's side.
    @Test func theShapeShadowsTheGround() {
        let scene = Self.sunLitScene()
        let values = Self.averages(scene, ground: Self.ground(), samples: 4)
        let (shadow, lit) = Self.shadowAndLitPoints(scene)
        let expected = Self.albedo * 2 * Float(sin(Double.pi / 4))
        #expect(values[Self.pixel(of: shadow, camera: scene.camera)] < 0.01)
        #expect(abs(values[Self.pixel(of: lit, camera: scene.camera)] - expected) < 0.01)
    }

    /// The ground bounces light: the box's sides under a white sky are brighter over a white
    /// ground than over a black one.
    @Test func theGroundLightsTheShapeFromBelow() {
        var scene = Self.skyLitScene()
        scene.lighting.bounces = 3
        var white = Self.ground(), black = white
        white.colour = SIMD3(repeating: 1)
        black.colour = SIMD3(repeating: 0)
        let side = Self.pixel(of: Self.onFacingSide(scene.camera, height: -0.8), camera: scene.camera)
        let overWhite = Self.averages(scene, ground: white, samples: 64)[side]
        let overBlack = Self.averages(scene, ground: black, samples: 64)[side]
        #expect(overWhite > overBlack + 0.05, "\(overWhite) vs \(overBlack)")
    }

    // MARK: With a shine (step 30b)

    /// A white polished metal ground: a mirror.
    static func mirror() -> Ground {
        var ground = Self.ground()
        ground.colour = SIMD3(repeating: 1)
        ground.roughness = 0
        ground.metal = 1
        return ground
    }

    /// Which pixels show the ground and not the box: those black with a black matte ground
    /// (the box is lit by the sky).
    static func showsGround(_ scene: SceneModel) -> [Bool] {
        var black = Self.ground()
        black.colour = SIMD3(repeating: 0)
        return Self.sharedAverages(scene, ground: black, samples: 16).map { $0 == 0 }
    }

    /// A mirror ground shows the sky from the mirrored direction. With a black horizon colour
    /// and a white zenith the sky brightens with height (`sky()` in PathTracer.h: 0.5 + 0.6 ×
    /// the direction's y), and the camera is lowered to 30° so the answer is well below white,
    /// so a ground point shows what a ray leaving it upwards, as steeply as the camera's ray
    /// came down, would see.
    @Test func aMirrorGroundShowsTheSky() {
        var scene = Self.skyLitScene()
        scene.lighting.skyHorizon = [0, 0, 0]
        scene.camera.pitch = 30
        let values = Self.averages(scene, ground: Self.mirror(), samples: 64)
        // Pixels at the picture's sides, whose reflected rays pass clear of the box.
        for (column, row) in [(8, 80), (111, 80), (8, 35), (111, 35)] {
            let down = scene.camera.rayDirection(throughImageX: (Double(column) + 0.5) / Double(Self.width),
                                                 y: (Double(row) + 0.5) / Double(Self.height),
                                                 aspect: Double(Self.width) / Double(Self.height))
            let expected = Float(min(max(0.5 - 0.6 * down.y, 0), 1))
            let seen = values[row * Self.width + column]
            #expect(abs(seen - expected) < 0.02, "at \(column), \(row): \(seen), expected \(expected)")
        }
    }

    /// The box's reflection lies where a mirror puts it: the picture in the ground is the
    /// picture a camera mirrored below the ground takes with no ground, upside down. With one
    /// bounce and no sun the box is black in both (the path ends on it) and the sky white: the
    /// mirror itself uses up no bounce. Pixels on the reflection's outline differ (each sample
    /// goes through a different point of its pixel); few may.
    @Test func aMirrorGroundShowsTheShapeUpsideDown() {
        let scene = Self.skyLitScene()
        var oneBounce = scene
        oneBounce.lighting.bounces = 1
        let reflected = Self.averages(oneBounce, ground: Self.mirror(), samples: 16)
        let isGround = Self.showsGround(scene)

        var below = oneBounce
        below.camera.target.y = 2 * Double(Self.groundHeight) - scene.camera.target.y
        below.camera.pitch = -scene.camera.pitch
        let direct = Self.averages(below, ground: nil, samples: 16)

        var groundPixels = 0, boxInMirror = 0, different = 0
        for row in 0..<Self.height {
            for column in 0..<Self.width where isGround[row * Self.width + column] {
                let inMirror = reflected[row * Self.width + column]
                let seenDirectly = direct[(Self.height - 1 - row) * Self.width + column]
                groundPixels += 1
                if inMirror < 0.01 { boxInMirror += 1 }
                if abs(inMirror - seenDirectly) > 0.1 { different += 1 }
            }
        }
        #expect(boxInMirror > 30, "the box's reflection covers only \(boxInMirror) pixels")
        #expect(different <= groundPixels / 50, "\(different) of \(groundPixels) ground pixels differ")
    }

    /// A rough shiny ground blurs the reflection: just outside the mirror image's outline the
    /// ground is darker than a mirror's there, and just inside it lighter.
    @Test func aRoughGroundBlursTheReflection() {
        var scene = Self.skyLitScene()
        scene.lighting.bounces = 1  // the reflected box black, the reflected sky white
        var satin = Self.mirror()
        satin.roughness = 0.5
        let sharp = Self.sharedAverages(scene, ground: Self.mirror(), samples: 64)
        let blurred = Self.averages(scene, ground: satin, samples: 64)
        // Pixels a mirror shows as pure sky or pure box: the blur brings both towards the middle.
        var skyDarkened = 0, boxLightened = 0
        for index in sharp.indices {
            if sharp[index] > 0.99 && blurred[index] < 0.9 { skyDarkened += 1 }
            if sharp[index] < 0.01 && blurred[index] > 0.1 { boxLightened += 1 }
        }
        #expect(skyDarkened > 50 && boxLightened > 50, "\(skyDarkened) darkened, \(boxLightened) lightened")
    }

    /// What shows in the mirror gets as many bounces of light as the thing itself: under a white
    /// sky with two bounces, the grey box's reflection is lit (about 0.5 × the sky it sees), not
    /// black, as it was when the mirror counted as a bounce.
    @Test func theReflectionIsLitLikeTheShape() {
        let scene = Self.skyLitScene()
        var oneBounce = scene
        oneBounce.lighting.bounces = 1
        let dark = Self.sharedAverages(oneBounce, ground: Self.mirror(), samples: 64)
        let lit = Self.averages(scene, ground: Self.mirror(), samples: 64)
        let isGround = Self.showsGround(scene)
        let inReflection = dark.indices.filter { isGround[$0] && dark[$0] < 0.01 }
        let mean = inReflection.map { lit[$0] }.reduce(0, +) / Float(max(inReflection.count, 1))
        #expect(inReflection.count > 30 && mean > 0.15 && mean < 0.5, "\(inReflection.count) pixels, mean \(mean)")
    }

    /// The sun's highlight on a polished ground lies about the spot where a mirror would show
    /// the sun, and is far brighter than a matte ground there.
    @Test func thePolishedGroundShowsTheSunsHighlight() {
        var scene = Self.sunLitScene()
        scene.lighting.sunElevation = 70
        // The spot: where the camera's ray, mirrored in the ground, points at the sun.
        let sun = scene.lighting.sunDirection(cameraYaw: scene.camera.yaw)
        let eye = scene.camera.position
        let reach = (eye.y - Double(Self.groundHeight)) / sun.y
        let spot = Self.onGround(eye.x + reach * sun.x, eye.z + reach * sun.z)
        let index = Self.pixel(of: spot, camera: scene.camera)
        var polished = Self.mirror()
        polished.roughness = 0.2
        let shiny = Self.averages(scene, ground: polished, samples: 16)
        let matte = Self.averages(scene, ground: Self.ground(), samples: 16)
        #expect(shiny[index] > 10 * matte[index], "highlight \(shiny[index]) vs matte \(matte[index])")
        let brightest = shiny.indices.max { shiny[$0] < shiny[$1] } ?? 0
        let offset = (abs(brightest % Self.width - index % Self.width), abs(brightest / Self.width - index / Self.width))
        #expect(offset.0 <= 3 && offset.1 <= 3, "brightest pixel is \(offset) from the mirror spot")
    }

    /// A shine changes the picture; a roughness too near 1 for the shader to tell from 1 doesn't
    /// (the matte mode is chosen from the numbers the shader gets: `GroundModelTests.uniforms`).
    @Test func onlyAShineTheShaderCanSeeChangesThePicture() {
        let scene = Self.sunLitScene()
        let matte = Self.averages(scene, ground: Self.ground(), samples: 4)
        var satin = Self.ground(), nearlyMatte = Self.ground()
        satin.roughness = 0.5
        nearlyMatte.roughness = 1 - 1e-12
        #expect(Self.averages(scene, ground: satin, samples: 4) != matte)
        #expect(Self.averages(scene, ground: nearlyMatte, samples: 4) == matte)
    }

    // MARK: Ripples (step 30c)

    /// Ripples of no steepness are the flat ground, value for value, whatever their size and
    /// pattern say: matte and mirror.
    @Test func ripplesOfNoSteepnessChangeNothing() {
        let scene = Self.sunLitScene()
        for flat in [Self.ground(), Self.mirror()] {
            var sized = flat
            sized.rippleSize = 2
            sized.ripplePattern = .rings
            #expect(Self.averages(scene, ground: sized, samples: 8) == Self.averages(scene, ground: flat, samples: 8))
        }
    }

    /// On a mirror, ripples move what shows in the ground but add and take no light. Under the
    /// sky that brightens with height (as in `aMirrorGroundShowsTheSky`) the rippled picture
    /// differs from the flat one. Under an even white sky with a black box, a rippled white
    /// mirror shows white wherever the flat one does not show the box's reflection, less the
    /// few rays a ripple tilts onto the box: no ground pixel is brighter than the sky.
    @Test(arguments: Ground.RipplePattern.allCases)
    func ripplesMoveTheReflection(pattern: Ground.RipplePattern) {
        var rippled = Self.mirror()
        rippled.ripples = 0.15
        rippled.rippleSize = 0.8
        rippled.ripplePattern = pattern

        var graded = Self.skyLitScene()
        graded.lighting.skyHorizon = [0, 0, 0]
        graded.camera.pitch = 30
        let flat = Self.sharedAverages(graded, ground: Self.mirror(), samples: 32)
        let waved = Self.averages(graded, ground: rippled, samples: 32)
        let moved = zip(flat, waved).filter { abs($0 - $1) > 0.02 }.count
        #expect(moved > flat.count / 20, "only \(moved) pixels changed")

        var even = Self.skyLitScene()
        even.lighting.bounces = 1  // the box is black; a mirror bounce off the ground isn't counted
        let onGround = Self.showsGround(even)
        let values = Self.averages(even, ground: rippled, samples: 32)
        var tooBright = 0, sum: Float = 0, count: Float = 0
        for (value, isGround) in zip(values, onGround) where isGround {
            if value > 1.0001 { tooBright += 1 }
            sum += value
            count += 1
        }
        #expect(tooBright == 0)
        #expect(sum / count > 0.9, "the rippled mirror lost light: mean \(sum / count)")
    }

    /// Ripples too small for a pixel to show make the ground rougher instead: a mirror with
    /// the smallest ripples blurs the box's reflection, as a rough ground does, where the same
    /// ripples simply faded away would leave the flat mirror's sharp picture.
    @Test func ripplesTooSmallToSeeBlurTheReflection() {
        var scene = Self.skyLitScene()
        scene.lighting.bounces = 1  // the reflected box black, the reflected sky white
        var rippled = Self.mirror()
        rippled.ripples = 0.3
        rippled.rippleSize = Ground.rippleSizeRange.lowerBound
        let sharp = Self.sharedAverages(scene, ground: Self.mirror(), samples: 64)
        let blurred = Self.averages(scene, ground: rippled, samples: 64)
        var skyDarkened = 0, boxLightened = 0
        for index in sharp.indices {
            if sharp[index] > 0.99 && blurred[index] < 0.9 { skyDarkened += 1 }
            if sharp[index] < 0.01 && blurred[index] > 0.1 { boxLightened += 1 }
        }
        #expect(skyDarkened > 50 && boxLightened > 50, "\(skyDarkened) darkened, \(boxLightened) lightened")
    }

    /// A matte ground shows ripples as light and shade: lit by a low sun alone, some of its
    /// points are brighter than the flat ground and some darker.
    @Test func aMatteGroundShowsRipplesAsShading() {
        var scene = Self.sunLitScene()
        scene.lighting.sunElevation = 20
        var rippled = Self.ground()
        rippled.ripples = 0.2
        rippled.rippleSize = 1
        let flat = Self.averages(scene, ground: Self.ground(), samples: 8)
        let waved = Self.averages(scene, ground: rippled, samples: 8)
        // The flat ground's brightness in the sun, read at a point clear of the box and its shadow.
        let lit = flat[Self.pixel(of: Self.onGround(-6, 3), camera: scene.camera)]
        let brighter = zip(flat, waved).filter { abs($0 - lit) < 0.01 * lit && $1 > $0 * 1.1 }.count
        let darker = zip(flat, waved).filter { abs($0 - lit) < 0.01 * lit && $1 < $0 * 0.9 }.count
        #expect(brighter > 50 && darker > 50, "brighter \(brighter), darker \(darker)")
    }

    // MARK: Disc, below, off

    /// A disc of radius 3: ground inside, sky (white, 1) beyond its edge.
    @Test func aDiscEndsAtItsRadius() {
        let scene = Self.skyLitScene()
        let values = Self.averages(scene, ground: Self.ground(radius: 3), samples: 64)
        // Inside, but near enough to the box that it hides part of the sky.
        let inside = values[Self.pixel(of: Self.onGround(-2.5, 0.5), camera: scene.camera)]
        #expect(inside > 0.3 && inside <= Self.albedo, "inside \(inside)")
        #expect(abs(values[Self.pixel(of: Self.onGround(-5, 0.5), camera: scene.camera)] - 1) < 1e-4)
    }

    /// From below the ground isn't there: every ray that misses the box sees exactly the sky it
    /// sees with no ground. (The box itself differs: light from its underside bounces down
    /// onto the ground's top.)
    @Test func fromBelowTheGroundIsNotThere() {
        var scene = Self.sunLitScene()
        scene.lighting.skyBrightness = 1
        scene.lighting.bounces = 2
        scene.camera.pitch = -40  // the camera 14 × sin 40° ≈ 9 below the target, under the ground
        let with = Self.averages(scene, ground: Self.ground(), samples: 4)
        let without = Self.averages(scene, ground: nil, samples: 4)
        let corners = [0, Self.width - 1, (Self.height - 1) * Self.width, Self.height * Self.width - 1]
        #expect(corners.map { with[$0] } == corners.map { without[$0] })
        #expect(with != without, "the box should get light bounced off the ground")
    }

    /// A ground that is off changes no value.
    @Test func anOffGroundChangesNothing() {
        let scene = Self.sunLitScene()
        #expect(Self.averages(scene, ground: Self.ground(shown: false), samples: 2)
                == Self.averages(scene, ground: nil, samples: 2))
    }

    /// A camera grazing right above a shiny foreground ground still reflects the distant box
    /// cleanly (the reflected ray uses the pixel cone rather than the foreground ground's tiny hit width).
    @Test func grazingForegroundMirrorGroundReflectsCleanly() {
        var scene = Self.skyLitScene()
        scene.lighting.bounces = 1  // reflected box is black, sky is white
        scene.camera = OrbitCamera(target: [0, -1.5, 0], distance: 6, yaw: 0, pitch: 5, fieldOfView: 50)
        // Put the mirror just under the camera's ray near the foreground.
        var mirror = Self.mirror()
        mirror.height = scene.camera.position.y - 0.05
        let values = Self.averages(scene, ground: mirror, samples: 4)
        #expect(values.allSatisfy { $0.isFinite })
        let skyPixels = values.count { $0 > 0.9 }
        let boxPixels = values.count { $0 < 0.05 }
        #expect(skyPixels > 500 && boxPixels > 100, "sky \(skyPixels), box \(boxPixels)")
    }

    /// Wind direction rotates wave normals and water drift advances every ripple pattern (step 66b).
    @Test func windDirectionAndWaterDriftMoveRipples() {
        let scene = Self.sunLitScene()
        var base = Self.ground()
        base.roughness = 0.1
        base.ripples = 0.18
        base.rippleSize = 0.4
        base.ripplePattern = .waves

        let still = Self.averages(scene, ground: base, samples: 4)
        var rotated = base; rotated.rippleAngle = 75
        let turned = Self.averages(scene, ground: rotated, samples: 4)
        #expect(turned != still, "Wind direction should change the wave pattern")

        for pattern in Ground.RipplePattern.allCases {
            var a = base; a.ripplePattern = pattern
            var b = a; b.ripplePhase = 0.35
            #expect(Self.averages(scene, ground: a, samples: 4) != Self.averages(scene, ground: b, samples: 4),
                    "Water drift should advance \(pattern) ripples")
        }
    }
}
