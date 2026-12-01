import simd

/// The maths behind View → Frame Shape and View → Get Out (step 22b). The renderer measures
/// (which points of the surface it sees, which spots are inside the shape); these decide where
/// the camera goes. Both keep the camera's direction: only its position, target and distance change.
nonisolated extension OrbitCamera {
    /// The camera looking the same way, as close as it can be while every one of `points` stays
    /// in the picture, with `margin` (a fraction of each half of the picture) left free at the
    /// edges, and centred: the points' extremes sit at the same distance from opposite edges.
    /// Nil without points.
    ///
    /// Each point must be inside the view's pyramid: |sideways offset| ≤ k · depth, with k the
    /// half-width (or half-height) at depth 1, shrunk by the margin. Written in the camera's own
    /// axes this separates per screen axis: for the horizontal one, with a = a point's offset
    /// along `right` and c along `forward`, a camera at sideways offset x and depth z needs
    /// z ≤ (c − a/k) + x/k and z ≤ (c + a/k) − x/k. The closest z meets both at their minima,
    /// which fixes x (the centring) and z. The vertical axis gives its own pair; the camera takes
    /// the further of the two depths, so the tighter axis just fits and the other has room.
    ///
    /// The new target is the middle of the points' depth range, so orbiting turns about the
    /// visible shape's middle, not about a point in front of or behind it.
    func framing(_ points: [SIMD3<Double>], aspect: Double, margin: Double = 0.08) -> OrbitCamera? {
        guard !points.isEmpty else { return nil }
        let (forward, right, up) = (self.forward, self.right, self.up)
        let kY = tanHalfFieldOfView * (1 - margin)
        let kX = kY * aspect

        // Per axis: min of (c − a/k) and of (c + a/k) over the points.
        var lowX = Double.infinity, highX = Double.infinity
        var lowY = Double.infinity, highY = Double.infinity
        var nearest = Double.infinity, furthest = -Double.infinity
        for p in points {
            let a = dot(p, right), b = dot(p, up), c = dot(p, forward)
            lowX = min(lowX, c - a / kX); highX = min(highX, c + a / kX)
            lowY = min(lowY, c - b / kY); highY = min(highY, c + b / kY)
            nearest = min(nearest, c); furthest = max(furthest, c)
        }
        let z = min((lowX + highX) / 2, (lowY + highY) / 2)
        // The tighter axis's offset is exact; the other axis, now seen from further back, is
        // centred again at this depth.
        let depths = points.map { dot($0, forward) - z }
        let x = Self.centre(points.map { dot($0, right) }, depths: depths)
        let y = Self.centre(points.map { dot($0, up) }, depths: depths)

        let position = x * right + y * up + z * forward
        var framed = self
        framed.distance = max((nearest + furthest) / 2 - z, nearest - z).clamped(to: Self.distanceRange)
        framed.target = position + framed.distance * forward
        return framed
    }

    /// The sideways camera offset at which the points' furthest screen positions either side are
    /// equal: (offsets − x) ÷ depths reaches as far right as left. The rightmost reach falls and the
    /// leftmost rises as x grows, so halving the interval finds it.
    private static func centre(_ offsets: [Double], depths: [Double]) -> Double {
        func imbalance(_ x: Double) -> Double {
            let spots = zip(offsets, depths).map { ($0 - x) / $1 }
            return spots.max()! + spots.min()!
        }
        var low = offsets.min()!, high = offsets.max()!
        for _ in 0..<80 {
            let middle = (low + high) / 2
            if imbalance(middle) > 0 { low = middle } else { high = middle }
        }
        return (low + high) / 2
    }

    /// Where Get Out looks for open space: shells of spots around the camera, nearest shell first,
    /// each shell the 26 directions to a cube's faces, edges and corners. Shell radii grow by half
    /// each time from 0.2 % of the camera's distance from the world's centre (at least 1), so the
    /// search covers fine detail near the camera and still reaches well past the shape (24 shells:
    /// ~22× that distance). Not the distance to the target: that says nothing about how deep in the
    /// shape the camera is (⌘-double-click can make it tiny).
    /// Within a shell the spots are ordered backwards first (away from where the camera looks),
    /// so of two equally near openings, the one that keeps the view in front of the camera wins.
    func escapeCandidates(shells: Int = 24) -> [[SIMD3<Double>]] {
        let back = -forward
        var directions: [SIMD3<Double>] = []
        for i in -1...1 { for j in -1...1 { for k in -1...1 where (i, j, k) != (0, 0, 0) {
            directions.append(normalize(SIMD3(Double(i), Double(j), Double(k))))
        } } }
        directions.sort { dot($0, back) > dot($1, back) }
        let start = position
        let first = 0.002 * max(length(start), 1)
        return (0..<shells).map { shell in
            let radius = first * pow(1.5, Double(shell))
            return directions.map { start + radius * $0 }
        }
    }

    /// The spot Get Out moves to, given which `escapeCandidates` are inside the solid and which
    /// are open (outside, with sky in sight; known for the first `open.count` shells, nearest first):
    /// the first open spot of the nearest shell with one, or the same direction's spot in the next
    /// shell when that is outside too, so the camera isn't left touching a wall. Nil when none of
    /// the shells known yet has an open spot.
    static func escapeSpot(_ candidates: [[SIMD3<Double>]], inside: [[Bool]], open: [[Bool]]) -> SIMD3<Double>? {
        for shell in open.indices {
            guard let direction = open[shell].firstIndex(of: true) else { continue }
            let next = shell + 1
            if next < candidates.count, !inside[next][direction] { return candidates[next][direction] }
            return candidates[shell][direction]
        }
        return nil
    }

    /// The camera moved by `offset` without turning (Get Out): target and camera slide together.
    func moved(by offset: SIMD3<Double>) -> OrbitCamera {
        var moved = self
        moved.target += offset
        return moved
    }
}
