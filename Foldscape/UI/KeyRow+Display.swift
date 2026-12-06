import Foundation

/// How the timeline's rows of keys (`KeyRow`: All keys, a lane, or one track of an opened lane,
/// steps 38a and 40a) appear on screen: names for labels, tooltips and undo.
extension KeyRow {
    /// The row's label.
    var title: String {
        switch self {
        case .allKeys: "All keys"
        case .lane(let lane): lane.title
        case .track(let name): name.title
        }
    }

    /// What one of its keys is called: "Camera key", "Placement key", or plain "Key".
    var keyName: String { self == .allKeys ? "Key" : "\(title) key" }

    var addKeyName: String { self == .allKeys ? "Add Key" : "Add \(title) Key" }

    /// Undo's name and the row's menu item for removing all its keys.
    var clearName: String {
        switch self {
        case .allKeys: "Clear Keys"
        case .lane(let lane): "Clear \(lane.title) Lane"
        case .track(let name): "Clear \(name.title) Track"
        }
    }

    /// The inspector tab a click on one of its keys opens (step 38c): the lane's own, nothing
    /// for All keys, which leaves the tab alone.
    var inspectorTab: InspectorTab? {
        switch self {
        case .allKeys: nil
        case .lane(let lane): lane.inspectorTab
        case .track(let name): Lane.showing(name).inspectorTab
        }
    }

    /// What its keys hold, for tooltips.
    var contents: String {
        switch self {
        case .allKeys: "the whole scene"
        case .lane(let lane): lane.contents
        case .track(let name): name.contents
        }
    }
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

extension Track.Name {
    /// On screen: a track row's label (step 40a), the mixer's weights and its note on the picture.
    var title: String {
        switch self {
        case .camera: "Camera"
        case .placement: "Placement"
        case .shape: "Shape"
        case .surface: "Surface"
        case .lights: "Lights"
        case .sky: "Sky"
        case .lens: "Lens"
        case .post: "Post"
        }
    }

    /// What its keys hold, for a track row's tooltips and the mixer's weights.
    var contents: String {
        switch self {
        case .camera: "the camera"
        case .placement: "where the shape sits: position, turn and size"
        case .shape: "the fractal, base shape, fold planes and transforms"
        case .surface: "color and finish"
        case .lights: "the sun and extra lights"
        case .sky: "the sky, halo, fog, bounces and ground"
        case .lens: "the lens"
        case .post: "post, glow and grade"
        }
    }
}
