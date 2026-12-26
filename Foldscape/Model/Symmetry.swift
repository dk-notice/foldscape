import simd

/// The three symmetries of the Platonic solids, as fold-plane lists (Jos Leys, "Un ballon de
/// foot fractal", after Wythoff; docs/math.md, "Symmetry"). Folding through a symmetry's
/// planes sorts every point into one wedge: a cone from the origin over a spherical triangle,
/// whose corners point at a vertex, an edge middle and a face middle of the solid. Where the
/// centre sits in that wedge decides which polyhedron the fractal is built on.
///
/// Not stored in the scene: picking one fills in `Fractal.planes`, `foldPasses` and the
/// centre's direction, and the inspector names the symmetry by matching the planes.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated enum Symmetry: CaseIterable {
    case tetrahedral, octahedral, icosahedral

    /// Where in the wedge the centre goes. Named after the first solid of each symmetry
    /// (tetrahedron, cube, dodecahedron): its vertex, the middle of an edge, the middle of a
    /// face, and a point a third of the way along an edge of a corner's solid (the face corner's
    /// for octahedral and icosahedral, the vertex corner's for tetrahedral), which gives the
    /// truncated solid (for icosahedral, the football).
    enum CentrePlace: CaseIterable {
        case vertex, edge, face, truncated

        var name: String {
            switch self {
            case .vertex: "Vertex"
            case .edge: "Edge"
            case .face: "Face"
            case .truncated: "Truncated"
            }
        }
    }

    var name: String {
        switch self {
        case .tetrahedral: "Tetrahedral"
        case .octahedral: "Octahedral"
        case .icosahedral: "Icosahedral"
        }
    }

    /// The golden ratio, φ = (1 + √5)/2: the icosahedron's vertices are (0, ±1, ±φ) and
    /// their cyclic shifts.
    static let phi = (1 + 5.0.squareRoot()) / 2

    /// The planes, in folding order. Octahedral is the reference shape's six (abs, then sort
    /// x ≥ y ≥ z). Tetrahedral folds through the three planes of the Sierpinski tetrahedron,
    /// then sorts: x ≥ y ≥ |z|. Icosahedral is the bare Wythoff triangle: the mirrors x = 0
    /// and y = 0, and a third at 36° to the first and 60° to the second; no list of 7 or fewer
    /// planes sorts every point in one pass, so it's repeated (`foldPasses`).
    var planes: [FoldPlane] {
        switch self {
        case .tetrahedral:
            let d = (0.5 as Double).squareRoot()
            return [[d, d, 0], [d, 0, d], [0, d, d], [d, -d, 0], [d, 0, -d], [0, d, -d]].map { FoldPlane(normal: $0) }
        case .octahedral:
            return FoldPlane.mengerStyle
        case .icosahedral:
            let phi = Self.phi
            return [[1, 0, 0], [0, 1, 0], [-phi / 2, -0.5, 1 / (2 * phi)]].map { FoldPlane(normal: $0) }
        }
    }

    /// Passes through the planes that sort every point into the wedge. Five through the
    /// icosahedral three: its longest chain of mirrorings is 15 (checked in `SymmetryTests`).
    var foldPasses: Int {
        self == .icosahedral ? 5 : 1
    }

    /// The inward normals of the wedge's three sides: a point is inside when it is on the
    /// front of all three. For tests and docs; the folding uses `planes`.
    var wedge: [SIMD3<Double>] {
        switch self {
        case .tetrahedral: [[1, -1, 0], [0, 1, -1], [0, 1, 1]].map(simd_normalize)
        case .octahedral: [[1, -1, 0], [0, 1, -1], [0, 0, 1]].map(simd_normalize)
        case .icosahedral: planes.map(\.normal)
        }
    }

    /// The direction (unit length) from the origin to `place`, inside the wedge.
    func centreDirection(_ place: CentrePlace) -> SIMD3<Double> {
        let phi = Self.phi
        let direction: SIMD3<Double> = switch (self, place) {
        case (.tetrahedral, .vertex): [1, 1, 1]
        case (.tetrahedral, .edge): [1, 0, 0]
        case (.tetrahedral, .face): [1, 1, -1]
        case (.tetrahedral, .truncated): [3, 1, 1]
        case (.octahedral, .vertex): [1, 1, 1]
        case (.octahedral, .edge): [1, 1, 0]
        case (.octahedral, .face): [1, 0, 0]
        case (.octahedral, .truncated): [2, 1, 0]
        case (.icosahedral, .vertex): [1, 0, phi * phi]
        case (.icosahedral, .edge): [0, 0, 1]
        case (.icosahedral, .face): [0, 1, phi]
        case (.icosahedral, .truncated): [0, 1, 3 * phi]
        }
        return simd_normalize(direction)
    }

    /// The polyhedron the centre at `place` gives at scale 1.5 (Leys's solid look), for the menu.
    func shapeName(_ place: CentrePlace) -> String {
        switch (self, place) {
        case (.tetrahedral, .vertex): "Tetrahedron"
        case (.tetrahedral, .edge): "Octahedron"
        case (.tetrahedral, .face): "Tetrahedron, turned"
        case (.tetrahedral, .truncated): "Truncated tetrahedron"
        case (.octahedral, .vertex): "Cube"
        case (.octahedral, .edge): "Cuboctahedron"
        case (.octahedral, .face): "Octahedron"
        case (.octahedral, .truncated): "Truncated octahedron"
        case (.icosahedral, .vertex): "Dodecahedron"
        case (.icosahedral, .edge): "Icosidodecahedron"
        case (.icosahedral, .face): "Icosahedron"
        case (.icosahedral, .truncated): "Truncated icosahedron (football)"
        }
    }

    /// The symmetry whose planes the fractal has (in order, through the origin, to rounding)
    /// with enough fold passes to complete it, or nil for anything else.
    static func matching(_ fractal: Fractal) -> Symmetry? {
        allCases.first { symmetry in
            let own = symmetry.planes
            return own.count == fractal.planes.count
                && zip(own, fractal.planes).allSatisfy {
                    simd_distance($0.normal, $1.normal) < 1e-6 && abs($0.offset - $1.offset) < 1e-6
                }
                && fractal.foldPasses >= symmetry.foldPasses
        }
    }
}

nonisolated extension Symmetry {
    /// The named place `centre` sits at in this symmetry's wedge, by its direction alone; nil
    /// for any other centre (the inspector's Form menu then says Custom) and for one at the
    /// origin. The tolerance takes a centre saved to six decimals, as the presets are.
    func place(of centre: SIMD3<Double>) -> CentrePlace? {
        let length = simd_length(centre)
        guard length > 1e-6 else { return nil }
        return CentrePlace.allCases.first { simd_distance(centreDirection($0), centre / length) < 1e-4 }
    }
}

nonisolated extension Fractal {
    /// This fractal with `symmetry`'s planes and fold passes, and the centre moved to `place`,
    /// keeping its distance from the origin so the shape stays about the same size. Scale,
    /// iterations, shape size and both transforms are kept.
    func withSymmetry(_ symmetry: Symmetry, centreAt place: Symmetry.CentrePlace) -> Fractal {
        var fractal = self
        fractal.planes = symmetry.planes
        fractal.foldPasses = symmetry.foldPasses
        return fractal.withCentre(at: place, of: symmetry)
    }

    /// This fractal with only the centre moved, to `place` in `symmetry`'s wedge, keeping its
    /// distance from the origin. (A centre at the origin, or one too far out for the ±2 range,
    /// takes length √3, the presets' (1, 1, 1).) The Form menu's pick: the planes and the fold
    /// passes stay, more passes than the symmetry needs among them.
    func withCentre(at place: Symmetry.CentrePlace, of symmetry: Symmetry) -> Fractal {
        var fractal = self
        var length = simd_length(centre)
        if !(0.1...2).contains(length) { length = 3.0.squareRoot() }
        fractal.centre = symmetry.centreDirection(place) * length
        return fractal.clamped()
    }
}
