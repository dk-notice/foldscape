# Step 14a — Video frames (PNG sequence)

## What was built

- **File → Render Video… (⇧⌘R)**, greyed out without keys or while a render runs. A dialog
  (`UI/VideoRenderDialog`): size (Window ×1/×2, 720p, HD, 4K, custom; always even), **Draft: half size**,
  frame rate (24/25/30/60), samples (16–4096; below 128 is a grainy draft), seconds from/to (to = the
  timeline's length means "to the end", which follows the timeline), PNG or PNG 16-bit sequence. An
  estimate line: size, frames, time (from the window's time per sample), disk space ("up to").
- **Render…** asks for a folder (Open panel, "Render Here"), then checks what it holds
  (`VideoFolder.contents`): empty; the same video (alert: Resume / Render All Again); another video
  (alert: Replace, frames outside the stretch stay); and free disk space (warns, Render Anyway).
- **The folder:** `frame_00000.png` on (numbers count from the timeline's start, so a stretch slots in),
  each with its scene inside like a final render PNG; `video.foldscape` (the timeline, opens in Foldscape);
  `video-render.json` (size, rate, samples, format, noise rule).
- **While it runs:** a strip under the final-render strip ("Video 960 × 540 · 27 of 60 frames done ·
  128 / 256 samples · 49 s left", Stop After Frame, Stop Now), the Dock bar over the whole video, the Mac
  kept awake, a notification when done. The window stays usable; the render pauses while it previews;
  Play is greyed out. Quit asks: Keep Rendering / Finish This Frame and Quit / Quit Now.

## Key decisions

- **Per-frame noise** (owner, from two test clips of `docs/clips/fly-around.foldscape`, 960×600, 128
  samples): `VideoRender.randomOffset(frame:) = n × 65536`, added to the sample number through
  `FinalRender.randomOffset` (the `FrameUniforms.randomOffset` the window already had). No shader change.
  At 128 samples the two clips' ProRes files were the same size: per-frame noise costs no bit rate there.
- **Frames first, always.** A frame is written as `.partial.png` and renamed when whole, so a crash or
  Quit Now never leaves a broken frame; leftovers are cleared on the next run. Movies (14b) will be made
  from these frames, so movie renders resume the same way.
- **Resume = same record and same timeline.** The timeline is compared as read back from the file
  (`VideoFolder.asSaved`: loading clamps and fills defaults). Key ids are part of the timeline, so a
  rebuilt timeline with new keys is "another video" even if it looks the same.
- **The renderer never sees the timeline:** `VideoRender` (UI layer, beside `AppState`) asks
  `Timeline.scene(at: n ÷ rate)` of a frozen copy and hands each scene to a `FinalRender` made by
  `AppState.makeFinalRender` (now with a random offset). Frame `n` is at `n ÷ rate`; the last frame is one
  frame before the end, so a looping clip doesn't repeat its first picture.
- **`AppState.isRendering`** (final render or video) replaces the old `finalRender != nil` checks: menus,
  toolbar, Play, window close, the window's 128-sample cap.
- Settings are viewing choices (`AppState.videoRenderSettings`), not saved or undone: nothing new in the
  scene, so the "Adding a scene part" checklist didn't apply.

## Tests

- `VideoRenderTests`: frame numbers and times, a stretch keeps the timeline's numbers, even and half
  sizes, the folder recognises its own video (record or timeline change → another video), stray frames
  are another video, every frame a PNG with its scene, noise differs between frames of one still scene,
  **resume renders only missing frames and they are byte-identical**, Stop finishes the frame under way,
  Stop Now keeps finished frames and leaves no partial file (and clears an old one).
- 208 tests pass; reference images unchanged.
- On screen (computer use): the dialog, draft and range updating the estimate, a 60-frame draft into a
  folder, Stop Now (25 of 60 kept), Resume after deleting a frame (alert said 24 of 60; the re-rendered
  frame was byte-identical in the app too), the finished strip. The Open panel needed full-screen control
  (Go to Folder ⇧⌘G, then Render Here).

## Measured

- Fly-around, 960×540, 256 samples: about 1.5 s a frame on the M4 Max; PNG about 0.9 MB (1.7 bytes per
  pixel, so the "up to" 3 bytes is a safe upper bound).

## Known limits

- Frames rendered by a different build of Foldscape may differ slightly from new ones (shader changes):
  resume doesn't know.
- Replace keeps another video's frames outside the stretch, and from then on counts them as this video
  (the alert says so).

## Try in the app

- Open `docs/clips/fly-around.foldscape`, ⇧⌘R, Draft: half size, 32 samples, Render… into a new folder.
  Watch the strip; orbit the camera (it pauses). Stop Now part-way, ⇧⌘R again into the same folder:
  Resume. Select the frames in Finder and press Space to flip through them (movies come in 14b).
- By hand (background computer use can't): the Size, Frame rate and Samples pop-ups, ⇧⌘R itself, the
  Quit question during a render (all three buttons), and the low-disk warning.
