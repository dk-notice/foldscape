/// The inspector's four tabs, Xcode-style icons at the top of the panel (step 12c; four since
/// step 22c, ordered from the object out to the viewer). Which one is showing is a viewing
/// choice, remembered across launches (`AppState.inspectorTab`).
enum InspectorTab: String, CaseIterable {
    case shape, surface, light, camera

    /// The tab a remembered choice names. "look" is the tab before step 22c split it into
    /// Surface and Light: it comes back as Surface, the tab that kept its first section.
    init(remembered: String?) {
        self = remembered == "look" ? .surface : InspectorTab(rawValue: remembered ?? "") ?? .shape
    }

    var name: String {
        switch self {
        case .shape: "Shape"
        case .surface: "Surface"
        case .light: "Light"
        case .camera: "Camera"
        }
    }

    /// The tracks whose settings it shows: the lanes' tabs (`Lane.inspectorTab`), so Lens and
    /// Post are on Camera.
    var tracks: [Track.Name] {
        Track.Name.allCases.filter { Lane.showing($0).inspectorTab == self }
    }

    /// The SF Symbol on the tab.
    var symbol: String {
        switch self {
        case .shape: "cube"
        case .surface: "paintpalette"
        case .light: "sun.max"
        case .camera: "camera"
        }
    }

    /// What the tab holds, for its tooltip.
    var contents: String {
        switch self {
        case .shape: "Placement, fractal, base shape, fold planes, transforms"
        case .surface: "Color, finish"
        case .light: "Lights, sky, ground, fog"
        case .camera: "Camera, lens, post, glow"
        }
    }
}
