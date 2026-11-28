import Foundation
import Metal
import simd
import Testing
@testable import Foldscape

/// Checks the denoiser's guide images against the camera maths done independently here, in
/// Double on the CPU. If depth, motion or the matrices disagree, MetalFX follows the picture to
/// the wrong place and smears it while the camera moves, with nothing on screen saying why.
@MainActor
struct GuideImageTests {
    static let renderer = Renderer()
    static let width = 160
    static let height = 120
    static let scene = ReferenceImageTests.scene
    /// Last frame's camera: turned, tilted, further away and shifted, so every part of the
    /// projection takes part.
    static let previousCamera: OrbitCamera = {
        var camera = scene.camera
        camera.yaw += 3
        camera.pitch -= 2
        camera.distance *= 1.05
        camera.target += [0.05, -0.03, 0.02]
        return camera
    }()

    struct Guides {
        var depth: [Float]
        var motion: [SIMD2<Float>]  // in pixels
    }

    /// One sample through the pixel centres, writing the guide images, read back.
    static func renderGuides() -> Guides {
        guard let denoiser = Denoiser(device: renderer.device, commandQueue: renderer.commandQueue,
                                      inputWidth: width, inputHeight: height, outputWidth: width, outputHeight: height),
              let commandBuffer = renderer.commandQueue.makeCommandBuffer()
        else { fatalError("No denoiser on this GPU") }
        let accumulation = renderer.makeAccumulation(width: width, height: height)
        renderer.encodeSample(into: accumulation, sampleIndex: 0, on: commandBuffer, scene: scene, debugView: .shaded,
                              previousCamera: previousCamera,
                              denoiser: .init(randomOffset: 0, jitter: SIMD2(0.5, 0.5), guides: denoiser.guides))
        let depth = readable(denoiser.guides.depth, commandBuffer)
        let motion = readable(denoiser.guides.motion, commandBuffer)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        var depthValues = [Float](repeating: 0, count: width * height)
        depth.getBytes(&depthValues, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        var motionValues = [Float16](repeating: 0, count: width * height * 2)
        motion.getBytes(&motionValues, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        let pairs = (0..<width * height).map { SIMD2(Float(motionValues[2 * $0]), Float(motionValues[2 * $0 + 1])) }
        return Guides(depth: depthValues, motion: pairs)
    }

    /// A CPU-readable copy of a GPU-only texture, filled by the same command buffer.
    static func readable(_ texture: MTLTexture, _ commandBuffer: MTLCommandBuffer) -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: texture.pixelFormat, width: texture.width, height: texture.height, mipmapped: false)
        descriptor.storageMode = .shared
        let copy = renderer.device.makeTexture(descriptor: descriptor)!
        let blit = commandBuffer.makeBlitCommandEncoder()!
        blit.copy(from: texture, to: copy)
        blit.endEncoding()
        return copy
    }

    /// The ray through a pixel's centre, as generateRay builds it.
    static func rayDirection(_ x: Int, _ y: Int, _ camera: OrbitCamera) -> SIMD3<Double> {
        let aspect = Double(width) / Double(height)
        let tanHalf = tan(camera.fieldOfView * .pi / 360)
        let ndcX = (Double(x) + 0.5) / Double(width) * 2 - 1
        let ndcY = -((Double(y) + 0.5) / Double(height) * 2 - 1)
        return normalize(camera.forward + ndcX * tanHalf * aspect * camera.right + ndcY * tanHalf * camera.up)
    }

    /// Where a point (or, with `isDirection`, a direction) lands in a camera's image, in pixels.
    static func pixelPosition(_ v: SIMD3<Double>, isDirection: Bool, _ camera: OrbitCamera) -> SIMD2<Double> {
        let aspect = Double(width) / Double(height)
        let tanHalf = tan(camera.fieldOfView * .pi / 360)
        let fromCamera = isDirection ? v : v - camera.position
        let ahead = dot(fromCamera, camera.forward)
        let ndcX = dot(fromCamera, camera.right) / (ahead * tanHalf * aspect)
        let ndcY = dot(fromCamera, camera.up) / (ahead * tanHalf)
        return SIMD2((ndcX * 0.5 + 0.5) * Double(width), (0.5 - ndcY * 0.5) * Double(height))
    }

    /// The surface point a pixel sees, rebuilt from the depth guide (depth = near ÷ distance ahead).
    static func point(_ x: Int, _ y: Int, depth: Float) -> SIMD3<Double> {
        let camera = scene.camera
        let direction = rayDirection(x, y, camera)
        let ahead = camera.nearPlane / Double(depth)
        return camera.position + direction * (ahead / dot(direction, camera.forward))
    }

    /// Motion = where the point was last frame minus where it is now, in pixels; for the sky,
    /// the direction is projected instead. Half-floats hold about three significant digits.
    @Test func motionFollowsTheCamera() {
        let guides = Self.renderGuides()
        var surface = 0, sky = 0, worst = 0.0
        for y in 0..<Self.height {
            for x in 0..<Self.width {
                let index = y * Self.width + x
                let depth = guides.depth[index]
                let now = SIMD2(Double(x) + 0.5, Double(y) + 0.5)
                let before = depth > 0
                    ? Self.pixelPosition(Self.point(x, y, depth: depth), isDirection: false, Self.previousCamera)
                    : Self.pixelPosition(Self.rayDirection(x, y, Self.scene.camera), isDirection: true, Self.previousCamera)
                if depth > 0 { surface += 1 } else { sky += 1 }
                let expected = before - now
                let error = length(SIMD2<Double>(guides.motion[index]) - expected) / (0.02 + 0.002 * length(expected))
                worst = max(worst, error)
            }
        }
        #expect(surface > 1000 && sky > 1000, "the test scene should show both: \(surface) surface, \(sky) sky")
        #expect(worst <= 1, "motion off by \(worst)× the tolerance")
    }

    /// The matrices handed to MetalFX must reproduce the depth guide and the pixel position of
    /// every surface point; otherwise it misreads depth and motion.
    @Test func matricesMatchTheGuides() {
        let guides = Self.renderGuides()
        let aspect = Double(Self.width) / Double(Self.height)
        let toClip = Self.scene.camera.viewToClipMatrix(aspect: aspect) * Self.scene.camera.worldToViewMatrix
        var checked = 0
        for y in stride(from: 0, to: Self.height, by: 3) {
            for x in stride(from: 0, to: Self.width, by: 3) {
                let depth = guides.depth[y * Self.width + x]
                guard depth > 0 else { continue }
                let p = Self.point(x, y, depth: depth)
                let clip = toClip * SIMD4<Float>(Float(p.x), Float(p.y), Float(p.z), 1)
                let ndc = SIMD2(clip.x, clip.y) / clip.w
                let expectedNDC = SIMD2(Float((Double(x) + 0.5) / Double(Self.width) * 2 - 1),
                                        Float(1 - (Double(y) + 0.5) / Double(Self.height) * 2))
                #expect(abs(clip.z / clip.w - depth) <= 1e-4 * depth, "depth at \(x), \(y)")
                #expect(length(ndc - expectedNDC) <= 1e-3, "position at \(x), \(y): \(ndc) vs \(expectedNDC)")
                checked += 1
            }
        }
        #expect(checked > 100)
    }
}
