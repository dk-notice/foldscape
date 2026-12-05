import Foundation
import Observation

/// The live model the UI edits. SwiftUI views redraw when it changes, and the viewport
/// hands the renderer a copy each frame.
///
/// Undo covers the fractal, lighting, material, lens and post: everything but the camera. The camera
/// is where you're looking, not part of the picture's content:
/// orbiting for a minute shouldn't bury a shape change under dozens of undo steps, and
/// undoing a single camera field after moving around would land on a view you never had.
/// Reset Camera (⌘0) is the way home.
///
/// With a timeline (step 12d) the scene the inspector edits depends on the cursor (`scene`): the
/// key under it, or between keys their blend, where an edit adds a key first. Keys hold cameras
/// too; those still aren't undone, except that a key's camera comes and goes with the key.
@Observable
final class AppState {
    /// The scene while the timeline is empty. With keys, they hold the scenes and this waits.
    private(set) var liveScene = SceneModel()
    /// The animation: keys of whole scenes (step 12d). Saved and undone with the scene.
    private(set) var timeline = Timeline()
    /// Where the timeline's cursor is, in seconds. A viewing choice: not saved, not undone.
    var currentTime: Double {
        get { cursorTime }
        set {
            commitMovingCamera()  // into the scene at the old cursor, where it was moved
            cursorTime = newValue.clamped(to: 0...timeline.length)
        }
    }
    // (A `didSet` that clamps would call itself forever under @Observable.)
    private var cursorTime: Double = 0
    /// Set while the timeline plays (`AppState+Timeline`). A viewing choice, like the cursor.
    var playback: Playback?
    /// Whether playback starts again at the end. A viewing choice.
    var loops = true
    /// The crossfader towards a stored B (step 12a). Saved and undone with the scene.
    var mixer = Mixer()
    /// The camera while the mouse or trackpad moves it, before it's written into the scene
    /// (`AppState+CameraMove`). Not observed, on purpose: writing the scene at every mouse
    /// event made SwiftUI lay out the whole window each time, which left the renderer too
    /// little of the main thread (16 fps instead of 30, step 18a). `scene` and `shownScene`
    /// include it, so everything that reads them sees the camera where it is.
    @ObservationIgnored var movingCamera: OrbitCamera?
    /// A mouse wheel's commit, waiting for the wheel to stay still (`AppState+CameraMove`).
    @ObservationIgnored var stillWheelCommit: Task<Void, Never>?
    /// Measure where View → Frame Shape and View → Get Out take the camera (`AppState+Framing`).
    /// Set by `MetalViewport`, which holds the renderer: scene (+ window aspect) → camera, or nil.
    @ObservationIgnored var measureFraming: ((SceneModel, _ aspect: Double) async -> OrbitCamera?)?
    @ObservationIgnored var measureGetOut: ((SceneModel) async -> OrbitCamera?)?
    /// True while one of them is measuring, so a second press waits its turn instead of racing it.
    @ObservationIgnored var isMeasuringCamera = false
    /// Measures the shape's lowest point for Show Ground and Touch Shape (`AppState+Ground`), set
    /// by `MetalViewport` like the two above: scene → world height, or nil when no shape is seen.
    @ObservationIgnored var measureLowestPoint: ((SceneModel) async -> Double?)?
    @ObservationIgnored var isMeasuringGround = false
    /// The light while a drag in the picture swings a light (`AppState+LightMove`), unobserved
    /// like `movingCamera` and written into the scene, as one undo step, when the drag ends.
    @ObservationIgnored var movingLighting: Lighting?
    /// The fractal's placement while a Fractal drag in the picture turns or slides it
    /// (`AppState+PlacementMove`), unobserved and committed the same way.
    @ObservationIgnored var movingPlacement: Placement?
    /// What a drag in the picture moves (step 21a). A viewing choice: not saved, not undone.
    var moveTarget = MoveTarget.camera
    /// The light the Light tab shows, the light ball rings and a Light drag moves (steps 23a,
    /// 23b); read it through `shownLight`, which falls back when an extra light goes. A viewing choice.
    var selectedLight = LightChoice.sun
    /// The headlight as it was when last switched off or removed, so switching it on again
    /// brings back its beam, brightness and colour. For this run of the app only: not saved,
    /// not undone (undoing the switch brings the light back by itself).
    var lastHeadlight: Light?
    /// While the Solo button is held: the window shows only the shown light (`pictureScene`).
    /// A viewing choice; the scene, final renders and presets never see it.
    var solosLight = false

    /// The key under the timeline's cursor, if any: the one the inspector edits.
    var keyIndexAtCursor: Int? { timeline.keyIndex(at: currentTime) }
    /// The cursor is between keys (or before the first, after the last): the picture is the
    /// timeline's, and an edit adds a key there.
    var isBetweenKeys: Bool { !timeline.isEmpty && keyIndexAtCursor == nil }

    /// End A of the mixer: the scene the inspector edits. Without keys the live scene; on a key
    /// that key's scene; between keys the timeline's blend there. Setting it (the camera, from the
    /// viewport and the Camera tab) is not undoable, except that between keys it adds a key at
    /// the cursor, which is ("Add Key").
    var scene: SceneModel {
        get {
            var scene = editedScene
            if let movingCamera { scene.camera = movingCamera }
            if let movingLighting { scene.lighting = movingLighting }
            if let movingPlacement { scene.placement = movingPlacement }
            return scene
        }
        set {
            // The new value was read from `scene`, so it carries the moving camera: written now.
            movingCamera = nil
            // A light or placement still being dragged is written by its own commit, as an undo step.
            var newValue = newValue
            if movingLighting != nil { newValue.lighting = editedScene.lighting }
            if movingPlacement != nil { newValue.placement = editedScene.placement }
            // The new value was worked out from the scene at the cursor, not the playing picture:
            // stop instead, and let the next move act on the paused picture.
            if isPlaying { pause(); return }
            if timeline.isEmpty {
                liveScene = newValue
            } else if let i = keyIndexAtCursor {
                timeline.setScene(newValue, ofKeyAt: i)
            } else {
                set(undoable(editing: newValue), actionName: "Add Key")
            }
        }
    }

    /// The scene the inspector edits as stored, without a camera still being moved.
    private var editedScene: SceneModel {
        guard !timeline.isEmpty else { return liveScene }
        if let i = keyIndexAtCursor { return timeline.keys[i].scene }
        return timeline.scene(at: currentTime) ?? liveScene
    }

    /// Whether the mixer acts on the picture: not between keys, where the picture is the
    /// timeline's alone (so what plays is what a video will show).
    var mixerApplies: Bool { !isBetweenKeys && !isPlaying }
    /// When Keep Mix, Swap A and B, Add Key and Delete Key are on offer (menus and strip).
    var canKeepMix: Bool { mixer.isMixing && mixerApplies }
    var canSwapMixerEnds: Bool { mixer.b != nil && mixerApplies }
    var canAddKey: Bool { keyIndexAtCursor == nil && !isPlaying }
    var canDeleteKey: Bool { keyIndexAtCursor != nil && !isPlaying }
    /// The picture: `scene` blended towards the mixer's B; while playing, the timeline at the
    /// clock's time. The window, final renders and the surface probe draw this; with the mixer at A
    /// it is `scene` itself.
    var shownScene: SceneModel {
        if isPlaying, let playing = timeline.scene(at: time(at: .now)) { return playing }
        return mixerApplies ? mixer.applied(to: scene) : scene
    }
    /// What the window draws: `shownScene`, with only the shown light on while Solo is held.
    var pictureScene: SceneModel {
        var scene = shownScene
        if solosLight {
            // While playing, the picture may lack an extra light the cursor's scene has.
            let light = scene.lighting.light(shownLight) == nil ? LightChoice.sun : shownLight
            scene.lighting = scene.lighting.soloed(light)
        }
        return scene
    }
    /// Which picture the viewport shows. A viewing choice, not part of the scene: it won't
    /// be saved with a scene or undone.
    var debugView = DebugView.shaded
    /// How many samples per pixel the shaded view refines to before the GPU rests. A viewing
    /// choice like the debug view: not saved, not undone. (The final render has its own.)
    /// 256 looks the same as 1024 by eye and lets the GPU rest sooner (step 15's sheets).
    var sampleTarget = 256
    static let sampleTargetChoices = [16, 32, 64, 128, 256, 1024, 4096, 16384]
    /// Whether the window's picture goes through the MetalFX denoiser. A viewing choice like
    /// the debug view: not saved, not undone. Tests and saved renders always use the raw image.
    var denoise = true
    /// Whether highlights may be brighter than white on a screen that can show it (HDR, or
    /// "EDR" in Apple's terms). A viewing choice like Denoise: not saved, not undone. Saved
    /// images and tests are always standard range.
    var hdr = true
    /// Window layout (step 12c), viewing choices too. The inspector opens at launch; the tab and
    /// whether the strip under the picture shows are remembered across launches (in the app's
    /// preferences, not in scene files).
    var showsInspector = true
    var inspectorTab = InspectorTab(remembered: UserDefaults.standard.string(forKey: "inspectorTab")) {
        didSet { UserDefaults.standard.set(inspectorTab.rawValue, forKey: "inspectorTab") }
    }
    var showsMixer = UserDefaults.standard.object(forKey: "showsMixer") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showsMixer, forKey: "showsMixer") }
    }
    /// What the viewport's renderer reports back: samples so far, GPU time.
    let renderProgress = RenderProgress()

    // MARK: Final render (AppState+FinalRender)

    /// The final render dialog's choices, kept while the app runs (not saved, not undone).
    var finalRenderSettings = FinalRenderSettings()
    var showsFinalRenderDialog = false
    /// The render under way, if any; one at a time.
    var finalRender: FinalRender?
    /// True while the finished render is being written to its file.
    var isSavingFinalRender = false
    /// What happened to the last final render, shown until dismissed.
    var finalRenderOutcome: FinalRenderOutcome?
    /// A finished render whose file couldn't be written, kept so it can be saved another way.
    var unsavedFinalRender: FinalRender?
    /// Makes a final render on the window's renderer (set by `MetalViewport`, the only UI
    /// that holds the renderer): scene, size in pixels, samples, random offset (0 for a still).
    @ObservationIgnored var makeFinalRender: ((SceneModel, SIMD2<Int>, Int, Int) -> FinalRender)?
    /// Times a short trial render of these scenes (each with its random offset) at this aspect,
    /// for the export dialogs' estimate: seconds per pixel per sample (`ExportTrial`), or nil
    /// if it failed, was cancelled or had no scenes. Set by `MetalViewport`.
    @ObservationIgnored var measureExportCost: (([(SceneModel, randomOffset: Int)], _ aspect: Double) async -> Double?)?
    @ObservationIgnored var finalRenderTask: Task<Void, Never>?

    // MARK: Video render (AppState+VideoRender)

    /// The video dialog's choices, kept while the app runs (not saved, not undone).
    var videoRenderSettings = VideoRenderSettings()
    var showsVideoRenderDialog = false
    /// The video under way, if any.
    var videoRender: VideoRender?
    /// What happened to the last video render, shown until dismissed.
    var videoRenderOutcome: VideoRenderOutcome?
    @ObservationIgnored var videoRenderTask: Task<Void, Never>?

    /// A final render or a video is running: one at a time, playback off, the window refines
    /// only to 128 samples so the render gets the GPU.
    var isRendering: Bool { finalRender != nil || videoRender != nil }

    /// The window's undo manager (behind Edit → Undo / Redo), handed over by `ContentView`.
    @ObservationIgnored var undoManager: UndoManager?
    /// The undoable part as it was when a slider drag began; nil when no drag is under way.
    @ObservationIgnored private var beforeDrag: Undoable?

    /// The file the scene was last opened from or saved to; nil for a new or preset scene,
    /// so Save asks where to put it rather than overwriting something.
    var fileURL: URL?
    /// The live scene, mixer and timeline as last opened or saved (or at launch); any difference
    /// is an unsaved change (the window's dot, "Save changes?"; `AppState+Files`). Compared rather
    /// than counted, so undoing back to the saved scene clears the dot.
    var savedScene = SceneModel()
    var savedMixer = Mixer()
    var savedTimeline = Timeline()
    /// Where unsaved changes are backed up (step 27b); nil (tests, until launch hands it over)
    /// backs up nothing. `AppState+Autosave`.
    @ObservationIgnored var autosave: Autosave?
    /// What was last written there, so an unchanged scene isn't written again.
    @ObservationIgnored var backedUp: Autosave.Backup?
    @ObservationIgnored var autosaveTask: Task<Void, Never>?
    /// File → Open Recent, newest first (kept by macOS, see `AppState+Files`).
    var recentFiles: [URL] = []
    var builtInPresets: [Preset] = []
    var userPresets: [Preset] = []
    @ObservationIgnored let presetLibrary: PresetLibrary

    init(presetLibrary: PresetLibrary = .standard) {
        self.presetLibrary = presetLibrary
        reloadPresets()
        reloadRecentFiles()
    }

    func resetCamera() { scene.camera = OrbitCamera() }

    // MARK: Whole scenes (files and presets)

    /// Replaces the scene with a loaded one, from `url` (nil for a preset). The shape change
    /// is one undo step, so an open by mistake loses nothing; the camera jumps to the loaded
    /// view and, as always, isn't undone. `scene` must already be clamped (SceneFile and
    /// PresetLibrary do it). A file brings its mixer and timeline (cursor back at the start); a
    /// preset (`mixer` nil) is a single scene, so it replaces end A (the key at the cursor, or a
    /// new key between keys) and leaves B and the other keys where they are.
    /// `countsAsSaved`: an opened file or picture (asked "Save changes?" first) becomes the saved
    /// state. A preset does only if nothing was unsaved before: edits made before it stay counted
    /// as unsaved (undo can bring them back), so quitting still asks.
    func load(_ scene: SceneModel, mixer: Mixer? = nil, timeline: Timeline? = nil, from url: URL?,
              actionName: String, countsAsSaved: Bool = false) {
        pause()
        movingCamera = nil  // the loaded scene brings its own camera
        movingLighting = nil
        movingPlacement = nil
        lastHeadlight = nil  // the loaded scene's switch starts from a new headlight, not the old scene's
        let wasSaved = !hasUnsavedChanges
        defer { if countsAsSaved || wasSaved { markSaved() } }
        // One group, so the scene and the file are undone together even when no event's
        // group is open (an accessibility menu press).
        inUndoGroup {
            if let timeline {
                var next = Undoable(scene, mixer: mixer ?? self.mixer, timeline: timeline)
                // Keys from the file are new ones (their ids differ), so they keep their cameras.
                next.timeline.keepCameras(from: self.timeline)
                set(next, actionName: actionName)
                liveScene.camera = scene.camera
                currentTime = 0
            } else {
                set(undoable(editing: scene, mixer: mixer ?? self.mixer), actionName: actionName)
                // Not undone; where the scene went (live scene or a key) it brings its view.
                self.scene.camera = scene.camera
            }
            setFileURL(url)
        }
    }

    /// Undoing a load also puts back which file is current. Otherwise, after opening file B
    /// by mistake and undoing, Save would write the old shape over B.
    private func setFileURL(_ url: URL?) {
        let before = fileURL
        fileURL = url
        // `load` (or undo itself) always has a group open here.
        guard before != url, let undoManager, undoManager.groupingLevel > 0 else { return }
        undoManager.registerUndo(withTarget: self) { $0.setFileURL(before) }
    }

    func reloadPresets() {
        builtInPresets = presetLibrary.builtInPresets()
        userPresets = presetLibrary.userPresets()
    }

    // MARK: Edits, with undo

    /// Everything undo covers: the live scene minus the camera, the mixer and the timeline (whose
    /// keys hold cameras: see the setter).
    private struct Undoable: Equatable {
        /// The whole scene with the camera put aside (always the default one, so two states that
        /// differ only in the view are equal): a part added to `SceneModel` is undone without
        /// being named here (step 27d).
        private(set) var sceneWithoutCamera: SceneModel
        var mixer: Mixer
        var timeline: Timeline

        init(_ scene: SceneModel, mixer: Mixer, timeline: Timeline) {
            sceneWithoutCamera = scene
            sceneWithoutCamera.camera = OrbitCamera()
            self.mixer = mixer
            self.timeline = timeline
        }
    }

    private var undoable: Undoable {
        get { Undoable(liveScene, mixer: mixer, timeline: timeline) }
        set {
            var scene = newValue.sceneWithoutCamera
            scene.camera = liveScene.camera
            liveScene = scene
            mixer = newValue.mixer
            // Cameras aren't undone: a key that stays keeps the camera it has now. Only a key
            // that comes back (undoing Delete Key, redoing Add Key) brings its own.
            var timeline = newValue.timeline
            timeline.keepCameras(from: self.timeline)
            self.timeline = timeline
            // The cursor directly, not `currentTime`: an undo mid-drag mustn't commit the
            // moving camera (and between keys add a key) halfway through.
            cursorTime = min(cursorTime, timeline.length)
        }
    }

    /// The undoable state with `edited` as the scene the inspector edits: written into the live
    /// scene (no keys), the key at the cursor, or a new key at the cursor (between keys).
    private func undoable(editing edited: SceneModel, mixer: Mixer? = nil) -> Undoable {
        var next = undoable
        next.mixer = mixer ?? self.mixer
        if timeline.isEmpty {
            next = Undoable(edited, mixer: next.mixer, timeline: next.timeline)
        } else if let i = keyIndexAtCursor {
            next.timeline.setScene(edited, ofKeyAt: i)
        } else {
            next.timeline.addKey(edited, at: currentTime)
        }
        return next
    }

    /// Changes one part of the scene the inspector edits. Outside a drag this is one undo step
    /// (a typed value, a stepper click, a reset); during a drag it just updates the picture, and
    /// the drag's end records the whole drag as one step.
    private func edit(_ actionName: String, _ change: (inout SceneModel) -> Void) {
        pause()
        var edited = scene
        change(&edited)
        guard edited != scene else { return }  // between keys an unchanged value adds no key
        set(undoable(editing: edited), actionName: actionName)
    }

    /// Changes one value of the scene the inspector edits (a whole part like `\.fractal`, or one
    /// number like `\.lighting.sunSize`), undoable as `edit` describes. The camera isn't undoable:
    /// it's written directly.
    func set<Value>(_ keyPath: WritableKeyPath<SceneModel, Value>, to value: Value, actionName: String) {
        edit(actionName) { $0[keyPath: keyPath] = value }
    }

    /// Changes the mixer, the timeline or the scene together, as one undo step (one drag
    /// outside `beginEditDrag` / `endEditDrag`). Like every edit it stops playback first.
    private func editUndoable(_ actionName: String, _ change: (inout Undoable) -> Void) {
        pause()
        var next = undoable
        change(&next)
        set(next, actionName: actionName)
    }

    /// Changes the mixer (B or the amount), undoable like `set`.
    func setMixer(_ mixer: Mixer, actionName: String) {
        editUndoable(actionName) { $0.mixer = mixer }
    }

    /// Puts the current scene's shape and look into B.
    func fillMixerB(named name: String, from scene: SceneModel, actionName: String) {
        var mixer = self.mixer
        mixer.b = Mixer.Channel(name: name, from: scene)
        setMixer(mixer, actionName: actionName)
    }

    /// Makes the blended picture the current scene and the mixer's position A again: the
    /// picture doesn't change, but the inspector now shows (and edits) the in-between values.
    /// B stays, for mixing on.
    func keepMix() {
        pause()
        guard mixerApplies else { return }
        var mixer = self.mixer
        mixer.amount = 0
        set(undoable(editing: shownScene.clamped(), mixer: mixer), actionName: "Keep Mix")
    }

    /// Swaps the current scene's shape and look with B's, and the amount with 1 − amount: the
    /// picture stays the same, but the inspector now edits what was B.
    func swapMixerEnds() {
        pause()
        guard let b = mixer.b, mixerApplies else { return }
        let edited = b.written(into: scene)
        var mixer = self.mixer
        mixer.b = Mixer.Channel(name: "Previous A", from: scene)
        mixer.amount = 1 - mixer.amount
        set(undoable(editing: edited, mixer: mixer), actionName: "Swap A and B")
    }

    // MARK: Timeline edits, with undo (step 12d)

    /// A key at the cursor holding the scene as it is there (camera included). On a key: nothing.
    func addKey() {
        pause()
        guard keyIndexAtCursor == nil else { return }
        var next = undoable
        // The picture without the mix: keys hold scenes, the mixer stays a tool (Keep Mix first).
        let i = next.timeline.addKey(scene, at: currentTime)
        set(next, actionName: "Add Key")
        // Right beside a neighbour the key lands a little further on: keep the cursor on it.
        currentTime = timeline.keys[i].time
    }

    /// Deleting the last key leaves its scene as the live scene, so the picture stays.
    func deleteKey(id: Timeline.Key.ID) {
        pause()
        guard let i = timeline.index(of: id) else { return }
        let deleted = timeline.keys[i].scene
        var next = undoable
        next.timeline.removeKey(at: i)
        if next.timeline.isEmpty { next = Undoable(deleted, mixer: mixer, timeline: next.timeline) }
        set(next, actionName: "Delete Key")
        if timeline.isEmpty { liveScene.camera = deleted.camera }
    }

    /// Moves a key along the ruler (it stops short of its neighbours). The cursor goes with it
    /// when it was on that key, so the inspector keeps editing it. Use during a drag like a slider
    /// (`beginEditDrag` / `endEditDrag`): one drag is one undo step. A drag passes `cursorFollows`
    /// as it was when the drag began: decided afresh, a key dragged through the cursor would pick
    /// it up and carry it off.
    func retimeKey(id: Timeline.Key.ID, to time: Double, cursorFollows: Bool? = nil) {
        pause()
        guard let i = timeline.index(of: id) else { return }
        let followsCursor = cursorFollows ?? (keyIndexAtCursor == i)
        editUndoable("Move Key") { $0.timeline.retimeKey(at: i, to: time) }
        if followsCursor { currentTime = timeline.keys[i].time }
    }

    func setEasing(_ easing: Timeline.Easing, ofKey id: Timeline.Key.ID) {
        pause()
        guard let i = timeline.index(of: id) else { return }
        editUndoable("Change Easing") { $0.timeline.setEasing(easing, ofKeyAt: i) }
    }

    /// Straight or smooth camera travel through the keys.
    func setCameraPath(_ path: Timeline.CameraPath) {
        editUndoable("Change Camera Path") { $0.timeline.cameraPath = path }
    }

    /// The animation's length in seconds (never shorter than its last key).
    func setTimelineLength(_ length: Double) {
        editUndoable("Change Length") { $0.timeline.length = length }
    }

    private func set(_ changed: Undoable, actionName: String) {
        let before = undoable
        undoable = changed
        if beforeDrag == nil { registerUndo(back: before, actionName: actionName) }
    }

    func beginEditDrag() { beforeDrag = undoable }

    func endEditDrag(actionName: String) {
        guard let before = beforeDrag else { return }
        beforeDrag = nil
        registerUndo(back: before, actionName: actionName)
    }

    /// Records how to return to `before`. Undoing goes back through `set`, which records
    /// the way forward again, and UndoManager files that as the redo.
    private func registerUndo(back before: Undoable, actionName: String) {
        guard before != undoable, let undoManager else { return }
        inUndoGroup {
            undoManager.registerUndo(withTarget: self) { state in
                state.set(before, actionName: actionName)
            }
            undoManager.setActionName(actionName)
        }
    }

    /// Runs `body` inside an undo group: the one already open (a key or mouse event's, or
    /// undo's own for the redo), or a complete group of its own.
    /// No group is open when a slider reports the end of its drag after the mouse event has
    /// finished, and for accessibility presses (VoiceOver), which aren't events at all. Left
    /// to itself the undo manager would open an automatic group that stays open until the
    /// next event ends, and the next edit would join this step.
    private func inUndoGroup(_ body: () -> Void) {
        guard let undoManager, undoManager.groupingLevel == 0 else { body(); return }
        let groupsByEvent = undoManager.groupsByEvent
        undoManager.groupsByEvent = false
        undoManager.beginUndoGrouping()
        body()
        undoManager.endUndoGrouping()
        undoManager.groupsByEvent = groupsByEvent
    }
}
