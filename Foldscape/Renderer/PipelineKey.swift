import Metal

/// Which compiled version of a fractal kernel draws a shape: the settings that are Metal
/// function constants (`docs/how-it-works.md`). The renderer keeps one pipeline per key, and
/// the GPU test kernels that include `DistanceEstimate.h` compile theirs from the same key, so
/// a test checks the version the window would draw. `Codable` for the test runs' kernel list
/// (`KernelList`), nothing saved by the app.
nonisolated struct PipelineKey: Hashable, Codable {
    var planeCount: Int
    /// Fold passes above 1 (a function constant, step 11a).
    var foldsRepeat = false
    /// The megastructure options: a base shape other than the plain box, a rotation step,
    /// the second fold or a shape morph (`Fractal.usesExtendedStack`, step 11b).
    var extendedStack = false
    /// The box or sphere fold (`Fractal.usesBoxAndSphereFolds`, step 47a).
    var boxAndSphereFolds = false
    /// Smooth mirror creases (`Fractal.usesSmoothFolds`, step 53).
    var smoothFolds = false
    /// Post-iteration Slice or Sphere cutout (`Fractal.usesCutout`, step 54).
    var cutout = false
    /// 4D KIFS extension and 3D slice (`Fractal.usesSlice4D`, step 55).
    var slice4D = false
    /// Conditional-Z Menger fold (`Fractal.usesMengerFold`, step 59).
    var mengerFold = false
    /// Per-iteration hybrid fold & scale schedule (`Fractal.usesSchedule`, step 59).
    var schedule = false
    /// Pre-iteration space warps or infinite spatial repetition (`Fractal.usesSpaceWarp`, step 60).
    var spaceWarp = false

    /// True when any optional function constant is active beyond the 6 plain plane-count kernels
    /// warmed at launch.
    var hasOptions: Bool {
        foldsRepeat || extendedStack || boxAndSphereFolds || smoothFolds || cutout || slice4D
            || mengerFold || schedule || spaceWarp
    }

    /// The function constants' values, to compile a kernel with.
    var constantValues: MTLFunctionConstantValues {
        let constants = MTLFunctionConstantValues()
        var planeCount = UInt32(planeCount)
        constants.setConstantValue(&planeCount, type: .uint, index: Int(FunctionConstantFoldPlaneCount.rawValue))
        let options: [(Bool, FunctionConstant)] = [
            (foldsRepeat, FunctionConstantFoldsRepeat), (extendedStack, FunctionConstantExtendedStack),
            (boxAndSphereFolds, FunctionConstantBoxAndSphereFolds), (smoothFolds, FunctionConstantSmoothFolds),
            (cutout, FunctionConstantCutout), (slice4D, FunctionConstantSlice4D),
            (mengerFold, FunctionConstantMengerFold), (schedule, FunctionConstantSchedule),
            (spaceWarp, FunctionConstantSpaceWarp),
        ]
        for (isOn, constant) in options {
            var isOn = isOn
            constants.setConstantValue(&isOn, type: .bool, index: Int(constant.rawValue))
        }
        return constants
    }
}

nonisolated extension PipelineKey {
    /// The version that draws `fractal`. Iteration count is passed as a uniform (`FractalUniforms.iterations`),
    /// so dragging the Iterations slider or animating iterations never switches pipelines.
    init(for fractal: Fractal) {
        self.init(planeCount: min(fractal.planes.count, Int(MaxFoldPlanes)),
                  foldsRepeat: fractal.foldPasses > 1,
                  extendedStack: fractal.usesExtendedStack,
                  boxAndSphereFolds: fractal.usesBoxAndSphereFolds,
                  smoothFolds: fractal.usesSmoothFolds,
                  cutout: fractal.usesCutout,
                  slice4D: fractal.usesSlice4D,
                  mengerFold: fractal.usesMengerFold,
                  schedule: fractal.usesSchedule,
                  spaceWarp: fractal.usesSpaceWarp)
    }
}

// What decides the key: the shape's options that are function constants.
nonisolated extension Fractal {
    /// Whether any megastructure option is in use: a base shape other than the plain box, a
    /// shape morph, a rotation step or the second fold. The renderer then picks pipelines compiled with them
    /// (a function constant: left in for every shape, they made the default scene 25% slower).
    var usesExtendedStack: Bool {
        foldsTwice || rotationStep != .zero
            || shape.kind != .box || shape.rounding != 0
            || shapeMorph != nil
    }

    /// Whether the box or sphere fold is on (step 47a), in either main or detail schedule
    /// iterations: pipelines compiled with them (a function constant of its own: under the
    /// megastructure's, they made the Megastructure 28% slower).
    var usesBoxAndSphereFolds: Bool {
        boxFold || sphereFold || (schedule.isEnabled && (schedule.boxFold || schedule.sphereFold))
    }

    /// Whether smooth folding is on (step 53): pipelines compiled with the smooth fillet so
    /// sharp scenes (`foldSmoothness == 0`) compile to the exact untouched fold loop.
    var usesSmoothFolds: Bool { foldSmoothness > 0 }

    /// Whether a post-iteration cutout is on (step 54): pipelines compiled with `applyCutout()`
    /// so uncut scenes don't keep `p` live across `iterate()` (5.6–7.5% faster on Megastructure).
    var usesCutout: Bool { cutout.kind != .off }

    /// Whether 4D KIFS iteration and slicing are on (step 55): pipelines compiled with `iterate4D()`
    /// so 3D scenes don't pay the 5.2–5.6% Megastructure register-pressure cost and stay bit-identical.
    var usesSlice4D: Bool { slice4D.isEnabled }

    /// Whether the conditional-Z Menger fold is on (step 59), in either main or detail iterations.
    var usesMengerFold: Bool { mengerFold || (schedule.isEnabled && schedule.mengerFold) }

    /// Whether the per-iteration hybrid fold & scale schedule or interleaved mid-fold transform
    /// (split plane list or rotation between folds) is active (step 59).
    var usesSchedule: Bool {
        schedule.isEnabled || (foldsTwice && (midFoldSplit > 0 || rotateBetweenFolds != .zero))
    }

    /// Whether any pre-iteration space warp or infinite spatial repetition is active (step 60).
    var usesSpaceWarp: Bool { warp.isActive }
}
