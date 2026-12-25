import Foundation

/// Adaptive preview frame-rate floor used when `PreviewResolution` is `.auto`. Sets the per-frame
/// time budget before the renderer's `PreviewSize` shrinks toward 33%. Viewing choice: remembered
/// in preferences, never saved in files.
nonisolated enum PreviewFrameRateFloor: Int, CaseIterable, Equatable, Sendable {
    case fps30 = 30
    case fps60 = 60
    case fps120 = 120

    var name: String { "\(rawValue) fps" }

    /// Frame budget in milliseconds (leaving a small margin below `1000 / fps` for frame-to-frame
    /// jitter on 60/120 Hz displays).
    var budgetMilliseconds: Double {
        switch self {
        case .fps30: 30.0
        case .fps60: 15.0
        case .fps120: 7.5
        }
    }

    init(remembered rawValue: Int?) {
        self = rawValue.flatMap(Self.init(rawValue:)) ?? .fps60
    }
}
