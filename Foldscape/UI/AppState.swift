import AppKit
import CoreGraphics
import Foundation
import Observation
import simd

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
/// keys under it, or between keys their blend; an edit keys only the tracks it changes. Keys hold cameras
/// too; those still aren't undone, except that a key's camera comes and goes with the key.
@Observable
final class AppState {
    /// The scene while the timeline is empty. With keys, they hold the scenes and this waits.
    private(set) var liveScene = SceneModel()
    /// The animation: eight tracks of keys (steps 12d, 37a).
    private(set) var timeline = Timeline()
    /// The crossfader towards a stored B (step 12a).
    private(set) var mixer = Mixer()
    /// Four saved camera viewpoints (`[1–4]`, step 56), saved beside the scene.
    private(set) var cameraSlots = CameraSlots()
    /// The four above as one, with the rules for where an edit goes and what undo puts back
    /// (`SceneDocument`, step 35). Saved and undone (but for cameras) as one. Kept as separate
    /// observed properties, each written only when it changes, so a view that reads only the
    /// timeline doesn't redraw at every slider step of a scene without keys.
    var document: SceneDocument {
        get { SceneDocument(liveScene: liveScene, mixer: mixer, timeline: timeline, cameraSlots: cameraSlots) }
        set {
            if newValue.liveScene != liveScene { liveScene = newValue.liveScene }
            if newValue.mixer != mixer { mixer = newValue.mixer }
            if newValue.timeline != timeline { timeline = newValue.timeline }
            if newValue.cameraSlots != cameraSlots { cameraSlots = newValue.cameraSlots }
        }
    }
    /// Where the timeline's cursor is, in seconds. A viewing choice: not saved, not undone.
    var currentTime: Double {
        get { cursorTime }
        set {
            // A camera, light or placement still moving goes into the scene at the old cursor,
            // where it was moved, not into the key at the new one.
            commitMoves()
            let time = newValue.clamped(to: 0...timeline.length)
            // A lane's or track's key stays selected only while the cursor stays on it.
            if !Timeline.isSameMoment(time, cursorTime) { leaveMoment() }
            cursorTime = time
        }
    }
    /// The cursor is moving to another moment: drops what belonged to the one it leaves (a probe
    /// under way, the selected row, tweaks not keyed).
    private func leaveMoment() {
        cancelGroundProbe()
        cancelShapeMutation()
        selectedRow = .allKeys
        clearUnkeyedPreview()
    }
    /// The row whose key at the cursor was clicked, a lane (step 38a) or one track of an opened
    /// lane (step 40a): the strip's key controls and Delete Key act on that row's tracks only.
    /// All keys when the cursor reached a key any other way. A viewing choice.
    var selectedRow = KeyRow.allKeys
    // (A `didSet` that clamps would call itself forever under @Observable.)
    private var cursorTime: Double = 0
    /// Set while the timeline plays (`AppState+Timeline`). A viewing choice, like the cursor.
    var playback: Playback?
    /// Whether playback starts again at the end. A viewing choice.
    var loops = true
    /// Whether editing a keyed track between keys automatically inserts a new key (step 57a).
    /// ON by default; when OFF, edits between keys stay in `unkeyedPreview` until explicitly keyed.
    /// Remembered across launches; not saved in scene files.
    var autoKey: Bool {
        didSet {
            userDefaults.set(autoKey, forKey: "timelineAutoKey")
            if autoKey { clearUnkeyedPreview() }
        }
    }
    /// Transient per-track scene tweaks made while `autoKey` is off and the cursor is off a key
    /// for those tracks. Cleared when moving the cursor, starting playback, loading, or keying.
    private(set) var unkeyedPreview: [Track.Name: SceneModel] = [:]
    var hasUnkeyedPreview: Bool { !unkeyedPreview.isEmpty }
    /// Free-camera preview override (step 57a): orbit/pan/zoom freely during playback or paused
    /// inspection without pausing or touching the animated Camera track. Viewing choice only.
    private(set) var usesCustomCamera = false
    /// The free-roaming preview camera used while `usesCustomCamera` is on.
    private(set) var customCamera: OrbitCamera?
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
    var hoveredTimelineKey: HoveredKeyPreview?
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
    /// What the middle of the picture looks at, for the control channel's `probe-center`
    /// (`detailHeight`: the viewport's height in pixels, so the ray stops where the picture's does).
    @ObservationIgnored var measureCenter: ((SceneModel, _ detailHeight: Int) async -> Renderer.CenterProbe?)?
    /// True while one of them is measuring, so a second press waits its turn instead of racing it.
    @ObservationIgnored var isMeasuringCamera = false
    /// Measures the shape's lowest point for Show Ground and Touch Shape (`AppState+Ground`), set
    /// by `MetalViewport` like the measurements above: scene → world height, or nil when no shape is seen.
    @ObservationIgnored var measureLowestPoint: ((SceneModel) async -> Double?)?
    @ObservationIgnored var isMeasuringGround = false
    @ObservationIgnored var groundProbeTask: Task<Void, Never>?
    /// Renders a small thumbnail on a background GPU slot (`ThumbnailRenderer`), set by
    /// `MetalViewport`. Yields while the viewport orbits or plays.
    @ObservationIgnored var renderThumbnail: ((SceneModel, _ size: SIMD2<Int>, _ samples: Int, _ priority: ThumbnailRenderer.Priority) async -> CGImage?)?
    /// Synchronous thumbnail cache lookup (`ThumbnailRenderer.cached`), set by `MetalViewport`.
    @ObservationIgnored var cachedThumbnail: ((SceneModel, _ size: SIMD2<Int>, _ samples: Int) -> CGImage?)?
    /// Resolves camera-safe, lit mutations and 3×3 variations via GPU `.focusProbe` + shaded
    /// brightness passes across Shape, Surface, and Light scopes, at the viewport's aspect ratio
    /// and probing the active mixed `shownScene` when Mixer is on. Set by `MetalViewport`, which
    /// holds the renderer.
    @ObservationIgnored var resolveMutation: ((Mutation.Scope, SceneModel, Mutation.Strength, UInt64, _ aspect: Double, _ shownScene: (@Sendable (SceneModel) -> SceneModel)?) async -> SceneModel?)?
    @ObservationIgnored var resolveVariations: ((Mutation.Scope, SceneModel, Mutation.Strength, UInt64, Int, _ aspect: Double, _ shownScene: (@Sendable (SceneModel) -> SceneModel)?) async -> [SceneModel?]?)?

    /// Current viewport aspect ratio (`width / height`), falling back to `4:3` before the first frame draws.
    var viewportAspect: Double {
        let size = renderProgress.pixelSize
        guard size.x > 0, size.y > 0, (size.x > 1 || size.y > 1) else { return 4.0 / 3.0 }
        return Double(size.x) / Double(size.y)
    }
    /// Tracks an in-flight async `mutate(...)` probe so rapid clicks cancel stale work.
    @ObservationIgnored var shapeMutationTask: Task<Void, Never>?
    /// Plays the system alert beep when an interactive action finds nothing to do (override in tests).
    @ObservationIgnored var onBeep: () -> Void = { NSSound.beep() }
    /// Records an opened or saved file in macOS's Open Recent list (override in tests).
    @ObservationIgnored var onNoteRecentFile: (URL) -> Void = { url in
        NSDocumentController.shared.noteNewRecentDocumentURL(url)
    }
    /// False under `--control` and in tests so automated runs never alter macOS's Open Recent list.
    @ObservationIgnored let recordsRecentFiles: Bool
    /// Name of a temporary `UserDefaults` domain created for `--control` launches, cleared on exit.
    @ObservationIgnored private let ephemeralDefaultsSuiteName: String?
    /// Flips to `true` once when `MetalViewport` wires `renderThumbnail` and safe mutation/variation
    /// probes, so any view mounted earlier retries cleanly instead of waiting forever.
    var isThumbnailRendererReady = false
    /// The light while a drag in the picture swings a light (`AppState+LightMove`), unobserved
    /// like `movingCamera` and written into the scene, as one undo step, when the drag ends.
    @ObservationIgnored var movingLighting: Lighting?
    /// The fractal's placement while a Fractal drag in the picture turns or slides it
    /// (`AppState+PlacementMove`), unobserved and committed the same way.
    @ObservationIgnored var movingPlacement: Placement?
    /// Goes up each time an undo or history jump drops the drags above. The views that drag note it
    /// at the press and ignore the rest of a drag once it differs: moving on would start a new move
    /// from the undone scene, and letting go would record that and clear Redo. Unobserved like them.
    @ObservationIgnored private(set) var pictureDragDiscards = 0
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

    /// The document's rules about keys, asked without reading the live scene: menus and the strips
    /// ask them in their views, and through `document` each would redraw at every slider step.
    private var keysOnly: SceneDocument {
        var document = Self.emptyDocument
        document.timeline = timeline
        return document
    }
    private static let emptyDocument = SceneDocument()

    /// The key under the timeline's cursor, if any: the one the inspector edits.
    var keyIndexAtCursor: Int? { keysOnly.keyIndex(at: currentTime) }
    /// The cursor is between keys (or before the first, after the last): the picture is the
    /// timeline's, and an edit to a track with keys adds one there.
    var isBetweenKeys: Bool { keysOnly.isBetweenKeys(at: currentTime) }

    /// End A of the mixer: the scene the inspector edits. Without keys the live scene; on a key
    /// that key's scene; between keys the timeline's blend there. Setting it (the camera, from the
    /// viewport and the Camera tab) is not undoable, except when it adds a key (between the Camera
    /// track's keys, or on a moment where it has none), which is ("Add Key").
    var scene: SceneModel {
        get {
            var scene = editedScene
            if !usesCustomCamera, let movingCamera { scene.camera = movingCamera }
            if let movingLighting { scene.lighting = movingLighting }
            if let movingPlacement { scene.placement = movingPlacement }
            return scene
        }
        set {
            // The new value was read from `scene`, so it carries the moving camera: written now.
            if !usesCustomCamera { movingCamera = nil }
            // A light or placement still being dragged is written by its own commit, as an undo step.
            var newValue = newValue
            if movingLighting != nil { newValue.lighting = editedScene.lighting }
            if movingPlacement != nil { newValue.placement = editedScene.placement }
            // The new value was worked out from the scene at the cursor, not the playing picture:
            // stop instead, and let the next move act on the paused picture.
            if isPlaying { pause(); return }
            applySceneEdit(newValue, actionName: nil)
        }
    }

    /// The scene the inspector edits as stored, with any transient unkeyed preview tweaks overlaid
    /// (without a camera still being moved).
    private var editedScene: SceneModel {
        var scene = document.scene(at: currentTime)
        for (track, preview) in unkeyedPreview {
            track.copy(from: preview, into: &scene)
        }
        return scene
    }

    /// Updates `unkeyedPreview` for an edit made while Auto-Key is off: tracks keyed elsewhere
    /// stage the edited value as a transient preview, while tracks no longer differing from the
    /// document drop their stale preview.
    func syncUnkeyedPreview(for edited: SceneModel) {
        guard !autoKey else { return }
        let base = document.scene(at: currentTime)
        let skipped = document.tracksThatWouldAutoKey(edited, at: currentTime)
        let snapped = timeline.moment(at: currentTime)?.time ?? currentTime
        var updatedPreview = unkeyedPreview
        for track in skipped {
            updatedPreview[track] = track.isolated(edited)
        }
        for track in Array(updatedPreview.keys) where !skipped.contains(track) {
            if timeline.track(track).keys.isEmpty || timeline.track(track).keyIndex(at: snapped) != nil
                || track.settings.allSatisfy({ $0.isEqual(base, edited) }) {
                updatedPreview.removeValue(forKey: track)
            }
        }
        if updatedPreview != unkeyedPreview { unkeyedPreview = updatedPreview }
    }

    /// Writes `edited` at `currentTime` respecting `autoKey`: tracks with no keys or an existing
    /// key at `currentTime` commit to `document`; tracks with keys elsewhere auto-key when
    /// `autoKey` is on, or stay in `unkeyedPreview` when `autoKey` is off.
    private func applySceneEdit(_ edited: SceneModel, actionName: String?) {
        let next = document.editing(edited, at: currentTime, autoKey: autoKey)
        syncUnkeyedPreview(for: edited)
        guard next != document else { return }
        if let actionName {
            set(next, actionName: actionName)
        } else if document.addsKey(next) {
            set(next, actionName: "Add Key")
        } else {
            // Camera-only edit on a key or live scene: not undone, written as is.
            document = next
        }
    }

    /// Whether the mixer acts on the picture: not between keys, where the picture is the
    /// timeline's alone (so what plays is what a video will show).
    var mixerApplies: Bool { !isBetweenKeys && !isPlaying }
    /// When Keep Mix, Swap A and B, Add Key and Delete Key are on offer (menus and strip).
    var canKeepMix: Bool { mixer.isMixing && mixerApplies }
    var canSwapMixerEnds: Bool { mixer.canSwap && mixerApplies }
    var canAddKey: Bool { canAddKey(in: .allKeys) }
    var canDeleteKey: Bool { keyIndexAtCursor != nil && !isPlaying }
    /// Add Key (All keys) or a row's + has something to do at the cursor.
    func canAddKey(in row: KeyRow) -> Bool { keysOnly.canAddKey(at: currentTime, in: row.tracks) && !isPlaying }
    /// The picture: `scene` blended towards the mixer's B; while playing, the timeline at the
    /// clock's time; overlaid with `customCamera` when free-camera preview override is active.
    /// The window, final renders and the surface probe draw this; with the mixer at A it is `scene` itself.
    var shownScene: SceneModel {
        var result: SceneModel
        if isPlaying, !timeline.isEmpty {
            result = document.playingScene(at: time(at: .now))
        } else {
            result = mixerApplies ? mixer.applied(to: scene) : scene
        }
        if usesCustomCamera {
            if let movingCamera {
                result.camera = movingCamera
            } else if let customCamera {
                result.camera = customCamera
            }
        }
        return result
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
    /// choice remembered across launches (not saved in scene files, not undone).
    /// 32 with MetalFX Denoise keeps direct-lit scenes clean and lets the GPU rest ~8× sooner
    /// than 256; users who prefer another count pick it once and it persists.
    static let defaultSampleTarget = 32
    nonisolated static let sampleTargetChoices = [16, 32, 64, 128, 256, 512, 1024]
    var sampleTarget: Int {
        didSet {
            if Self.sampleTargetChoices.contains(sampleTarget) {
                userDefaults.set(sampleTarget, forKey: "sampleTarget")
            }
        }
    }
    /// Whether the window's picture goes through the MetalFX denoiser. A viewing choice like
    /// the debug view: not saved, not undone. Tests and saved renders always use the raw image.
    var denoise = true
    /// Whether highlights may be brighter than white on a screen that can show it (HDR, or
    /// "EDR" in Apple's terms). A viewing choice like Denoise: not saved, not undone. Saved
    /// images and tests are always standard range.
    var hdr = true
    /// Moving-preview resolution preset (Auto, Full, or fixed 720p–180p). Remembered across launches;
    /// not saved in scene files and not undone.
    var previewResolution: PreviewResolution {
        didSet { userDefaults.set(previewResolution.rawValue, forKey: "previewResolution") }
    }
    /// Target frame-rate floor for adaptive Auto preview resolution (30 / 60 / 120 fps).
    /// Remembered across launches; not saved in scene files and not undone.
    var previewFrameRateFloor: PreviewFrameRateFloor {
        didSet { userDefaults.set(previewFrameRateFloor.rawValue, forKey: "previewFrameRateFloor") }
    }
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
    /// Inspector in a compact window) before `openVariations` switched it to `.vary`.
    @ObservationIgnored var preVariationsDrawerState: (wasOpen: Bool, tab: StudioBrowserTab, hidInspector: Bool)?
    /// 3×3 Variations & Scoped Mutate viewing choices (not saved in scene files).
    var variationsScope = Mutation.Scope.shape
    var mutationStrength = Mutation.Strength.gentle
    var variationsSeed: UInt64 = 1
    /// Ephemeral pinned visual snapshots (`⌘B`) for this session (step 51a; not saved in files).
    var snapshots: [Snapshot] = []
    /// Whether the collapsible bottom Pins filmstrip is shown. Opens automatically on the first
    /// pin so pinned snapshots are immediately visible, and hides automatically when cleared.
    var showsPinsStrip = false {
        didSet {
            exitCleanCanvasIfPanelOpened(showsPinsStrip)
        }
    }
    /// Whether a trackpad two-finger drag zooms (legacy) instead of orbiting / Shift-panning.
    /// Remembered across launches (viewing preference; not saved in scene files).
    var trackpadScrollZooms: Bool {
        didSet { userDefaults.set(trackpadScrollZooms, forKey: "trackpadScrollZooms") }
    }
    /// Whether mouse scroll-wheel zoom direction is inverted. Remembered across launches.
    var invertMouseScrollZoom: Bool {
        didSet { userDefaults.set(invertMouseScrollZoom, forKey: "invertMouseScrollZoom") }
    }
    /// Brief HUD notice shown below the top Move pill (e.g. when attempting to drag a Headlight
    /// in Move: Light or recalling an empty camera slot). Viewing state: not saved, not undone.
    var viewportNotice: String?
    /// Most recent HUD notice message shown, kept after the pill auto-clears so the control
    /// channel's `notice` command can read it back reliably.
    @ObservationIgnored private(set) var lastViewportNotice: String?
    @ObservationIgnored private var viewportNoticeTask: Task<Void, Never>?

    /// Displays a transient notice pill in the viewport HUD, auto-clearing after `duration`.
    func showViewportNotice(_ message: String, duration: Duration = .seconds(2.8)) {
        viewportNotice = message
        lastViewportNotice = message
        viewportNoticeTask?.cancel()
        viewportNoticeTask = Task { [weak self] in
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled else { return }
            self?.viewportNotice = nil
        }
    }

    /// Cancels any pending notice timer and clears the HUD notice immediately.
    func clearViewportNotice() {
        viewportNoticeTask?.cancel()
        viewportNoticeTask = nil
        viewportNotice = nil
    }

    /// Clears both the visible HUD notice and the remembered last notice (`notice clear`).
    func clearNoticeHistory() {
        clearViewportNotice()
        lastViewportNotice = nil
    }

    /// The inspector controls now on screen, for the control channel (`ControlRegister`). Nil
    /// unless launched with `--control`, so a normal launch registers nothing.
    @ObservationIgnored var controlRegister: ControlRegister?
    /// Currently open SwiftUI sheet dialog (`FinalRenderDialog` or `VideoRenderDialog`), for the
    /// control channel's `alert` / `answer`. Nil unless launched with `--control` and a dialog is open.
    @ObservationIgnored var openDialog: ControlAlert.Dialog?
    /// Whether this `AppState` inspects process-wide AppKit modals (`NSAlert` / `NSApp.modalWindow`).
    /// On when launched with `--control`; off in `AppState.forTests()` unless a test opts in, so
    /// parallel tests never interfere via a shared modal alert.
    @ObservationIgnored var tracksModalAlerts = false

    /// Toolbar `?` shortcuts & gestures popover (viewing choice; not saved).
    var showsShortcuts = false
    /// Toolbar Viewport Quality popover (View, Samples, Preview, Denoise, HDR; viewing choice, not saved).
    var showsViewportQuality = false
    /// Toolbar Undo History popover (`⌥⌘Z`; viewing choice, not saved).
    var showsUndoHistory = false
    /// Linear undo/redo history synchronized with `undoManager` so the History popover can list
    /// recorded steps and jump to any state in one click. Viewing state only.
    private(set) var undoHistory = UndoHistory()
    @ObservationIgnored var nextSnapshotNumber = 1
    @ObservationIgnored var studioSeedCounter: UInt64 = UInt64(Date().timeIntervalSinceReferenceDate * 1000)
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
    /// Whether the timeline shows its five lanes under the All keys row (step 38a), remembered
    /// like `showsMixer`.
    var showsLanes: Bool {
        didSet {
            userDefaults.set(showsLanes, forKey: "showsTimelineLanes")
            if !showsLanes { selectedRow = .allKeys }  // a hidden row's key is never the one deleted
        }
    }
    /// Whether the timeline shows empty lanes alongside active ones (step 57a; false by default
    /// so active lanes are taller and uncluttered). Remembered like `showsLanes`.
    var showsEmptyLanes: Bool {
        didSet {
            userDefaults.set(showsEmptyLanes, forKey: "showsEmptyTimelineLanes")
            deselectHiddenRow()
        }
    }
    /// The lanes opened into one row per track (step 40a), remembered like `showsLanes`.
    var openLanes: Set<Lane> {
        didSet {
            userDefaults.set(openLanes.map(\.rawValue).sorted(), forKey: "openTimelineLanes")
            deselectHiddenRow()
        }
    }
    /// Whether the Timeline strip shows the Spline Curve Editor instead of key lanes (step 57b).
    /// Remembered across launches; off by default. Viewing choice only.
    var showsCurveEditor: Bool {
        didSet {
            userDefaults.set(showsCurveEditor, forKey: "showsTimelineCurveEditor")
            deselectHiddenRow()
        }
    }
    /// A hidden row's key is never the selected one.
    private func deselectHiddenRow() {
        if !showsCurveEditor, !keyRows.contains(selectedRow) { selectedRow = .allKeys }
    }

    /// The parameter id currently plotted in the Spline Curve Editor (nil auto-picks the first
    /// animated numeric parameter). Viewing choice only; not saved.
    var selectedCurveParameterID: String?
    /// The inspector's "only animated" switch (step 40b): only the rows that change in the clip.
    /// A viewing choice, off at each launch, so the inspector never opens looking half empty.
    var showsOnlyAnimated = false
    /// The strip's rows of keys as shown now.
    var keyRows: [KeyRow] {
        KeyRow.shown(lanes: showsLanes, open: openLanes, timeline: timeline, showEmptyLanes: showsEmptyLanes)
    }
    /// Lanes currently hidden because they have no keys and `showsEmptyLanes` is off.
    var hiddenLanes: [Lane] {
        guard showsLanes, !showsEmptyLanes else { return [] }
        return Lane.allCases.filter { lane in
            lane.tracks.allSatisfy { timeline.track($0).keys.isEmpty }
        }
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
    @ObservationIgnored var makeFinalRender: ((SceneModel, SIMD2<Int>, Int, Int, Bool) -> FinalRender)?
    /// Times a short trial render of these scenes (each with its random offset) at this aspect,
    /// for the export dialogs' estimate: seconds per pixel per sample (`ExportTrial`), or nil
    /// if it failed, was cancelled or had no scenes. Set by `MetalViewport`.
    @ObservationIgnored var measureExportCost: (([(SceneModel, randomOffset: Int)], _ aspect: Double) async -> Double?)?
    @ObservationIgnored var finalRenderTask: Task<Void, Never>?
    @ObservationIgnored var retrySaveTask: Task<Void, Never>?

    // MARK: Video render (AppState+VideoRender)

    /// The video dialog's choices, kept while the app runs (not saved, not undone).
    var videoRenderSettings = VideoRenderSettings()
    var showsVideoRenderDialog = false
    /// The video under way, if any.
    var videoRender: VideoRender?
    /// What happened to the last video render, shown until dismissed.
    var videoRenderOutcome: VideoRenderOutcome?
    @ObservationIgnored var videoRenderTask: Task<Void, Never>?
    /// The last video that ended and how, for the control channel's `video status` and `video
    /// wait`: it outlives the strip's banner, which the user may close.
    @ObservationIgnored var lastVideoRun: (video: VideoRender, outcome: VideoRenderOutcome)?
    /// Counts the control channel's `video wait` commands: only the newest goes on waiting.
    @ObservationIgnored var videoWaitTurn = 0

    /// A final render, a retry save, or a video is running: one at a time, playback off, the
    /// window refines only to 128 samples so the render gets the GPU.
    var isRendering: Bool { finalRender != nil || videoRender != nil || isSavingFinalRender }

    /// The window's undo manager (behind Edit → Undo / Redo), handed over by `ContentView`.
    @ObservationIgnored var undoManager: UndoManager? {
        didSet {
            guard oldValue !== undoManager else { return }
            removeUndoObservers()
            recordedUndoInCurrentGroup = false
            if oldValue != nil {
                undoHistory.reset()
            }
            if let undoManager {
                installUndoObservers(for: undoManager)
            }
        }
    }
    @ObservationIgnored private var undoObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var recordedUndoInCurrentGroup = false
    /// Wakes a converged, paused `MTKView` when an unobserved drag moves the camera, a light
    /// or the fractal placement (`MetalViewport`).
    @ObservationIgnored var onViewportNeedsRedraw: (() -> Void)?
    /// Flashes the viewport's lightweight `CALayer` orbit pivot reticle when `camera.target` moves
    /// (wired by `MetalViewport` so drags/scrolls never touch SwiftUI observation).
    @ObservationIgnored var onPivotMoved: (() -> Void)?
    /// Control-channel hooks wired by `MetalViewport`, `DocumentWindow`, and `AppDelegate`.
    /// All `@ObservationIgnored` so control inspection never touches SwiftUI observation.
    @ObservationIgnored var waitForSamples: ((Int?, Duration) async -> Result<ViewportRenderer.SampleWaitResult, ViewportRenderer.ControlFailure>)?
    @ObservationIgnored var captureViewport: ((URL) async throws -> SIMD2<Int>)?
    @ObservationIgnored var requestControlQuit: (() -> Void)?
    /// The timeline strip's ruler zoom, there while the strip shows (`TimelineRow`): presses a
    /// zoom button when given one, and returns the zoom (1 shows the whole clip).
    @ObservationIgnored var rulerZoom: ((RulerZoomStep?) -> Double)?
    @ObservationIgnored var requestBenchmarkQuit: (() -> Void)?
    @ObservationIgnored weak var mainWindow: NSWindow?
    /// The undoable part as it was when a slider drag began; nil when no drag is under way.
    @ObservationIgnored private var beforeDrag: SceneDocument?
    /// Snapshot of `scene` captured synchronously in `beginEditDrag()` before the first drag tick
    /// mutates `scene`, so live-scene thumbnail grids (`StudioBrowser` Forms) stay frozen on the
    /// pre-drag scene without observing `scene` at drag rate. Nil when no drag is under way.
    @ObservationIgnored private(set) var dragStartScene: SceneModel?
    /// Observed mirror of `beforeDrag != nil` (flips only at drag start and end, never per tick),
    /// so `Inspector`, `TimelineRuler`, and `StudioBrowser` skip live work mid-drag and refresh once on release.
    private(set) var isEditingDrag = false

    /// The file the scene was last opened from or saved to; nil for a new or preset scene,
    /// so Save asks where to put it rather than overwriting something.
    var fileURL: URL?
    /// The live scene, mixer and timeline as last opened or saved (or at launch); any difference
    /// is an unsaved change (the window's dot, "Save changes?"; `AppState+Files`). Compared rather
    /// than counted, so undoing back to the saved scene clears the dot.
    var savedDocument = SceneDocument()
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
    @ObservationIgnored private var presetFolderWatcher: PresetFolderWatcher?
    @ObservationIgnored private var presetRetryTask: Task<Void, Never>?
    /// Delay before a single follow-up retry when a folder-watcher reload encounters an unreadable
    /// `.json` file (e.g. still being written by Finder). Overridable in tests.
    @ObservationIgnored var presetRetryDelay: Duration = .milliseconds(500)
    /// Test hook invoked right after `presetFolderWatcher` reloads user presets (and after a retry).
    @ObservationIgnored var onPresetFolderChange: (() -> Void)?
    @ObservationIgnored private let userDefaults: UserDefaults

    init(presetLibrary: PresetLibrary = .standard, userDefaults: UserDefaults = .standard,
         recordsRecentFiles: Bool = true, ephemeralDefaultsSuiteName: String? = nil) {
        self.presetLibrary = presetLibrary
        self.userDefaults = userDefaults
        self.recordsRecentFiles = recordsRecentFiles
        self.ephemeralDefaultsSuiteName = ephemeralDefaultsSuiteName
        let savedSamples = userDefaults.object(forKey: "sampleTarget") as? Int
        sampleTarget = savedSamples.flatMap { Self.sampleTargetChoices.contains($0) ? $0 : nil }
            ?? Self.defaultSampleTarget
        previewResolution = PreviewResolution(remembered: userDefaults.string(forKey: "previewResolution"))
        previewFrameRateFloor = PreviewFrameRateFloor(remembered: userDefaults.object(forKey: "previewFrameRateFloor") as? Int)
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
        trackpadScrollZooms = userDefaults.bool(forKey: "trackpadScrollZooms")
        invertMouseScrollZoom = userDefaults.bool(forKey: "invertMouseScrollZoom")
        showsLanes = userDefaults.object(forKey: "showsTimelineLanes") as? Bool ?? true
        showsEmptyLanes = userDefaults.object(forKey: "showsEmptyTimelineLanes") as? Bool ?? false
        showsCurveEditor = userDefaults.object(forKey: "showsTimelineCurveEditor") as? Bool ?? false
        autoKey = userDefaults.object(forKey: "timelineAutoKey") as? Bool ?? true
        openLanes = Set((userDefaults.stringArray(forKey: "openTimelineLanes") ?? []).compactMap(Lane.init(rawValue:)))
        prefersInspectorWhenCompact = (mode != .explore) || (!showsStudioBrowser && showsInspector)
        reloadPresets()
        presetFolderWatcher = PresetFolderWatcher(folder: presetLibrary.userFolder) { [weak self] in
            self?.reloadUserPresets(retryUnreadable: true)
            self?.onPresetFolderChange?()
        }
        presetFolderWatcher?.start()
        if recordsRecentFiles {
            reloadRecentFiles()
        }
    }

    /// Builds the launch `AppState` (normal launches use `standardDefaults` and Open Recent;
    /// `--control` and `FOLDSCAPE_ORBIT_BENCHMARK` launches isolate preferences in an ephemeral
    /// suite and skip Open Recent).
    static func forLaunch(controlSocketPath: String? = ControlChannel.launchSocketPath(),
                          presetLibrary: PresetLibrary = .standard,
                          standardDefaults: UserDefaults = .standard,
                          environment: [String: String] = ProcessInfo.processInfo.environment) -> AppState {
        let benchmarkRequested = OrbitBenchmark.isRequested(in: environment)
        let state: AppState
        if controlSocketPath != nil || benchmarkRequested {
            let prefix = controlSocketPath != nil ? "control" : "benchmark"
            let suiteName = "io.github.dk-notice.Foldscape.\(prefix).\(UUID().uuidString)"
            let defaults = UserDefaults(suiteName: suiteName) ?? UserDefaults()
            defaults.removePersistentDomain(forName: suiteName)
            state = AppState(
                presetLibrary: presetLibrary,
                userDefaults: defaults,
                recordsRecentFiles: false,
                ephemeralDefaultsSuiteName: suiteName
            )
            if controlSocketPath != nil {
                state.controlRegister = ControlRegister()
                state.tracksModalAlerts = true
            }
        } else {
            state = AppState(presetLibrary: presetLibrary, userDefaults: standardDefaults)
        }
        if benchmarkRequested {
            state.applyBenchmarkOverrides(OrbitBenchmark.Overrides.fromEnvironment(environment),
                                          environment: environment)
        }
        return state
    }

    /// Applies launch-time `FOLDSCAPE_BENCHMARK_*` overrides (preset, preview mode, denoise).
    /// Only used when `FOLDSCAPE_ORBIT_BENCHMARK` is set, on an isolated `UserDefaults` suite.
    func applyBenchmarkOverrides(_ overrides: OrbitBenchmark.Overrides,
                                 environment: [String: String] = [:]) {
        if let rawPreview = environment["FOLDSCAPE_BENCHMARK_PREVIEW"]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawPreview.isEmpty, overrides.previewResolution == nil {
            FileHandle.standardError.write(Data("OrbitBenchmark: invalid preview mode '\(rawPreview)'\n".utf8))
        }
        if let rawDenoise = environment["FOLDSCAPE_BENCHMARK_DENOISE"]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawDenoise.isEmpty, overrides.denoise == nil {
            FileHandle.standardError.write(Data("OrbitBenchmark: invalid denoise value '\(rawDenoise)'\n".utf8))
        }
        if let previewResolution = overrides.previewResolution {
            self.previewResolution = previewResolution
        }
        if let denoise = overrides.denoise {
            self.denoise = denoise
        }
        if let presetName = overrides.preset, presetName.lowercased() != "default" {
            if let match = preset(named: presetName) {
                load(match.scene, from: nil, actionName: "Load \(match.name)", countsAsSaved: true)
            } else {
                FileHandle.standardError.write(Data("OrbitBenchmark: unknown preset '\(presetName)' (falling back to Default)\n".utf8))
            }
        }
    }

    /// Removes the temporary `UserDefaults` domain created for a `--control` or
    /// `FOLDSCAPE_ORBIT_BENCHMARK` launch, if any.
    func cleanupEphemeralDefaults() {
        if let suiteName = ephemeralDefaultsSuiteName {
            userDefaults.removePersistentDomain(forName: suiteName)
        }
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
        clearCleanCanvasNotice()
    }

    private func clearCleanCanvasNotice() {
        guard viewportNotice == Self.cleanCanvasNotice else { return }
        clearViewportNotice()
    }

    private static let cleanCanvasNotice = "Clean Canvas · press Tab to restore"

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
                showViewportNotice(Self.cleanCanvasNotice, duration: .seconds(2.2))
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
                showsPinsStrip = restore.showsPinsStrip && !snapshots.isEmpty
            }
            clearCleanCanvasNotice()
        }
    }

    /// Switches to `mode` and applies its panel preset (individual panels can still be toggled
    /// manually afterward).
    func applyWorkspaceMode(_ mode: WorkspaceMode) {
        preVariationsDrawerState = nil
        isCleanCanvas = false
        cleanCanvasRestore = nil
        clearCleanCanvasNotice()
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

    func resetCamera() {
        moveCamera { $0 = OrbitCamera() }
        commitMovingCamera()
    }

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
    func load(_ scene: SceneModel, mixer: Mixer? = nil, timeline: Timeline? = nil,
              cameraSlots: CameraSlots? = nil, from url: URL?,
              actionName: String, countsAsSaved: Bool = false) {
        pause()
        cancelGroundProbe()
        cancelShapeMutation()
        movingCamera = nil  // the loaded scene brings its own camera
        movingLighting = nil
        movingPlacement = nil
        usesCustomCamera = false
        customCamera = nil
        unkeyedPreview.removeAll()
        hoveredTimelineKey = nil
        selectedCurveParameterID = nil
        lastHeadlight = nil  // the loaded scene's switch starts from a new headlight, not the old scene's
        let wasSaved = !hasUnsavedChanges
        defer { if countsAsSaved || wasSaved { markSaved() } }
        // One group, so the scene and the file are undone together even when no event's
        // group is open (an accessibility menu press).
        inUndoGroup {
            if let timeline {
                let loaded = SceneDocument(liveScene: scene, mixer: mixer ?? self.mixer,
                                           timeline: timeline, cameraSlots: cameraSlots ?? self.cameraSlots)
                set(loaded, actionName: actionName)
                // Not undone: the file brings its views, the live one and every key's, even a
                // key whose id is already here (reopening the open file after orbiting on it).
                // `set` kept today's cameras; they are all `set` changed, so this puts back
                // only them.
                document = loaded
                currentTime = 0
            } else {
                var next = document.editing(scene, at: currentTime, autoKey: true)
                if let mixer { next.mixer = mixer }
                if let cameraSlots { next.cameraSlots = cameraSlots }
                set(next, actionName: actionName)
                // Not undone; where the scene went (live scene or a key) it brings its view.
                self.scene.camera = scene.camera
            }
            setFileURL(url, actionName: actionName)
        }
    }

    /// Undoing a load also puts back which file is current. Otherwise, after opening file B
    /// by mistake and undoing, Save would write the old shape over B.
    private func setFileURL(_ url: URL?, actionName: String) {
        let before = fileURL
        fileURL = url
        // `load` (or undo itself) always has a group open here.
        guard before != url, let undoManager, undoManager.groupingLevel > 0 else { return }
        registerUndoStep(actionName: actionName, setActionNameIfUnrecorded: true) {
            $0.setFileURL(before, actionName: actionName)
        }
    }

    func reloadPresets() {
        let nextBuiltIn = presetLibrary.builtInPresets()
        if builtInPresets != nextBuiltIn { builtInPresets = nextBuiltIn }
        reloadUserPresets()
    }

    /// Refreshes only the user presets folder (without re-parsing built-in presets). When
    /// `retryUnreadable` is true and a `.json` file fails to decode (for example, mid-write in
    /// Finder), schedules one follow-up reload after `presetRetryDelay`.
    func reloadUserPresets(retryUnreadable: Bool = false) {
        presetRetryTask?.cancel()
        presetRetryTask = nil
        let loaded = presetLibrary.loadUserPresets()
        if userPresets != loaded.presets { userPresets = loaded.presets }
        presetFolderWatcher?.start()
        if retryUnreadable && loaded.unreadableCount > 0 {
            let delay = presetRetryDelay
            presetRetryTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled, let self else { return }
                self.reloadUserPresets(retryUnreadable: false)
                self.onPresetFolderChange?()
            }
        }
    }

    /// The built-in or user preset called `name`, whatever its capitals.
    func preset(named name: String) -> Preset? {
        let needle = name.lowercased()
        return (builtInPresets + userPresets).first { $0.name.lowercased() == needle }
    }

    /// Renames a saved user preset and refreshes `userPresets` (even on error, so externally
    /// deleted presets disappear instead of lingering as ghosts).
    @discardableResult
    func renameUserPreset(named currentName: String, to proposedName: String) throws -> String {
        defer { reloadUserPresets() }
        return try presetLibrary.renameUserPreset(named: currentName, to: proposedName)
    }

    /// Moves a saved user preset to the Trash and refreshes `userPresets`. If the file was already
    /// removed externally (e.g. in Finder), refreshes cleanly without reporting an error.
    func deleteUserPreset(named name: String) throws {
        defer { reloadUserPresets() }
        do {
            try presetLibrary.deleteUserPreset(named: name)
        } catch PresetLibrary.LibraryError.notFound {}
    }

    /// Applies a named material finish or metal preset as one undo step, pausing playback first.
    func applyMaterialPreset(_ preset: MaterialPreset) {
        pause()
        set(\.material, to: scene.material.applying(preset), actionName: "\(preset.name) Material")
    }

    /// Applies a studio or outdoor lighting mood as one undo step, pausing playback first.
    func applyLightingMood(_ mood: LightingMood) {
        pause()
        set(\.lighting, to: scene.lighting.applying(mood), actionName: "\(mood.name) Mood")
    }

    // MARK: Edits, with undo

    /// Changes one part of the scene the inspector edits. Outside a drag this is one undo step
    /// (a typed value, a stepper click, a reset); during a drag it just updates the picture, and
    /// the drag's end records the whole drag as one step.
    private func edit(_ actionName: String, _ change: (inout SceneModel) -> Void) {
        pause()
        var edited = scene
        change(&edited)
        guard edited != scene else { return }  // between keys an unchanged value adds no key
        applySceneEdit(edited, actionName: actionName)
    }

    /// Changes one value of the scene the inspector edits (a whole part like `\.fractal`, or one
    /// number like `\.lighting.sunSize`), undoable as `edit` describes. The camera isn't undoable:
    /// it's written directly.
    func set<Value>(_ keyPath: WritableKeyPath<SceneModel, Value>, to value: Value, actionName: String) {
        edit(actionName) { $0[keyPath: keyPath] = value }
    }

    /// Changes part of the scene from what it holds now, undoable like `set`. Playback pauses before
    /// `body` gets the part, so the edit starts from the frame shown. A part copied from `scene`
    /// and handed to `set` is older while playing: `scene` stays where Play began until the pause,
    /// and `set` would key the copy's other settings at the paused moment too. So use this for a part
    /// with one field changed, and `set` for a value complete in itself.
    func change<Value>(_ keyPath: WritableKeyPath<SceneModel, Value>, actionName: String, _ body: (inout Value) -> Void) {
        edit(actionName) { body(&$0[keyPath: keyPath]) }
    }

    /// Changes the mixer, the timeline or the scene together, as one undo step (one drag
    /// outside `beginEditDrag` / `endEditDrag`). Like every edit it stops playback first.
    private func editUndoable(_ actionName: String, _ change: (inout SceneDocument) -> Void) {
        pause()
        var next = document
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
        // Mix from `scene` (never `shownScene`), so an active Custom Camera never leaks into Camera keys.
        let mixed = self.mixer.applied(to: scene).clamped()
        var next = document.editing(mixed, at: currentTime, autoKey: true)
        next.mixer = mixer
        clearUnkeyedPreview()
        set(next, actionName: "Keep Mix")
    }

    /// Swaps the current scene's shape and look with B's, and each track's share with 1 − its
    /// share (`Mixer.swapped`): the picture stays the same, but the inspector now edits what was B.
    func swapMixerEnds() {
        pause()
        guard mixerApplies, let (edited, mixer) = mixer.swapped(with: scene) else { return }
        var next = document.editing(edited, at: currentTime, autoKey: true)
        next.mixer = mixer
        clearUnkeyedPreview()
        set(next, actionName: "Swap A and B")
    }

    // MARK: Timeline edits, with undo (step 12d)

    /// A key in every track (All keys) or in `row`'s tracks at the cursor, holding the scene
    /// as it is there (camera included, plus any unkeyed preview tweaks). On a moment those tracks
    /// all key already: nothing (unless unkeyed preview tweaks are waiting for those tracks).
    func addKey(in row: KeyRow = .allKeys) {
        addKey(inTracks: row.tracks, actionName: row.addKeyName)
    }

    /// The same for any tracks, a row's or not: the control channel's `preview commit` keys
    /// just the tracks with a tweak waiting.
    func addKey(inTracks tracks: [Track.Name], actionName: String) {
        pause()
        let hasPendingPreview = tracks.contains { unkeyedPreview[$0] != nil }
        guard document.canAddKey(at: currentTime, in: tracks) || hasPendingPreview else { return }
        var next = document
        // The picture without the mix: keys hold scenes, the mixer stays a tool (Keep Mix first).
        let time = next.addKey(scene, at: currentTime, in: tracks)
        for track in tracks { unkeyedPreview.removeValue(forKey: track) }
        set(next, actionName: actionName)
        // Right beside a neighbour the key lands a little further on: keep the cursor on it.
        currentTime = time
    }

    /// Deletes the keys of that moment, in every track (All keys) or in `row`'s. A track left
    /// without keys leaves its settings in the live scene, so the picture stays.
    func deleteKey(id: Timeline.Moment.ID, in row: KeyRow = .allKeys) {
        pause()
        guard let i = timeline.index(of: id, in: row.tracks) else { return }
        var next = document
        next.deleteKey(at: i, in: row.tracks)
        clearUnkeyedPreview()
        set(next, actionName: "Delete Key")
        handBackLiveCamera(from: next)
        dropSelectionWithoutKey()
    }

    /// After deleting or clearing keys: cameras aren't undone, so `set` kept the old live view;
    /// once the Camera track has no keys, the view at the cursor (in `next`) becomes the live
    /// camera, as the rest of the scene does (not undone either: undoing brings the keys back,
    /// and each key its camera).
    func handBackLiveCamera(from next: SceneDocument) {
        // Only when it differs: `liveScene` is observed, and a clear of another lane leaves it as it was.
        if timeline.track(.camera).keys.isEmpty, liveScene.camera != next.liveScene.camera {
            liveScene.camera = next.liveScene.camera
        }
    }

    /// A selected row whose key at the cursor is gone is no longer selected, so it doesn't come
    /// back unclicked when a key of that row appears there again.
    func dropSelectionWithoutKey() {
        if selectedKeyRow == .allKeys { selectedRow = .allKeys }
    }

    /// Delete Key in the menu: the selected key (`keyAtCursor`).
    func deleteSelectedKey() {
        guard let key = keyAtCursor else { return }
        deleteKey(id: key.id, in: selectedKeyRow)
    }

    /// Removes every key of a lane's or track's row, leaving its settings as they are at the
    /// cursor (the picture doesn't jump).
    func clear(_ row: KeyRow) {
        pause()
        var next = document
        next.clearTracks(row.tracks, at: currentTime)
        clearUnkeyedPreview()
        set(next, actionName: row.clearName)
        handBackLiveCamera(from: next)
        dropSelectionWithoutKey()
    }

    /// Moves a key along the ruler (it stops short of its neighbours in the same tracks): every
    /// track's key at that moment (All keys) or `row`'s. The cursor goes with it when it was
    /// on that key, so the inspector keeps editing it. Use during a drag like a slider
    /// (`beginEditDrag` / `endEditDrag`): one drag is one undo step. A drag passes `cursorFollows`
    /// as it was when the drag began: decided afresh, a key dragged through the cursor would pick
    /// it up and carry it off.
    func retimeKey(id: Timeline.Moment.ID, in row: KeyRow = .allKeys, to time: Double, cursorFollows: Bool? = nil) {
        pause()
        guard let i = timeline.index(of: id, in: row.tracks) else { return }
        let old = timeline.moments(in: row.tracks)[i].time
        let followsCursor = cursorFollows ?? Timeline.isSameMoment(currentTime, old)
        var new = old
        clearUnkeyedPreview()
        editUndoable("Move Key") { new = $0.timeline.retimeMoment(at: i, in: row.tracks, to: time) }
        if followsCursor {
            let selected = selectedRow
            currentTime = new
            selectedRow = selected
        }
    }

    /// Clears custom cubic Bézier timing handles on key `id` in `row` without changing its easing.
    func resetCurveHandles(ofKey id: Timeline.Moment.ID, in row: KeyRow = .allKeys) {
        pause()
        guard let i = timeline.index(of: id, in: row.tracks) else { return }
        let time = timeline.moments(in: row.tracks)[i].time
        var next = document
        var changed = false
        for name in row.tracks {
            if let k = next.timeline.track(name).keyIndex(at: time) {
                let keyID = next.timeline.track(name).keys[k].id
                if next.timeline.setHandles(ofKeyID: keyID, in: name, inHandle: .some(nil), outHandle: .some(nil)) {
                    changed = true
                }
            }
        }
        guard changed else { return }
        clearUnkeyedPreview()
        set(next, actionName: "Reset Curve Handles")
    }

    func setEasing(_ easing: Timeline.Easing, ofKey id: Timeline.Moment.ID, in row: KeyRow = .allKeys) {
        pause()
        guard let i = timeline.index(of: id, in: row.tracks) else { return }
        editUndoable("Change Easing") { $0.timeline.setEasing(easing, ofMomentAt: i, in: row.tracks) }
    }

    /// Whole turns on the way to the next key, for a Camera or Shape lane's key or a
    /// Placement track's: the camera's orbit, or the shape about the up axis.
    func setTurns(_ turns: Int, ofKey id: Timeline.Moment.ID, in row: KeyRow) {
        pause()
        guard let i = turningMoment(of: id, in: row) else { return }
        editUndoable("Change Turns") { $0.timeline.setTurns(turns, ofMomentAt: i, in: row.tracks) }
    }

    /// The index of key `id` in `row` (the key at the cursor when nil) if it can take turns: a
    /// row that takes turns (`KeyRow.takesTurns`), a track that turns, a key after it.
    func turningMoment(of id: Timeline.Moment.ID?, in row: KeyRow) -> Int? {
        guard row.takesTurns,
              let i = id.map({ timeline.index(of: $0, in: row.tracks) }) ?? timeline.momentIndex(at: currentTime, in: row.tracks),
              timeline.canTurn(momentAt: i, in: row.tracks) else { return nil }
        return i
    }

    /// Whether the selected key can take turns.
    var canSetTurns: Bool { !isPlaying && turningMoment(of: nil, in: selectedKeyRow) != nil }

    /// The selected key's turns, 0 when it can't turn.
    var turnsAtCursor: Int {
        let row = selectedKeyRow
        guard row.takesTurns, let i = timeline.momentIndex(at: currentTime, in: row.tracks) else { return 0 }
        return timeline.turns(ofMomentAt: i, in: row.tracks)
    }

    /// Straight or smooth camera travel through the keys.
    func setCameraPath(_ path: Timeline.CameraPath) {
        editUndoable("Change Camera Path") { $0.timeline.cameraPath = path }
    }

    /// The animation's length in seconds (never shorter than its last key).
    func setTimelineLength(_ length: Double) {
        editUndoable("Change Length") { $0.timeline.length = length }
    }

    /// Makes `changed` the document, as one undo step unless a drag is under way. Cameras stay
    /// where they are (`SceneDocument.keepingCameras(of:)`): only a key that comes back or is
    /// new brings its own.
    func applyDocument(_ changed: SceneDocument, actionName: String) {
        set(changed, actionName: actionName)
    }

    /// Sets the live camera (when `cameraKeyID` is nil) or an existing Camera key's camera inside
    /// an open undo group, registering the previous camera so Undo restores both shape and camera
    /// together and Redo reapplies both (used when a shape mutation fallback moves the camera).
    func setMutatedCamera(_ camera: OrbitCamera, cameraKeyID: UUID?, actionName: String) {
        movingCamera = nil
        let previous: OrbitCamera
        if let cameraKeyID {
            var nextTimeline = timeline
            guard let old = nextTimeline.setCamera(camera, ofKeyID: cameraKeyID), old != camera else { return }
            previous = old
            timeline = nextTimeline
        } else {
            previous = liveScene.camera
            guard previous != camera else { return }
            liveScene.camera = camera
        }
        guard let undoManager, undoManager.groupingLevel > 0 else { return }
        registerUndoStep(actionName: actionName) { state in
            state.setMutatedCamera(previous, cameraKeyID: cameraKeyID, actionName: actionName)
        }
    }

    private func set(_ changed: SceneDocument, actionName: String) {
        let before = document.withoutLiveCamera
        document = changed.keepingCameras(of: document)
        // The cursor directly, not `currentTime`: an undo mid-drag mustn't commit the
        // moving camera (and between keys add a key) halfway through. Pulled back to another moment
        // (Length shortened), it leaves behind what belonged to the old one, as `currentTime` does:
        // a preview kept would be written into the key it lands on by the next edit.
        let time = min(cursorTime, timeline.length)
        if time != cursorTime {
            if !Timeline.isSameMoment(time, cursorTime) { leaveMoment() }
            cursorTime = time
        }
        let isReplay = undoManager?.isUndoing == true || undoManager?.isRedoing == true
        if beforeDrag == nil || isReplay { registerUndo(back: before, actionName: actionName) }
    }

    /// Clears transient unkeyed preview tweaks (used on playback start, undo, or discard).
    func clearUnkeyedPreview() {
        if !unkeyedPreview.isEmpty { unkeyedPreview.removeAll() }
    }

    /// Toggles the free-camera preview override (`Custom Camera`, step 57a) without pausing
    /// playback or touching the animated Camera track.
    func setCustomCamera(_ on: Bool) {
        guard usesCustomCamera != on else { return }
        if on {
            let current = shownScene.camera
            commitMovingCamera()
            customCamera = current
            usesCustomCamera = true
        } else {
            stillWheelCommit?.cancel()
            movingCamera = nil
            usesCustomCamera = false
            customCamera = nil
        }
        onViewportNeedsRedraw?()
    }

    /// Updates the stored custom preview camera directly (called by `commitMovingCamera` and
    /// `Inspector+Camera`), cancelling any pending wheel-scroll buffer so it cannot overwrite the edit.
    func storeCustomCamera(_ camera: OrbitCamera) {
        stillWheelCommit?.cancel()
        stillWheelCommit = nil
        movingCamera = nil
        customCamera = camera
    }

    func beginEditDrag() {
        pause()
        cancelShapeMutation()
        beforeDrag = document.withoutLiveCamera
        dragStartScene = scene
        isEditingDrag = true
    }

    func endEditDrag(actionName: String) {
        guard let before = beforeDrag else { return }
        beforeDrag = nil
        dragStartScene = nil
        isEditingDrag = false
        registerUndo(back: before, actionName: actionName)
    }

    /// Discards an in-progress slider/key drag by restoring its pre-drag document so an undo or
    /// history jump mid-drag never snapshots uncommitted drag state onto the Redo stack.
    private func discardActiveEditDrag() {
        guard let before = beforeDrag else { return }
        beforeDrag = nil
        dragStartScene = nil
        isEditingDrag = false
        document = before.keepingCameras(of: document)
    }

    /// Drops a light or fractal move under way in the picture or on the light ball. It holds the
    /// whole lighting or placement from before the undo: committed at mouse-up, it would bring the
    /// undone edit back as a new step and clear Redo.
    private func discardPictureDrag() {
        movingLighting = nil
        movingPlacement = nil
        pictureDragDiscards += 1
    }

    /// Single funnel for every `undoManager.registerUndo` call in `AppState`, guaranteeing
    /// `undoHistory` always stays synchronized with `undoManager` across document, file URL, and
    /// camera-fallback undo steps.
    private func registerUndoStep(actionName: String,
                                  setActionNameIfUnrecorded: Bool = false,
                                  undoAction: @escaping (AppState) -> Void) {
        guard let undoManager else { return }
        let isNewForwardEdit = !undoManager.isUndoing && !undoManager.isRedoing
        inUndoGroup {
            undoManager.registerUndo(withTarget: self, handler: undoAction)
            if !setActionNameIfUnrecorded || !recordedUndoInCurrentGroup {
                undoManager.setActionName(actionName)
            }
            if isNewForwardEdit {
                undoHistory.record(actionName: actionName, replacingCurrentGroup: recordedUndoInCurrentGroup,
                                   maxLevels: undoManager.levelsOfUndo)
                recordedUndoInCurrentGroup = true
            }
        }
    }

    /// Records how to return to `before`. Undoing goes back through `set`, which records
    /// the way forward again, and UndoManager files that as the redo.
    private func registerUndo(back before: SceneDocument, actionName: String) {
        // Check against `keepingCameras(of: document)` so camera-only changes on existing Camera
        // keys (which undo intentionally preserves) never push a phantom no-op undo step.
        guard before.keepingCameras(of: document).withoutLiveCamera != document.withoutLiveCamera,
              undoManager != nil else { return }
        registerUndoStep(actionName: actionName) { state in
            state.cancelGroundProbe()
            state.cancelShapeMutation()
            state.clearUnkeyedPreview()
            state.discardActiveEditDrag()
            state.discardPictureDrag()
            state.set(before, actionName: actionName)
        }
    }

    /// Jumps directly to `target` in `undoHistory` by stepping `undoManager` backward or forward
    /// to that state, keeping `⌘Z`, `⇧⌘Z`, `fileURL`, and camera-fallback undo fully in sync.
    func jumpToUndoHistory(index target: Int) {
        guard let undoManager,
              undoManager.groupingLevel == 0,
              undoHistory.entries.indices.contains(target),
              target != undoHistory.currentIndex else { return }
        pause()
        cancelGroundProbe()
        cancelShapeMutation()
        clearUnkeyedPreview()
        discardActiveEditDrag()
        discardPictureDrag()
        var safety = undoHistory.entries.count
        while undoHistory.currentIndex > target, undoManager.canUndo, safety > 0 {
            safety -= 1
            undoManager.undo()
        }
        while undoHistory.currentIndex < target, undoManager.canRedo, safety > 0 {
            safety -= 1
            undoManager.redo()
        }
        if !undoManager.canUndo && !undoManager.canRedo && undoHistory.entries.count > 1 {
            undoHistory.reset()
        }
    }

    private func installUndoObservers(for manager: UndoManager) {
        let center = NotificationCenter.default
        undoObservers = [
            center.addObserver(forName: .NSUndoManagerDidUndoChange, object: manager, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated { self?.undoHistory.didUndo() }
            },
            center.addObserver(forName: .NSUndoManagerDidRedoChange, object: manager, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated { self?.undoHistory.didRedo() }
            },
            center.addObserver(forName: .NSUndoManagerDidCloseUndoGroup, object: manager, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated {
                    if let self, self.undoManager?.groupingLevel == 0 {
                        self.recordedUndoInCurrentGroup = false
                    }
                }
            },
        ]
    }

    private func removeUndoObservers() {
        for token in undoObservers {
            NotificationCenter.default.removeObserver(token)
        }
        undoObservers.removeAll()
    }

    isolated deinit {
        presetRetryTask?.cancel()
        presetFolderWatcher?.stop()
        removeUndoObservers()
    }

    /// Runs `body` inside an undo group: the one already open (a key or mouse event's, or
    /// undo's own for the redo), or a complete group of its own.
    /// No group is open when a slider reports the end of its drag after the mouse event has
    /// finished, and for accessibility presses (VoiceOver), which aren't events at all. Left
    /// to itself the undo manager would open an automatic group that stays open until the
    /// next event ends, and the next edit would join this step.
    func inUndoGroup(_ body: () -> Void) {
        guard let undoManager, undoManager.groupingLevel == 0 else { body(); return }
        let groupsByEvent = undoManager.groupsByEvent
        undoManager.groupsByEvent = false
        undoManager.beginUndoGrouping()
        body()
        undoManager.endUndoGrouping()
        undoManager.groupsByEvent = groupsByEvent
    }
}
