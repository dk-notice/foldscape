import Foundation

/// A brightness read in photographic stops (step 71b-2a): each stop is a doubling, so 0.5 is
/// one stop under and 4 two stops over. Measured against brightness 1, not against the sun:
/// the sun, a local bulb, a headlight and the sky each measure brightness their own way
/// (`docs/features/lights.md`), so a ratio between two of them would mislead.
nonisolated enum Stops {
    /// How many stops `brightness` is above 1; nil at 0, which is no light at all.
    static func above1(_ brightness: Double) -> Double? {
        brightness > 0 ? log2(brightness) : nil
    }

    /// "+1.0 stops", "−1.6 stops", "0 stops", or "no light" at 0. To a tenth of a stop.
    static func text(_ brightness: Double) -> String {
        guard let stops = above1(brightness) else { return "no light" }
        let tenths = (stops * 10).rounded() / 10
        if tenths == 0 { return "0 stops" }
        return (tenths > 0 ? "+" : "−") + String(format: "%.1f", abs(tenths)) + " stops"
    }
}
