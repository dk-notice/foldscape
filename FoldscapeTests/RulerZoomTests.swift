import Foundation
import Testing
@testable import Foldscape

/// The timeline ruler's zoom (step 40a): its limits, the scroll offset that keeps the time
/// under the pinch (or the cursor) in place, and the scale it shares with the Curve Editor. Checked on screen as in `docs/features/timeline-and-video.md`.
@Suite(.tags(.model))
@MainActor
struct RulerZoomTests {
    /// Points from the clip's drawn left edge to `time` (the ruler's 8-point inset at each end).
    private func x(_ time: Double, width: CGFloat, length: Double) -> CGFloat {
        8 + time * (width - 16) / length
    }

    @Test func zoomStaysBetweenTheWholeClipAndAThousandPointsASecond() {
        #expect(TimelineRuler.clamped(0.5, width: 600, length: 10) == 1)
        let most = TimelineRuler.clamped(.infinity, width: 600, length: 10)
        // At the most zoom a second is 1000 points.
        #expect(abs((600 * most - 16) / 10 - TimelineRuler.mostPointsPerSecond) < 1e-9)
        // A clip already that spread out can't zoom at all.
        #expect(TimelineRuler.clamped(4, width: 10016, length: 10) == 1)
    }

    /// The zoom buttons, and the control channel's `zoom`.
    @Test func aZoomStepDoublesOrHalvesWithinTheLimitsAndFitShowsTheWholeClip() {
        let most = TimelineRuler.clamped(.infinity, width: 600, length: 10)
        #expect(TimelineRuler.zoom(after: .zoomIn, from: 1, width: 600, length: 10) == 2)
        #expect(TimelineRuler.zoom(after: .zoomIn, from: most, width: 600, length: 10) == most)
        #expect(TimelineRuler.zoom(after: .zoomOut, from: 1.5, width: 600, length: 10) == 1)
        #expect(TimelineRuler.zoom(after: .fit, from: most, width: 600, length: 10) == 1)
    }

    /// The time at the anchor is at the same place in view before and after.
    @Test func zoomingKeepsTheAnchoredTimeInPlace() {
        let length = 20.0, visible: CGFloat = 400
        let oldWidth: CGFloat = 800, newWidth: CGFloat = 1600, oldOffset: CGFloat = 150
        let anchor: CGFloat = 120
        let time = (oldOffset + anchor - 8) / (oldWidth - 16) * length
        let offset = TimelineRuler.offset(keeping: anchor, at: oldOffset, from: oldWidth, to: newWidth, visible: visible)
        #expect(abs(x(time, width: newWidth, length: length) - offset - anchor) < 1e-9)
    }

    /// Never scrolled past either end: zooming out near the end, or back to the whole clip.
    @Test func theOffsetStaysWithinTheClip() {
        #expect(TimelineRuler.offset(keeping: 390, at: 1200, from: 1600, to: 800, visible: 400) == 400)
        #expect(TimelineRuler.offset(keeping: 200, at: 300, from: 800, to: 400, visible: 400) == 0)
        #expect(TimelineRuler.offset(keeping: 8, at: 0, from: 800, to: 1600, visible: 400) == 0)  // time 0 stays at the left
    }

    /// The scale the ruler and the Curve Editor share: at any zoom a time comes back from its
    /// place on the strip, and the labels are as close as they can be without crowding.
    @Test func atEveryZoomTimesComeBackFromTheirPlaceAndLabelsKeepTheirRoom() {
        let length = 10.0, visible: CGFloat = 600
        let most = TimelineRuler.clamped(.infinity, width: visible, length: length)
        var zoom: CGFloat = 1
        var steps: [Double] = []
        while true {
            let scale = TimeScale(width: visible * zoom, length: length)
            #expect(abs(scale.time(scale.x(3.7)) - 3.7) < 1e-9)
            #expect(scale.labelStep * scale.pointsPerSecond >= 44)
            steps.append(scale.labelStep)
            if zoom >= most { break }
            zoom = TimelineRuler.zoom(after: .zoomIn, from: zoom, width: visible, length: length)
        }
        // Zooming in never spaces the labels' seconds wider, and ends well under a second apart.
        #expect(steps == steps.sorted(by: >))
        #expect(steps.first == 1 && steps.last! < 0.1)
        // Outside the clip there is no time: a point past either end is the end.
        let scale = TimeScale(width: visible, length: length)
        #expect(scale.time(-50) == 0 && scale.time(visible + 50) == length)
    }

    /// Past a minute the seconds keep their fraction, as below it: zoomed in, the ruler labels
    /// every half second or finer, and whole seconds read "1:06" twice in a row.
    @Test func labelsKeepTheirFractionPastAMinute() {
        #expect(TimelineRuler.label(66) == "1:06")
        #expect(TimelineRuler.label(65.5) == "1:0" + TimelineRuler.label(5.5))
        #expect(TimelineRuler.label(60.02) == "1:0" + TimelineRuler.label(0.02))
        #expect(TimelineRuler.label(119.999) == "2:00")  // the rounding carries into the minute
        #expect(TimelineRuler.label(3600) == "60:00")
    }
}
