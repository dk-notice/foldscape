import Foundation

/// Moving-preview resolution mode. `auto` uses adaptive stepping (`50% → 33%`) targeting the
/// chosen frame-rate floor; `full` keeps native 100% viewport resolution while moving; fixed
/// presets (`720p`–`180p`) lock the moving preview height to that vertical pixel count (clamped
/// to the viewport height, preserving aspect ratio) for faster orbiting on heavy scenes. Viewing
/// choice: remembered in preferences, never saved in files.
nonisolated enum PreviewResolution: String, CaseIterable, Equatable, Sendable {
    case auto
    case full
    case p720 = "720p"
    case p540 = "540p"
    case p360 = "360p"
    case p180 = "180p"

    var name: String {
        switch self {
        case .auto: "Auto"
        case .full: "Full"
        case .p720: "720p"
        case .p540: "540p"
        case .p360: "360p"
        case .p180: "180p"
        }
    }

    var fixedHeight: Int? {
        switch self {
        case .auto, .full: nil
        case .p720: 720
        case .p540: 540
        case .p360: 360
        case .p180: 180
        }
    }

    init(remembered rawValue: String?) {
        self = rawValue.flatMap(Self.init(rawValue:)) ?? .auto
    }
}
