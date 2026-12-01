import simd

/// The maths behind View → Frame Shape and View → Get Out (step 22b). The renderer measures
/// (which points of the surface it sees, which spots are inside the shape); these decide where
/// the camera goes. Frame Shape keeps the camera's direction; Get Out keeps its orbit centre.
nonisolated extension OrbitCamera {
    /// The camera looking the same way and orbiting `centre`, as close as it can be while every one
    /// of `points` stays in the picture with `margin` (a fraction of each half of the picture) left
    /// free at the edges. Nil without points.
    ///
    /// The camera sits on the line through `centre` along its view, D back from it. A point at
    /// sideways offsets a (along `right`) and b (along `up`) and depth c past the centre is in the
    /// picture when |a| ≤ kX · (c + D) and |b| ≤ kY · (c + D), with kX and kY the picture's half-width
    /// and half-height at depth 1, shrunk by the margin; so D is the largest of |a|/kX − c and
    /// |b|/kY − c. The shape's middle stays the orbit centre (owner, 2026-12-01: after Frame the shape
    /// should turn about its middle), so a lopsided view of it can sit slightly off the picture's centre.
    func framing(_ points: [SIMD3<Double>], around centre: SIMD3<Double>, aspect: Double,
                 margin: Double = 0.08) -> OrbitCamera? {
        guard !points.isEmpty else { return nil }
        let (forward, right, up) = (self.forward, self.right, self.up)
        let kY = tanHalfFieldOfView * (1 - margin)
        let kX = kY * aspect
        var back = -Double.infinity
        var front = -Double.infinity, width = 0.0  // nearest point's lead on the centre; sideways size
        for p in points {
            let offset = p - centre
            let c = dot(offset, forward), a = abs(dot(offset, right)), b = abs(dot(offset, up))
            back = max(back, a / kX - c, b / kY - c)
            front = max(front, -c)
            width = max(width, a, b)
        }
        // A shape long along the view (a needle seen end-on) fits the picture with its near tip at
        // the camera: keep that tip a quarter of the shape's width ahead.
        back = max(back, front + 0.25 * width)
        var framed = self
        framed.target = centre
        framed.distance = back.clamped(to: Self.distanceRange)
        return framed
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

    /// The camera moved by `offset` without turning: target and camera slide together.
    func moved(by offset: SIMD3<Double>) -> OrbitCamera {
        var moved = self
        moved.target += offset
        return moved
    }
}
