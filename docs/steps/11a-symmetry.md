# Step 11a — Symmetry picker

## What was built

- **Symmetry menu** at the top of Fold Planes. Tetrahedral, Octahedral or Icosahedral, each with four
  centre places: Vertex, Edge, Face, Truncated (labelled with the polyhedron, e.g. "Face: Octahedron").
  Picking fills in the planes and fold passes and turns the centre to that corner, keeping its length.
  Scale, iterations, shape size and both transforms are kept. One undo step ("Set … Symmetry").
- The menu's label names the symmetry by matching the planes (`Symmetry.matching`), or says **Custom**.
  Nothing new is saved for it. The default scene's six planes read "Octahedral".
- **Fold passes** (1–5, default 1): each iteration runs through the planes up to this many times and
  stops early once a pass mirrors nothing. Saved in the scene (`foldPasses`); older files open with 1.
- **Presets** (from Jos Leys's gallery): Sierpinski Octahedron, Fractal Dodecahedron (scale 2.75),
  Sierpinski Icosahedron (scale 3), Fractal Football (truncated icosahedron, scale 2.6). Built-in presets: 12.
- **Final render housekeeping:** while one runs the window's close button and File → Close are disabled
  (SwiftUI `windowDismissBehavior`), and Quit asks: Keep Rendering (Return), Save What's Done and Quit
  (Stop & Save, quit once written; stays open if the save fails), Quit Without Saving.

Maths and numbers: `docs/math.md`, "Symmetry".

## Key decisions

- **Icosahedral needs repeated folds (measured).** Renders of a Sierpinski icosahedron with 1, 2, 3 and 5
  passes: 1 pass shows two small fragments, 3 a lopsided half, only 5 the whole shape. CPU check: one pass
  leaves 93% of directions outside the wedge, 5 passes none. No list of ≤ 7 planes does it in one pass.
- **Third function constant, `foldsRepeat` (measured).** Timings, ms per sample, 1600×1000, 64 samples, best of 5:

  | Shader | Default scene | Sierpinski tetrahedron | Icosahedron, 5 passes |
  |---|---|---|---|
  | Before (step 10) | 15.3 | 3.1 | — |
  | Pass loop for every shape | 18.0 | 3.9 | 10.6 |
  | First pass outside the loop | 17.3 | 3.7 | 10.5 |
  | First pass untouched, loop after | 16.3 | 3.5 | 10.5 |
  | **Function constant (kept)** | **15.4** | **3.2** | **10.6** |

  Even an unused repeat loop cost 6–19%, so whether folds repeat is baked in. With it off the shader is
  exactly step 10's (both reference images unchanged). The pass *count* stays a uniform.
- **Repeat pipelines only on first use:** launch still builds the 126 single-pass pipelines; the first
  shape with fold passes above 1 builds its pipeline on the spot, then the other 20 iteration counts for
  that plane count in the background. At most 252 in all.
- **Stopping early** made 5 icosahedral passes about 20% faster than always running 5 (4.3 vs 5.5 ms at
  800×600), and can't change the shape: a pass that mirrors nothing leaves p bit-for-bit as it was.
- **Octahedral uses the six default planes, not the three Wythoff mirrors × 3 passes**: one pass of 6 folds
  is cheaper than 9, and the default scene is then recognised as octahedral. Tetrahedral likewise: the
  Sierpinski tetrahedron's three planes, then the three sort planes.
- **Picking keeps the centre's length** (√3 if it was ~0 or beyond 2), so the shape stays about the size it
  was. It keeps scale, so picking on a high-scale shape can give sparse dust: raise or lower Scale after.
- **Close is disabled, not a prompt:** a "really close?" prompt would mean taking SwiftUI's window delegate.

## Gotchas found while testing (keep these)

- **Timing tests run in parallel by default.** Run one test (`-only-testing:…/name()`, with the
  parentheses, for Swift Testing) or the numbers include other tests' GPU work. Without the parentheses
  nothing runs and an old result file is easy to mistake for a new one.
- **The Symmetry menu can't be opened by background computer use** (pop-up menus are refused). Checking it
  needed full-screen control for one step.
- **A final render keeps running while the quit question is up.** A short render can finish (and save)
  before you answer.

## Try in the app

- Presets → Fractal Dodecahedron: Fold Planes says Symmetry: Icosahedral, Fold passes 5.
- Lower Fold passes to 1: most of the shape vanishes. ⌘Z.
- Symmetry → Octahedral → Face: Octahedron, then set Scale to 2: the Sierpinski octahedron. ⌘Z undoes the pick in one step.
- Symmetry → Icosahedral → Truncated, Scale 1.5: a solid football. Then drag a plane's Azimuth: the label says Custom.
- Start a final render (⌘R), then ⌘Q: the question appears. Try Save What's Done and Quit.
