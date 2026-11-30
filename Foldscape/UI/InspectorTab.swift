/// The inspector's three tabs, Xcode-style icons at the top of the panel (step 12c). Which one
/// is showing is a viewing choice, remembered across launches (`AppState.inspectorTab`).
enum InspectorTab: String, CaseIterable {
    case shape, look, camera

    var name: String {
        switch self {
        case .shape: "Shape"
        case .look: "Look"
        case .camera: "Camera"
        }
    }

    /// The SF Symbol on the tab.
    var symbol: String {
        switch self {
        case .shape: "cube"
        case .look: "paintpalette"
        case .camera: "camera"
        }
    }

    /// What the tab holds, for its tooltip.
    var contents: String {
        switch self {
        case .shape: "Fractal, base shape, fold planes, transforms"
        case .look: "Material, light, post"
        case .camera: "Camera, lens"
        }
    }
}
