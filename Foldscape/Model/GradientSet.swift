import simd

/// A curated 3D-native gradient palette, grouped by mood. Applying one writes its colours,
/// count, emissions, and optional metallic-vein mask into `Material` (`Material.applyGradientSet`),
/// so files store the material values themselves, never the palette's name: a palette can be
/// tweaked after applying it, and two scenes blend colour by colour.
///
/// Every palette is written as screen (sRGB) colours and converted to linear reflectance via
/// `ScreenColour.linear`, kept within restrained 3D reflectance bounds (avoiding crushed black
/// holes and blown-out >0.85 white that floods path-traced crevices with bounced light).
/// `deepPastels` holds the exact default launch gradient (`Material.defaultGradientColours`).
nonisolated struct GradientSet: Equatable {
    enum Mood: String, CaseIterable, Equatable {
        case essentials
        case mineral
        case ceramic
        case organic
        case luminous
        case vivid

        var name: String {
            switch self {
            case .essentials: "Essentials"
            case .mineral: "Mineral & Stone"
            case .ceramic: "Ceramic & Patina"
            case .organic: "Organic & Reef"
            case .luminous: "Luminous / Emissive"
            case .vivid: "Vivid"
            }
        }
    }

    var name: String
    var mood: Mood
    var colours: [SIMD3<Double>]
    /// Optional per-stop emission brightnesses (0 = non-emissive). Plain palettes leave this nil
    /// and clear active gradient emissions when applied so glow never leaks across palettes.
    var emissions: [Double]?
    /// Optional structural source matched to `veins` (e.g. `.crease` for metallic veins or
    /// `.curvature` for patinated ridges). When set, applying the palette switches
    /// `Material.gradientSource` so color stops and the mask's band align immediately.
    var gradientSource: Material.GradientSource?
    /// Optional metal accent (e.g. metallic crease veins in matte stone, or bronze ridges over
    /// matte patina in the hollows).
    var veins: Veins?

    /// A palette's metal accent: a Material Mask. Until step 70e-1 it was a Roughness and a
    /// Metal driver with slightly different ranges (`before`, kept so that a scene saved with
    /// them can still be told as a palette's veins); now one band, at the Metal driver's range
    /// (the edge of the metal is what shows). It sets the accent only: the surface around the
    /// veins keeps the scene's own finish, so trying a vein palette and then a plain one
    /// leaves the Finish section as it was.
    nonisolated struct Veins: Equatable {
        var mask: MaterialMask
        /// The two drivers this palette set before the mask.
        var before: (roughness: MaterialDriver, metal: MaterialDriver)

        static func == (a: Veins, b: Veins) -> Bool {
            a.mask == b.mask && a.before.roughness == b.before.roughness && a.before.metal == b.before.metal
        }

        /// Metal where `source` runs from `from` (none) to `to` (all of it). `roughnessFrom`
        /// and `baseRoughness` are only what the old Roughness driver held.
        init(_ source: Material.GradientSource, from: Double, to: Double, roughnessFrom: Double,
             baseRoughness: Double, roughness: Double, metal: Double = 1) {
            before = (MaterialDriver(source: source, rangeMin: roughnessFrom, rangeMax: to, low: baseRoughness, high: roughness),
                      MaterialDriver(source: source, rangeMin: from, rangeMax: to, low: 0, high: metal))
            mask = MaterialMask()
            mask.source = source
            (mask.position, mask.width, mask.feather) = MaterialMask.band(source: source, rangeMin: from, rangeMax: to)
            mask.roughness = roughness
            mask.metal = metal
        }
    }

    var hasEmission: Bool { emissions?.contains { $0 > 0 } ?? false }
    var hasMetallicVeins: Bool { veins != nil }

    /// What else this palette sets beyond its colors, for the Palette Library's name strip.
    var extrasSummary: String? {
        var parts: [String] = []
        if hasEmission { parts.append("glow") }
        if let source = gradientSource { parts.append(source.name) }
        if hasMetallicVeins { parts.append("Roughness & Metal") }
        guard !parts.isEmpty else { return nil }
        return "Also sets " + parts.joined(separator: ", ")
    }

    // MARK: Essentials

    static let graphite = GradientSet(
        name: "Graphite", mood: .essentials,
        screen: [[0.18, 0.19, 0.21], [0.40, 0.41, 0.43], [0.64, 0.65, 0.66], [0.83, 0.83, 0.82]])
    static let blueHour = GradientSet(
        name: "Blue Hour", mood: .essentials,
        screen: [[0.14, 0.20, 0.34], [0.24, 0.38, 0.56], [0.50, 0.64, 0.78], [0.78, 0.83, 0.86]])
    static let carmine = GradientSet(
        name: "Carmine", mood: .essentials,
        screen: [[0.84, 0.81, 0.75], [0.68, 0.14, 0.18], [0.84, 0.81, 0.75]])

    // MARK: Mineral & Stone

    static let travertine = GradientSet(
        name: "Travertine", mood: .mineral,
        screen: [[0.34, 0.28, 0.23], [0.58, 0.49, 0.39], [0.78, 0.72, 0.62], [0.64, 0.56, 0.46]])
    static let basaltGold = GradientSet(
        name: "Basalt & Gold", mood: .mineral,
        screen: [[0.82, 0.66, 0.28], [0.18, 0.20, 0.22], [0.30, 0.33, 0.36], [0.24, 0.26, 0.29]],
        gradientSource: .crease,
        veins: Veins(.crease, from: 0.18, to: 0.04, roughnessFrom: 0.20, baseRoughness: 0.88, roughness: 0.20))
    static let jadeite = GradientSet(
        name: "Jadeite", mood: .mineral,
        screen: [[0.14, 0.30, 0.26], [0.26, 0.52, 0.44], [0.58, 0.72, 0.63], [0.20, 0.40, 0.35]])
    static let redrock = GradientSet(
        name: "Redrock", mood: .mineral,
        screen: [[0.36, 0.16, 0.12], [0.66, 0.32, 0.20], [0.80, 0.56, 0.36], [0.50, 0.26, 0.18]])
    static let earth = GradientSet(
        name: "Earth", mood: .mineral,
        screen: [[0.70, 0.25, 0.14], [0.85, 0.60, 0.20], [0.35, 0.50, 0.25], [0.25, 0.38, 0.58]])

    // MARK: Ceramic & Patina

    static let celadon = GradientSet(
        name: "Celadon", mood: .ceramic,
        screen: [[0.46, 0.56, 0.52], [0.68, 0.76, 0.71], [0.82, 0.84, 0.79], [0.58, 0.66, 0.61]])
    static let kintsugi = GradientSet(
        name: "Kintsugi", mood: .ceramic,
        screen: [[0.86, 0.70, 0.30], [0.16, 0.18, 0.24], [0.24, 0.27, 0.34], [0.78, 0.76, 0.72]],
        gradientSource: .crease,
        veins: Veins(.crease, from: 0.18, to: 0.04, roughnessFrom: 0.20, baseRoughness: 0.48, roughness: 0.16))
    static let verdigris = GradientSet(
        name: "Verdigris", mood: .ceramic,
        screen: [[0.22, 0.48, 0.44], [0.46, 0.68, 0.62], [0.28, 0.19, 0.14], [0.44, 0.28, 0.18]],
        gradientSource: .curvature,
        veins: Veins(.curvature, from: 0.42, to: 0.78, roughnessFrom: 0.35, baseRoughness: 0.88, roughness: 0.36, metal: 0.88))
    static let terracotta = GradientSet(
        name: "Terracotta", mood: .ceramic,
        screen: [[0.42, 0.20, 0.14], [0.70, 0.36, 0.24], [0.82, 0.64, 0.48], [0.58, 0.32, 0.22]])

    // MARK: Organic & Reef

    static let brainCoral = GradientSet(
        name: "Brain Coral", mood: .organic,
        screen: [[0.32, 0.24, 0.28], [0.76, 0.42, 0.36], [0.86, 0.74, 0.62], [0.56, 0.36, 0.34]])
    static let deepKelp = GradientSet(
        name: "Deep Kelp", mood: .organic,
        screen: [[0.14, 0.24, 0.26], [0.22, 0.44, 0.38], [0.52, 0.62, 0.34], [0.20, 0.34, 0.32]])
    static let nacre = GradientSet(
        name: "Nacre", mood: .organic,
        screen: [[0.56, 0.62, 0.68], [0.78, 0.74, 0.78], [0.72, 0.80, 0.76], [0.84, 0.80, 0.74]])
    static let lichenBone = GradientSet(
        name: "Lichen & Bone", mood: .organic,
        screen: [[0.28, 0.30, 0.24], [0.54, 0.60, 0.42], [0.82, 0.79, 0.72], [0.66, 0.66, 0.56]])

    // MARK: Luminous / Emissive

    static let magmaCore = GradientSet(
        name: "Magma Core", mood: .luminous,
        screen: [[0.90, 0.44, 0.14], [0.52, 0.18, 0.12], [0.20, 0.19, 0.21], [0.30, 0.26, 0.26]],
        emissions: [6.0, 1.2, 0, 0])
    static let bioluminescence = GradientSet(
        name: "Bioluminescence", mood: .luminous,
        screen: [[0.20, 0.82, 0.76], [0.14, 0.36, 0.46], [0.16, 0.20, 0.28], [0.22, 0.28, 0.38]],
        emissions: [5.5, 0.8, 0, 0])
    static let amberCavity = GradientSet(
        name: "Amber Cavity", mood: .luminous,
        screen: [[0.88, 0.64, 0.22], [0.46, 0.30, 0.18], [0.24, 0.22, 0.22], [0.62, 0.54, 0.44]],
        emissions: [4.5, 0.5, 0, 0])
    static let violetForge = GradientSet(
        name: "Violet Forge", mood: .luminous,
        screen: [[0.78, 0.34, 0.84], [0.34, 0.20, 0.44], [0.18, 0.19, 0.24], [0.32, 0.30, 0.38]],
        emissions: [5.0, 0.6, 0, 0])

    // MARK: Vivid

    /// The default launch look (`Material.defaultGradientColours`); numbers kept exact.
    static let deepPastels = GradientSet(
        name: "Deep Pastels", mood: .vivid,
        screen: [[0.41, 0.00, 0.47], [0.66, 0.36, 0.48], [0.30, 0.59, 0.29],
                 [0.44, 0.47, 0.69], [0.64, 0.44, 0.68]])
    static let geode = GradientSet(
        name: "Geode", mood: .vivid,
        screen: [[0.72, 0.36, 0.56], [0.12, 0.20, 0.36], [0.80, 0.58, 0.20]])
    static let kaleido = GradientSet(
        name: "Kaleido", mood: .vivid,
        screen: [[0.70, 0.12, 0.45], [0.12, 0.55, 0.52], [0.82, 0.60, 0.16],
                 [0.14, 0.18, 0.44], [0.84, 0.78, 0.64]])
    static let orchid = GradientSet(
        name: "Orchid", mood: .vivid,
        screen: [[0.86, 0.80, 0.78], [0.70, 0.20, 0.56], [0.28, 0.12, 0.40], [0.76, 0.56, 0.24]])

    static let all: [GradientSet] = [
        // Essentials
        graphite, blueHour, carmine,
        // Mineral & Stone
        travertine, basaltGold, jadeite, redrock, earth,
        // Ceramic & Patina
        celadon, kintsugi, verdigris, terracotta,
        // Organic & Reef
        brainCoral, deepKelp, nacre, lichenBone,
        // Luminous / Emissive
        magmaCore, bioluminescence, amberCavity, violetForge,
        // Vivid
        deepPastels, geode, kaleido, orchid,
    ]

    static func sets(in mood: Mood) -> [GradientSet] {
        all.filter { $0.mood == mood }
    }

    /// The built-in palette whose colors match `material`'s active stops, or `nil` once edited.
    static func matching(_ material: Material) -> GradientSet? {
        all.first { material.matchesGradient($0) }
    }

    /// Index of the neighboring palette in a `columns`-wide grid (`delta` = ±1 for left/right,
    /// ±`columns` for up/down), or `nil` when already at the edge.
    static func neighborIndex(from index: Int, by delta: Int, count: Int = all.count) -> Int? {
        let next = index + delta
        return (0..<count).contains(next) ? next : nil
    }

    /// The same step in the Palette Library's whole list: the user's `savedCount` palettes in
    /// rows of their own, then the built-in ones (step 70d). Indexes count the saved palettes
    /// first. The saved palettes' last row may be short: a step that lands in its gap goes on to
    /// the first built-in palette when it was a step right, and to the last saved one otherwise.
    static func neighborIndex(from index: Int, by delta: Int, savedCount: Int, columns: Int,
                              builtInCount: Int = all.count) -> Int? {
        // Places in a grid where the saved palettes' last row is filled out with gaps.
        let builtInStart = (savedCount + columns - 1) / columns * columns
        let place = index < savedCount ? index : builtInStart + (index - savedCount)
        guard var next = neighborIndex(from: place, by: delta, count: builtInStart + builtInCount) else { return nil }
        if (savedCount..<builtInStart).contains(next) {
            next = delta == 1 ? builtInStart : savedCount - 1
        }
        return next < savedCount ? next : savedCount + (next - builtInStart)
    }

    init(name: String, mood: Mood, screen: [SIMD3<Double>],
         emissions: [Double]? = nil,
         gradientSource: Material.GradientSource? = nil,
         veins: Veins? = nil) {
        self.name = name
        self.mood = mood
        colours = screen.map(ScreenColour.linear)
        self.emissions = emissions
        self.gradientSource = gradientSource
        self.veins = veins
    }
}

nonisolated extension Material {
    /// Uses `colours` as the gradient: the first ones replace the gradient colours, the rest keep
    /// theirs (for when the count goes up again), spacing active stops evenly for the current
    /// Wrap/Clamp mode with neutral midpoints and a Smooth curve. Two to eight colours; others are
    /// cut or ignored.
    mutating func applyGradient(_ colours: [SIMD3<Double>]) {
        guard colours.count >= Self.gradientCountRange.lowerBound else { return }
        var material = clamped()
        for (index, colour) in colours.prefix(Self.gradientColourCount).enumerated() {
            material.gradientColours[index] = colour.clampedComponents(to: Self.colourRange)
        }
        material.gradientCount = min(colours.count, Self.gradientCountRange.upperBound)
        let even = Self.defaultGradientPositions(count: material.gradientCount, isClamped: material.gradientClamp)
        for index in 0..<material.gradientCount {
            material.gradientPositions[index] = even[index]
            material.gradientMidpoints[index] = 0.5
        }
        material.gradientCurve = .smooth
        self = material
    }

    /// Uses `colours` as the gradient and keeps where colors land (Colors Only, step 70c): the
    /// Curve stays, and so do the stops' positions and midpoints when there are as many stops as
    /// before. With another number of stops there is no placement to keep, and they are spaced
    /// evenly as `applyGradient` does.
    mutating func recolourGradient(_ colours: [SIMD3<Double>]) {
        let before = clamped()
        applyGradient(colours)
        gradientCurve = before.gradientCurve
        if gradientCount == before.gradientCount {
            gradientPositions = before.gradientPositions
            gradientMidpoints = before.gradientMidpoints
        }
    }

    /// Applies a curated `GradientSet`: writes its colours and count, sets or clears gradient
    /// emissions (so glow never leaks onto a plain palette), aligns `gradientSource` when the
    /// palette specifies one, and sets its metallic veins or clears another palette's.
    /// With `coloursOnly` (the Palette Library's Colors Only, step 70c) it writes the colours and
    /// nothing else (`recolourGradient`): stop glow, the source and the mask stay as they are.
    mutating func applyGradientSet(_ set: GradientSet, coloursOnly: Bool = false) {
        guard !coloursOnly else { return recolourGradient(set.colours) }
        applyGradient(set.colours)
        var emissions = Array(repeating: 0.0, count: Self.gradientColourCount)
        if let setEmissions = set.emissions {
            for (index, value) in setEmissions.prefix(Self.gradientColourCount).enumerated() {
                emissions[index] = value.clamped(to: Self.emissionRange)
            }
        }
        gradientEmissions = emissions
        if let source = set.gradientSource {
            gradientSource = source
            gradientSourceMorph = nil
        }
        if let veins = set.veins {
            // The veins replace whatever varied Roughness and Metal before, as the drivers did.
            roughnessDriver.source = nil
            metalDriver.source = nil
            mask = veins.mask
            // The palette's accent has no say on Coat or texture: the band keeps the surface's.
            mask.coat = coat
            mask.bump = bump
        } else {
            removePaletteVeins()
        }
    }

    /// Whether the mask is one a palette put there (its band and metal, whatever the Coat and
    /// texture).
    var hasPaletteVeins: Bool {
        guard mask.isEnabled else { return false }
        return GradientSet.all.contains { set in
            guard var theirs = set.veins?.mask else { return false }
            theirs.coat = mask.coat
            theirs.bump = mask.bump
            return theirs == mask
        }
    }

    /// What a plain palette does to a vein palette's metal: takes it away again, so veins never
    /// leak across palettes, and leaves a mask or an own pattern made by hand. In a scene
    /// saved before the mask the veins are still the palette's two drivers (their ranges
    /// differ, so they didn't open as a mask): those go too.
    mutating func removePaletteVeins() {
        if hasPaletteVeins { mask.source = nil }
        if GradientSet.all.contains(where: {
            $0.veins.map { $0.before.roughness == roughnessDriver && $0.before.metal == metalDriver } ?? false
        }) {
            roughnessDriver = .defaultRoughness
            metalDriver = .defaultMetal
        }
    }

    /// Whether this material's active gradient colors match `set` (tolerating save/load rounding).
    func matchesGradient(_ set: GradientSet) -> Bool {
        matchesGradient(colours: set.colours)
    }

    func matchesGradient(colours: [SIMD3<Double>]) -> Bool {
        let material = clamped()
        guard material.gradientCount == colours.count else { return false }
        return zip(material.gradientColours.prefix(material.gradientCount), colours).allSatisfy { a, b in
            abs(a.x - b.x) < 1e-5 && abs(a.y - b.y) < 1e-5 && abs(a.z - b.z) < 1e-5
        }
    }
}
