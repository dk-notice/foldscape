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
  the current scene (Shape, Surface, Colors, Finish or Light at Gentle, Medium or Wild strength) without blocking
  the canvas with a modal sheet, paired with one-click **Mutate** controls at the top of the Fractal,
  Transform, Color, Surface and Light inspector tabs.
- **Pins strip** (`⌘B` to pin, `⌥⌘P` to show/hide): a collapsible bottom filmstrip of session
  bookmarks that opens automatically when you pin a snapshot, making it immediately visible and
  one click to jump back, pair two into Mixer A/B, append to the Timeline, or save as a user preset.
- **Shortcuts & Gestures popover** (`⌘/`): a quick reference from the toolbar's `?` button or Help menu.

## How to use it

Every toolbar button, menu command and shortcut is listed in [controls.md](../controls.md).

- **Studio Drawer (`⌥⌘B`):** toggle from the toolbar or **View → Show / Hide Studio Drawer**.
  Drag its trailing divider (`220–480 pt`, default `256 pt`, remembered across launches) to resize,
  or double-click the divider to reset width. Switching to **Vary** automatically widens the drawer
  to `336 pt` (unless you already dragged wider; capped at `340 pt` on compact windows under
  `1050 pt`) so the 3×3 grid sits comfortably beside the live canvas.
  - **Presets tab:** click any card to load that preset (one undo step); the active preset matching
    your current scene (ignoring camera, so orbiting keeps it highlighted) shows a `2 pt` accent
    border. Hover any card to reveal its **B** badge (or right-click → **Put in Mixer B**) to load
    it into Mixer B instead. Click **+** to save the current picture as a user preset. Right-click
    any tile under **Your Presets** to **Rename…** (refuses name collisions with an alert) or
    **Delete** (confirms, then moves the preset to the Trash).
  - **Forms tab:** renders all twelve Platonic symmetry × center-place shapes (Icosahedral,
    Octahedral, Tetrahedral) using your current colors, lighting and camera. Click any tile to apply
    that symmetry as one undo step without disturbing your colors, light or view.
  - **Vary tab (`⌥⌘V`):** click **Vary** in the Studio Drawer, press `⌥⌘V`, choose **Studio →
    Variations Grid**, or click the 3×3 icon in the Mutate bar at the top of an inspector
    tab. Your current scene sits in the center surrounded by eight variations.
    - Pick **Shape**, **Surface** or **Light** and **Gentle**, **Medium** or **Wild**, or click
      **Roll Again** for eight fresh neighbors (and **Undo** to step back).
    - Click any surrounding tile to adopt it as one undo step and re-center the grid around it so
      you can steer visually. Hover any tile to reveal its **Pin** and **B** badges (or use the
      right-click menu) to bookmark a variation or send it to Mixer B without leaving the grid.
    - While an inspector slider is dragged, all nine tiles stay on the scene (and the Mixer
      blend) from before the drag, and follow it when the drag ends
      (`StudioVaryView.base(of:)`, `StudioTests.varyBaseIsTheSceneAndMixerFromBeforeADrag`).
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
- **Scoped Mutate:** at the top of the Fractal and Transform (Shape), Color and Surface (Surface) and Light inspector tabs, choose **Gentle**,
  **Medium** or **Wild** and click **Mutate Shape** or **Mutate Light**, or on Color and Surface the dice button. Each
  click changes only that scope's part of the scene as one undo step (Mutate Shape varies both Fractal's and Transform's settings, Mutate Surface both Color's and Surface's), leaving the rest untouched. On Color and Surface the bar is a dice button beside a menu, **Surface**, **Colors** or **Finish**: Colors varies the palette and where it lands and keeps the finish (a palette tuned for an hour keeps its Roughness and drivers), Finish varies the finish and keeps the palette and its placement. The choice is shared by the two tabs, lasts until the app quits, and the bar's Variations button opens the grid on it
  (and keeping framing unless a fallback had to back the camera out or re-frame a shifted shape,
  in which case Undo restores both shape and camera together). If no usable mutation can be found,
  Foldscape plays the system beep and leaves the scene unchanged.
- **Shortcuts & Gestures (`⌘/`):** click `?` in the toolbar or choose **Help → Shortcuts & Gestures**
  to view all viewport gestures, the number tile's gestures (drag, Option-drag for fine, click
  to type, Up/Down to nudge while typing, Option-click to reset), the bars' (Mix and a color swatch's)
  and the menu shortcuts.

## How it works

**Background thumbnail renderer (`ThumbnailRenderer`).** Created inside `MetalViewport` so it shares the window's `Renderer` and its compiled pipelines (keeping the rule that only `MetalViewport` owns renderer objects). Every Studio view (`Presets`, `Forms`, `Vary`, and the bottom `Pins` strip) shares one Retina thumbnail size (`224 × 168`) with progressive **4 → 16 raw samples**, passing `FrameUniforms.detailHeight = 1440` so ray-march stopping, surface normals, bounce/shadow lift-off, glitter smoothing, and water-ripple filtering match a live Retina viewport (normal viewport, offscreen, and final renders leave `detailHeight = 0` and execute the original `pixelAngle` expression unchanged). Requests run one at a time in 4-sample GPU chunks with a draft-first priority queue so every visible tile paints its 4-sample draft immediately (~0.34 s for 14 built-in presets on M4 Max) before quiet background refinement to 16 samples. Uncached pipelines compile off the main thread first, several at a time and before the request queues for its turn on the GPU, so a tile whose pipeline is ready is not held up by one still compiling ([Rendering](rendering.md), "Compiling kernels in parallel"; `Renderer.ensurePipeline`), chunks yield automatically while the viewport is orbiting/previewing, playing the timeline or running a final or video render, tasks cancel when a view scrolls off-screen or closes (a compile already started runs to its end, and its pipeline is kept for the next request), scratch textures stay bounded to a single reused pair (~753 KB at `224 × 168`), and all views share one 160-entry `CGImage` LRU cache (refined tiles evict their superseded 4-sample drafts). Live-scene preview tabs (`Forms` and the `Vary` center tile) freeze their base scene during an Inspector slider drag and keep showing their previous image across the debounce window until the replacement renders.

**Deterministic scoped mutations (`Mutation`).** Pure-Swift model logic (`nonisolated`, seeded SplitMix64 generator, no Metal or SwiftUI), paired with GPU camera-safety and shaded-brightness probing in `Renderer+SafeMutation.swift`, with the rules for which candidate to try next in `MutationSearch`:
- **Shape:** nudges scale, fold-plane offsets (and plane angles on Medium/Wild), center (re-folded into the wedge when the starting center sat inside it, so shapes stay solid), pre/post-transform rotations, base-shape size, and active box/sphere fold, smooth-folding, cutout, and 4D-slice parameters (widening each soft mutation band to include the current value so Gentle never snaps an out-of-band setting inward). Never changes colors or light. Before presenting Shape variations or applying **Mutate Shape**, `Renderer+SafeMutation` probes each candidate (through the active Mixer blend and Custom Camera preview when on, while still editing End A) with an aspect-matched ~192-pixel `.focusProbe` grid (`16 × 12` at `4:3`) at Retina marcher detail (`ThumbnailRenderer.detailHeight = 1440`, plus 12 thin-lens disc points—4 cardinal, 4 diagonal rim, and 4 mid-disc—when depth of field is on) and a matching 4-sample presented shaded probe (`probeShadedBrightness`). Candidates are rejected when a probe fails, when they engulf the camera (`MarchEnd::startedInside`, solid red), thin out into nothing at Retina detail, drift out of view (`hits < minHits`, where `minHits` is `4` when `baseHits == 0`, `max(1, baseHits / 2)` for `1…7` hits on small/distant shapes, and `min(12, baseHits / 2)` for `8+` hits), or drop an unlit wall in front of the lens (black). `safeShapeMutation` / `safeShapeVariations` try up to 10 deterministic seeds at the chosen strength, then (on Medium/Wild) up to 6 Gentle seeds so camera framing stays untouched whenever a usable candidate exists; only if all attempts fail does it fall back to `Renderer.getOut(scene:)` (when trapped inside) or `Renderer.frameShape` (at the viewport's aspect when shifted out of frame) and verify the fallback with the same probe—returning `nil` on **Mutate Shape** (which beeps) and leaving any unresolved `Vary` grid slot as an empty, non-clickable tile instead of repeating another variation or the base scene. When Mixer is active, `StudioVaryView` displays each tile's mixed preview so clicking a neighbor matches the canvas.
- **Surface:** rotates palette hues coherently in Oklab (`Oklab.swift`) with subtle chroma and lightness variation, nudges gradient offset/repeat, roughness, active metal/coat, the Material Mask's accent Roughness, Metal and Coat while the mask is on, the Low and High of each material driver that is on, and active emission levels (a driven glow included) (and may switch structural gradient sources on Wild). Probed through `probeShadedBrightness` (`safeMutation` / `safeVariations`) so dark-sky presets never collapse into a pitch-black frame; unresolved mutations return `nil` (beeping) and unresolved `Vary` slots stay empty and non-clickable.
- **Colors** and **Finish** (step 70c) are the two halves of the Surface mutation the same seed gives. Colors keeps its palette hues, Top color, gradient offset and repeat (and on Wild the gradient source) and puts every other material value back. Finish puts those back instead and keeps the rest (roughness, metal, coat, the Material Mask's accent, the drivers' Low and High, emission levels), then also nudges what a Surface mutation never touches: Coat roughness where there is a coat (one the same mutation just added on Medium or Wild included), and, each only where it is already on, Sheen and its width, Micro-bump's amount and size, and Backlight, Glass and Subsurface with their depths. The lower end of each of those five amounts' bands is above zero, so Finish never switches one off, and never switches one on. A Roughness nudge lost against the end of its band (a matte scene at Roughness 1, half the time) turns inward, so Mutate Finish always changes something. Both are probed for brightness as Surface is.
- **Light:** nudges sun azimuth, elevation (staying at or above `5°` when a dark sky has no extra lights, unless already lower), size, brightness, sky brightness, coherent sun/sky color tint in Oklab, and any existing extra lights. Probed through `probeShadedBrightness` (`safeMutation` / `safeVariations`, up to 8 primary + 4 Gentle retries) so swinging the sun behind a dark-sky specimen re-rolls to a lit angle instead of turning black; unresolved mutations return `nil` (beeping) and unresolved `Vary` slots stay empty and non-clickable.

**Ephemeral session snapshots (`Snapshot`).** Stored in `StudioState.snapshots` for the current session only—not written into `.foldscape` files (`SceneDocument` stays unchanged)—so pinning never pollutes saved files or undo history. Loading a snapshot, pairing two snapshots into Mixer A/B (`sendSnapshotsToMixer`), appending one to the Timeline (`addSnapshotToTimeline`), or appending all pins sequentially (`addAllSnapshotsToTimeline`) each commit as one undo step.

**Resizable drawer without frame-rate observation writes.** While dragging the drawer's trailing divider, `StudioBrowser` keeps the live drag width in local `@State` and commits to `WorkspaceState.studioDrawerWidth` (persisted in `UserDefaults`) only when the drag ends, so resizing never invalidates unrelated window views per pixel.

## Files

- Model: `Foldscape/Model/Mutation.swift`, `Foldscape/Model/MutationSearch.swift`, `Foldscape/Model/Thumbnail.swift`, `Foldscape/Model/Snapshot.swift`, `Foldscape/Model/PresetLibrary.swift` (`museumSpecimenNames`, `renameUserPreset`, `deleteUserPreset`).
- Renderer & shaders: `Foldscape/Renderer/ThumbnailRenderer.swift`, `Renderer.swift` (`ensurePipeline(for:)`, `encodeSample(..., detailHeight:)`), `Renderer+CameraProbes.swift` (`isCameraInside(scene:)`), `Renderer+SafeMutation.swift` (`probeShadedBrightness`, `safeMutation`, `safeVariations`, `safeShapeMutation`, `safeShapeVariations`), `Foldscape/Shaders/SharedTypes.h` (`FrameUniforms.detailHeight`), `Foldscape/Shaders/Render.metal`.
- Interface: `Foldscape/UI/SceneThumbnail.swift`, `StudioBrowser.swift`, `StudioVaryView.swift`, `PinsStrip.swift`, `PresetsMenu.swift`, `PresetFolderWatcher.swift`, `ShortcutsPopover.swift`, `AppState+Studio.swift`, `StudioState.swift`, `MetalViewport.swift`, `ContentView.swift`, `Inspector.swift`, `StudioMenu.swift`, `PillSegment.swift`, `PanelResizeHandle.swift`.
- Tests: `ThumbnailRendererTests` (thumbnail render, cache, queue, match to a high-resolution
  reference), `SharedTypesTests` (`FrameUniforms.detailHeight` layout), `MutationTests` (Mutate,
  Variations, safe probes), `StudioTests` (Pins, Mixer/Timeline sends, Vary tab),
  `WorkspaceModeTests` (drawer widths), `PresetLibraryTests` (rename, delete, Finder sync),
  `InspectorCheckboxTests` and `InspectorHelpTests` (buttons go through `FileMenu.afterEditing`, tooltips).

## Known limits

- With macOS set to always show scroll bars, the browser's tiles are narrower by the scroller's
  width, and a long preset name is cut short sooner.
- Pinned snapshots live only for the current app session; save any favorite as a user preset (**Save as Preset…**) or add it to the Timeline to keep it across launches.
- Symmetry thumbnails reflect your current camera, scale, colors and lighting; if the camera is zoomed deep inside a crevice, symmetry tiles show that same close view.
- Studio thumbnails render progressively from 4 to 16 raw samples (no denoiser) so they stay fast and responsive; deeply emissive cavities or glossy surfaces can show slight micro-grain at thumbnail size (especially briefly during the 4-sample draft pass).

Not verified:

- No automated UI test drives the Studio Drawer divider drag gesture itself (its clamping, persistence, and `Vary` auto-widening rules are covered in `WorkspaceModeTests`).

## Decisions

- **Colors and Finish are scopes of their own, beside Surface** (step 70c; the Surface review, UI-032; recommended, owner OK'd, 2026-12-26). They are `Mutation.Scope` cases like the other three, so the menu bar, the Variations grid's row and the control channel got them without a second kind of choice. Each is cut from the Surface mutation of the same seed instead of drawing its own numbers: a Colors tile and a Finish tile of one seed add up to the Surface tile (before Finish's extra nudges), and Mutate Surface gives exactly what it gave before the step. Finish's extras (sheen, texture, light through) are drawn after, so they change no earlier result. The material buttons got no "keep my colors" switch: the seven keep the colors already ([Surface](surface.md), Decisions).

- **Background `ThumbnailRenderer` owned by `MetalViewport`, reusing one scratch texture pair** (step 51a, updated in Studio thumbnail fix). Sharing the window's `Renderer` reuses compiled Metal pipelines without breaking the architecture rule that only `MetalViewport` creates renderer objects; compiling uncached pipelines off the main thread (`ensurePipeline`) and yielding during viewport preview prevents orbiting hitches. Unifying all Studio thumbnail views (`Presets`, `Forms`, `Vary`, and the bottom `Pins` strip) on one `224 × 168` Retina size avoids scratch-texture reallocation (~753 KB VRAM) and shares LRU cache hits across views.
- **Decoupled Retina marcher detail (`FrameUniforms.detailHeight = 1440`), progressive `4 → 16` raw samples, live-only (no MetalFX denoiser or disk cache)** (Studio thumbnail fix, 2026-12-17; progressive refinement, owner 2026-12-18). At `112 × 84`, `pixelAngle` was ~15–20× coarser than Retina, stopping rays outside cavities and launching bounce rays ~0.10 units off the surface—turning `Obsidian Geode` cool grey even at 64 samples. Using `FrameUniforms.detailHeight = 1440` (at existing padding offset 44, leaving `detailHeight = 0` bit-identical for all normal renders) fixed the color/detail shift directly. Side-by-side comparison across all 14 presets at `4 / 8 / 16 / 24` raw samples showed that at drawer tile size, `4` samples paints the whole shelf in ~0.34 s (~5× faster than `24`s) while `16` samples recovers `Obsidian Geode`'s ember warmth and cavity smoothness; painting every visible tile at `4` samples first (via a draft-first priority queue) and quietly refining to `16` samples in the background delivers near-instant pop-in and accurate warmth with zero extra UI settings, while reusing the same ~753 KB scratch texture pair (no per-tile accumulation buffers, no disk cache, and no MetalFX overhead or water-reflection smearing).
- **Snapshots are ephemeral session state in `StudioState`, not a saved document part** (step 51a). Bookmarks are working breadcrumbs during exploration; keeping them out of `SceneDocument` avoids bloating `.foldscape` files and keeps Undo focused on scene edits. Anything worth keeping permanently can be promoted to a user preset or a Timeline key in one click.
- **Resizable 3-tab Studio Drawer (`Presets | Forms | Vary`) paired with a collapsible bottom `PinsStrip`** (step 52b, refined 2026-12-18; owner, 2026-12-18). Keeping Presets, Forms, and the docked 3×3 Variations grid in the left drawer eliminates the modal `.sheet` that blocked the canvas and auto-widens to `336 pt` on `Vary`. Placing Pins in a collapsible bottom filmstrip that auto-opens on the first Pin (`⌘B`) and exposes a one-click show/hide count pill beside **Pin** (plus `⌥⌘P`) makes pinned snapshots immediately visible when created instead of hiding them inside an inactive drawer tab, while taking zero height until pinned.
- **In-app user-preset Rename refuses collisions and Delete confirms before Moving to Trash** (step 52b; owner, 2026-12-17). Refusing a colliding rename with an alert prevents silent overwrites of saved looks, and confirming before `FileManager.trashItem` gives double safety while keeping deleted presets recoverable from Finder's Trash.
- **Retina-detail `.focusProbe` + fast shaded brightness probe across Shape, Surface, and Light mutations** (bug fixes after `v2.0`, 2026-12-18, and 2026-12-20). Calling `Renderer.getOut(scene:)` on every collision costs ~240,000 rays per tile and pulls the camera outside the entire shape; checking only `startedInside` at `16 × 12` with `detailHeight = 0` still let gossamer fractals inflate ~120× during the probe and render pitch black at Retina resolution, let dark unlit walls or backlit Light/Surface rolls pass without light, missed diagonal DoF lens-disc overlap, and could emit an unprobed raw tile when a `safeShapeVariations` slot exhausted retries. Probing `.focusProbe` at `detailHeight = 1440` on an aspect-matched ~192-pixel grid (`16 × 12` at `4:3`), sampling 12 points on the DoF lens disc when `aperture > 0`, adding a matching 4-sample presented shaded probe (`probeShadedBrightness`) across all three mutation scopes (`safeMutation` / `safeVariations`), probing the active mixed `shownScene` while still mutating End A, and eliminating the unprobed `startedInside` fallback keeps Mutate and Vary reliably outside and visibly lit.
- **Hover-only thumbnail badges and camera-ignoring active preset highlight** (step 58b). Keeping `B` (Presets) and `Pin`/`B` (Vary) overlays hidden until hover via per-tile local `@State` removes visual clutter over small thumbnails with zero sibling-view invalidation, while right-click menus stay available at all times. Matching the active preset via `StudioBrowser.presetMatches` (copying `camera` so every other `SceneModel` field is compared automatically, gated through `formsBaseScene` during slider drags) keeps the highlight intact while orbiting and clears it immediately on any shape, surface, light, ground, lens, or post edit.
- **Thumbnail sample count measured** (progressive thumbnail tuning). All 14 built-in presets through `ThumbnailRenderer` at `224 × 168`, `detailHeight = 1440`, warm pipelines on M4 Max, against a 256-sample reference: 4 / 8 / 16 / 24 raw samples took 336 / 722 / 1,243 / 1,673 ms end to end. At 16 samples `Obsidian Geode` regains its warm ember hue and recessed cavities on `Bioluminescent Cavern`, `Fossil Reliquary` and `Travertine` smooth out.
- **Retry rules in `MutationSearch` (model), probe pictures in the renderer** (step 68a-2). Which seed, strength or reframing to try next needs no Metal, so the renderer hands the probes in as closures and a test can answer them itself. Don't move the policy back into `Renderer+SafeMutation`.
