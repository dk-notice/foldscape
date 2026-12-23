# Hand checks

Things no test covers and automated screen control can't reach: pop-up menus, right-click menus,
keyboard shortcuts, gestures, HDR brightness, and a real download. Each one has to be tried in the
app by a person. They are gathered here so they can be done in one sitting.

How to use it: open the app (`docs/howto.md`, "Build and run"), do an item, and compare with
"You should see". Then tell a Claude session the result. It notes the result in the commit that
deletes the item from here (or files a bug in `docs/bugs.md`), naming **who** checked (`owner`,
`agent via --control`, or `agent via AXUIElement`) and **what** was exercised—never an unattributed
"checked by hand"; a limit the check found goes under "Known limits" on the page named.

When a step leaves something that only a person can check, it adds an item here, under its area.

## Inspector

- [ ] **Step 65b — Free-standing local lights (`Directional · Local` & `Place at Camera`)**:
  1. In **Inspector → Light → Lights**, add an extra light (`+`), switch **Kind** to **Local**, and drag its halo dot on the **LightBall** (plus **Front | Rim** and **Option-drag** / **Move: Light**) — the bulb should orbit smoothly around the shape at its **Distance**, updating both the live-lit ball and viewport.
  2. Sweep **Distance** (`0…15`), **Radius** (`0` crisp point shadows → `2` soft wrap), and **Fall-off** (`0…1`); then fly inside a hollow (e.g. *Bioluminescent Cavern* or *House of Windows*), click **Place at Camera** (confirm **Follows camera** switches off), pull the camera back, and orbit around the glowing chamber. → `docs/features/lights.md`
- [ ] **Step 65a — Separate backdrop & Emissive multiplier**:
  1. In **Inspector → Light → Sky**, raise **Sky brightness** (e.g. `1.4`) and check **Separate backdrop** — the background should drop immediately to pure black while the fractal stays softly sky-lit, revealing **Backdrop brightness** and **Backdrop** swatches; try tinting the backdrop and confirm the specimen's illumination doesn't shift.
  2. Open *Bioluminescent Cavern* and drag **Emissive multiplier** from `0` (mutes all glow) through `1` to `3+`, and confirm tooltips read clearly on hover. → `docs/features/sky-and-fog.md`
- [ ] **Step 64b — True Geode Cutout (`Cut Face`) & decoupled material drivers**:
  1. Turn on **Shape → Cutout** (Slice or Sphere), then switch to **Surface**, flip **Cut Face** on, and sweep **Color mix** between `1` (solid geode core) and `0` (polished banded agate keeping interior bands) alongside **Roughness**, **Metal**, **Coat**, and **Emission**.
  2. Open **Surface → Finish → Material drivers**, pick a driver for **Roughness** (e.g. *Curvature*), **Metal** (e.g. *Creases*), **Coat** (*Cavity*), or **Emission** (*Creases* + custom **Glow color**), verify the corresponding uniform slider dims, drag **Max** below **Min** to invert, and confirm clicking a Material preset turns finish drivers off while keeping driven Emission. → `docs/features/surface.md`
- [ ] **Step 64a — Expanded 3D coloring drivers & Clamp gradient range**:
  1. In **Inspector → Surface → Color**, open the **Source** pop-up menu and step through the 7 new drivers (*Curvature*, *Rim*, *Strata*, *Radial*, *Plane Trap*, *Iteration*, *Veining*) — each should update the fractal live with a distinct look.
  2. Switch **Range** from **Wrap** to **Clamp**: confirm `Repeat`/`Offset` swap to `Min`/`Max` bars, the **Gradient** preview strip stops looping back to the first color, and setting a tight window (e.g. `Cavity` with `Min 0.3`, `Max 0.85`) holds the last stop solid across outer faces; drag `Max` below `Min` to verify inverted mapping. → `docs/features/surface.md`
- [ ] **Step 63 — 3D-native palettes, Tune, Photo Palette Drop & swatch stop reorder/remove**:
  1. In **Inspector → Surface → Color**, open **Palettes…** and click through several moods (*Basalt & Gold*, *Kintsugi*, *Magma Core*, *Travertine*) — the popover should stay open while updating the live fractal, clearing stray glow when switching from an emissive palette to a matte one, and enabling metallic veins on *Basalt & Gold* / *Kintsugi*. Click **Harmonize** a few times to audition generated 3D-safe palettes.
  2. Drag a real photo (`.png`, `.jpg`, or `.heic`) from Finder onto the **Gradient** preview strip (and try **From Photo…**) — an Oklab-balanced 3D palette should extract and apply as one undo step.
  3. Open **Tune…**, drag Hue, Saturation, and Lightness, and undo (`⌘Z`). Click **Reverse**, click a swatch to test `←` / `→` / trash in the popover, and right-click a swatch to test **Move Left**, **Move Right**, and **Remove Stop** (stopping at 2 colors). → `docs/features/surface.md`
- [ ] **Step 58b — Hover-only Studio/Vary badges, live `Tab` Clean Canvas, Preview presets & Undo History**:
  1. In **Studio → Presets** and **Vary**, verify `B` and `Pin` badges stay hidden until hovered, appear smoothly on hover, and clicking a preset highlights it with the `2 pt` accent border (keeping the highlight when you orbit, clearing it when you edit a slider).
  2. Press bare `Tab` in the main window — every docked panel and floating HUD pill should disappear with a brief `"Clean Canvas · press Tab to restore"` toast, and pressing `Tab` again should restore your exact layout. Click inside any Inspector number box and press `Tab` — focus should move between number fields instead of toggling Clean Canvas.
  3. Open **Viewport Quality** (`32 · Denoise ⌄`), switch **Preview** between `Auto`, `720p`, `360p`, and `180p` (and **Target fps** between `30`, `60`, `120 fps` in `Auto`) while orbiting a heavy preset like *Gossamer Cage* — confirm smooth denoised orbiting and matching `preview (360p)` status readout.
  4. Make 3–4 edits, press `⌥⌘Z` (or click the toolbar clock-arrow **Undo History** button), and click earlier and later rows in the popover — the canvas should jump directly to each state while the popover stays open for live comparison. → `docs/features/inspector.md`, `docs/features/studio.md`, `docs/features/rendering.md`
- [ ] **Step 58a — Slider hover tint, double-click reset & inline section switches**:
  1. Hover over and drag any Inspector slider (e.g. `Scale` or `Exposure`) — resting bars should stay neutral graphite, light up with the accent tint only while hovered or dragged, show a tiny neutral dot beside the label when non-default, and reset cleanly to default when double-clicked (one undo step for scene sliders).
  2. Flip the inline enable switches on `4D Slice`, `Box & Sphere`, `Fog`, `Ground`, and `Glow` headers — turning one on should expand the section immediately, turning it off should collapse it cleanly, and collapsing an active/modified section should show its short monochrome status pill (`45°`, `Box · Sphere`, `Rippled`, etc.) while untouched sections show none.
  3. Confirm secondary rows stay hidden at zero and appear when raised (`Slope amount` → `Top color`/`Slope angle`, `Halo` → `Halo size`, `Ripples` → `Ripple size`/`Pattern`), and expand/collapse `Camera → Coordinates`, `Finish → Advanced` (`Glitter smoothing`), and `Fold Planes → Mirror planes`. → `docs/features/inspector.md`

## Camera and navigation

- [ ] **Step 56 — Trackpad & Mouse feel, Headlight drag notice & Camera Slots**:
  1. On a trackpad: verify two-finger drag orbits cleanly in both X and Y with zero momentum coasting, **Shift + two-finger drag** pans, **Pinch** zooms smoothly without coasting, and **View → Navigation → Trackpad Scroll Zooms** switches trackpad scroll back to zoom.
  2. On a mouse: verify scroll-in slows down smoothly near a front edge (and catches lacy gaps on *Brain Coral* / *Sierpinski Octahedron*), scroll-out gently recenters an off-center pivot as you pull back, and **View → Navigation → Invert Mouse Scroll Zoom** flips wheel direction.
  3. Switch **Move** to **Light** (or hold **Option**), tilt the camera steeply (~60°), and drag the Sun — it should move right/up in screen space matching `LightBall`. Switch on the **Headlight** and drag in **Move: Light** — the camera should stay still and show the HUD notice banner.
  4. Click an empty `[1–4]` camera slot (or press `⌃⌘1`), orbit somewhere else, save `[2]`, press bare `1` and `2` to bounce between views (seeing the brief center pivot reticle when target moves), and Option-click / right-click to overwrite or clear. → `docs/features/camera.md`, `docs/features/lights.md`

## Shape

- [ ] **Step 60 — Space Warp (Sphere Inversion, Twist & Bend, Mirror / Tile repetition)**:
  1. Open `Inspector → Shape → Space Warp`, turn on **Sphere inversion**, and drag **Radius** (`0.5…3.5`) and **Center x, y, z** (`−3…3`) — the fractal should curl smoothly into sweeping arches and shells with no dark hole artifacts or phantom dots near the center.
  2. Drag **Twist** (`−90°…90°`) and **Bend** (`−45°…45°`) and switch **Warp axis** (`X / Y / Z`) — the shape should spiral and bow cleanly with smooth Mixer/Timeline blending from `0`.
  3. Switch **Repeat** to **Mirror** (default `X` and `Z` chips lit), adjust **Spacing x, y, z** and **Max distance** (try pairing with Fog), toggle `Y` on for 3D corridors, switch to **Tile** on a rotated shape to verify non-mirrored copies, and press **Frame Shape (`⌘9`)** and **Get Out (`⇧⌘0`)** — both should frame the central tile instead of backing off to the horizon. → `docs/features/shape.md`
- [ ] **Step 53 — Smoothness slider, Mixer & Timeline**: in `Inspector → Shape → Fractal`, drag
  the **Smoothness** bar (`0…0.6`), type a value above `0.6` (up to `2`), and click Fractal's
  **Reset** — sharp V-creases should round cleanly into organic curves without artifacts and reset
  to `0`. Load a second preset into Mixer B and sweep the Mix slider between a smooth shape and a
  sharp one (smooth transition with no jump), then key two **Smoothness** values on the Timeline
  and play back (red dot on the row, smooth interpolation). → `docs/features/shape.md`

## Timeline and video

- [ ] **Light 2026-12-20 — Typing, then dragging a key keeps two undo steps**: type a new value in
  an Inspector number box (e.g. `Scale`) and, without pressing Return, drag a key on the timeline
  ruler; press ⌘Z once. You should see: the key move undone and the typed value kept; a second ⌘Z
  undoes the typed value. Repeat with a key dot and a Bézier handle in the Curve Editor
  (**Curves**). Records in `docs/features/timeline-and-video.md`.
- [ ] **Step 57b — Spline Curve Editor 2D key drag, Bézier handle feel & double-click insert**:
  1. Open **Animate** (Timeline), toggle **Curves** on, pick `Scale` (or run **Quick Loops → 4D Unfold 0°→360°**), and click **Init Keys [0,1]** on an unkeyed parameter — two key dots at `0 s` and `Length` should appear on the graph with exact Y-axis ticks.
  2. Drag a key dot horizontally and vertically (and try holding `Shift` to constrain to one axis, `Option` to turn off time snapping) — the curve and viewport should update smoothly, with `⌘Z` undoing the whole drag in one step. Double-click on the curve canvas to insert a middle key.
  3. Click **Smooth Tangents** and drag a circular cubic Bézier handle knob extending from a selected key dot — the curve should bend smoothly without overshooting, **Reset Handles** should appear in the contextual key bar, and clicking **Reset Handles** (or switching to a different easing in the bar / choosing **Reset Custom Handles** from the key dot's right-click menu) should reset it cleanly. → `docs/features/timeline-and-video.md`
- [ ] **Step 57a — Hover key thumbnail previews, Custom Camera orbit during playback & Auto-Key OFF feel**:
  1. Open **Animate** (Timeline), run **Quick Loops → Turntable 360°** and **4D Unfold 0°→360°**, and hover over a key mark on the ruler for ~0.2 s — a floating preview card with a crisp rendered thumbnail and change summary lines should appear above the timeline without blocking clicks or drags on the mark.
  2. Press **Space** to play, toggle **Custom Camera** on, and orbit/zoom freely in the viewport — playback should keep running smoothly while you inspect from any angle, and clicking **Return** on the teal banner should snap straight back to the animated camera without altering the Camera track.
  3. Pause at `2.5 s`, toggle **Auto-Key** off, drag a Shape slider (e.g. Scale) — the picture should preview your tweak with no new keyframe added and show **Add Key** / **Discard** on the bar; click **Add Key** to commit (or scrub away to discard). → `docs/features/timeline-and-video.md`
- [ ] *(Optional, hard to set up)* **Low disk space**: rendering a video to a nearly full disk
  asks before Render Anyway. → `docs/features/timeline-and-video.md`

## Files and presets

- [ ] **Duplicate preset Replace confirmation**: save a user preset (e.g. from a Pin as `Pin 1`),
  then save another preset with the same name (`Pin 1` or `pin 1`). You should see a warning alert
  asking `Replace “…”?` with **Cancel** as the default (pressing Return cancels without overwriting;
  clicking **Replace** overwrites the preset and updates the list). → `docs/features/files-and-presets.md`

## Visual hunting studio

- [ ] **Empty variation tile & Mutate beep**: on an extreme/empty scene where `Mutate` cannot find
  a visible candidate, clicking **Mutate Shape** or **Mutate Light** should play the system beep
  and leave the scene unchanged; opening the **Vary** tab should draw empty, non-clickable tiles
  for unresolved slots instead of duplicating another tile or the base scene. → `docs/features/studio.md`
- [ ] **Forms tab thumbnails during Inspector drag & smooth Iterations after Presets**: open the
  Studio Drawer's **Forms** tab and drag any Inspector slider (e.g. Scale or Exposure) — all 12
  symmetry tiles should stay visible throughout the drag and refresh smoothly on release without
  blanking to spinners. Switch to **Presets**, let **Fossil Reliquary** or **Night Lantern**
  render its thumbnail, load it, wait a moment, and drag **Iterations** — the slider should track
  smoothly without main-thread compile hitches. → `docs/features/studio.md`
