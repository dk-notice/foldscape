import Foundation
import Metal
import Testing
@testable import Foldscape

/// Step 24a: the ground in the renderer (`Ground.h`). A bare box of half-side 1 over a ground
/// 1 below its bottom (y = −2), grey 0.5 everywhere, so every expected value is simple
/// arithmetic. The ground isn't in the model yet: the tests hand the renderer its uniforms.
@MainActor
struct GroundTests {
    static let renderer = ExtraLightTests.renderer
    static let width = 120, height = 90
    static let groundHeight: Float = -2
    static let albedo: Float = 0.5

    static func ground(_ mode: GroundMode, radius: Float = 0) -> GroundUniforms {
        GroundUniforms(colour: simd_float3(repeating: albedo), centre: .zero, height: groundHeight,
                       radius: radius, mode: mode)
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
    static func averages(_ scene: SceneModel, ground: GroundUniforms?, samples: Int) -> [Float] {
        let texture = renderer.renderAccumulation(width: width, height: height, samples: samples,
                                                  scene: scene, debugView: .shaded, ground: ground)
        var sums = [Float](repeating: 0, count: width * height * 4)
        texture.getBytes(&sums, bytesPerRow: width * 4 * MemoryLayout<Float>.stride,
                         from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        return (0..<width * height).map { pixel in
            (sums[4 * pixel] + sums[4 * pixel + 1] + sums[4 * pixel + 2]) / Float(3 * samples)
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
        let values = Self.averages(scene, ground: Self.ground(.matte), samples: 64)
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
        let values = Self.averages(scene, ground: Self.ground(.matte), samples: 4)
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
        var white = Self.ground(.matte), black = white
        white.colour = simd_float3(repeating: 1)
        black.colour = simd_float3(repeating: 0)
        let side = Self.pixel(of: Self.onFacingSide(scene.camera, height: -0.8), camera: scene.camera)
        let overWhite = Self.averages(scene, ground: white, samples: 64)[side]
        let overBlack = Self.averages(scene, ground: black, samples: 64)[side]
        #expect(overWhite > overBlack + 0.05, "\(overWhite) vs \(overBlack)")
    }

    // MARK: Disc, below, off

    /// A disc of radius 3: ground inside, sky (white, 1) beyond its edge.
    @Test func aDiscEndsAtItsRadius() {
        let scene = Self.skyLitScene()
        let values = Self.averages(scene, ground: Self.ground(.matte, radius: 3), samples: 64)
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
        let with = Self.averages(scene, ground: Self.ground(.matte), samples: 4)
        let without = Self.averages(scene, ground: nil, samples: 4)
        let corners = [0, Self.width - 1, (Self.height - 1) * Self.width, Self.height * Self.width - 1]
        #expect(corners.map { with[$0] } == corners.map { without[$0] })
        #expect(with != without, "the box should get light bounced off the ground")
    }

    /// A ground that is off changes no value.
    @Test func anOffGroundChangesNothing() {
        let scene = Self.sunLitScene()
        #expect(Self.averages(scene, ground: Self.ground(.off), samples: 2)
                == Self.averages(scene, ground: nil, samples: 2))
    }

    // MARK: Shadow only

    /// A shadow-only ground shows the sky behind it (white, 1) where nothing shades it, and
    /// darker in the box's shadow; the box itself looks as with no ground.
    @Test func aShadowOnlyGroundShowsTheSkyDarkenedByShadows() {
        var scene = Self.sunLitScene()
        scene.lighting.skyBrightness = 1
        let values = Self.averages(scene, ground: Self.ground(.shadowOnly), samples: 64)
        let (shadow, lit) = Self.shadowAndLitPoints(scene)
        // Twice as far out on the sun's side: the box hides almost none of the sky there.
        #expect(abs(values[Self.pixel(of: [2 * lit.x, lit.y, 2 * lit.z], camera: scene.camera)] - 1) < 0.03)
        #expect(values[Self.pixel(of: shadow, camera: scene.camera)] < 0.6)
        let top = Self.pixel(of: [0, 1, 0], camera: scene.camera)
        let withoutGround = Self.averages(scene, ground: nil, samples: 64)
        #expect(values[top] == withoutGround[top])
    }
}

