# Timeline and video

## What it does

Animates the scene. **Keys** hold the whole scene, camera included, at a time in seconds; between
keys the picture blends from one to the next. Play it in the window, then render it as a PNG sequence
or a movie (H.264, HEVC 10-bit or ProRes). A stopped video resumes where it stopped.

| Key 1 at 0 s (the default scene) | Halfway, 2 s | Key 2 at 4 s: orbited 60°, Warm light |
|---|---|---|
| ![The default scene](../images/feature-lights-sun.jpg) | ![The shape turned about 30°, the light in between](../images/feature-timeline-2s.jpg) | ![The shape turned 60°, a warmer sky](../images/feature-timeline-4s.jpg) |

Two keys four seconds apart; the second changes two things (the camera's turn and the light's
colors) so the blend shows both.

## How to use it

View → Show Mixer and Timeline (⌥⌘M) shows the strip under the picture; the timeline is its second
line. Every control: [controls.md, Mixer and timeline strip](../controls.md#mixer-and-timeline-strip)
and [Timeline menu](../controls.md#timeline).

- **Add Key** (⌥⌘K) stores the scene as it is, camera included, at the cursor. Click or drag on the
  ruler to move the cursor (it snaps to keys), then change the scene or orbit: a key is added there
  by itself. A note on the picture says so: `Not on a key · an edit adds a key at 2.4 s`.
- **On a key**, the inspector edits that key. **Between keys** (and before the first or after the
  last), the picture is the blend and any edit, orbiting included, first adds a key there.
- **Key marks** on the ruler: drag one to retime it (it snaps to half seconds and the cursor; Option
  places it freely; keys never pass each other). Right-click for its easing and Delete Key. The mark's
  shape is its **easing**: a diamond for Steady (through the key at an even speed), an hourglass for
  Ease (slows to a stop at the key), a circle for Hold (stays as this key until the next, then jumps).
- **Play** (Space or ⌥Space) plays from the cursor in real time. **Loop** (on by default) starts
  again at the end. **Smooth camera** (on by default) flows the camera through the keys on a curve;
  off, it goes straight from key to key and turns at each. **Length** is how long the animation
  runs.
- **File → Render Video… (⇧⌘R)**, greyed out with no keys or while a render runs, opens the video
  dialog ([controls.md, Render Video](../controls.md#render-video)): **Size** (HD by default),
  **Draft: half size**, **Frame rate** (30 by default), **Samples** (32 by default; below 32 or at half
  size it's a draft), **Seconds** from and to, **Format**, and for movies **Keep frames**. Its estimate
  line shows the size, frame count, time and disk space. The time reads "measuring time…" for a
  moment while it times up to eight frames spread over the chosen seconds. When the seconds, frame
  rate or shape change it times them again, and the old time stays until the new one is ready.
- **Render…** asks for a folder (a PNG sequence) or a movie file. A movie's frames go in a folder
  beside it, named after it: `clip.mp4` → `clip frames/`. The strip at the top of the picture shows
  `Video 960 × 540 · 27 of 60 frames done · 128 / 256 samples · 49 s left`, with **Stop After Frame**
  and **Stop Now**.
- **To resume,** render the same video into the same folder (or to the same movie name). The dialog
  asks: Resume (only the missing frames) or Render All Again. With every frame already there, a
  movie offers Make Movie (straight to making the movie) and a PNG sequence only Render All Again or
  Cancel. Frames of a different video ask before Replace; too little disk space asks before Render
  Anyway.

The timeline is saved in the scene file and undoable: a key edit, Add, Delete or Move Key, easing,
length and the camera path. As everywhere, cameras aren't undone: undo puts the keys back but each
key keeps the camera it has now, except a key that comes back (undoing Delete) brings its own. The
cursor, playing and Loop are viewing choices, not saved. Video settings are remembered while the app
runs, not saved.

## How it works

**Where an edit goes.** `SceneDocument` (in the model) holds the live scene, the mixer and the
timeline, and decides what an edit at the cursor does: with no keys it changes the live scene, on
a key that key, between keys it adds a key there holding the edited scene. Deleting the last key
makes its scene, camera included, the live scene. For undo it gives the document with the live
camera put aside (`withoutLiveCamera`), and brings a recorded state back with today's cameras
(`keepingCameras(of:)`). `AppState` keeps the window's part (the cursor, playback and the undo manager)
and stores the live scene, mixer and timeline as observed properties (Decisions). A camera set
while playing (worked out from the cursor's scene, not the playing picture) only pauses; other
edits pause, then apply.

**The picture at a time.** Before the first key it is the first key, after the last the last, and
between two keys their blend: the same rules as the [Mixer](mixer.md), plus the parts the mixer
leaves alone: the camera (distance on a log scale, the turn the short way round), the fractal's
placement (position straight, the turn as one rotation, size on a log scale), lens and post (the
tone map switches halfway). Easing only
reshapes how fast the blend runs: smoothstep with Ease at both keys, a quadratic with Ease at one,
and Hold waits for the next key. Like the mixer, this all happens on the CPU; the renderer gets one
ordinary scene ([how-it-works.md, Mixer and timeline](../how-it-works.md#mixer-and-timeline)).

**The smooth camera** is a monotone cubic (Fritsch and Carlson's, as in PCHIP) through every key's
camera, value by value: target, distance (on a log scale), yaw, pitch and field of view. Between two
keys each value stays between theirs, so the camera never swings wider than the keys, the usual
trouble with splines. Where a value turns back (yaw swinging left, then right) the camera comes to
rest at that key. Only the camera follows the curve; everything else blends straight.

**The mixer and the timeline.** The mixer works on the key at the cursor. Between keys and while
playing the picture is the timeline's alone, so what plays is what a video shows. A video never
includes a mix: Keep Mix stores it in the key first. Add Key stores the scene without the mix too.

**Playback** works out the time from the clock whenever something asks (the renderer each frame,
the cursor), so nothing SwiftUI watches changes 60 times a second (the cursor line and time readout are drawn
apart) and a slow frame skips ahead: playback keeps to
real time. It plays the window's moving preview: smaller, denoised ([Rendering](rendering.md)). The
inspector is off while it plays; a menu or strip edit or a camera move pauses it first, and starting a final render pauses it too.

**A video** renders one [final render](final-render.md) per frame. Frame `n` shows the timeline at
`n ÷ frame rate` seconds, never the playback clock, so an 8-second video at 30 frames a second is
frames 0 to 239 and the last is 1/30 s before the end (a looping clip doesn't show its first picture
twice). Frame `n`'s random numbers start at sample `n × 65536`: the grain changes from frame to frame
(chosen by eye over grain fixed to the screen) and still repeats exactly.

**Frames first, always.** Each frame is written as `frame_00012.partial.png` and renamed when whole,
so a frame file that exists is complete, even after a crash. Frame numbers count from the timeline's
start, so a re-rendered stretch slots in. The folder also holds `video.foldscape` (the timeline, an
ordinary scene file) and `video-render.json` (size, frame rate, samples, format, noise rule). Resume
compares both with the video about to render: the same means its finished frames are kept. Because
the noise depends only on pixel, sample and frame, a resumed video is identical to one rendered in
one go.

**Saving while the next frame renders.** Once a frame's last sample is done, its picture is made
on the GPU (a fraction of a second), and then it is compressed and written on a CPU core while the
GPU renders the next frame. Up to three frames are written at once; a fourth waits for one of them.
So saving only holds up the video where one save takes longer than three renders. Stop
and Stop Now both wait for frames already being written, so every frame that finished rendering
is kept. A save that fails ends the video before the next frame starts.

**The time estimate** renders up to eight frames of the chosen stretch small, from its first frame to
its last, through the final render's trial ([Final render](final-render.md), How it works), and
averages their cost: a clip's frames can differ ten times in cost. Saves (PNG and H.264 frames
0.03 s per megapixel; PNG 16-bit, and the 16-bit frames behind HEVC and ProRes, 0.07 s) overlap the
next frame, so each frame after the first costs its render or a third of its save, whichever is
longer, and only the last frame's save adds its whole time. A movie adds 0.02 s per megapixel per
frame for making it. A resumed video is estimated as if every frame were rendered.

**Movies** are made from the PNG frames after the last one, off the main thread
(`Making movie “clip.mp4” · 40 of 60 frames · 2 s left`). The movie is written inside the frames
folder, read back to check its frame count and length, moved to its name, and only then are the
frames removed (unless Keep frames). Removing touches only Foldscape's own files: anything else in the
folder stays, and keeps the folder.

| Format | Frames | Notes |
|---|---|---|
| PNG sequence | 8-bit | |
| PNG 16-bit sequence | 16-bit | |
| H.264 movie (`.mp4`) | 8-bit | plays anywhere; at most 4096 pixels a side; quality 0.85 |
| HEVC 10-bit movie (`.mp4`) | 16-bit | no banding in smooth gradients; at most 8192 a side; quality 0.75 |
| ProRes 422 HQ movie (`.mov`) | 16-bit | for editing |

H.264 at 0.85 and HEVC at 0.75 both leave a mean error of about 1.7/255 at 128 samples (measured on
the fly-around clip). Past an encoder's size limit macOS would crash the app, so the dialog stops a
too-big movie before it renders (a red note, Render greyed out). Movies are tagged with Rec. 709
colors but the **sRGB transfer curve**: with the usual Rec. 709 curve, QuickTime shows the mid-tones
lighter than the PNGs.

## Files

- Model: `Foldscape/Model/SceneDocument.swift` (where an edit goes, what undo puts back),
  `Timeline.swift` (keys, easing, the picture at a time, previous and next key), `Playback.swift`
  (the playing clock),
  `CameraPath.swift` (the smooth path), `Blend.swift`, `VideoRenderSettings.swift` (choices, frames,
  drafts, limits), `VideoFolder.swift` (the folder, resume, removing frames).
- Interface: `Foldscape/UI/TimelineRow.swift`, `TimelineRuler.swift`, `KeyMark.swift`,
  `AppState+Timeline.swift` (cursor and playback), `ClockLayerView.swift` (the playing time, kept out
  of SwiftUI), `VideoRender.swift` (frame by frame, saves alongside), `MovieWriter.swift`, `VideoRenderDialog.swift`,
  `VideoRenderStrip.swift`, `AppState+VideoRender.swift`. The time estimate:
  `Foldscape/Model/ExportEstimate.swift` (which frames to try, the arithmetic) and
  `Foldscape/Renderer/ExportTrial.swift` (the trial render).
- Example clip: `docs/clips/fly-around.foldscape` (five keys, a quarter turn each, 8 s, the older
  box shape).

## How it was checked

- `TimelineTests`: no keys give no picture; keys are exact and the ends hold; halfway is the half
  blend; Hold waits; easing shapes; camera distance on a log scale and yaw the short way; the tone
  map switches halfway; blends stay clamped; adding at a key replaces its scene; keys stay in order
  and never pass each other; the length never cuts off the last key; the smooth path passes exactly
  through keys, never overshoots, has no corner at a key and turns the short way; keys at one time
  are pushed apart; the timeline is saved and read back, an empty one isn't written, a bad one is
  clamped or dropped; Previous and Next Key skip the key under the cursor; the playing clock loops
  or stops.
- `SceneDocumentTests`: an edit with no keys, on a key and between keys (it adds a key from the
  blend there); deleting the last key keeps its scene and camera, deleting another leaves the live
  scene; undo ignores the live camera but sees a key's; a state that comes back keeps today's
  cameras, except a key that comes back.
- `TimelineUndoTests`: what the inspector edits with no keys, on a key and between keys (an edit adds
  a key); the mixer acts only on a key; undoing Add Key removes its camera, other undos leave cameras
  alone; retime, easing, delete and camera path undo; a key drag is one step; deleting the last key
  keeps the picture; keys count as unsaved but the cursor doesn't; opening a file brings its
  timeline; the playback time follows the clock; editing pauses playback, and a camera set while
  playing only pauses; nothing plays without keys.
- `VideoRenderTests`: frames evenly spaced and stopping before the end; a stretch keeps the
  timeline's frame numbers; even sizes and half-size drafts; the folder recognises its own video and
  sees frames without a record as another; every frame a PNG with its scene; the noise changes every
  frame; **resume renders only the missing frames and their pixels are identical**; Stop finishes the
  frame under way; Cancel keeps finished frames, including the ones still being written; a save
  that fails stops the video before another frame renders; a movie is saved and its frames removed, Keep frames
  keeps them; finished frames go straight to the movie; removing frames touches only Foldscape's files.
- `MovieTests`: every codec writes every frame at `n ÷ rate`; read back color-managed, as QuickTime
  does, greys and colors match the PNGs within 3 (ProRes) or 5 (H.264, HEVC), and the movie is tagged with the sRGB
  curve (tagging the Rec. 709 curve instead failed this while it was built); a short movie fails the check; a one-frame movie lasts one frame; too big
  is an error, not a crash; cancelling leaves no movie.
- `GalleryTests`: a frozen copy of the fly-around clip, between two keys, matches its stored picture.
- `CameraMoveTests.aMouseWheelSpinIsWrittenOnceItStops`: a wheel spin is one camera write, so
  between keys it adds one key.
- On screen (computer use): step 12d checked Add Key, a ruler click, a key added by orbiting, easing,
  a key drag with snapping, undo, Play and Pause, the smooth switch and "Save changes?" after a key
  edit. Step 14a: the dialog, a 60-frame draft into a folder, Stop Now (25 of 60 kept), and Resume
  after deleting a frame (the re-rendered frame was byte-identical). Step 14b: a 60-frame H.264
  draft, frames folder removed, played in QuickTime with the window's colors (the owner clicked the
  Save panel).
- Time estimate against actual (export timing a, M4 Max, in the app): a clip flying in from twice
  to a quarter of the default distance cost 0.18 s per HD frame at 32 samples at its start and
  1.99 s at its end. Over 32 frames the old guess, from the view at the cursor, would have been
  0.37 × the real time; the trial predicted 1.03 ×. On screen, the fly-around clip's first 2 s
  (60 HD frames, 32 samples, PNG) were estimated at 51 s and took about 55 s (one-off, export
  timing a).
- Saving while the next frame renders, against saving in between (export timing b, M4 Max,
  default shape turning 30°): 30 HD frames at 32 samples 20.5 → 19.0 s; at 8 samples
  6.8 → 5.1 s; 20 4K PNG 16-bit frames at 4 samples 18.1 → 10.7 s with one save at a time, 7.1 s
  with two, 6.9 s with three. Every frame byte-identical before and after. On screen, 30 HD frames
  at 32 samples were estimated at 15 s and took about 16 s (one-off, export timing b).
- `cancelKeepsFinishedFrames` and `aFailedSaveStopsTheNextFrame` each failed with a fault planted
  (a save abandoned on cancel; a failed save noticed only when three are queued) (one-off, export
  timing b).

## Not checked

- The dialog's pop-ups, ⇧⌘R, Space, right-click menus, the smoothness of playback, the low-disk and
  too-big warnings, and the Quit questions during a video or while a movie is made can't be driven by
  background computer use; steps 12d, 14a and 14b leave them to be checked by hand, and record no
  result.
- The size estimates aren't tested, nor how close the time estimate comes (only its arithmetic and
  the trial's frames, `ExportEstimateTests`; the comparison under How it was checked was one-off).

## Known limits

- One lane: every key holds the whole scene, so a camera move can't be retimed apart from a shape
  change. Key marks are small targets, and the ruler doesn't zoom.
- Smooth camera: a looping clip whose last key repeats the first turns slightly at the seam (the
  curve's ends use the straight slope).
- Iterations step one level at a time, so an animation between different counts shows detail
  popping in.
- Resume can't tell frames rendered by an older build of Foldscape from new ones. Replace counts
  another video's frames outside the stretch as this video's from then on (the question says so).
- Movies tagged with the sRGB curve may look slightly different in non-Apple players.
- Playback can't run during a final render (the render waits whenever the window previews).

## Decisions

- **The edit rules are model code (`SceneDocument`), testable without the window or an undo
  manager.** Lanes (Batch 4) rewrite where an edit at a time goes and how keys are kept; with the
  rules in the model, that work changes tested code, not the window's. Cursor, playback and undo
  grouping stay in `AppState`: they are the window's, and so is pausing instead of writing a camera
  set while playing. The live scene, mixer and timeline stay three
  observed properties there, each written only when it changes, so a view that reads only the
  timeline doesn't redraw at every slider step (step 35).

- **In the file: `timeline` beside `scene` and `mixer`, not written when empty.** Each key holds
  `id`, `time`, `easing` and a whole `scene`; the timeline also `length` and `cameraPath`. No
  version bump: files from before the timeline read as before. An easing or camera path this
  version doesn't know reads as Steady or Smooth, and a damaged timeline is dropped rather than
  losing the scene (step 12d).
- **Keys are kept at least 0.02 s apart (`Timeline.minimumGap`), also on loading.** Two keys at one
  time would divide by zero on the smooth camera path (step 12d).
- **Per-frame noise, offset `n × 65536`.** Chosen by eye from two clips of the fly-around (960 × 600,
  128 samples), one with the grain fixed to the screen and one changing every frame. Their ProRes
  files were the same size, so changing grain cost no bit rate there. 65536 is more samples than
  any frame can have, so no two frames share random numbers. It goes in through the final render's
  existing random offset: no shader change (step 14a).
- **Resume compares the timeline as a file gives it back (`VideoFolder.asSaved`).** Loading clamps
  and fills in defaults, so the timeline in memory would not equal its own saved copy. Key ids are
  part of the comparison: a timeline rebuilt with new keys is another video even if it looks the
  same (step 14a).
- **The renderer never sees the timeline.** `VideoRender` sits in the interface layer, asks a frozen
  copy of the timeline for the scene at `n ÷ rate`, and hands each scene to an ordinary final
  render (step 14a).
- **H.264 gets 8-bit frames; HEVC 10-bit and ProRes get 16-bit ones**
  (`VideoRenderSettings.Format.frameFormat`), the same frames a PNG 16-bit sequence writes. 8-bit
  HEVC was left out: H.264 is the "plays anywhere" choice, and HEVC's point here is 10 bits
  (step 14b).
- **Constant quality, no choice in the dialog; H.264 0.85, HEVC 0.75.** The two encoders' scales
  differ: these two leave the same error (about 1.7/255, fly-around at 128 samples). HEVC at 0.85
  spent twice the bytes for 1.1/255. At equal error HEVC was only about 15 % smaller
  (step 14b).
- **Size limits are measured, and checked before `AVAssetWriterInput` is made.** H.264 refused 4112
  wide (4096 × 4096 works); HEVC took 8704 (8192, its standard's 8K, is the limit used); ProRes
  took 11520. Past the limit AVFoundation raises an Objective-C exception, which Swift can't catch,
  so `MovieWriter` asks `canApply(outputSettings:)` first and the dialog refuses earlier still
  (step 14b).
- **The movie's session ends at `frames ÷ rate`,** so the last frame lasts a whole frame and a
  one-frame movie works (step 14b).
- **Estimates come from measurements on the fly-around clip.** Movies: H.264 and HEVC about 0.18
  bytes per pixel per frame at 128 samples and twice that below 128 (grain compresses badly), ProRes
  about 1.1 either way (640 × 360, step 14b). PNG frames measured 1.7 bytes per pixel (960 × 540,
  256 samples, step 14a), so the dialog's "up to" figure is a safe upper bound.
- **A video's time is estimated from eight frames spread over the stretch,** not from the view at
  the cursor: along a clip that flies in a frame's cost rose elevenfold, and the trial over eight
  frames came within 5 % of 32 frames rendered in full. Saves and movie making are constants per
  megapixel (8-bit frames 0.03 s, 16-bit 0.07 s; H.264 0.011, HEVC 0.017, ProRes 0.019 s, all counted as
  0.02), measured on HD frames (export timing a).
- **Up to three frames are written while the next renders** (`VideoRender.savesAtOnce`). Saving
  a frame is CPU work (PNG compression), rendering is GPU work, so they hardly slow each other.
  More than one save at once matters where a save outlasts a render: a 4K 16-bit frame at 4
  samples saved in 0.5 s and rendered in 0.38 s, and one save at a time left that clip at 10.7 s
  against 6.9 s with three. Two came within 3 % of three; three was kept for Macs with slower
  cores. A queue without a limit wouldn't finish sooner (the slower side sets the pace) and would
  hold every waiting frame in memory: at most three keeps it to about 450 MB at 4K 16-bit (the
  GPU's picture and the CPU's copy of each, plus the next frame's picture waiting for a slot). (export timing b)
- **Each save counts itself and notes its error when it ends,** not when the task group is next
  asked: the group is asked only once three saves are queued, so a failed save was seen three
  frames late, minutes at high samples, and the strip's frame count lagged by three. (export
  timing b)
- **"Draft" means below 32 samples or half size.** The line was at 128 until the default became 32;
  it moved so the default isn't called a draft. The movie size estimate still doubles below 128:
  that is a measurement, not the draft rule (step 16).
- **A mouse wheel commits the camera after 0.25 s of stillness.** A wheel has no gesture phases, so
  every click used to commit: the inspector laid out per click and, between keys, the first click
  added a key. Any camera move or commit cancels the wait, so a whole spin is one write and one
  key. Trackpad scrolls and pinches still end on their phases (step 20d).
- **The fly-around clip stores the older box shape.** When the default shape became the
  dodecahedron, the clip (which had no shape of its own) would have flown through it instead of
  around something (step 17b).
