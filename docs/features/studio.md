# Visual hunting studio

## What it does

Tools for discovering fractals, palettes and lighting by eye without editing fold-plane equations,
combining a resizable 3-tab **Studio Drawer** (`⌥⌘B`) beside the live canvas with a collapsible
bottom **Pins** filmstrip (`⌘B` / `⌥⌘P`):

- **Presets:** rendered thumbnails grouped into **Museum Specimens** (the six morph-ready centered
  specimens), **Macros & Environments**, and **Your Presets** (with right-click **Rename…** and
  **Delete**).
- **Forms:** all twelve Platonic symmetries rendered with your current colors, light and camera.
- **Vary** (`⌥⌘V`): a live, docked 3×3 Variations grid showing eight camera-safe mutations around
  the current scene (Shape, Surface or Light at Gentle, Medium or Wild strength) without blocking
  the canvas with a modal sheet, paired with one-click **Mutate** controls at the top of the Shape,
  Surface and Light inspector tabs.
- **Pins strip** (`⌘B` to pin, `⌥⌘P` to show/hide): a collapsible bottom filmstrip of session
  bookmarks that opens automatically when you pin a snapshot, making it immediately visible and
  one click to jump back, pair two into Mixer A/B, append to the Timeline, or save as a user preset.
- **Shortcuts & Gestures popover** (`⌘/`): a quick reference from the toolbar's `?` button or Help menu.

## How to use it

Every toolbar button, menu command and shortcut is listed in [controls.md](../controls.md).

- **Studio Drawer (`⌥⌘B`):** toggle from the toolbar or **Studio → Show / Hide Studio Drawer**.
  Drag its trailing divider (`220–480 pt`, default `256 pt`, remembered across launches) to resize,
  or double-click the divider to reset width. Switching to **Vary** automatically widens the drawer
  to `336 pt` (unless you already dragged wider; capped at `340 pt` on compact windows under
  `1050 pt`) so the 3×3 grid sits comfortably beside the live canvas.
  - **Presets tab:** click any card to load that preset (one undo step), or click its **B** badge
    (or right-click → **Put in Mixer B**) to load it into Mixer B instead. Click **+** to save the
    current picture as a user preset. Right-click any tile under **Your Presets** to **Rename…**
    (refuses name collisions with an alert) or **Delete** (confirms, then moves the preset to the
    Trash).
  - **Forms tab:** renders all twelve Platonic symmetry × center-place shapes (Icosahedral,
    Octahedral, Tetrahedral) using your current colors, lighting and camera. Click any tile to apply
    that symmetry as one undo step without disturbing your colors, light or view.
  - **Vary tab (`⌥⌘V`):** click **Vary** in the Studio Drawer, press `⌥⌘V`, choose **Studio →
    Variations Grid**, or click the 3×3 icon at the top of the Shape, Surface or Light inspector
    tab. Your current scene sits in the center surrounded by eight variations.
    - Pick **Shape**, **Surface** or **Light** and **Gentle**, **Medium** or **Wild**, or click
      **Roll Again** for eight fresh neighbors (and **Undo** to step back).
    - Click any surrounding tile to adopt it as one undo step and re-center the grid around it so
      you can steer visually. Use each tile's **Pin** or **B** button (or right-click menu) to
      bookmark a variation or send it to Mixer B without leaving the grid.
  - **Pins strip (`⌘B` to pin, `⌥⌘P` to toggle):** press `⌘B` or click the floating **Pin** pill at
    the bottom right of the picture to bookmark the current on-screen picture (mix included); the
    bottom **Pins** strip opens automatically so the new thumbnail appears right away. Once pins
    exist, a count/chevron button beside **Pin** (or the strip's `×` / `⌥⌘P`) hides or shows the
    strip without losing your pins, and removing the last pin hides the strip automatically.
    - Click a pinned card to jump back to it (scene and camera, one undo step, keeping the open
      file's path).
    - Use **Mix Last 2**, **To Timeline** (appends every pin sequentially as Timeline keys in one
      undo step), **Clear**, per-card **→ B** / **+Key** / **Save Preset** / **×**, or right-click
      (**Mix A/B With**, **Add as Timeline Key**, **Save as Preset…**, **Remove**).
- **Scoped Mutate:** at the top of the Shape, Surface and Light inspector tabs, choose **Gentle**,
  **Medium** or **Wild** and click **Mutate Shape**, **Mutate Surface** or **Mutate Light**. Each
  click changes only that tab's part of the scene as one undo step, leaving other tabs untouched
  (and keeping framing unless a fallback had to back the camera out or re-frame a shifted shape).
- **Shortcuts & Gestures (`⌘/`):** click `?` in the toolbar or choose **Help → Shortcuts & Gestures**
  to view all viewport gestures, slider tips and menu shortcuts.

## How it works

**Background thumbnail renderer (`ThumbnailRenderer`).** Created inside `MetalViewport` so it shares the window's `Renderer` and its compiled pipelines (keeping the rule that only `MetalViewport` owns renderer objects). Every Studio view (`Presets`, `Forms`, `Vary`, and the bottom `Pins` strip) shares one Retina thumbnail size (`224 × 168`) with progressive **4 → 16 raw samples**, passing `FrameUniforms.detailHeight = 1440` so ray-march stopping, surface normals, bounce/shadow lift-off, glitter smoothing, and water-ripple filtering match a live Retina viewport (normal viewport, offscreen, and final renders leave `detailHeight = 0` and execute the original `pixelAngle` expression unchanged). Requests run one at a time in 4-sample GPU chunks with a draft-first priority queue so every visible tile paints its 4-sample draft immediately (~0.34 s for all 14 built-in presets on M4 Max) before quiet background refinement to 16 samples. Uncached pipelines compile off the main thread first (`Renderer.ensurePipeline`), chunks yield automatically while the viewport is orbiting/previewing, playing the timeline or running a final or video render, tasks cancel immediately when a view scrolls off-screen or closes, scratch textures stay bounded to a single reused pair (~753 KB at `224 × 168`), and all views share one 160-entry `CGImage` LRU cache (refined tiles evict their superseded 4-sample drafts).

**Deterministic scoped mutations (`Mutation`).** Pure-Swift model logic (`nonisolated`, seeded SplitMix64 generator, no Metal or SwiftUI), paired with GPU camera-safety and shaded-brightness probing in `Renderer+CameraProbes.swift`:
- **Shape:** nudges scale, fold-plane offsets (and plane angles on Medium/Wild), center (re-folded into the wedge when the starting center sat inside it, so shapes stay solid), pre/post-transform rotations, base-shape size, and active box/sphere fold radii. Never changes colors or light. Before presenting Shape variations or applying **Mutate Shape**, `Renderer+CameraProbes` probes each candidate with a 16 × 12 `.focusProbe` grid at Retina marcher detail (`ThumbnailRenderer.detailHeight = 1440`, plus 12 thin-lens disc points—4 cardinal, 4 diagonal rim, and 4 mid-disc—when depth of field is on) and a fast 16 × 12 4-sample presented shaded probe (`probeShadedBrightness`). Candidates are rejected when they engulf the camera (`MarchEnd::startedInside`, solid red), thin out into nothing at Retina detail, drift out of view (`hits < min(12, max(4, baseHits / 2))`), or drop an unlit wall in front of the lens (black). `safeShapeMutation` / `safeShapeVariations` try up to 10 deterministic seeds at the chosen strength, then (on Medium/Wild) up to 6 Gentle seeds so camera framing stays untouched whenever a usable candidate exists; only if all attempts fail does it fall back to `Renderer.getOut(scene:)` (when trapped inside) or `Renderer.frameShape` (when shifted out of frame) and verify the fallback with the same probe—or return `nil` on **Mutate Shape** and never emit an unprobed `startedInside` tile in `safeShapeVariations`.
- **Surface:** rotates palette hues coherently in Oklab (`Oklab.swift`) with subtle chroma and lightness variation, nudges gradient offset/repeat, fold detail/blend, roughness, active metal/coat, and active emission levels (and may switch structural gradient sources on Wild). Probed through `probeShadedBrightness` (`safeMutation` / `safeVariations`) so dark-sky presets never collapse into a pitch-black frame.
- **Light:** nudges sun azimuth, elevation (staying at or above `5°` when a dark sky has no extra lights, unless already lower), size, brightness, sky brightness, coherent sun/sky color tint in Oklab, and any existing extra lights. Probed through `probeShadedBrightness` (`safeMutation` / `safeVariations`, up to 8 primary + 4 Gentle retries) so swinging the sun behind a dark-sky specimen re-rolls to a lit angle instead of turning black.

**Ephemeral session snapshots (`Snapshot`).** Stored in `AppState.snapshots` for the current session only—not written into `.foldscape` files (`SceneDocument` stays unchanged)—so pinning never pollutes saved files or undo history. Loading a snapshot, pairing two snapshots into Mixer A/B (`sendSnapshotsToMixer`), appending one to the Timeline (`addSnapshotToTimeline`), or appending all pins sequentially (`addAllSnapshotsToTimeline`) each commit as one undo step.

**Resizable drawer without frame-rate observation writes.** While dragging the drawer's trailing divider, `StudioBrowser` keeps the live drag width in local `@State` and commits to `AppState.studioDrawerWidth` (persisted in `UserDefaults`) only when the drag ends, so resizing never invalidates unrelated window views per pixel.

## Files

- Model: `Foldscape/Model/Mutation.swift`, `Foldscape/Model/Snapshot.swift`, `Foldscape/Model/PresetLibrary.swift` (`museumSpecimenNames`, `renameUserPreset`, `deleteUserPreset`).
- Renderer & shaders: `Foldscape/Renderer/ThumbnailRenderer.swift`, `Renderer.swift` (`ensurePipeline(for:)`, `encodeSample(..., detailHeight:)`), `Renderer+CameraProbes.swift` (`isCameraInside(scene:)`, `probeShadedBrightness`, `safeMutation`, `safeVariations`, `safeShapeMutation`, `safeShapeVariations`), `Foldscape/Shaders/SharedTypes.h` (`FrameUniforms.detailHeight`), `Foldscape/Shaders/Render.metal`.
- Interface: `Foldscape/UI/SceneThumbnail.swift`, `StudioBrowser.swift`, `StudioVaryView.swift`, `PinsStrip.swift`, `PresetsMenu.swift`, `PresetFolderWatcher.swift`, `ShortcutsPopover.swift`, `AppState+Studio.swift`, `MetalViewport.swift`, `ContentView.swift`, `Inspector.swift`, `FoldscapeApp.swift`.

## How it was checked

- `ThumbnailRendererTests`: renders a `224 × 168` default thumbnail, hits the LRU cache on repeat, and drops entries on `clearCache()`; verifies `Obsidian Geode` warm ember glow and `Ivory Radiolarian` filigree at `16` samples closely match an untouched `896 × 672` high-resolution reference and beat coarse `detailHeight = 0` marching; verifies explicit yielding while the viewport is busy and resuming once idle; cancelled requests return nil without blocking subsequent renders; concurrent requests serialize and cancel cleanly mid-queue; queued `.draft` (4-sample) requests preempt earlier `.refined` (16-sample) requests; and refined renders evict superseded drafts from the LRU cache (while late drafts never crowd out cached refined tiles).
- `SharedTypesTests`: verifies `FrameUniforms.detailHeight` sits in the trailing 4-byte slot at offset 44 with stride unchanged at 48.
- Planted-fault check: setting `ThumbnailRenderer.detailHeight = 0` flipped `Obsidian Geode` cool blue-grey (`R−B = −3.84`) and failed `ThumbnailRendererTests.thumbnailMatchesHighResReferenceOnFineAndEmissivePresets` (one-off, Studio thumbnail fix).
- Sample-count comparison across all 14 built-in presets through `ThumbnailRenderer` at `224 × 168`, `detailHeight = 1440` (4 / 8 / 16 / 24 raw samples vs 256-sample reference, warm pipelines on M4 Max): end-to-end totals measured 336 ms (4s), 722 ms (8s), 1,243 ms (16s), and 1,673 ms (24s). At 4s the whole shelf fills ~5× faster, while 16s recovers `Obsidian Geode`'s warm ember hue and smooths recessed cavities on `Bioluminescent Cavern`, `Fossil Reliquary`, and `Travertine` (one-off, progressive thumbnail tuning).
- Verified live via `--control` + `scripts/control.sh capture-window` side-by-side against converged Retina viewports for `Obsidian Geode`, `Kintsugi Basalt`, `Tidal Monolith`, `Ivory Radiolarian`, and `Bioluminescent Cavern`, plus settled `Forms`, `Vary`, and `Pins` tabs, and retaken `1440 × 930` `docs/images/window.jpg` (one-off, Studio thumbnail fix).
- `MutationTests`: Shape, Surface and Light mutations stay strictly within their own part and keep every value clamped; gentle Shape mutations keep the scaling center inside its folded wedge; `Mutation.variations` returns 8 distinct deterministic scenes per seed; Mutate and Pick Variation are each one undo step. On the GPU: `safeShapeVariations` avoids a known `Bioluminescent Cavern` Wild collision and keeps every tile visible without moving the camera; chaining 25 consecutive Wild `safeShapeMutation` steps on `Bioluminescent Cavern` stays outside and visible, and chaining Wild `safeShapeMutation` steps on `Obsidian Geode`, `Ivory Radiolarian`, and `Kintsugi Basalt` stays outside, visible at Retina detail (`detailHeight = 1440`), and visibly lit via `probeShadedBrightness`; `safeMutation` and `safeVariations` on `.light` re-roll pitch-black dark-sky angles to visibly lit lighting (and wired `AppState.mutate(.light)` commits in one undo step); `safeShapeMutation` returns `nil` on a completely empty fractal rather than stranding **Mutate Shape**, while `safeShapeVariations` never emits an unprobed `startedInside` fallback tile; `safeShapeMutation` falls back to `getOut` when the camera starts already trapped inside a solid (and `applyVariation` moves the camera with it while recording one undo step for the fractal change); wired `mutate(.shape)` avoids a colliding seed in one undo step; `isCameraInside` catches both cardinal and diagonal thin-lens disc overlap when depth of field is on.
- `StudioTests`: Pin Snapshot captures the current mixed picture, auto-opens the bottom Pins strip, reloads in one undo step without clearing `fileURL`, and auto-hides the strip when cleared or emptied; sending two snapshots to Mixer A/B, appending one snapshot to the Timeline, and appending every pinned snapshot sequentially (`addAllSnapshotsToTimeline`) each take one undo step; `openVariations` and `closeVariations` drive the docked `Vary` tab and restore prior drawer state (including compact-window Inspector exclusion); Shuffle B nudges Mix from 0 % to 50 % and avoids repeating B; beginning a slider drag while playing auto-pauses playback and records one undo step.
- `WorkspaceModeTests`: drawer width defaults (`256 pt`), clamping (`220...480 pt`), persistence across launches, auto-widening to `336 pt` on `Vary`, preserving wider user widths, and compact-window `340 pt` cap.
- `PresetLibraryTests`: curated museum-specimen grouping coverage, user-preset rename (including slash cleanup, Finder-created names, and case-only rename), collision refusal keeping both presets untouched, Move to Trash deletion, live Finder add/delete sync via `PresetFolderWatcher`, and stale-tile refresh on externally deleted presets.
- `InspectorCheckboxTests`, `InspectorHelpTests`: the inspector's Mutate and Variations buttons go through `FileMenu.afterEditing` and every row keeps its tooltip.
- Verified live via `--control` + `scripts/control.sh capture-window` across all four Studio Drawer tabs (`Presets`, `Forms`, `Vary`, `Pins`), empty and populated Pins, GPU-probed Shape and Surface Variations, and window sizes `1440×930`, `1100×760`, and `900×650` (one-off, step 52b).
- Checked by hand (`v2.0`, 2026-12-16): thumbnail browsing while orbiting, 3×3 Variations, Pin Snapshot (`⌘B`), `Mix Last 2`, `+Key`, and `?` Shortcuts popover (`⌘/`) worked as described.
- Checked by hand (`v2.1`, 2026-12-18): Studio Drawer resize and double-click width reset, **Vary** (`⌥⌘V`) auto-widening beside the live canvas, bottom **Pins** strip auto-opening on `⌘B` and toggling via the count pill / `⌥⌘P`, right-click **Your Presets** Rename (including duplicate-name refusal) and Delete to Trash, and repeated Wild Shape Variations (`Roll Again`) and **Mutate Shape** on `Bioluminescent Cavern` with zero solid-red or stranded black frames and steady framing all worked as described.

## Not checked

- No automated UI test drives the Studio Drawer divider drag gesture itself (its clamping, persistence, and `Vary` auto-widening rules are covered in `WorkspaceModeTests`).

## Known limits

- Pinned snapshots live only for the current app session; save any favorite as a user preset (**Save as Preset…**) or add it to the Timeline to keep it across launches.
- Symmetry thumbnails reflect your current camera, scale, colors and lighting; if the camera is zoomed deep inside a crevice, symmetry tiles show that same close view.
- Studio thumbnails render progressively from 4 to 16 raw samples (no denoiser) so they stay fast and responsive; deeply emissive cavities or glossy surfaces can show slight micro-grain at thumbnail size (especially briefly during the 4-sample draft pass).

## Decisions

- **Background `ThumbnailRenderer` owned by `MetalViewport`, reusing one scratch texture pair** (step 51a, updated in Studio thumbnail fix). Sharing the window's `Renderer` reuses compiled Metal pipelines without breaking the architecture rule that only `MetalViewport` creates renderer objects; compiling uncached pipelines off the main thread (`ensurePipeline`) and yielding during viewport preview prevents orbiting hitches. Unifying all Studio thumbnail views (`Presets`, `Forms`, `Vary`, and the bottom `Pins` strip) on one `224 × 168` Retina size avoids scratch-texture reallocation (~753 KB VRAM) and shares LRU cache hits across views.
- **Decoupled Retina marcher detail (`FrameUniforms.detailHeight = 1440`), progressive `4 → 16` raw samples, live-only (no MetalFX denoiser or disk cache)** (Studio thumbnail fix, 2026-12-17; progressive refinement, owner 2026-12-18). At `112 × 84`, `pixelAngle` was ~15–20× coarser than Retina, stopping rays outside cavities and launching bounce rays ~0.10 units off the surface—turning `Obsidian Geode` cool grey even at 64 samples. Using `FrameUniforms.detailHeight = 1440` (at existing padding offset 44, leaving `detailHeight = 0` bit-identical for all normal renders) fixed the color/detail shift directly. Side-by-side comparison across all 14 presets at `4 / 8 / 16 / 24` raw samples showed that at drawer tile size, `4` samples paints the whole shelf in ~0.34 s (~5× faster than `24`s) while `16` samples recovers `Obsidian Geode`'s ember warmth and cavity smoothness; painting every visible tile at `4` samples first (via a draft-first priority queue) and quietly refining to `16` samples in the background delivers near-instant pop-in and accurate warmth with zero extra UI settings, while reusing the same ~753 KB scratch texture pair (no per-tile accumulation buffers, no disk cache, and no MetalFX overhead or water-reflection smearing).
- **Snapshots are ephemeral session state in `AppState`, not a saved document part** (step 51a). Bookmarks are working breadcrumbs during exploration; keeping them out of `SceneDocument` avoids bloating `.foldscape` files and keeps Undo focused on scene edits. Anything worth keeping permanently can be promoted to a user preset or a Timeline key in one click.
- **Resizable 3-tab Studio Drawer (`Presets | Forms | Vary`) paired with a collapsible bottom `PinsStrip`** (step 52b, refined 2026-12-18; owner, 2026-12-18). Keeping Presets, Forms, and the docked 3×3 Variations grid in the left drawer eliminates the modal `.sheet` that blocked the canvas and auto-widens to `336 pt` on `Vary`. Placing Pins in a collapsible bottom filmstrip that auto-opens on the first Pin (`⌘B`) and exposes a one-click show/hide count pill beside **Pin** (plus `⌥⌘P`) makes pinned snapshots immediately visible when created instead of hiding them inside an inactive drawer tab, while taking zero height until pinned.
- **In-app user-preset Rename refuses collisions and Delete confirms before Moving to Trash** (step 52b; owner, 2026-12-17). Refusing a colliding rename with an alert prevents silent overwrites of saved looks, and confirming before `FileManager.trashItem` gives double safety while keeping deleted presets recoverable from Finder's Trash.
- **Retina-detail `.focusProbe` + fast shaded brightness probe across Shape, Surface, and Light mutations** (bug fixes after `v2.0` and 2026-12-18). Calling `Renderer.getOut(scene:)` on every collision costs ~240,000 rays per tile and pulls the camera outside the entire shape; checking only `startedInside` at `16 × 12` with `detailHeight = 0` still let gossamer fractals inflate ~120× during the probe and render pitch black at Retina resolution, let dark unlit walls or backlit Light/Surface rolls pass without light, missed diagonal DoF lens-disc overlap, and could emit an unprobed raw tile when a `safeShapeVariations` slot exhausted retries. Probing `.focusProbe` at `detailHeight = 1440`, sampling 12 points on the DoF lens disc when `aperture > 0`, adding a 16 × 12 4-sample presented shaded probe (`probeShadedBrightness`) across all three mutation scopes (`safeMutation` / `safeVariations`), and eliminating the unprobed `startedInside` fallback keeps Mutate and Vary reliably outside and visibly lit.
