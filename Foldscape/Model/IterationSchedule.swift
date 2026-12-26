import Foundation
import simd

/// Optional per-iteration fold & scale schedule (hybrid KIFS, step 59): early macro iterations
/// (`0 ..< startIteration`) run the fractal's primary fold/scale recipe to set the silhouette, and
/// deeper iterations (`startIteration ..< iterations`) switch to a second recipe for fine surface
/// filigree. `DistanceEstimate.h` tracks the running product of per-iteration scales so the
/// distance estimate stays safe across mixed scales.
///
/// Off by default so existing scenes stay bit-identical and compile without schedule code.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct IterationSchedule: Codable, Equatable {
    /// Fold-plane recipe used during detail iterations (`i >= startIteration`).
    enum Fold: String, Codable, Equatable, CaseIterable, Sendable {
        /// Keeps the main fractal's mirror planes (and its mid-fold transform, if any).
        case same
        case tetrahedral
        case octahedral
        case icosahedral
        /// Three axis mirrors (`abs(x), abs(y), abs(z)`) for clean cubic ribbing and struts.
        case cubic

        var name: String {
            switch self {
            case .same: "Use Main"
            case .tetrahedral: "Tetrahedral"
            case .octahedral: "Octahedral"
            case .icosahedral: "Icosahedral"
            case .cubic: "Cubic"
            }
        }

        /// Mirror planes for this detail fold, or empty for `.same` (shader uses main planes).
        var planes: [FoldPlane] {
            switch self {
            case .same: []
            case .tetrahedral: Symmetry.tetrahedral.planes
            case .octahedral: Symmetry.octahedral.planes
            case .icosahedral: Symmetry.icosahedral.planes
            case .cubic:
                [FoldPlane(normal: [1, 0, 0]), FoldPlane(normal: [0, 1, 0]), FoldPlane(normal: [0, 0, 1])]
            }
        }

        /// Fold passes needed to sort points into this detail fold's wedge.
        var foldPasses: Int {
            self == .icosahedral ? Symmetry.icosahedral.foldPasses : 1
        }
    }

    /// Turns the two-stage hybrid schedule on. Off leaves every iteration on the main recipe.
    var isEnabled = false
    /// First iteration index (`0`-based) that switches from the main macro recipe to the detail
    /// recipe. Iterations `0 ..< startIteration` use main; `startIteration ..< iterations` use detail.
    var startIteration = 3
    /// Mirror-plane symmetry for detail iterations.
    var fold: Fold = .same
    /// Scale factor applied during detail iterations (tracked in the running `stretch` product).
    var scale: Double = 2.5
    /// Scaling center used during detail iterations. Defaults to `(1, 1, 1)` (the cube/tetrahedron
    /// vertex corner) so switching to Octahedral/Menger or Tetrahedral detail stays solid at once.
    var centre = SIMD3<Double>(1, 1, 1)
    /// Whether detail iterations apply the conditional-Z Menger fold (using `Fractal.mengerOffset`).
    var mengerFold = false
    /// Whether detail iterations apply the box fold (using `Fractal.boxFoldLimit`).
    var boxFold = false
    /// Whether detail iterations apply the sphere fold (using `Fractal.sphereInnerRadius`/`sphereOuterRadius`).
    var sphereFold = false

    /// At least 1 macro iteration before switching, up to 19 (max iterations is 20).
    static let startIterationRange: ClosedRange<Int> = 1...19

    /// How many of `iterations` run the main recipe and how many the detail one: the first
    /// `startIteration` are main, as far as there are that many, and the rest detail.
    func split(of iterations: Int) -> (main: Int, detail: Int) {
        let main = min(startIteration.clamped(to: Self.startIterationRange), max(iterations, 0))
        return (main, max(iterations, 0) - main)
    }
}

// MARK: Loading

nonisolated extension IterationSchedule {
    /// Missing fields keep their defaults, so older files open cleanly with the schedule off.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = IterationSchedule()
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? d.isEnabled
        startIteration = try c.decodeIfPresent(Int.self, forKey: .startIteration) ?? d.startIteration
        fold = (try? c.decodeIfPresent(Fold.self, forKey: .fold)) ?? d.fold
        scale = try c.decodeIfPresent(Double.self, forKey: .scale) ?? d.scale
        centre = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .centre) ?? d.centre
        mengerFold = try c.decodeIfPresent(Bool.self, forKey: .mengerFold) ?? d.mengerFold
        boxFold = try c.decodeIfPresent(Bool.self, forKey: .boxFold) ?? d.boxFold
        sphereFold = try c.decodeIfPresent(Bool.self, forKey: .sphereFold) ?? d.sphereFold
    }

    func clamped() -> IterationSchedule {
        var copy = self
        copy.startIteration = startIteration.clamped(to: Self.startIterationRange)
        copy.scale = scale.isFinite ? scale.clamped(to: Fractal.scaleRange) : 2.5
        copy.centre = centre.clampedComponents(to: Fractal.centreRange)
        return copy
    }
}
