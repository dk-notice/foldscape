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
///
/// Four areas of viewing choices are objects it holds, none pointing back at it: `workspace`,
/// `studio`, `viewport` and `timelineView`. What decides which scene is edited and shown stays
/// here, beside the edit and undo rules that read and write it: the cursor, the selected row,
/// playback, Auto-Key, the unkeyed preview, the Custom Camera, and a camera, light or placement
/// while a drag moves it (step 68a-1b).
@Observable
final class AppState {
    /// The scene while the timeline is empty. With keys, they hold the scenes and this waits.
    private(set) var liveScene = SceneModel() { didSet { keptEditedScene = nil; keptCurvePlot = nil } }
    /// The animation: eight tracks of keys (steps 12d, 37a).
    private(set) var timeline = Timeline() {
        didSet {
            keptEditedScene = nil
            keptKeyIndexAtCursor = nil
            keptMoments.removeAll(keepingCapacity: true)
            keptAnimatedCurveParameters = nil
            keptCurvePlot = nil
            timelineChanges &+= 1
        }
    }
    /// Counts every write of `timeline`: what a list worked out from the keys alone is kept
    /// against (`KeyChangeCache.animatedPaths`), cheaper than comparing two timelines.
    @ObservationIgnored private(set) var timelineChanges = 0
    /// The strip's rows of moments as last merged (`moments(in:)`), until the timeline changes.
    @ObservationIgnored private var keptMoments: [[Track.Name]: [Timeline.Moment]] = [:]

    /// `timeline.moments(in:)`, merged once per timeline instead of once per redraw: merging
    /// compares every key with the one before it, and a cursor move changes none of them.
    func moments(in names: [Track.Name]) -> [Timeline.Moment] {
        access(keyPath: \.timeline)
        if let kept = keptMoments[names] { return kept }
        let moments = timeline.moments(in: names)
        keptMoments[names] = moments
        return moments
    }
    /// `CurveParameter.animated(in:)` as last worked out, until the timeline changes.
    @ObservationIgnored private var keptAnimatedCurveParameters: [CurveParameter]?

    /// Every numeric setting that changes somewhere in the clip (`CurveParameter.animated(in:)`),
    /// worked out once per timeline: it reads every key, and the Timeline menu and the Curve
    /// Editor ask at every redraw (a fifth of a cursor move's time at 1,000 key times).
    var animatedCurveParameters: [CurveParameter] {
        access(keyPath: \.timeline)
        if let kept = keptAnimatedCurveParameters { return kept }
        let animated = CurveParameter.animated(in: timeline)
        keptAnimatedCurveParameters = animated
        return animated
    }
    /// The Curve Editor's plot as last sampled, with what it was sampled for.
    @ObservationIgnored private var keptCurvePlot: (parameter: String, spacing: Double, plot: Timeline.CurvePlot)?

    /// `timeline.curvePlot(for:over:sampleSpacing:)` of the live scene, sampled once until the
    /// timeline, the live scene, the setting or the spacing changes: the Curve Editor asks at
    /// every redraw (a zoom, a hover, a drag's own state), and sampling blends a scene per sample.
    func curvePlot(for parameter: CurveParameter, sampleSpacing: Double) -> Timeline.CurvePlot {
        access(keyPath: \.timeline)
        access(keyPath: \.liveScene)
        if let kept = keptCurvePlot, kept.parameter == parameter.id, kept.spacing == sampleSpacing { return kept.plot }
        let plot = timeline.curvePlot(for: parameter, over: liveScene, sampleSpacing: sampleSpacing)
        keptCurvePlot = (parameter.id, sampleSpacing, plot)
        return plot
    }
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
            // A Solo on an extra light is kept by the light's place in the list. When the number
            // of extra lights changes (one added or removed, an undo, another scene) that place
            // may hold another light, or hold one again later: the Solo ends here, for good,
            // instead of coming back by itself on a light nobody soloed.
            var soloedAmong: Int?
            if case .light(.extra) = viewport.soloedSource { soloedAmong = scene.lighting.lights.count }
            if newValue.liveScene != liveScene { liveScene = newValue.liveScene }
            if newValue.mixer != mixer { mixer = newValue.mixer }
            if newValue.timeline != timeline { timeline = newValue.timeline }
            if newValue.cameraSlots != cameraSlots { cameraSlots = newValue.cameraSlots }
            if let soloedAmong, soloedAmong != scene.lighting.lights.count { viewport.soloedSource = nil }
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
        cancelPhotoPaletteRead()
        selectedRow = .allKeys
        clearUnkeyedPreview()
    }
    /// The row whose key at the cursor was clicked, a lane (step 38a) or one track of an opened
    /// lane (step 40a): the strip's key controls and Delete Key act on that row's tracks only.
    /// All keys when the cursor reached a key any other way. A viewing choice.
    var selectedRow = KeyRow.allKeys
    // (A `didSet` that clamps would call itself forever under @Observable.)
    private var cursorTime: Double = 0 { didSet { keptEditedScene = nil; keptKeyIndexAtCursor = nil } }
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
    private(set) var unkeyedPreview: [Track.Name: SceneModel] = [:] { didSet { keptEditedScene = nil } }
    var hasUnkeyedPreview: Bool { !unkeyedPreview.isEmpty }
    /// Free-camera preview override (step 57a): orbit/pan/zoom freely during playback or paused
    /// inspection without pausing or touching the animated Camera track. Viewing choice only.
    private(set) var usesCustomCamera = false
    /// The free-roaming preview camera used while `usesCustomCamera` is on.
    private(set) var customCamera: OrbitCamera?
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
    /// The surface in the picture on screen at an image point (0…1 across and down) and the way
    /// it faces there, for a light's picture tools (`AppState+LightClick`); nil on the sky, with
    /// the camera inside the shape, or before the shape's picture is there. Set by
    /// `MetalViewport`; takes about a frame on the GPU.
    @ObservationIgnored var measureSurfaceSpot: ((SceneModel, _ x: Double, _ y: Double) async -> SurfaceSpot?)?
    /// The gradient driver's raw value in the picture on screen at an image point (0…1 across
    /// and down), for the gradient ramp's eyedropper (`AppState+Eyedropper`); nil where the
    /// gradient colors nothing. Set by `MetalViewport`; answers at once, from the driver image.
    @ObservationIgnored var readDriverValue: ((_ x: Double, _ y: Double) -> Double?)?
    /// The same for the Material Mask's pattern, for the band bar's eyedropper; nil off the
    /// fractal or with the mask off.
    @ObservationIgnored var readMaskValue: ((_ x: Double, _ y: Double) -> Double?)?
    /// True while one of them is measuring, so a second press waits its turn instead of racing it.
    @ObservationIgnored var isMeasuringCamera = false
    /// Reads the light of the picture on screen for the Meter (`AppState+Meter`): the brightness
    /// of each pixel of a half-size copy. Set by `MetalViewport`.
    @ObservationIgnored var measureLight: (() async -> Result<[Float], ViewportRenderer.ControlFailure>)?
    @ObservationIgnored var isMetering = false
    /// Measures the shape's lowest point for Show Ground and Touch Shape (`AppState+Ground`), set
    /// by `MetalViewport` like the measurements above: scene → world height, or nil when no shape is seen.
    @ObservationIgnored var measureLowestPoint: ((SceneModel) async -> Double?)?
    @ObservationIgnored var isMeasuringGround = false
    @ObservationIgnored var groundProbeTask: Task<Void, Never>?
    /// The number of the latest photo being read for a palette (`AppState+PhotoPalette`);
    /// counting up is also how a read under way is dropped.
    @ObservationIgnored var photoPaletteRead = 0
    /// Renders a small thumbnail on a background GPU slot (`ThumbnailRenderer`), set by
    /// `MetalViewport`. Yields while the viewport orbits or plays.
    @ObservationIgnored var renderThumbnail: ((SceneModel, _ size: SIMD2<Int>, _ samples: Int, _ priority: Thumbnail.Priority) async -> CGImage?)?
    /// Synchronous thumbnail cache lookup (`ThumbnailRenderer.cached`), set by `MetalViewport`.
    @ObservationIgnored var cachedThumbnail: ((SceneModel, _ size: SIMD2<Int>, _ samples: Int) -> CGImage?)?
    /// Resolves camera-safe, lit mutations and 3×3 variations via GPU `.focusProbe` + shaded
    /// brightness passes across Shape, Surface, and Light scopes, at the viewport's aspect ratio
    /// and probing the active mixed `shownScene` when Mixer is on. Set by `MetalViewport`, which
    /// holds the renderer.
    @ObservationIgnored var resolveMutation: ((Mutation.Scope, SceneModel, Mutation.Strength, UInt64, _ aspect: Double, _ shownScene: (@Sendable (SceneModel) -> SceneModel)?) async -> SceneModel?)?
    @ObservationIgnored var resolveVariations: ((Mutation.Scope, SceneModel, Mutation.Strength, UInt64, Int, _ aspect: Double, _ shownScene: (@Sendable (SceneModel) -> SceneModel)?) async -> [SceneModel?]?)?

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
    /// The throwaway Palettes folder a `--control` or benchmark launch saves into (`forLaunch` makes it, in the
    /// temporary folder), removed on exit. Never the user's own folder.
    @ObservationIgnored private let ephemeralPalettesFolder: URL?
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
    /// The document's rules about keys, asked without reading the live scene: menus and the strips
    /// ask them in their views, and through `document` each would redraw at every slider step.
    private var keysOnly: SceneDocument {
        var document = Self.emptyDocument
        document.timeline = timeline
        return document
    }
    private static let emptyDocument = SceneDocument()

    /// The key under the timeline's cursor, if any: the one the inspector edits. Kept until the
    /// timeline or the cursor changes, as `editedScene` is: the window asks at every frame it
    /// draws (`shownScene`, through `mixerApplies`).
    var keyIndexAtCursor: Int? {
        access(keyPath: \.timeline)
        access(keyPath: \.cursorTime)
        if let keptKeyIndexAtCursor { return keptKeyIndexAtCursor }
        let index = keysOnly.keyIndex(at: cursorTime)
        keptKeyIndexAtCursor = .some(index)
        return index
    }
    /// `keyIndexAtCursor` as last worked out (which may be "no key"); nil when not worked out.
    @ObservationIgnored private var keptKeyIndexAtCursor: Int??
    /// The cursor is between keys (or before the first, after the last): the picture is the
    /// timeline's, and an edit to a track with keys adds one there.
    var isBetweenKeys: Bool { !timeline.isEmpty && keyIndexAtCursor == nil }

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
    ///
    /// Kept until one of the four things it is made from changes. Every inspector row asks for
    /// it at every redraw, and between keys each answer was a blend of the whole scene: over a
    /// third of the main thread's time while scrubbing (step 68b-2, `scripts/scrub-benchmark.py`).
    private var editedScene: SceneModel {
        // Told to SwiftUI even when the kept scene answers: a view redraws for what it read.
        access(keyPath: \.liveScene)
        access(keyPath: \.timeline)
        access(keyPath: \.cursorTime)
        access(keyPath: \.unkeyedPreview)
        if let keptEditedScene { return keptEditedScene }
        var scene = SceneDocument(liveScene: liveScene, timeline: timeline).scene(at: cursorTime)
        for (track, preview) in unkeyedPreview {
            track.copy(from: preview, into: &scene)
        }
        keptEditedScene = scene
        return scene
    }
    /// `editedScene` as last worked out; nil once the live scene, the timeline, the cursor or
    /// the tweaks not keyed change (each one's `didSet`).
    @ObservationIgnored private var keptEditedScene: SceneModel?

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
        // The rest of a drag an undo dropped (`set` has the same): no tweak is staged either.
        if editDragWasDropped { return }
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
    /// The moment at the cursor comes from the kept list: found through the timeline, every
    /// track's keys were merged again per row at each redraw.
    func canAddKey(in row: KeyRow) -> Bool {
        let moment = moments(in: Track.Name.allCases).first { Timeline.isSameMoment($0.time, currentTime) }?.time
        return keysOnly.canAddKey(atMoment: moment, in: row.tracks) && !isPlaying
    }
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
    /// What the window draws: `shownScene`, with only the soloed light in it while a Solo is on.
    var pictureScene: SceneModel {
        var scene = shownScene
        if let solo = soloedSource {
            // While playing, the picture may lack an extra light the cursor's scene has: then
            // the whole picture shows, not a black one.
            if case .light(let choice) = solo, scene.lighting.light(choice) == nil { return scene }
            scene.lighting = scene.lighting.soloed(solo)
        }
        return scene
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

    /// Linear undo/redo history synchronized with `undoManager` so the History popover can list
    /// recorded steps and jump to any state in one click. Viewing state only.
    private(set) var undoHistory = UndoHistory()
    /// A hidden row's key is never the selected one.
    private func deselectHiddenRow() {
        if !timelineView.showsCurveEditor, !keyRows.contains(selectedRow) { selectedRow = .allKeys }
    }

    /// The strip's rows of keys as shown now.
    var keyRows: [KeyRow] {
        KeyRow.shown(lanes: timelineView.showsLanes, open: timelineView.openLanes, timeline: timeline, showEmptyLanes: timelineView.showsEmptyLanes)
    }
    /// Lanes currently hidden because they have no keys and `timelineView.showsEmptyLanes` is off.
    var hiddenLanes: [Lane] {
        guard timelineView.showsLanes, !timelineView.showsEmptyLanes else { return [] }
        return Lane.allCases.filter { lane in
            lane.tracks.allSatisfy { timeline.track($0).keys.isEmpty }
        }
    }
    /// How the window is laid out: mode, panels, widths, tabs, Clean Canvas (`WorkspaceState`).
    let workspace: WorkspaceState
    /// The preset lists, this session's pins and the Variations grid's choices (`StudioState`).
    let studio: StudioState
    /// The user's saved palettes (the Palette Library's My Palettes).
    let palettes: SavedPalettesState
    /// How the picture is shown and what a drag in it acts on (`ViewportState`).
    let viewport: ViewportState
    /// How the timeline strip is laid out: lanes, the Curve Editor, the hover preview (`TimelineViewState`).
    let timelineView: TimelineViewState
    private static let cleanCanvasNotice = "Clean Canvas · press Tab to restore"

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
    /// The frame-rate benchmark this launch asked for, if any (`AppState+Launch`).
    @ObservationIgnored var benchmarkRequest: OrbitBenchmarkRequest?
    @ObservationIgnored var requestBenchmarkQuit: (() -> Void)?
    @ObservationIgnored weak var mainWindow: NSWindow?
    /// The undoable part as it was when a slider drag began; nil when no drag is under way.
    @ObservationIgnored private var beforeDrag: SceneDocument?
    /// Snapshot of `scene` captured synchronously in `beginEditDrag()` before the first drag tick
    /// mutates `scene`, so live-scene thumbnail grids (`StudioBrowser` Forms) stay frozen on the
    /// pre-drag scene without observing `scene` at drag rate. Nil when no drag is under way.
    @ObservationIgnored private(set) var dragStartScene: SceneModel?
    /// The camera and the mixer blend the picture showed at that same moment, for the grid that
    /// shows them too (`StudioVaryView`). Read only while `dragStartScene` is set.
    @ObservationIgnored private(set) var dragStartViewportCamera: OrbitCamera?
    @ObservationIgnored private(set) var dragStartViewportMixer: Mixer?
    /// Observed mirror of `beforeDrag != nil` (flips only at drag start and end, never per tick),
    /// so `Inspector`, `TimelineRuler`, and `StudioBrowser` skip live work mid-drag and refresh once on release.
    private(set) var isEditingDrag = false
    /// True from the undo or history jump that dropped an open drag (`discardActiveEditDrag`)
    /// until the view that was dragging ends it (`endEditDrag`): the mouse button is still down
    /// and the view goes on sending the drag's movements. They are ignored (`set`,
    /// `applySceneEdit`): each would be an edit of its own from the undone scene, a step per
    /// movement, and clear Redo. The
    /// ruler and the Curve Editor read it too, for what their drags move besides the document
    /// (the cursor, a Camera key's value, their own readouts). The picture's and the light
    /// ball's drags have `pictureDragDiscards` for the same.
    @ObservationIgnored private(set) var editDragWasDropped = false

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
    /// The preferences this launch reads and writes: the user's own, or a throwaway set under
    /// `--control` and the benchmark. The inspector's `@AppStorage` values are kept there too
    /// (`ContentView`).
    @ObservationIgnored let userDefaults: UserDefaults

    init(presetLibrary: PresetLibrary = .standard, paletteLibrary: PaletteLibrary = .standard,
         userDefaults: UserDefaults = .standard,
         recordsRecentFiles: Bool = true, ephemeralPalettesFolder: URL? = nil) {
        studio = StudioState(presetLibrary: presetLibrary)
        palettes = SavedPalettesState(library: paletteLibrary)
        self.ephemeralPalettesFolder = ephemeralPalettesFolder
        self.userDefaults = userDefaults
        self.recordsRecentFiles = recordsRecentFiles
        workspace = WorkspaceState(userDefaults: userDefaults)
        viewport = ViewportState(userDefaults: userDefaults)
        timelineView = TimelineViewState(userDefaults: userDefaults)
        autoKey = userDefaults.object(forKey: "timelineAutoKey") as? Bool ?? true
        workspace.onCleanCanvasNotice = { [weak self] shows in
            guard let self else { return }
            if shows {
                viewport.showNotice(Self.cleanCanvasNotice, duration: .seconds(2.2))
            } else if viewport.notice == Self.cleanCanvasNotice {
                viewport.clearNotice()
            }
        }
        workspace.hasPins = { [studio] in !studio.snapshots.isEmpty }
        timelineView.onLanesFolded = { [weak self] in self?.selectedRow = .allKeys }
        timelineView.onRowsChanged = { [weak self] in self?.deselectHiddenRow() }
        if recordsRecentFiles {
            reloadRecentFiles()
        }
    }

    /// Removes the temporary Palettes folder made for a `--control` or
    /// `FOLDSCAPE_ORBIT_BENCHMARK` launch, if any. (Its preferences are in memory:
    /// `MemoryDefaults`.)
    func cleanupEphemeralDefaults() {
        if let ephemeralPalettesFolder {
            try? FileManager.default.removeItem(at: ephemeralPalettesFolder)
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
        cancelTransientWork()
        timelineView.hoveredKey = nil
        timelineView.selectedCurveParameterID = nil
        viewport.lastHeadlight = nil  // the loaded scene's switch starts from a new headlight, not the old scene's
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

    /// Stops playback and drops everything in flight (probes, a camera, light or placement move
    /// under way, the Custom Camera, an unkeyed preview) before another scene replaces this one:
    /// a file, a preset or a pinned snapshot. None of it belongs to the scene that arrives.
    func cancelTransientWork() {
        pause()
        cancelGroundProbe()
        cancelShapeMutation()
        cancelPhotoPaletteRead()
        stillWheelCommit?.cancel()
        stillWheelCommit = nil
        movingCamera = nil  // the scene that arrives brings its own camera
        movingLighting = nil
        movingPlacement = nil
        setCustomCamera(false)
        clearUnkeyedPreview()
        viewport.soloedSource = nil  // a Solo belongs to the scene it was switched on in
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

    /// Applies a named material finish or metal preset as one undo step, pausing playback first.
    func applyMaterialPreset(_ preset: MaterialPreset) {
        pause()
        set(\.material, to: scene.material.applying(preset), actionName: "\(preset.name) Material")
    }

    /// Applies a studio or outdoor lighting mood as one undo step, pausing playback first. A
    /// separate backdrop is kept when the Backdrop section says so; otherwise the mood makes
    /// the backdrop the sky again and a notice says it did, since the switch is on another tab.
    /// A mood made for light through the shape says where Subsurface is when the shape has none.
    func applyLightingMood(_ mood: LightingMood) {
        pause()
        let hadBackdrop = scene.lighting.separateBackground
        let keeps = workspace.keepsBackdropWithMood
        // A mood replaces the extra lights: a Solo on one would pass to the mood's light in its place.
        if case .light(.extra) = viewport.soloedSource { viewport.soloedSource = nil }
        set(\.lighting, to: scene.lighting.applying(mood, keepingBackdrop: keeps),
            actionName: "\(mood.name) Mood")
        // One notice at a time, so both are said in one when both apply.
        let relinked = hadBackdrop && !keeps
        let hint = mood.wantsSubsurface && scene.material.subsurface <= 0
        if relinked && hint {
            viewport.showNotice(Self.backdropRelinkedAndSubsurfaceNotice, duration: .seconds(5))
        } else if relinked {
            viewport.showNotice(Self.backdropRelinkedNotice)
        } else if hint {
            viewport.showNotice(Self.moodWantsSubsurfaceNotice)
        }
    }

    static let backdropRelinkedNotice = "Backdrop switched off by the mood · to keep it: World → Backdrop"
    static let moodWantsSubsurfaceNotice = "For thin parts to glow: Surface → Light Through → Subsurface"
    static let backdropRelinkedAndSubsurfaceNotice =
        "Backdrop switched off by the mood (to keep it: World → Backdrop) · for thin parts to glow: Surface → Light Through → Subsurface"

    /// Match Sky (step 71-2): the backdrop takes the sky's brightness and colors and stays a
    /// separate one, as one undo step.
    func matchBackdropToSky() {
        change(\.lighting, actionName: "Match Backdrop to Sky") { $0 = $0.withBackdropMatchingSky() }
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
    func editUndoable(_ actionName: String, _ change: (inout SceneDocument) -> Void) {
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
        let isReplay = undoManager?.isUndoing == true || undoManager?.isRedoing == true
        // The rest of a drag an undo dropped. Another undo or a redo meanwhile still goes through.
        if editDragWasDropped && !isReplay { return }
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
        if beforeDrag == nil || isReplay { registerUndo(back: before, actionName: actionName) }
    }

    /// Clears transient unkeyed preview tweaks (used on playback start, undo, or discard).
    func clearUnkeyedPreview() {
        if !unkeyedPreview.isEmpty { unkeyedPreview.removeAll() }
    }

    /// Drops the tweaks waiting for `tracks`, which a new key there now holds.
    func clearUnkeyedPreview(of tracks: [Track.Name]) {
        for track in tracks { unkeyedPreview.removeValue(forKey: track) }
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
        editDragWasDropped = false
        beforeDrag = document.withoutLiveCamera
        dragStartScene = scene
        dragStartViewportCamera = activeViewportCamera
        dragStartViewportMixer = activeViewportMixer
        isEditingDrag = true
    }

    func endEditDrag(actionName: String) {
        // Also the end of a drag an undo dropped: the button is up, and edits count again.
        editDragWasDropped = false
        guard let before = beforeDrag else { return }
        beforeDrag = nil
        dragStartScene = nil
        dragStartViewportCamera = nil
        dragStartViewportMixer = nil
        isEditingDrag = false
        registerUndo(back: before, actionName: actionName)
    }

    /// Discards an in-progress slider/key drag by restoring its pre-drag document so an undo or
    /// history jump mid-drag never snapshots uncommitted drag state onto the Redo stack. The
    /// view doesn't hear of it: until it ends the drag, `editDragWasDropped` says so.
    private func discardActiveEditDrag() {
        guard let before = beforeDrag else { return }
        editDragWasDropped = true
        beforeDrag = nil
        dragStartScene = nil
        dragStartViewportCamera = nil
        dragStartViewportMixer = nil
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

    /// Before an undo, a redo or a history jump replaces the document: drops what was still on
    /// its way into the one that goes (a probe's answer, tweaks not keyed, a drag under way).
    private func discardWorkInFlight() {
        // Playback stops first, as for any edit: left on over a timeline the undo emptied, Play
        // and Pause were both dead (`canPlay` was false) and the picture stayed in preview.
        pause()
        cancelGroundProbe()
        cancelShapeMutation()
        cancelPhotoPaletteRead()
        clearUnkeyedPreview()
        discardActiveEditDrag()
        discardPictureDrag()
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
            state.discardWorkInFlight()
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
        discardWorkInFlight()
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
