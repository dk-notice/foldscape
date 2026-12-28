import SwiftUI

// The controls that sign up with the `ControlRegister` while they are on screen: every button,
// toggle, stepper, picker and menu in the inspector is one of these (`InspectorControlTests`), so
// the control channel can work it by name. (Slider rows and color swatches register inside
// `SliderRow` and `ColourSwatch`.)

/// One item of a pop-up menu or picker: its title and what choosing it does. The menu's own
/// items and the control channel's `choose` run the same `pick`.
struct ControlOption {
    let title: String
    let pick: () -> Void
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
        /// An SF Symbol shown in place of the title (a segment too narrow for a word). The
        /// title stays the item's name for VoiceOver and the control channel.
        var symbol: String? = nil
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
                if let symbol = item.symbol {
                    Image(systemName: symbol).accessibilityLabel(item.title).help(item.help ?? item.title).tag(item.value)
                } else if let help = item.help {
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
