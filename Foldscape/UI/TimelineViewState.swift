import CoreGraphics
import Foundation
import Observation

/// How the timeline strip is laid out: which lanes show and which are opened, the Curve Editor and
/// the setting it plots, the preview that floats over a hovered key. Viewing choices, none saved
/// in a scene file or undone; the ones remembered across launches are written to the preferences
/// here. `AppState` holds one as `timelineView` (step 68a-1b).
///
/// It holds no reference to the timeline or to `AppState`. The cursor, the selected row, playback, Auto-Key and
/// the unkeyed preview stay in `AppState`: they decide which scene is edited and shown, and the
/// edit and undo rules there read and write them. A change here that can hide the selected row
/// tells `AppState` through the two closures it sets.
@Observable
final class TimelineViewState {
    /// Whether the timeline shows its five lanes under the All keys row (step 38a), remembered
    /// like `WorkspaceState.showsMixer`.
    var showsLanes: Bool {
        didSet {
            userDefaults.set(showsLanes, forKey: "showsTimelineLanes")
            if !showsLanes { onLanesFolded?() }
        }
    }
    /// Whether the timeline shows empty lanes alongside active ones (step 57a; false by default
    /// so active lanes are taller and uncluttered). Remembered like `showsLanes`.
    var showsEmptyLanes: Bool {
        didSet {
            userDefaults.set(showsEmptyLanes, forKey: "showsEmptyTimelineLanes")
            onRowsChanged?()
        }
    }
    /// The lanes opened into one row per track (step 40a), remembered like `showsLanes`.
    var openLanes: Set<Lane> {
        didSet {
            userDefaults.set(openLanes.map(\.rawValue).sorted(), forKey: "openTimelineLanes")
            onRowsChanged?()
        }
    }
    /// Whether the Timeline strip shows the Spline Curve Editor instead of key lanes (step 57b).
    /// Remembered across launches; off by default. Viewing choice only.
    var showsCurveEditor: Bool {
        didSet {
            userDefaults.set(showsCurveEditor, forKey: "showsTimelineCurveEditor")
            onRowsChanged?()
        }
    }
    /// The parameter id currently plotted in the Spline Curve Editor (nil auto-picks the first
    /// animated numeric parameter). Viewing choice only; not saved.
    var selectedCurveParameterID: String?

    /// Floating hover preview for a timeline key mark (step 57a), set after a short hover dwell
    /// and rendered over the viewport bottom edge so it is never clipped or focus-stealing.
    struct HoveredKeyPreview: Equatable {
        let id: Timeline.Moment.ID
        let row: KeyRow
        let time: Double
        let easing: Timeline.Easing
        let changes: Bool
        let scene: SceneModel
        let summaryLines: [String]
        /// Horizontal position across the ruler's visible width (`0...1`).
        let anchorXFraction: CGFloat
    }
    var hoveredKey: HoveredKeyPreview?

    /// The lanes were folded away: a hidden row's key is never the one deleted, so `AppState`
    /// selects the All keys row. Set by `AppState`, which holds the selected row.
    @ObservationIgnored var onLanesFolded: (() -> Void)?
    /// The rows shown may have changed (a lane opened or closed, empty lanes, the Curve Editor):
    /// `AppState` drops a selected row that no longer shows. Set by `AppState`.
    @ObservationIgnored var onRowsChanged: (() -> Void)?

    @ObservationIgnored private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults) {
        self.userDefaults = userDefaults
        showsLanes = userDefaults.object(forKey: "showsTimelineLanes") as? Bool ?? true
        showsEmptyLanes = userDefaults.object(forKey: "showsEmptyTimelineLanes") as? Bool ?? false
        showsCurveEditor = userDefaults.object(forKey: "showsTimelineCurveEditor") as? Bool ?? false
        openLanes = Set((userDefaults.stringArray(forKey: "openTimelineLanes") ?? []).compactMap(Lane.init(rawValue:)))
    }
}
