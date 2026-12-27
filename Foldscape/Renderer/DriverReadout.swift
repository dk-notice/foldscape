import Foundation
import Observation
import QuartzCore

/// What the viewport's renderer reports back about the gradient's driver in the picture on
/// screen (step 70b-2): the histogram the gradient ramp draws. Like `RenderProgress`, the
/// renderer writes it and the UI reads it; it never reaches the scene.
///
/// The histogram is only worked out while something shows it (`isWanted`), and published at most
/// about eight times a second while the picture moves: nothing SwiftUI watches changes at frame rate.
@Observable
final class DriverReadout {
    /// Nil when the picture has no gradient-coloured fractal to count (a debug view, no picture yet).
    private(set) var histogram: DriverHistogram?

    /// True while a view shows the histogram. Turning it on asks the renderer for one now
    /// (`refresh`), since a finished picture draws no more frames by itself.
    @ObservationIgnored var isWanted = false {
        didSet { if isWanted && !oldValue { refresh?() } }
    }
    /// Set by the viewport's renderer: work the histogram out from the picture on screen.
    @ObservationIgnored var refresh: (() -> Void)?
    @ObservationIgnored private var lastPublished: CFTimeInterval = 0
    private static let interval: CFTimeInterval = 0.12

    /// Whether a report now would be published: false when one was published a moment ago and
    /// the picture is still moving (`settled` false), so the renderer can skip the work.
    func accepts(settled: Bool) -> Bool {
        isWanted && (settled || CACurrentMediaTime() - lastPublished >= Self.interval)
    }

    func report(_ histogram: DriverHistogram?) {
        lastPublished = CACurrentMediaTime()
        if histogram != self.histogram { self.histogram = histogram }
    }
}
