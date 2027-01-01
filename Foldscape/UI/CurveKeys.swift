import Foundation

/// Where the Curve Editor's key dots and handle knobs are in its graph, and which key is
/// selected. The keys view (`CurveKeysView`) draws from it and asks it what is under the
/// pointer; both look only at the dots and knobs near a point, found by halving, so neither
/// costs more on a clip with thousands of keys.
nonisolated struct CurveKeys: Equatable {
    /// One key of the plotted setting, and the middle of its dot in the strip's own points.
    struct Dot: Equatable {
        var key: Timeline.CurveKeyPoint
        var center: CGPoint
    }

    enum Side: Hashable {
        case incoming, outgoing
    }

    /// One Bézier timing handle that shows: where its key and its knob are in the graph, and
    /// the segment it shapes. The stems and the knobs are both drawn from these.
    struct Handle: Equatable, Identifiable {
        /// The key the handle belongs to, and the side: a key has one handle a side, and its
        /// id stays its own when a key before it comes or goes mid-drag (an Undo), where a
        /// place among the segments would pass the drag on to another key's handle.
        struct ID: Hashable {
            let keyID: UUID
            let side: Side
        }
        let id: ID
        let handle: CurveHandle
        /// The middle of the handle's key dot, and of its knob.
        let key: CGPoint
        let position: CGPoint
        /// The segment's size in points, from its earlier key to its later one.
        let segmentDx: CGFloat
        let segmentDy: CGFloat
        let isSelected: Bool
        var keyID: UUID { id.keyID }
        var side: Side { id.side }
        /// The segment's left and right edge: the knob is between them, since a handle
        /// reaches at most across its segment (`CurveHandle.range`).
        var segmentLeft: CGFloat { side == .outgoing ? key.x : key.x - segmentDx }
        var segmentRight: CGFloat { side == .outgoing ? key.x + segmentDx : key.x }
    }

    /// What is under a point: a dot or a knob, by its index.
    enum Hit: Equatable {
        case dot(Int)
        case handle(Int)
    }

    /// The dots in time order, so from left to right.
    var dots: [Dot] = []
    /// The knobs in the order of their segments, so their segments run from left to right.
    var handles: [Handle] = []
    var selectedID: UUID?
    /// The handle being dragged, drawn filled.
    var draggedHandle: Handle.ID?

    /// A key's mark, and its click target, bigger than the mark itself.
    static let keySize: CGFloat = 10
    static let keyHitSize: CGFloat = 20
    static let handleSize: CGFloat = 7
    static let handleHitSize: CGFloat = 18

    static func frame(around center: CGPoint, size: CGFloat) -> CGRect {
        CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
    }

    /// The dots whose click targets reach into the stretch from `left` to `right`.
    func dotIndices(from left: CGFloat, to right: CGFloat) -> Range<Int> {
        let reach = Self.keyHitSize / 2
        let first = firstIndex(in: dots) { $0.center.x >= left - reach }
        let end = firstIndex(in: dots) { $0.center.x > right + reach }
        return first..<max(first, end)
    }

    /// The knobs whose segments, and so whose click targets, reach into the stretch.
    func handleIndices(from left: CGFloat, to right: CGFloat) -> Range<Int> {
        let reach = Self.handleHitSize / 2
        let first = firstIndex(in: handles) { $0.segmentRight >= left - reach }
        let end = firstIndex(in: handles) { $0.segmentLeft > right + reach }
        return first..<max(first, end)
    }

    /// The dot or knob whose click target holds `point` (in the strip's own points): a dot
    /// before a knob, as the dots are drawn on top, and of several the one whose middle is
    /// nearest, the later one when two are as near.
    func hit(at point: CGPoint) -> Hit? {
        func nearest(_ indices: Range<Int>, size: CGFloat, center: (Int) -> CGPoint) -> Int? {
            var found: (index: Int, distance: CGFloat)?
            for index in indices where Self.frame(around: center(index), size: size).contains(point) {
                let distance = hypot(center(index).x - point.x, center(index).y - point.y)
                if found == nil || distance <= found!.distance { found = (index, distance) }
            }
            return found?.index
        }
        if let dot = nearest(dotIndices(from: point.x, to: point.x), size: Self.keyHitSize, center: { dots[$0].center }) {
            return .dot(dot)
        }
        if let handle = nearest(handleIndices(from: point.x, to: point.x), size: Self.handleHitSize, center: { handles[$0].position }) {
            return .handle(handle)
        }
        return nil
    }

    /// The first element that `isAtOrAfter` holds for, found by halving; the count when none
    /// does. The elements run from left to right, so the answer splits them in two.
    private func firstIndex<Element>(in elements: [Element], where isAtOrAfter: (Element) -> Bool) -> Int {
        var low = 0, high = elements.count
        while low < high {
            let middle = (low + high) / 2
            if isAtOrAfter(elements[middle]) { high = middle } else { low = middle + 1 }
        }
        return low
    }
}
