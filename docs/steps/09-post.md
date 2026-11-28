# Step 9 — Post stack

## What was built

- **9a, post model, exposure, tone curves, re-present.** `Post` in the scene (saved, undoable):
  exposure in stops, tone map ACES / AgX / Filmic / Reinhard / None. Inspector Post section.
  Moving any post setting never restarts the picture (below).
- **9b, vignette, grain, chromatic aberration.** All off by default.
- **9c, grade.** Lift / gamma / gain (`Model/Grade.swift`), overall and per channel. An All / Red /
  Green / Blue switch above three sliders.
- **9e, HDR on screen.** Render → HDR highlights (on by default where a screen can show HDR). The
  window draws 16-bit float, tagged extended linear sRGB; the brightest part of the picture is
  stretched up to the screen's headroom (capped at 4×).
- Review fixes: the denoiser is told the post exposure (it was fixed at the old ×1.1); the
  slider rows' unit column fits "EV" and "%".

Formulas in `docs/math.md`, "Post". (There's no 9d: the letter was planned for review and docs.)

## Key decisions

- **Post changes only re-present.** `ViewportRenderer` strips `post` from the scene before
  comparing for a restart; post and the HDR headroom form a separate `Look`. While refining, the
  next frame's present uses the new look. Once the target is reached, `presentAgain` re-runs only
  the present pass on the kept accumulation and denoised image (`Presented` remembers them).
  Checked in the app: dragging Exposure at 523 samples kept counting to 614; changing post at
  1024 · done changed the picture and stayed at 1024.
- **Default = the old picture**: ACES, exposure +0.14 EV (= ×1.1), everything else neutral. The
  Shaded reference image is unchanged (not re-approved). Older files and presets open with it.
- **Order:** average + denoised blend → chromatic aberration (reads the blend at three points)
  → exposure → vignette (light, like a lens) → tone curve → grade → grain (screen values) → HDR.
- **Grain seeded by pixel position only**: offscreen renders repeat exactly (tested); the pattern
  doesn't flicker in the window.
- **Grade as lift / gamma / gain** (owner agreed), not a point-curve editor (parked in ideas).
- **HDR stretch keeps everything below linear 0.5 identical** to the ordinary picture, so the
  grade and midtones look the same with HDR on or off; t⁴ growth, hue kept. Cap 4×: the owner's
  MacBook Pro offers up to 16× (7× at the brightness measured), and past ~4× highlights glare.
- **Colour tagging.** The window was untagged 8-bit sRGB; it is now tagged extended linear sRGB.
  Screenshots before and after matched to 0.0003 per channel: no visible change.
- **No function constant.** Present pass at 2304×1800: 0.21 ms default, 0.24 ms with everything
  on plus HDR (a sample is ~44 ms). Still 126 pipelines.
- Chromatic aberration slider 0–0.5 % (box to 5 %): 1 % already fringes corners ~15 pixels.

## Tests

- `PostTests`: re-presenting leaves the samples alone; exposure brightens/darkens; every tone
  curve gives a plausible, distinct picture; grain repeats (also through `renderOffscreen`);
  vignette darkens corners only; chromatic aberration moves red/blue, not green; grade directions
  and per-channel isolation; HDR stretches only highlights, ≤ headroom; debug views ignore post.
- Post in `SceneModelTests.edited`, old-file defaults and clamping in `SceneFileTests`, post undo in
  `UndoTests`, `PresentUniforms` layout (112 bytes) in `SharedTypesTests`.

## Gotchas

- Screenshots can't show HDR brightness: the owner checks HDR by eye.
- A Swift Testing `#expect` inside a per-pixel loop that fails records thousands of issues, and
  symbolicating each takes ~0.1 s: the run looked hung for minutes. Count mismatches, expect once.
- The tone-map picker can't be driven by background computer use (pop-up menus are refused);
  tone curves are covered by `PostTests`.
- Grain is one screen pixel: a high-resolution final render (step 10) will have finer grain
  (grain size parked in ideas).

## Try in the app

- Let a picture finish, then drag Exposure, switch Tone map, add Vignette 1 and Grain 2 %:
  the sample count stays where it was.
- Reference shader's look: Chromatic aberration 0.15 %, Vignette 1, Grain 2 %, Grade Red gain 1.03 and Blue gain 0.95 (its warm grade).
- Render → HDR highlights off and on: sunlit edges and the sun's glints should glow past white
  when on (on the built-in screen).
