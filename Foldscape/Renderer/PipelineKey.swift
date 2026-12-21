import Metal

/// Which compiled version of a fractal kernel draws a shape: the settings that are Metal
/// function constants (`docs/how-it-works.md`). The renderer keeps one pipeline per key, and
/// the GPU test kernels that include `DistanceEstimate.h` compile theirs from the same key, so
/// a test checks the version the window would draw.
nonisolated struct PipelineKey: Hashable {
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

    init(planeCount: Int, foldsRepeat: Bool = false, extendedStack: Bool = false,
         boxAndSphereFolds: Bool = false, smoothFolds: Bool = false, cutout: Bool = false,
         slice4D: Bool = false, mengerFold: Bool = false, schedule: Bool = false,
         spaceWarp: Bool = false) {
        self.planeCount = planeCount
        self.foldsRepeat = foldsRepeat
        self.extendedStack = extendedStack
        self.boxAndSphereFolds = boxAndSphereFolds
        self.smoothFolds = smoothFolds
        self.cutout = cutout
        self.slice4D = slice4D
        self.mengerFold = mengerFold
        self.schedule = schedule
        self.spaceWarp = spaceWarp
    }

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
        var foldsRepeat = foldsRepeat
        var extendedStack = extendedStack
        var boxAndSphereFolds = boxAndSphereFolds
        var smoothFolds = smoothFolds
        var cutout = cutout
        var slice4D = slice4D
        var mengerFold = mengerFold
        var schedule = schedule
        var spaceWarp = spaceWarp
        constants.setConstantValue(&planeCount, type: .uint, index: Int(FunctionConstantFoldPlaneCount.rawValue))
        constants.setConstantValue(&foldsRepeat, type: .bool, index: Int(FunctionConstantFoldsRepeat.rawValue))
        constants.setConstantValue(&extendedStack, type: .bool, index: Int(FunctionConstantExtendedStack.rawValue))
        constants.setConstantValue(&boxAndSphereFolds, type: .bool, index: Int(FunctionConstantBoxAndSphereFolds.rawValue))
        constants.setConstantValue(&smoothFolds, type: .bool, index: Int(FunctionConstantSmoothFolds.rawValue))
        constants.setConstantValue(&cutout, type: .bool, index: Int(FunctionConstantCutout.rawValue))
        constants.setConstantValue(&slice4D, type: .bool, index: Int(FunctionConstantSlice4D.rawValue))
        constants.setConstantValue(&mengerFold, type: .bool, index: Int(FunctionConstantMengerFold.rawValue))
        constants.setConstantValue(&schedule, type: .bool, index: Int(FunctionConstantSchedule.rawValue))
        constants.setConstantValue(&spaceWarp, type: .bool, index: Int(FunctionConstantSpaceWarp.rawValue))
        return constants
    }
}
