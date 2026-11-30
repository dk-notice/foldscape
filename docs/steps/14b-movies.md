# Step 14b — Movie files

## What was built

- The video dialog's Format list adds **H.264 movie**, **HEVC 10-bit movie** and **ProRes 422 HQ
  movie** (owner chose these four-plus-PNG formats; 8-bit HEVC left out: H.264 is the "plays anywhere"
  choice). For a movie: **Keep frames** (off by default), the movie's size in the estimate, and a red
  note with Render greyed out when the frame is past the encoder's limit (H.264 4096 a side, HEVC 8192).
- **Render…** asks for a movie file (Save panel; `.mp4` for H.264/HEVC, `.mov` for ProRes). The frames
  go in a folder beside it, named after it: `clip.mp4` → `clip frames/` (same contents as a 14a folder).
- After the last frame, `UI/MovieWriter` makes the movie from the PNGs off the main thread (strip:
  "Making movie “clip.mp4” · 40 of 60 frames · 2 s left", Stop). It's written as
  `clip frames/movie.partial.mp4`, read back to the end (`MovieWriter.check`: frame count and length),
  moved over the movie's name, and only then are the frames removed.
- **Removing frames** (`VideoFolder.removeFrames`): only `frame_*.png` of the movie's stretch, then
  `video-render.json` and `video.foldscape` once no frame of any number is left, then the folder once
  it's empty (Finder's `.DS_Store` aside). Anything else stays and keeps the folder.
- **Resume:** rendering to the same movie name finds the frames folder: Resume / Render All Again, or,
  with every frame there, **Make Movie** (straight to encoding). A Stop, failure or Quit at any point keeps
  all finished frames; a half-written movie is removed (or cleared on the next run).
- Quit while making the movie: Keep Making Movie / Quit Now (every frame is on disk).

## Key decisions

- **Colour:** tagged Rec.709 primaries and matrix with the **sRGB transfer curve**
  (`AVVideoTransferFunction_IEC_sRGB`). With the usual Rec.709 curve tag QuickTime shows mid-tones
  lighter than the PNGs (the "QuickTime gamma shift"). Non-Apple players may ignore the sRGB tag.
- **Bit depth:** H.264 is fed 8-bit frames; HEVC (Main10) and ProRes 16-bit frames, so the frames
  folder record says `png16` for them and a PNG 16-bit sequence and a ProRes movie share frames.
- **Quality:** constant quality, no choice in the dialog (owner agreed). The two encoders' scales differ:
  measured on the fly-around clip, H.264 0.85 and HEVC 0.75 both leave ~1.7/255 mean error at 128 samples.
  HEVC is only ~15 % smaller there; its point is 10-bit (no banding).
- **Size limits** measured: H.264 refuses 4112 wide (4096 × 4096 works); HEVC took 8704, ProRes 11520.
  Past the limit `AVAssetWriterInput` raises an Objective-C exception that **crashes the app**, so the
  writer checks `canApply(outputSettings:)` first, and the dialog stops it before rendering.
- The session is ended at `frames ÷ rate`, so the last frame lasts a whole frame (a one-frame movie works).

## Tests

- `MovieTests`: every codec writes every frame at `n ÷ rate`; read back colour-managed (as QuickTime
  does), 16 greys and 8 colours match the PNGs within 3 (ProRes) / 5 (H.264, HEVC). Tagging the Rec.709
  curve instead fails this in every codec (tried). The file carries the sRGB tag; HEVC is 10-bit. A short
  movie fails `check`; cancelling leaves no movie; one-frame movie; too big is an error, not a crash.
- `VideoRenderTests`: a movie is saved and its folder removed; Keep frames keeps them (and a real frame
  has no colour bias); finished frames go straight to the movie and Stop keeps them; removing frames
  touches only our files.
- 217 tests pass; reference images unchanged.
- On screen: the dialog (formats, Keep frames, estimate), a 60-frame H.264 draft (960 × 540, 16 samples):
  strip "Movie saved", frames folder gone, QuickTime plays it with the window's colours. The Save panel
  had to be clicked by the owner (`docs/howto.md`).

## Measured

- Movie bytes per pixel per frame, fly-around at 640 × 360: H.264/HEVC ≈ 0.18 at 128 samples, about
  twice at 16 (grain); ProRes ≈ 1.1 either way. The estimate uses these.

## Try in the app

- Open `docs/clips/fly-around.foldscape`, ⇧⌘R, Draft: half size, 16 samples, HEVC 10-bit movie,
  Render… and save as a movie. Watch "Making movie" at the end, then Show in Finder: only the movie.
  Open it in QuickTime Player beside the window; loop it (View → Loop).
- Again with Keep frames: the `… frames` folder stays. Stop part-way and render the same movie again:
  Resume. Render it once more: Make Movie.
- By hand (background computer use can't): the Size, Frame rate and Samples pop-ups, ⇧⌘R, the Save
  panel, the size warning (Size: Window ×2 with H.264), and Quit while making a longer movie (both buttons).
