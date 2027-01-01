import Metal
import Testing
@testable import Foldscape

/// Every function constant leaves out shader code a shape doesn't need, on the word of a hand-kept
/// condition (`Fractal.usesSchedule`, `usesSpaceWarp`, …). A setting that condition forgets does
/// nothing: the renderer picks a kernel that never reads it. So for every setting, changed alone,
/// the kernel the renderer picks must give the same distances as the same kernel with any one more
/// option compiled in. `ExtendedStackTests` asks this of `extendedStack` from the plain shape; here
/// it is every option, also from shapes with one option already on, because some settings are only
/// read behind two (the Mid-fold rotation needs Fold twice and the schedule's kernel).
@Suite(.tags(.gpu))
nonisolated struct PipelineKeyTests {
    nonisolated(unsafe) static let options: [(name: String, path: WritableKeyPath<PipelineKey, Bool>)] = [
        ("foldsRepeat", \.foldsRepeat), ("extendedStack", \.extendedStack), ("boxAndSphereFolds", \.boxAndSphereFolds),
        ("smoothFolds", \.smoothFolds), ("cutout", \.cutout), ("slice4D", \.slice4D), ("mengerFold", \.mengerFold),
        ("schedule", \.schedule), ("spaceWarp", \.spaceWarp),
    ]

    /// Options this suite doesn't force on. The 4D slice: its kernel runs the 4D loop whatever
    /// the shape says (step 67c-4b: reading the model's switch as well kept the 3D loop in every
    /// 4D kernel, which made the two timed 1.7 and 2.3 times slower to compile), so forced on for a
    /// shape whose slice is off it measures another shape. Nothing is lost by it: a 4D setting
    /// does nothing while the slice is off, so `Fractal.usesSlice4D` has no setting to forget.
    static let notForced: Set<String> = ["slice4D"]

    @Test func everyOptionIsListed() {
        let bools = Mirror(reflecting: PipelineKey(planeCount: 3)).children.filter { $0.value is Bool }.compactMap(\.label)
        #expect(bools.sorted() == Self.options.map(\.name).sorted(), "add the new option to `options`")
    }

    /// Where the changed settings' values come from; the morph is one `changed` doesn't have.
    static let source: Fractal = {
        var fractal = EverySettingTests.changed.fractal
        fractal.shapeMorph = SettingReachesGPUTests.source.fractal.shapeMorph
        return fractal
    }()

    /// The shapes to start from: the plain one, and it with one option on.
    static let bases: [(name: String, fractal: Fractal)] = {
        func plain(with change: (inout Fractal) -> Void) -> Fractal {
            var fractal = Fractal.reference
            change(&fractal)
            return fractal
        }
        return [
            ("plain", plain { _ in }),
            ("Repeat folds", plain { $0.foldPasses = 3 }),
            ("Fold twice", plain { $0.foldsTwice = true; $0.shiftBetweenFolds = [0.3, -0.2, 0.1] }),
            // The detail iterations' own fold switches off, so that turning each on is a change.
            ("hybrid schedule", plain {
                $0.schedule = source.schedule
                $0.schedule.mengerFold = false
                $0.schedule.boxFold = false
                $0.schedule.sphereFold = false
            }),
            ("Menger fold", plain { $0.mengerFold = true }),
            ("box and sphere folds", plain { $0.boxFold = true; $0.sphereFold = true }),
            ("smooth folds", plain { $0.foldSmoothness = 0.1 }),
            ("cutout", plain { $0.cutout = source.cutout }),
            ("4D Slice", plain { $0.slice4D = source.slice4D }),
            ("Space Warp", plain { $0.warp = source.warp }),
            ("shape morph", plain { $0.shapeMorph = source.shapeMorph }),
        ]
    }()

    /// Takes seconds: about a thousand shapes, and some hundred compiled kernels.
    @Test func thePickedKernelAgreesWithEveryOptionForcedOn() async throws {
        let gpu = try TestGPU()
        let paths = try EverySettingTests.settings(of: Self.source).keys.sorted()
        // Every shape first, with the kernels it is measured on, so that the kernels can all be
        // compiled before the first is run.
        var cases: [(base: String, path: String, fractal: Fractal, forced: [(name: String, path: WritableKeyPath<PipelineKey, Bool>)], keys: [PipelineKey])] = []
        for base in Self.bases {
            // The base itself, then each setting changed alone.
            var shapes = [("nothing changed", base.fractal)]
            for path in paths {
                let changed = try #require(try SettingReachesGPUTests.replacingSetting(at: path, in: base.fractal, from: Self.source),
                                           "\(path): `Fractal.reference` needs a list as long as `changed`'s")
                if changed != base.fractal { shapes.append((path, changed)) }
            }
            for (path, fractal) in shapes {
                let picked = PipelineKey(for: fractal)
                let forced = Self.options.filter { !picked[keyPath: $0.path] && !Self.notForced.contains($0.name) }
                let keys = [picked] + forced.map { option in
                    var key = picked
                    key[keyPath: option.path] = true
                    return key
                }
                cases.append((base.name, path, fractal, forced, keys))
            }
        }
        let kernels = try await gpu.kernels("extendedStackCheck", for: Set(cases.flatMap(\.keys)))
        var differing: [String] = [], checked = 0
        for (base, path, fractal, forced, keys) in cases {
            let results = try Self.estimates(for: fractal, kernels: try keys.map { try #require(kernels[$0]) }, gpu)
            checked += forced.count
            for (option, values) in zip(forced, results.dropFirst()) {
                // As in `ExtendedStackTests`: a forgotten setting changes many distances by far
                // more than the kernels' rounding. Not finite counts as differing.
                let mismatches = zip(results[0], values).count { $0 != $1 && !(abs($0 - $1) <= 1e-4 * max(1, abs($1))) }
                if mismatches > 0 {
                    differing.append("\(base), \(path): \(option.name) (\(mismatches) of \(values.count) points)")
                }
            }
        }
        #expect(checked > 0)
        #expect(differing.isEmpty, """
            Starting from the named shape and changing the named setting, the kernel the renderer picks gives \
            different distances than with the named option compiled in: that option's condition \
            (`Fractal.uses…`, `FractalUniforms+Fractal.swift`) misses the setting: \(differing.prefix(20)) \
            (\(differing.count) in all)
            """)
    }

    /// The distance estimate at `ExtendedStackTests.points` from each kernel, in one GPU job.
    static func estimates(for fractal: Fractal, kernels: [MTLComputePipelineState],
                          _ gpu: TestGPU) throws -> [[Float]] {
        let points = ExtendedStackTests.points.prefix(1024), count = points.count
        let length = count * MemoryLayout<Float>.stride
        let input = try #require(gpu.device.makeBuffer(bytes: Array(points), length: count * MemoryLayout<SIMD4<Float>>.stride,
                                                       options: .storageModeShared))
        let outputs = try kernels.map { _ in try #require(gpu.device.makeBuffer(length: length, options: .storageModeShared)) }
        let commandBuffer = try #require(gpu.queue.makeCommandBuffer())
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
        var uniforms = FractalUniforms(fractal)
        encoder.setBytes(&uniforms, length: MemoryLayout<FractalUniforms>.stride, index: 0)
        encoder.setBuffer(input, offset: 0, index: 1)
        for (kernel, output) in zip(kernels, outputs) {
            encoder.setComputePipelineState(kernel)
            encoder.setBuffer(output, offset: 0, index: 2)
            encoder.dispatchThreads(MTLSize(width: count, height: 1, depth: 1),
                                    threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
        }
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        try #require(commandBuffer.status == .completed)
        return outputs.map { output in
            Array(UnsafeBufferPointer(start: output.contents().bindMemory(to: Float.self, capacity: count), count: count))
        }
    }
}
