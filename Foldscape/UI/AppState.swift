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
@Observable
final class AppState {
    /// End A of the mixer: the scene the inspector edits and Save writes.
    var scene = SceneModel()
    /// The crossfader towards a stored B (step 12a). Saved and undone with the scene.
    var mixer = Mixer()
    /// The picture: `scene` blended towards the mixer's B. The window, final renders and the
    /// focus probe draw this; with the mixer at A it is `scene` itself.
    var shownScene: SceneModel { mixer.applied(to: scene) }
    /// Which picture the viewport shows. A viewing choice, not part of the scene: it won't
    /// be saved with a scene or undone.
    var debugView = DebugView.shaded
    /// How many samples per pixel the shaded view refines to before the GPU rests. A viewing
    /// choice like the debug view: not saved, not undone. (The final render has its own.)
    var sampleTarget = 1024
    static let sampleTargetChoices = [16, 64, 256, 1024, 4096, 16384]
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
    var inspectorTab = InspectorTab(rawValue: UserDefaults.standard.string(forKey: "inspectorTab") ?? "") ?? .shape {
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
    /// that holds the renderer): scene, size in pixels, samples.
    @ObservationIgnored var makeFinalRender: ((SceneModel, SIMD2<Int>, Int) -> FinalRender)?
    @ObservationIgnored var finalRenderTask: Task<Void, Never>?

    /// The window's undo manager (behind Edit → Undo / Redo), handed over by `ContentView`.
    @ObservationIgnored var undoManager: UndoManager?
    /// The undoable part as it was when a slider drag began; nil when no drag is under way.
    @ObservationIgnored private var beforeDrag: Undoable?

    /// The file the scene was last opened from or saved to; nil for a new or preset scene,
    /// so Save asks where to put it rather than overwriting something.
    var fileURL: URL?
    /// The scene and mixer as last opened or saved (or at launch); any difference is an unsaved
    /// change (the window's dot, "Save changes?"; `AppState+Files`). Compared rather than counted,
    /// so undoing back to the saved scene clears the dot.
    var savedScene = SceneModel()
    var savedMixer = Mixer()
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
    /// PresetLibrary do it). A file brings its mixer; a preset (`mixer` nil) is a single scene,
    /// so it replaces end A and leaves B where it is.
    /// `countsAsSaved`: an opened file or picture (asked "Save changes?" first) becomes the saved
    /// state. A preset does only if nothing was unsaved before: edits made before it stay counted
    /// as unsaved (undo can bring them back), so quitting still asks.
    func load(_ scene: SceneModel, mixer: Mixer? = nil, from url: URL?, actionName: String,
              countsAsSaved: Bool = false) {
        let wasSaved = !hasUnsavedChanges
        defer { if countsAsSaved || wasSaved { markSaved() } }
        self.scene.camera = scene.camera
        // One group, so the scene and the file are undone together even when no event's
        // group is open (an accessibility menu press).
        inUndoGroup {
            set(Undoable(scene, mixer: mixer ?? self.mixer), actionName: actionName)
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

    /// Everything undo covers: the scene minus the camera, and the mixer.
    private struct Undoable: Equatable {
        var fractal: Fractal
        var lighting: Lighting
        var material: Material
        var lens: Lens
        var post: Post
        var mixer: Mixer

        init(_ scene: SceneModel, mixer: Mixer) {
            fractal = scene.fractal
            lighting = scene.lighting
            material = scene.material
            lens = scene.lens
            post = scene.post
            self.mixer = mixer
        }
    }

    private var undoable: Undoable {
        get { Undoable(scene, mixer: mixer) }
        set {
            scene.fractal = newValue.fractal
            scene.lighting = newValue.lighting
            scene.material = newValue.material
            scene.lens = newValue.lens
            scene.post = newValue.post
            mixer = newValue.mixer
        }
    }

    /// Changes the fractal. Outside a drag this is one undo step (a typed value, a stepper
    /// click, a reset); during a drag it just updates the picture, and the drag's end
    /// records the whole drag as one step.
    func setFractal(_ fractal: Fractal, actionName: String) {
        var changed = undoable
        changed.fractal = fractal
        set(changed, actionName: actionName)
    }

    /// Changes the lighting, undoable like `setFractal`.
    func setLighting(_ lighting: Lighting, actionName: String) {
        var changed = undoable
        changed.lighting = lighting
        set(changed, actionName: actionName)
    }

    /// Changes the material, undoable like `setFractal`.
    func setMaterial(_ material: Material, actionName: String) {
        var changed = undoable
        changed.material = material
        set(changed, actionName: actionName)
    }

    /// Changes the lens, undoable like `setFractal`.
    func setLens(_ lens: Lens, actionName: String) {
        var changed = undoable
        changed.lens = lens
        set(changed, actionName: actionName)
    }

    /// Changes the post settings, undoable like `setFractal`.
    func setPost(_ post: Post, actionName: String) {
        var changed = undoable
        changed.post = post
        set(changed, actionName: actionName)
    }

    /// Changes the mixer (B or the amount), undoable like `setFractal`.
    func setMixer(_ mixer: Mixer, actionName: String) {
        var changed = undoable
        changed.mixer = mixer
        set(changed, actionName: actionName)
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
        var changed = Undoable(shownScene.clamped(), mixer: mixer)
        changed.mixer.amount = 0
        set(changed, actionName: "Keep Mix")
    }

    /// Swaps the current scene's shape and look with B's, and the amount with 1 − amount: the
    /// picture stays the same, but the inspector now edits what was B.
    func swapMixerEnds() {
        guard let b = mixer.b else { return }
        var changed = undoable
        changed.fractal = b.fractal
        changed.material = b.material
        changed.lighting = b.lighting
        changed.mixer.b = Mixer.Channel(name: "Previous A", from: scene)
        changed.mixer.amount = 1 - mixer.amount
        set(changed, actionName: "Swap A and B")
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
