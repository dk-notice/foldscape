import simd

/// The maths behind View → Frame Shape and View → Get Out (step 22b). The renderer measures
/// (which points of the surface it sees from where); these decide where the camera goes. Both keep the camera's direction and orbit the shape's middle.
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

    /// The camera backed out of a shape that reaches `radius` from its middle, `centre` (the world's
    /// centre unless the shape was placed elsewhere, step 23c): looking the same way, orbiting the
    /// middle, `margin` times that radius away, so every orbit position is outside the shape. A
    /// camera already further out keeps its distance from the middle and only orbits it again.
    /// Nil when that changes nothing.
    ///
    /// From `margin` × radius the shape covers at most a cap of the view, 29 % of all directions at
    /// 1.1 (half-angle asin(1/1.1)), so the camera always sees mostly sky around it.
    func backedOut(ofShapeReaching radius: Double, around centre: SIMD3<Double> = .zero,
                   margin: Double = 1.1) -> OrbitCamera? {
        var out = self
        out.target = centre
        out.distance = max(margin * radius, length(position - centre)).clamped(to: Self.distanceRange)
        let unchanged = target == centre && abs(distance - out.distance) <= 1e-9 * out.distance
        return unchanged ? nil : out
    }

    /// 26 directions around the world's centre (as orbit cameras looking at it): the faces, edges
    /// and corners of a cube. Get Out looks at the shape from each to find how far it reaches.
    static let aroundTheCentre: [OrbitCamera] = {
        var cameras = [-89.0, 89].map { OrbitCamera(target: .zero, distance: 8, yaw: 0, pitch: $0, fieldOfView: 60) }
        for pitch in [-45.0, 0, 45] {
            for yaw in stride(from: 0.0, to: 360, by: 45) {
                cameras.append(OrbitCamera(target: .zero, distance: 8, yaw: yaw, pitch: pitch, fieldOfView: 60))
            }
        }
        return cameras
    }()
}
