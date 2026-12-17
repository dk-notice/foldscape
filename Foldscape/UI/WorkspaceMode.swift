import SwiftUI

/// High-level workspace presets that arrange panels around the current task while still letting
/// the user toggle individual panels manually. Viewing choice: remembered in preferences, not
/// saved in scene files and not undone.
nonisolated enum WorkspaceMode: String, CaseIterable, Equatable, Sendable {
    case explore
    case edit
    case animate

    /// Below this window width (in points), opening Studio or Inspector automatically closes the
    /// opposite side panel so the viewport keeps generous room on compact windows (e.g. 900×650).
    static let compactSidePanelThreshold: CGFloat = 1050

    var name: String {
        switch self {
        case .explore: "Explore"
        case .edit: "Edit"
        case .animate: "Animate"
        }
    }

    var defaultShowsStudioBrowser: Bool {
        self == .explore
    }

    var defaultShowsInspector: Bool {
        self != .explore
    }

    var defaultShowsMixer: Bool {
        self == .explore
    }

    var defaultShowsTimeline: Bool {
        self == .animate
    }

    init(remembered rawValue: String?) {
        self = rawValue.flatMap(Self.init(rawValue:)) ?? .explore
    }
}

/// Window chrome appearance. Defaults to Darkroom (dark chrome so mineral colors and dark
/// backdrops read accurately), with an option in the View menu to follow macOS Light/Dark mode.
nonisolated enum WindowAppearance: String, CaseIterable, Equatable, Sendable {
    case darkroom
    case system

    var name: String {
        switch self {
        case .darkroom: "Darkroom"
        case .system: "System"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .darkroom: .dark
        case .system: nil
        }
    }

    init(remembered rawValue: String?) {
        self = rawValue.flatMap(Self.init(rawValue:)) ?? .darkroom
    }
}
