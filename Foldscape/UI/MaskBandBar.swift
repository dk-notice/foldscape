import Foundation

/// The arithmetic of the Material Mask's band bar (step 70e-2): a bar that runs along a span of
/// the mask pattern's values, with the band drawn on it. Kept apart from the view
/// (`MaskBandBarView`) so that where a press lands and what a drag does can be tested without
/// a mouse.
///
/// A drag on the band's body slides the whole band; a drag on one edge moves that edge by as
/// much and leaves the other where it is (Position and Band width change together); a press off the band
/// brings its middle to the pointer first. Feather is not dragged: it has its tile.
nonisolated struct MaskBandBar: Equatable {
    /// The pattern values at the bar's two ends.
    var span: ClosedRange<Double>

    private var length: Double { max(span.upperBound - span.lowerBound, 1e-9) }

    /// Where a value sits along the bar: 0 at its left end, 1 at its right, beyond for a value
    /// past an end (a band converted from a driver has an edge out there).
    func fraction(of value: Double) -> Double { (value - span.lowerBound) / length }

    func value(atFraction fraction: Double) -> Double { span.lowerBound + fraction * length }

    /// What a press can take hold of.
    enum Part: Equatable {
        case lowEdge, highEdge
        /// Between the edges: the whole band slides.
        case body
        /// Off the band: its middle jumps to the pointer, then slides.
        case outside
    }

    /// What a press at `fraction` along the bar takes hold of. `reach` is how near an edge
    /// counts as on it, as a share of the bar (a few points). An edge is held from just outside
    /// the band to at most a quarter of the way in, so that even a hairline band keeps a body
    /// to slide it by; an edge past the bar's end can't be held at all.
    func part(at fraction: Double, of mask: MaterialMask, reach: Double) -> Part {
        let low = self.fraction(of: mask.lowEdge), high = self.fraction(of: mask.highEdge)
        let inward = min(reach, (high - low) / 4)
        if (0...1).contains(low), fraction >= low - reach, fraction <= low + inward { return .lowEdge }
        if (0...1).contains(high), fraction <= high + reach, fraction >= high - inward { return .highEdge }
        return fraction > low && fraction < high ? .body : .outside
    }

    /// The mask as a drag leaves it: `start` is the mask when the button went down on `part`
    /// at the value `from`, and the pointer is now at the value `to`. Only Position and Band
    /// width change, each kept inside its range.
    func dragged(_ start: MaterialMask, by part: Part, from: Double, to: Double) -> MaterialMask {
        var mask = start
        switch part {
        case .body:
            mask.position = start.position + (to - from)
        case .outside:
            mask.position = to
        case .lowEdge:
            // By how far the pointer went, not to the pointer: an edge is held from a few
            // points away, and a press alone must move nothing (worked out from the movement,
            // so that none is exactly no change). Not past the other edge: the band closes
            // to nothing there.
            let moved = min(to - from, start.width)
            mask.position = start.position + moved / 2
            mask.width = start.width - moved
        case .highEdge:
            let moved = max(to - from, -start.width)
            mask.position = start.position + moved / 2
            mask.width = start.width + moved
        }
        mask.position = mask.position.clamped(to: MaterialMask.positionRange)
        mask.width = mask.width.clamped(to: MaterialMask.widthRange)
        return mask
    }

    /// The band's outline for drawing, as (fraction along the bar, weight 0…1) corners from
    /// left to right: up over the feather, level across the top, down again. With a feather of
    /// more than half the width the two slopes meet below full weight. Fractions aren't cut to
    /// 0…1: the drawing clips.
    func outline(of mask: MaterialMask) -> [(fraction: Double, weight: Double)] {
        let low = mask.lowEdge, high = mask.highEdge
        let rise = min(max(mask.feather, 0), mask.width / 2)
        let top = mask.weight(at: low + rise)
        return [(low, mask.feather < MaterialMask.sharpFeather ? 1 : 0), (low + rise, top),
                (high - rise, top), (high, mask.feather < MaterialMask.sharpFeather ? 1 : 0)]
            .map { (fraction(of: $0.0), $0.1) }
    }
}
