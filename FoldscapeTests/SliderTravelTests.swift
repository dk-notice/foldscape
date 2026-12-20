import Testing
@testable import Foldscape

/// The inspector slider's arithmetic: value ↔ place on the bar, the fill, and how a drag moves it.
@Suite(.tags(.model))
struct SliderTravelTests {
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

    @Test(arguments: [SliderTravel(range: 1...3), SliderTravel(range: -5...5),
                      SliderTravel(range: 0.001...100, scale: .logarithmic),
                      SliderTravel(range: 0...8, scale: .curved)])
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

    @Test func modifiedDetectionIgnoresTinyFloatNoise() {
        #expect(SliderTravel.isModified(2.0, from: 2.0) == false)
        #expect(SliderTravel.isModified(2.0 + 1e-9, from: 2.0) == false)
        #expect(SliderTravel.isModified(2.01, from: 2.0))
        #expect(SliderTravel.isModified(2.0, from: nil) == false)
    }
}
