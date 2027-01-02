import Foundation
import Observation

/// How the picture in the window is shown and what a drag in it acts on: the debug view, samples,
/// Denoise, HDR, the moving preview's size, the aspect lock, the composition guides, the Light Guide's switch, the scroll preferences, the Move picker, the light
/// that is picked, the HUD's notice, and what the renderer reports back. Viewing choices, none
/// saved in a scene file or undone; the ones remembered across launches are written to the
/// preferences here. `AppState` holds one as `viewport` (step 68a-1b).
///
/// It holds no reference to the document, to `AppState` or to the other areas. What the scene itself needs while it is
/// edited (a camera, light or placement being dragged, the Custom Camera) stays in `AppState`,
/// beside the edit rules that read it.
@Observable
final class ViewportState {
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
    /// The shape the picture is held to, with a dark matte around it (step 74). Remembered
    /// across launches; not saved in scene files and not undone. The renderer never reads it:
    /// the picture's view itself is laid out at this shape (`PictureFrame`), so everything that
    /// measures from the view follows.
    var aspectLock: AspectLock {
        didSet { if aspectLock != oldValue { aspectLock.remember(in: userDefaults) } }
    }
    /// The composition guides laid over the picture (step 76). Remembered across launches; not
    /// saved in scene files and not undone. The renderer never reads them: the window draws
    /// them over the picture (`CompositionGuidesOverlay`), so no saved image has them.
    var compositionGuides: CompositionGuides {
        didSet { if compositionGuides != oldValue { compositionGuides.remember(in: userDefaults) } }
    }
    /// Whether the Light Guide may be drawn over the picture (step 83): the shown Local
    /// light's bulb, aim and beam, while lights are being worked on (`AppState.showsLightGuide`).
    /// Remembered across launches; not saved in scene files and not undone. The renderer never
    /// reads it: the window draws the guide (`ViewportView`), so no saved image has it.
    var lightGuideIsOn: Bool {
        didSet { if lightGuideIsOn != oldValue { userDefaults.set(lightGuideIsOn, forKey: "lightGuide") } }
    }
    /// The choices above as the renderer pulls them each frame (`ViewportOptions`). Reading it
    /// reads each of them, which is also what wakes a paused viewport when one changes
    /// (`MetalViewport`).
    var options: ViewportOptions {
        ViewportOptions(debugView: debugView, sampleTarget: sampleTarget, denoise: denoise, hdr: hdr,
                        previewResolution: previewResolution, previewFrameRateFloor: previewFrameRateFloor,
                        highlightedStop: highlightedStop)
    }

    /// The gradient stop whose part of the fractal the picture lights up (step 70b-2): the pin
    /// the pointer rests on in the gradient ramp, or the stop the eyedropper just found or added.
    /// A viewing choice: not saved, not undone, never in a saved image.
    var highlightedStop: Int?
    /// Whether the gradient ramp's eyedropper is on: the pointer over the picture then shows on
    /// the ramp which color is under it, and a click there adds or finds a stop (`AppState+Eyedropper`).
    var eyedropperIsOn = false {
        didSet {
            // One pointer, one tool: the mask's eyedropper and a light's tool go off.
            if eyedropperIsOn { maskEyedropperIsOn = false; lightClickTool = nil }
            guard !eyedropperIsOn, oldValue else { return }
            showProbedRampPosition(nil)
            // A stop its last click lit up would otherwise stay lit: only the pointer's next
            // move over the picture, with the eyedropper still on, puts that out.
            highlightedStop = nil
        }
    }
    /// Where along the gradient ramp the surface under the eyedropper's pointer gets its color,
    /// 0…1, or nil over the sky. It follows the mouse, so SwiftUI doesn't watch it: the ramp's
    /// tick (`GradientRampTick`) is a layer moved through `onProbedRampPosition`.
    @ObservationIgnored private(set) var probedRampPosition: Double?
    @ObservationIgnored var onProbedRampPosition: ((Double?) -> Void)?
    /// The view `onProbedRampPosition` moves, so a view that goes away unhooks only itself:
    /// SwiftUI may make a section's new tick before it takes the old one down.
    @ObservationIgnored weak var probedRampPositionOwner: AnyObject?
    func showProbedRampPosition(_ position: Double?) {
        guard position != probedRampPosition else { return }
        probedRampPosition = position
        onProbedRampPosition?(position)
    }
    /// Whether the Material Mask's eyedropper is on (step 70e-2): the pointer over the picture
    /// then shows on the mask's band bar which value of the pattern is under it, and a click
    /// centers the band there (`AppState+Eyedropper`). Never on together with the ramp's.
    var maskEyedropperIsOn = false {
        didSet {
            if maskEyedropperIsOn { eyedropperIsOn = false; lightClickTool = nil }
            if !maskEyedropperIsOn, oldValue { showProbedMaskValue(nil) }
        }
    }
    /// The light's tool a click in the picture works with (step 82: Aim, Place or Highlight),
    /// or nil. Like the eyedroppers, it takes the picture's clicks while it is on, so only one
    /// of the three is on at a time. A viewing choice: not saved, not undone.
    var lightClickTool: LightClickTool? {
        didSet {
            guard lightClickTool != nil else { return }
            eyedropperIsOn = false
            maskEyedropperIsOn = false
        }
    }
    /// The mask pattern's value under the mask eyedropper's pointer, or nil off the fractal.
    /// Like `probedRampPosition`, it follows the mouse and SwiftUI doesn't watch it.
    @ObservationIgnored private(set) var probedMaskValue: Double?
    @ObservationIgnored var onProbedMaskValue: ((Double?) -> Void)?
    @ObservationIgnored weak var probedMaskValueOwner: AnyObject?
    func showProbedMaskValue(_ value: Double?) {
        guard value != probedMaskValue else { return }
        probedMaskValue = value
        onProbedMaskValue?(value)
    }
    /// The histograms of the gradient's driver and the mask's pattern in the picture, as the
    /// renderer reports them.
    let driverReadout = DriverReadout()
    /// Whether a trackpad two-finger drag zooms (legacy) instead of orbiting / Shift-panning.
    /// Remembered across launches (viewing preference; not saved in scene files).
    var trackpadScrollZooms: Bool {
        didSet { userDefaults.set(trackpadScrollZooms, forKey: "trackpadScrollZooms") }
    }
    /// Whether mouse scroll-wheel zoom direction is inverted. Remembered across launches.
    var invertMouseScrollZoom: Bool {
        didSet { userDefaults.set(invertMouseScrollZoom, forKey: "invertMouseScrollZoom") }
    }

    /// What a drag in the picture moves (step 21a). A viewing choice: not saved, not undone.
    var moveTarget = MoveTarget.camera
    /// The light the Light tab shows, the light ball rings and a Light drag moves (steps 23a,
    /// 23b); read it through `AppState.shownLight`, which falls back when an extra light goes.
    /// A viewing choice.
    var selectedLight = LightChoice.sun
    /// The headlight as it was when last switched off or removed, so switching it on again
    /// brings back its beam, brightness and colour. For this run of the app only: not saved,
    /// not undone (undoing the switch brings the light back by itself).
    var lastHeadlight: Light?
    /// The Light Stack's row whose Solo is on (step 71b-2a; a button held down until then):
    /// the window shows that light alone (`AppState.pictureScene`), until Solo is clicked
    /// again or another scene is opened. Read it through `AppState.soloedSource`, which is nil
    /// once the light has gone. A viewing choice; the scene, final renders and presets never
    /// see it.
    var soloedSource: LightSource?

    /// Brief HUD notice shown below the top Move pill (e.g. when attempting to drag a Headlight
    /// in Move: Light or recalling an empty camera slot). Viewing state: not saved, not undone.
    var notice: String?
    /// Most recent HUD notice message shown, kept after the pill auto-clears so the control
    /// channel's `notice` command can read it back reliably.
    @ObservationIgnored private(set) var lastNotice: String?
    @ObservationIgnored private var noticeTask: Task<Void, Never>?

    /// What the viewport's renderer reports back: samples so far, GPU time.
    let renderProgress = RenderProgress()

    @ObservationIgnored private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults) {
        self.userDefaults = userDefaults
        let savedSamples = userDefaults.object(forKey: "sampleTarget") as? Int
        sampleTarget = savedSamples.flatMap { Self.sampleTargetChoices.contains($0) ? $0 : nil }
            ?? Self.defaultSampleTarget
        previewResolution = PreviewResolution(remembered: userDefaults.string(forKey: "previewResolution"))
        previewFrameRateFloor = PreviewFrameRateFloor(remembered: userDefaults.object(forKey: "previewFrameRateFloor") as? Int)
        aspectLock = AspectLock(remembered: userDefaults)
        compositionGuides = CompositionGuides(remembered: userDefaults)
        // On until switched off: a preference never written reads as on.
        lightGuideIsOn = userDefaults.object(forKey: "lightGuide") as? Bool ?? true
        trackpadScrollZooms = userDefaults.bool(forKey: "trackpadScrollZooms")
        invertMouseScrollZoom = userDefaults.bool(forKey: "invertMouseScrollZoom")
    }

    /// The picture's aspect ratio (`width / height`), falling back to `4:3` before the first frame draws.
    var aspect: Double {
        let size = renderProgress.pixelSize
        guard size.x > 0, size.y > 0, (size.x > 1 || size.y > 1) else { return 4.0 / 3.0 }
        return Double(size.x) / Double(size.y)
    }

    /// Displays a transient notice pill in the viewport HUD, auto-clearing after `duration`.
    func showNotice(_ message: String, duration: Duration = .seconds(2.8)) {
        notice = message
        lastNotice = message
        noticeTask?.cancel()
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled else { return }
            self?.notice = nil
        }
    }

    /// Cancels any pending notice timer and clears the HUD notice immediately.
    func clearNotice() {
        noticeTask?.cancel()
        noticeTask = nil
        notice = nil
    }

    /// Clears both the visible HUD notice and the remembered last notice (`notice clear`).
    func clearNoticeHistory() {
        clearNotice()
        lastNotice = nil
    }
}
