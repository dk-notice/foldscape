# Build plan

What gets built, in order. Each step ends with something visible on screen (or a measured result),
committed. Finished steps are listed in [finished.md](finished.md). How each feature works now, how it was
checked and why it is built that way (its "Decisions") is on its page in `docs/features/`; the
detail of a step is in its commits (`git log --grep "Step 22d"`). Until 2026-12-02 each step also
had a note in `docs/steps/`; the last commit that has them is tagged `step-notes-archive`.

**Status:** Part 1 (steps 0–14) is `v1.0`; Batch 1 is `v1.1`, Batch 2 is `v1.2`, Batch 3 (Materials) is `v1.3`, Batch 4 (timeline lanes) is `v1.4`, Steps 47a and 48–51 were tagged `v2.0`, and Step 52 (52a–52c Darkroom UI overhaul) plus Studio polish shipped as notarized GitHub Release **`v2.1`** (`8dfa4b3`). In the **`v2.2`** creative arc, Steps 53 (**Smooth folding**), 54 (**Geode cutout**), and 55 (**4D KIFS slices**) are complete; batch-end checks and notarized `v2.2` release come next.

# Part 2 — improving a working app

How it works (revised with the owner, 2026-12-15):
- **Steps & cadence:** work one focused step per branch and per fresh session, stopping to confirm
  the plan before changing code. Completed batches 1–4 are summarized in the `Finished steps` table
  of `docs/finished.md` and documented in `docs/features/` (their old outline prose was trimmed on 2026-12-15).
- **Cleanup & review:** run `scripts/test.sh`, `scripts/check-tests.py`, and `scripts/check-docs.py`,
  plus a fresh-eyes code review on the branch diff before merging. Keep Metal validation at batch
  ends; drop the heavy 7-agent code-only doc-polish ceremony (owner, 2026-12-15).
- **Versions:** tag `main` at the end of each major milestone (`v1.5`, …). `v2.0` is when the
  creative arc below (Steps 48–51) is complete and checked, replacing the old Batch 8 deep-zoom
  gate (owner, 2026-12-15).

## Visual target (owner, 2026-12-15)

Matte mineral, coral, bone, and carved-stone KIFS macro photography plus smooth, hypnotic
shape-morph loops (inspired by Tamas Melykuti's Kaleo gallery at
https://blood2oo1.github.io/fractals/gallery/index.html):
- Two main framings: museum specimens floating on pure black or soft cyclorama vignettes, and
  wall-to-wall macro close-ups with deep shadow in crevices.
- Color that follows structure (symmetry veins, cavity-to-tip gradients, restrained mineral tones)
  plus glowing emissive pockets inside dark cavities.
- Visual discovery by eye—no fractal math required to find interesting shapes and build morph loops.

---

## Upcoming steps (owner, 2026-12-18)

All three planned `v2.2` creative-arc steps (53 Smooth folding, 54 Geode cutout, 55 4D KIFS slices) are implemented. Next: live hand check of Step 55, `v2.2` batch-end checks (fresh-eyes review, Metal validation, mechanical scripts), and notarized `v2.2` GitHub Release.

---

## Optional / lower-priority backlog (only if missed later)
- **Fly camera (WASD):** only if deep interior presets like `Bioluminescent Cavern` feel cramped with orbit, Shift-pan, scroll-toward-pointer, and `Get Out`.
- **2D XY exploration pad:** drag two linked parameters simultaneously (lower priority now that the docked 3×3 **Vary** grid paints fast progressively).
- **Double-float deep zoom (~10⁻¹²):** only if the ~10⁻⁵ float zoom wall gets in the way of making pictures (research stays in `docs/research/deep-zoom-precision.md`).
- **Low-urgency housekeeping (`docs/tweaks.md`):** Swift Testing hygiene (`#require`, `== false`, `.model`/`.gpu` `@Tag`s), framing/probe/Mixer tooltip UX nits, and safe `DebugViewAlbedo`/`DebugViewMotion`/`strongestPlane` shader cleanups.

## Dropped from the plan (owner, 2026-12-15)
- **Mandelbulb** (second formula family — narrow visual fit for the target aesthetic).
- **True Mandelbox mode (`+ p₀` per iteration and negative scale, optional 47b)** — evaluated side-by-side on a render sheet in Step 49 and skipped; leans cubic/mechanical with floating edge dust and adds a second formula mode, whereas per-plane offsets already unlock rich organic craters, hollow cages, and webs inside KIFS.
- **Batch 8 ("Zoom forever" / unpublished 3D perturbation to 10⁻⁵⁰)** — research-grade complexity
  that doesn't work with sphere folds or organic shapes and isn't needed for macro stills/clips.
- **Batch 9 (KIFS buildings / architectural-only shape editor)** — shifted away from architectural-only
  focus.
