import Foundation
import simd

// The Fractal and Transform tabs' sections each reset their own part of the fractal (step 34d). Each section
// lists its settings here, so a new setting left out of all of them is reset by none:
// `EverySettingTests` catches that, and a setting listed twice. Placement is a part of its own.
// One setting's reset depends on another section's: the centre's on the planes (`defaultCentre`).
// A section resets what it shows (step 69b-1). Four numbers show in two sections, the Menger
// split, the box fold's limit and the sphere fold's two radii, which Detail Iterations shares with
// Folds: they are Folds' to reset, where the folds themselves are.

nonisolated extension Fractal {
    /// The Fractal and Transform tabs' sections that reset a part of the fractal.
    enum Section: CaseIterable {
        case fractal, baseShape, cutout, slice4D, folds, foldTransforms, schedule, spaceWarp
    }

    /// This fractal with one section's settings at their defaults and the rest kept.
    func withDefaults(_ section: Section) -> Fractal {
        var fractal = self
        fractal.take(section, from: Fractal())
        return fractal
    }

    /// The centre a Reset puts back: the Vertex form of the symmetry the planes have, at the
    /// default centre's distance from the origin (√3). Before step 68b it was always the default
    /// scene's, the dodecahedron's, which on a cube's planes gave a lopsided shape. The default
    /// scene's own symmetry takes the default centre itself, not one worked out again, so a
    /// reset default scene stays equal to it bit for bit. Planes edited by hand have no form,
    /// so no centre is theirs by default: the centre is left where it is (owner, 2026-12-25).
    var defaultCentre: SIMD3<Double> {
        guard let symmetry = Symmetry.matching(self) else { return centre }
        let standard = Fractal()
        if symmetry == Symmetry.matching(standard) { return standard.centre }
        return symmetry.centreDirection(.vertex) * simd_length(standard.centre)
    }

    /// How far a centre may be from its default and still count as there: the same distance
    /// the inspector's "modified" dot ignores.
    static let centreNoise = 1e-6

    /// One axis of the centre back to `defaultCentre`, as an Option-click on its tile asks.
    /// Worked out here, from the planes this fractal has, not handed in: the tile's own copy
    /// of the default is as old as its last drawing (a clip animating the mirrors, a plane's
    /// number still being typed). An axis within `centreNoise` of its default stays.
    mutating func resetCentre(_ axis: WritableKeyPath<SIMD3<Double>, Double>) {
        let target = defaultCentre[keyPath: axis]
        if abs(centre[keyPath: axis] - target) > Self.centreNoise { centre[keyPath: axis] = target }
    }

    private mutating func take(_ section: Section, from other: Fractal) {
        switch section {
        case .fractal:
            iterations = other.iterations
            scale = other.scale
            // A centre already at its default to within what the row's "modified" dot shows
            // (`SliderTravel.isModified`'s 1e-6) stays as it is: a preset whose centre differs
            // in its last digit (Fractal Dodecahedron's, worked out before `Symmetry.phi` was)
            // would otherwise get an undo step that changes nothing anyone can see.
            let target = defaultCentre
            if simd_reduce_max(simd_abs(centre - target)) > Self.centreNoise { centre = target }
            foldSmoothness = other.foldSmoothness
        case .baseShape:
            shape = other.shape
            shapeMorph = other.shapeMorph
        case .cutout:
            cutout = other.cutout
        case .slice4D:
            slice4D = other.slice4D
        case .folds:
            planes = other.planes
            // Split After counts planes, so it can't stay past the last of the planes put back.
            midFoldSplit = midFoldSplit.clamped(to: 0...max(planes.count - 1, 0))
            foldPasses = other.foldPasses
            mengerFold = other.mengerFold
            mengerOffset = other.mengerOffset
            boxFold = other.boxFold
            boxFoldLimit = other.boxFoldLimit
            sphereFold = other.sphereFold
            sphereInnerRadius = other.sphereInnerRadius
            sphereOuterRadius = other.sphereOuterRadius
        case .foldTransforms:
            preTransform = other.preTransform
            rotationStep = other.rotationStep
            foldsTwice = other.foldsTwice
            shiftBetweenFolds = other.shiftBetweenFolds
            rotateBetweenFolds = other.rotateBetweenFolds
            midFoldSplit = other.midFoldSplit
            postTransform = other.postTransform
        case .schedule:
            schedule = other.schedule
        case .spaceWarp:
            warp = other.warp
        }
    }
}
