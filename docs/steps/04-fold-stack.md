# Step 4 — Editable fold stack

## What was built

- **4a, the fold stack.** One iteration is: pre-transform → fold through each plane in turn →
  post-transform → scale about the centre; the final shape is a box of half-size `shapeSize`.
  - `Fractal` = iterations, `planes` (2–7 `FoldPlane`s, each a unit normal), `preTransform` and
    `postTransform` (`FractalTransform`: rotation x/y/z in degrees, applied z then y then x, plus a
    shift), scale, centre, shapeSize.
  - The default is the reference's six folds and twist, so the default shape is unchanged.
    Both reference images pass without re-approving.
  - Plane count is a second function constant. With iterations, that's 21 × 6 = 126 pipelines.
    They're built in the background at launch, starting with the current plane count. Cold, that
    takes about 8 s of CPU; later launches take 0.3 s, because macOS caches compiled shaders even
    across rebuilds.
  - Rotations reach the GPU as 3×3 matrices (`FractalTransformUniforms`), built in Double on the CPU.
- **4b, the inspector.** New sections: Fold Planes (per plane: read-only normal, Azimuth, Elevation and
  a remove button, plus Add Plane), Pre-transform and Post-transform (rotation x/y/z, shift x/y/z).
  Shape size is under Fractal. The sections fold shut, each has a Reset, and everything is undoable.
- **4c, files and presets.**
  - File → Open… / Save / Save As… use the standard dialogs, and the window title shows the file name.
  - Presets menu: 8 built-in presets, the user's own, Save as Preset… and Show Presets Folder.

## Value ranges

| Value | Slider | Box |
|---|---|---|
| Plane azimuth / elevation | −180…180 / −90…90° | same |
| Pre/post rotation x, y, z | −45…45° | −180…180° |
| Pre/post shift x, y, z | −1…1 | −2…2 |
| Shape size | 0.1…2 | same |
| Plane count | 2–7 (Add / remove) | |

The angles follow the camera's convention: azimuth 0 faces +z, 90° faces +x, elevation 90° faces +y.

## Files

```json
{ "format": "foldscape-scene", "version": 1,
  "scene": { "camera": { … }, "fractal": { … } } }
```

- `Model/SceneFile.swift`. Pretty-printed JSON with sorted keys; plain `.json` files.
- The version only goes up for a change old code can't read. A field missing from a file keeps its
  default (each model struct has an `init(from:)` using `decodeIfPresent`), so new settings in later
  steps need no version bump. A file with a higher version is refused with a message.
- **Everything loaded is clamped** (`SceneModel.clamped()` and the clamped() on each part):
  - pitch ±89°, distance and field of view to their ranges, yaw wrapped
  - iterations 0–20, scale 1.1–3, centre ±2, shape size 0.1–2
  - shifts ±2, rotations ±180°
  - planes cut to 7 or topped up to 2 from the defaults, each normalized (a zero vector becomes +x)
- **Presets** (`Model/PresetLibrary.swift`):
  - Built-in presets are `Foldscape/Presets/*.preset.json`, copied into the app's resources. The suffix
    keeps them apart from other JSON there.
  - The user's presets are `~/Library/Application Support/Foldscape/Presets/*.json`. macOS doesn't
    guard that folder, so there are no prompts.
  - Both are ordinary scene files. The menu rereads them when the app becomes active.

## Key decisions

- **Plane count is a function constant, not a 7-slot loop with unused planes zeroed.** Zeroed planes
  would make 2–3 plane shapes almost twice as slow to draw. The background build copes with 126.
- **Bounding radius** (`DistanceEstimate.h`): `max(1.8·size, 1.03·(|c| + T·s/(s−1)))`, where T is the
  total length of the two shifts. Folds and rotations keep |p|; outside that radius every iteration
  pushes a point further out. At the defaults it's exactly 1.8. `BoundingBallTests` checks 40 random
  settings on the GPU (a test-only kernel, `FoldscapeTests/BoundingBallCheck.metal`). It fails if the
  shift term is dropped.
- **Planes are stored as vectors and edited as angles.** The default planes stay exact (`abs(p)` is
  bit-for-bit the fold through (1, 0, 0)). Angles don't snap rounding crumbs to zero, because at
  elevation ±90° those crumbs keep the azimuth.
- **Add Plane faces (−1, 1, 1).** After the default folds every point has x ≥ y ≥ z ≥ 0, so a plane
  facing (1, 1, 1) would never fold anything.
- **Opening a file or choosing a preset is one undo step** for the shape and the current file. Undo
  brings back the old shape, and Save then doesn't write it over the file just opened. The camera
  jumps and isn't undone (step 3 rule). A preset sets no file, so Save asks where to save.
- **Single window, standard panels**, not a document-based app. Simpler, and the owner asked for the
  standard dialogs. No "unsaved changes" prompt; undo covers an accidental Open.

## Gotchas found while testing (keep these)

- **Two `ForEach(0..<3, id: \.self)` in one Section** made SwiftUI show the first one's rows twice.
  IDs must be unique across a section (the shift rows use 3..<6).
- **`CommandGroup(replacing: .saveItem)` also removes Close (⌘W).** Use `before: .saveItem`.
- **Menu commands don't end typing in a number box.** `FileMenu.afterEditing` resigns focus, then
  runs the command a run-loop turn later, after the box has committed.
- **`xcodebuild test` waits while the app from the same build is open.** One run sat about 30 minutes
  until the owner's copy quit. Check with `pgrep -fl MacOS/Foldscape` before testing.
- **Claude's tools can't pick a file in Open/Save panels in the background.** The panel is another
  process. Typing a plain name and clicking Save (after expanding the panel) works; choosing a file to
  open needs full-screen control.
- New model extensions need `nonisolated extension` (main-actor default isolation), or Codable
  conformance errors appear.

## Try in the app

- Presets → Sierpinski Tetrahedron, then Cathedral, then ⌘Z: the shape goes back each time.
- Fold Planes → drag Plane 1's Azimuth slowly: the shape morphs continuously.
- Add Plane on the default shape, then try its two sliders. Remove a plane and ⌘Z.
- Post-transform → Shift y to 0.3: a completely different shape, never clipped.
- Open the Pre-transform section and try small rotations.
- Save As…, change things, then Open… the file: everything comes back, and the title shows the name.
- Presets → Save as Preset…, then find it in the menu and under Show Presets Folder.
