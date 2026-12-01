# Step 17a — Picture gallery test

No app change. Before it, only one old scene was checked as a picture (`ReferenceImageTests`), so a
shader or default change could alter a preset, an old file or a blend with every test passing.

## What was built

`GalleryTests` renders 19 scenes at 160×100, 64 samples (about 1.3 s in all) and compares each with
its own approved PNG, `FoldscapeTests/ReferenceImages/gallery-<name>.png`, same tolerance as
`ReferenceImageTests`:
- **Every built-in preset**, read from the app, so a new preset fails once (no picture) and a removed
  one leaves an orphan picture the test names.
- **Stored scene files** in `FoldscapeTests/Gallery/`, fixed so a new default can't change them except
  where they leave something out on purpose:
  - Old step 4 file: camera and fractal only; lighting, material, lens and post come from `forOlderFiles`.
  - Old v1.0 default: the default scene as v1.0 saved it (defaults were unchanged up to 17a).
  - Fly-around clip at 3 s, between keys (timeline blend). A frozen copy of `docs/clips/`. Its keys
    hold only cameras, so **its shape is today's `Fractal()`**.
  - Mix halfway: Megastructure (camera moved in to 13) halfway to Fractal Dodecahedron (shape morph).
  - Gradient coloring (Dodecahedron, Geode) and Wide aperture (Coral, 0.06): no preset uses either.

Each run writes `gallery-contact-sheet.png` (all 19, 2×) to the output folder; a failure adds
`gallery-changes.png` (old / new / difference ×8 per changed picture). `scripts/approve-references.sh`
approves every picture the last run saved as changed (gallery and `kifs-*`), skipping any older than
that run (`scripts/test.sh` touches `build/test-started`). `Canvas` (labelled sheets) moved out of
`SampleSheets` into `FoldscapeTests/Canvas.swift` so both use it.

## Key decisions

- Two scenes added beyond the plan (owner agreed): no preset uses Gradient coloring or depth of field.
- Mix: Megastructure is ~10× the other presets' size, so a halfway blend from its far camera was a tiny
  blob and from the Dodecahedron's camera filled the frame; the stored file moves the camera in.
- Checked that it catches a real change: a +0.05 gradient offset in the shader failed only
  "Gradient coloring" (mean 0.74, 0.7 % of pixels), which `ReferenceImageTests` passed.
- The owner saw and approved all 19 pictures (2026-11-30).

## For step 17b

A file without a `fractal` section (or with fields missing from it) takes today's `Fractal()`. The
fly-around clip is one, so a new default shape changes its gallery picture. The owner decided
(2026-11-30) that older files needn't keep their look: re-approve such pictures after showing the
owner. The gallery still matters for them, since it catches changes nobody intended.
