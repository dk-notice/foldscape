# Step 27c — Documentation overhaul

The docs had fallen behind: the README still described step 0, and everything else was organised by
date (one note per step), so learning how one feature works meant reading several notes. 27c rewrites
the docs for a stranger reading on GitHub, organised by feature. Parts (`docs/plan.md`): 27c-1 README
and pictures, 27c-2 controls and overview, 27c-3 feature pages, 27c-4 testing page and rules.

## 27c-1 README and pictures (done)

- **`README.md`** rewritten: what Foldscape is, what it can do, a picture of every built-in preset,
  build and run (including choosing another signing team), a tour of the window with a screenshot,
  mouse controls, the inspector's tabs, every menu command and key, mixer and timeline, files, a docs
  index, credits and licence.
- **`FoldscapeTests/DocsPictures.swift`** (opt-in, like the other sheets) renders the default scene and
  every built-in preset at 960 × 600, 512 samples, raw like a final render.
  **`scripts/docs-pictures.sh`** runs it and copies the pictures into `docs/images/` as JPEG (quality
  88: about 70–250 KB each, 1.9 MB for all 14, against about ten times that as PNG).
- **`docs/images/window.jpg`**: the window in its restored size, taken with `screencapture -l` on the
  app's window (Screen Recording permission, no computer use needed), cropped above the mixer strip.

## Decisions

- Pictures are made by the app, not by hand, so they can be remade when a preset or the default look
  changes: run `scripts/docs-pictures.sh`, look at them, commit them with that change.
- JPEG, not PNG: git keeps every version of every picture, and these are for reading, not comparing.
  The reference images used by tests stay PNG.
- The README lists facts read from the code (menus from `FoldscapeApp.swift`, `FileMenu.swift`,
  `PresetsMenu.swift`; mouse controls from `ViewportView.swift`; formats from `FinalRenderSettings` and
  `VideoRenderSettings`; symmetry and base shape names from the model), not from step notes.

## Checked

- All tests pass (375, plus the 6 opt-in sheets skipped). `DocsPictures` passes and writes 14 pictures;
  three were looked at (default, Megastructure, Lichen).
- The screenshot showed one fault, parked in `docs/ideas.md` (Bugs): in a window about 1000 points
  wide the timeline row is clipped.
