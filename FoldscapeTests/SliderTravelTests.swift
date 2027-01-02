import Testing
@testable import Foldscape

/// The inspector slider's arithmetic: value ↔ place on the bar, the fill, and how a drag moves it.
@Suite(.tags(.model))
nonisolated struct SliderTravelTests {
    // MARK: Value and place

    @Test func aLinearBarIsEvenInTheValue() {
        let travel = SliderTravel(range: -180...180)
        #expect(travel.fraction(of: -180) == 0)
        #expect(travel.fraction(of: 0) == 0.5)
        #expect(travel.fraction(of: 90) == 0.75)
        #expect(travel.value(at: 0.75) == 90)
    }

    /// 0.01–0.1 gets as much of the bar as 1–10.
    @Test func aLogarithmicBarIsEvenInPowersOfTen() {
        let travel = SliderTravel(range: 0.01...10, scale: .logarithmic)
        #expect(abs(travel.fraction(of: 0.1) - 1.0 / 3) < 1e-12)
        #expect(abs(travel.fraction(of: 1) - 2.0 / 3) < 1e-12)
        #expect(abs(travel.value(at: 1.0 / 3) - 0.1) < 1e-12)
    }

    /// A color temperature's bar: even in 1 / value, so the middle of 2000–10000 K is 3333 K,
    /// not 6000 K; the ends are exact, and steps still snap.
    @Test func aReciprocalBarIsEvenInOneOverTheValue() {
        let travel = SliderTravel(range: 2000...10000, scale: .reciprocal)
        #expect(travel.fraction(of: 2000) == 0)
        #expect(travel.fraction(of: 10000) == 1)
        #expect(abs(travel.value(at: 0.5) - 10000.0 / 3) < 1e-9)
        #expect(abs(travel.fraction(of: 10000.0 / 3) - 0.5) < 1e-12)
        #expect(travel.value(at: 0) == 2000)
        #expect(travel.value(at: 1) == 10000)
        #expect(travel.fraction(of: 20000) == 1)
        #expect(SliderTravel(range: 2000...10000, scale: .reciprocal, step: 50).value(at: 0.5) == 3350)
    }

    /// Zero stays at the left end, and the small values get most of the bar: a quarter of the
    /// range is at the middle.
    @Test func aCurvedBarSpreadsTheSmallValuesAndKeepsZero() {
        let travel = SliderTravel(range: 0...8, scale: .curved)
        #expect(travel.value(at: 0) == 0)
        #expect(travel.value(at: 1) == 8)
        #expect(abs(travel.value(at: 0.5) - 2) < 1e-12)
        #expect(abs(travel.fraction(of: 2) - 0.5) < 1e-12)
        #expect(abs(travel.fraction(of: 0.5) - 0.25) < 1e-12)
        #expect(travel.fraction(of: 0) == 0)
    }

    /// A glow's useful values are a hundredth of its range: a steeper curve gives them room.
    @Test func aSteeperCurveGivesTheSmallestValuesMoreOfTheBar() {
        let square = SliderTravel(range: 0...12, scale: .curved)
        let fourth = SliderTravel(range: 0...12, scale: .curved, power: 4)
        #expect(fourth.fraction(of: 0.1) > 3 * square.fraction(of: 0.1))
        // What a tile would print as 0 is 0, not a glow too faint to read.
        #expect(fourth.value(at: 0.05) == 0)
        #expect(fourth.value(at: 0.1) >= 0.001)
        #expect(fourth.fraction(of: 0) == 0)
        #expect(fourth.fraction(of: 12) == 1)
    }

    @Test(arguments: [SliderTravel(range: 1...3), SliderTravel(range: -5...5),
                      SliderTravel(range: 0.001...100, scale: .logarithmic),
                      SliderTravel(range: 0...8, scale: .curved),
                      SliderTravel(range: 0...12, scale: .curved, power: 4)])
    func placeAndValueRoundTrip(_ travel: SliderTravel) {
        for fraction in stride(from: 0.0, through: 1.0, by: 0.125) {
            #expect(abs(travel.fraction(of: travel.value(at: fraction)) - fraction) < 1e-12)
        }
    }

    /// The number box may take more than the slider's range; the bar then sits at its end. Zero
    /// or less on a logarithmic bar is its left end, not a crash or a NaN.
    @Test func aValuePastTheRangePinsTheBar() {
        #expect(SliderTravel(range: 0...8).fraction(of: 20) == 1)
        #expect(SliderTravel(range: 0...8).fraction(of: -1) == 0)
        #expect(SliderTravel(range: 0.01...10, scale: .logarithmic).fraction(of: 0) == 0)
        #expect(SliderTravel(range: 0.01...10, scale: .logarithmic).fraction(of: -3) == 0)
        #expect(SliderTravel(range: 0...8, scale: .curved).fraction(of: 20) == 1)
        #expect(SliderTravel(range: 0...8, scale: .curved).fraction(of: -1) == 0)
    }

    @Test func aPlaceOffTheBarGivesItsEnd() {
        #expect(SliderTravel(range: 1...3).value(at: 1.4) == 3)
        #expect(SliderTravel(range: 1...3).value(at: -0.2) == 1)
    }

    @Test func aSteppedBarGivesWholeSteps() {
        let iterations = SliderTravel(range: 0...20, step: 1)
        #expect(iterations.value(at: 0.52) == 10)
        #expect(iterations.value(at: 0.53) == 11)
        #expect(iterations.value(at: 1) == 20)
    }

    // MARK: Fill

    /// A value that goes both ways fills from zero; one that doesn't, from the left end.
    @Test func theFillStartsAtZeroWhenZeroIsInside() {
        #expect(SliderTravel(range: -180...180).fillStart == 0.5)
        #expect(SliderTravel(range: -1...3).fillStart == 0.25)
        #expect(SliderTravel(range: 0...8).fillStart == 0)
        #expect(SliderTravel(range: 1...3).fillStart == 0)
        #expect(SliderTravel(range: -4 ... -1).fillStart == 0)
        #expect(SliderTravel(range: 0.01...10, scale: .logarithmic).fillStart == 0)
        #expect(SliderTravel(range: 0...8, scale: .curved).fillStart == 0)
    }

    // MARK: Dragging

    /// On the bar, the value follows the pointer: the whole width is the whole range.
    @Test func nearTheBarADragIsFullSpeed() {
        #expect(SliderTravel.speed(distanceAway: 0, fineKey: false) == 1)
        #expect(SliderTravel.speed(distanceAway: SliderTravel.fullSpeedDistance, fineKey: false) == 1)
        let moved = SliderTravel.fraction(0.25, movedBy: 100, barWidth: 200, distanceAway: 0, fineKey: false)
        #expect(moved == 0.75)
    }

    @Test func movingAwaySlowsTheDrag() {
        let near = SliderTravel.fullSpeedDistance
        #expect(SliderTravel.speed(distanceAway: near + SliderTravel.slowingDistance, fineKey: false) == 0.5)
        #expect(SliderTravel.speed(distanceAway: near + 3 * SliderTravel.slowingDistance, fineKey: false) == 0.25)
        #expect(SliderTravel.speed(distanceAway: 10_000, fineKey: false) == SliderTravel.slowestSpeed)
        let moved = SliderTravel.fraction(0.25, movedBy: 100, barWidth: 200,
                                          distanceAway: near + SliderTravel.slowingDistance, fineKey: false)
        #expect(moved == 0.5)
    }

    @Test func theFineKeySlowsADragTenfold() {
        #expect(SliderTravel.speed(distanceAway: 0, fineKey: true) == 0.1)
        let moved = SliderTravel.fraction(0.25, movedBy: 100, barWidth: 200, distanceAway: 0, fineKey: true)
        #expect(abs(moved - 0.3) < 1e-12)
    }

    @Test func aDragStopsAtTheBarsEnds() {
        #expect(SliderTravel.fraction(0.9, movedBy: 500, barWidth: 200, distanceAway: 0, fineKey: false) == 1)
        #expect(SliderTravel.fraction(0.1, movedBy: -500, barWidth: 200, distanceAway: 0, fineKey: false) == 0)
        #expect(SliderTravel.fraction(0.4, movedBy: 50, barWidth: 0, distanceAway: 0, fineKey: false) == 0.4)
    }

    // MARK: Scrubbing and nudging (the number tiles)

    /// A scrub doesn't depend on the tile's width: the same movement moves the same share.
    @Test func aScrubMovesFromWhereTheValueIsAndOptionIsTenTimesFiner() {
        let half = SliderTravel.scrubDistance / 2
        #expect(abs(SliderTravel.fraction(0.25, scrubbedBy: half, fineKey: false) - 0.75) < 1e-12)
        #expect(abs(SliderTravel.fraction(0.25, scrubbedBy: half, fineKey: true) - 0.3) < 1e-12)
        #expect(abs(SliderTravel.fraction(0.25, scrubbedBy: -half / 5, fineKey: false) - 0.15) < 1e-12)
        #expect(SliderTravel.fraction(0.9, scrubbedBy: 10 * half, fineKey: false) == 1)
        #expect(SliderTravel.fraction(0.1, scrubbedBy: -10 * half, fineKey: false) == 0)
    }

    @Test func anArrowKeyNudgesASteppedValueByWholeSteps() {
        let iterations = SliderTravel(range: 0...20, step: 1)
        #expect(iterations.nudged(12, by: 1) == 13)
        #expect(iterations.nudged(12, by: -1) == 11)
        #expect(iterations.nudged(12, by: -10) == 2)
        // Option can't make a whole number finer: still one step, the way the key points.
        #expect(iterations.nudged(12, by: 0.1) == 13)
        #expect(iterations.nudged(12, by: -0.1) == 11)
        #expect(iterations.nudged(20, by: 1) == 20)
        #expect(iterations.nudged(3, by: -10) == 0)
    }

    @Test func anArrowKeyNudgesAlongTheBar() {
        let scale = SliderTravel(range: 1...3)
        #expect(abs(scale.nudged(2, by: 1) - 2.02) < 1e-12)
        #expect(abs(scale.nudged(2, by: -10) - 1.8) < 1e-12)
        #expect(abs(scale.nudged(2, by: 0.1) - 2.002) < 1e-12)
        #expect(scale.nudged(2.999, by: 1) == 3)
        // On a curved bar a press is a smaller change among the small values than the big ones.
        let curved = SliderTravel(range: 0...0.6, scale: .curved)
        let low = curved.nudged(0.05, by: 1) - 0.05, high = curved.nudged(0.5, by: 1) - 0.5
        #expect(low > 0 && low < high)
        // ...but never by less than the box's last decimal: from 0 the first hundredth of this
        // bar is 0.00006, which the box would still show as 0.
        #expect(abs(curved.nudged(0, by: 1) - SliderTravel.smallestNudge) < 1e-12)
        #expect(abs(curved.nudged(0.3, by: -0.1) - (0.3 - SliderTravel.smallestNudge)) < 1e-12)
        #expect(curved.nudged(0, by: -1) == 0)
        // A value typed past the bar's end isn't pulled back by a press further out; a press
        // inward brings it onto the bar.
        #expect(curved.nudged(1.5, by: 1) == 1.5)
        #expect(curved.nudged(1.5, by: -1) < 0.6)
    }

    /// A scrub that waited for a number typed in another box: if that number moved this tile's
    /// own value (the two Split tiles), the scrub goes on from the typed value with what the
    /// pointer moved meanwhile, not from the value at the press.
    @Test func aScrubThatWaitedForTypingGoesOnFromTheValueThatLanded() {
        let split = SliderTravel(range: 0...1)
        // Pressed at 0.5, the pointer moved a tenth of the bar, and 0.2 landed.
        let moved = SliderTravel.fraction(0.6, startedAt: 0.5, landedAt: split.fraction(of: 0.2))
        #expect(abs(split.value(at: moved) - 0.3) < 1e-12)
        // The pointer hadn't moved: the scrub stands exactly on the typed value.
        #expect(SliderTravel.fraction(0.5, startedAt: 0.5, landedAt: 0.2) == 0.2)
        // Nothing landed on this tile: the scrub is where it was, to the last bit.
        #expect(SliderTravel.fraction(0.5, startedAt: 0.5, landedAt: 0.5) == 0.5)
        #expect(SliderTravel.fraction(0.9, startedAt: 0.5, landedAt: 0) == 0.4)
        #expect(SliderTravel.fraction(0.9, startedAt: 0.5, landedAt: 0.8) == 1)
    }

    /// Center's tiles (step 69a-2): a point of a scrub and an arrow key each move the value
    /// by an amount of the tile's own, not by a share of its ±2.
    @Test func aTileWithSpeedsOfItsOwnScrubsAndNudgesByThem() {
        let centre = SliderTravel(range: -2...2)
        let distance = centre.scrubDistance(perPoint: 0.005)
        #expect(distance == 800)
        let moved = SliderTravel.fraction(centre.fraction(of: 0), scrubbedBy: 10, fineKey: false, distance: distance)
        #expect(abs(centre.value(at: moved) - 0.05) < 1e-12)
        let fine = SliderTravel.fraction(centre.fraction(of: 0), scrubbedBy: 10, fineKey: true, distance: distance)
        #expect(abs(centre.value(at: fine) - 0.005) < 1e-12)
        #expect(abs(centre.nudged(0, by: 1, amount: 0.025) - 0.025) < 1e-12)
        #expect(abs(centre.nudged(0, by: -10, amount: 0.025) + 0.25) < 1e-12)
        #expect(abs(centre.nudged(0, by: 0.1, amount: 0.025) - 0.0025) < 1e-12)
        #expect(centre.nudged(1.99, by: 1, amount: 0.025) == 2)
        // Past the bar's end, as without an amount: further out stays, inward comes back.
        #expect(centre.nudged(5, by: 1, amount: 0.025) == 5)
        #expect(centre.nudged(5, by: -1, amount: 0.025) == 2)
    }

    /// Fog Distance (step 71-3): on a logarithmic bar the tile's speeds are shares of the
    /// value, so a scrub is as fine at 0.05 as at 500.
    @Test func aLogarithmicTileScrubsAndNudgesByAShareOfItsValue() {
        let fog = SliderTravel(range: 0.01...1000, scale: .logarithmic)
        let distance = fog.scrubDistance(perPoint: 0.01)
        for start in [0.05, 40, 500.0] {
            let one = SliderTravel.fraction(fog.fraction(of: start), scrubbedBy: 1, fineKey: false, distance: distance)
            #expect(abs(fog.value(at: one) / start - 1.01) < 1e-9)
            let back = SliderTravel.fraction(fog.fraction(of: start), scrubbedBy: -10, fineKey: false, distance: distance)
            #expect(abs(fog.value(at: back) / start - pow(1.01, -10)) < 1e-9)
            #expect(abs(fog.nudged(start, by: 1, amount: 0.05) / start - 1.05) < 1e-12)
            #expect(abs(fog.nudged(start, by: -1, amount: 0.05) * 1.05 / start - 1) < 1e-12)
        }
        #expect(fog.nudged(0.0101, by: -1, amount: 0.05) == 0.01)
        #expect(fog.nudged(990, by: 1, amount: 0.05) == 1000)
    }

    /// Sun and Directional Size (step 71-3): the bar reaches 90°, and its small sizes keep
    /// more than half of it.
    @Test func theLightSizeBarReachesNinetyAndKeepsTheSmallSizesFine() {
        let bar = SliderTravel.lightSize
        #expect(bar.range == Lighting.sunSizeRange)
        #expect(bar.value(at: 1) == 90)
        #expect(bar.value(at: 0) == 0)
        #expect(bar.fraction(of: 15) > 0.5)
        #expect(bar.fraction(of: 45) < 0.8)
    }

    @Test func modifiedDetectionIgnoresTinyFloatNoise() {
        #expect(SliderTravel.isModified(2.0, from: 2.0) == false)
        #expect(SliderTravel.isModified(2.0 + 1e-9, from: 2.0) == false)
        #expect(SliderTravel.isModified(2.01, from: 2.0))
        #expect(SliderTravel.isModified(2.0, from: nil) == false)
    }
}
