import Foundation
import Metal
import simd
import Testing
@testable import Foldscape

/// Checks the denoiser's guide images against the camera maths done independently here, in
/// Double on the CPU. If depth, motion or the matrices disagree, MetalFX follows the picture to
/// the wrong place and smears it while the camera moves, with nothing on screen saying why.
@Suite(.tags(.gpu))
@MainActor
struct GuideImageTests {
    static let renderer = ReferenceImageTests.renderer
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
        var normal: [SIMD3<Float>]
    }

    /// The guide images of `scene`, rendered once for the tests that read them.
    static let guides = Result { try renderGuides() }

    /// One sample through the pixel centres, writing the guide images, read back.
    private static func renderGuides() throws -> Guides {
        let denoiser = try #require(Denoiser(device: renderer.device, inputWidth: width, inputHeight: height,
                                             outputWidth: width, outputHeight: height))
        let commandBuffer = try #require(renderer.commandQueue.makeCommandBuffer())
        let accumulation = renderer.makeAccumulation(width: width, height: height)
        renderer.encodeSample(into: accumulation, sampleIndex: 0, on: commandBuffer, scene: scene, debugView: .shaded,
                              jitter: SIMD2(0.5, 0.5), guides: denoiser.guides, previousCamera: previousCamera)
        let depth = try readable(denoiser.guides.depth, commandBuffer)
        let motion = try readable(denoiser.guides.motion, commandBuffer)
        let normal = try readable(denoiser.guides.normal, commandBuffer)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        #expect(commandBuffer.status == .completed, "the GPU job failed: \(String(describing: commandBuffer.error))")

        var depthValues = [Float](repeating: 0, count: width * height)
        depth.getBytes(&depthValues, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        var motionValues = [Float16](repeating: 0, count: width * height * 2)
        motion.getBytes(&motionValues, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        let pairs = (0..<width * height).map { SIMD2(Float(motionValues[2 * $0]), Float(motionValues[2 * $0 + 1])) }
        var normalValues = [Float16](repeating: 0, count: width * height * 4)
        normal.getBytes(&normalValues, bytesPerRow: width * 8, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        let normals = (0..<width * height).map {
            SIMD3(Float(normalValues[4 * $0]), Float(normalValues[4 * $0 + 1]), Float(normalValues[4 * $0 + 2]))
        }
        return Guides(depth: depthValues, motion: pairs, normal: normals)
    }

    /// A CPU-readable copy of a GPU-only texture, filled by the same command buffer.
    static func readable(_ texture: MTLTexture, _ commandBuffer: MTLCommandBuffer) throws -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: texture.pixelFormat, width: texture.width, height: texture.height, mipmapped: false)
        descriptor.storageMode = .shared
        let copy = try #require(renderer.device.makeTexture(descriptor: descriptor))
        let blit = try #require(commandBuffer.makeBlitCommandEncoder())
        blit.copy(from: texture, to: copy)
        blit.endEncoding()
        return copy
    }

    /// The ray through a pixel's centre, as generateRay builds it.
    static func rayDirection(_ x: Int, _ y: Int, _ camera: OrbitCamera) -> SIMD3<Double> {
        let aspect = Double(width) / Double(height)
        let tanHalf = camera.tanHalfFieldOfView
        let ndcX = (Double(x) + 0.5) / Double(width) * 2 - 1
        let ndcY = -((Double(y) + 0.5) / Double(height) * 2 - 1)
        return normalize(camera.forward + ndcX * tanHalf * aspect * camera.right + ndcY * tanHalf * camera.up)
    }

    /// Where a point (or, with `isDirection`, a direction) lands in a camera's image, in pixels.
    static func pixelPosition(_ v: SIMD3<Double>, isDirection: Bool, _ camera: OrbitCamera) -> SIMD2<Double> {
        let aspect = Double(width) / Double(height)
        let tanHalf = camera.tanHalfFieldOfView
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
    @Test func motionFollowsTheCamera() throws {
        let guides = try Self.guides.get()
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

    /// The normal guide on the surface: a direction of length 1 (half-floats hold about three
    /// digits), in world space, so it faces the camera that sees it (but for a few at edges). Until 2027-01-01 nothing
    /// read this guide: zeros, or a normal left in another space, would have passed.
    @Test func theNormalGuideIsAUnitDirectionFacingTheCamera() throws {
        let guides = try Self.guides.get()
        var surface = 0, wrongLength = 0, facingAway = 0
        for y in 0..<Self.height {
            for x in 0..<Self.width where guides.depth[y * Self.width + x] > 0 {
                let normal = SIMD3<Double>(guides.normal[y * Self.width + x])
                surface += 1
                if abs(length(normal) - 1) > 0.01 { wrongLength += 1 }
                if dot(normal, Self.rayDirection(x, y, Self.scene.camera)) > 0.05 { facingAway += 1 }
            }
        }
        #expect(surface > 1000)
        #expect(wrongLength == 0, "\(wrongLength) of \(surface) normals are not of length 1")
        // Not none: a fractal's normal is a difference of distance estimates, and at an edge seen
        // side-on it can tip a little past the view (6 of 9,243 measured, 2027-01-01).
        #expect(facingAway * 100 < surface, "\(facingAway) of \(surface) normals face away from the camera")
    }

    /// The matrices handed to MetalFX must reproduce the depth guide and the pixel position of
    /// every surface point; otherwise it misreads depth and motion.
    @Test func matricesMatchTheGuides() throws {
        let guides = try Self.guides.get()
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

    /// The surface guides at every pixel of `scene`: matte colour, mirror colour (red, green,
    /// blue each) and roughness.
    static func surfaceGuides(_ scene: SceneModel) throws
        -> (depth: [Float], albedo: [SIMD3<Float>], specular: [SIMD3<Float>], roughness: [Float]) {
        let denoiser = try #require(Denoiser(device: renderer.device, inputWidth: width,
                                             inputHeight: height, outputWidth: width, outputHeight: height))
        let commandBuffer = try #require(renderer.commandQueue.makeCommandBuffer())
        let accumulation = renderer.makeAccumulation(width: width, height: height)
        renderer.encodeSample(into: accumulation, sampleIndex: 0, on: commandBuffer, scene: scene, debugView: .shaded,
                              jitter: SIMD2(0.5, 0.5), guides: denoiser.guides)
        let copies = try [denoiser.guides.depth, denoiser.guides.albedo, denoiser.guides.specularAlbedo,
                          denoiser.guides.roughness].map { try readable($0, commandBuffer) }
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        #expect(commandBuffer.status == .completed, "the GPU job failed: \(String(describing: commandBuffer.error))")
        let region = MTLRegionMake2D(0, 0, width, height)
        var depth = [Float](repeating: 0, count: width * height)
        copies[0].getBytes(&depth, bytesPerRow: width * 4, from: region, mipmapLevel: 0)
        func colours(_ texture: MTLTexture) -> [SIMD3<Float>] {
            var values = [Float16](repeating: 0, count: width * height * 4)
            texture.getBytes(&values, bytesPerRow: width * 8, from: region, mipmapLevel: 0)
            return (0..<width * height).map { SIMD3(Float(values[4 * $0]), Float(values[4 * $0 + 1]), Float(values[4 * $0 + 2])) }
        }
        var roughness = [Float16](repeating: 0, count: width * height)
        copies[3].getBytes(&roughness, bytesPerRow: width * 2, from: region, mipmapLevel: 0)
        return (depth, colours(copies[1]), colours(copies[2]), roughness.map { Float($0) })
    }

    /// The denoiser is told about the shine (step 30a). A matte surface and the sky: no mirror
    /// colour, fully rough. A polished metal: its colour is the mirror's, nothing is matte, and
    /// the roughness is the slider's.
    @Test func theShineIsWrittenForTheDenoiser() throws {
        let matte = try Self.surfaceGuides(Self.scene)
        #expect(matte.specular.allSatisfy { $0 == .zero } && matte.roughness.allSatisfy { $0 == 1 })

        var scene = Self.scene
        scene.material.roughness = 0.25
        scene.material.metal = 1
        let metal = try Self.surfaceGuides(scene)
        var surface = 0, wrong = 0
        for index in metal.depth.indices {
            if metal.depth[index] > 0 {
                surface += 1
                // The metal's mirror colour is the matte surface's colour, to a half-float's digits.
                if metal.albedo[index] != .zero || metal.roughness[index] != 0.25
                    || simd_length(metal.specular[index] - matte.albedo[index]) > 0.002 { wrong += 1 }
            } else if metal.specular[index] != .zero || metal.roughness[index] != 1 {
                wrong += 1
            }
        }
        #expect(surface > 1000 && wrong == 0, "\(wrong) pixels wrong of \(surface) on the surface")
    }

    /// A clear coat over a matte surface is written as a shine (step 32): the coat's 4 % as the
    /// mirror colour and the coat's own roughness, the colour under it still matte. A dull coat
    /// keeps its 4 %: it is written no rougher than 0.7, where a bare shine would start to fade.
    @Test(arguments: [(0.25, 0.25), (0.9, 0.7)])
    func aCoatIsWrittenForTheDenoiser(coatRoughness: Double, written: Float) throws {
        var scene = Self.scene
        scene.material.coat = 1
        scene.material.coatRoughness = coatRoughness
        let coated = try Self.surfaceGuides(scene)
        let surface = coated.depth.indices.filter { coated.depth[$0] > 0 }
        let wrong = surface.filter { abs(coated.roughness[$0] - written) > 0.001 || coated.albedo[$0] == .zero
            || simd_length(coated.specular[$0] - SIMD3(repeating: 0.04)) > 0.001 }
        #expect(surface.count > 1000 && wrong.isEmpty, "\(wrong.count) pixels wrong of \(surface.count) on the surface")
    }

    /// Fog hides the shine with the surface: a polished metal far inside thick fog is written as
    /// the fog is on a matte surface (its colour as matte, no mirror colour, fully rough), since
    /// flat fog is what the pixel shows.
    @Test func fogHidesTheShineFromTheDenoiser() throws {
        var scene = Self.scene
        scene.material.roughness = 0.25
        scene.material.metal = 1
        scene.lighting.fog = Fog(isShown: true, distance: Fog.distanceRange.lowerBound, hug: 0, amount: 1)
        scene.camera.distance *= 20
        let fogged = try Self.surfaceGuides(scene)
        let surface = fogged.depth.indices.filter { fogged.depth[$0] > 0 }
        let shiny = surface.filter { fogged.roughness[$0] < 0.99 || simd_length(fogged.specular[$0]) > 0.01
            || fogged.albedo[$0] == .zero }
        try #require(surface.isEmpty == false)
        #expect(shiny.isEmpty, "\(shiny.count) of \(surface.count) surface pixels still shiny")
    }

    /// `DebugView.albedo` and `DebugView.motion` exit `radiance()` right after bounce 0
    /// (`firstHitOnly`) instead of running shadow rays or further bounces, and must match
    /// `radiance()`'s bounce-0 albedo and motion guides across fractal, ground, clear coat, fog,
    /// and sky pixels.
    @Test func albedoAndMotionDebugViewsMatchFirstHitGuides() throws {
        var rich = Self.scene
        rich.ground = Ground(isShown: true, height: -1.1, colour: [0.35, 0.45, 0.55])
        rich.material.coat = 0.6
        rich.lighting.fog = Fog(isShown: true, distance: 6, hug: 0, amount: 0.4)

        let denoiser = try #require(Denoiser(device: Self.renderer.device, inputWidth: Self.width,
                                             inputHeight: Self.height, outputWidth: Self.width,
                                             outputHeight: Self.height))
        let commandBuffer = try #require(Self.renderer.commandQueue.makeCommandBuffer())
        let shadedAccum = Self.renderer.makeAccumulation(width: Self.width, height: Self.height)
        let albedoAccum = Self.renderer.makeAccumulation(width: Self.width, height: Self.height, storageMode: .shared)
        let motionAccum = Self.renderer.makeAccumulation(width: Self.width, height: Self.height, storageMode: .shared)
        Self.renderer.encodeSample(into: shadedAccum, sampleIndex: 0, on: commandBuffer, scene: rich,
                                   debugView: .shaded, jitter: SIMD2(0.5, 0.5), guides: denoiser.guides,
                                   previousCamera: Self.previousCamera)
        Self.renderer.encodeSample(into: albedoAccum, sampleIndex: 0, on: commandBuffer, scene: rich,
                                   debugView: .albedo, jitter: SIMD2(0.5, 0.5))
        Self.renderer.encodeSample(into: motionAccum, sampleIndex: 0, on: commandBuffer, scene: rich,
                                   debugView: .motion, jitter: SIMD2(0.5, 0.5), previousCamera: Self.previousCamera)
        let albedoGuideTex = try Self.readable(denoiser.guides.albedo, commandBuffer)
        let motionGuideTex = try Self.readable(denoiser.guides.motion, commandBuffer)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        #expect(commandBuffer.status == .completed, "the GPU job failed: \(String(describing: commandBuffer.error))")

        let count = Self.width * Self.height
        let region = MTLRegionMake2D(0, 0, Self.width, Self.height)
        var guideAlbedoRaw = [Float16](repeating: 0, count: count * 4)
        albedoGuideTex.getBytes(&guideAlbedoRaw, bytesPerRow: Self.width * 8, from: region, mipmapLevel: 0)
        var guideMotionRaw = [Float16](repeating: 0, count: count * 2)
        motionGuideTex.getBytes(&guideMotionRaw, bytesPerRow: Self.width * 4, from: region, mipmapLevel: 0)
        var debugAlbedo = [SIMD4<Float>](repeating: .zero, count: count)
        albedoAccum.getBytes(&debugAlbedo, bytesPerRow: Self.width * 16, from: region, mipmapLevel: 0)
        var debugMotion = [SIMD4<Float>](repeating: .zero, count: count)
        motionAccum.getBytes(&debugMotion, bytesPerRow: Self.width * 16, from: region, mipmapLevel: 0)

        func decodeSRGB(_ c: Float) -> Float {
            c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }

        var albedoMismatches = 0
        var motionMismatches = 0
        for i in 0..<count {
            let expectedAlbedo = SIMD3<Float>(Float(guideAlbedoRaw[4 * i]),
                                              Float(guideAlbedoRaw[4 * i + 1]),
                                              Float(guideAlbedoRaw[4 * i + 2]))
            let actualAlbedo = SIMD3<Float>(debugAlbedo[i].x, debugAlbedo[i].y, debugAlbedo[i].z)
            if simd_length(actualAlbedo - expectedAlbedo) > 0.004 { albedoMismatches += 1 }

            let mx = Float(guideMotionRaw[2 * i])
            let my = Float(guideMotionRaw[2 * i + 1])
            let expectedMotion = SIMD3<Float>(
                decodeSRGB(min(max(0.5 - 0.5 * mx / 16.0, 0), 1)),
                decodeSRGB(min(max(0.5 - 0.5 * my / 16.0, 0), 1)),
                decodeSRGB(0.5)
            )
            let actualMotion = SIMD3<Float>(debugMotion[i].x, debugMotion[i].y, debugMotion[i].z)
            if simd_length(actualMotion - expectedMotion) > 0.004 { motionMismatches += 1 }
        }
        #expect(albedoMismatches == 0, "\(albedoMismatches) of \(count) Albedo debug pixels diverged from first-hit guide")
        #expect(motionMismatches == 0, "\(motionMismatches) of \(count) Motion debug pixels diverged from first-hit guide")
    }
}
