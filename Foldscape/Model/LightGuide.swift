import Foundation
import simd

/// The Light Guide (step 83): where a Local light's bulb, its aim and its beam fall in the
/// window's picture, for the outline the window draws over it (`ViewportView`). Everything is
/// in the picture's own terms, 0…1 across and down as the window shows it, so a point may lie
/// outside that: the drawing is cut at the picture's edge.
///
/// A viewing aid, never part of a render: the renderer doesn't know it exists. The guide is
/// drawn through walls; nothing here knows where the shape is.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct LightGuide: Equatable {
    /// A line through the picture, as the points it passes.
    typealias Run = [SIMD2<Double>]

    /// The bulb's middle. Nil when it is behind the camera or too far off the picture to place.
    var bulb: SIMD2<Double>?
    /// The bulb's outline: the ball of its Radius as the camera sees it. The radius is the one
    /// set, not the lit shape: the renderer's disc turns to face each surface and shrinks near
    /// a wall. Empty for a point light (Radius 0), a bulb behind the camera or one the camera
    /// is inside. More than one run when part of it is behind the camera.
    var bulbOutline: [Run] = []
    /// The spot the light aims at and is counted from. Nil when it is behind the camera.
    var aim: SIMD2<Double>?
    /// From the bulb to its aim: the part of that line ahead of the camera, so with the bulb
    /// behind the camera it runs off the picture towards it.
    var aimLine: [Run] = []
    /// A narrowed beam's rim where it reaches the aim: a ring about the aim, square to the
    /// beam. Empty for an all-round light and for a beam wider than `widestRingedBeam`.
    var beamRing: [Run] = []

    /// Past this whole cone angle the rim at the aim's distance is several pictures wide (at
    /// 150° its radius is 3.7 times the bulb's distance) and says nothing about the beam.
    static let widestRingedBeam = 150.0

    /// The guide for `light` as `camera` sees it in a picture `aspect` wide for its height.
    /// `lensDistortion` is the bend the picture is shown with (`Post.lensDistortion` in the
    /// Shaded view, 0 in any other). Nil for a light that has no place in the scene: only a
    /// Local light has one. `centre` is the shape's placed middle (`Placement.position`).
    init?(light: Light, camera: OrbitCamera, around centre: SIMD3<Double>, aspect: Double, lensDistortion: Double) {
        guard light.kind == .local, aspect > 0, aspect.isFinite else { return nil }
        let picture = Picture(camera: camera, aspect: aspect, lensDistortion: lensDistortion)
        let position = light.localPosition(camera: camera, around: centre)
        let aimPoint = light.aimPoint(camera: camera, around: centre)

        bulb = picture.shown(position)
        aim = picture.shown(aimPoint)
        aimLine = picture.line(from: position, to: aimPoint)

        // The ball's outline is not its equator: from close by less than half of a ball
        // shows. The rim the camera sees is a circle nearer the camera than the middle, and
        // smaller (the circle where lines from the eye touch the ball).
        let radius = light.worldRadius(camera: camera)
        let toBulb = position - camera.position
        let apart = simd_length(toBulb)
        if radius > 0, apart > radius {
            let seen = 1 - radius * radius / (apart * apart)
            bulbOutline = picture.circle(around: camera.position + seen * toBulb,
                                         radius: radius * seen.squareRoot(), facing: toBulb / apart)
        }

        if light.hasBeam, light.beamWidth <= Self.widestRingedBeam,
           let axis = light.beamAxis(camera: camera, around: centre) {
            let reach = simd_distance(position, aimPoint)
            beamRing = picture.circle(around: aimPoint, radius: reach * tan((light.beamWidth / 2).radians),
                                      facing: axis)
        }
    }

    /// Whether there is anything to draw.
    var isEmpty: Bool {
        bulb == nil && aim == nil && bulbOutline.isEmpty && aimLine.isEmpty && beamRing.isEmpty
    }
}

// MARK: From the world to the picture

nonisolated extension LightGuide {
    /// The camera's picture as the window shows it: the pinhole projection the shaders use
    /// (`generateRay` in CameraRay.h, `imagePosition` in Guides.h), then the present pass's
    /// lens distortion. The lens's blur moves nothing: the guide is where a sharp picture
    /// would have the point.
    struct Picture {
        var camera: OrbitCamera
        var aspect: Double
        var lensDistortion: Double

        /// How many points a circle is drawn through, and into how many pieces a line is cut
        /// so that the lens distortion's bend shows as a curve.
        static let circlePoints = 128
        static let linePieces = 64
        /// How far from the picture's middle, in picture sizes each way, a line is still cut
        /// into pieces: a quarter of a picture past every edge. Everything the window shows
        /// is read from inside the rendered picture, whichever way it is bent.
        static let lineReach = 0.75
        /// A point further from the picture than this many picture sizes isn't placed: its
        /// numbers only get worse towards the camera's own plane, and nothing that far shows.
        static let farthestPlaced = 64.0

        /// How far ahead of the camera a point must be to be placed, in world units.
        private var nearest: Double { camera.distance * 1e-6 }

        /// Where a world point falls in the picture before the lens distortion bends it, or
        /// nil for a point beside or behind the camera.
        func unbent(_ point: SIMD3<Double>) -> SIMD2<Double>? {
            let fromCamera = point - camera.position
            let ahead = simd_dot(fromCamera, camera.forward)
            guard ahead > nearest else { return nil }
            let scale = ahead * camera.tanHalfFieldOfView
            let across = simd_dot(fromCamera, camera.right) / (aspect * scale)
            let upwards = simd_dot(fromCamera, camera.up) / scale
            let at = SIMD2(0.5 + across / 2, 0.5 - upwards / 2)
            guard abs(at.x - 0.5) <= Self.farthestPlaced, abs(at.y - 0.5) <= Self.farthestPlaced else { return nil }
            return at
        }

        /// Where a world point shows in the picture, or nil when it can't be placed.
        func shown(_ point: SIMD3<Double>) -> SIMD2<Double>? {
            unbent(point).flatMap { LightGuide.bent($0, aspect: aspect, amount: lensDistortion) }
        }

        /// The straight line between two world points, as far as it is ahead of the camera.
        /// A straight line is straight in the unbent picture, so it is cut into pieces there,
        /// evenly across the picture whatever the depths of its ends, and each point bent.
        /// Only the stretch near the picture is cut up (`lineReach`): an end far off it (a
        /// bulb behind the camera) would leave one long piece across all that shows, drawn
        /// straight where the picture bends, and under pincushion nothing at all.
        func line(from a: SIMD3<Double>, to b: SIMD3<Double>) -> [Run] {
            let aheadA = simd_dot(a - camera.position, camera.forward)
            let aheadB = simd_dot(b - camera.position, camera.forward)
            // Just inside the part that can be placed, so the ends themselves are.
            let limit = nearest * 2
            guard max(aheadA, aheadB) > limit else { return [] }
            var (from, to) = (a, b)
            if aheadA < limit { from = a + (b - a) * ((limit - aheadA) / (aheadB - aheadA)) }
            if aheadB < limit { to = b + (a - b) * ((limit - aheadB) / (aheadA - aheadB)) }
            // An end too far off the picture to place is pulled in along the line: it is far
            // outside what shows, and the line still leaves the picture the right way.
            guard let start = placedEnd(of: from, towards: to), let end = placedEnd(of: to, towards: from),
                  start != end else { return [] }
            guard let (near, far) = Self.clipped(start, end, within: Self.lineReach) else { return [] }
            func bent(_ share: Double) -> SIMD2<Double>? {
                LightGuide.bent(near + (far - near) * share, aspect: aspect, amount: lensDistortion)
            }
            // The last point that can be placed between a share that can and one that can't:
            // a pincushion picture never reaches its far corners, and the line must run on
            // to where that starts, which is outside what shows, not stop a piece short.
            func edge(placed: Double, unplaced: Double) -> SIMD2<Double>? {
                var (placed, unplaced) = (placed, unplaced)
                for _ in 0..<30 {
                    let middle = (placed + unplaced) / 2
                    if bent(middle) != nil { placed = middle } else { unplaced = middle }
                }
                return bent(placed)
            }
            var runs: [Run] = []
            var current: Run = []
            var (lastShare, last) = (0.0, bent(0))
            if let last { current.append(last) }
            for piece in 1...Self.linePieces {
                let share = Double(piece) / Double(Self.linePieces)
                let next = bent(share)
                switch (last, next) {
                case (.some, .some(let point)):
                    current.append(point)
                case (.some, .none):
                    if let end = edge(placed: lastShare, unplaced: share) { current.append(end) }
                    runs.append(current)
                    current = []
                case (.none, .some(let point)):
                    current = [edge(placed: share, unplaced: lastShare), point].compactMap { $0 }
                case (.none, .none):
                    break
                }
                (lastShare, last) = (share, next)
            }
            if !current.isEmpty { runs.append(current) }
            return runs.filter { $0.count > 1 }
        }

        /// The part of the line from `a` to `b` (picture points) within `reach` of the
        /// picture's middle each way, or nil when none of it is (Liang and Barsky's clipping).
        static func clipped(_ a: SIMD2<Double>, _ b: SIMD2<Double>, within reach: Double)
            -> (SIMD2<Double>, SIMD2<Double>)? {
            var (enter, leave) = (0.0, 1.0)
            let step = b - a
            for axis in 0..<2 {
                let (low, high) = (0.5 - reach, 0.5 + reach)
                if step[axis] == 0 {
                    guard a[axis] >= low, a[axis] <= high else { return nil }
                    continue
                }
                let (first, second) = ((low - a[axis]) / step[axis], (high - a[axis]) / step[axis])
                enter = max(enter, min(first, second))
                leave = min(leave, max(first, second))
            }
            guard enter < leave else { return nil }
            return (a + step * enter, a + step * leave)
        }

        /// `point` in the unbent picture, or, when it can't be placed, the point nearest it on
        /// the way to `other` that can (found by halving the stretch between them). Nil when
        /// `other` can't be placed either: a line with both ends that far off isn't drawn.
        private func placedEnd(of point: SIMD3<Double>, towards other: SIMD3<Double>) -> SIMD2<Double>? {
            if let at = unbent(point) { return at }
            guard var nearest = unbent(other) else { return nil }
            var (unplaced, placed) = (0.0, 1.0)
            for _ in 0..<40 {
                let middle = (unplaced + placed) / 2
                if let at = unbent(point + (other - point) * middle) {
                    (placed, nearest) = (middle, at)
                } else {
                    unplaced = middle
                }
            }
            return nearest
        }

        /// A circle in the world (`normal` is the way its flat side faces), as the runs of it
        /// that can be placed.
        func circle(around centre: SIMD3<Double>, radius: Double, facing normal: SIMD3<Double>) -> [Run] {
            guard radius > 0, radius.isFinite else { return [] }
            // Two directions across the circle: any pair square to the normal and each other.
            let helper: SIMD3<Double> = abs(normal.y) < 0.9 ? [0, 1, 0] : [1, 0, 0]
            let u = simd_normalize(simd_cross(normal, helper))
            let v = simd_cross(normal, u)
            let points = (0..<Self.circlePoints).map { index -> SIMD2<Double>? in
                let angle = 2 * Double.pi * Double(index) / Double(Self.circlePoints)
                return shown(centre + radius * (cos(angle) * u + sin(angle) * v))
            }
            return Self.runs(through: points, closed: true)
        }

        /// The points as lines, broken wherever one couldn't be placed. A closed shape with
        /// every point placed comes back as one run that ends where it starts.
        static func runs(through points: [SIMD2<Double>?], closed: Bool) -> [Run] {
            var runs: [Run] = []
            var current: Run = []
            for point in points {
                if let point {
                    current.append(point)
                } else if !current.isEmpty {
                    runs.append(current)
                    current = []
                }
            }
            if !current.isEmpty { runs.append(current) }
            if closed, let first = points.first, first != nil, points.last! != nil, !runs.isEmpty {
                if runs.count == 1 {
                    runs[0].append(runs[0][0])
                } else {
                    // The break was in the middle: the last run carries on into the first.
                    runs[0] = runs.removeLast() + runs[0]
                }
            }
            return runs.filter { $0.count > 1 }
        }
    }

    /// Where the window shows a point of the rendered picture under lens distortion: the
    /// present pass reads the picture, for each point it shows, at `distortUV()` of that point
    /// (Present.metal; `ViewportRenderer.distorted` on the CPU), so this is that mapping the
    /// other way round. Nil for a point the bent picture never reaches (pincushion only, and
    /// only well outside what shows).
    static func bent(_ position: SIMD2<Double>, aspect: Double, amount k: Double) -> SIMD2<Double>? {
        guard abs(k) >= 1e-6 else { return position }
        let fromCentre = position - 0.5
        // As distortUV(): lengths measured with the picture's height as 1, against the
        // corner's distance (`corner`).
        let d = fromCentre * SIMD2(aspect, 1)
        let read = simd_length(d)
        guard read > 0 else { return position }
        let corner2 = max(0.25 * (aspect * aspect + 1), 1e-6)
        // distortUV() reads at `read = shown × radial(shown)`; `shown` is wanted.
        let shown: Double
        if k > 0 {
            // read = shown (1 + k shown²/corner²) / (1 + k): rising and convex, so Newton's
            // steps from above walk straight down to the one answer.
            let wanted = read * (1 + k)
            var guess = wanted
            for _ in 0..<32 {
                let value = guess * (1 + k * guess * guess / corner2) - wanted
                let slope = 1 + 3 * k * guess * guess / corner2
                let next = guess - value / slope
                let done = abs(next - guess) <= 1e-15 * max(guess, 1)
                guess = next
                if done { break }
            }
            shown = guess
        } else {
            // read = shown / (1 + |k| shown²/corner²): a quadratic in `shown`, whose smaller
            // root is the one inside the picture. Past the curve's top nothing reads there.
            let a = -k * read / corner2
            let inside = 1 - 4 * a * read
            guard inside >= 0 else { return nil }
            shown = 2 * read / (1 + inside.squareRoot())
        }
        return SIMD2(repeating: 0.5) + fromCentre * (shown / read)
    }
}
