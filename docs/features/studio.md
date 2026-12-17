# Visual hunting studio

## What it does

Tools for discovering fractals, palettes and lighting by eye without editing fold-plane equations:

- **Preset & Symmetry browser** (⌥⌘B): a collapsible left sidebar that shows every built-in and saved preset and all twelve Platonic symmetries as rendered thumbnails.
- **3×3 Variations grid** (⌥⌘V) and **Scoped Mutate**: shows eight mutations around the current scene (Shape, Surface or Light at Gentle, Medium or Wild strength) so you can steer step by step, plus one-click Mutate controls at the top of the Shape, Surface and Light inspector tabs.
- **Pin Snapshot strip** (⌘B): session bookmarks with rendered thumbnails to jump back to happy accidents anytime, pair any two into Mixer A/B, append to the Timeline, or save as a user preset.
- **Shortcuts & Gestures popover** (⌘/): a quick reference from the toolbar's `?` button or Help menu.

## How to use it

Every toolbar button, menu command and shortcut is listed in [controls.md](../controls.md).

- **Preset & Symmetry browser (⌥⌘B):** toggle from the toolbar or Studio → Show Preset & Symmetry Browser.
  - **Presets tab:** click any card to load that preset (one undo step), or click its **B** badge (or right-click → Put in Mixer B) to load it into Mixer B instead. The **+** button saves the current picture as a preset.
  - **Symmetries tab:** renders all twelve Platonic symmetry × center-place shapes (Icosahedral, Octahedral, Tetrahedral) using your current colors, lighting and camera. Click any tile to apply that symmetry as one undo step without disturbing your colors, light or view.
- **3×3 Variations grid (⌥⌘V):** click the 3×3 icon in the Studio browser header or at the top of the Shape, Surface or Light tab, or choose Studio → Variations Grid…. Your current scene sits in the center surrounded by eight variations.
  - Pick **Shape**, **Surface** or **Light** and **Gentle**, **Medium** or **Wild**, or click **Roll Again** for eight fresh neighbors.
  - Click any surrounding tile to adopt it as one undo step and re-center the grid around it so you can steer visually. Use each tile's **Pin** or **B** button (or right-click menu) to bookmark a variation or send it to Mixer B without leaving the grid.
- **Scoped Mutate:** at the top of the Shape, Surface and Light inspector tabs, choose **Gentle**, **Medium** or **Wild** and click **Mutate Shape**, **Mutate Surface** or **Mutate Light**. Each click changes only that tab's part of the scene as one undo step, leaving other tabs untouched (and keeping framing unless a fallback had to back the camera out or re-frame a shifted shape).
- **Pin Snapshot strip (⌘B):** press ⌘B (or click the floating **Pin** pill at the bottom right of the picture) to pin the current on-screen picture (mix included) into a strip above the bottom bars.
  - Click a pinned thumbnail to jump back to it (scene and camera, one undo step, keeping the open file's path).
  - Use **B**, **+Key**, **Mix Last 2**, or right-click (**Mix A/B With**, **Add as Timeline Key**, **Save as Preset…**, **Remove**) to build morphs and timeline loops from pinned snapshots.
- **Shortcuts & Gestures (⌘/):** click `?` in the toolbar or choose Help → Shortcuts & Gestures to view all viewport gestures, slider tips and menu shortcuts.

## How it works

**Background thumbnail renderer (`ThumbnailRenderer`).** Created inside `MetalViewport` so it shares the window's `Renderer` and its compiled pipelines (keeping the rule that only `MetalViewport` owns renderer objects). Thumbnails default to `112 × 84` at 12 samples (`160 × 120` in the Variations grid, `84 × 63` in the Snapshot strip). Requests run one at a time in 4-sample GPU chunks, compile uncached pipelines off the main thread first (`Renderer.ensurePipeline`), yield automatically while the viewport is orbiting/previewing, playing the timeline or running a final or video render, cancel immediately when a view scrolls off-screen or closes, reuse a single pair of small scratch textures (~188 KB at default size), and cache up to 160 `CGImage` results in an LRU cache.

**Deterministic scoped mutations (`Mutation`).** Pure-Swift model logic (`nonisolated`, seeded SplitMix64 generator, no Metal or SwiftUI), paired with GPU camera-safety probing in `Renderer+CameraProbes.swift`:
- **Shape:** nudges scale, fold-plane offsets (and plane angles on Medium/Wild), center (re-folded into the wedge when the starting center sat inside it, so shapes stay solid), pre/post-transform rotations, base-shape size, and active box/sphere fold radii. Never changes colors or light. Before presenting Shape variations or applying **Mutate Shape**, `Renderer+CameraProbes` probes each candidate with a 16 × 12 `.focusProbe` grid (plus up to 4 cardinal thin-lens rim passes when depth of field is on) so no tile or viewport either starts inside the solid (`MarchEnd::startedInside`, solid red) or vanishes/drifts out of view (blank/black on dark-sky presets; requires at least `min(12, max(4, baseHits / 2))` hits of 192 rays). `safeShapeMutation` / `safeShapeVariations` try up to 8 deterministic seeds at the chosen strength, then (on Medium/Wild) up to 4 Gentle seeds so camera framing stays untouched whenever a usable candidate exists; only if all attempts fail does it fall back to `Renderer.getOut(scene:)` (when trapped inside) or `Renderer.frameShape` (when shifted out of frame) and move the camera along with the picked tile or **Mutate Shape** result—or return `nil` rather than stranding **Mutate Shape** on an empty scene.
- **Surface:** rotates palette hues coherently in Oklab (`Oklab.swift`) with subtle chroma and lightness variation, nudges gradient offset/repeat, fold detail/blend, roughness, active metal/coat, and active emission levels (and may switch structural gradient sources on Wild).
- **Light:** nudges sun azimuth, elevation, size, brightness, sky brightness, coherent sun/sky color tint in Oklab, and any existing extra lights.

**Ephemeral session snapshots (`Snapshot`).** Stored in `AppState.snapshots` for the current session only—not written into `.foldscape` files (`SceneDocument` stays unchanged)—so pinning never pollutes saved files or undo history. Loading a snapshot, pairing two snapshots into Mixer A/B (`sendSnapshotsToMixer`), or appending one to the Timeline (`addSnapshotToTimeline`) each commit as one undo step.

## Files

- Model: `Foldscape/Model/Mutation.swift`, `Foldscape/Model/Snapshot.swift`.
- Renderer: `Foldscape/Renderer/ThumbnailRenderer.swift`, `Renderer.swift` (`ensurePipeline(for:)`), `Renderer+CameraProbes.swift` (`isCameraInside(scene:)`, `safeShapeMutation`, `safeShapeVariations`).
- Interface: `Foldscape/UI/SceneThumbnail.swift`, `StudioBrowser.swift`, `VariationsSheet.swift`, `SnapshotStrip.swift`, `ShortcutsPopover.swift`, `AppState+Studio.swift`, `MetalViewport.swift`, `ContentView.swift`, `Inspector.swift`, `FoldscapeApp.swift`.

## How it was checked

- `ThumbnailRendererTests`: renders a `112 × 84` default thumbnail and hits the LRU cache on repeat; cancelled requests return nil without blocking subsequent renders; concurrent requests serialize and cancel cleanly mid-queue.
- `MutationTests`: Shape, Surface and Light mutations stay strictly within their own part and keep every value clamped; gentle Shape mutations keep the scaling center inside its folded wedge; `Mutation.variations` returns 8 distinct deterministic scenes per seed; Mutate and Pick Variation are each one undo step. On the GPU: `safeShapeVariations` avoids a known `Bioluminescent Cavern` Wild collision and keeps every tile visible without moving the camera; chaining 25 consecutive Wild `safeShapeMutation` steps on `Bioluminescent Cavern` stays outside and visible (no empty black scenes); `safeShapeMutation` returns `nil` on a completely empty fractal rather than stranding **Mutate Shape**; `safeShapeMutation` falls back to `getOut` when the camera starts already trapped inside a solid (and `applyVariation` moves the camera with it while recording one undo step for the fractal change); wired `mutate(.shape)` avoids a colliding seed in one undo step; `isCameraInside` catches thin-lens rim overlap when depth of field is on.
- `StudioTests`: Pin Snapshot captures the current mixed picture and reloads in one undo step without clearing `fileURL`; sending two snapshots to Mixer A/B and appending snapshots to the Timeline each take one undo step; Shuffle B nudges Mix from 0 % to 50 % and avoids repeating B; beginning a slider drag while playing auto-pauses playback and records one undo step.
- `InspectorCheckboxTests`, `InspectorHelpTests`: the inspector's Mutate and Variations buttons go through `FileMenu.afterEditing` and every row keeps its tooltip.
- Checked by hand (`v2.0`, 2026-12-16): Preset & Symmetry browser thumbnails while orbiting, 3×3 Variations grid, Pin Snapshot strip (`⌘B`), `Mix Last 2`, `+Key`, and `?` Shortcuts popover (`⌘/`) all worked as described.

## Not checked

- Live-window spot-check of camera-safe Shape Variations and Mutate Shape after the fix (listed in [hand-checks.md](../hand-checks.md)).

## Known limits

- Pinned snapshots live only for the current app session; save any favorite as a user preset (**Save as Preset…**) or add it to the Timeline to keep it across launches.
- Symmetry thumbnails reflect your current camera, scale, colors and lighting; if the camera is zoomed deep inside a crevice, symmetry tiles show that same close view.
- Variations thumbnails render at 12 raw samples (no denoiser) so they stay fast and responsive; glossy or dimly lit scenes show slight grain at thumbnail size.

## Decisions

- **Background `ThumbnailRenderer` owned by `MetalViewport`, reusing one scratch texture pair** (step 51a). Sharing the window's `Renderer` reuses compiled Metal pipelines without breaking the architecture rule that only `MetalViewport` creates renderer objects; compiling uncached pipelines off the main thread (`ensurePipeline`) and yielding during viewport preview prevents orbiting hitches. Reusing one scratch pair keeps VRAM bounded (~188 KB) regardless of how many presets or variations are browsed.
- **Snapshots are ephemeral session state in `AppState`, not a saved document part** (step 51a). Bookmarks are working breadcrumbs during exploration; keeping them out of `SceneDocument` avoids bloating `.foldscape` files and keeps Undo focused on scene edits. Anything worth keeping permanently can be promoted to a user preset or a Timeline key in one click.
- **Left-hand collapsible browser, open by default in Explore mode** (step 51a, updated step 52a). Matches macOS's choose-on-the-left, edit-on-the-right convention (`docs/features/inspector.md`, Decisions); `Explore` mode opens it alongside the Mixer while `Edit` and `Animate` hide it for full viewport width, and narrow windows (`< 1050 pt`) auto-close the opposite side panel when opening Studio or Inspector.
- **Re-roll colliding or vanished shape mutations via 16 × 12 GPU probes before falling back to `getOut` / `frameShape`** (bug fix after `v2.0`). Calling `Renderer.getOut(scene:)` on every collision costs ~240,000 rays per tile and pulls the camera outside the entire shape (1.1 × its measured reach), disrupting close-up and interior framing; checking only `startedInside` with a 1×1 ray still allowed mutations that vanished or left the camera view to turn dark-sky presets solid black. Probing a 16 × 12 `.focusProbe` grid (plus up to 4 cardinal lens-rim passes when aperture > 0) reuses the exact shader formula in under a millisecond, rejects both inside-solid and empty/off-screen candidates across up to 8 primary attempts (plus up to 4 Gentle retries on Medium/Wild), and reserves `getOut` / `frameShape` for last-resort recovery.
