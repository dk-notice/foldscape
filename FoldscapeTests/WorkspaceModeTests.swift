import Foundation
import Testing
@testable import Foldscape

/// Workspace modes (`Explore | Edit | Animate`), Darkroom appearance preference, decoupled
/// Mixer/Timeline persistence, compact-window side-panel mutual exclusion, Viewport Quality
/// summary labels, and Studio Drawer / Inspector width clamping and persistence.
@Suite(.tags(.model))
@MainActor
struct WorkspaceModeTests {
    @Test func freshLaunchStartsInExploreDarkroomWithDecoupledMixerOnly() {
        let state = AppState.forTests()
        #expect(state.workspaceMode == .explore)
        #expect(state.windowAppearance == .darkroom)
        #expect(state.showsStudioBrowser)
        #expect(state.showsInspector == false)
        #expect(state.showsMixer)
        #expect(state.showsTimeline == false)
    }

    @Test func switchingWorkspaceModesAppliesPresetsAndPersistsManualOverrides() {
        let defaults = UserDefaults.ephemeral()
        let state = AppState.forTests(userDefaults: defaults)

        state.applyWorkspaceMode(.edit)
        #expect(state.workspaceMode == .edit)
        #expect(state.showsStudioBrowser == false)
        #expect(state.showsInspector)
        #expect(state.showsMixer == false)
        #expect(state.showsTimeline == false)

        state.applyWorkspaceMode(.animate)
        #expect(state.workspaceMode == .animate)
        #expect(state.showsStudioBrowser == false)
        #expect(state.showsInspector)
        #expect(state.showsMixer == false)
        #expect(state.showsTimeline)

        // Manual override and appearance toggle should persist across relaunches.
        state.showsMixer = true
        state.windowAppearance = .system

        let relaunched = AppState.forTests(userDefaults: defaults)
        #expect(relaunched.workspaceMode == .animate)
        #expect(relaunched.windowAppearance == .system)
        #expect(relaunched.showsStudioBrowser == false)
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
        #expect(state.showsInspector == false)
        #expect(state.showsMixer)
        #expect(state.showsTimeline == false)

        // Toggling a single panel must persist the full migrated layout, not resurrect stale v2.0 false flags.
        state.showsTimeline = true
        let relaunched = AppState.forTests(userDefaults: defaults)
        #expect(relaunched.workspaceMode == .explore)
        #expect(relaunched.showsStudioBrowser)
        #expect(relaunched.showsInspector == false)
        #expect(relaunched.showsMixer)
        #expect(relaunched.showsTimeline)
    }

    @Test func compactWindowMutuallyExcludesOppositeSidePanelWhileWideAllowsBoth() {
        let state = AppState.forTests()
        state.setCompactWindow(false)

        // Wide window allows both Studio Browser and Inspector side by side.
        // Opening Inspector after Studio Browser makes Inspector the more recent side panel, so
        // shrinking into compact width keeps Inspector rather than always closing it.
        state.showsStudioBrowser = true
        state.showsInspector = true
        #expect(state.showsStudioBrowser && state.showsInspector)

        state.setCompactWindow(true)
        #expect(state.showsInspector && state.showsStudioBrowser == false)

        // Opening Studio Browser while compact closes Inspector, and vice versa.
        state.showsStudioBrowser = true
        #expect(state.showsStudioBrowser && state.showsInspector == false)
        state.showsInspector = true
        #expect(state.showsInspector && state.showsStudioBrowser == false)

        // Opening Studio Browser after Inspector on a wide window keeps Studio Browser on shrink.
        state.setCompactWindow(false)
        state.applyWorkspaceMode(.edit)
        state.showsStudioBrowser = true
        #expect(state.showsStudioBrowser && state.showsInspector)
        state.setCompactWindow(true)
        #expect(state.showsStudioBrowser && state.showsInspector == false)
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

        // Releasing a divider drag at Vary's minimum width preserves a narrower remembered width,
        // while dragging wider than Vary's floor (or narrowing from a wider width) updates it.
        #expect(StudioBrowser.updatedUserWidth(afterDragTo: 336, currentUserWidth: 256,
                                               tab: .vary, isCompactWindow: false) == 256)
        #expect(StudioBrowser.updatedUserWidth(afterDragTo: 290, currentUserWidth: 256,
                                               tab: .vary, isCompactWindow: false) == 256)
        #expect(StudioBrowser.updatedUserWidth(afterDragTo: 400, currentUserWidth: 256,
                                               tab: .vary, isCompactWindow: false) == 400)
        #expect(StudioBrowser.updatedUserWidth(afterDragTo: 336, currentUserWidth: 400,
                                               tab: .vary, isCompactWindow: false) == 336)
        #expect(StudioBrowser.updatedUserWidth(afterDragTo: 280, currentUserWidth: 256,
                                               tab: .presets, isCompactWindow: false) == 280)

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

    @Test func cleanCanvasHidesAndRestoresPanelsWithoutOverwritingSavedPreferences() {
        let defaults = UserDefaults.ephemeral()
        let state = AppState.forTests(userDefaults: defaults)
        state.setCompactWindow(false)
        state.showsStudioBrowser = true
        state.showsInspector = true
        state.showsMixer = true
        state.showsTimeline = true
        let pin = state.pinSnapshot(SceneModel())
        #expect(state.showsPinsStrip)

        // Entering Clean Canvas hides every panel without overwriting persisted UserDefaults.
        state.toggleCleanCanvas(showNotice: false)
        #expect(state.isCleanCanvas)
        #expect(state.showsStudioBrowser == false && state.showsInspector == false && state.showsMixer == false
                && state.showsTimeline == false && state.showsPinsStrip == false)

        let relaunched = AppState.forTests(userDefaults: defaults)
        #expect(relaunched.isCleanCanvas == false)
        #expect(relaunched.showsStudioBrowser && relaunched.showsInspector
                && relaunched.showsMixer && relaunched.showsTimeline)

        // Clearing pins while in Clean Canvas keeps Pins hidden on restore; other panels return.
        state.removeSnapshot(id: pin.id)
        state.toggleCleanCanvas(showNotice: false)
        #expect(state.isCleanCanvas == false)
        #expect(state.showsStudioBrowser && state.showsInspector && state.showsMixer && state.showsTimeline)
        #expect(state.showsPinsStrip == false)

        // Opening any panel manually while in Clean Canvas exits Clean Canvas automatically.
        state.setCleanCanvas(true, showNotice: false)
        #expect(state.isCleanCanvas)
        state.showsInspector = true
        #expect(state.isCleanCanvas == false)
        #expect(state.showsInspector && state.showsStudioBrowser == false)

        // Shrinking to compact width while in Clean Canvas restores the most recently opened side panel.
        state.setCompactWindow(false)
        state.applyWorkspaceMode(.explore)
        state.showsInspector = true
        #expect(state.showsStudioBrowser && state.showsInspector)
        state.setCleanCanvas(true, showNotice: false)
        state.setCompactWindow(true)
        state.setCleanCanvas(false, showNotice: false)
        #expect(state.showsInspector && state.showsStudioBrowser == false)
    }

    @Test func previewResolutionAndFrameRateFloorPersistAcrossLaunches() {
        let defaults = UserDefaults.ephemeral()
        let state = AppState.forTests(userDefaults: defaults)
        #expect(state.previewResolution == .auto)
        #expect(state.previewFrameRateFloor == .fps60)

        state.previewResolution = .full
        #expect(AppState.forTests(userDefaults: defaults).previewResolution == .full)

        state.previewResolution = .p360
        state.previewFrameRateFloor = .fps120

        let relaunched = AppState.forTests(userDefaults: defaults)
        #expect(relaunched.previewResolution == .p360)
        #expect(relaunched.previewFrameRateFloor == .fps120)

        defaults.set("bogus", forKey: "previewResolution")
        defaults.set(77, forKey: "previewFrameRateFloor")
        let fallback = AppState.forTests(userDefaults: defaults)
        #expect(fallback.previewResolution == .auto)
        #expect(fallback.previewFrameRateFloor == .fps60)
    }
}
