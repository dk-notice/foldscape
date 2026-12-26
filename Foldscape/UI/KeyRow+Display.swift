import Foundation

/// How the timeline's rows of keys (`KeyRow`: All keys, a lane, or one track of an opened lane)
/// appear on screen: names for labels, tooltips and undo.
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

    /// The row's kind in a sentence: "track" for one track, "lane" otherwise.
    var kind: String { if case .track = self { "track" } else { "lane" } }

    var addKeyName: String { self == .allKeys ? "Add Key" : "Add \(title) Key" }

    /// Undo's name and the row's menu item for removing all its keys.
    var clearName: String {
        switch self {
        case .allKeys: "Clear Keys"
        case .lane(let lane): "Clear \(lane.title) Lane"
        case .track(let name): "Clear \(name.title) Track"
        }
    }

    /// The inspector tab most of its settings are on: the lane's or track's own (Post and
    /// Placement are on another tab than their lane's), nothing for All keys.
    var inspectorTab: InspectorTab? {
        switch self {
        case .allKeys: nil
        case .lane(let lane): lane.inspectorTab
        case .track(.post): .post
        case .track(.placement): .transform
        case .track(let name): Lane.showing(name).inspectorTab
        }
    }

    /// The inspector tab a click on one of its keys opens, given which of its tracks have a key
    /// there and what those keys change (`InspectorTab.opened`): nothing for All keys, which
    /// leaves the tab alone. A lane's key on one track alone goes by that track's tab, so the
    /// Look lane's first Post key opens Post though it changes nothing yet.
    func inspectorTab(forKeyOn keyed: [Track.Name], changing paths: Set<String>) -> InspectorTab? {
        guard let rowTab = inspectorTab else { return nil }
        let own = keyed.count == 1 ? KeyRow.track(keyed[0]).inspectorTab ?? rowTab : rowTab
        return InspectorTab.opened(byKeyChanging: paths, own: own)
    }

    /// The inspector tab a click on its key at `time` opens.
    func inspectorTab(forKeyAt time: Double, in timeline: Timeline) -> InspectorTab? {
        guard inspectorTab != nil else { return nil }
        let keyed = tracks.filter { timeline.track($0).keyIndex(at: time) != nil }
        return inspectorTab(forKeyOn: keyed, changing: timeline.changedPaths(at: time, in: tracks))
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

    /// The inspector tab its keys open first: its own, Fractal for Shape (its other settings
    /// are on Transform), Surface for Surface (its colors are on Color), and Camera for Look,
    /// whose lens settings are there (its post settings are on Post).
    var inspectorTab: InspectorTab {
        switch self {
        case .camera, .look: .camera
        case .shape: .fractal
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
        case .post: "post and grade"
        }
    }
}
