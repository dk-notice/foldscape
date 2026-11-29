# Step 10 — Final render

## What was built

- **File → Render Final Image… (⌘R)**, also a button in the inspector's Render section. A dialog
  (`UI/FinalRenderDialog`) picks the size (window ×1–4, HD, 4K, 8K, custom up to 16384 a side),
  samples (128–16384) and format, and shows the size, an estimated time (from the window's
  measured time per sample) and memory. Render asks where to save, then runs.
- **The render** (`Renderer/FinalRender`): a frozen copy of the scene, drawn in 512 × 512 tiles,
  one GPU job of about 60 ms at a time (the job size is re-measured after every job). Sample 0 for
  every tile, then sample 1… so Stop & Save at any point keeps an even picture.
- **While it runs:** a strip at the top of the viewport (samples, time left, Stop & Save, Cancel),
  a progress bar on the Dock icon, the Mac kept awake (`ProcessInfo.beginActivity`, user-initiated,
  no idle sleep), and a notification when saved. The window stays usable: the render pauses while
  the window previews (camera or slider moving), and the window stops refining at 128 samples so
  the render gets the GPU.
- **Formats** (`Renderer/FinalImage`, all ImageIO):
  - PNG: 8-bit sRGB, the window's picture with HDR off.
  - PNG 16-bit: the same, sRGB-encoded by the shader into a 16-bit texture.
  - HDR (HEIC): our 16-bit picture as the base, plus the same picture with HDR highlights
    stretched to 4×; ImageIO makes the ISO gain map from the two (macOS 26). Preview and Photos
    show the HDR highlights on an HDR screen, the ordinary picture elsewhere.
  - OpenEXR: half float, linear sRGB, the light before the tone curve (exposure, vignette,
    chromatic aberration only), nothing clipped. The scene goes beside it as `name.exr.json` (not `name.json`, which may be the user's own scene file).
- **The scene inside the picture** (`Model/SceneFile+Image`): PNG and HEIC carry the scene JSON as
  XMP metadata (`foldscape:scene`; in a PNG that's an iTXt chunk). File → Open accepts a Foldscape
  PNG or HEIC and loads its scene; the current file is then none, so Save asks where to save.
- **Grain sized by the picture** (`Present.metal`, `grain()`): one pixel up to 1800 pixels tall
  (`GrainReferenceHeight`, so the window looks as in step 9), then grains `height ÷ 1800` pixels
  across, smoothly blended and equally strong.

## Key decisions

- **No denoiser in final renders.** The window shows the raw average from 128 samples (the
  denoiser has faded out), so samples start at 128 and the saved picture equals the window's at
  the same size and sample count (tested exactly).
- **Tiles never change the picture.** Random numbers come from the pixel's position in the whole
  picture and the sample number; `FrameUniforms.tileOrigin` shifts the threads. Tested: a tiled
  render with ragged edges equals one whole-image pass, bit for bit.
- **Full-size sum in memory, tiled dispatch.** Chromatic aberration reads across the picture, so
  the present pass needs all of it. 8K = 530 MB of 32-bit sums, fine on the owner's 64 GB.
- **One GPU job at a time, awaited** (`commitAndWait`), so the main thread is never blocked and the
  window's frames fit between jobs. Classic Metal has no queue priorities; pausing during the
  preview is the workaround.
- **HDR base is ours.** Left alone, ImageIO tone maps the HDR picture into its own, noticeably
  darker, base (measured). `kCGImageDestinationEncodeIsBaseImage` + `…GenerateGainMapWithBaseImage`
  keep our picture; the HDR picture needs `CGImageCreateCopyWithContentHeadroom(4, …)` or the gain
  map comes out empty. HEIC quality 0.95.
- **No function constants.** Tile origin, present output and grain size are uniforms. Still 126
  pipelines.
- The owner asked to revisit MetalFX for faster camera moves: parked in `ideas.md` with what to try.

## Tests

- `FinalRenderTests`: tiles equal an untiled pass; a PNG equals `renderOffscreen` (with grain and
  vignette) and carries the scene; Stop keeps whole samples; Cancel while paused throws and keeps
  nothing; every format writes (PNG 16-bit within 1/255 of PNG, HEIC within 2/255 on average, a
  gain map present, EXR values past white, the scene beside it).
- `GrainSizeTests`: grain per pixel up to 1800 tall (a short picture matches the top of a tall
  one); 4× taller gives grains ~4 pixels wide with the same spread.
- `FinalRenderSettingsTests`: a too-big Window × 4 shrinks both sides alike.
- `SharedTypesTests`: new layouts (FrameUniforms 40 bytes, PresentUniforms still 112).

## Review fixes

- The render pauses only while the window is in preview *and still drawing*
  (`RenderProgress.isFollowingTheMouse`): a window minimised mid-drag never leaves preview.
- A size Metal can't allocate fails with a message instead of crashing (`makeAccumulationIfPossible`).
- A failed save keeps the render; the strip offers Save as PNG 16-bit. Closing the strip gives it up.
- Not done: no confirmation when quitting during a render.

## Gotchas

- `thread` is a Metal keyword (address space): don't name a kernel parameter that.
- HEIC is lossy with half-resolution colour: in a tiny noisy test picture single pixels differ by
  up to ~35/255 from the PNG. Compare averages.
- `CGImage` with 32-bit float components and `noneSkipLast` fails to create; use
  `premultipliedLast` with alpha 1.
- XMP written with a custom prefix reads back by the same `prefix:name` path without registering
  the namespace again.

## Try in the app

- ⌘R, Window size, 1024 samples, PNG: while it renders, orbit the camera (the strip says
  "paused while the window moves"), then let go. Open the saved PNG in Preview next to the
  window. File → Open the PNG: the scene comes back.
- Save as HDR (HEIC) and open it in Preview on the built-in screen: sunlit edges should glow like
  the window with HDR highlights on.
- Grain 2 % and a Window × 3 render: the grain should look the same as in the window when the
  picture is fitted to the screen.
