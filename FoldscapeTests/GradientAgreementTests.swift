import Metal
import Testing
@testable import Foldscape

/// The gradient is worked out twice: on the GPU for the picture (`gradientColour()` in
/// PathTracer.h) and on the CPU for the inspector's strip and for blending gradients of
/// different lengths (`GradientRamp`). Pictures pin the GPU one only loosely, so this compares
/// the two along the whole ramp, for every named set at every colour count (step 40c-1).
@Suite(.tags(.gpu))
struct GradientAgreementTests {
    /// Points along the ramp, past both ends too (u wraps).
    static let points: [Float] = (0...200).map { -0.5 + 2 * Float($0) / 200 }

    @Test(arguments: GradientSet.all.map(\.name))
    func theStripAndThePictureAgree(setName: String) throws {
        let set = try #require(GradientSet.all.first { $0.name == setName })
        for count in Material.gradientCountRange {
            var material = Material()
            material.applyGradient(set.colours)
            material.gradientCount = count
            let gpu = try Self.gpuColours(material)
            let ramp = GradientRamp(material)
            // The GPU clamps to 0…1 (`saturate`), the ramp only below 0: past 1 the strip's
            // screen clips it, and `Material.gradientStops` clamps what it resamples.
            let far = zip(Self.points, gpu).count { u, colour in
                let cpu = simd_clamp(ramp.colour(at: Double(u)), .zero, .one)
                return simd_distance(SIMD3<Float>(cpu), colour) > 1e-4
            }
            #expect(far == 0, "\(setName), \(count) colours: \(far) of \(Self.points.count) points differ")
        }
    }

    /// Cavity and Creases (and a crossfade between them) run through the exact same colour ramp as
    /// Orbit, so the inspector's gradient strip agrees with the shader for every gradient source.
    @Test(arguments: Material.GradientSource.allCases)
    func everyGradientSourceMatchesTheStrip(source: Material.GradientSource) throws {
        var material = Material()
        material.gradientSource = source
        let gpu = try Self.gpuColours(material)
        let ramp = GradientRamp(material)
        let far = zip(Self.points, gpu).count { u, colour in
            let cpu = simd_clamp(ramp.colour(at: Double(u)), .zero, .one)
            return simd_distance(SIMD3<Float>(cpu), colour) > 1e-4
        }
        #expect(far == 0, "\(source): \(far) of \(Self.points.count) points differ")

        // Crossfade between two sources with identical driver values also matches the strip.
        if source != .orbit {
            material.gradientSourceMorph = Material.GradientSourceMorph(source: .orbit, amount: 0.4)
            let mixed = try Self.gpuColours(material)
            let mixedFar = zip(Self.points, mixed).count { u, colour in
                let cpu = simd_clamp(ramp.colour(at: Double(u)), .zero, .one)
                return simd_distance(SIMD3<Float>(cpu), colour) > 1e-4
            }
            #expect(mixedFar == 0, "\(source) crossfade: \(mixedFar) of \(Self.points.count) points differ")
        }
    }

    /// In Clamp mode (normal window, inverted window where min > max, and degenerate min == max),
    /// the GPU ramp and CPU `GradientRamp` agree across values inside and outside `[min, max]`.
    @Test(arguments: [(0.15, 0.75), (0.8, 0.2), (0.4, 0.4)])
    func clampedWindowMatchesTheStrip(minBound: Double, maxBound: Double) throws {
        var material = Material()
        material.gradientClamp = true
        material.gradientMin = minBound
        material.gradientMax = maxBound
        let gpu = try Self.gpuColours(material)
        let ramp = GradientRamp(material)
        let far = zip(Self.points, gpu).count { driver, colour in
            let u = GradientRamp.mappedDriver(Double(driver), material: material)
            let cpu = simd_clamp(ramp.colour(at: u), .zero, .one)
            return simd_distance(SIMD3<Float>(cpu), colour) > 1e-4
        }
        #expect(far == 0, "Clamp [\(minBound), \(maxBound)]: \(far) of \(Self.points.count) points differ")
    }

    /// The shader's colour at each of `points`, for `material` with repeat 1 and offset 0.
    static func gpuColours(_ material: Material) throws -> [SIMD3<Float>] {
        let device = try #require(MTLCreateSystemDefaultDevice())
        let library = try device.makeDefaultLibrary(bundle: Bundle(for: GradientToken.self))
        let queue = try #require(device.makeCommandQueue())
        let pipeline = try device.makeComputePipelineState(function: try #require(library.makeFunction(name: "gradientCheck")))
        var uniforms = MaterialUniforms(material)
        uniforms.gradientRepeat = 1
        uniforms.gradientOffset = 0
        let count = points.count
        let input = try #require(device.makeBuffer(bytes: points, length: count * MemoryLayout<Float>.stride,
                                                    options: .storageModeShared))
        let output = try #require(device.makeBuffer(length: count * MemoryLayout<SIMD4<Float>>.stride,
                                                     options: .storageModeShared))
        let commandBuffer = try #require(queue.makeCommandBuffer())
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
        encoder.setComputePipelineState(pipeline)
        encoder.setBytes(&uniforms, length: MemoryLayout<MaterialUniforms>.stride, index: 0)
        encoder.setBuffer(input, offset: 0, index: 1)
        encoder.setBuffer(output, offset: 0, index: 2)
        encoder.dispatchThreads(MTLSize(width: count, height: 1, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        let values = output.contents().bindMemory(to: SIMD4<Float>.self, capacity: count)
        return UnsafeBufferPointer(start: values, count: count).map { SIMD3($0.x, $0.y, $0.z) }
    }
}

private final class GradientToken {}
