# Hand checks

Things no test covers and automated screen control can't reach: pop-up menus, right-click menus,
keyboard shortcuts, gestures, HDR brightness, and a real download. Each one has to be tried in the
app by a person. They are gathered here so they can be done in one sitting.

How to use it: open the app (`docs/howto.md`, "Build and run"), do an item, and compare with
"You should see". Then tell a Claude session the result. It writes the result under "How it was
checked" on the page named (or files a bug in `docs/bugs.md`) and deletes the item from here, in
the same commit.

When a step leaves something that only a person can check, it adds an item here, under its area.

## From the latest changes

- [ ] **Visual hunting studio & UX smoothing (Step 51a).** Open the **Presets & Symmetries** browser (`⌥⌘B`), switch between **Presets** and **Symmetries**, and orbit the viewport while thumbnails populate: *you should see* rendered thumbnails load smoothly without stalling orbiting, clicking a preset or symmetry apply it in one undo step, and the **B** badge send a preset straight to Mixer B. Open **Variations** (`⌥⌘V`), click a neighbor tile and try **Pin** / **B** / **Undo**: *you should see* the grid re-center on your pick and step back cleanly on Undo. Press **⌘B** twice on two looks, click **Mix Last 2**, try **Shuffle B** (`⇧⌘B`) from 0 % Mix, and use **+Key** on a snapshot: *you should see* the Snapshot strip appear above the mixer, Shuffle B jump Mix to 50 % on a fresh scene, and snapshots land cleanly on the timeline. While playing a timeline, grab any inspector slider (and try an Option-drag): *you should see* playback pause automatically at the shown frame and edit smoothly. Click **`?`** (`⌘/`): *you should see* the Shortcuts & Gestures popover. → `docs/features/studio.md`, `docs/features/mixer.md`, `docs/features/inspector.md`
- [ ] **Emissive swatches, structural gradient sources & Plane blend (Step 50).** On the Surface tab (Color section), switch **Source** from `Orbit` → `Cavity` → `Creases`: *you should see* bands reorganize from smooth layers to cavity-to-tip to crisp symmetry veins. Click Gradient Color 1's swatch, drag **Emission** up (around `3`–`6`), and lower Sun/Sky brightness: *you should see* the swatch show a small sun badge, the crevices/veins glow brightly, and nearby matte faces pick up real colored bounce light (Color Reset clears it; choosing a Material finish preset keeps it). Switch Coloring to `Planes` and drag **Plane blend** from `0` to `0.5`: *you should see* hard patch borders soften cleanly without turning muddy. With Mixer B holding a scene using a different Gradient source, drag A → B through 50 %: *you should see* the gradient crossfade smoothly without popping (and Keep Mix shows `Mixed` on the Source picker). → `docs/features/surface.md`, `docs/features/mixer.md`
- [ ] **Per-plane fold offsets & solid symmetry morphs (Step 49).** On the Shape tab, open Fold Planes and drag Plane 1's **Offset** bar negative (around −0.3) and positive (+0.2): *you should see* the dodecahedron expand into a wider cratered coral form on negative values, shrink inward on positive values, and the Symmetry label change to `Custom` (Reset Fold Planes puts it back). Then show the Mixer strip (⌥⌘M), pick `Sierpinski Octahedron` as B, and drag A → B slowly through 50 %: *you should see* a solid sculpted shape the whole way instead of vanishing at 50 %. → `docs/features/shape.md`, `docs/features/mixer.md`
- [ ] **Idle power after convergence (Step 48).** Open Foldscape, wait until the bottom-left readout
  says `done`, then check Activity Monitor's CPU % / Idle Wake Ups for Foldscape. *You should see*
  near-zero CPU and idle wakeups; dragging the viewport, editing a post slider, resizing, or playing
  the timeline wakes rendering immediately. → `docs/features/rendering.md`
- [ ] **Denoised preview glow stability (Step 48).** Camera tab, Glow: turn Show glow on with Denoise
  on, then orbit smoothly. *You should see* the glow stay locked to the fractal's edges without
  sub-pixel jumping. → `docs/features/rendering.md`
- [ ] **Render dialog number commit (Step 48).** Open Render Final Image (⌘R), pick Custom size,
  type a new width (without pressing Return), and click Render… right away. *You should see* the
  newly typed width used instead of the old one. → `docs/features/final-render.md`
- [ ] **Box and sphere folds through the mixer.** Shape tab, Box and Sphere Folds: turn both on, save
  the scene as a preset, Reset the section (both off), then fill mixer B with that preset and drag the
  mix from 0 towards 1. *You should see* the shape change at once as the mix leaves 0 (the box fold
  jumps on), then round off and hollow out smoothly as the sphere fold grows in.
  → `docs/features/mixer.md`

- [ ] **Swatch tooltips.** Surface tab, Coloring set to Planes: hover a Banding color swatch.
  Light tab, Sky: hover the Horizon swatch. *You should see* the row's explanation, not just the swatch's name.
  → `docs/features/inspector.md`
- [ ] **Only animated, with one extra light.** Light tab, Lights: press + twice (lights 1 and 2)
  and key light 2 at two times with different Brightness, leaving the Sun unchanged. Pick the
  Sun, then turn on Only Animated (the filter button at the right of the inspector's tabs). *You
  should see* the Lights section switch to light 2 and show its rows; picking the Sun by hand
  afterwards keeps the Sun. → `docs/features/timeline-and-video.md`
- [ ] **Only animated, with a light added between keys.** Key the Lights track at two times:
  the first with no extra light, the second after pressing + (light 1). Put the cursor on the
  second key and turn on Only Animated. *You should see* light 1 picked and all its rows shown.
  (On the first key light 1 doesn't exist yet, so only the heading shows there.)
  → `docs/features/timeline-and-video.md`
- [ ] **The sun's Size bar is curved.** Light tab, Lights, the Sun: drag Size's bar to its middle.
  *You should see* about 3.75° (a quarter of 15), and the shadows' edges soften steadily along the bar.
  → `docs/features/lights.md`
- [ ] **A key drag cut short.** Click a key mark in the strip to select it (the cursor goes to
  it), then drag it and, with the mouse still down, press ⌥⌘⌫ (Delete Key). Let go, change a slider, press ⌘Z. *You should see* the slider
  go back, one step. → `docs/features/timeline-and-video.md`

## Timeline and video

- [ ] **Space and ⇧⌘R.** With a key on the timeline: Space plays and pauses (not while typing in a
  number box); ⇧⌘R opens the video dialog. → `docs/features/timeline-and-video.md`
- [ ] **Playback is smooth** for a few seconds on the default scene with two Camera keys.
  → `docs/features/timeline-and-video.md`
- [ ] **The video dialog's pop-up menus** (Size, Frame rate, Format) each open and keep the
  choice. → `docs/features/timeline-and-video.md`
- [ ] **Right-click menus.** On a lane's name: Clear *name* Lane. On a key mark: its easing, Full
  Turns to Next Key (Camera and Shape lanes, Placement rows), Delete Key. Each does what it says, and ⌘Z undoes it.
  → `docs/features/timeline-and-video.md`
- [ ] **Marks while playing and the dot's tooltip.** While playing, no inspector row is tinted.
  Hover the red dot left of an animated row: a tooltip says what the dot means.
  → `docs/features/timeline-and-video.md`
- [ ] **◀ ◆ ▶ and the filter's tooltips.** Hover each on a section heading and the filter button:
  each has a tooltip. Turn on the filter on the Shape tab: only animated Shape rows show.
  → `docs/features/timeline-and-video.md`
- [ ] **Pinch and sideways scroll on the ruler.** Pinch zooms the ruler; zoomed in, a two-finger
  sideways scroll moves along the clip. → `docs/features/timeline-and-video.md`
- [ ] **Quit while working.** Quit (⌘Q) during a video render, and again while the movie is being
  made. *You should see* the questions listed in `docs/controls.md` ("Keep Rendering…", "Keep
  Making Movie…"), and each choice does what it says. → `docs/features/timeline-and-video.md`
- [ ] *(Optional, hard to set up)* **Low disk space**: rendering a video to a nearly full disk
  asks before Render Anyway. → `docs/features/timeline-and-video.md`

## Final render

- [ ] **The strip and the pause.** Start a final render (⌘R, then Render… and choose where to
  save) and drag in the picture to orbit while it runs.
  *You should see* the strip's progress, a "paused while the window moves" note while orbiting,
  and the render going on after you stop. → `docs/features/final-render.md`
- [ ] **HDR (HEIC) in Preview.** On an HDR screen, render a sunlit scene as HDR (HEIC) and open
  it in Preview. *You should see* sunlit edges glowing brighter than white, like the window with
  HDR Highlights on. → `docs/features/final-render.md`
- [ ] **HDR in the window.** Toolbar: HDR Highlights on, then off. *You should see* the brightest
  highlights glow brighter than white only while it is on. → `docs/features/lens-and-post.md`

## Menus and pop-ups

- [ ] **Shape pop-up** (Shape tab, Base Shape): Box, Bevelled box, Cylinder, Ring, Slab each
  change the shape. → `docs/features/shape.md`
- [ ] **Mixer B menu.** Show the strip (⌥⌘M), choose a preset in B, move the A–B slider. *You
  should see* the picture blend towards it. → `docs/features/mixer.md`
- [ ] **Tone map menu** (Camera tab, Post): each choice changes the picture; **glow color**
  (Camera tab, Glow, Show glow on): the color picker changes the glow's color. → `docs/features/lens-and-post.md`
- [ ] **Presets menu and Save as Preset.** Load two built-in presets; change something, Save as
  Preset under a name; it appears in the menu below the built-in presets, above Save as
  Preset…, and loads back as saved.
  → `docs/features/files-and-presets.md`
- [ ] **A colored light.** Lights: pick the Sun, click its Color swatch, choose red. *You should
  see* the light turn red. → `docs/features/lights.md`

## Release

- [ ] **A real download.** From the latest GitHub release, download the app, move it to
  Applications and open it. *You should see* it open normally, with no warning that it can't be
  checked. → `docs/features/releases.md`
