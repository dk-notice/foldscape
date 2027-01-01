import Foundation

/// Where the ruler's keys are: each row's keys in time order on a scale of seconds, and which
/// one is selected. The keys view (`RulerKeysView`) draws from it and asks it for the key under
/// the pointer; both look only at the keys near a point, found by halving, so neither costs more
/// on a clip with thousands of keys.
struct RulerKeys: Equatable {
    var rows: [KeyRow] = []
    /// Each row's moments, in time order (`AppState.moments(in:)`).
    var keys: [[Timeline.Moment]] = []
    var scale = TimeScale(width: 1, length: 1)
    /// The key at the cursor and the row it is selected on.
    var selectedID: Timeline.Moment.ID?
    var selectedRow: KeyRow?

    /// A key's place: its row from the top, and its index among that row's keys.
    struct Place: Hashable {
        var row: Int
        var index: Int
    }

    /// A key's mark.
    static let keySize: CGFloat = 11
    /// A key's click target, bigger than the mark itself.
    static let hitSize: CGFloat = keySize + 10

    func key(at place: Place) -> Timeline.Moment { keys[place.row][place.index] }

    func isSelected(_ place: Place) -> Bool {
        rows[place.row] == selectedRow && key(at: place).id == selectedID
    }

    /// The middle of a key's mark, in the strip's own points.
    func center(of place: Place) -> CGPoint {
        CGPoint(x: scale.x(key(at: place).time), y: TimelineRuler.rowY(place.row))
    }

    /// The square of `size` points around a key's middle: its mark (`keySize`) or its click
    /// target (`hitSize`).
    func frame(of place: Place, size: CGFloat = RulerKeys.hitSize) -> CGRect {
        let center = center(of: place)
        return CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
    }

    /// The keys of row `row` whose click targets reach into the stretch from `left` to `right`.
    func indices(inRow row: Int, from left: CGFloat, to right: CGFloat) -> Range<Int> {
        let reach = Self.hitSize / 2
        let first = firstIndex(inRow: row) { scale.x($0.time) >= left - reach }
        let end = firstIndex(inRow: row) { scale.x($0.time) > right + reach }
        return first..<max(first, end)
    }

    /// The key whose click target holds `point` (in the strip's own points): on the row the
    /// point is in, the key nearest to it sideways, the later one when two are as near.
    func place(at point: CGPoint) -> Place? {
        let row = Int(((point.y - TimelineRuler.rulerHeight) / TimelineRuler.rowHeight).rounded(.down))
        guard keys.indices.contains(row), abs(point.y - TimelineRuler.rowY(row)) <= Self.hitSize / 2 else { return nil }
        // The first key at or right of the point, and the one before it: no other can be nearer.
        let after = firstIndex(inRow: row) { scale.x($0.time) >= point.x }
        let near = [after, after - 1].filter { keys[row].indices.contains($0) }
        guard let index = near.min(by: { abs(scale.x(keys[row][$0].time) - point.x) < abs(scale.x(keys[row][$1].time) - point.x) }),
              abs(scale.x(keys[row][index].time) - point.x) <= Self.hitSize / 2 else { return nil }
        return Place(row: row, index: index)
    }

    /// Where the key with this id is on `row` now, if it still is.
    func place(of id: Timeline.Moment.ID, on row: KeyRow) -> Place? {
        guard let rowIndex = rows.firstIndex(of: row),
              let index = keys[rowIndex].firstIndex(where: { $0.id == id }) else { return nil }
        return Place(row: rowIndex, index: index)
    }

    /// The first key of the row that `isAtOrAfter` holds for, found by halving; the row's count
    /// when none does. The keys are in time order, so the answer splits them in two.
    private func firstIndex(inRow row: Int, where isAtOrAfter: (Timeline.Moment) -> Bool) -> Int {
        var low = 0, high = keys[row].count
        while low < high {
            let middle = (low + high) / 2
            if isAtOrAfter(keys[row][middle]) { high = middle } else { low = middle + 1 }
        }
        return low
    }
}
