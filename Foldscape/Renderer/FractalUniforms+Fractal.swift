import Foundation
import simd

extension FractalUniforms {
    /// The GPU's float copy of the fractal settings, rotations turned into matrices.
    /// Plane count is a function constant chosen with the pipeline (iteration count is stored in
    /// `iterations`). Unused plane slots stay zero; all `MaxIterations` pre-rotations are filled,
    /// so any iteration count finds its matrices. `placement` stands the shape in the world
    /// (step 23c); the default leaves it where the formula puts it.
    nonisolated init(_ fractal: Fractal, placement: Placement = Placement()) {
        self.init()
        withUnsafeMutableBytes(of: &planes) { slots in
            let packed = slots.bindMemory(to: simd_float4.self)
            for (index, plane) in fractal.planes.prefix(packed.count).enumerated() {
                packed[index] = simd_float4(simd_float3(plane.normal), Float(plane.offset))
            }
        }
        withUnsafeMutableBytes(of: &preRotations) { slots in
            let matrices = slots.bindMemory(to: simd_float3x3.self)
            let angles = fractal.preTransform.rotation
            for i in 0..<matrices.count {
                // i × 0 adds exactly nothing, so without a step every matrix is the
                // pre-transform's, bit for bit as before step 11b.
                let m = Rotation.matrix(degrees: angles + Double(i) * fractal.rotationStep)
                matrices[i] = simd_float3x3(m)
            }
        }
        preShift = simd_float3(fractal.preTransform.translation)
        postTransform = FractalTransformUniforms(fractal.postTransform)
        shiftBetweenFolds = simd_float3(fractal.shiftBetweenFolds)
        centre = simd_float3(fractal.centre)
        scale = Float(fractal.scale)
        foldPasses = UInt32(fractal.foldPasses.clamped(to: Fractal.foldPassRange))
        foldsTwice = fractal.foldsTwice ? 1 : 0
        shape = BaseShapeUniforms(fractal.shape)
        // No morph leaves the second shape zero and the amount 0, so the shader never reads it.
        if let morph = fractal.shapeMorph {
            morphShape = BaseShapeUniforms(morph.shape)
            morphAmount = Float(morph.amount.clamped(to: 0...1))
        }
        self.placement = PlacementUniforms(placement)
        boxFold = fractal.boxFold ? 1 : 0
        boxFoldLimit = Float(fractal.boxFoldLimit)
        sphereFold = fractal.sphereFold ? 1 : 0
        sphereInnerRadius = Float(fractal.sphereInnerRadius)
        sphereOuterRadius = Float(fractal.sphereOuterRadius)
        foldSmoothness = Float(fractal.foldSmoothness)
        cutoutKind = CutoutKind(fractal.cutout.kind)
        cutoutPlane = simd_float4(simd_float3(fractal.cutout.normal), Float(fractal.cutout.offset))
        cutoutSphere = simd_float4(simd_float3(fractal.cutout.center), Float(fractal.cutout.radius))
        sliceRotation4D = simd_float4x4(fractal.slice4D.sliceRotationMatrix)
        foldAxis4D = simd_float4(simd_float3(Slice4D.foldAxis(for: fractal.centre)), Float(fractal.slice4D.centreW))
        let reducedAngle = fractal.slice4D.foldAngle.truncatingRemainder(dividingBy: 360)
        let cosFold: Float = reducedAngle == 0 ? 1 : Float(cos(reducedAngle * .pi / 180))
        let sinFold: Float = reducedAngle == 0 ? 0 : Float(sin(reducedAngle * .pi / 180))
        sliceParams4D = simd_float4(Float(fractal.slice4D.sliceW), cosFold, sinFold, fractal.slice4D.isEnabled ? 1 : 0)
        mengerFold = fractal.mengerFold ? 1 : 0
        mengerOffset = Float(fractal.mengerOffset)
        midFoldSplit = UInt32(fractal.midFoldSplit.clamped(to: 0...max(fractal.planes.count - 1, 0)))
        hasMidFoldRotation = fractal.rotateBetweenFolds == .zero ? 0 : 1
        midFoldRotation = simd_float3x3(Rotation.matrix(degrees: fractal.rotateBetweenFolds))
        let schedule = fractal.schedule
        scheduleEnabled = schedule.isEnabled ? 1 : 0
        scheduleStart = UInt32(schedule.startIteration.clamped(to: IterationSchedule.startIterationRange))
        let detailPlanes = schedule.fold.planes
        schedulePlaneCount = UInt32(min(detailPlanes.count, Int(MaxFoldPlanes)))
        scheduleFoldPasses = UInt32(schedule.fold.foldPasses.clamped(to: Fractal.foldPassRange))
        scheduleScale = Float(schedule.scale)
        scheduleMengerFold = schedule.mengerFold ? 1 : 0
        scheduleBoxFold = schedule.boxFold ? 1 : 0
        scheduleSphereFold = schedule.sphereFold ? 1 : 0
        scheduleCentre = simd_float3(schedule.centre)
        withUnsafeMutableBytes(of: &schedulePlanes) { slots in
            let packed = slots.bindMemory(to: simd_float4.self)
            for (index, plane) in detailPlanes.prefix(packed.count).enumerated() {
                packed[index] = simd_float4(simd_float3(plane.normal), Float(plane.offset))
            }
        }
        let warp = fractal.warp
        warpInversionEnabled = warp.inversionEnabled ? 1 : 0
        warpAxis = warp.warpAxis.index
        warpRepeatMode = SpaceWarpRepeatMode(warp.repeatMode)
        warpRepeatAxes = warp.repeatAxisMask
        warpInversionSphere = simd_float4(simd_float3(warp.inversionCenter), Float(warp.inversionRadius))
        warpParams = simd_float4(Float(warp.twist * .pi / 180), Float(warp.bend * .pi / 180),
                                 Float(warp.maxMarchDistance), 0)
        warpRepeatSpacing = simd_float3(warp.repeatSpacing)
        unwarpedBoundingRadius = Float(fractal.unwarpedEstimatedBoundingRadius)
        boundingRadius = Float(fractal.estimatedBoundingRadius)
        isUnbounded = fractal.isUnbounded ? 1 : 0
        iterations = UInt32(fractal.iterations.clamped(to: 0...Int(MaxIterations)))
    }
}

extension SpaceWarpRepeatMode {
    nonisolated init(_ mode: SpaceWarp.RepeatMode) {
        switch mode {
        case .off: self = .off
        case .mirror: self = .mirror
        case .tile: self = .tile
        }
    }
}

extension CutoutKind {
    nonisolated init(_ kind: Cutout.Kind) {
        switch kind {
        case .off: self = .off
        case .slice: self = .slice
        case .sphere: self = .sphere
        }
    }
}

extension FractalTransformUniforms {
    nonisolated init(_ transform: FractalTransform) {
        self.init(rotation: simd_float3x3(Rotation.matrix(degrees: transform.rotation)),
                  translation: simd_float3(transform.translation))
    }
}

extension simd_float3x3 {
    /// A Double matrix rounded to float, column by column.
    nonisolated init(_ m: simd_double3x3) {
        self.init(columns: (simd_float3(m.columns.0), simd_float3(m.columns.1), simd_float3(m.columns.2)))
    }
}

extension simd_float4x4 {
    /// A Double 4×4 matrix rounded to float, column by column.
    nonisolated init(_ m: simd_double4x4) {
        self.init(columns: (simd_float4(m.columns.0), simd_float4(m.columns.1),
                            simd_float4(m.columns.2), simd_float4(m.columns.3)))
    }
}

nonisolated extension Fractal {
    /// Whether any megastructure option is in use: a base shape other than the plain box, a
    /// shape morph, a rotation step or the second fold. The renderer then picks pipelines compiled with them
    /// (a function constant: left in for every shape, they made the default scene 25% slower).
    var usesExtendedStack: Bool {
        foldsTwice || rotationStep != .zero
            || shape.kind != .box || shape.rounding != 0 || shape.cutRadius != 0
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
