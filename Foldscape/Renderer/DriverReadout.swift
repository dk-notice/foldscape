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
    /// The Material Mask's pattern in the picture, for the mask's band bar (step 70e-2). Nil
    /// with the mask off or no picture to count.
    private(set) var maskHistogram: MaskHistogram?

    /// True while a view shows the histogram. Turning it on asks the renderer for one now
    /// (`refresh`), since a finished picture draws no more frames by itself.
    @ObservationIgnored var isWanted = false {
        didSet { if isWanted && !oldValue { refresh?() } }
    }
    /// The same for the mask's histogram.
    @ObservationIgnored var maskIsWanted = false {
        didSet { if maskIsWanted && !oldValue { refresh?() } }
    }
    /// Set by the viewport's renderer: work the histogram out from the picture on screen.
    @ObservationIgnored var refresh: (() -> Void)?
    @ObservationIgnored private var lastPublished: CFTimeInterval = 0
    private static let interval: CFTimeInterval = 0.12

    /// Whether a report now would be published: false when one was published a moment ago and
    /// the picture is still moving (`settled` false), so the renderer can skip the work.
    func accepts(settled: Bool) -> Bool {
        (isWanted || maskIsWanted) && (settled || CACurrentMediaTime() - lastPublished >= Self.interval)
    }

    /// Each is published only when it changed; one that isn't wanted is passed as it stands.
    func report(_ histogram: DriverHistogram?, mask: MaskHistogram?) {
        lastPublished = CACurrentMediaTime()
        if histogram != self.histogram { self.histogram = histogram }
        if mask != maskHistogram { maskHistogram = mask }
    }
}
