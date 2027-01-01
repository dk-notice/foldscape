import Foundation

/// The composition guides laid over the window's picture (step 76): which are chosen, whether
/// they are shown, and where each one's lines and areas fall. A viewing choice like the aspect
/// lock, remembered across launches and never saved in a scene file
/// (`ViewportState.compositionGuides`). The renderer never sees it: the guides are drawn by the
/// window over the picture (`CompositionGuidesOverlay`), so no saved image or video has them.
///
/// Places are fractions of the picture: `x` from its left edge, `y` from its top, both 0…1.
nonisolated struct CompositionGuides: Equatable, Sendable {
    /// The guides on offer, in the menu's order. The raw values are what the preferences keep
    /// and what the control channel's `state` reports.
    enum Guide: String, CaseIterable, Sendable {
        case thirds
        case goldenRatio = "golden-ratio"
        case diagonals
        case centerCross = "center-cross"
        case lockScreenClock = "lock-screen-clock"
        case reelsSafeArea = "reels-safe-area"

        var name: String {
            switch self {
            case .thirds: "Thirds"
            case .goldenRatio: "Golden Ratio"
            case .diagonals: "Diagonals"
            case .centerCross: "Center Cross"
            case .lockScreenClock: "Lock Screen Clock"
            case .reelsSafeArea: "Reels Safe Area"
            }
        }

        /// Width over height of the one frame a guide belongs to, or nil for a guide that suits
        /// any frame. The two with a shape mark what a phone's own screen furniture covers
        /// there, which means nothing in another frame.
        var frameRatio: Double? {
            switch self {
            case .thirds, .goldenRatio, .diagonals, .centerCross: nil
            case .lockScreenClock: 9 / 19.5
            case .reelsSafeArea: 9.0 / 16
            }
        }
    }

    /// Whether the chosen guides are drawn: one switch hides them all and keeps the choice.
    private(set) var isShown = true
    private(set) var chosen: Set<Guide> = []

    /// Whether a guide can be drawn in a picture of this shape (`ratio` is width over height,
    /// nil for a free picture). A Custom lock typed as the same shape counts (`1080 : 1920`).
    static func isOffered(_ guide: Guide, ratio: Double?) -> Bool {
        guard let frameRatio = guide.frameRatio else { return true }
        guard let ratio else { return false }
        return ExportSizes.isSameShape(ratio, frameRatio)
    }

    /// The guides drawn in a picture of this shape, in the menu's order: the chosen ones, while
    /// shown, that the shape offers. A phone's guide that is chosen stays chosen under another
    /// shape and comes back with its own.
    func drawn(ratio: Double?) -> [Guide] {
        guard isShown else { return [] }
        return Guide.allCases.filter { chosen.contains($0) && Self.isOffered($0, ratio: ratio) }
    }

    /// Ticks or unticks one guide. Ticking one shows the guides: a tick that drew nothing
    /// because they were hidden would look broken.
    mutating func set(_ guide: Guide, on: Bool) {
        if on {
            chosen.insert(guide)
            isShown = true
        } else {
            chosen.remove(guide)
        }
    }

    /// Shows or hides the chosen guides in a picture of this shape. Shown with nothing to draw
    /// there (none chosen, or only a phone's guide in another frame), Thirds is chosen too, so
    /// the switch always puts something on the picture.
    mutating func show(_ shown: Bool, ratio: Double?) {
        isShown = shown
        if shown, drawn(ratio: ratio).isEmpty { chosen.insert(.thirds) }
    }

    /// What `state` reports: the guides drawn in a picture of this shape, or `none`.
    func shortName(ratio: Double?) -> String {
        let names = drawn(ratio: ratio).map(\.rawValue)
        return names.isEmpty ? "none" : names.joined(separator: ",")
    }

    // MARK: Where the guides fall

    struct Line: Equatable, Sendable {
        var fromX: Double, fromY: Double, toX: Double, toY: Double
    }

    /// A part of the picture something else will cover, with what covers it.
    struct CoveredArea: Equatable, Sendable {
        var x: Double, y: Double, width: Double, height: Double
        var label: String
    }

    /// The smaller part of a length cut in the golden ratio: 1 / φ², about 0.382.
    static let goldenCut = 2 / (3 + 5.0.squareRoot())
    /// Half the center cross's arm span, as a fraction of the picture's short side.
    static let centerCrossArm = 0.03

    /// The lines of a guide in a picture `ratio` wide for its height. Only the center cross
    /// needs the ratio: its arms are the same length on screen both ways.
    static func lines(of guide: Guide, ratio: Double) -> [Line] {
        func grid(_ cut: Double) -> [Line] {
            [cut, 1 - cut].flatMap { at in
                [Line(fromX: at, fromY: 0, toX: at, toY: 1), Line(fromX: 0, fromY: at, toX: 1, toY: at)]
            }
        }
        switch guide {
        case .thirds:
            return grid(1.0 / 3)
        case .goldenRatio:
            return grid(goldenCut)
        case .diagonals:
            return [Line(fromX: 0, fromY: 0, toX: 1, toY: 1), Line(fromX: 0, fromY: 1, toX: 1, toY: 0)]
        case .centerCross:
            let ratio = ratio.isFinite && ratio > 0 ? ratio : 1
            let armX = centerCrossArm * min(1, 1 / ratio)
            let armY = centerCrossArm * min(1, ratio)
            return [Line(fromX: 0.5 - armX, fromY: 0.5, toX: 0.5 + armX, toY: 0.5),
                    Line(fromX: 0.5, fromY: 0.5 - armY, toX: 0.5, toY: 0.5 + armY)]
        case .lockScreenClock, .reelsSafeArea:
            return []
        }
    }

    /// The parts of the picture a phone covers, for the two guides that mark them.
    ///
    /// Neither maker publishes these numbers; both are approximate (`docs/features/
    /// composition-guides.md`, Known limits).
    /// - Lock Screen: the date and the clock at its default size, and the strip at the bottom
    ///   with the flashlight and camera buttons and the Home bar. Estimated from the layout of
    ///   an iPhone's Lock Screen, not measured on a device; since iOS 26 the clock can be
    ///   stretched taller than this.
    /// - Reels: the top 250 and bottom 250 of 1920 pixels, where the app's own header,
    ///   caption and buttons sit. What is left, 1080 × 1420, is also close to the `3:4` middle
    ///   (1080 × 1440) a Reel's cover is cropped to on a profile grid.
    static func coveredAreas(of guide: Guide) -> [CoveredArea] {
        switch guide {
        case .lockScreenClock:
            return [CoveredArea(x: 0.1, y: 0.115, width: 0.8, height: 0.175, label: "Clock"),
                    CoveredArea(x: 0, y: 0.865, width: 1, height: 0.135, label: "Buttons")]
        case .reelsSafeArea:
            let band = 250.0 / 1920
            return [CoveredArea(x: 0, y: 0, width: 1, height: band, label: "Covered by the app"),
                    CoveredArea(x: 0, y: 1 - band, width: 1, height: band, label: "Covered by the app")]
        case .thirds, .goldenRatio, .diagonals, .centerCross:
            return []
        }
    }

    // MARK: Remembered across launches

    private static let shownKey = "compositionGuidesShown"
    private static let chosenKey = "compositionGuides"

    init() {}

    /// The guides as the preferences hold them; anything missing or unreadable takes its
    /// default, and a name this version doesn't know is left out.
    init(remembered defaults: UserDefaults) {
        if let shown = defaults.object(forKey: Self.shownKey) as? Bool { isShown = shown }
        chosen = Set((defaults.stringArray(forKey: Self.chosenKey) ?? []).compactMap(Guide.init(rawValue:)))
    }

    func remember(in defaults: UserDefaults) {
        defaults.set(isShown, forKey: Self.shownKey)
        defaults.set(Guide.allCases.filter(chosen.contains).map(\.rawValue), forKey: Self.chosenKey)
    }
}
