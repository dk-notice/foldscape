/// The inspector's eight tabs, two rows of four at the top of the panel, ordered from the object
/// out to the finished picture (step 12c; four from step 22c; six since step 68c, which gave the
/// surroundings and the picture's finishing tabs of their own; eight since step 70a, which split
/// Shape into Fractal and Transform and took Color out of Surface, to make room for the tab
/// redesigns that follow). Which one is showing is a viewing choice, remembered across launches
/// (`WorkspaceState.inspectorTab`).
nonisolated enum InspectorTab: String, CaseIterable, Sendable {
    /// "color", not "colour": the raw value is the control channel's word for the tab, which
    /// follows what the tab says on screen.
    case fractal, transform, colour = "color", surface, light, world, camera, post

    /// How many tabs share a row of the tab bar.
    static let perRow = 4

    /// The tab a remembered choice or a control command names. "shape" is the tab step 70a
    /// split into Fractal and Transform: it comes back as Fractal, the tab that kept its first
    /// section. "look" is the tab before step 22c split it into Surface and Light: Surface.
    init?(named name: String) {
        switch name {
        case "shape": self = .fractal
        case "look": self = .surface
        default: self.init(rawValue: name)
        }
    }

    /// The tab a remembered choice names: Fractal when there is none or it names no tab.
    init(remembered: String?) {
        self = InspectorTab(named: remembered ?? "") ?? .fractal
    }

    var name: String {
        switch self {
        case .fractal: "Fractal"
        case .transform: "Transform"
        case .colour: "Color"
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
        case .fractal: "cube"
        case .transform: "arrow.up.and.down.and.arrow.left.and.right"
        case .colour: "paintpalette"
        case .surface: "square.3.layers.3d"
        case .light: "sun.max"
        case .world: "mountain.2"
        case .camera: "camera"
        case .post: "slider.horizontal.3"
        }
    }

    /// What the tab holds, for its tooltip, as it reads after the tab's name and a colon.
    var contents: String {
        switch self {
        case .fractal: "fractal, base shape, folds, detail iterations"
        case .transform: "fold transforms, warps, 4D slice, cutout, placement"
        case .colour: "gradient, palettes, color source and range, top color"
        case .surface: "material, finish, texture, light through, mask, emission, cut face"
        case .light: "lights, sky"
        case .world: "backdrop, fog, ground"
        case .camera: "camera, lens"
        case .post: "exposure, tone, grading, bloom, film effects"
        }
    }

    /// What Mutate and Variations change from this tab: the scope its settings belong to, both
    /// halves of a split tab sharing one (step 70a). Nil where there is no Mutate bar: Mutate
    /// Light leaves fog and the ground alone, and nothing mutates the camera or the picture.
    var mutationScope: Mutation.Scope? {
        switch self {
        case .fractal, .transform: .shape
        case .colour, .surface: .surface
        case .light: .light
        case .world, .camera, .post: nil
        }
    }

    /// The fractal's settings whose rows are on Transform (Fold Transforms, Space Warp, 4D
    /// Slice, Cutout); its others are on Fractal. A section's heading lists the same names in
    /// its `marks:`, and `InspectorMarkTests.everySectionIsOnOneTab` fails when a section's
    /// marks fall on both sides.
    static let fractalSettingsOnTransform: Set<Substring> = [
        "postTransform", "rotationStep", "foldsTwice", "midFoldSplit", "rotateBetweenFolds",
        "shiftBetweenFolds", "preTransform", "warp", "slice4D", "cutout",
    ]

    /// The material's settings whose rows are on Color (the Color section's); its others,
    /// Finish's and Cut Face's, are on Surface.
    static let materialSettingsOnColour: Set<Substring> = [
        "gradientColours", "gradientEmissions", "gradientCount", "gradientPositions",
        "gradientMidpoints", "gradientCurve", "gradientSource",
        "gradientSourceMorph", "gradientClamp", "gradientMin", "gradientMax", "gradientRepeat",
        "gradientOffset", "top", "slopeAmount", "slopeAngle",
    ]

    /// The lighting's settings whose rows are on World (the Backdrop section's, step 71-2);
    /// its others on the Sky track are on Light.
    static let backdropSettings: Set<Substring> = [
        "separateBackground", "backgroundBrightness", "backgroundHorizon", "backgroundZenith",
        "backgroundRadial", "backgroundRadialSize",
    ]

    /// The tab holding the row of a saved-value path in `SettingName`'s form ("camera.yaw",
    /// "lights[1].colour", "fog"). It goes by the setting, not its timeline track: the Sky track
    /// holds the sky (Light) and also the backdrop, fog and the ground (World), the Shape track both Fractal
    /// and Transform, the Surface track both Color and Surface. A path that names the whole
    /// fractal or material goes to the first of its two tabs. Nil for a path that names no
    /// setting.
    static func showing(_ path: String) -> InspectorTab? {
        guard let track = TrackSetting.track(of: path) else { return nil }
        let names = path.split(whereSeparator: { $0 == "." || $0 == "[" })
        let setting = names.first ?? "", part = names.dropFirst().first ?? ""
        return switch track {
        case .placement: .transform
        case .shape: fractalSettingsOnTransform.contains(part) ? .transform : .fractal
        case .surface: materialSettingsOnColour.contains(part) ? .colour : .surface
        case .lights: .light
        case .sky: setting == "fog" || setting == "ground" || backdropSettings.contains(setting) ? .world : .light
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
