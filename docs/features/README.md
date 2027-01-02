# Features

<!-- template:start intro -->
One page per feature. Every page has the same sections (copy [_template.md](_template.md)):

- **What it does**, with a picture or an example where one helps
- **How to use it**: a short walk-through
- **How it works**: the idea, in a few paragraphs
- **Files**: where the code is, and the tests that guard it
- **Known limits**: what it doesn't do, and what isn't verified
- **Decisions**: the choices a later change could undo by mistake, each with its reason and the
  step that made it

For the terms and how the code is laid out, see [how-it-works.md](../how-it-works.md).
<!-- template:end intro -->

In Foldscape: every row and key is in [controls.md](../controls.md), the maths behind "How it
works" is in [math.md](../math.md), and the terms (KIFS, distance estimate, sample, …) are in
[how-it-works.md](../how-it-works.md).

## The pages

| Page | Covers |
|---|---|
| [Shape](shape.md) | the fractal itself: iterations, scale, center, symmetry and fold planes, base shapes, transforms, the megastructure options |
| [Placement](placement.md) | where the whole fractal stands in the world: position, turn, size, dragging it |
| [Surface](surface.md) | what the surface is made of: gradient coloring with 8 structural drivers, top color, emission; Roughness, Metal, clear coat, Material Mask, Cut Face |
| [Lights](lights.md) | the sun and up to three extra lights (local bulbs, directional lights, or a headlight at the camera), each with an On switch, the light ball, Follows camera, a bulb that travels with the camera, Solo |
| [Sky and fog](sky-and-fog.md) | the sky, the sun's halo, fog |
| [Ground](ground.md) | the ground plane: endless or a disc, Touch Shape; matte or shiny, up to a mirror; ripples |
| [Camera](camera.md) | orbiting, zooming towards the pointer, double-clicks, Frame Shape, Get Out |
| [Aspect lock](aspect-lock.md) | holding the picture to a shape (`16:9`, `4:5`, an iPhone screen, Custom) with a matte around it |
| [Light Guide](light-guide.md) | the shown Local light drawn over the picture: its bulb's circle, a line to its aim, a cross on the aim and a narrowed beam's ring |
| [Composition guides](composition-guides.md) | lines over the picture to compose by (thirds, golden ratio, diagonals, center cross) and what an iPhone's Lock Screen or the Reels app covers |
| [Lens and post](lens-and-post.md) | depth of field, exposure and tone mapping, grade, grain, HDR |
| [Rendering](rendering.md) | how the window picture builds up: samples, the denoiser, the smaller preview while moving |
| [Final render](final-render.md) | saving a still image |
| [Visual hunting studio](studio.md) | Resizable 3-tab Studio Drawer (Presets, Forms, docked 3×3 Vary grid), collapsible bottom Pins strip, Scoped Mutate, shortcuts popover |
| [Mixer](mixer.md) | blending two scenes |
| [Timeline and video](timeline-and-video.md) | keyframes and making movies |
| [Files and presets](files-and-presets.md) | scene files, presets, undo, the crash backup |
| [Releases](releases.md) | the notarized download: how a release is built, signed and published |
| [Inspector](inspector.md) | the settings panel itself: its tabs, rows and slider, and why it is laid out as it is |
| [Control channel](control-channel.md) | optional `--control` UNIX-domain socket and `scripts/control.sh` for driving a live window and capturing screenshots |

The debug views (Normals, Steps, Depth, …) are described with pictures in
[how-it-works.md](../how-it-works.md#debug-views).
