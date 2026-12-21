import Foundation

// The Shape tab's sections each reset their own part of the fractal (step 34d). Each section
// lists its settings here, so a new setting left out of all of them is reset by none:
// `EverySettingTests` catches that, and a setting listed twice. Placement is a part of its own.

nonisolated extension Fractal {
    /// The Shape tab's sections that reset a part of the fractal.
    enum Section: CaseIterable {
        case fractal, baseShape, cutout, slice4D, foldPlanes, schedule, spaceWarp, boxAndSphereFolds, preTransform, postTransform
    }

    /// This fractal with one section's settings at their defaults and the rest kept.
    func withDefaults(_ section: Section) -> Fractal {
        var fractal = self
        fractal.take(section, from: Fractal())
        return fractal
    }

    private mutating func take(_ section: Section, from other: Fractal) {
        switch section {
        case .fractal:
            iterations = other.iterations
            scale = other.scale
            centre = other.centre
            foldSmoothness = other.foldSmoothness
        case .baseShape:
            shape = other.shape
            shapeMorph = other.shapeMorph
        case .cutout:
            cutout = other.cutout
        case .slice4D:
            slice4D = other.slice4D
        case .foldPlanes:
            planes = other.planes
            foldPasses = other.foldPasses
            foldsTwice = other.foldsTwice
            shiftBetweenFolds = other.shiftBetweenFolds
            rotateBetweenFolds = other.rotateBetweenFolds
            midFoldSplit = other.midFoldSplit
            mengerFold = other.mengerFold
            mengerOffset = other.mengerOffset
        case .schedule:
            schedule = other.schedule
        case .spaceWarp:
            warp = other.warp
        case .boxAndSphereFolds:
            boxFold = other.boxFold
            boxFoldLimit = other.boxFoldLimit
            sphereFold = other.sphereFold
            sphereInnerRadius = other.sphereInnerRadius
            sphereOuterRadius = other.sphereOuterRadius
        case .preTransform:
            preTransform = other.preTransform
            rotationStep = other.rotationStep
        case .postTransform:
            postTransform = other.postTransform
        }
    }
}
