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
        for id in doomed {
            entries[id] = nil
            places[id] = nil
        }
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
        let wanted = name.lowercased()
        let all = showing
        let matches = wanted.contains("/")
            ? all.filter { $0.fullName.lowercased() == wanted }
            : all.filter { $0.name.lowercased() == wanted }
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

/// One item of a pop-up menu or picker: its title and what choosing it does. The menu's own
/// items and the control channel's `choose` run the same `pick`.
struct ControlOption {
    let title: String
    let pick: () -> Void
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

/// Keeps one control's entry in the register while its view is on screen.
private struct RegisteredControl: ViewModifier {
    let name: String
    let kind: ControlRegister.Kind
    @Environment(\.controlRegister) private var register
    @Environment(\.controlSection) private var section
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlIsInRows) private var isInRows
    @Environment(\.controlIsInPopover) private var isInPopover
    @State private var id = UUID()
    /// Whether the view is on screen. A class, so setting it redraws nothing.
    @State private var screen = Screen()

    private final class Screen {
        var isOn = false
    }

    func body(content: Content) -> some View {
        if let register {
            let entry = ControlRegister.Entry(section: section, name: name, kind: kind, isEnabled: isEnabled)
            // The closures hold what the row showed when it was built (a light's index, a
            // checkbox's state), so each rebuild replaces the entry if it is still registered.
            // `updateIfPresent` ensures a closing popover cleared by `removeSection` cannot
            // resurrect entries while fading out. The register isn't observed, so this redraws nothing.
            let _ = screen.isOn ? register.updateIfPresent(id, entry) : ()
            content
                .onAppear {
                    screen.isOn = true
                    register.update(id, entry)
                }
                .onDisappear {
                    screen.isOn = false
                    register.remove(id)
                }
                .onGeometryChange(for: CGPoint.self) { [isInRows] geometry in
                    geometry.frame(in: isInRows ? .named(ControlRegister.rowsSpace) : .global).origin
                } action: { [isInRows, isInPopover] origin in
                    register.place(id, .init(isInRows: isInRows, isInPopover: isInPopover, origin: origin))
                }
        } else {
            content
        }
    }
}

extension View {
    /// Registers this view as the control `name` (`ControlRegister`). Goes inside any
    /// `.disabled`, which it reads from the environment.
    func control(_ name: String, _ kind: ControlRegister.Kind) -> some View {
        modifier(RegisteredControl(name: name, kind: kind))
    }
}

/// A button that registers itself (`ControlRegister`): every inspector button is one
/// (`InspectorControlTests`). `name` is how the control channel calls it. `value` says what a
/// selected-style button shows; a button that is really an on/off switch gives `isOn` instead
/// and is a toggle to the control channel, which presses it only to change its state.
struct ControlButton<Label: View>: View {
    let name: String
    var value: String? = nil
    var isOn: Bool? = nil
    var role: ButtonRole? = nil
    let action: () -> Void
    @ViewBuilder let label: () -> Label

    init(_ name: String, value: String? = nil, isOn: Bool? = nil, role: ButtonRole? = nil,
         action: @escaping () -> Void, @ViewBuilder label: @escaping () -> Label) {
        self.name = name
        self.value = value
        self.isOn = isOn
        self.role = role
        self.action = action
        self.label = label
    }

    var body: some View {
        Button(role: role, action: action, label: label)
            .control(name, isOn.map { .toggle(isOn: $0, set: { _ in action() }) }
                           ?? .button(value: value, press: action))
    }
}

extension ControlButton where Label == Text {
    /// A button whose title is its name.
    init(_ title: String, action: @escaping () -> Void) {
        self.init(title, action: action) { Text(title) }
    }
}

extension ControlButton where Label == SwiftUI.Label<Text, Image> {
    init(_ title: String, systemImage: String, action: @escaping () -> Void) {
        self.init(title, action: action) { SwiftUI.Label(title, systemImage: systemImage) }
    }
}

/// A checkbox that registers itself (`ControlRegister`). `set` is called with the new state.
struct ControlToggle: View {
    let title: String
    let isOn: Bool
    let set: (Bool) -> Void

    var body: some View {
        Toggle(title, isOn: Binding(get: { isOn }, set: set))
            .control(title, .toggle(isOn: isOn, set: set))
    }
}

/// A stepper over a whole number that registers itself as a number (`ControlRegister`); the
/// control channel's value is rounded and kept inside `range`.
struct ControlStepper<Label: View>: View {
    let name: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    @ViewBuilder let label: () -> Label

    init(_ name: String, value: Binding<Int>, in range: ClosedRange<Int>,
         @ViewBuilder label: @escaping () -> Label) {
        self.name = name
        self._value = value
        self.range = range
        self.label = label
    }

    var body: some View {
        let binding = $value
        Stepper(value: binding, in: range, label: label)
            .control(name, .number(value: Double(value), set: { [range] number in
                FileMenu.afterEditing {
                    binding.wrappedValue = Int(number.rounded().clamped(to: Double(range.lowerBound)...Double(range.upperBound)))
                }
            }))
    }
}

/// A picker (pop-up menu or segmented) that registers itself and its items
/// (`ControlRegister`): every inspector picker is one (`InspectorControlTests`). An item's
/// `help` is its own tooltip; `startsGroup` puts a divider above it.
struct ControlPicker<Value: Hashable>: View {
    struct Item {
        let title: String
        let value: Value
        var help: String? = nil
        var startsGroup = false
    }

    let name: String
    @Binding var selection: Value
    let items: [Item]

    init(_ name: String, selection: Binding<Value>, items: [Item]) {
        self.name = name
        self._selection = selection
        self.items = items
    }

    /// For a list of values that each have a title.
    init(_ name: String, selection: Binding<Value>, _ values: [Value], title: (Value) -> String) {
        self.init(name, selection: selection, items: values.map { Item(title: title($0), value: $0) })
    }

    /// For a few items written out: `["Endless": .endless, "Disc": .disc]`.
    init(_ name: String, selection: Binding<Value>, _ items: KeyValuePairs<String, Value>) {
        self.init(name, selection: selection, items: items.map { Item(title: $0.key, value: $0.value) })
    }

    var body: some View {
        let binding = $selection
        Picker(name, selection: binding) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                if item.startsGroup { Divider() }
                if let help = item.help {
                    Text(item.title).help(help).tag(item.value)
                } else {
                    Text(item.title).tag(item.value)
                }
            }
        }
        .control(name, .choice(options: items.map { item in
            ControlOption(title: item.title) { binding.wrappedValue = item.value }
        }, current: items.first { $0.value == selection }?.title))
    }
}

/// A pull-down menu of actions that registers itself and its items (`ControlRegister`): every
/// inspector `Menu` is one (`InspectorControlTests`). `title` is what it shows on screen, the
/// current choice where it has one. An item in a submenu is called "Submenu > Item".
struct ControlMenu: View {
    enum Item {
        case option(ControlOption)
        case divider
        case submenu(String, [ControlOption])
    }

    let name: String
    let title: String
    var current: String? = nil
    let items: [Item]

    var body: some View {
        Menu(title) {
            ForEach(items.indices, id: \.self) { index in
                switch items[index] {
                case .option(let option):
                    Button(option.title, action: option.pick)
                case .divider:
                    Divider()
                case .submenu(let title, let options):
                    Menu(title) {
                        ForEach(options.indices, id: \.self) { Button(options[$0].title, action: options[$0].pick) }
                    }
                }
            }
        }
        .control(name, .choice(options: items.flatMap { item -> [ControlOption] in
            switch item {
            case .option(let option): [option]
            case .divider: []
            case .submenu(let title, let options):
                options.map { ControlOption(title: "\(title) > \($0.title)", pick: $0.pick) }
            }
        }, current: current))
    }
}
