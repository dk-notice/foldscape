import Foundation

/// The shape the window's picture is held to (step 74): a ratio of width to height, upright or
/// on its side, or `free` to fill whatever room the panels leave. A viewing choice, remembered
/// across launches and never saved in a scene file (`ViewportState.aspectLock`): opening
/// someone's preset must not change the frame every trial is judged in.
///
/// The field of view is vertical, so the picture's height always shows the same part of the
/// scene: a wider shape shows more at the sides, a narrower one less.
nonisolated struct AspectLock: Equatable, Sendable {
    /// The shapes on offer, square to wide, each named by its long side first. The raw values
    /// are what the preferences keep.
    enum Shape: String, CaseIterable, Sendable {
        case free
        case square = "1:1"
        case fiveByFour = "5:4"
        case fourByThree = "4:3"
        case threeByTwo = "3:2"
        case sixteenByTen = "16:10"
        case sixteenByNine = "16:9"
        case cinema = "2.39:1"
        case iPhone
        case custom

        /// Long side and short side, for the shapes that have fixed ones.
        fileprivate var sides: (long: Double, short: Double)? {
            switch self {
            case .free, .custom: nil
            case .square: (1, 1)
            case .fiveByFour: (5, 4)
            case .fourByThree: (4, 3)
            case .threeByTwo: (3, 2)
            case .sixteenByTen: (16, 10)
            case .sixteenByNine: (16, 9)
            // Also an ultrawide monitor's 3440 × 1440 (2.389:1), so "21:9" has no entry of its own.
            case .cinema: (2.39, 1)
            // An iPhone's screen since the X: 1320 × 2868 on a 16 Pro Max is 9:19.55.
            case .iPhone: (19.5, 9)
            }
        }
    }

    var shape = Shape.free
    /// Whether the long side stands upright. Kept when the shape changes, so a portrait `16:9`
    /// becomes a portrait `3:2`; it means nothing for `free` and the square.
    var isPortrait = false
    /// The two numbers of the Custom shape as they were typed, in no order: which one is the
    /// width follows `isPortrait`, like every other shape. They are never rewritten to fit the
    /// limit below: the boxes are filled one at a time, and a half-typed `16 : 1` cut down to
    /// `4 : 1` would make `4 : 9` of the `9` typed next.
    private(set) var customSides = CustomSides()

    struct CustomSides: Equatable, Sendable {
        var long = 2.0
        var short = 1.0
    }

    /// What a custom side may be: wide enough for a pixel size (`1920 : 1080`).
    static let customSideRange = 0.1...100_000.0
    /// How far from square a custom frame goes, whatever its numbers say: the range Frame Shape
    /// and the Mutate probes measure in (`Renderer.safeAspect`), so no frame outruns it
    /// (`AspectLockTests`).
    static let longestCustomRatio = 4.0

    /// Whether the flip does anything for this shape.
    var canFlip: Bool {
        switch shape {
        case .free, .square: false
        case .custom: customSides.long != customSides.short
        default: true
        }
    }

    /// Long side over short side, 1 or more; nil for `free`.
    private var longOverShortSide: Double? {
        switch shape {
        case .free: nil
        case .custom: min(customSides.long / customSides.short, Self.longestCustomRatio)
        default: shape.sides.map { $0.long / $0.short }
        }
    }

    /// Width over height of the picture, or nil when it fills the room it has.
    var ratio: Double? {
        guard let longOverShortSide else { return nil }
        return isPortrait ? 1 / longOverShortSide : longOverShortSide
    }

    /// Picks a shape. The iPhone's is a portrait screen, so choosing it stands the frame
    /// upright; every other shape keeps the way the frame was turned.
    mutating func choose(_ newShape: Shape) {
        if newShape == .iPhone, shape != .iPhone { isPortrait = true }
        shape = newShape
    }

    /// Sets the Custom shape as typed, width then height: `4 : 5` is a portrait frame. A number
    /// outside `customSideRange` is brought into it. The numbers are kept as typed even when
    /// they are further from square than `longestCustomRatio`; the frame (`ratio`) stops there.
    mutating func setCustom(width: Double, height: Double) {
        let range = Self.customSideRange
        func usable(_ side: Double) -> Double {
            side.isFinite ? min(max(side, range.lowerBound), range.upperBound) : 1
        }
        let (width, height) = (usable(width), usable(height))
        customSides = CustomSides(long: max(width, height), short: min(width, height))
        if width != height { isPortrait = width < height }
    }

    /// The Custom shape's numbers as shown and typed: width, then height.
    var customWidth: Double { isPortrait ? customSides.short : customSides.long }
    var customHeight: Double { isPortrait ? customSides.long : customSides.short }

    /// The shape's name in a menu, turned the way the frame is: `16:9` upright reads `9:16`.
    func name(of shape: Shape) -> String {
        func turned(_ long: String, _ short: String) -> String {
            isPortrait ? "\(short):\(long)" : "\(long):\(short)"
        }
        switch shape {
        case .free: return "Free"
        case .square: return "1:1 (Square)"
        case .fiveByFour: return turned("5", "4")
        case .fourByThree: return turned("4", "3")
        case .threeByTwo: return turned("3", "2")
        case .sixteenByTen: return turned("16", "10")
        case .sixteenByNine: return turned("16", "9")
        case .cinema: return turned("2.39", "1") + " (Cinema)"
        // Choosing it stands the frame upright, so until it is chosen and turned on its side by
        // hand it reads the way it will look.
        case .iPhone: return self.shape == .iPhone && !isPortrait ? "iPhone (19.5:9)" : "iPhone (9:19.5)"
        case .custom: return "Custom (\(Self.sideText(customWidth)):\(Self.sideText(customHeight)))"
        }
    }

    /// The chosen shape in a few characters, turned the way the frame is: `free`, `9:16`,
    /// `2.39:1`, and the Custom shape by its numbers. What the control channel's `state` reports.
    var shortName: String {
        switch shape {
        case .free: return "free"
        case .square: return "1:1"
        case .custom: return "\(Self.sideText(customWidth)):\(Self.sideText(customHeight))"
        default:
            guard let sides = shape.sides else { return shape.rawValue }
            let (long, short) = (Self.sideText(sides.long), Self.sideText(sides.short))
            return isPortrait ? "\(short):\(long)" : "\(long):\(short)"
        }
    }

    /// A side without a trailing `.0`, and without the float's tail (`2.39`, not `2.3900000001`).
    static func sideText(_ side: Double) -> String {
        let rounded = (side * 1000).rounded() / 1000
        return rounded == rounded.rounded() ? String(Int(rounded)) : String(rounded)
    }

    /// The picture inside an area of the window, in whole pixels: the largest rectangle of this
    /// shape that fits, centered. `free` fills the area. The left and top gaps are whole pixels
    /// too, so the picture never lands between two of them.
    func pictureRect(inAreaOfPixels area: (width: Int, height: Int)) -> (x: Int, y: Int, width: Int, height: Int) {
        guard let ratio, area.width > 0, area.height > 0 else {
            return (0, 0, max(area.width, 0), max(area.height, 0))
        }
        var width = area.width
        var height = area.height
        if Double(area.width) > Double(area.height) * ratio {
            width = min(area.width, max(1, Int((Double(area.height) * ratio).rounded())))
        } else {
            height = min(area.height, max(1, Int((Double(area.width) / ratio).rounded())))
        }
        return ((area.width - width) / 2, (area.height - height) / 2, width, height)
    }

    // MARK: Remembered across launches

    private static let shapeKey = "aspectLockShape"
    private static let portraitKey = "aspectLockPortrait"
    private static let customLongKey = "aspectLockCustomLong"
    private static let customShortKey = "aspectLockCustomShort"

    init() {}

    /// The lock as the preferences hold it; anything missing or unreadable takes its default.
    init(remembered defaults: UserDefaults) {
        if let long = defaults.object(forKey: Self.customLongKey) as? Double,
           let short = defaults.object(forKey: Self.customShortKey) as? Double {
            setCustom(width: long, height: short)
        }
        shape = defaults.string(forKey: Self.shapeKey).flatMap(Shape.init(rawValue:)) ?? .free
        isPortrait = defaults.bool(forKey: Self.portraitKey)
    }

    func remember(in defaults: UserDefaults) {
        defaults.set(shape.rawValue, forKey: Self.shapeKey)
        defaults.set(isPortrait, forKey: Self.portraitKey)
        defaults.set(customSides.long, forKey: Self.customLongKey)
        defaults.set(customSides.short, forKey: Self.customShortKey)
    }
}
