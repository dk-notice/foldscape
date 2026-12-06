import Metal

/// Which compiled version of a fractal kernel draws a shape: the settings that are Metal
/// function constants (`docs/how-it-works.md`). The renderer keeps one pipeline per key, and
/// the GPU test kernels that include `DistanceEstimate.h` compile theirs from the same key, so
/// a test checks the version the window would draw.
nonisolated struct PipelineKey: Hashable {
    var iterations: Int
    var planeCount: Int
    /// Fold passes above 1 (a third function constant, step 11a).
    var foldsRepeat = false
    /// The megastructure options: a base shape other than the plain box, a rotation step,
    /// the second fold or a shape morph; or the box or sphere fold (`Fractal.usesExtendedStack`,
    /// a fourth function constant, step 11b).
    var extendedStack = false

    init(iterations: Int, planeCount: Int, foldsRepeat: Bool = false, extendedStack: Bool = false) {
        self.iterations = iterations
        self.planeCount = planeCount
        self.foldsRepeat = foldsRepeat
        self.extendedStack = extendedStack
    }

    /// The version that draws `fractal`. Never more than the uniforms hold, whatever the model
    /// says: past MaxIterations the shader would read the bytes after `preRotations` as rotations.
    init(for fractal: Fractal) {
        self.init(iterations: fractal.iterations.clamped(to: 0...Int(MaxIterations)),
                  planeCount: min(fractal.planes.count, Int(MaxFoldPlanes)),
                  foldsRepeat: fractal.foldPasses > 1,
                  extendedStack: fractal.usesExtendedStack)
    }

    /// Every iteration count for the same planes and options: built together in the
    /// background, so dragging the iterations slider doesn't stall.
    var siblings: [PipelineKey] {
        Fractal.iterationRange.map {
            PipelineKey(iterations: $0, planeCount: planeCount, foldsRepeat: foldsRepeat, extendedStack: extendedStack)
        }
    }

    /// The function constants' values, to compile a kernel with.
    var constantValues: MTLFunctionConstantValues {
        let constants = MTLFunctionConstantValues()
        var iterations = UInt32(iterations)
        var planeCount = UInt32(planeCount)
        var foldsRepeat = foldsRepeat
        var extendedStack = extendedStack
        constants.setConstantValue(&iterations, type: .uint, index: Int(FunctionConstantIterations.rawValue))
        constants.setConstantValue(&planeCount, type: .uint, index: Int(FunctionConstantFoldPlaneCount.rawValue))
        constants.setConstantValue(&foldsRepeat, type: .bool, index: Int(FunctionConstantFoldsRepeat.rawValue))
        constants.setConstantValue(&extendedStack, type: .bool, index: Int(FunctionConstantExtendedStack.rawValue))
        return constants
    }
}
