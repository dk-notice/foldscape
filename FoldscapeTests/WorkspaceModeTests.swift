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
        #expect(state.workspace.workspaceMode == .explore)
        #expect(state.workspace.windowAppearance == .darkroom)
        #expect(state.workspace.showsStudioBrowser)
        #expect(state.workspace.showsInspector == false)
        #expect(state.workspace.showsMixer)
        #expect(state.workspace.showsTimeline == false)
    }

    @Test func switchingWorkspaceModesAppliesPresetsAndPersistsManualOverrides() {
        let defaults = UserDefaults.ephemeral()
        let state = AppState.forTests(userDefaults: defaults)

        state.workspace.applyWorkspaceMode(.edit)
        #expect(state.workspace.workspaceMode == .edit)
        #expect(state.workspace.showsStudioBrowser == false)
        #expect(state.workspace.showsInspector)
        #expect(state.workspace.showsMixer == false)
        #expect(state.workspace.showsTimeline == false)

        state.workspace.applyWorkspaceMode(.animate)
        #expect(state.workspace.workspaceMode == .animate)
        #expect(state.workspace.showsStudioBrowser == false)
        #expect(state.workspace.showsInspector)
        #expect(state.workspace.showsMixer == false)
        #expect(state.workspace.showsTimeline)

        // Manual override and appearance toggle should persist across relaunches.
        state.workspace.showsMixer = true
        state.workspace.windowAppearance = .system

        let relaunched = AppState.forTests(userDefaults: defaults)
        #expect(relaunched.workspace.workspaceMode == .animate)
        #expect(relaunched.workspace.windowAppearance == .system)
        #expect(relaunched.workspace.showsStudioBrowser == false)
        #expect(relaunched.workspace.showsInspector)
        #expect(relaunched.workspace.showsMixer)
        #expect(relaunched.workspace.showsTimeline)
    }

    @Test func upgradingFromOlderPreferencesWithoutWorkspaceModeStartsCleanlyInExplore() {
        let defaults = UserDefaults.ephemeral()
        // Simulate v2.0 preferences before workspaceMode existed.
        defaults.set(false, forKey: "showsStudioBrowser")
        defaults.set(false, forKey: "showsMixer")

        let state = AppState.forTests(userDefaults: defaults)
        #expect(state.workspace.workspaceMode == .explore)
        #expect(state.workspace.showsStudioBrowser)
        #expect(state.workspace.showsInspector == false)
        #expect(state.workspace.showsMixer)
        #expect(state.workspace.showsTimeline == false)

        // Toggling a single panel must persist the full migrated layout, not resurrect stale v2.0 false flags.
        state.workspace.showsTimeline = true
        let relaunched = AppState.forTests(userDefaults: defaults)
        #expect(relaunched.workspace.workspaceMode == .explore)
        #expect(relaunched.workspace.showsStudioBrowser)
        #expect(relaunched.workspace.showsInspector == false)
        #expect(relaunched.workspace.showsMixer)
        #expect(relaunched.workspace.showsTimeline)
    }

    @Test func compactWindowMutuallyExcludesOppositeSidePanelWhileWideAllowsBoth() {
        let state = AppState.forTests()
        state.workspace.setCompactWindow(false)

        // Wide window allows both Studio Browser and Inspector side by side.
        // Opening Inspector after Studio Browser makes Inspector the more recent side panel, so
        // shrinking into compact width keeps Inspector rather than always closing it.
        state.workspace.showsStudioBrowser = true
        state.workspace.showsInspector = true
        #expect(state.workspace.showsStudioBrowser && state.workspace.showsInspector)

        state.workspace.setCompactWindow(true)
        #expect(state.workspace.showsInspector && state.workspace.showsStudioBrowser == false)

        // Opening Studio Browser while compact closes Inspector, and vice versa.
        state.workspace.showsStudioBrowser = true
        #expect(state.workspace.showsStudioBrowser && state.workspace.showsInspector == false)
        state.workspace.showsInspector = true
        #expect(state.workspace.showsInspector && state.workspace.showsStudioBrowser == false)

        // Opening Studio Browser after Inspector on a wide window keeps Studio Browser on shrink.
        state.workspace.setCompactWindow(false)
        state.workspace.applyWorkspaceMode(.edit)
        state.workspace.showsStudioBrowser = true
        #expect(state.workspace.showsStudioBrowser && state.workspace.showsInspector)
        state.workspace.setCompactWindow(true)
        #expect(state.workspace.showsStudioBrowser && state.workspace.showsInspector == false)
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
        #expect(state.workspace.studioDrawerWidth == StudioBrowser.defaultWidth)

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
        state.workspace.studioDrawerWidth = 900
        #expect(state.workspace.studioDrawerWidth == StudioBrowser.widthRange.upperBound)
        state.workspace.studioDrawerWidth = 100
        #expect(state.workspace.studioDrawerWidth == StudioBrowser.widthRange.lowerBound)
        state.workspace.studioDrawerWidth = 310

        let relaunched = AppState.forTests(userDefaults: defaults)
        #expect(relaunched.workspace.studioDrawerWidth == 310)
    }

    @Test func inspectorWidthClampsPersistsAndDragsLeftToWiden() {
        let defaults = UserDefaults.ephemeral()
        let state = AppState.forTests(userDefaults: defaults)
        #expect(state.workspace.inspectorWidth == Inspector.defaultWidth)

        // Pulling the leading divider left (negative translation) widens the right-hand Inspector,
        // while compact windows cap at compactMaxWidth.
        #expect(Inspector.draggedWidth(from: 310, translation: -40) == 350)
        #expect(Inspector.draggedWidth(from: 310, translation: 20) == 290)
        #expect(Inspector.draggedWidth(from: 310, translation: -500) == Inspector.widthRange.upperBound)
        #expect(Inspector.draggedWidth(from: 310, translation: 500) == Inspector.widthRange.lowerBound)
        #expect(Inspector.draggedWidth(from: 310, translation: -500, isCompactWindow: true) == Inspector.compactMaxWidth)
        #expect(Inspector.effectiveWidth(userWidth: 420, isCompactWindow: true) == Inspector.compactMaxWidth)

        state.workspace.inspectorWidth = 900
        #expect(state.workspace.inspectorWidth == Inspector.widthRange.upperBound)
        state.workspace.inspectorWidth = 100
        #expect(state.workspace.inspectorWidth == Inspector.widthRange.lowerBound)
        state.workspace.inspectorWidth = 345

        let relaunched = AppState.forTests(userDefaults: defaults)
        #expect(relaunched.workspace.inspectorWidth == 345)

        // Pre-existing out-of-range stored values clamp cleanly on launch.
        defaults.set(999.0, forKey: "inspectorWidth")
        #expect(AppState.forTests(userDefaults: defaults).workspace.inspectorWidth == Inspector.widthRange.upperBound)
        defaults.set(50.0, forKey: "inspectorWidth")
        #expect(AppState.forTests(userDefaults: defaults).workspace.inspectorWidth == Inspector.widthRange.lowerBound)
    }

    @Test func cleanCanvasHidesAndRestoresPanelsWithoutOverwritingSavedPreferences() {
        let defaults = UserDefaults.ephemeral()
        let state = AppState.forTests(userDefaults: defaults)
        state.workspace.setCompactWindow(false)
        state.workspace.showsStudioBrowser = true
        state.workspace.showsInspector = true
        state.workspace.showsMixer = true
        state.workspace.showsTimeline = true
        let pin = state.pinSnapshot(SceneModel())
        #expect(state.workspace.showsPinsStrip)

        // Entering Clean Canvas hides every panel without overwriting persisted UserDefaults.
        state.workspace.toggleCleanCanvas(showNotice: false)
        #expect(state.workspace.isCleanCanvas)
        #expect(state.workspace.showsStudioBrowser == false && state.workspace.showsInspector == false && state.workspace.showsMixer == false
                && state.workspace.showsTimeline == false && state.workspace.showsPinsStrip == false)

        let relaunched = AppState.forTests(userDefaults: defaults)
        #expect(relaunched.workspace.isCleanCanvas == false)
        #expect(relaunched.workspace.showsStudioBrowser && relaunched.workspace.showsInspector
                && relaunched.workspace.showsMixer && relaunched.workspace.showsTimeline)

        // Clearing pins while in Clean Canvas keeps Pins hidden on restore; other panels return.
        state.removeSnapshot(id: pin.id)
        state.workspace.toggleCleanCanvas(showNotice: false)
        #expect(state.workspace.isCleanCanvas == false)
        #expect(state.workspace.showsStudioBrowser && state.workspace.showsInspector && state.workspace.showsMixer && state.workspace.showsTimeline)
        #expect(state.workspace.showsPinsStrip == false)

        // Opening any panel manually while in Clean Canvas exits Clean Canvas automatically.
        state.workspace.setCleanCanvas(true, showNotice: false)
        #expect(state.workspace.isCleanCanvas)
        state.workspace.showsInspector = true
        #expect(state.workspace.isCleanCanvas == false)
        #expect(state.workspace.showsInspector && state.workspace.showsStudioBrowser == false)

        // Shrinking to compact width while in Clean Canvas restores the most recently opened side panel.
        state.workspace.setCompactWindow(false)
        state.workspace.applyWorkspaceMode(.explore)
        state.workspace.showsInspector = true
        #expect(state.workspace.showsStudioBrowser && state.workspace.showsInspector)
        state.workspace.setCleanCanvas(true, showNotice: false)
        state.workspace.setCompactWindow(true)
        state.workspace.setCleanCanvas(false, showNotice: false)
        #expect(state.workspace.showsInspector && state.workspace.showsStudioBrowser == false)
    }

    @Test func previewResolutionAndFrameRateFloorPersistAcrossLaunches() {
        let defaults = UserDefaults.ephemeral()
        let state = AppState.forTests(userDefaults: defaults)
        #expect(state.viewport.previewResolution == .auto)
        #expect(state.viewport.previewFrameRateFloor == .fps60)

        state.viewport.previewResolution = .full
        #expect(AppState.forTests(userDefaults: defaults).viewport.previewResolution == .full)

        state.viewport.previewResolution = .p360
        state.viewport.previewFrameRateFloor = .fps120

        let relaunched = AppState.forTests(userDefaults: defaults)
        #expect(relaunched.viewport.previewResolution == .p360)
        #expect(relaunched.viewport.previewFrameRateFloor == .fps120)

        defaults.set("bogus", forKey: "previewResolution")
        defaults.set(77, forKey: "previewFrameRateFloor")
        let fallback = AppState.forTests(userDefaults: defaults)
        #expect(fallback.viewport.previewResolution == .auto)
        #expect(fallback.viewport.previewFrameRateFloor == .fps60)
    }
}
