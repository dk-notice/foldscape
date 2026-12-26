import SwiftUI

/// The functions every inspector section builds its rows with: a scene value as a binding, a
/// number row, a labelled row, a checkbox, a color swatch, a quick chip. Scene edits go through
/// `AppState.set`, so they can be undone, and a drag is one undo step (`drag(_:)`); camera edits
/// write the camera directly (the camera isn't undoable, see `AppState`). The number tile
/// (`scrubField`, step 68b) replaces the number rows section by section through Batch E.
extension Inspector {
    /// Cached default scene for slider modified-dot comparisons and double-click resets.
    static let defaultScene = SceneModel()

    /// One scene value as a binding: a change goes through `clamp`, then `AppState.set`, so it
    /// can be undone.
    func sceneValue<Value>(_ keyPath: WritableKeyPath<SceneModel, Value>, actionName: String,
                           clamp: @escaping (Value) -> Value = { $0 }) -> Binding<Value> {
        Binding(get: { state.scene[keyPath: keyPath] },
                set: { state.set(keyPath, to: clamp($0), actionName: actionName) })
    }

    /// One scene number as a slider row, clamped to `range`, with the bar `bar` (one of
    /// `InspectorBars.swift` where the range sheets render it). `percent` shows a fraction ×100.
    /// The undo name is "Change <label>" unless one is given (rows sharing one name, like the
    /// three axes of a rotation). `help` is the row's tooltip (`SliderRow.help`).
    func numberRow(_ label: String, _ keyPath: WritableKeyPath<SceneModel, Double>,
                   range: ClosedRange<Double>, bar: SliderTravel, percent: Bool = false, unit: String = "",
                   format: FloatingPointFormatStyle<Double>? = nil, actionName: String? = nil,
                   help: String) -> some View {
        let actionName = actionName ?? "Change \(label)"
        let rawDefault = Self.defaultScene[keyPath: keyPath]
        let value = sceneValue(keyPath, actionName: actionName) { $0.clamped(to: range) }
        return numberRow(label, value: percent ? Binding(get: { value.wrappedValue * 100 },
                                                         set: { value.wrappedValue = $0 / 100 }) : value,
                         bar: bar, unit: unit, format: format, actionName: actionName,
                         defaultValue: percent ? rawDefault * 100 : rawDefault,
                         onReset: { state.set(keyPath, to: rawDefault, actionName: "Reset \(label)") },
                         help: help)
    }

    /// The same with a bar of its own, over `slider`.
    func numberRow(_ label: String, _ keyPath: WritableKeyPath<SceneModel, Double>,
                   range: ClosedRange<Double>, slider: ClosedRange<Double>,
                   scale: SliderTravel.Scale = .linear, percent: Bool = false, unit: String = "",
                   format: FloatingPointFormatStyle<Double>? = nil, actionName: String? = nil,
                   help: String) -> some View {
        numberRow(label, keyPath, range: range, bar: SliderTravel(range: slider, scale: scale), percent: percent,
                  unit: unit, format: format, actionName: actionName, help: help)
    }

    /// A slider row over any binding (the binding clamps and records the undo step); a drag is
    /// one undo step named `actionName`.
    func numberRow(_ label: String, value: Binding<Double>, bar: SliderTravel, unit: String = "",
                   format: FloatingPointFormatStyle<Double>? = nil, actionName: String,
                   defaultValue: Double? = nil, onReset: (() -> Void)? = nil,
                   help: String) -> some View {
        SliderRow(label: label, value: value, bar: bar, help: help, format: format, unit: unit,
                  defaultValue: defaultValue, onReset: onReset, onDrag: drag(actionName))
    }

    /// One scene number as a tile (`ScrubField`), for a `ScrubFieldRow`: clamped to `range`,
    /// scrubbed over `bar`. `defaultValue` is what Option-click puts back, when that isn't the
    /// default scene's value (a center that follows the symmetry).
    func scrubField(_ label: String, _ keyPath: WritableKeyPath<SceneModel, Double>,
                    range: ClosedRange<Double>, bar: SliderTravel, defaultValue: Double? = nil,
                    scrubPerPoint: Double? = nil, nudgeAmount: Double? = nil,
                    actionName: String? = nil, help: String) -> ScrubField {
        let actionName = actionName ?? "Change \(label)"
        let defaultValue = defaultValue ?? Self.defaultScene[keyPath: keyPath]
        return ScrubField(label: label,
                          value: sceneValue(keyPath, actionName: actionName) { $0.clamped(to: range) },
                          travel: bar, help: help, defaultValue: defaultValue,
                          onReset: { state.set(keyPath, to: defaultValue, actionName: "Reset \(label)") },
                          onDrag: drag(actionName),
                          scrubPerPoint: scrubPerPoint, nudgeAmount: nudgeAmount)
    }

    /// Three rows, "<label> x", "<label> y", "<label> z", for one vector's components, sharing
    /// one tooltip. `mark` is the vector's `SettingName` path; each row is marked by its own axis.
    @ViewBuilder func xyzRows(_ label: String, _ vector: WritableKeyPath<SceneModel, SIMD3<Double>>,
                              range: ClosedRange<Double>, slider: ClosedRange<Double>, unit: String = "",
                              actionName: String? = nil, mark: String, help: String,
                              disabled: (Bool, Bool, Bool) = (false, false, false)) -> some View {
        numberRow("\(label) x", vector.appending(path: \.x), range: range, slider: slider, unit: unit,
                  actionName: actionName, help: help)
            .marked("\(mark)[0]")
            .disabled(disabled.0)
        numberRow("\(label) y", vector.appending(path: \.y), range: range, slider: slider, unit: unit,
                  actionName: actionName, help: help)
            .marked("\(mark)[1]")
            .disabled(disabled.1)
        numberRow("\(label) z", vector.appending(path: \.z), range: range, slider: slider, unit: unit,
                  actionName: actionName, help: help)
            .marked("\(mark)[2]")
            .disabled(disabled.2)
    }

    /// A row with its label in the left column (`InspectorRow`) and `help` as the tooltip of the
    /// whole row, label and control. Every inspector row is built through this (or one of the
    /// row functions above), so none lacks a tooltip (`InspectorHelpTests`). A control in the
    /// row with a `.help` of its own shows that one instead.
    func row<Content: View>(_ label: String, help: String, @ViewBuilder content: () -> Content) -> some View {
        LabeledContent(label, content: content)
            .help(help)
    }

    /// A line of explanation in the right column, which sets nothing and so needs no tooltip.
    func note(_ text: String) -> some View {
        LabeledContent("") {
            Text(text)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.secondary)
        }
    }

    /// A colour swatch for one scene colour, each channel clamped to `range`; `title` names it in
    /// the popover and in undo. `help` is its tooltip, required like a row's: over the swatch the
    /// row's own tooltip doesn't show, so a swatch without one would show just its name.
    func colourSwatch(_ title: String, _ keyPath: WritableKeyPath<SceneModel, SIMD3<Double>>,
                      range: ClosedRange<Double>, help: String) -> some View {
        let actionName = "Change \(title)"
        return ColourSwatch(label: title, colour: state.scene[keyPath: keyPath],
                            set: { state.set(keyPath, to: $0.clampedComponents(to: range), actionName: actionName) },
                            onDrag: drag(actionName), help: help)
    }

    /// A checkbox with its title beside it in the right column, as Xcode lays one out. A click
    /// waits for a half-typed number to be sent first (`FileMenu.afterEditing`), then calls `set`,
    /// which records the undo step.
    func toggleRow(_ title: String, isOn: Bool, help: String,
                   set: @escaping (Bool) -> Void) -> some View {
        LabeledContent("") {
            ControlToggle(title: title, isOn: isOn, set: { on in FileMenu.afterEditing { set(on) } })
                .help(help)
        }
    }

    /// Start and end of a slider or colour drag, so the whole drag is one undo step.
    func drag(_ actionName: String) -> (Bool) -> Void {
        { began in began ? state.beginEditDrag() : state.endEditDrag(actionName: actionName) }
    }

    /// A Shape tab section's Reset: its own part of the fractal back to the defaults (`Fractal.Section`).
    func resetFractal(_ section: Fractal.Section, actionName: String) {
        state.change(\.fractal, actionName: actionName) { $0 = $0.withDefaults(section) }
    }

    /// Shared Darkroom quick-chip label used by Finish presets and Sky moods/colors.
    func quickChipLabel(_ title: String, isSelected: Bool) -> some View {
        Text(title)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .font(.caption.weight(isSelected ? .semibold : .medium))
            .foregroundStyle(isSelected ? .primary : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? AnyShapeStyle(.tint.opacity(0.24)) : AnyShapeStyle(.primary.opacity(0.06)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(isSelected ? AnyShapeStyle(.tint.opacity(0.65)) : AnyShapeStyle(.primary.opacity(0.10)), lineWidth: 1)
            )
            .contentShape(.rect(cornerRadius: 6))
    }

    // MARK: Shared pieces

    static let axisNames = ["x", "y", "z"]

    func vector(_ v: SIMD3<Double>) -> String {
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(3))
        return "(\(v.x.formatted(style)), \(v.y.formatted(style)), \(v.z.formatted(style)))"
    }
}
