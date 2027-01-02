import Foundation

/// A light's tools that work by a click in the picture (step 82): with one switched on in the
/// Light tab, a click on the surface aims the picked light's beam there, places its bulb off
/// the surface there, or puts its highlight there (`AppState+LightClick`). Drags still do what
/// the Move picker says. Which one is on is a viewing choice (`ViewportState.lightClickTool`).
nonisolated enum LightClickTool: String, CaseIterable, Sendable {
    case aim, place, highlight

    /// The button's title.
    var name: String {
        switch self {
        case .aim: "Aim"
        case .place: "Place"
        case .highlight: "Highlight"
        }
    }

    /// The button's name for the control channel, and for VoiceOver.
    var controlName: String { "\(name) in Picture" }

    /// The undo step a click records.
    var actionName: String {
        switch self {
        case .aim: "Aim Light"
        case .place: "Place Light"
        case .highlight: "Place Highlight"
        }
    }

    /// Whether the tool does anything for `light`. Aim and Place need a bulb with a place of
    /// its own; a highlight can be put anywhere by any light but a headlight, which rides on
    /// the camera.
    func works(on light: Light) -> Bool {
        switch self {
        case .aim, .place: light.kind == .local
        case .highlight: light.kind != .headlight
        }
    }

    /// What a click says when the picked light is not one the tool works on.
    var needs: String {
        switch self {
        case .aim: "Aim works on a Local light"
        case .place: "Place works on a Local light"
        case .highlight: "A headlight rides on the camera: pick another light"
        }
    }

    var help: String {
        switch self {
        case .aim:
            "Aim in the picture: while on, a click on the surface points this light's beam at that spot. Drags still do what Move says. Press Escape or click again to switch off."
        case .place:
            "Place in the picture: while on, a click on the surface puts the bulb off the surface there, facing it, Fixed in the world and aimed at the spot. Distance to Aim then moves it nearer or farther. Press Escape or click again to switch off."
        case .highlight:
            "Highlight in the picture: while on, a click on the surface moves this light so its reflection toward the camera lands on that spot. Press Escape or click again to switch off."
        }
    }
}
