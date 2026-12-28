import Foundation
import Testing
@testable import Foldscape

/// Inspector navigation (step 40b): a section's track from its marks, its ◀ ▶ (the track's key
/// before or after the cursor), its ◆ (a key in that track only), which strip row a jump selects,
/// and when the "only animated" switch has anything to show. `InspectorMarkTests` checks that
/// every section heading's marks name one track.
@Suite(.tags(.model))
@MainActor
struct SectionKeysTests {
    // MARK: Which track

    @Test func aPathsTrackIsItsSettingsTrack() {
        #expect(TrackSetting.track(of: "camera.yaw") == .camera)
        #expect(TrackSetting.track(of: "lights[1].colour") == .lights)
        #expect(TrackSetting.track(of: "sunAzimuth") == .lights)
        #expect(TrackSetting.track(of: "fog") == .sky)
        #expect(TrackSetting.track(of: "post.grade") == .post)
        #expect(TrackSetting.track(of: "placement.position[0]") == .placement)
        #expect(TrackSetting.track(of: "cameraman") == nil)
    }

    @Test func aSectionHasATrackOnlyWhenItsMarksShareOne() {
        #expect(Track.Name.holding(["skyBrightness", "haloSize", "bounces"]) == .sky)
        #expect(Track.Name.holding(["fractal.shape", "fractal.shapeMorph"]) == .shape)
        #expect(Track.Name.holding(["camera.yaw", "lens"]) == nil)
        #expect(Track.Name.holding(["nothing"]) == nil)
        #expect(Track.Name.holding([]) == nil)
    }

    /// The tabs' dots and an empty tab's line go by the tab each setting's row is on: every
    /// setting on one tab, every tab holding some. It goes by setting, not track, since the Sky
    /// track is on two tabs: the sky on Light, fog and the ground on World (step 68c). Since
    /// step 70a the fractal and the material are each on two tabs, by lists of their parts'
    /// names: every saved value is asked, and every listed name must be a part that exists, or
    /// a renamed one would move to the other tab unseen.
    @Test func everySettingIsOnExactlyOneTab() {
        let tabs = (TrackSetting.all.map(\.name) + SettingName.all.map(\.path)).map(InspectorTab.showing)
        #expect(!tabs.contains(nil), "every setting's row is on a tab")
        #expect(Set(tabs.compactMap(\.self)) == Set(InspectorTab.allCases), "no tab is left without a dot")
        func parts(of setting: String) -> Set<Substring> {
            Set(SettingName.all.map { $0.path.split(whereSeparator: { $0 == "." || $0 == "[" }) }
                .filter { $0.first == setting[...] }.compactMap { $0.dropFirst().first })
        }
        #expect(InspectorTab.fractalSettingsOnTransform.isSubset(of: parts(of: "fractal")))
        #expect(InspectorTab.materialSettingsOnColour.isSubset(of: parts(of: "material")))
        #expect(InspectorTab.showing("fog.density") == .world)
        #expect(InspectorTab.showing("ground") == .world)
        // The backdrop's rows are World's since step 71-2; the sky that lights stays on Light.
        #expect(InspectorTab.showing("backgroundBrightness") == .world)
        #expect(InspectorTab.showing("separateBackground") == .world)
        #expect(InspectorTab.showing("skyBrightness") == .light)
        #expect(InspectorTab.showing("lights[1].colour") == .light)
        #expect(InspectorTab.showing("lens") == .camera)
        #expect(InspectorTab.showing("post.grade") == .post)
        #expect(InspectorTab.showing("placement.position[0]") == .transform)
        // One path from each section of the tabs step 70a split.
        #expect(InspectorTab.showing("fractal.scale") == .fractal)
        #expect(InspectorTab.showing("fractal.shapeMorph") == .fractal)
        #expect(InspectorTab.showing("fractal.planes[1].offset") == .fractal)
        #expect(InspectorTab.showing("fractal.schedule") == .fractal)
        #expect(InspectorTab.showing("fractal.preTransform") == .transform)
        #expect(InspectorTab.showing("fractal.warp") == .transform)
        #expect(InspectorTab.showing("fractal.slice4D") == .transform)
        #expect(InspectorTab.showing("fractal.cutout") == .transform)
        #expect(InspectorTab.showing("material.gradientColours[2]") == .colour)
        #expect(InspectorTab.showing("material.slopeAmount") == .colour)
        #expect(InspectorTab.showing("material.roughness") == .surface)
        #expect(InspectorTab.showing("material.cutFace.roughness") == .surface)
        #expect(InspectorTab.showing("fractal") == .fractal, "the whole fractal: the first of its two tabs")
        #expect(InspectorTab.showing("cameraman") == nil)
        #expect(InspectorTab.showing(anyOf: ["fog", "bounces", "nothing"]) == [.world, .light])
    }

    /// A click on a key opens the row's own tab unless all the key changes is on another. A
    /// lane's key on one of its tracks alone goes by that track's tab.
    @Test func aKeyOpensTheTabOfWhatItChanges() {
        let sky = KeyRow.track(.sky), look = KeyRow.lane(.look)
        #expect(sky.inspectorTab(forKeyOn: [.sky], changing: ["fog"]) == .world)
        #expect(sky.inspectorTab(forKeyOn: [.sky], changing: ["fog", "skyBrightness"]) == .light)
        #expect(sky.inspectorTab(forKeyOn: [.sky], changing: []) == .light, "a track's first key changes nothing")
        #expect(look.inspectorTab(forKeyOn: [.lens, .post], changing: ["post.exposure"]) == .post)
        #expect(look.inspectorTab(forKeyOn: [.lens, .post], changing: ["lens", "post.exposure"]) == .camera)
        #expect(look.inspectorTab(forKeyOn: [.lens, .post], changing: []) == .camera)
        #expect(look.inspectorTab(forKeyOn: [.post], changing: []) == .post, "the lane's first Post key")
        #expect(KeyRow.track(.post).inspectorTab(forKeyOn: [.post], changing: []) == .post)
        #expect(KeyRow.allKeys.inspectorTab(forKeyOn: [.sky], changing: ["fog"]) == nil, "All keys leaves the tab alone")
        // Step 70a: the Shape and Surface tracks are each on two tabs.
        let shape = KeyRow.lane(.shape), surface = KeyRow.lane(.surface)
        #expect(shape.inspectorTab(forKeyOn: [.shape], changing: ["fractal.warp"]) == .transform)
        #expect(shape.inspectorTab(forKeyOn: [.shape], changing: ["fractal.warp", "fractal.scale"]) == .fractal)
        #expect(shape.inspectorTab(forKeyOn: [.shape], changing: []) == .fractal)
        #expect(KeyRow.track(.placement).inspectorTab(forKeyOn: [.placement], changing: []) == .transform)
        #expect(surface.inspectorTab(forKeyOn: [.surface], changing: ["material.gradientColours[0]"]) == .colour)
        #expect(surface.inspectorTab(forKeyOn: [.surface], changing: ["material.roughness"]) == .surface)
        #expect(surface.inspectorTab(forKeyOn: [.surface], changing: []) == .surface)
    }

    /// The same through a real timeline: a Post key alone on the closed Look lane.
    @Test func aLanesFirstPostKeyOpensPost() {
        var timeline = Timeline()
        timeline.addKey(SceneModel(), at: 0, in: [.post])
        #expect(KeyRow.lane(.look).inspectorTab(forKeyAt: 0, in: timeline) == .post)
        #expect(KeyRow.allKeys.inspectorTab(forKeyAt: 0, in: timeline) == nil)
    }

    // MARK: ◀ ▶

    /// Camera keys at 0 and 4 s, Surface keys at 1 and 3 s.
    @Test func theArrowsStepThroughOneTracksKeys() {
        let timeline = LaneTests.twoSchedules().timeline
        #expect(timeline.nextKeyTime(after: 0, in: [.camera]) == 4)
        #expect(timeline.previousKeyTime(before: 3, in: [.camera]) == 0)
        #expect(timeline.nextKeyTime(after: 4, in: [.camera]) == nil)
        #expect(timeline.previousKeyTime(before: 0, in: [.camera]) == nil)
        // On a key, that key is skipped; a hair off it counts as on it.
        #expect(timeline.nextKeyTime(after: 1, in: [.surface]) == 3)
        #expect(timeline.previousKeyTime(before: 1 + Timeline.minimumGap / 4, in: [.surface]) == nil)
        #expect(timeline.nextKeyTime(after: 2, in: [.lights]) == nil)
        // The strip's Previous / Next Key still go by every track, to the ends past the last.
        #expect(timeline.nextKeyTime(after: 0) == 1 && timeline.nextKeyTime(after: 4) == timeline.length)
        #expect(timeline.previousKeyTime(before: 0.5) == 0)
    }

    /// A jump selects the row standing for the track: its own row in an open lane, else its lane,
    /// else All keys.
    @Test func aJumpSelectsTheTracksShownRow() {
        let open = KeyRow.shown(lanes: true, open: [.shape])
        #expect(KeyRow.showing(.placement, in: open) == .track(.placement))
        #expect(KeyRow.showing(.camera, in: open) == .lane(.camera))
        #expect(KeyRow.showing(.sky, in: open) == .lane(.light))
        #expect(KeyRow.showing(.sky, in: KeyRow.shown(lanes: false, open: [])) == .allKeys)
    }

    @Test func aJumpMovesTheCursorAndSelectsThatTracksKey() {
        let state = AppState.forTests()
        state.document = LaneTests.twoSchedules()
        state.currentTime = 2
        state.goToKey(of: .camera, forward: true)
        #expect(state.currentTime == 4)
        #expect(state.selectedRow == KeyRow.showing(.camera, in: state.keyRows))
        #expect(state.selectedKeyRow.tracks.contains(.camera))
        state.goToKey(of: .surface, forward: false)
        #expect(state.currentTime == 3)
        state.goToKey(of: .surface, forward: true)  // none after: stays
        #expect(state.currentTime == 3)
    }

    /// A closed lane of two tracks opens, so the jump selects the track's own key: on the
    /// closed lane's mark Delete Key would delete the other track's key there too.
    @Test func aJumpIntoATwoTrackLaneOpensItAndKeepsToTheTrack() {
        let state = AppState.forTests()
        // The test host shares the app's preferences: put the lanes back as they were.
        let (lanes, open) = (state.timelineView.showsLanes, state.timelineView.openLanes)
        defer { state.timelineView.showsLanes = lanes; state.timelineView.openLanes = open }
        state.timelineView.showsLanes = true
        state.timelineView.openLanes = []
        var document = SceneDocument()
        document.addKey(LaneTests.a, at: 0, in: [.placement, .shape])
        document.addKey(LaneTests.b, at: 2, in: [.placement, .shape])
        state.document = document
        state.goToKey(of: .placement, forward: true)
        #expect(state.currentTime == 2 && state.timelineView.openLanes == [.shape])
        #expect(state.selectedKeyRow == .track(.placement))
        state.deleteSelectedKey()
        #expect(state.timeline.track(.placement).keys.map(\.time) == [0])
        #expect(state.timeline.track(.shape).keys.map(\.time) == [0, 2])
    }

    // MARK: ◆

    @Test func theDiamondKeysOnlyItsTrack() {
        let state = AppState.forTests()
        state.undoManager = UndoManager.groupedByHand()
        state.document = LaneTests.twoSchedules()
        state.currentTime = 2
        state.undoManager?.asOneEvent { state.addKey(of: .surface) }
        let timeline = state.timeline
        #expect(timeline.track(.surface).keys.map(\.time) == [1, 2, 3])
        #expect(timeline.track(.camera).keys.map(\.time) == [0, 4])
        #expect(state.currentTime == 2 && state.selectedKeyRow.tracks.contains(.surface))
        #expect(state.undoManager?.undoActionName == "Add Surface Key")
    }

    // MARK: Only animated

    @Test func theSwitchHasSomethingToShowOnlyWhenSomethingChanges() {
        var document = SceneDocument()
        #expect(document.timeline.animatesAnything == false)
        document.addKey(LaneTests.a, at: 0, in: [.camera])
        document.addKey(LaneTests.a, at: 2, in: [.camera])  // the same view twice: nothing moves
        #expect(document.timeline.animatesAnything == false)
        #expect(LaneTests.twoSchedules().timeline.animatesAnything)

        let state = AppState.forTests()
        state.workspace.showsOnlyAnimated = true
        #expect(state.filtersInspector == false)  // nothing changes: every row stays
        state.document = LaneTests.twoSchedules()
        #expect(state.filtersInspector)
    }
}
