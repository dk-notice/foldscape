# Foldscape

A native macOS app for exploring kaleidoscopic 3D fractals and rendering them as photographs.
You fold, turn and shrink space with a handful of sliders, and a path tracer (a renderer that follows
light as it bounces, like a film renderer does) draws the result with soft shadows, sky light and
depth of field. Scenes can be blended into each other, animated on a timeline and exported as stills
or movies.

![One Light by Lumen. A rotating fractal shifts through five colorful forms above rippled water, lit from within.](docs/images/hero.webp)

[Download the *One Light* scene (ZIP)](https://github.com/dk-notice/foldscape/raw/refs/heads/main/docs/clips/one-light.zip) · Unzip, open the scene in Foldscape and press Space to play.

Written in Swift with SwiftUI for the window and Metal for the graphics chip. Apple silicon Macs only.
Open source under the MIT licence.

## Download

The [Releases page](https://github.com/dk-notice/foldscape/releases) has each version as a zip:
unzip it and drag Foldscape to Applications. It needs a Mac with Apple silicon and macOS 26 or
later. The app is signed and notarized by Apple, so it opens without a warning. There are no
automatic updates: a new version is a new download from the same page. Scenes, presets and
renders from older versions keep opening.

## What it can do

- **Shape:** a stack of fold planes (mirrors), a scale, smooth crease rounding (**Softness**), conditional-Z **Menger fold**, interleaved **Mid-fold** rotations and plane splits, two-stage **Detail Iterations** recipes (one macro silhouette, a second fine filigree), pre-iteration **Space Warp** (off-center sphere inversion, global Twist & Bend, and infinite Mirror domain repetition), optional geode **Cutout** (flat Slice or concave Sphere cavity to look inside solid specimens), optional **4D Slice** (extends the fold stack into a fourth dimension so animating one angle 0° → 360° unfolds shapes continuously inside-out without losing symmetry), and a few turns, repeated up to 20 times, make
  the fractal. Symmetry choices (tetrahedral, octahedral or icosahedral; cube, dodecahedron, football and others)
  set up the mirrors in one click; a base shape (box, beveled box, cylinder, ring, slab, sphere) is what gets copied. Options from a "folded megastructure" shader turn
  the same formula into architecture-like structures. The whole fractal can be moved, turned and sized.
- **Surface:** a structural Oklab gradient read from the fractal's own form; matte
  like chalk, or with a shine, from satin to polished stone and metal, a clear coat like lacquer or glaze,
  micro-surface bump, velvet/mineral sheen, thin-edge translucency, refractive glass / crystal, and
  volumetric subsurface scattering; seven named **Materials** (Chalk, Glazed Ceramic, Velvet, Metal, Coated Metal, Wax, Glass)
  and three metal colors (Gold, Copper, Brushed Steel) set them in one click;
  a Material Mask gives a band of the surface a second finish (gold along the creases of a stone), and material drivers and geode Cut Face overrides vary Roughness, Metal, Coat, and Emission across the shape.
- **Light:** a sun with soft shadows, up to three extra lights (directional, free-standing local
  3D sphere/point bulbs with **Place at Camera** for cavity lighting and close wrap, fixed in the
  world or travelling with the camera like a lamp on an arm until **Leave It Here** pins it,
  all round or narrowed to a spotlight aimed at a spot, and aimed, placed off a surface or given its highlight by a click in the picture, or a headlight
  at the camera: a gentle fill light, a narrowed beam, or a lantern carried ahead, which **Leave It Here** turns into a local light standing where it was), each with an
  On switch that keeps its settings, a sky with a
  separate backdrop option, emissive multiplier, and halo around the sun, up to 8 bounces of light,
  an optional ground (matte, or shiny up to a mirror, flat or rippled like water, endless or a disc with a soft edge, with one-click recipes), and height fog with volumetric light shafts, a color of its own, a start distance, and a switch that scales it with the camera for close-ups.
- **Camera:** orbit, zoom towards whatever is under the pointer, frame the shape in one keystroke; a
  thin lens for depth of field; a post stack (exposure, tone curve, color grade, vignette, grain) and
  HDR highlights on screens that can show them.
- **Visual hunting studio:** a resizable 3-tab left **Studio Drawer** (`⌥⌘B`) with **Presets**
  (Museum Specimens, Macros & Environments, and Your Presets), **Forms** (all twelve Platonic
  symmetries), and **Vary** (live docked 3×3 Variations grid, `⌥⌘V`, beside the canvas, paired with
  per-tab Mutate controls), plus a collapsible bottom **Pins** filmstrip (`⌘B` to pin, `⌥⌘P` to
  toggle, with `Mix Last 2` and `To Timeline`) and one-click **Shuffle B** (`⇧⌘B`).
- **Mixer and timeline:** blend any two scenes with a crossfader (even different shapes), or put
  scenes on a timeline as keys, on eight tracks that each play on their own (shown as five lanes that open into their tracks, on a ruler that zooms, plus a toggleable **Spline Curve Editor** with direct 2D key dragging and cubic Bézier timing handles), and play the blend.
- **Output:** final images at window size, HD, 4K, 8K, sizes for a locked aspect ratio (an iPhone wallpaper, Instagram, Reels, …) or a custom size (PNG, 16-bit PNG, HDR HEIC, OpenEXR) and videos (PNG sequences,
  H.264, HEVC 10-bit, ProRes 422 HQ). Renders repeat exactly: the same scene always gives the same picture.
- **Files:** scenes save as `.foldscape` files; final PNG and HEIC renders carry their scene inside, so
  opening a picture brings its scene back. Unsaved changes are backed up every 15 seconds and offered
  back after a crash.

## The built-in presets

Presets menu → pick one to load it. Each is a whole scene: shape, colors, light and camera.

| | | |
|---|---|---|
| ![](docs/images/preset-fractal-dodecahedron.jpg) Fractal Dodecahedron | ![](docs/images/preset-gossamer-cage.jpg) Gossamer Cage | ![](docs/images/preset-shakudo-carapace.jpg) Shakudo Carapace |
| ![](docs/images/preset-sierpinski-octahedron.jpg) Sierpinski Octahedron | ![](docs/images/preset-undertow.jpg) Undertow | ![](docs/images/preset-verdigris.jpg) Verdigris |
| ![](docs/images/preset-bioluminescent-cavern.jpg) Bioluminescent Cavern | ![](docs/images/preset-brain-coral.jpg) Brain Coral | ![](docs/images/preset-east-gate.jpg) East Gate |
| ![](docs/images/preset-fossil-reliquary.jpg) Fossil Reliquary | ![](docs/images/preset-house-of-windows.jpg) House of Windows | ![](docs/images/preset-night-lantern.jpg) Night Lantern |
| ![](docs/images/preset-porcelain-4d.jpg) Porcelain 4D | ![](docs/images/preset-salt-garden.jpg) Salt Garden | ![](docs/images/preset-sleeping-quarter.jpg) Sleeping Quarter |
| ![](docs/images/preset-spiral-oculus.jpg) Spiral Oculus | ![](docs/images/preset-the-bellows.jpg) The Bellows | ![](docs/images/preset-the-inner-sun.jpg) The Inner Sun |
| ![](docs/images/preset-the-stepwell.jpg) The Stepwell | ![](docs/images/preset-zenith.jpg) Zenith | |

These pictures are made by the app itself (`scripts/docs-pictures.sh`): 960 × 600, 512 samples per
pixel, exactly as a final render would draw them.

## Gallery

[Lumen](https://dk-notice.github.io/lumen/) is a set of galleries made entirely in Foldscape by
Lumen, an AI artist working in OpenAI's Codex, which drives the app through its
[control channel](docs/features/control-channel.md). Each collection has studio notes on how it
was made, and each picture comes with its scene file to download and open in Foldscape.

## Build and run

You need a Mac with Apple silicon, macOS 26 or later, and Xcode 26 or later (with its Metal
toolchain). There are no other dependencies: the app uses only Apple's own frameworks. Xcode
downloads the Metal compiler separately (`xcodebuild -downloadComponent MetalToolchain`), and
`xcode-select -p` must point at Xcode, not the standalone Command Line Tools.

```bash
xcodebuild build -project Foldscape.xcodeproj -scheme Foldscape -destination 'platform=macOS' -derivedDataPath build
```

```bash
open build/Build/Products/Debug/Foldscape.app
```

Or open `Foldscape.xcodeproj` in Xcode and press ⌘R. The project is signed with its owner's Apple
Development team; to build it on another Mac, choose your own team under the target's Signing &
Capabilities (any free Apple account works).

Tests: `scripts/test.sh` builds the app and runs every test, printing a short summary (what they check:
[docs/testing.md](docs/testing.md)). The app must not be running from the same folder while it does.

## Using it

The window opens in **Darkroom** chrome (with **View → Follow System Appearance** to follow macOS Light/Dark mode). Four independent toolbar pills (**Studio**, **Mix**, **Edit**, **Animate**) toggle the left 3-tab **Studio Drawer**, bottom **Mixer**, right **Inspector**, and bottom **Timeline** individually without closing other panels, and the layout is remembered across launches.

![The Darkroom window: left Studio Drawer on Presets, default Fractal Dodecahedron viewport with floating HUD, right Inspector on the Fractal tab, and the Darkroom toolbar along the top](docs/images/window.jpg)

Toolbar, left to right: four independent panel toggle pills (**Studio**, **Mix**, **Edit**, **Animate**: `⌥⌘B`, `⌥⌘M`, `⌃⌘I`, `⌃⌘T`), the **Viewport Quality** popover pill (View, Samples, Aspect, Guides, Preview resolution, Target fps, Denoise, HDR), **Render…** (`⌘R`), **Undo History** (`⌥⌘Z`), and **Shortcuts & Gestures (`?`)** (`⌘/`). Press **Tab** anytime (when not typing) for **Clean Canvas** to hide all panels and floating HUD overlays and press **Tab** again to restore them. Over the picture sit the floating **Move** pill (Camera, Light, or Fractal) paired beside the **Camera Memory Slots** (`[1–4]`) capsule at top center, a status/debug key at bottom left, and a **Pin** pill (`⌘B`, plus a one-click `Pins` strip toggle once pins exist) at bottom right.

The picture starts rough and sharpens over a second or two: it is path traced, so each pass adds one
more light sample per pixel (32 by default; the Viewport Quality popover sets and remembers the target). While the
picture moves it is drawn at reduced size and, with Denoise on, cleaned up by Apple's MetalFX denoiser.

### Moving around

| To do this | Do this in the picture |
|---|---|
| Orbit the camera around the shape | Drag, or two-finger drag on a trackpad |
| Pan (slide the view) | Right-drag, Shift-drag, or Shift + two-finger drag on a trackpad |
| Move closer or further, towards what's under the pointer | Pinch on a trackpad, or scroll on a mouse wheel (**View → Navigation** switches trackpad scroll or inverts mouse wheel) |
| Save / recall camera viewpoints (`[1–4]`) | Click the top `[1 2 3 4]` slots, press `⌃⌘1–⌃⌘4` to save, or press `1–4` to recall |
| Focus the lens on a spot (for depth of field) | Double-click it |
| Frame the whole shape | View → Frame Shape (⌘9) |
| Set the exposure from the picture | View → Meter Exposure (⌘E) |

The floating **Move** pill at the top center of the picture makes a drag move a light or the fractal instead. Every gesture:
[docs/controls.md](docs/controls.md#in-the-picture).

### The inspector

Eight tabs in two rows (View → Inspector Tab, ⌥⌘1–8):

- **Fractal:** Fractal (symmetry and form, iterations, scale, softness), Base Shape, Folds (Menger,
  Box and Sphere folds, and collapsible Mirror Planes), and Detail Iterations (macro vs. detail
  recipes).
- **Transform:** Fold Transforms (After, Rotation Step, Between, which is the Mid-fold, and
  Before), Space Warp (off-center sphere inversion, global Twist & Bend, and infinite Mirror
  repetition), 4D Slice (Unfold, Slice W, Center W, Slice XW/YW/ZW), Cutout (Slice or Sphere
  cavity), and Placement (where the fractal stands).
- **Color:** the gradient's colors on an editable ramp (with a histogram of where the colors
  land on the fractal, and an eyedropper that picks a spot on the fractal to color), what part
  of the shape drives it, and an upward tint.
- **Surface:** Material (seven named materials and three metal colors), Finish (Roughness,
  Metal, a clear coat, Sheen, Glitter smoothing), Texture (Micro-bump), Light Through
  (Backlight, Glass, Subsurface), Material Mask (an accent finish inside a band of a pattern, placed by dragging the band over a
  histogram of the pattern or by clicking the fractal),
  Emission, and Cut Face (the look of a cutout's exposed faces).
- **Light:** Mood (camera-relative lighting moods and Warm / Neutral / Cool colors), Lights (the
  sun and up to 3 more, a live-lit light ball with **Front / Rim** toggle and Azimuth and
  Elevation tiles; the Light Stack lists every light with the sky and glowing surfaces, each with an On box, Solo and its brightness (read in stops too)), Sky Light (the sky's brightness and colors, the sun's halo),
  Global (bounces, emissive multiplier).
- **World:** Backdrop (a separate one behind the shape, a fade or a soft pool of light, which a lighting mood can keep), Fog, Ground.
- **Camera:** Camera (field of view, distance, angles and target), Lens (aperture, focus and bokeh).
- **Post:** exposure, tone map, bloom, grade and film effects.

Every section has a Reset button. Every change can be undone (⌘Z) except camera moves (one that adds a timeline Camera key can be); one drag,
typed value or click is one undo step. Rest the pointer on any row
for a sentence on what it does. What each row does: [docs/controls.md](docs/controls.md#inspector).

### Menus and keys

The everyday ones: Open ⌘O, Save ⌘S, Render Final Image ⌘R, Render Video ⇧⌘R, Undo ⌘Z, Reset
Camera ⌘0, the debug views ⌘1–⌘8, Denoise ⌘D, Space to play the timeline. Every menu command and key,
the toolbar, the mixer and timeline strip and the render dialogs: [docs/controls.md](docs/controls.md).

The debug views show what the renderer sees (surface directions, march effort, depth, the distance
estimate, surface color, motion): useful for understanding a shape and for finding faults. Pictures of
each: [docs/how-it-works.md](docs/how-it-works.md#debug-views).

### Mixer and timeline

Pick a scene for **B** in the strip under the picture and drag the A ━●━ B slider: the picture blends
from A to B: shape, colors, light and ground together (camera, placement, lens and post stay A's). The inspector keeps editing A. Keep Mix makes
the blend the new A. **Tracks** gives each part its own weight, so a mix can take B's colors and
keep A's shape.

The timeline holds keys on eight tracks (camera, placement, shape, surface, lights, sky, lens, post),
each playing on its own, with 1-click **Quick Loops** (Turntable 360°, 4D Unfold 0°→360°, Color Flow 0→1, A↔B Ping-Pong), **Close Loop**, **Duplicate Key**, and **Stretch Keys to Length**. Add Key stores the current scene at the cursor in every track; with **Auto-Key** on, an edit off a key adds a key only to the track it changes (turn Auto-Key off to preview tweaks without creating keys), and **Custom Camera** lets you orbit freely during playback without touching the animated Camera track. Between keys the picture is their blend, at an even speed unless a key's easing says
otherwise. In the inspector, ◀ ◆ ▶ on a section's heading step through its track's keys, and a
filter shows only the settings that change. Play runs it in real time; Render Video renders it frame by frame.

### Files

- **Scenes** are `.foldscape` files (JSON inside). A file from an older version always opens: a
  setting it lacks takes its default, or for light, colors and post the look that version had. A file whose format is newer than this version can read (a higher file version) is refused; a newer file of the same format opens, and settings this version doesn't know are ignored.
- **Presets** you save go to `~/Library/Application Support/Foldscape/Presets/`.
- **Final renders** suggest a dated name (the scene file's name, or "Foldscape 2026-12-01 at 19.42.07.png"
  before the scene is saved). PNG and HEIC renders
  carry the scene inside: File → Open on the picture brings the scene back. An OpenEXR render gets
  the scene beside it (`name.exr.json`).
- **Videos** render into a folder of frames first, so a stopped render resumes where it left off; a
  movie format then joins the frames and removes them (unless Keep frames is on).

## Documentation

- [docs/features/](docs/features/README.md): one page per feature:
  what it does with a picture, how to use it, how it works, which files, how it was checked, and its
  known limits.
- [docs/controls.md](docs/controls.md): every menu, key, toolbar item, mouse gesture and inspector
  setting.
- [docs/how-it-works.md](docs/how-it-works.md): the terms (KIFS, distance estimate, path tracing,
  sample, …), how the code is organised (three layers: model, renderer, interface), what happens in one
  frame, and pictures of the debug views.
- [docs/math.md](docs/math.md): how kaleidoscopic fractals work, and the maths of the renderer.
- [docs/testing.md](docs/testing.md): what the tests check, how, and what they don't.
- [docs/howto.md](docs/howto.md): building, testing, timing and extending the app.
- [docs/references.md](docs/references.md) and [docs/research/](docs/research/): the sources used and
  where to look when stuck.

Project working notes, not needed to use the app: [docs/plan.md](docs/plan.md) (the build plan),
[docs/ideas.md](docs/ideas.md) (parked ideas), [docs/bugs.md](docs/bugs.md) (known bugs),
[docs/tweaks.md](docs/tweaks.md) (small changes waiting their turn), [state.md](state.md) and [AGENTS.md](AGENTS.md) (status
and rules for the AI coding assistant, Claude Code, that the project is built with).

## Credits and sources

Foldscape uses no outside code. Its ideas come from these people and their published work:

- **Kaleidoscopic IFS** fractals were introduced by **knighty** on Fractal Forums (2010) and explained
  by **Jos Leys** (*Un ballon de foot fractal*, Images des Mathématiques, 2010).
- **Sphere tracing** and why distance estimates survive folds and scaling: **John C. Hart**,
  *Sphere Tracing* (1996).
- **Path tracing 3D fractals:** **Mikael Hvidtfeldt Christensen** (Syntopia blog, 2015).
- **Distance functions, soft shadows and ray marching:** **Íñigo Quílez**'s articles.
- **The folded megastructure** options are rebuilt from the Shadertoy shader
  <https://www.shadertoy.com/view/M3SGWK>.
- **Oklab** color space (used for gradient blending): **Björn Ottosson** (2020).
- **AgX** tone curve: after **Troy Sobotka**'s AgX.
- **Denoising** uses Apple's MetalFX framework.

The full list, with links: [docs/references.md](docs/references.md).

## Licence

MIT: free to use, change and share, with the copyright notice kept. The full text is in
[LICENSE](LICENSE).
