import Foundation
import Testing
@testable import Foldscape

/// Workspace modes (`Explore | Edit | Animate`), Darkroom appearance preference, decoupled
/// Mixer/Timeline persistence, compact-window side-panel mutual exclusion, Viewport Quality
/// summary labels, and Studio Drawer / Inspector width clamping and persistence.
@MainActor
struct WorkspaceModeTests {
    @Test func freshLaunchStartsInExploreDarkroomWithDecoupledMixerOnly() {
        let state = AppState.forTests()
        #expect(state.workspaceMode == .explore)
        #expect(state.windowAppearance == .darkroom)
        #expect(state.showsStudioBrowser)
        #expect(!state.showsInspector)
        #expect(state.showsMixer)
        #expect(!state.showsTimeline)
    }

    @Test func switchingWorkspaceModesAppliesPresetsAndPersistsManualOverrides() {
        let defaults = UserDefaults.ephemeral()
        let state = AppState.forTests(userDefaults: defaults)

        state.applyWorkspaceMode(.edit)
        #expect(state.workspaceMode == .edit)
        #expect(!state.showsStudioBrowser)
        #expect(state.showsInspector)
        #expect(!state.showsMixer)
        #expect(!state.showsTimeline)

        state.applyWorkspaceMode(.animate)
        #expect(state.workspaceMode == .animate)
        #expect(!state.showsStudioBrowser)
        #expect(state.showsInspector)
        #expect(!state.showsMixer)
        #expect(state.showsTimeline)

        // Manual override and appearance toggle should persist across relaunches.
        state.showsMixer = true
        state.windowAppearance = .system

        let relaunched = AppState.forTests(userDefaults: defaults)
        #expect(relaunched.workspaceMode == .animate)
        #expect(relaunched.windowAppearance == .system)
        #expect(!relaunched.showsStudioBrowser)
        #expect(relaunched.showsInspector)
        #expect(relaunched.showsMixer)
        #expect(relaunched.showsTimeline)
    }

    @Test func upgradingFromOlderPreferencesWithoutWorkspaceModeStartsCleanlyInExplore() {
        let defaults = UserDefaults.ephemeral()
        // Simulate v2.0 preferences before workspaceMode existed.
        defaults.set(false, forKey: "showsStudioBrowser")
        defaults.set(false, forKey: "showsMixer")

        let state = AppState.forTests(userDefaults: defaults)
        #expect(state.workspaceMode == .explore)
        #expect(state.showsStudioBrowser)
        #expect(!state.showsInspector)
        #expect(state.showsMixer)
        #expect(!state.showsTimeline)

        // Toggling a single panel must persist the full migrated layout, not resurrect stale v2.0 false flags.
        state.showsTimeline = true
        let relaunched = AppState.forTests(userDefaults: defaults)
        #expect(relaunched.workspaceMode == .explore)
        #expect(relaunched.showsStudioBrowser)
        #expect(!relaunched.showsInspector)
        #expect(relaunched.showsMixer)
        #expect(relaunched.showsTimeline)
    }

    @Test func compactWindowMutuallyExcludesOppositeSidePanelWhileWideAllowsBoth() {
        let state = AppState.forTests()
        state.setCompactWindow(false)

        // Wide window allows both Studio Browser and Inspector side by side.
        state.showsStudioBrowser = true
        state.showsInspector = true
        #expect(state.showsStudioBrowser && state.showsInspector)

        // Shrinking into compact width in Explore keeps Studio Browser and closes Inspector.
        state.setCompactWindow(true)
        #expect(state.showsStudioBrowser && !state.showsInspector)

        // Opening Inspector while compact closes Studio Browser, and vice versa.
        state.showsInspector = true
        #expect(state.showsInspector && !state.showsStudioBrowser)
        state.showsStudioBrowser = true
        #expect(state.showsStudioBrowser && !state.showsInspector)

        // Shrinking into compact width in Edit keeps Inspector and closes Studio Browser.
        state.setCompactWindow(false)
        state.applyWorkspaceMode(.edit)
        state.showsStudioBrowser = true
        #expect(state.showsStudioBrowser && state.showsInspector)
        state.setCompactWindow(true)
        #expect(state.showsInspector && !state.showsStudioBrowser)
    }

    @Test func viewportQualitySummaryFormatsShadedDebugAndCompactLabels() {
        #expect(ViewportQualityPopover.summary(view: .shaded, samples: 256, denoise: true, compact: false) == "256 · Denoise")
        #expect(ViewportQualityPopover.summary(view: .shaded, samples: 1024, denoise: false, compact: false) == "1024 · Raw")
        #expect(ViewportQualityPopover.summary(view: .shaded, samples: 256, denoise: true, compact: true) == "256")
        #expect(ViewportQualityPopover.summary(view: .normals, samples: 256, denoise: true, compact: false) == "Normals")
        #expect(ViewportQualityPopover.summary(view: .normals, samples: 256, denoise: true, compact: true) == "Normals")
    }

    @Test func studioDrawerWidthClampsPersistsAndAutoWidensOnVary() {
        let defaults = UserDefaults.ephemeral()
        let state = AppState.forTests(userDefaults: defaults)
        #expect(state.studioDrawerWidth == StudioBrowser.defaultWidth)

        // Vary auto-widens from default width to comfortable 3×3 width on wide windows.
        #expect(StudioBrowser.effectiveWidth(userWidth: 256, tab: .presets, isCompactWindow: false) == 256)
        #expect(StudioBrowser.effectiveWidth(userWidth: 256, tab: .vary, isCompactWindow: false) == StudioBrowser.varyIdealWidth)

        // A user width wider than Vary's ideal is respected, while compact windows cap at compactMaxWidth.
        #expect(StudioBrowser.effectiveWidth(userWidth: 420, tab: .vary, isCompactWindow: false) == 420)
        #expect(StudioBrowser.effectiveWidth(userWidth: 420, tab: .vary, isCompactWindow: true) == StudioBrowser.compactMaxWidth)
        #expect(StudioBrowser.dragWidthRange(tab: .presets, isCompactWindow: false) == StudioBrowser.widthRange)
        #expect(StudioBrowser.dragWidthRange(tab: .vary, isCompactWindow: false)
                == StudioBrowser.varyIdealWidth...StudioBrowser.widthRange.upperBound)
        #expect(StudioBrowser.dragWidthRange(tab: .vary, isCompactWindow: true)
                == StudioBrowser.varyIdealWidth...StudioBrowser.compactMaxWidth)

        // Out-of-range widths clamp cleanly and persist across relaunches.
        state.studioDrawerWidth = 900
        #expect(state.studioDrawerWidth == StudioBrowser.widthRange.upperBound)
        state.studioDrawerWidth = 100
        #expect(state.studioDrawerWidth == StudioBrowser.widthRange.lowerBound)
        state.studioDrawerWidth = 310

        let relaunched = AppState.forTests(userDefaults: defaults)
        #expect(relaunched.studioDrawerWidth == 310)
    }

    @Test func inspectorWidthClampsPersistsAndDragsLeftToWiden() {
        let defaults = UserDefaults.ephemeral()
        let state = AppState.forTests(userDefaults: defaults)
        #expect(state.inspectorWidth == Inspector.defaultWidth)

        // Pulling the leading divider left (negative translation) widens the right-hand Inspector,
        // while compact windows cap at compactMaxWidth.
        #expect(Inspector.draggedWidth(from: 310, translation: -40) == 350)
        #expect(Inspector.draggedWidth(from: 310, translation: 20) == 290)
        #expect(Inspector.draggedWidth(from: 310, translation: -500) == Inspector.widthRange.upperBound)
        #expect(Inspector.draggedWidth(from: 310, translation: 500) == Inspector.widthRange.lowerBound)
        #expect(Inspector.draggedWidth(from: 310, translation: -500, isCompactWindow: true) == Inspector.compactMaxWidth)
        #expect(Inspector.effectiveWidth(userWidth: 420, isCompactWindow: true) == Inspector.compactMaxWidth)

        state.inspectorWidth = 900
        #expect(state.inspectorWidth == Inspector.widthRange.upperBound)
        state.inspectorWidth = 100
        #expect(state.inspectorWidth == Inspector.widthRange.lowerBound)
        state.inspectorWidth = 345

        let relaunched = AppState.forTests(userDefaults: defaults)
        #expect(relaunched.inspectorWidth == 345)

        // Pre-existing out-of-range stored values clamp cleanly on launch.
        defaults.set(999.0, forKey: "inspectorWidth")
        #expect(AppState.forTests(userDefaults: defaults).inspectorWidth == Inspector.widthRange.upperBound)
        defaults.set(50.0, forKey: "inspectorWidth")
        #expect(AppState.forTests(userDefaults: defaults).inspectorWidth == Inspector.widthRange.lowerBound)
    }
}
