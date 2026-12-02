# Foldscape

A native macOS app for exploring kaleidoscopic 3D fractals and rendering them as photographs.
You fold, turn and shrink space with a handful of sliders, and a path tracer (a renderer that follows
light as it bounces, like a film renderer does) draws the result with soft shadows, sky light and
depth of field. Scenes can be blended into each other, animated on a timeline and exported as stills
or movies.

![The default scene: a fractal dodecahedron in pastel gradient colors](docs/images/default.jpg)

Written in Swift with SwiftUI for the window and Metal for the graphics chip. Apple silicon Macs only.
It is a private project: not for sale, and not offered for download.

## What it can do

- **Shape:** a stack of fold planes (mirrors), a scale and a few turns, repeated up to 20 times, make
  the fractal. Symmetry choices (tetrahedral, octahedral or icosahedral; cube, dodecahedron, football and others)
  set up the mirrors in one click; a base shape (box, bevelled box, cylinder, ring, slab) is what gets copied. Options from a "folded megastructure" shader turn
  the same formula into architecture-like structures. The whole fractal can be moved, turned and sized.
- **Surface:** colors by fold plane, or a gradient read from the fractal's own structure.
- **Light:** a sun with soft shadows, up to three extra lights (directional, or a headlight at the
  camera), a sky with a halo around the sun, up to 8 bounces of light, an optional ground, height fog
  and a glow around the shape.
- **Camera:** orbit, zoom towards whatever is under the pointer, frame the shape in one keystroke; a
  thin lens for depth of field; a post stack (exposure, tone curve, color grade, vignette, grain) and
  HDR highlights on screens that can show them.
- **Mixer and timeline:** blend any two scenes with a crossfader (even different shapes), or put
  whole scenes on a timeline as keys and play the blend between them.
- **Output:** final images at window size, HD, 4K, 8K or a custom size (PNG, 16-bit PNG, HDR HEIC, OpenEXR) and videos (PNG sequences,
  H.264, HEVC 10-bit, ProRes 422 HQ). Renders repeat exactly: the same scene always gives the same picture.
- **Files:** scenes save as `.foldscape` files; final PNG and HEIC renders carry their scene inside, so
  opening a picture brings its scene back. Unsaved changes are backed up every 15 seconds and offered
  back after a crash.

## The built-in presets

Presets menu → pick one to load it. Each is a whole scene: shape, colors, light and camera.

| | | |
|---|---|---|
| ![](docs/images/preset-fractal-dodecahedron.jpg) Fractal Dodecahedron | ![](docs/images/preset-fractal-football.jpg) Fractal Football | ![](docs/images/preset-sierpinski-icosahedron.jpg) Sierpinski Icosahedron |
| ![](docs/images/preset-sierpinski-octahedron.jpg) Sierpinski Octahedron | ![](docs/images/preset-sierpinski-tetrahedron.jpg) Sierpinski Tetrahedron | ![](docs/images/preset-twisted-tetrahedron.jpg) Twisted Tetrahedron |
| ![](docs/images/preset-carved-cube.jpg) Carved Cube | ![](docs/images/preset-box-dust.jpg) Box Dust | ![](docs/images/preset-cathedral.jpg) Cathedral |
| ![](docs/images/preset-megastructure.jpg) Megastructure | ![](docs/images/preset-sandstone.jpg) Sandstone | ![](docs/images/preset-coral.jpg) Coral |
| ![](docs/images/preset-lichen.jpg) Lichen | | |

These pictures are made by the app itself (`scripts/docs-pictures.sh`): 960 × 600, 512 samples per
pixel, exactly as a final render would draw them.

## Build and run

You need a Mac with Apple silicon, macOS 26 or later, and Xcode 26 or later (with its Metal
toolchain). There are no other dependencies: the app uses only Apple's own frameworks.

```bash
xcodebuild build -project Foldscape.xcodeproj -scheme Foldscape -destination 'platform=macOS' -derivedDataPath build
```

```bash
open build/Build/Products/Debug/Foldscape.app
```

Or open `Foldscape.xcodeproj` in Xcode and press ⌘R. The project is signed with its owner's Apple
Development team; to build it on another Mac, choose your own team under the target's Signing &
Capabilities (any free Apple account works).

Tests: `scripts/test.sh` builds the app and runs every test, printing a short summary (details in
[docs/howto.md](docs/howto.md)). The app must not be running from the same folder while it does.

## Using it

The window has the picture in the middle, the **inspector** (the settings) on the right, a **toolbar**
along the top, and an optional **mixer and timeline** strip under the picture (not shown here).

![The window: the picture on the left, the inspector's Shape tab on the right, the toolbar along the top](docs/images/window.jpg)

Toolbar, left to right: the **Move** picker (camera, light or fractal), the view (Shaded or a debug
view), the sample target, Denoise, HDR highlights, Render Final Image, the mixer strip, the inspector.

The picture starts rough and sharpens over a second or two: it is path traced, so each pass adds one
more light sample per pixel (256 by default; the toolbar's samples menu sets the target). While the
picture moves it is drawn at reduced size and cleaned up by Apple's MetalFX denoiser.

### Moving around

| To do this | Do this in the picture |
|---|---|
| Orbit the camera around the shape | Drag |
| Pan (slide the view) | Right-drag or Shift-drag |
| Move closer or further, towards what's under the pointer | Scroll, or pinch on a trackpad |
| Change the field of view | Option-scroll |
| Focus the lens on a spot (for depth of field) | Double-click it |
| Turn to a spot and orbit around it | ⌘-double-click it |
| Swing the light chosen in the Light tab | Option-drag (or set the toolbar's **Move** picker to Light and drag) |
| Turn the fractal / slide it | Set **Move** to Fractal, then drag / Shift-drag |
| Frame the whole shape | View → Frame Shape (⌘9) |
| Back out until the whole shape is outside the camera's path | View → Get Out (⇧⌘0) |
| Reset the camera | View → Reset Camera (⌘0) |

### The inspector

Four tabs (View menu, ⌥⌘1–4):

- **Shape:** Placement (where the fractal stands), Fractal (iterations, scale, symmetry), Base Shape,
  Fold Planes, Transforms.
- **Surface:** Material (coloring by planes or gradient, colors).
- **Light:** Lights (the sun and up to 3 more, a ball showing where each shines from, Solo to see one
  alone), Sky, Ground, Fog.
- **Camera:** Camera, Lens (aperture and focus), Post (exposure, tone, grade), Glow.

Every section has a Reset button. Every change can be undone (⌘Z) except camera moves; one drag,
typed value or click is one undo step.

### Menus and keys

| Menu | Command | Key |
|---|---|---|
| File | Open…, Open Recent | ⌘O |
| | Save / Save As… | ⌘S / ⇧⌘S |
| | Render Final Image… | ⌘R |
| | Render Video… | ⇧⌘R |
| Presets | each built-in and saved preset; Save as Preset…; Show Presets Folder | |
| Mixer | Keep Mix (make the blend the new A) | ⌘K |
| | Swap A and B | ⇧⌘K |
| Timeline | Play / Pause | ⌥Space |
| | Add Key / Delete Key | ⌥⌘K / ⌥⌘⌫ |
| | Previous Key / Next Key | ⌘[ / ⌘] |
| | Go to Start | ⌥⌘← |
| | Loop, Smooth Camera Path | |
| View | Reset Camera / Frame Shape / Get Out | ⌘0 / ⌘9 / ⇧⌘0 |
| | Shaded, Normals, Steps, Depth, Distance Estimate, Albedo, Motion (debug views) | ⌘1 – ⌘7 |
| | Denoise | ⌘D |
| | Shape / Surface / Light / Camera tab | ⌥⌘1 – ⌥⌘4 |
| | Show or Hide Mixer and Timeline | ⌥⌘M |
| | Show or Hide Inspector | ⌃⌘I |

The debug views show what the renderer sees (surface directions, march effort, depth, the distance
estimate, surface color, motion): useful for understanding a shape and for finding faults.

### Mixer and timeline

Pick a scene for **B** in the strip under the picture and drag the A ━●━ B slider: the picture blends
from A to B: shape, colors, light, ground and camera together (post settings stay A's). The inspector keeps editing A. Keep Mix makes
the blend the new A.

The timeline holds whole scenes as keys. Add Key stores the current scene at the cursor; between keys
the picture is their blend, eased. Play runs it in real time; Render Video renders it frame by frame.

### Files

- **Scenes** are `.foldscape` files (JSON inside). A file from an older version always opens; newer
  settings it lacks take their defaults.
- **Presets** you save go to `~/Library/Application Support/Foldscape/Presets/`.
- **Final renders** suggest a dated name ("Scene 2026-12-01 at 19.42.07.png"). PNG and HEIC renders
  carry the scene inside: File → Open on the picture brings the scene back.
- **Videos** render into a folder of frames first, so a stopped render resumes where it left off; a
  movie format then joins the frames and removes them.

## Documentation

- [docs/math.md](docs/math.md): how kaleidoscopic fractals work, and the maths of the renderer.
- [docs/architecture.md](docs/architecture.md): how the code is organised (three layers: model,
  renderer, interface) and what happens in one frame.
- [docs/howto.md](docs/howto.md): building, testing, timing and extending the app.
- [docs/references.md](docs/references.md) and [docs/research/](docs/research/): the sources used and
  where to look when stuck.
- [docs/steps/](docs/steps/): one note per development step, in order: what was built, why, and how it
  was tested. The history of every feature.

Project working notes, not needed to use the app: [docs/plan.md](docs/plan.md) (the build plan),
[docs/ideas.md](docs/ideas.md) (parked ideas), [state.md](state.md) and [CLAUDE.md](CLAUDE.md) (status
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

Copyright the project's owner. All rights reserved: this code is published for reference only and is
not licensed for reuse or redistribution.
