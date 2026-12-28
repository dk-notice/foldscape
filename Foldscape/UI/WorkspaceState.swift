import CoreGraphics
import Foundation
import Observation

/// How the window is laid out: the workspace mode, which panels and popovers show, their widths,
/// the inspector's tab, Clean Canvas. Viewing choices, none saved in a scene file or undone; the
/// ones remembered across launches are written to the preferences here. `AppState` holds one as
/// `workspace` (step 68a-1a).
///
/// It knows nothing of the scene or the other areas: the two things it needs from outside come in
/// as closures `AppState` sets (`onCleanCanvasNotice`, `hasPins`).
@Observable
final class WorkspaceState {
    /// High-level workspace mode (Explore / Edit / Animate), remembered across launches.
    var workspaceMode: WorkspaceMode {
        didSet { persistWorkspaceLayout() }
    }
    /// Window chrome appearance: Darkroom by default, or Follow System Appearance (View menu).
    var windowAppearance: WindowAppearance {
        didSet { userDefaults.set(windowAppearance.rawValue, forKey: "windowAppearance") }
    }
    /// True when the outer window width is below `WorkspaceMode.compactSidePanelThreshold`. Flips
    /// only across that threshold, never per pixel during a resize drag.
    private(set) var isCompactWindow = false
    /// Remembers which side panel (Inspector vs. Studio Drawer) was opened or chosen most recently,
    /// so shrinking into compact width keeps the active panel instead of always closing Inspector.
    @ObservationIgnored private var prefersInspectorWhenCompact = false
    /// True when Clean Canvas (`Tab`) is hiding all panels and floating viewport HUD pills.
    /// Viewing choice only: not persisted to preferences so relaunching never strands the user
    /// with hidden panels, and not saved in scene files.
    private(set) var isCleanCanvas = false
    private struct PanelVisibilitySnapshot {
        var showsStudioBrowser: Bool
        var showsInspector: Bool
        var showsMixer: Bool
        var showsTimeline: Bool
        var showsPinsStrip: Bool
    }
    @ObservationIgnored private var cleanCanvasRestore: PanelVisibilitySnapshot?
    @ObservationIgnored private var isUpdatingCleanCanvas = false
    /// Shows (true) or takes away (false) the viewport's "Clean Canvas" notice. Set by `AppState`,
    /// which holds the notice: taking it away leaves any other notice showing.
    @ObservationIgnored var onCleanCanvasNotice: ((_ shows: Bool) -> Void)?
    /// Whether any snapshot is pinned, asked when Clean Canvas brings the Pins strip back: pins
    /// cleared meanwhile leave it hidden. Set by `AppState`, from `StudioState`'s pins.
    @ObservationIgnored var hasPins: (() -> Bool)?
    /// Window layout viewing choices, remembered across launches (not saved in scene files).
    var showsInspector: Bool {
        didSet {
            if showsInspector && !isUpdatingCleanCanvas {
                prefersInspectorWhenCompact = true
            }
            if showsInspector && isCompactWindow && showsStudioBrowser {
                showsStudioBrowser = false
            }
            exitCleanCanvasIfPanelOpened(showsInspector)
            persistWorkspaceLayout()
        }
    }
    /// Left-hand unified Studio Drawer; remembered across launches.
    var showsStudioBrowser: Bool {
        didSet {
            if showsStudioBrowser && !isUpdatingCleanCanvas {
                prefersInspectorWhenCompact = false
            }
            if showsStudioBrowser && isCompactWindow && showsInspector {
                showsInspector = false
            }
            if !showsStudioBrowser && !isUpdatingCleanCanvas {
                preVariationsDrawerState = nil
            }
            exitCleanCanvasIfPanelOpened(showsStudioBrowser)
            persistWorkspaceLayout()
        }
    }
    var studioBrowserTab = StudioBrowserTab.presets {
        didSet {
            if studioBrowserTab != .vary {
                preVariationsDrawerState = nil
            }
        }
    }
    /// Remembered left Studio Drawer width for non-Vary tabs (`220...480 pt`, default `256 pt`).
    /// Computed over a private stored value so clamping never recurses inside `@Observable`.
    private var storedStudioDrawerWidth: CGFloat
    var studioDrawerWidth: CGFloat {
        get { storedStudioDrawerWidth }
        set {
            let clamped = newValue.clamped(to: StudioBrowser.widthRange)
            guard clamped != storedStudioDrawerWidth else { return }
            storedStudioDrawerWidth = clamped
            userDefaults.set(Double(clamped), forKey: "studioDrawerWidth")
        }
    }
    /// Remembered right Inspector width (`280...420 pt`, default `310 pt`).
    /// Computed over a private stored value so clamping never recurses inside `@Observable`.
    private var storedInspectorWidth: CGFloat
    var inspectorWidth: CGFloat {
        get { storedInspectorWidth }
        set {
            let clamped = newValue.clamped(to: Inspector.widthRange)
            guard clamped != storedInspectorWidth else { return }
            storedInspectorWidth = clamped
            userDefaults.set(Double(clamped), forKey: "inspectorWidth")
        }
    }
    /// True while the docked Studio Drawer is open on the 3×3 `Vary` tab.
    var showsVariations: Bool {
        showsStudioBrowser && studioBrowserTab == .vary
    }
    /// Remembers the drawer's prior open/tab state (and whether opening Variations auto-hid the
    /// Inspector in a compact window) before `openVariationsTab` switched it to `.vary`.
    @ObservationIgnored private var preVariationsDrawerState: (wasOpen: Bool, tab: StudioBrowserTab, hidInspector: Bool)?
    /// Whether the collapsible bottom Pins filmstrip is shown. Opens automatically on the first
    /// pin so pinned snapshots are immediately visible, and hides automatically when cleared.
    var showsPinsStrip = false {
        didSet {
            exitCleanCanvasIfPanelOpened(showsPinsStrip)
        }
    }
    /// Toolbar `?` shortcuts & gestures popover (viewing choice; not saved).
    var showsShortcuts = false
    /// Toolbar Viewport Quality popover (View, Samples, Preview, Denoise, HDR; viewing choice, not saved).
    var showsViewportQuality = false
    /// Toolbar Undo History popover (`⌥⌘Z`; viewing choice, not saved).
    var showsUndoHistory = false
    var inspectorTab: InspectorTab {
        didSet { userDefaults.set(inspectorTab.rawValue, forKey: "inspectorTab") }
    }
    var showsMixer: Bool {
        didSet {
            exitCleanCanvasIfPanelOpened(showsMixer)
            persistWorkspaceLayout()
        }
    }
    var showsTimeline: Bool {
        didSet {
            exitCleanCanvasIfPanelOpened(showsTimeline)
            persistWorkspaceLayout()
        }
    }
    /// Whether the mixer shows its weight per track (step 39), remembered like `showsMixer`.
    var showsMixerWeights: Bool {
        didSet { userDefaults.set(showsMixerWeights, forKey: "showsMixerWeights") }
    }
    /// The inspector's "only animated" switch (step 40b): only the rows that change in the clip.
    /// A viewing choice, off at each launch, so the inspector never opens looking half empty.
    var showsOnlyAnimated = false

    /// The Palette Library's Colors Only switch (step 70c): a palette, Harmonize or a photo then
    /// replaces the colors alone and keeps stop glow, the color source and the Roughness and
    /// Metal drivers. Remembered across launches.
    var appliesColoursOnly: Bool {
        didSet { userDefaults.set(appliesColoursOnly, forKey: "appliesColoursOnly") }
    }

    /// The Backdrop section's "Keep when applying a Mood" (step 71-2): a mood then leaves a
    /// separate backdrop on, where it otherwise makes the backdrop the sky again. How an action
    /// behaves, like Colors Only, so remembered across launches and not saved in a scene.
    var keepsBackdropWithMood: Bool {
        didSet { userDefaults.set(keepsBackdropWithMood, forKey: "keepsBackdropWithMood") }
    }

    @ObservationIgnored private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults) {
        self.userDefaults = userDefaults
        let hasSavedWorkspace = userDefaults.object(forKey: "workspaceMode") != nil
        let mode = WorkspaceMode(remembered: userDefaults.string(forKey: "workspaceMode"))
        workspaceMode = mode
        windowAppearance = WindowAppearance(remembered: userDefaults.string(forKey: "windowAppearance"))
        inspectorTab = InspectorTab(remembered: userDefaults.string(forKey: "inspectorTab"))
        // A panel is as it was left; in a mode never used before, as that mode starts.
        let remembered = { (key: String, fallback: Bool) in
            hasSavedWorkspace ? (userDefaults.object(forKey: key) as? Bool ?? fallback) : fallback
        }
        showsStudioBrowser = remembered("showsStudioBrowser", mode.defaultShowsStudioBrowser)
        let savedDrawerWidth = userDefaults.object(forKey: "studioDrawerWidth") as? Double
        storedStudioDrawerWidth = savedDrawerWidth.map { CGFloat($0).clamped(to: StudioBrowser.widthRange) }
            ?? StudioBrowser.defaultWidth
        let savedInspectorWidth = userDefaults.object(forKey: "inspectorWidth") as? Double
        storedInspectorWidth = savedInspectorWidth.map { CGFloat($0).clamped(to: Inspector.widthRange) }
            ?? Inspector.defaultWidth
        showsInspector = remembered("showsInspector", mode.defaultShowsInspector)
        showsMixer = remembered("showsMixer", mode.defaultShowsMixer)
        showsTimeline = remembered("showsTimeline", mode.defaultShowsTimeline)
        showsMixerWeights = userDefaults.bool(forKey: "showsMixerWeights")
        appliesColoursOnly = userDefaults.bool(forKey: "appliesColoursOnly")
        keepsBackdropWithMood = userDefaults.bool(forKey: "keepsBackdropWithMood")
        prefersInspectorWhenCompact = (mode != .explore) || (!showsStudioBrowser && showsInspector)
    }

    /// Writes all five workspace-layout keys together so toggling one panel after upgrading from
    /// older preferences (without `workspaceMode`) never leaves stale panel flags behind on relaunch.
    /// Skipped while Clean Canvas is hiding/restoring panels so quitting in Clean Canvas preserves
    /// the user's real remembered workspace layout.
    private func persistWorkspaceLayout() {
        guard !isUpdatingCleanCanvas else { return }
        userDefaults.set(workspaceMode.rawValue, forKey: "workspaceMode")
        userDefaults.set(showsStudioBrowser, forKey: "showsStudioBrowser")
        userDefaults.set(showsInspector, forKey: "showsInspector")
        userDefaults.set(showsMixer, forKey: "showsMixer")
        userDefaults.set(showsTimeline, forKey: "showsTimeline")
    }

    private func exitCleanCanvasIfPanelOpened(_ opened: Bool) {
        guard opened, isCleanCanvas, !isUpdatingCleanCanvas else { return }
        isCleanCanvas = false
        cleanCanvasRestore = nil
        onCleanCanvasNotice?(false)
    }

    /// Toggles Clean Canvas (`Tab`), hiding all panels and floating viewport HUD pills or restoring
    /// the exact layout captured before entering Clean Canvas.
    func toggleCleanCanvas(showNotice: Bool = true) {
        setCleanCanvas(!isCleanCanvas, showNotice: showNotice)
    }

    /// Enters or exits Clean Canvas (`Tab`). Entering remembers open panels without overwriting
    /// persisted `UserDefaults` panel preferences; exiting restores them (respecting compact-window
    /// side-panel mutual exclusion and empty pins).
    func setCleanCanvas(_ on: Bool, showNotice: Bool = true) {
        guard isCleanCanvas != on else { return }
        if on {
            cleanCanvasRestore = PanelVisibilitySnapshot(
                showsStudioBrowser: showsStudioBrowser,
                showsInspector: showsInspector,
                showsMixer: showsMixer,
                showsTimeline: showsTimeline,
                showsPinsStrip: showsPinsStrip
            )
            isUpdatingCleanCanvas = true
            defer { isUpdatingCleanCanvas = false }
            isCleanCanvas = true
            showsStudioBrowser = false
            showsInspector = false
            showsMixer = false
            showsTimeline = false
            showsPinsStrip = false
            if showNotice {
                onCleanCanvasNotice?(true)
            }
        } else {
            let restore = cleanCanvasRestore
            cleanCanvasRestore = nil
            isUpdatingCleanCanvas = true
            defer { isUpdatingCleanCanvas = false }
            isCleanCanvas = false
            if let restore {
                if isCompactWindow && restore.showsStudioBrowser && restore.showsInspector {
                    showsStudioBrowser = !prefersInspectorWhenCompact
                    showsInspector = prefersInspectorWhenCompact
                } else {
                    showsStudioBrowser = restore.showsStudioBrowser
                    showsInspector = restore.showsInspector
                }
                showsMixer = restore.showsMixer
                showsTimeline = restore.showsTimeline
                showsPinsStrip = restore.showsPinsStrip && hasPins?() == true
            }
            onCleanCanvasNotice?(false)
        }
    }

    /// Opens the Studio Drawer on its `Vary` tab, remembering how the drawer was so
    /// `closeVariationsTab` can put it back (`AppState.openVariations` picks the scope and rolls).
    func openVariationsTab() {
        let prior: (wasOpen: Bool, tab: StudioBrowserTab, inspectorWasOpen: Bool)? = showsVariations
            ? nil
            : (showsStudioBrowser, studioBrowserTab == .vary ? .presets : studioBrowserTab, showsInspector)
        studioBrowserTab = .vary
        showsStudioBrowser = true
        if let prior {
            preVariationsDrawerState = (wasOpen: prior.wasOpen, tab: prior.tab,
                                        hidInspector: prior.inspectorWasOpen && !showsInspector)
        }
    }

    /// Leaves the `Vary` tab: the drawer goes back to how it was before (and the Inspector comes
    /// back if opening Variations hid it in a compact window), or to `Presets` otherwise.
    func closeVariationsTab() {
        guard showsVariations else { return }
        if let previous = preVariationsDrawerState {
            preVariationsDrawerState = nil
            studioBrowserTab = previous.tab
            showsStudioBrowser = previous.wasOpen
            if previous.hidInspector && (!previous.wasOpen || !isCompactWindow) {
                showsInspector = true
            }
        } else {
            studioBrowserTab = .presets
        }
    }

    /// Switches to `mode` and applies its panel preset (individual panels can still be toggled
    /// manually afterward).
    func applyWorkspaceMode(_ mode: WorkspaceMode) {
        preVariationsDrawerState = nil
        isCleanCanvas = false
        cleanCanvasRestore = nil
        onCleanCanvasNotice?(false)
        workspaceMode = mode
        showsStudioBrowser = mode.defaultShowsStudioBrowser
        showsInspector = mode.defaultShowsInspector
        prefersInspectorWhenCompact = mode != .explore
        showsMixer = mode.defaultShowsMixer
        showsTimeline = mode.defaultShowsTimeline
    }

    /// Updates compact-width state when crossing `WorkspaceMode.compactSidePanelThreshold`.
    /// When shrinking into compact width with both side panels open, keeps whichever side panel
    /// was opened or chosen more recently and hides the opposite one so the viewport stays clear.
    func setCompactWindow(_ compact: Bool) {
        guard isCompactWindow != compact else { return }
        isCompactWindow = compact
        if compact && showsStudioBrowser && showsInspector {
            if prefersInspectorWhenCompact {
                showsStudioBrowser = false
            } else {
                showsInspector = false
            }
        }
    }
}
