import Foundation

/// How the timeline's lanes (`Lane`, step 38a) appear on screen: names for labels, tooltips and
/// undo, and nil standing for the All keys row.
extension Optional where Wrapped == Lane {
    /// A lane's tracks, or every track for nil (the All keys row).
    var tracks: [Track.Name] { self?.tracks ?? Track.Name.allCases }
}

extension Lane {
    /// On screen: the lane's label and undo names.
    var title: String {
        switch self {
        case .camera: "Camera"
        case .shape: "Shape"
        case .surface: "Surface"
        case .light: "Light"
        case .look: "Look"
        }
    }

    /// The inspector tab a click on one of its keys opens (step 38c): its own, and Camera for
    /// Look, whose lens and post settings are on the Camera tab.
    var inspectorTab: InspectorTab {
        switch self {
        case .camera, .look: .camera
        case .shape: .shape
        case .surface: .surface
        case .light: .light
        }
    }

    /// What its keys hold, for tooltips.
    var contents: String {
        switch self {
        case .camera: "the camera"
        case .shape: "the shape and its placement"
        case .surface: "color and finish"
        case .light: "the sun, extra lights, sky, fog and ground"
        case .look: "lens and post"
        }
    }
}
