import Foundation

/// What a key changes against its track's key before it, as lines for the key's tooltip
/// (step 38b): "Yaw -126° → -66°", "Plane 3 color changed". The two keys' settings are compared
/// value by value in their saved form, the same way `EverySettingTests` finds every setting, so
/// a setting added to the model is compared the day it is added; its on-screen name comes from
/// `SettingName`.
nonisolated extension Track.Name {
    /// One value of a key's saved settings.
    enum SavedValue: Equatable {
        case number(Double), text(String), flag(Bool), numbers([Double])
        /// The length of a list of items (lights, planes).
        case count(Int)
    }

    /// Every value of this track's settings in `scene`, by path ("camera.yaw", "lights[0].colour").
    /// A list of numbers (a color, a position) is one value (an empty list counts as items); a list of anything else gives its
    /// items' values and its own length.
    func savedValues(of scene: SceneModel) -> [String: SavedValue] {
        guard let data = try? JSONEncoder().encode(Settings(scene: scene, track: self)),
              let object = try? JSONSerialization.jsonObject(with: data) else { return [:] }
        var values: [String: SavedValue] = [:]
        Self.collect(object, at: "", into: &values)
        return values
    }

    /// The lines saying what changes from `before` to `after` in this track, in inspector order.
    /// Empty when nothing shows: a change smaller than the rounding of every line drawn is left out.
    func changes(from before: SceneModel, to after: SceneModel, locale: Locale = .autoupdatingCurrent) -> [String] {
        let old = savedValues(of: before), new = savedValues(of: after)
        var lines: [(order: Int, index: Int, component: Int, text: String)] = []
        var wholes = Set<String>()
        for path in Set(old.keys).union(new.keys) where old[path] != new[path] {
            guard let (order, name, index) = SettingName.named(path) else {
                lines.append((Int.max, 0, 0, "\(path) changed"))
                continue
            }
            let label = name.label(index: index)
            switch name.style {
            case .whole:
                if wholes.insert(label).inserted { lines.append((order, index ?? 0, 0, "\(label) changed")) }
            case .count:
                guard case .count(let a) = old[path] ?? .count(0), case .count(let b) = new[path] ?? .count(0) else { continue }
                lines.append((order, 0, 0, "\(label) \(a) → \(b)"))
            default:
                // An item only one key has (a light added) is counted by its list's line.
                guard let a = old[path], let b = new[path] else { continue }
                for (component, text) in name.lines(label: label, from: a, to: b, locale: locale).enumerated() {
                    lines.append((order, index ?? 0, component, text))
                }
            }
        }
        return lines.sorted { ($0.order, $0.index, $0.component) < ($1.order, $1.index, $1.component) }.map(\.text)
    }

    /// The paths of the values that differ from `before` to `after` in this track, for the
    /// inspector's marks (step 38c). A list of numbers names each changed item ("camera.target[0]"
    /// for its x), so a mark can go on one axis's row; a row for the whole list (a color) matches
    /// any of them (`SettingMarks.covers`). Exact: a change too small for the hover list still counts.
    func changedPaths(from before: SceneModel, to after: SceneModel) -> Set<String> {
        let old = savedValues(of: before), new = savedValues(of: after)
        var paths = Set<String>()
        for path in Set(old.keys).union(new.keys) where old[path] != new[path] {
            if case .numbers(let a) = old[path], case .numbers(let b) = new[path], a.count == b.count {
                for index in a.indices where a[index] != b[index] { paths.insert("\(path)[\(index)]") }
            } else {
                paths.insert(path)
            }
        }
        return paths
    }

    /// The track's settings in their saved form, as a key saves them (`Timeline`'s file form).
    private struct Settings: Encodable {
        let scene: SceneModel
        let track: Track.Name

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: TrackSetting.FileKey.self)
            for setting in track.settings { try setting.encode(scene, &container) }
        }
    }

    private static func collect(_ object: Any, at path: String, into values: inout [String: SavedValue]) {
        switch object {
        case let dictionary as [String: Any]:
            for (key, value) in dictionary { collect(value, at: path.isEmpty ? key : "\(path).\(key)", into: &values) }
        case let list as [Any]:
            if let numbers = list as? [NSNumber], !numbers.isEmpty, !numbers.contains(where: Self.isFlag) {
                values[path] = .numbers(numbers.map(\.doubleValue))
            } else {
                values[path] = .count(list.count)
                for (index, item) in list.enumerated() { collect(item, at: "\(path)[\(index)]", into: &values) }
            }
        case let number as NSNumber:
            values[path] = isFlag(number) ? .flag(number.boolValue) : .number(number.doubleValue)
        case let text as String:
            values[path] = .text(text)
        default:
            break
        }
    }

    /// JSON's true and false come back as numbers too.
    private static func isFlag(_ number: NSNumber) -> Bool {
        CFGetTypeID(number) == CFBooleanGetTypeID()
    }
}

nonisolated extension SettingName {
    /// The lines for one changed value: one, or one per changed axis of an `.xyz`.
    func lines(label: String, from a: Track.Name.SavedValue, to b: Track.Name.SavedValue, locale: Locale) -> [String] {
        switch (style, a, b) {
        case (.number, .number(let x), .number(let y)):
            return arrow(label, format(x, locale: locale), format(y, locale: locale))
        case (.named(let name), .number(let x), .number(let y)):
            return arrow(label, name(x), name(y))
        case (.xyz, .numbers(let x), .numbers(let y)) where x.count == y.count:
            return zip(x, y).enumerated().flatMap { axis, pair in
                arrow("\(label) \(Self.axes[min(axis, 2)])", format(pair.0, locale: locale), format(pair.1, locale: locale))
            }
        case (.onOff, .flag(let x), .flag(let y)):
            return arrow(label, x ? "on" : "off", y ? "on" : "off")
        case (.choice(let name), .text(let x), .text(let y)):
            return arrow(label, name(x), name(y))
        default:
            return ["\(label) changed"]
        }
    }

    private static let axes = ["x", "y", "z"]

    /// "Yaw -126° → -66°", or nothing when both ends round to the same text.
    private func arrow(_ label: String, _ from: String, _ to: String) -> [String] {
        from == to ? [] : ["\(label) \(from) → \(to)"]
    }

    /// A number as its inspector row shows it, unit included.
    func format(_ value: Double, locale: Locale) -> String {
        var unit = ""
        var percent = false, significant = false
        switch style {
        case .number(let u, let p, let s): (unit, percent, significant) = (u, p, s)
        case .xyz(let u): unit = u
        default: break
        }
        let shown = percent ? value * 100 : value
        let style: FloatingPointFormatStyle<Double> = significant
            ? .number.precision(.significantDigits(1...4))
            : .number.precision(.fractionLength(0...(unit == "°" ? 2 : 3)))
        return shown.formatted(style.locale(locale)) + unit
    }
}

nonisolated extension Timeline {
    /// "Then +1 full turn to the next key", or on the next key "+2 full turns on the way here".
    static func turnsLine(_ turns: Int, arriving: Bool = false) -> String {
        let count = "\(turns > 0 ? "+" : "−")\(abs(turns)) full turn\(abs(turns) == 1 ? "" : "s")"
        return arriving ? "\(count) on the way here" : "Then \(count) to the next key"
    }

    /// What a mark at `time` on a row showing `names` changes, for its tooltip: each keyed
    /// track's lines against that track's key before. A row of more than one track (a lane like
    /// Shape, or All keys) heads each track's lines with its name; a track keyed here that changes
    /// nothing is left out. Tracks whose first key this is are named on one line instead. At most `limit` lines: the rest
    /// are counted, "and 5 more". Empty when the mark changes nothing (it is drawn hollow).
    /// `changes` works out one key's lines from the key before; the strip passes a cached one
    /// (`KeyChangeCache`), since the comparison is too slow to run for every mark at every redraw.
    func changeSummary(at time: Double, in names: [Track.Name] = Track.Name.allCases,
                       limit: Int = 8, locale: Locale = .autoupdatingCurrent,
                       changes: (Track.Name, _ before: Track.Key, _ key: Track.Key) -> [String]? = { _, _, _ in nil })
                       -> [String] {
        let headed = names.count > 1
        var lines: [String] = [], firsts: [String] = []
        for name in names {
            let keys = track(name).keys
            guard let k = track(name).keyIndex(at: time) else { continue }
            let title = name.rawValue.prefix(1).uppercased() + name.rawValue.dropFirst()
            // Whole turns on the way to the next key (step 38d), said on the key that has them.
            let onward = keys[k].turns != 0 && k + 1 < keys.count ? [Self.turnsLine(keys[k].turns)] : []
            if k == 0 {
                firsts.append(title)
                if onward.isEmpty { continue }
            }
            var found: [String] = []
            if k > 0, track(name).moves(into: k) {
                found = keys[k].scene == keys[k - 1].scene ? []
                    : changes(name, keys[k - 1], keys[k]) ?? name.changes(from: keys[k - 1].scene, to: keys[k].scene, locale: locale)
                if keys[k - 1].turns != 0 { found.insert(Self.turnsLine(keys[k - 1].turns, arriving: true), at: 0) }
                if found.isEmpty { found = ["Changes too small to show"] }
            }
            found += onward
            guard !found.isEmpty else { continue }
            if headed {
                lines.append("\(title):")
                lines += found.map { "   \($0)" }
            } else {
                lines += found
            }
        }
        // The first keys on one line, ahead of the changes.
        if !firsts.isEmpty {
            lines.insert(!headed ? "First key: where this track starts"
                         : firsts.count == Track.Name.allCases.count ? "First key of every track"
                         : "First key: \(firsts.joined(separator: ", "))", at: 0)
        }
        guard lines.count > limit else { return lines }
        // A track's heading is never the last line kept, with none of its changes under it.
        var kept = limit - 1
        if headed, lines[kept - 1].hasSuffix(":"), !lines[kept - 1].hasPrefix(" ") { kept -= 1 }
        return Array(lines.prefix(kept)) + ["and \(lines.count - kept) more"]
    }
}
