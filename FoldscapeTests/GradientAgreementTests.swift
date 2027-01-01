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

    /// A crossfade between two gradient sources (a Mixer or Timeline blend from Cavity to Orbit,
    /// say) mixes the ramp's colour at the one source's value with its colour at the other's,
    /// and the stops' Emission the same way. The two values differ at every point here. Until
    /// 2027-01-01 this test (`everyGradientSourceMatchesTheStrip`) gave the shader one value
    /// for both, so the mix of a colour with itself passed whatever the crossfade did, and the
    /// emission was worked out and dropped.
    @Test(arguments: [0.25, 0.4, 0.75])
    func aSourceCrossfadeMixesTheTwoColoursAndTheirEmission(amount: Double) throws {
        var material = Material()
        material.gradientSource = .cavity
        material.gradientSourceMorph = Material.GradientSourceMorph(source: .orbit, amount: amount)
        for (stop, emission) in [0.0, 1.5, 0.0, 0.5, 2.0].enumerated() { material.gradientEmissions[stop] = emission }
        var uniforms = MaterialUniforms(material)
        uniforms.gradientRepeat = 1
        uniforms.gradientOffset = 0
        #expect(uniforms.gradientSourceMix == Float(amount) && uniforms.hasEmission != 0)

        let count = Self.points.count
        let drivers = (0..<count).map { SIMD2(Self.points[$0], Self.points[($0 * 7 + 13) % count]) }
        let gpu = try TestGPU()
        let written: [SIMD4<Float>] = try gpu.run(try gpu.kernel("gradientBlendCheck"), [.value(uniforms), .list(drivers)],
                                                  width: count, outputCount: 2 * count)

        let ramp = GradientRamp(material)
        func colour(_ u: Float) -> SIMD3<Double> { simd_clamp(ramp.colour(at: Double(u)), .zero, .one) }
        // A stop's light is its own colour times its Emission, and between two stops the two
        // lights mix as the colours do (`gradientSample()`).
        func emission(_ u: Float) -> SIMD3<Double> {
            let segment = ramp.segment(at: Double(u))
            func light(_ stop: Int) -> SIMD3<Double> {
                simd_clamp(ramp.colour(at: material.gradientPositions[stop]), .zero, .one) * material.gradientEmissions[stop]
            }
            return simd_mix(light(segment.i), light(segment.j), SIMD3(repeating: segment.eased))
        }
        var farColours = 0, farEmissions = 0, lit = 0
        for (index, pair) in drivers.enumerated() {
            let mix = SIMD3(repeating: amount)
            let expectedColour = simd_mix(colour(pair.x), colour(pair.y), mix)
            let expectedEmission = simd_mix(emission(pair.x), emission(pair.y), mix)
            let gpuColour = written[2 * index], gpuEmission = written[2 * index + 1]
            if simd_distance(SIMD3<Float>(expectedColour), SIMD3(gpuColour.x, gpuColour.y, gpuColour.z)) > 1e-4 { farColours += 1 }
            if simd_distance(SIMD3<Float>(expectedEmission), SIMD3(gpuEmission.x, gpuEmission.y, gpuEmission.z)) > 1e-3 { farEmissions += 1 }
            if simd_length(expectedEmission) > 0.1 { lit += 1 }
        }
        #expect(lit > count / 2, "the ramp gives off light at most points")
        #expect(farColours == 0, "\(farColours) of \(count) colours differ")
        #expect(farEmissions == 0, "\(farEmissions) of \(count) emissions differ")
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
