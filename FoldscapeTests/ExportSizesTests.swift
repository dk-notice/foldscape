import Foundation
import Testing
@testable import Foldscape

/// The sizes the export dialogs offer under an aspect lock (step 75).
@Suite(.tags(.model))
nonisolated struct ExportSizesTests {
    private typealias Size = FinalRenderSettings.Size

    /// Every lock the menus can make: each shape both ways up, and a Custom one at its limit.
    private static var locks: [AspectLock] {
        var locks = [AspectLock()]
        for shape in AspectLock.Shape.allCases where shape != .free && shape != .custom {
            for portrait in [false, true] {
                var lock = AspectLock()
                lock.choose(shape)
                lock.isPortrait = portrait
                locks.append(lock)
            }
        }
        for (width, height) in [(7.0, 5.0), (1.0, 40.0), (40.0, 1.0)] {
            var lock = AspectLock()
            lock.choose(.custom)
            lock.setCustom(width: width, height: height)
            locks.append(lock)
        }
        return locks
    }

    private static func pixels(_ size: Size) -> SIMD2<Int>? {
        if case .fixed(let width, let height, _) = size { return SIMD2(width, height) }
        return nil
    }

    private static func shape(_ pixels: SIMD2<Int>) -> Double { Double(pixels.x) / Double(pixels.y) }

    @Test func everySizeOfTheLockedShapeHasThatShapeAndRendersAsLabelled() throws {
        for lock in Self.locks {
            for use in [ExportSizes.Use.still, .video] {
                let sizes = ExportSizes(lock: lock, for: use)
                let label: Comment = "\(lock.shortName), \(use)"
                #expect(!sizes.inShape.isEmpty, label)
                // The menu's tags must differ, and no two entries may be the same picture.
                #expect(Set(sizes.all).count == sizes.all.count, label)
                let fixed = try (sizes.inShape + sizes.otherShapes).map { try #require(Self.pixels($0)) }
                #expect(Set(fixed).count == fixed.count, label)

                for size in sizes.inShape {
                    let pixels = try #require(Self.pixels(size))
                    #expect(ExportSizes.isSameShape(Self.shape(pixels), lock.ratio ?? 16.0 / 9.0), "\(pixels) under \(label)")
                    // What is rendered is what the menu says: nothing shrunk to the GPU's
                    // limit, and for a video nothing rounded to an even side.
                    var still = FinalRenderSettings()
                    still.size = size
                    #expect(still.pixelSize(window: SIMD2(800, 600)) == pixels, "\(pixels) under \(label)")
                    var video = VideoRenderSettings()
                    video.size = size
                    #expect(video.pixelSize(window: SIMD2(800, 600)) == pixels, "\(pixels) under \(label)")
                    // Draft: half size rounds an odd half down, and the shape must survive it.
                    video.halfSize = true
                    let half = video.pixelSize(window: SIMD2(800, 600))
                    #expect(half.x % 2 == 0 && half.y % 2 == 0, "\(pixels) under \(label)")
                    #expect(ExportSizes.isSameShape(Self.shape(half), Self.shape(pixels)), "\(pixels) halved under \(label)")
                }
            }
        }
    }

    @Test func eachDestinationIsOfferedUnderItsOwnShapeAndAmongTheOthersElsewhere() throws {
        // The lock someone composing for each destination would choose.
        let homes: [(name: String, shape: AspectLock.Shape, portrait: Bool)] = [
            ("iPhone Wallpaper", .iPhone, true), ("Instagram Portrait", .fiveByFour, true),
            ("Instagram Grid", .fourByThree, true), ("Reels", .sixteenByNine, true),
            ("MacBook", .sixteenByTen, false), ("Ultrawide", .cinema, false),
        ]
        #expect(Set(homes.map(\.name)) == Set(ExportSizes.destinations.map(\.name)))
        for destination in ExportSizes.destinations {
            let home = try #require(homes.first { $0.name == destination.name })
            let size = Size.fixed(width: destination.width, height: destination.height, name: destination.name)
            var lock = AspectLock()
            #expect(ExportSizes(lock: lock, for: .still).otherShapes.contains(size), "\(destination.name), no lock")
            lock.choose(home.shape)
            lock.isPortrait = home.portrait
            for use in [ExportSizes.Use.still, .video] {
                let sizes = ExportSizes(lock: lock, for: use)
                #expect(sizes.inShape.contains(size) && !sizes.otherShapes.contains(size), "\(destination.name)")
            }
            // Turned the other way it is another shape.
            lock.isPortrait.toggle()
            let turned = ExportSizes(lock: lock, for: .video)
            #expect(turned.otherShapes.contains(size) && !turned.inShape.contains(size), "\(destination.name), turned")

            // A video of it needs no rounding and fits the strictest movie encoder.
            var video = VideoRenderSettings()
            video.size = size
            video.format = .h264
            let pixels = video.pixelSize(window: SIMD2(800, 600))
            #expect(pixels == SIMD2(destination.width, destination.height), "\(destination.name)")
            #expect(video.movieSideLimit(exceededBy: pixels) == nil, "\(destination.name)")
        }
        // A Custom lock typed as a destination's pixel size finds it too.
        var custom = AspectLock()
        custom.choose(.custom)
        custom.setCustom(width: 1080, height: 1350)
        #expect(ExportSizes(lock: custom, for: .still).inShape.contains(.fixed(width: 1080, height: 1350, name: "Instagram Portrait")))
    }

    /// With no lock the menus offer what they did before the lock existed; `video start`'s
    /// `size=hd` reads its names from this list.
    @Test func noLockOffersTheSixteenByNineSizes() {
        #expect(ExportSizes(lock: AspectLock(), for: .still).inShape == [
            .fixed(width: 1920, height: 1080, name: "HD"), .fixed(width: 3840, height: 2160, name: "4K"),
            .fixed(width: 7680, height: 4320, name: "8K"),
        ])
        #expect(ExportSizes(lock: AspectLock(), for: .video).inShape == [
            .fixed(width: 1280, height: 720, name: "720p"), .fixed(width: 1920, height: 1080, name: "HD"),
            .fixed(width: 3840, height: 2160, name: "4K"),
        ])
    }

    /// The dialogs remember the last size; one the menu no longer offers must not stay chosen
    /// unseen.
    @Test func aRememberedSizeTheMenuNoLongerOffersSettlesToWindowSize() {
        var lock = AspectLock()
        let hd = Size.fixed(width: 1920, height: 1080, name: "HD")
        let reels = Size.fixed(width: 1080, height: 1920, name: "Reels")
        #expect(ExportSizes(lock: lock, for: .video).settled(hd) == hd)
        lock.choose(.fourByThree)
        let sizes = ExportSizes(lock: lock, for: .video)
        #expect(sizes.settled(hd) == .window(scale: 1))
        // A destination, Custom and the window's sizes are offered under every lock.
        #expect(sizes.settled(reels) == reels)
        #expect(sizes.settled(.custom) == .custom)
        #expect(sizes.settled(.window(scale: 2)) == .window(scale: 2))
    }
}
