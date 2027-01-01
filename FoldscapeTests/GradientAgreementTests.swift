import Metal
import Testing
@testable import Foldscape

/// The gradient is worked out twice: on the GPU for the picture (`gradientColour()` in
/// PathTracer.h) and on the CPU for the inspector's strip and for blending gradients of
/// different lengths (`GradientRamp`). Pictures pin the GPU one only loosely, so this compares
/// the two along the whole ramp, for every named set at every colour count (step 40c-1).
@Suite(.tags(.gpu))
nonisolated struct GradientAgreementTests {
    /// Points along the ramp, past both ends too (u wraps).
    static let points: [Float] = (0...200).map { -0.5 + 2 * Float($0) / 200 }

    @Test(arguments: GradientSet.all.map(\.name))
    func theStripAndThePictureAgree(setName: String) throws {
        let set = try #require(GradientSet.all.first { $0.name == setName })
        let gpu = try TestGPU()
        let kernel = try gpu.kernel("gradientCheck")
        for count in Material.gradientCountRange {
            var material = Material()
            material.applyGradient(set.colours)
            material.gradientCount = count
            material.distributeGradientStopsEvenly()
            let colours = try Self.gpuColours(material, gpu: gpu, kernel: kernel)
            let ramp = GradientRamp(material)
            // The GPU clamps to 0…1 (`saturate`), the ramp only below 0: past 1 the strip's
            // screen clips it, and `Material.gradientStops` clamps what it resamples.
            let far = zip(Self.points, colours).count { u, colour in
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

    /// Custom stop positions (including squeezed bands, 8 stops, and wrap seams), biased
    /// midpoints, and all three curves (`Smooth`, `Linear`, `Step`) match between GPU and CPU.
    @Test(arguments: Material.GradientCurve.allCases)
    func customPositionsMidpointsAndCurvesMatchTheStrip(curve: Material.GradientCurve) throws {
        for isClamped in [false, true] {
            var material = Material()
            material.applyGradientSet(.carmine)
            material.gradientClamp = isClamped
            material.gradientCurve = curve
            material.gradientCount = 5
            material.gradientPositions = [0.12, 0.48, 0.56, 0.72, 0.85, 0.90, 0.95, 1.0]
            material.gradientMidpoints = [0.22, 0.78, 0.35, 0.65, 0.5, 0.5, 0.5, 0.5]
            material.gradientColours[3] = ScreenColour.linear([0.2, 0.45, 0.62])
            material.gradientColours[4] = ScreenColour.linear([0.75, 0.65, 0.30])
            let gpu = try Self.gpuColours(material)
            let ramp = GradientRamp(material)
            // Skip exact Step discontinuity within 1e-3 of a boundary where float32 vs Double can flip.
            let far = zip(Self.points, gpu).count { driver, colour in
                let u = GradientRamp.mappedDriver(Double(driver), material: material)
                let cpu = simd_clamp(ramp.colour(at: u), .zero, .one)
                if curve == .step {
                    let near = simd_clamp(ramp.colour(at: u - 1e-3), .zero, .one)
                    let next = simd_clamp(ramp.colour(at: u + 1e-3), .zero, .one)
                    if simd_distance(near, next) > 1e-3 { return false }
                }
                return simd_distance(SIMD3<Float>(cpu), colour) > 1e-4
            }
            #expect(far == 0, "\(curve.name) (clamp=\(isClamped)): \(far) of \(Self.points.count) points differ")
        }

        // 8-stop non-uniform ramp also agrees across all stops.
        var eight = Material()
        eight.gradientCount = 8
        eight.gradientCurve = curve
        eight.gradientClamp = true
        eight.gradientPositions = [0.0, 0.08, 0.19, 0.33, 0.51, 0.68, 0.86, 1.0]
        eight.gradientMidpoints = [0.2, 0.8, 0.4, 0.6, 0.3, 0.7, 0.5, 0.5]
        let gpu = try Self.gpuColours(eight)
        let ramp = GradientRamp(eight)
        let far = zip(Self.points, gpu).count { driver, colour in
            let u = GradientRamp.mappedDriver(Double(driver), material: eight)
            let cpu = simd_clamp(ramp.colour(at: u), .zero, .one)
            if curve == .step {
                let near = simd_clamp(ramp.colour(at: u - 1e-3), .zero, .one)
                let next = simd_clamp(ramp.colour(at: u + 1e-3), .zero, .one)
                if simd_distance(near, next) > 1e-3 { return false }
            }
            return simd_distance(SIMD3<Float>(cpu), colour) > 1e-4
        }
        #expect(far == 0, "8-stop \(curve.name): \(far) of \(Self.points.count) points differ")
        // Coincident stops (zero-width segment) create a crisp edge without NaN or mismatch.
        var hardEdge = Material()
        hardEdge.gradientCount = 3
        hardEdge.gradientClamp = true
        hardEdge.gradientCurve = curve
        hardEdge.gradientPositions = [0.0, 0.5, 0.5, 1.0, 1.0, 1.0, 1.0, 1.0]
        let edgeGPU = try Self.gpuColours(hardEdge)
        let edgeRamp = GradientRamp(hardEdge)
        let edgeFar = zip(Self.points, edgeGPU).count { driver, colour in
            let u = GradientRamp.mappedDriver(Double(driver), material: hardEdge)
            if abs(u - 0.5) < 1e-3 { return false }
            let cpu = simd_clamp(edgeRamp.colour(at: u), .zero, .one)
            return simd_distance(SIMD3<Float>(cpu), colour) > 1e-4
        }
        #expect(edgeFar == 0, "Coincident stop \(curve.name): \(edgeFar) points differ")
    }

    /// The shader's colour at each of `points`, for `material` with repeat 1 and offset 0.
    static func gpuColours(_ material: Material, gpu: TestGPU? = nil,
                           kernel: MTLComputePipelineState? = nil) throws -> [SIMD3<Float>] {
        let gpu = try gpu ?? TestGPU()
        let kernel = try kernel ?? gpu.kernel("gradientCheck")
        var uniforms = MaterialUniforms(material)
        uniforms.gradientRepeat = 1
        uniforms.gradientOffset = 0
        let colours: [SIMD4<Float>] = try gpu.run(kernel, [.value(uniforms), .list(points)],
                                                  width: points.count)
        return colours.map { SIMD3($0.x, $0.y, $0.z) }
    }
}
