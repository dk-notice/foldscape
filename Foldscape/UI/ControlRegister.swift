import SwiftUI

/// The inspector controls now on screen, for the control channel's `controls`, `press`, `set`
/// and `choose` (step 65c-1). Each control registers its name, how to read its value, and the
/// same closure a click or drag runs, so a scripted press takes the click's own path
/// (`FileMenu.afterEditing`, one undo step) and a disabled control refuses.
///
/// Why a register and not accessibility: from inside the app SwiftUI doesn't hand out its
/// buttons, toggles or sliders through `NSAccessibility` (only the AppKit-backed text boxes and
/// segmented pickers show up), and reading them from outside needs the caller to hold macOS
/// Accessibility permission (`docs/features/control-channel.md`, Decisions).
///
/// Only an app launched with `--control` has one (`AppState.controlRegister`); without it the
/// rows register nothing. It is not observed: a row writes its entry while SwiftUI builds it.
@MainActor final class ControlRegister {
    struct Entry {
        /// The `InspectorSection` the control is in; empty for the tab bar and Mutate bar.
        var section = ""
        let name: String
        let kind: Kind
        var isEnabled = true

        /// "Section/Name", or the name alone outside a section.
        var fullName: String { section.isEmpty ? name : "\(section)/\(name)" }
    }

    enum Kind {
        /// `value` is what a button shows about itself ("on", "selected"), if anything.
        case button(value: String?, press: () -> Void)
        case toggle(isOn: Bool, set: (Bool) -> Void)
        /// In the units the row shows (percent, degrees).
        case number(value: Double, set: (Double) -> Void)
        /// Linear light, as the scene stores it. `openEditor` toggles the swatch's popover on `press`.
        case colour(value: SIMD3<Double>, set: (SIMD3<Double>) -> Void, openEditor: (() -> Void)? = nil)
        case choice(options: [ControlOption], current: String?)

        var word: String {
            switch self {
            case .button: "button"
            case .toggle: "toggle"
            case .number: "number"
            case .colour: "color"
            case .choice: "menu"
            }
        }
    }

    /// The coordinate space the rows' places are measured in: the inspector's scrolling
    /// content, so scrolling moves nothing.
    nonisolated static let rowsSpace = "ControlRegister.rows"

    private var entries: [UUID: Entry] = [:]
    /// Where each control sits, for listing them as they read on screen.
    private var places: [UUID: Place] = [:]

    struct Place {
        /// True for a control in the scrolling rows; the tab bar's come first, popovers last.
        let isInRows: Bool
        var isInPopover = false
        let origin: CGPoint
    }

    func update(_ id: UUID, _ entry: Entry) {
        entries[id] = entry
    }

    /// Refreshes an entry only if it is still registered, so a closing popover whose section was
    /// already cleared by `removeSection` cannot resurrect stale entries if its body rebuilds
    /// before `.onDisappear` finishes.
    func updateIfPresent(_ id: UUID, _ entry: Entry) {
        if entries[id] != nil {
            entries[id] = entry
        }
    }

    func place(_ id: UUID, _ place: Place) {
        places[id] = place
    }

    func remove(_ id: UUID) {
        entries[id] = nil
        places[id] = nil
    }

    /// Removes every entry registered under `section` (called as soon as a popover begins closing
    /// so its fading-out window never duplicates controls if reopened before `onDisappear`).
    func removeSection(_ section: String) {
        let doomed = entries.filter { $0.value.section == section }.map(\.key)
        doomed.forEach(remove)
    }

    /// Every control showing, as they read on screen: top to bottom, and left to right
    /// along a row.
    var showing: [Entry] {
        func key(_ id: UUID) -> (Int, Double, Double) {
            guard let place = places[id] else { return (3, 0, 0) }
            // Controls on one row differ by a few points in height.
            let group = place.isInPopover ? 2 : (place.isInRows ? 1 : 0)
            return (group, (place.origin.y / 8).rounded(), place.origin.x)
        }
        // A control not placed yet goes last; the name settles a tie, so the order is steady.
        return entries.sorted { a, b in
            let (ka, kb) = (key(a.key), key(b.key))
            return ka != kb ? ka < kb : a.value.fullName < b.value.fullName
        }.map(\.value)
    }

    /// The one control called `name`: "Section/Name", or the name alone when only one control
    /// showing has it. Case doesn't matter.
    func find(_ name: String) throws -> Entry {
        let all = showing
        func matching(_ wanted: String) -> [Entry] {
            wanted.contains("/")
                ? all.filter { $0.fullName.lowercased() == wanted }
                : all.filter { $0.name.lowercased() == wanted }
        }
        var matches = matching(name.lowercased())
        // A name from before a control was relabelled or moved still finds it.
        if matches.isEmpty, let renamed = Self.olderNames[name.lowercased()] {
            matches = matching(renamed)
        }
        switch matches.count {
        case 1:
            return matches[0]
        case 0:
            throw ControlError("no control named '\(name)' is showing (try 'controls')")
        default:
            let names = matches.map { "'\($0.fullName)'" }.joined(separator: ", ")
            throw ControlError("'\(name)' names \(matches.count) controls: \(names)")
        }
    }

    /// Names scripts may still use, each with the control's name now, both in lower case.
    /// Step 70-2a split the Surface tab's Finish section in five and relabelled rows of it
    /// (the saved keys didn't change), so every name a Finish row had is here, with and without
    /// its section; step 71-1 did the same to the Light tab's Sky section, whose Backdrop
    /// part step 71-2 moved to World under the same names. A control that is gone (the Satin
    /// button) has no entry.
    static let olderNames: [String: String] = {
        var names: [String: String] = [:]
        /// A row that was "Finish/<old>", and alone under that name.
        func moved(_ old: String, to new: String) {
            names["finish/\(old)"] = new
            names[old] = new
        }
        // Step 71-1 split the Light tab's Sky section in four (Mood, Sky Light, Backdrop,
        // Global) and put its rows on tiles. A row that kept its label is still found by the
        // bare name; the three relabelled ones are listed bare too.
        for (old, new) in ["sky brightness": "sky light/brightness",
                           "separate backdrop": "backdrop/enable backdrop",
                           "backdrop brightness": "backdrop/brightness"] {
            names["sky/\(old)"] = new
            names[old] = new
        }
        for kept in ["halo", "halo size", "reset", "sky horizon", "sky zenith"] {
            names["sky/\(kept)"] = "sky light/\(kept)"
        }
        for kept in ["backdrop horizon", "backdrop zenith"] { names["sky/\(kept)"] = "backdrop/\(kept)" }
        names["sky/sky section"] = "sky light/sky light section"
        names["sky section"] = "sky light/sky light section"
        for kept in ["emissive multiplier", "bounces"] { names["sky/\(kept)"] = "global/\(kept)" }
        for kept in ["pure black", "charcoal", "rim lit", "golden hour", "warm", "neutral", "cool"] {
            names["sky/\(kept)"] = "mood/\(kept)"
        }
        // Step 72-2 split the Post tab's one section in six and put its rows on tiles. Every
        // row kept its label, so the bare name still finds it; Post's own Reset is gone (each
        // section has one), and the Tone Curve group and its Reset became that section's.
        for (section, rows) in ["tone": ["exposure", "tone map"],
                                "grade": ["grade", "lift", "gamma", "gain"],
                                "tone curve": ["curve", "blacks", "shadows", "midtones", "highlights", "whites"],
                                "bloom": ["bloom", "threshold", "radius"],
                                "optics": ["lens distortion", "vignette", "chromatic aberration", "depth aberration"],
                                "grain": ["grain"]] {
            for row in rows {
                names["post/\(row)"] = "\(section)/\(row)"
                // The picked channel is in a Grade or Tone Curve tile's name.
                guard section == "grade" && row != "grade" || section == "tone curve" && row != "curve" else { continue }
                for channel in ["red", "green", "blue"] {
                    names["post/\(row) \(channel)"] = "\(section)/\(row) \(channel)"
                }
            }
        }
        names["post/tone curve group"] = "tone curve/tone curve section"
        names["tone curve group"] = "tone curve/tone curve section"
        names["post/reset curve"] = "tone curve/reset"
        names["reset curve"] = "tone curve/reset"
        names["post/post section"] = "tone/tone section"
        names["post section"] = "tone/tone section"
        // Step 70-2b relabelled Cutout's link.
        names["cutout/edit cut face material"] = "cutout/edit cut face in surface"
        names["edit cut face material"] = "cutout/edit cut face in surface"
        moved("micro-bump", to: "texture/amount")
        moved("bump size", to: "texture/size")
        moved("bump pattern", to: "texture/pattern")
        moved("sheen roughness", to: "finish/sheen width")
        moved("translucency", to: "light through/backlight")
        moved("edge depth", to: "light through/backlight/depth")
        moved("translucency color", to: "light through/backlight/backlight color")
        moved("transmission", to: "light through/glass")
        moved("glass depth", to: "light through/glass/absorption depth")
        moved("scatter depth", to: "light through/subsurface/depth")
        moved("emission driver color", to: "emission/glow color")
        moved("brushed metal", to: "material/metal material")
        moved("car paint", to: "material/coated metal")
        // These kept their labels and changed section only, so the bare name still finds them.
        names["finish/ior"] = "light through/glass/ior"
        names["finish/subsurface"] = "light through/subsurface"
        names["finish/subsurface color"] = "light through/subsurface/subsurface color"
        names["finish/chalk"] = "material/chalk"
        names["finish/glazed ceramic"] = "material/glazed ceramic"
        names["finish/emission driver"] = "emission/emission driver"
        for part in ["min", "max", "low", "high"] {
            names["finish/emission driver/\(part)"] = "emission/\(part)"
            // Material Drivers became Material Mask's Own Pattern group in step 70e-1.
            for driver in ["roughness", "metal", "coat"] {
                names["finish/\(driver) driver/\(part)"] = "material mask/\(driver)/\(part)"
                names["material drivers/\(driver)/\(part)"] = "material mask/\(driver)/\(part)"
            }
        }
        for driver in ["roughness", "metal", "coat"] {
            names["finish/\(driver) driver"] = "material mask/\(driver) driver"
            names["material drivers/\(driver) driver"] = "material mask/\(driver) driver"
        }
        return names
    }()

    /// One line per control: `Section/Name<TAB>kind<TAB>value<TAB>enabled|disabled`, a menu's
    /// items after its value.
    var listing: String {
        let lines = showing.map { entry in
            var fields = [entry.fullName, entry.kind.word, Self.valueText(entry.kind),
                          entry.isEnabled ? "enabled" : "disabled"]
            if case .choice(let options, _) = entry.kind {
                fields.append("items: " + options.map(\.title).joined(separator: " | "))
            }
            return fields.joined(separator: "\t")
        }
        return lines.isEmpty ? "ok no controls showing (is the inspector open?)" : lines.joined(separator: "\n")
    }

    static func valueText(_ kind: Kind) -> String {
        switch kind {
        case .button(let value, _): value ?? "-"
        case .toggle(let isOn, _): isOn ? "on" : "off"
        case .number(let value, _): number(value)
        case .colour(let value, _, _): "\(number(value.x)) \(number(value.y)) \(number(value.z))"
        case .choice(_, let current): current ?? "-"
        }
    }

    /// Up to six decimals, without an exponent or trailing zeros, whatever the Mac's region.
    static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...6)).grouping(.never).locale(Locale(identifier: "en_US_POSIX")))
    }
}

extension EnvironmentValues {
    /// Where the inspector's controls register; nil unless launched with `--control`.
    @Entry var controlRegister: ControlRegister? = nil
    /// The `InspectorSection` a control is in, for its full name.
    @Entry var controlSection = ""
    /// True inside the inspector's scrolling rows (`ControlRegister.rowsSpace`).
    @Entry var controlIsInRows = false
    /// True inside an inspector popover (`Palettes`, `Tune Gradient`, or a color swatch editor).
    @Entry var controlIsInPopover = false
}
