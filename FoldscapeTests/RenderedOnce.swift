@testable import Foldscape

/// The pictures a suite has already rendered in this run, by what was asked for, so tests that
/// need the same picture share one render. A render repeats exactly (the random numbers come
/// from pixel and sample index only), so the shared picture is the one each test would have
/// made itself. Not for a test whose point is to render twice and see the picture repeat: that
/// one calls the suite's plain render helper.
@MainActor
final class RenderedOnce<Asked: Equatable, Picture> {
    private var known: [(asked: Asked, picture: Picture)] = []

    func picture(for asked: Asked, render: () -> Picture) -> Picture {
        if let found = known.first(where: { $0.asked == asked }) { return found.picture }
        let picture = render()
        known.append((asked, picture))
        return picture
    }
}
