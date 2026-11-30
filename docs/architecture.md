# Architecture

## Three layers

| Layer | Folder | Owns | Talks to |
|---|---|---|---|
| Model | `Foldscape/Model/` | The scene as plain data: `SceneModel` = `OrbitCamera` + `Fractal` (iterations, `FoldPlane`s, fold passes, pre/post `FractalTransform`, rotation step, second fold and its shift, scale, centre, `BaseShape`) + `Lighting` (sun, sky, bounces) + `Material` (trap banding, one colour per fold plane, slope tint) + `Lens` (aperture, focus, both relative to the camera distance) + `Post` (exposure, tone map, vignette, grain, chromatic aberration, `Grade` lift/gamma/gain). Each part has a `clamped()` and tolerant decoding. `Symmetry` (tetrahedral / octahedral / icosahedral plane lists and centre directions; `Fractal.withSymmetry` fills them in, `Symmetry.matching` names the current one; not stored). Also the file format (`SceneFile`, versioned JSON; `SceneFile+Image` puts the same JSON into a picture's XMP metadata and reads it back), `PresetLibrary` (built-in and user preset folders; Foundation file I/O only), and `FinalRenderSettings` (size, samples, format of a final render; not part of the scene). | Nothing. No Metal, no SwiftUI. |
| Renderer | `Foldscape/Renderer/` | Every Metal object. `Renderer` adds one sample of a `SceneModel` snapshot to an accumulation image (`encodeSample`, optionally writing the denoiser's guide images) and turns the sum into a picture (`encodePresent`: blended with a denoised image if given, then the post stack and, for the window, the HDR stretch), into the window (16-bit float, extended linear sRGB) or offscreen (8-bit sRGB). It caches one pipeline per (iteration count, plane count, folds repeat, extended stack): the 126 plain ones built in the background at launch, starting with the current plane count; the 21 iteration counts of any other combination built in the background the first time a shape needing it is drawn; the present pass has one. `Renderer+FocusProbe` measures the surface under a double-click by rendering one pixel of the main kernel's `focusProbe` mode (no extra pipelines). `Denoiser` wraps MetalFX's temporal denoised scaler; `GuideImages` holds its six input images. `FinalRender` renders a frozen scene at any size, tile by tile in GPU jobs of about 60 ms, pausing while the window previews; `FinalImage` presents its sum for a file format and writes it with ImageIO (PNG, PNG 16-bit, HEIC with an HDR gain map, OpenEXR). `ViewportRenderer` is the window's `MTKViewDelegate`: restarts, preview vs refine, the sample target, the two denoisers (preview 2×, still 1×), last frame's camera for motion, re-presenting when only the look (post settings, HDR headroom) changed, asking macOS for HDR (EDR) when HDR highlights is on, and stopping at 128 samples while a final render runs. It reports progress (and the window's pixel size) to `RenderProgress`. | Reads a scene snapshot each frame. Never writes the scene; only writes `RenderProgress` and `FinalRender`'s own progress. |
| UI | `Foldscape/UI/` | `AppState` (the live scene, the viewing choices: debug view, sample target, Denoise and HDR highlights, the current file, the preset lists, undo, `renderProgress`, the final render under way), the final render (`AppState+FinalRender`: start, stop, cancel, keeping the Mac awake, the notification; `FinalRenderDialog`, `FinalRenderStrip`, `DockProgress`), the viewport and its mouse controls (`ViewportView`, double-click to focus through a closure `MetalViewport` hands it), the `Inspector` panel (Render, Light, Material, Camera, Lens, Post, Fractal, Base Shape, Fold Planes with the Symmetry menu, Fold passes and Fold twice, transforms with the rotation step: `Inspector+Lens`, `Inspector+Post`, `Inspector+Lighting`, `Inspector+Material`, `Inspector+BaseShape`, `Inspector+FoldPlanes`, `Inspector+Transforms`, `SliderRow`, `NumberField`, `ColourSwatch` with `HSBColour`), the debug key overlay (with the sample count), the View, File (`FileMenu`) and Presets (`PresetsMenu`) menus. | Only `MetalViewport` touches the renderer (it hands `AppState` a closure that makes a `FinalRender` on it). |

Shaders live in `Foldscape/Shaders/`. Every struct shared by Swift and Metal is defined once in
`SharedTypes.h`. Swift sees it through `Foldscape-Bridging-Header.h`, and Metal `#include`s it directly.
`DistanceEstimate.h` holds the formula and nothing else: `distanceEstimate()`, `colourSources()` (for colour: trap value and palette weights from the fold history),
`baseShapeDistance()`, `boundingRadius()`, and the `iterations`, `foldPlaneCount`, `foldsRepeat` and `extendedStack` function constants. Every other shader function only passes the
`FractalUniforms` struct through. The formula-independent stages:

| File | Holds |
|---|---|
| `Render.metal` | the main kernel `renderSample`: camera ray, then path tracer or debug view, then accumulate (and the guide images, when asked); also the focus probe's output. Threads cover the whole image or one tile (`FrameUniforms.tileOrigin`) |
| `CameraRay.h` | `generateRay` (pinhole or thin lens), `subpixelOffset`, `lensOffset` (docs/math.md, "Depth of field") |
| `Guides.h` | the denoiser's guide images from the first hit: image position, reversed depth, motion (`docs/math.md`, "Guide images") |
| `Marcher.h` | rays, the bounding ball, sphere tracing (`march`), normals; shared by camera, bounce and shadow rays |
| `PathTracer.h` | sky, sun cone sampling, cosine bounces, surface colour (mixes the material's colours by `colourSources()`), `radiance()` |
| `DebugViews.h` | Normals, Steps, Depth, Distance Estimate (Albedo and Motion are in `Render.metal`, from the path tracer's first hit) |
| `Random.h` | per-pixel, per-sample random numbers (PCG hash); no clock, so renders repeat exactly |
| `Present.metal` | `presentImage`: sum ÷ samples, stretch if smaller, blend with the denoised image, then for Shaded only the post stack (chromatic aberration, exposure, vignette, tone curve, grade, grain sized by the picture's height) and the HDR stretch. `PresentUniforms.output` picks linear light, sRGB-encoded values (16-bit PNG) or the light before the tone curve (OpenEXR) |

**Function constants** (values baked in when a pipeline compiles) have their indices in `SharedTypes.h`
(`FunctionConstant`). There are four: the iteration count, the fold-plane count, whether folds
repeat (fold passes above 1; even an unused repeat loop cost 6–19%, step 11a) and the extended stack
(a base shape other than the plain box, a rotation step or the second fold; left in, they cost the default scene 25%, step 11b). Fractal values that
don't change a loop (plane normals, fold pass count, transforms as matrices, one pre-rotation per iteration, scale, centre, base shape) are plain uniforms
(`FractalUniforms`), so editing them is instant. Adding another constant multiplies the pipelines, so it
needs a measured speed reason (rule in `CLAUDE.md`). Bounces didn't have one (about 1%): they're a uniform
in `LightingUniforms`, with the loop fixed at `MaxBounces` (8).

## Files and presets

- File → Open… / Save / Save As… (`FileMenu`) read and write `SceneFile` JSON: format name, version, scene.
  Everything read is clamped. Missing fields keep defaults, so later steps can add settings without a
  version bump.
- Presets are scene files: built-in in `Foldscape/Presets/*.preset.json` (shipped in the app), the
  user's in `~/Library/Application Support/Foldscape/Presets/`.
- Loading a file or preset goes through `AppState.load`: one undo step that restores the shape and the
  current file (the camera isn't undone).
- Open also reads a Foldscape PNG or HEIC (the scene in its XMP metadata); the current file is then none,
  so Save asks where to save rather than writing JSON over the picture.

## Undo

- Covers fractal, lighting, material, lens and post: everything but the camera. The camera is where you look;
  Reset Camera (⌘0) is the way home. Viewing choices (debug view, sample target, Denoise, HDR highlights) aren't undone either.
- Lives in `AppState`, on the window's `UndoManager`. Edits go through `setFractal` / `setLighting` / `setMaterial` / `setLens` / `setPost`.
- One step = one slider drag (`beginEditDrag`/`endEditDrag`; the colour popover's hue, saturation and brightness are sliders too), one typed value (on Return or when
  the box loses focus), one stepper click, one Reset, one Add/Remove Plane, one symmetry picked, one Open or preset, one double-click focus.

## Data flow

```
mouse/trackpad → ViewportView ─────────────┐ edits AppState.scene.camera (Double)
Inspector camera rows ─────────────────────┤
Inspector fractal / light / material / lens / post rows → set… ┤ registers undo
double-click → Renderer.measureFocusDistance → setLens ┤
File / Presets menu → AppState.load ────────┤ replaces the scene (clamped), sets the file
Inspector Render rows, View menu ⌘1–⌘7, ⌘D ┤ sampleTarget, denoise, hdr, debugView (viewing choices)
                                           │
SwiftUI views (Inspector, DebugViewKey) ◄──┤ observe and redraw
                                           │
ViewportRenderer.draw ── snapshots ─────────┘ copies once per frame, never writes back
        └─► RenderProgress (samples, preview, ms) ─► DebugViewKey
```

## One frame

```
MTKView (about 60 times a second)
  └─ ViewportRenderer.draw(in:)
       1. snapshot scene + debug view + Denoise + drawable size, and the look (post settings +
          the screen's HDR headroom, if HDR highlights is on); compare with last frame
            look changed only → no restart: the next present uses it; if nothing is being drawn
                            (target reached), presentAgain re-runs only step 4 on the kept samples
            changed       → restart: Shaded starts in preview (½ resolution each axis), debug views at full
                            (anything but the camera changed → the preview denoiser forgets its history)
            still 0.15 s  → restart in refine (full resolution)
            target reached (or a frame still on the GPU) → draw nothing; the window keeps the last picture
       2. Renderer.encodeSample: pick the pipeline for the iteration and plane counts, fill
          FrameUniforms (resolution, sample index, random offset, jitter, debug view, writesGuides),
          CameraUniforms (this frame's and last frame's, with the lens radius and focus distance), FractalUniforms, LightingUniforms,
          MaterialUniforms; one GPU thread per accumulation pixel
            preview + Denoise: a fresh one-sample frame (random offset = frame count, one Halton
                               jitter), writing the guide images
            refine + Denoise:  guide images written by sample 0 only (pixel centres)
       3. Denoise (Shaded, Denoise on):
            preview: Denoiser 2× (½ size → window), history kept while only the camera moves
            refine:  Denoiser 1× on the running sum, for the first 127 samples
            (both told the post exposure, the brightness the picture is shown at)
       4. Renderer.encodePresent: accumulation (and denoised image) → post stack → drawable;
          denoised share 1 in preview, 1 − log₂(samples)/7 in refine (about 0.2 ms)
       5. present, commit; the completion handler records GPU time and frees the next frame
Tests use Renderer.renderAccumulation (raw sums, for the furnace test) and renderOffscreen
(presented 8-bit image, for reference images): the same encode calls, a fixed sample count,
no denoiser. Denoiser and guide-image tests drive Denoiser directly.
GPU
  └─ renderSample (Render.metal):
       random stream     from pixel + sample index
       generateRay       through the pixel centre for sample 0, a random point in it after;
                         with a lens (Shaded only) from a random lens point, aimed at the focus plane
       (distance-estimate view: distanceView on a plane through the target, no march)
       march             clip to the bounding ball, sphere-trace distanceEstimate()
       colour, by FrameUniforms.debugView:
         shaded          radiance(): per surface, a shadow ray to a random point on the sun's
                         disc (next event estimation) plus a cosine-weighted bounce; escaping
                         rays pick up the sky; up to `bounces` surfaces; dark red if inside
         normals / steps / depth   DebugViews.h
       accumulate        add to the pixel's float sum (sample 0 overwrites)
       guide images      if writesGuides: depth, motion, normal, albedo of the first hit (Guides.h)
  └─ MetalFX temporal denoised scaler (Denoiser.swift): colour + 6 guide images → clean image
  └─ presentImage (Present.metal):
       sum ÷ samples (bilinear stretch when the preview is smaller), blended with the denoised
       image ÷ its sample count (read at three points when chromatic aberration is on)
       Shaded only, the post stack (Model/Post, docs/math.md "Post"):
         linear light:  × exposure → × vignette → tone curve (ACES, AgX, Filmic, Reinhard, None)
         screen values: lift/gamma/gain per channel → grain (seeded by position, no clock;
                        grains 1 pixel up to 1800 pixels tall, then height ÷ 1800 across)
         HDR:           linear 0.5…1 stretched up to the screen's headroom (≤ 4×; 1 offscreen)
       write: window float texture (macOS converts to the screen), offscreen 8-bit sRGB,
              or for a final render a 16-bit texture (FinalImage)
```

## A final render

```
File → Render Final Image… (⌘R) → FinalRenderDialog → save panel → AppState.startFinalRender
  copy the scene; FinalRender(width, height, samples) on the window's Renderer
  macOS activity: user-initiated, no idle sleep (ended when done)
  FinalRender.run, in a Task on the main actor (never blocks it):
    work = (sample 0, tile 0), (sample 0, tile 1) … (sample 1, tile 0) …  tiles 512 × 512
    each GPU job: as many units as fit in ~60 ms (measured and adjusted after every job),
                  encodeSample(tile:) per unit, commit, await completion
    before each job: wait while the window previews (RenderProgress.isPreview)
    Stop & Save: finish the sample under way, keep it;  Cancel: throw, drop it
    meanwhile the window stops refining at 128 samples
  FinalRender.save → FinalImage: present pass(es) into shared textures, read back,
    ImageIO in a background task:
      PNG          8-bit sRGB, scene in XMP
      PNG 16-bit   rgba16Unorm, shader encodes sRGB, scene in XMP
      HDR (HEIC)   the 16-bit picture as base + the same with headroom 4 → ISO gain map, scene in XMP
      OpenEXR      the light before the tone curve, half float, linear sRGB; scene in name.exr.json beside it
  strip at the top of the window, Dock icon progress bar, notification when saved
  while it runs: the window's close button is disabled; quitting asks (AppDelegate): Keep Rendering,
    Save What's Done and Quit (Stop & Save, then quit once written), Quit Without Saving
```

## Project setup

- `Foldscape.xcodeproj` uses *synchronized folders*: any file inside `Foldscape/` or `FoldscapeTests/`
  is in the build automatically. Adding a file never changes the project file.
- Targets: `Foldscape` (the app, macOS 26+) and `FoldscapeTests` (Swift Testing, hosted in the app so
  tests can use the GPU).
- Tests never read or write the source folder (it's in ~/Documents, which macOS guards and would ask
  about after every build). Reference images come from the test bundle; output goes to the temp folder.
- Build and test from the terminal:
  `xcodebuild test -project Foldscape.xcodeproj -scheme Foldscape -destination 'platform=macOS' -derivedDataPath build`
