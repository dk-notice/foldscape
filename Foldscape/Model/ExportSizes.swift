import Foundation

/// The sizes the Render Final Image and Render Video dialogs offer (step 75), in the groups
/// of their Size menu (Custom comes last). They follow the aspect lock: what was composed in a locked frame
/// can be rendered in that shape at a standard size, or at the pixel size of the place it is
/// meant for (`destinations`).
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct ExportSizes: Equatable {
    typealias Size = FinalRenderSettings.Size

    /// The window's picture and its multiples. They follow the lock by themselves: the window's
    /// picture already has the locked shape.
    let window: [Size]
    /// Sizes of the locked shape, small to large; with no lock, of `16:9`.
    let inShape: [Size]
    /// The destinations of any other shape. Rendering one shows more or less at the sides than
    /// the window does.
    let otherShapes: [Size]

    /// Every choice, in the menu's order.
    var all: [Size] { window + inShape + otherShapes + [.custom] }

    /// `size` if the menu still offers it, else Window size. The dialogs remember the last
    /// size, and a size of one shape leaves the menu when the lock changes to another.
    func settled(_ size: Size) -> Size { all.contains(size) ? size : .window(scale: 1) }

    enum Use {
        case still
        case video
    }

    /// A place a picture is made for, with its pixel size.
    struct Destination: Equatable {
        let name: String
        let width: Int
        let height: Int
    }

    /// Where the pixel sizes come from:
    /// - iPhone Wallpaper: the screen of an iPhone 16 Pro Max and 17 Pro Max (Apple's tech specs).
    /// - Instagram: 1080 wide; `4:5` is the tallest post in the feed, `3:4` the shape of the
    ///   profile grid since 2025 (owner, 2026-12-31). Reels are `9:16`.
    /// - MacBook: the `16:10` part of a 16-inch MacBook Pro's 3456 × 2234 screen (Apple's tech
    ///   specs), below the menu bar's strip beside the notch. No MacBook screen with a notch is
    ///   `16:10` as a whole; macOS scales a wallpaper to fill.
    /// - Ultrawide: a 3440 × 1440 monitor, the lock's `2.39:1`.
    static let destinations = [
        Destination(name: "iPhone Wallpaper", width: 1320, height: 2868),
        Destination(name: "Instagram Portrait", width: 1080, height: 1350),
        Destination(name: "Instagram Grid", width: 1080, height: 1440),
        Destination(name: "Reels", width: 1080, height: 1920),
        Destination(name: "MacBook", width: 3456, height: 2160),
        Destination(name: "Ultrawide", width: 3440, height: 1440),
    ]

    /// The names of the `16:9` sizes a size of the locked shape may land on.
    private static let standardNames = [
        SIMD2(1280, 720): "720p", SIMD2(1920, 1080): "HD",
        SIMD2(3840, 2160): "4K", SIMD2(7680, 4320): "8K",
    ]

    /// How far a destination's shape may be from the lock's and still count as that shape: the
    /// iPhone's screen is 9 : 19.55 against the lock's 9 : 19.5, the ultrawide monitor 2.389 : 1
    /// against 2.39 : 1. The nearest two shapes of the lock's list are 6 % apart.
    static let sameShapeTolerance = 0.01

    static func isSameShape(_ a: Double, _ b: Double) -> Bool {
        abs(a / b - 1) <= sameShapeTolerance
    }

    init(lock: AspectLock, for use: Use) {
        window = (use == .still ? [1, 2, 3, 4] : [1, 2]).map { Size.window(scale: $0) }

        // One rule for every shape, Custom included: the short side is a standard height and
        // the long side follows the ratio, to the nearest even pixel (video encoders need even
        // sides). For `16:9` that gives HD, 4K and 8K exactly.
        let ratio = lock.ratio ?? 16.0 / 9.0
        let shortSides = use == .still ? [1080, 2160, 4320] : [720, 1080, 2160]
        var sized: [Size] = shortSides.compactMap { short in
            let long = Int((Double(short) * max(ratio, 1 / ratio) / 2).rounded()) * 2
            // A size the GPU can't make would be shrunk when rendered, and its label would lie.
            guard long <= FinalRenderSettings.sideRange.upperBound else { return nil }
            let pixels = ratio >= 1 ? SIMD2(long, short) : SIMD2(short, long)
            if Self.destinations.contains(where: { $0.width == pixels.x && $0.height == pixels.y }) {
                return nil  // listed under the destination's name below
            }
            return .fixed(width: pixels.x, height: pixels.y, name: Self.standardNames[pixels] ?? lock.shortName)
        }
        var others: [Size] = []
        for destination in Self.destinations {
            let size = Size.fixed(width: destination.width, height: destination.height, name: destination.name)
            let shape = Double(destination.width) / Double(destination.height)
            if lock.ratio != nil, Self.isSameShape(shape, ratio) { sized.append(size) } else { others.append(size) }
        }
        inShape = sized.sorted { Self.pixelCount($0) < Self.pixelCount($1) }
        otherShapes = others
    }

    private static func pixelCount(_ size: Size) -> Int {
        if case .fixed(let width, let height, _) = size { return width * height }
        return 0
    }
}
