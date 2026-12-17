import Foundation
import Testing
@testable import Foldscape

/// Workspace modes (`Explore | Edit | Animate`), Darkroom appearance preference, decoupled
/// Mixer/Timeline persistence, compact-window side-panel mutual exclusion, and Viewport Quality
/// summary labels (step 52a).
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
}
