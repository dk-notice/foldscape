import Foundation
import Testing
@testable import Foldscape

/// The aspect lock (step 74): the shape the window's picture is held to.
@Suite(.tags(.model))
nonisolated struct AspectLockTests {
    @Test func freeFillsTheAreaAndEveryOtherShapeFitsInsideItCentered() throws {
        // Areas wider and taller than every shape, and odd sizes, where rounding shows.
        let areas = [(1600, 900), (900, 1600), (1001, 777), (333, 1999), (5000, 301), (3, 2)]
        for (areaWidth, areaHeight) in areas {
            var lock = AspectLock()
            let free = lock.pictureRect(inAreaOfPixels: (areaWidth, areaHeight))
            #expect(free == (0, 0, areaWidth, areaHeight))

            for shape in AspectLock.Shape.allCases where shape != .free {
                for portrait in [false, true] {
                    lock.choose(shape)
                    lock.isPortrait = portrait
                    let rect = lock.pictureRect(inAreaOfPixels: (areaWidth, areaHeight))
                    let ratio = try #require(lock.ratio)
                    let label: Comment = "\(lock.shortName) in \(areaWidth)x\(areaHeight)"
                    #expect(rect.width >= 1 && rect.height >= 1, label)
                    #expect(rect.x >= 0 && rect.y >= 0, label)
                    #expect(rect.x + rect.width <= areaWidth && rect.y + rect.height <= areaHeight, label)
                    // It touches the area on one pair of sides, and the gaps on the other are
                    // equal to within the odd pixel.
                    #expect(rect.width == areaWidth || rect.height == areaHeight, label)
                    #expect(abs(areaWidth - rect.width - 2 * rect.x) <= 1, label)
                    #expect(abs(areaHeight - rect.height - 2 * rect.y) <= 1, label)
                    // The shape is the chosen one to within half a pixel on the side worked out.
                    let widthOff = abs(Double(rect.width) - Double(rect.height) * ratio)
                    let heightOff = abs(Double(rect.height) - Double(rect.width) / ratio)
                    #expect(min(widthOff, heightOff) <= 0.5 || rect.width == 1 || rect.height == 1, label)
                }
            }
        }
    }

    /// What the lock is for: with a panel opened (a narrower area) the picture keeps its shape.
    @Test func aNarrowerAreaKeepsThePicturesShape() {
        var lock = AspectLock()
        lock.choose(.sixteenByNine)
        let wide = lock.pictureRect(inAreaOfPixels: (2400, 1200))
        let narrow = lock.pictureRect(inAreaOfPixels: (1600, 1200))
        #expect(wide.width == 2133 && wide.height == 1200)
        #expect(narrow.width == 1600 && narrow.height == 900)
    }

    @Test func theFlipStandsAShapeUprightAndIsKeptWhenTheShapeChanges() throws {
        var lock = AspectLock()
        lock.choose(.sixteenByNine)
        #expect(try #require(lock.ratio) == 16.0 / 9.0)
        #expect(lock.shortName == "16:9")
        lock.isPortrait = true
        #expect(try #require(lock.ratio) == 9.0 / 16.0)
        #expect(lock.shortName == "9:16")
        #expect(lock.name(of: .fiveByFour) == "4:5")

        lock.choose(.threeByTwo)
        #expect(lock.isPortrait)
        #expect(lock.shortName == "2:3")

        // Nothing to flip on a square or a free picture.
        lock.choose(.square)
        #expect(!lock.canFlip && lock.ratio == 1)
        lock.choose(.free)
        #expect(!lock.canFlip && lock.ratio == nil)
    }

    @Test func choosingTheIPhoneStandsTheFrameUprightOnce() throws {
        var lock = AspectLock()
        lock.choose(.iPhone)
        #expect(lock.isPortrait)
        #expect(try #require(lock.ratio) == 9.0 / 19.5)
        // Turned on its side by hand, choosing it again leaves it so.
        lock.isPortrait = false
        lock.choose(.iPhone)
        #expect(!lock.isPortrait)
        // Its menu name says how the frame will look once chosen.
        #expect(lock.name(of: .iPhone) == "iPhone (19.5:9)")
        lock.choose(.sixteenByNine)
        #expect(lock.name(of: .iPhone) == "iPhone (9:19.5)")
    }

    @Test func aCustomShapeIsTurnedTheWayItWasTyped() throws {
        var lock = AspectLock()
        lock.choose(.custom)
        lock.setCustom(width: 4, height: 5)
        #expect(lock.isPortrait)
        #expect(try #require(lock.ratio) == 0.8)
        #expect(lock.customWidth == 4 && lock.customHeight == 5)
        #expect(lock.shortName == "4:5")

        // The flip swaps the numbers shown, like any other shape's name.
        lock.isPortrait = false
        #expect(lock.customWidth == 5 && lock.customHeight == 4)
        #expect(try #require(lock.ratio) == 1.25)

        // A square one keeps the way the frame was turned and has nothing to flip.
        lock.isPortrait = true
        lock.setCustom(width: 3, height: 3)
        #expect(lock.isPortrait && !lock.canFlip && lock.ratio == 1)

        // The boxes are filled one at a time, as the popover does: the half-typed pair on the
        // way (16 : 1 here, longer than the limit) must not change the number typed first.
        lock.setCustom(width: 2, height: 1)
        lock.setCustom(width: 16, height: lock.customHeight)
        lock.setCustom(width: lock.customWidth, height: 9)
        #expect(lock.shortName == "16:9")
        #expect(try #require(lock.ratio) == 16.0 / 9.0)
        lock.setCustom(width: 9, height: lock.customHeight)
        lock.setCustom(width: lock.customWidth, height: 40)
        #expect(lock.customWidth == 9 && lock.customHeight == 40, "kept as typed")
        #expect(try #require(lock.ratio) == 0.25, "the frame stops at 4 : 1")

        // A pixel size is a shape like any other.
        lock.setCustom(width: 1920, height: 1080)
        #expect(try #require(lock.ratio) == 16.0 / 9.0)
        lock.setCustom(width: 1320, height: 2868)
        #expect(abs(try #require(lock.ratio) - 1320.0 / 2868.0) < 1e-12)
    }

    /// A custom shape no longer than the probes measure: Frame Shape and the Mutate probes
    /// clamp the picture's shape (`Renderer.safeAspect`), and a longer frame would be framed
    /// as if it were shorter.
    @Test @MainActor func aCustomShapeStaysInsideWhatFramingMeasures() throws {
        var lock = AspectLock()
        lock.choose(.custom)
        for (width, height) in [(100.0, 1.0), (1.0, 100.0), (0.0, 5.0), (-3.0, 2.0), (.infinity, 1.0), (.nan, .nan), (1e9, 1e-9)] {
            lock.setCustom(width: width, height: height)
            let ratio = try #require(lock.ratio)
            #expect(ratio.isFinite && ratio > 0, "\(width):\(height)")
            #expect(Renderer.safeAspect(ratio) == ratio, "\(width):\(height) gives \(ratio)")
            #expect(AspectLock.customSideRange.contains(lock.customWidth), "\(width):\(height)")
            #expect(AspectLock.customSideRange.contains(lock.customHeight), "\(width):\(height)")
        }
        // Every built-in shape too, both ways up.
        for shape in AspectLock.Shape.allCases where shape != .free && shape != .custom {
            lock.choose(shape)
            let ratio = try #require(lock.ratio)
            #expect(Renderer.safeAspect(ratio) == ratio && Renderer.safeAspect(1 / ratio) == 1 / ratio)
        }
    }

    @Test @MainActor func theLockIsRememberedAcrossLaunchesAndNotSavedWithTheScene() throws {
        let defaults = UserDefaults.ephemeral()
        let state = AppState.forTests(userDefaults: defaults)
        #expect(state.viewport.aspectLock == AspectLock())
        let sceneBefore = state.scene

        state.viewport.aspectLock.choose(.custom)
        state.viewport.aspectLock.setCustom(width: 7, height: 3)
        state.viewport.aspectLock.isPortrait = true
        #expect(AppState.forTests(userDefaults: defaults).viewport.aspectLock == state.viewport.aspectLock)
        #expect(AppState.forTests(userDefaults: defaults).viewport.aspectLock.shortName == "3:7")

        state.viewport.aspectLock.choose(.cinema)
        let relaunched = AppState.forTests(userDefaults: defaults).viewport.aspectLock
        #expect(relaunched.shape == .cinema && relaunched.isPortrait)
        // The Custom numbers wait behind another shape.
        #expect(relaunched.customWidth == 3 && relaunched.customHeight == 7)

        // A viewing choice: the scene is untouched and nothing is there to undo.
        #expect(state.scene == sceneBefore)
        #expect(!state.hasUnsavedChanges)

        // Preferences that can't be read fall back to a free picture and usable numbers.
        defaults.set("17:3", forKey: "aspectLockShape")
        defaults.set(Double.nan, forKey: "aspectLockCustomLong")
        let fallback = AppState.forTests(userDefaults: defaults).viewport.aspectLock
        #expect(fallback.shape == .free)
        #expect(fallback.customWidth.isFinite && fallback.customHeight.isFinite)
    }
}
