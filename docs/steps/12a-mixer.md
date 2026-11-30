# Step 12a — Mixer (A↔B crossfader)

## What was built

- **Mixer section** at the top of the inspector (`UI/Inspector+Mixer.swift`):
  - **B**: a menu: Current Scene, any built-in or user preset, or Empty.
  - **Mix** 0–100 %: how far the picture has moved from A (the current scene) towards B.
  - **Keep Mix**: the picture becomes the current scene, Mix back to 0, B kept.
  - **Swap A and B**: B becomes the editable scene, Mix becomes 100 − Mix; the picture stays.
  - While mixing, a note says the settings below are A's: the inspector always edits A.
- **Sun colour and sky colour swatches** in the Light section (rode along, from `ideas.md`).

## Key decisions

- **Blending on the CPU** (`Model/Blend.swift`, `Mixer.applied`): `AppState.shownScene` is A blended
  towards B, an ordinary `SceneModel`. Renderer, shaders and pipelines are unchanged. The window, final
  renders and double-click focus use it. Mix 0 (or no B) returns A untouched: the reference images can't move.
- **B holds the shape and look**: fractal (with base shape), material, lighting. Camera, lens, post stay A's.
- **Rules** (full list in `docs/plan.md`, step 12): angles the short way, normals averaged and rescaled,
  shorter plane list repeats its last plane, iterations rounded, fold passes the larger, Fold twice on if
  either (other side's shift 0), different shape kinds switch at 50 % (12b morphs them).
- **Files**: `mixer` beside `scene` in the JSON, only when in use; no version bump. Older files and presets
  open as before; a damaged mixer is dropped. Presets and rendered images are single scenes: opening one
  replaces A and keeps B. Save as Preset saves the picture on screen.
- **Undo** covers the mixer: one Mix drag, B choice, Keep Mix or Swap = one step.
- Checked on the GPU (`MixerTests`): repeating the last plane, and Fold twice with no shift on a symmetry,
  draw the same picture.

## Known limits

- Swap at exactly 50 % with different shape kinds flips the shape (the halfway rule picks B whichever
  end is B). Only reachable by typing 50; gone once 12b morphs shapes.
- Swap names the new B "Previous A" (end A has no name of its own).
- A blend that turns on megastructure options uses the slower extended shader (default scene towards
  Megastructure: ~90–110 ms per sample in the window), and the first one per run builds its pipeline.
- The B menu is a pop-up: background computer use can't open it (as with Shape and Symmetry).

## Try in the app

- Presets → Coral, then Mixer → B → Megastructure, and drag Mix slowly from 0 to 100.
- Megastructure is much bigger than the default scene's close camera: from the default view the camera
  ends up inside it (dark red). Presets → Megastructure as A gives a camera that sees the whole blend.
- At an in-between shape you like: Keep Mix, then edit it like any scene. Undo brings the mix back.
- Light → Sun colour / Sky: two swatches for horizon and zenith.
