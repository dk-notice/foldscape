/// The inspector's six tabs, one row at the top of the panel, ordered from the object out to the
/// finished picture (step 12c; four from step 22c; six since step 68c, which gave the surroundings
/// and the picture's finishing tabs of their own). Which one is showing is a viewing choice,
/// remembered across launches (`WorkspaceState.inspectorTab`).
nonisolated enum InspectorTab: String, CaseIterable, Sendable {
    case shape, surface, light, world, camera, post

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
        case .world: "World"
        case .camera: "Camera"
        case .post: "Post"
        }
    }

    /// The SF Symbol drawn above the name.
    var symbol: String {
        switch self {
        case .shape: "cube"
        case .surface: "paintpalette"
        case .light: "sun.max"
        case .world: "mountain.2"
        case .camera: "camera"
        case .post: "slider.horizontal.3"
        }
    }

    /// What the tab holds, for its tooltip.
    var contents: String {
        switch self {
        case .shape: "Fractal, base shape, folds, transforms, warps, cuts, placement"
        case .surface: "Color, finish, cut face"
        case .light: "Lights, sky"
        case .world: "Fog, ground"
        case .camera: "Camera, lens"
        case .post: "Exposure, tone, grading, bloom, film effects"
        }
    }

    /// The tab holding the row of a saved-value path in `SettingName`'s form ("camera.yaw",
    /// "lights[1].colour", "fog"). It goes by the setting, not its timeline track: the Sky track
    /// holds the sky (Light) and also fog and the ground (World). Nil for a path that names no
    /// setting.
    static func showing(_ path: String) -> InspectorTab? {
        guard let track = TrackSetting.track(of: path) else { return nil }
        let setting = path.prefix { $0 != "." && $0 != "[" }
        return switch track {
        case .placement, .shape: .shape
        case .surface: .surface
        case .lights: .light
        case .sky: setting == "fog" || setting == "ground" ? .world : .light
        case .camera, .lens: .camera
        case .post: .post
        }
    }

    /// The tabs holding the rows of `paths`: which tabs get a dot, given what changes in the clip.
    static func showing(anyOf paths: Set<String>) -> Set<InspectorTab> {
        Set(paths.compactMap(showing))
    }

    /// The tab a click on a key opens, given what the key changes: the row's `own` tab when
    /// the key changes something there (or nothing at all, as a track's first key does),
    /// otherwise the first tab holding what it does change. So a Sky key that only thickens the
    /// fog opens World, and a Look key that only regrades opens Post.
    static func opened(byKeyChanging paths: Set<String>, own: InspectorTab) -> InspectorTab {
        let tabs = showing(anyOf: paths)
        if tabs.isEmpty || tabs.contains(own) { return own }
        return allCases.first(where: tabs.contains) ?? own
    }
}
