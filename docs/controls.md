# Controls

Every way to drive Foldscape: the mouse and trackpad in the picture, the toolbar, the menus and their
keys, the inspector's tabs and sections, the mixer and timeline strip, and the render dialogs. For a
first tour of the window, start with the [README](../README.md#using-it); for what the words mean
(sample, fold plane, distance estimate), see [how-it-works.md](how-it-works.md#terms).

## In the picture

Drags follow "grab the scene and move it".

| To do this | Do this |
|---|---|
| Orbit the camera around its target | Drag, or two-finger drag on a trackpad |
| Pan (slide the camera and its target sideways) | Right-drag, Shift-drag, or Shift + two-finger drag on a trackpad |
| Move closer or further | Pinch on a trackpad, or scroll on a mouse wheel (or enable **View → Navigation → Trackpad Scroll Zooms**) |
| Change the field of view | Option-scroll |
| Focus the lens on a spot (for depth of field) | Double-click it |
| Turn to a spot and orbit around it from now on | ⌘-double-click it |
| Swing the light the Light tab shows (in camera view space) | Option-drag (whatever **Move** says) |

Zooming in moves towards the surface under the pointer (with a small neighborhood fallback for lacy
fractal gaps) and scales step size by clearance to the nearest surface ahead so a tick near a front
edge slows smoothly instead of punching inside. Over open sky it moves towards the orbit target.
Trackpad gestures ignore momentum coasting so framing stops cleanly when fingers lift. Zooming out
backs away from the target and gently drifts an off-center target back toward the shape's middle.
Whenever the orbit target moves, a subtle center reticle flashes briefly and fades out. Only
⌘-double-click turns to face a spot and makes it the new orbit target. Double-click and
⌘-double-click show a brief HUD notice over open sky, and "Shader still preparing" while a new
shape's shader is being prepared (click again once the shape is drawn).

### The Move picker

The floating **Move** pill at the top center of the picture chooses what a plain drag moves. When
set to **Light** or **Fractal**, the active segment tints clearly (amber for Light with the active
light's name, teal for Fractal) and a subtle matching hairline border frames the viewport:

| Move | Drag | Shift-drag | Right-drag |
|---|---|---|---|
| **Camera** | orbits the camera | pans | pans |
| **Light** | swings the light the Light tab shows in camera view space (with a headlight shown, leaves the camera still and displays a HUD notice) | pans | pans |
| **Fractal** | turns the whole fractal about its middle | slides it | pans |

Scrolling, two-finger trackpad orbit/pan, pinch, Option-scroll and ⌘-double-click always act on the
camera; a plain double-click always sets the lens's focus. Option-drag swings the shown light in
camera view space under every setting (with a headlight shown, it shows a HUD notice instead of
moving the camera). A Light or Fractal drag and a focus double-click are one undo step each; camera
moves are never undone (unless one adds a timeline Camera key).

## Toolbar and viewport HUD

The window opens in **Darkroom** chrome (dark appearance so mineral colors and dark backdrops read accurately); choose **View → Follow System Appearance** to follow macOS Light/Dark mode instead. On narrow windows (`< 1050 pt` wide), opening the left Studio browser automatically closes the right Inspector (and vice versa) so the picture keeps room; wider windows allow both open side by side.

**Toolbar**, left to right:

| Item | What it does |
|---|---|
| **Studio**, **Mix**, **Edit**, **Animate** | Four distinct independent panel toggle pills: **Studio** (left 3-tab Studio Drawer, `⌥⌘B`), **Mix** (bottom A↔B Mixer bar, `⌥⌘M`), **Edit** (right-hand Inspector, `⌃⌘I`), and **Animate** (bottom Timeline strip, `⌃⌘T`). Each pill lights up when open, toggles only itself without closing other panels, and is remembered across launches. |
| **Viewport Quality** | A summary pill (`32 · Denoise`, `32 · Raw`, or the active debug view's name) that opens a popover of viewing-only controls (its heading says "Not saved with the scene"): **View** (Shaded or a debug view, ⌘1–⌘8), **Samples** (16 to 1024; 32 default, remembered across launches), **Aspect** with **Portrait** and Custom's two boxes (the [aspect lock](features/aspect-lock.md); remembered), **Guides** (a menu of checkmarks for the [composition guides](features/composition-guides.md), its title what is drawn now; remembered), **Preview** (`Auto`, `Full`, `720p`, `540p`, `360p`, `180p`; remembered), **Target fps** (`30`, `60`, `120 fps` adaptive floor in Auto mode; remembered), **MetalFX Denoise** (⌘D; fades out by 128 samples), and **HDR Highlights** (on HDR displays; never restarts the picture). |
| **Render…** | Opens the Render Final Image dialog (⌘R). |
| **Undo History** | Opens a collapsible chronological history popover (`⌥⌘Z`) listing every recorded edit since launch; click any row to jump directly to that state while keeping the popover open to compare live. |
| **Shortcuts & Gestures (`?`)** | Opens a quick-reference popover of viewport gestures, the number tile's and the bars' gestures, and keyboard shortcuts (⌘/). |

None of these are part of the scene: they aren't saved and aren't undone.

**Viewport HUD overlays:**

- **Top center:** the floating **Move** pill (**Camera / Light / Fractal**) paired beside the
  compact **Camera Memory Slots** (`[📷 1 2 3 4]`) capsule, stacked neatly below any active
  final-render or video-render progress strip (with transient HUD notices directly beneath). Click
  an empty slot (or Option-click / right-click) to save the current viewpoint; click a filled slot
  to recall it.
- **Bottom left:** in the Shaded view, a compact progress pill (`312 / 1024 samples · 18.4 ms per sample` while refining, `1024 samples · done · 18.4 ms per sample` when finished, or `preview (40 % size) · 12.5 ms per frame · 60 fps` while moving; shortened on compact windows under 1050 pt). In any debug view, a color-key legend naming the view and explaining its colors ([Rendering](features/rendering.md)).
- **Bottom right:** a **Mix / off-key note** when active, beside the translucent **Pin** pill (`⌘B`), which adds a snapshot and opens the collapsible bottom **Pins** filmstrip (once pins exist, a count toggle beside **Pin** shows or hides the strip in one click, or `⌥⌘P`).

## Keys

| Key | Does |
|---|---|
| Space | Play or pause the timeline (when no number box is being typed in) |
| Tab | Toggle **Clean Canvas** — hide or restore all docked panels and floating viewport HUD pills (when no number box, sheet, or popover is active) |
| 1 – 4 | Recall Camera Memory Slot 1–4 (when no number box is being typed in) |
| Return | In a number box: send the typed number |
| ⌘Z / ⇧⌘Z / ⌥⌘Z | Undo / Redo / Show or hide **Undo History** popover (Edit menu) |

Every other key is a menu command, below.

The window's title is the scene file's name ("Untitled" until saved), with the usual dot in the
close button while there are unsaved changes.

## Menus

### File

| Command | Key | What it does |
|---|---|---|
| New Scene | ⌘N | Reset the workspace (scene, camera, mixer, timeline, camera slots, and transient modes like Move/Solo/debug view) back to a clean Untitled default scene without closing the window, keeping session pins saved (and collapsing the Pins strip). Asks to save unsaved changes first; Undo still steps back if pressed by mistake. |
| Open… | ⌘O | Open a `.foldscape` scene (or an older `.json` one), or a PNG or HEIC final render made by Foldscape (its scene is inside). Asks to save unsaved changes first. A render's scene loads like a preset: it replaces A (or, with a timeline, goes where an edit at the cursor goes), keeps B, the timeline and camera slots, and Save then asks where to save. |
| Open Recent | | Recent scenes; Clear Menu empties the list. |
| (in Finder or the Dock) | | Double-clicking a `.foldscape` file, dropping one on the Dock icon or picking one from the Dock's recent list opens it in the window, after "Save changes?". |
| Save | ⌘S | Save the scene, mixer, timeline and camera slots to its file (asks for a name the first time). |
| Save As… | ⇧⌘S | Save under a new name. |
| Render Final Image… | ⌘R | The final render dialog ([below](#render-final-image)). Off while a render runs. |
| Render Video… | ⇧⌘R | The video dialog ([below](#render-video)). Off while a render runs or with no key on the timeline. |
| Close | ⌘W | Close the window, which quits the app through the same questions as Quit. Not available while a render runs. |

### Edit

Undo and Redo, with the name of what they undo ("Undo Change Scale"). One drag, one typed value,
one click, one Reset, one preset or one Open is one undo step. The camera is never undone: not its
moves in the picture, its tiles in the Camera tab, or its Reset. The exceptions are a camera change
that adds a Camera key on the timeline (Undo takes it back with the key) and a Mutate Shape or
Pick Shape Variation fallback that moved the camera (Undo restores shape and camera together).
While a number box is being typed in, Undo steps back through the typing instead. **Show / Hide Undo History** (`⌥⌘Z`) opens the toolbar's chronological history popover to jump to any recorded state in one click.

### Presets

| Command | What it does |
|---|---|
| (each built-in preset) | Load it: the whole scene (shape, placement, colors, light, ground, camera, lens, post). It replaces A (or, with a timeline, goes where an edit at the cursor goes) and keeps B, as one undo step. |
| (each saved preset) | The same, for presets you saved, listed below a line. |
| Save as Preset… | Save the picture as it is on screen as a preset, under a name you type. |
| Show Presets Folder | Open `~/Library/Application Support/Foldscape/Presets/` in Finder. |

### Studio

| Command | Key | What it does |
|---|---|---|
| Variations Grid | ⌥⌘V | Opens the Studio Drawer straight to the docked 3×3 **Vary** tab around the current scene (Shape, Surface, Colors, Finish or Light, by the inspector tab showing: Fractal and Transform are Shape, Color and Surface are what their Mutate bar's menu says, Surface, Colors or Finish; Gentle, Medium or Wild), auto-widening comfortably beside the canvas. |
| Pin Snapshot | ⌘B | Pins the current on-screen picture (mix included) to the collapsible bottom **Pins** strip for this session (opening the strip automatically). |
| Mutate Shape / Surface / Colors / Finish / Light | | Applies one scoped mutation at the current Mutate strength, as one undo step. Colors and Finish are Surface's two halves: each keeps what the other varies. |

### Mixer

| Command | Key | What it does |
|---|---|---|
| Keep Mix | ⌘K | Make the picture as it is now the current scene (A), with the mixer back at A. |
| Swap A and B | ⇧⌘K | Edit B: it becomes A. The picture stays the same. |
| Shuffle B | ⇧⌘B | Load a different preset or pinned snapshot into B (nudges Mix from 0 % to 50 % so a blend shows right away). |

### Timeline

| Command | Key | What it does |
|---|---|---|
| Play / Pause | ⌥Space (or Space) | Play from the cursor in real time (from the start when the cursor is at the end). Needs a key; off while a render runs. Touching an inspector slider pauses playback automatically at the shown frame. |
| Loop | | Start again at the end. |
| Smooth Camera Path | | The camera flows through the keys on a curve; off, it goes straight from key to key. |
| Auto-Key | | On (default): editing an animated track between keys inserts a new key at the cursor automatically. Off: edits between keys preview at the cursor without creating keys until you click Add Key (remembered across launches). |
| Custom Camera Preview | | Free-camera preview override: orbit, pan, or zoom freely—even while playing—without pausing or altering the animated Camera track. Never saved or exported. |
| Show Empty Lanes | | Off (default): hides lanes with no keys so active rows are taller. On: shows all five lanes (remembered across launches). |
| Show Curve Editor | | Off (default): shows key lanes. On: swaps the key-lanes area for the Spline Curve Editor plotting any numeric parameter over time (remembered across launches). |
| Quick Loops | | 1-click seamless loops (**Turntable 360°**, **4D Unfold 0°→360°**, **Color Flow 0→1**, **A↔B Ping-Pong** when Mixer B is loaded with at least one active track). The first three each write only their own track and can be layered together. |
| Close Loop | | Copies Key 1's settings of every keyed track to the end (`Length`) as one undo step and enables Loop. |
| Stretch Keys to Length | | Proportionally rescales all key timestamps so they span `0…Length` (one undo step). |
| Smooth Tangents | | Computes overshoot-free monotone cubic Bézier handles across the Curve Editor's active parameter keys (one undo step). |
| Init Keys [0,1] | | Adds missing keys at `0 s` and `Length` on the Curve Editor's active track using current values, preserving any middle keys (one undo step). |
| Add Key | ⌥⌘K | Store the scene as it is, camera included, as a key in every track at the cursor; on a mark only some tracks key, fill in the rest. |
| Duplicate Key | | Duplicate the selected key to a nearby time (up to 1 s later, halfway to the next key, or before when at the end) and select the copy. |
| Delete Key | ⌥⌘⌫ | Remove the selected key: a lane's or track's key when one was clicked, otherwise every track's key at the cursor. |
| Previous Key / Next Key | ⌘[ / ⌘] | Move the cursor to the nearest key before or after it; with none that way, to 0 seconds or the end. |
| Go to Start / Go to End | ⌥⌘← / ⌥⌘→ | Move the cursor to `0` seconds or the clip's end. |

### View

| Command | Key | What it does |
|---|---|---|
| Reset Camera | ⌘0 | Put the camera back where it starts. |
| Frame Shape | ⌘9 | Keep the viewing direction, orbit the shape's middle and fit the whole shape in the picture. |
| Get Out | ⇧⌘0 | Keep the direction, make the shape's middle the orbit target, and back out until no orbit can pass through the shape. |
| Meter Exposure | ⌘E | Set Exposure so the bright end of the picture in view lands just under white; one undo step. The same as **Meter** on the Post tab. |
| Camera Slots | ⌃⌘1–⌃⌘4 (Save) | Recall Slot 1–4 (also bare `1–4` in the window), Save Slot 1–4, or Clear All Slots (right-click a slot in the top HUD pill to clear one slot). Saved with `.foldscape` files without touching the fractal. |
| Aspect Ratio → Free, 1:1 … Custom, Portrait | | Hold the picture to a shape, with a dark matte around it; **Portrait** stands it upright ([Aspect lock](features/aspect-lock.md)). Remembered across launches. |
| Guides → Show Guides | ⌥⌘G | Hide or show the ticked [composition guides](features/composition-guides.md) without changing which are ticked. |
| Guides → Thirds, Golden Ratio, Diagonals, Center Cross, Lock Screen Clock, Reels Safe Area | | Tick the guides drawn over the picture, several at once. The last two need their own frame (the upright iPhone; an upright `9:16`) and are greyed out elsewhere. Never in a saved image or video. Remembered across launches. |
| Light Guide | ⌥⌘L | Draw the shown Local light over the picture while lights are worked on: its bulb, its aim and its beam ([Light Guide](features/light-guide.md)). On at first. Never in a saved image or video. Remembered across launches. |
| Navigation → Trackpad Scroll Zooms | | Off (default): trackpad two-finger drag orbits (Shift pans) and Pinch zooms without coasting. On: trackpad scroll zooms toward the pointer (remembered across launches). |
| Navigation → Invert Mouse Scroll Zoom | | Flip mouse scroll-wheel zoom direction (remembered across launches). |
| Shaded, Normals, Steps, Depth, Distance Estimate, Albedo, Motion, Material Mask | ⌘1–⌘8 | What the picture shows ([debug views](how-it-works.md#debug-views)). |
| Denoise | ⌘D | As in the Viewport Quality popover. |
| Show / Hide Studio Drawer | ⌥⌘B | The resizable left drawer (also the toolbar's **Studio** pill) with three tabs: **Presets** (Museum Specimens, Macros & Environments, and Your Presets with right-click Rename… and Delete), **Forms** (all twelve Platonic symmetries), and **Vary** (docked 3×3 Variations grid). |
| Show / Hide Mixer | ⌥⌘M | The standalone A↔B Mixer bar under the picture (also the toolbar's **Mix** pill). |
| Show / Hide Inspector | ⌃⌘I | The panel on the right (also the toolbar's **Edit** pill). |
| Show / Hide Timeline | ⌃⌘T | The standalone Timeline strip under the picture (also the toolbar's **Animate** pill). |
| Show / Hide Pins Strip | ⌥⌘P | Shows or hides the collapsible bottom **Pins** filmstrip without losing pinned snapshots. |
| Clean Canvas / Exit Clean Canvas | Tab (bare) | Hides every docked panel and floating viewport HUD pill for an unobstructed canvas, restoring your exact layout when pressed again (opening any panel manually exits Clean Canvas automatically). |
| Inspector Tab → Fractal / Transform / Color / Surface / Light / World / Camera / Post | ⌥⌘1–⌥⌘8 | Show that inspector tab (and the inspector, if hidden). |
| Show Only Animated Settings | | The inspector shows only the settings that change in the clip, as **Only Animated** in the footer under its sections. Off while nothing changes. |
| Follow System Appearance | | Off (default) uses Darkroom dark chrome; on follows macOS Light/Dark mode. |

### Help

| Command | Key | What it does |
|---|---|---|
| Shortcuts & Gestures | ⌘/ | Opens the quick-reference popover of viewport gestures and shortcuts. |

## Inspector

Eight tabs in two rows of four, from the object out to the finished picture (**Fractal**, **Transform**, **Color**, **Surface** over **Light**, **World**, **Camera**, **Post**), each a symbol above its name. Click a tab, or press ⌥⌘1–⌥⌘8 (the top row, then the bottom).

Each section's heading opens and closes it; which sections are open is remembered (while Show
Only Animated Settings is on, headings don't open or close and there's no Reset). Optional sections (**4D Slice**, **Detail Iterations**, **Backdrop**, **Fog**, **Ground**, and **Cut Face** while there is a cutout) carry an inline enable switch right in the heading (switching on expands the section; switching off collapses it), and collapsed sections show a short monochrome status pill only when active or modified from defaults. Each open setting section has a **Reset** link on the right (hidden while an optional section's header switch is off or while Show Only Animated Settings is on) that puts its settings back to their defaults, as one undo step (except Camera, which isn't undone unless it adds a timeline Camera key). Some Resets keep a part: Fog, Ground and Backdrop keep whether they show (Ground also its height), Sky Light keeps the lights, Palette, Color Mapping, Upward Tint, Finish, and Cut Face each reset only their own settings, and Lights resets the sun and removes the extra lights.

With a timeline, a section's heading also has **◀ ◆ ▶** while its track has keys: ◀ and ▶ go
to that track's key before or after the cursor and select it in the strip; a hollow ◆ adds a key
to that track at the cursor (filled, the cursor is on one). **Only Animated**, in a footer under the
sections while something changes in the clip, shows only the settings that change; a red dot
beside a tab's symbol says something on it does ([Timeline and video](features/timeline-and-video.md), How to use it).

The rows work the same everywhere:

- **Number tiles** (Fractal, Transform, and Color tabs; the other tabs follow through the
  inspector redesign): a small tile with the setting's name, the
  number, and a faint bar behind them filled up to where the value sits in its range. Three fit
  across the narrowest inspector.
  - **Drag sideways** anywhere on the tile: the value moves from where it is, with no jump at the
    press. 200 points of movement cross the whole range. Hold **Option** for ten times finer.
    The pointer hides the moment you press and stays where you pressed, so the edge of the
    screen never stops a drag, and comes back in the same place when you let go.
  - **Click** without moving to type an exact value, with the old one selected; Tab reaches the
    tile too. While typing, **Up** and **Down** nudge the value: a hundredth of the bar, and never
    less than 0.001 (**Shift** ten times more, **Option** ten times less); Iterations moves one
    whole step, ten with Shift. A number typed first is sent before the nudge. Return or a click
    elsewhere sends what was typed, and **Escape** drops it.
  - **Option-click** puts that one number back to its default; a neutral dot beside the name
    marks a value that isn't at it.
  - One drag, one nudge, one typed value and one reset are one undo step each.
- **Number rows:** one strip: a bar with the setting's name on it, and the number beside it.
  - **Drag the bar** to change the value. Resting bars stay in neutral graphite and take the accent
    tint on hover or drag; a subtle neutral dot beside the name marks a non-default value, and
    **double-clicking** the bar resets that single parameter to its default without jumping first.
    A click jumps to the pointer; the bar fills up to the value, and from zero for a value that goes both ways (a
    rotation, a position, Exposure), so its sign shows at a glance.
  - **Fine control:** while dragging, move the pointer above or below the bar and the value
    follows more slowly (half speed about 54 points away, a quarter at 114, never below a
    twentieth). Or hold **Option**: the press doesn't jump, and the drag is ten times finer, so a
    value can be nudged from where it is. The two combine.
  - **Click the number** to type an exact value (sent on Return or when you click elsewhere). The
    box may take more than the bar's range: a bar pinned at its end means the value is past it.
  - Not every bar is even. A **logarithmic** bar gives each power of ten the same travel
    (distances, sizes and ratios: Focus, Space Warp's Max Distance, the ground's Radius and Ripple size, Placement's
    Size, a grade's Gamma, the gradient's Repeat, a headlight's or a local light's Beam width). A **curved** bar starts
    at zero and spreads the small values out: its middle is a quarter of its top, or less on three steeper bars: a sixteenth for the Emission driver's Low and High, an eighth for Cut Face Emission and for the sun's and a directional light's Size (every light's
    Brightness, Sky Light's and Backdrop's Brightness, Emissive multiplier, a local light's
    Radius and Full at, a headlight's Distance, and a color swatch's
    Emission, 0–12). A headlight's Brightness bar ends at 4, the sun's,
    a directional light's, and a local light's at 8. Iterations moves in whole numbers.
  - One drag is one undo step (camera rows aren't undone, unless the change adds a timeline Camera key). The Tab key goes to the number, not
    the bar. A press on a bar first sends a number half-typed in any box.
  - The unit (°, %, ×, EV) sits after the number. A row that is off is dimmed.
  - The camera's Target and a light's Azimuth and Elevation are boxes only; Bounces is a stepper.
- **Color swatches:** click one for a color wheel (hue around, saturation from the middle out), a
  **Brightness** bar (Option-drag for fine) and boxes for exact hue, saturation and brightness.
  A light's swatch (the sun, an extra light, the headlight) also has a **Temperature** strip,
  2000 to 10000 K: drag it or type a number to give the light a lamp's color, candle orange
  at the low end, white at about 6500 K, shade blue at the high end. It keeps the color's
  brightness. A color that isn't a lamp's shows the nearest temperature after a `≈`.
- **Checkboxes and section switches** turn a feature on or off. **4D Slice**, **Detail Iterations**,
  **Fog**, **Ground** and **Cut Face** (while there is a cutout) use an inline switch on their section header; Menger, Box, Sphere and
  Mid-fold hide their numbers while off and keep them.
- **Tooltips:** rest the pointer on any row of any tab (its label or its control) for a sentence
  on what it does and which way to move it.

How the panel is built, how it was checked and why it is laid out this way:
[Inspector](features/inspector.md).

### Fractal tab

| Section | Settings |
|---|---|
| **Fractal** | **Symmetry** and **Form** menus side by side. Symmetry sets the mirrors: Tetrahedral, Octahedral or Icosahedral; it says Custom once a plane is rotated, offset or moved in Folds. Form puts the center on that symmetry's Vertex, Edge, Face or Truncated place (the menu names the solid each gives, e.g. "Vertex: Dodecahedron"; the button shows the short name); it says Custom once the center is moved off them, and is off under Custom mirrors. Picking a Symmetry keeps the Form (Vertex from Custom). Then Iterations (0–20: how many times the folds repeat; at 0 the tile reads "Base shape", the bare base shape), Scale (1–3: how much each iteration shrinks; off at 0 iterations), Center X, Y, Z (the point scaled about; off at scale 1 and at 0 iterations; a scrub moves it 0.005 a point and an arrow key 0.025), **Softness** (scrubbed over 0–0.3, typed 0–2, default 0: rounds sharp mirror creases into soft organic curves). Six number tiles in two rows. **Reset** leaves the mirrors and puts back Iterations, Scale and Softness, and Center to the Vertex form of the symmetry the mirrors have (the corner of the tetrahedron, cube or dodecahedron, at distance √3); with mirrors edited by hand (Symmetry says Custom) it leaves Center where it is. Center's dot and Option-click measure against that same form, so under Custom mirrors a Center tile has neither, and a symmetry picked with its Edge, Face or Truncated form shows Center as changed. |
| **Base Shape** | The shape that gets copied: Box, Beveled box, Cylinder, Ring, Slab or Sphere, then one row of number tiles with that shape's numbers. Box: Size, Rounding. Beveled box: Size, Bevel. Cylinder: Radius, Height, Rounding. Ring: Radius, Tube Radius. Slab: Size, Thickness, Rounding. Sphere: Radius. Size, Height and Thickness are half the shape's extent, measured from its middle; a ring's Radius runs to the middle of its tube. Rounding and Bevel scrub from 0 to where more would change nothing (the shape's smallest number, and 1 at most: they are typed 0–1); a larger typed or saved value is kept until edited. After Keep Mix part-way between two shapes, a **Morph %** tile shows how far ("towards Ring"): scrubbing it to 0 ends the morph on the first shape, to 100 on the second. |
| **Folds** | Three switches, each with its numbers beside it as tiles while it is on: **Menger** (conditional-Z mirror for Menger sponge cubes and open lattices; does nothing at Scale 1 or with Center Z at 0) with **Split** (0…1, default 0.5); **Box** with **Limit** (typed 0.05–4, scrubbed 0.25–2); **Sphere** with **Outer** (typed 0–4, scrubbed 0–2) and **Inner** (typed up to Outer, scrubbed 0–1; at Outer the fold does nothing). Box and Sphere are the Mandelbox's two folds. A number keeps its value while its fold is off, and when Detail Iterations uses the same fold a line says the number is shared. Collapsible **Mirror Planes** disclosure (collapsed by default, auto-opens when animated; its heading shows the counts, "3 planes · 5 passes"): **Passes** (1–5; icosahedral needs 5), **Add Plane** (2–7 planes), then per plane ↑ and ↓ arrows that move it one place earlier or later (the mirrors fold in order, so the shape changes; one undo step a move), a − to remove it and a row of tiles: Azimuth, Elevation and **Offset** (scrubbed −0.6…+0.6, typed −2…2: slides the mirror along its direction). The plane's direction as x, y, z is in its heading's tooltip. **Reset** puts back the mirrors, Passes and all three folds with their numbers (and lowers Fold Transforms' Split After if it is past the last of the planes put back). |
| **Detail Iterations** | Inline header switch (off by default): the first iterations run the main recipe and the rest a second, detail recipe. A line says how they divide ("3 main · 9 detail"; the collapsed heading shows it too); below 2 iterations the open section says "Needs 2 iterations or more: the first is always main." instead. **After** (`1…19`, default `3`: how many main iterations come first; kept when Iterations goes below it), **Mirrors** (`Use Main`, `Tetrahedral`, `Octahedral`, `Icosahedral` or `Cubic`), **Scale** (1–3, default 2.5), **Center** X, Y, Z (−2…2, default (1, 1, 1); dimmed at Scale 1), and independent **Menger**, **Box** and **Sphere** switches. Under them, the numbers of those that are on (**Split**, **Limit**, **Outer**, **Inner**): the same values Folds has, with a line naming the ones the main folds use too. Folds' Reset puts those back, not this section's. |

Folds and Detail Iterations start closed.

### Transform tab

| Section | Settings |
|---|---|
| **Fold Transforms** | The turns and shifts applied to every copy around its folding, each one row of X, Y, Z tiles (rotations scrubbed −45°…+45°, typed ±180°; shifts ±2), most used first. **After** (after the mirrors, before the copy shrinks): Rotation, Shift. **Rotation Step**: each iteration turns this much further than the one before. **Between**: the **Mid-fold** menu, **Off**, **Repeat all** (folds all planes twice with Rotation and Shift in between) or **Split planes** (splits the plane list at **Split After** `1…N−1` with Rotation and Shift between the two halves); its rows show while it is on and keep their values while off. **Before** (before the mirrors): Rotation, Shift. **Reset** puts back all four groups, Mid-fold with them. |
| **Space Warp** | Pre-iteration space deformations, as number tiles. One row: **Twist** (scrubs −90°…90° / typed ±360°), **Bend** (scrubs −45°…45° / typed ±180°) and the **Warp Axis** they turn about (`X`, `Y`, `Z`). **Sphere Inversion** checkbox with **Radius** beside it (scrubs 0.5…3.5 / typed 0.05…20, default 1.5) and **Center X, Y, Z** below (scrubs −3…3 / typed −20…20, default `(0, −2, 0)`), both shown while it is on. **Mirror Repeat**: three buttons, **X**, **Y** and **Z**, each repeating the fractal without end along its axis (any one, two or three; all off: no repetition), with **Spacing X, Y, Z** under them (scrubs 1…10 / typed 0.5…40, default 4; dimmed and kept while its axis is off). **Max Distance** (logarithmic, scrubs 10…200 / typed 5…1000, default 60) shows once, while Sphere Inversion or any axis is on, with a line saying it is shared when both are. |
| **4D Slice** | Extends the fractal into 4D `(x, y, z, w)` and shows a 3D slice through it. Inline header switch (off by default); when on, two rows of three number tiles: **Unfold** (bar 0°…360°, typed −3600°…3600°: unfolds inside-out while keeping full 3D symmetry; 0° → 360° makes a seamless 2-key loop), **Slice W** (bar −1.5…1.5, typed −4…4: moves the 3D slice along `w`), **Center W** (bar 0…2, typed 0…2, default 0.5; dimmed when Scale — and Detail Iterations' Scale, if it is on — is 1), and **Slice XW**, **Slice YW**, **Slice ZW** (bars 0°…360°, typed −3600°…3600°: tilt the 3D slice through 4D rotation planes). |
| **Cutout** | Cracks the finished fractal open without altering its folds or shading. Three buttons across the section pick **Off**, **Slice** or **Sphere**; each mode keeps its numbers while another is chosen. **Slice** (flat cutting plane): **Azimuth** (±180°, a typed angle wraps round) and **Elevation** (±90°), then **Offset** (scrubs −2…2 / typed −20…20) beside **Face Camera** (aims the cut at the view, keeping Offset) and **Flip Side** (the same plane, the other half kept). **Sphere** (concave cavity scoop): **Center X, Y, Z** (scrubs −2…2 / typed −20…20), then **Radius** (scrubs 0…2.5 / typed 0…30) beside **Scoop Front** and **To Origin** (both keep Radius). In either mode **Edit Cut Face in Surface →** opens Surface → Cut Face. |
| **Placement** | Where the whole fractal stands in the world, without changing its shape, as three rows of number tiles: **Position X, Y, Z** (±5; no bar: a scrub moves it 0.01 a point, an arrow key 0.05), **Rotation X, Y, Z** (±180°), **Size** (0.25×–4×, logarithmic: 0.5× to 1× is as long a scrub as 1× to 2×). Move: Fractal does the same with a drag. |

All five start closed.

### Color tab

| Section | Settings |
|---|---|
| **Palette** | Full-width direct-manipulation gradient ramp (`2–8` stops; also a **Photo Palette Drop** target: drop any image onto it to extract an Oklab-balanced 3D palette; loops in Wrap mode, runs end-to-end in Clamp mode). **Click the bar** to insert a stop (sampled from the ramp); **drag a stop pin sideways** to move it (`0–100%`, Option-drag for fine control, crosses neighbors cleanly); **drag a pin downward off the bar** to remove it (down to 2 stops); **click a pin** to edit color, exact **Position** (`0–100%`), **Emission** (0–12 curved bar / typed up to 100; glowing pins show a sun badge), swap left/right, duplicate, or remove (right-click pins for the same actions, or the bar for Distribute Stops Evenly, Reset Midpoints, or Reverse Gradient). **Midpoint diamonds** above the bar widen or narrow each band (`5–95%`, Option-drag fine, double-click to reset to `50%`). Below the ramp: **Curve** (`Smooth` / `Linear` / `Step`), **Reverse** (flips active stops, positions, midpoints, and paired emissions), **Tune** (toggles inline Oklab LCH **Hue**, **Sat**, and **Light** tiles plus Reset directly below the ramp), the **eyedropper** button (while on, the pointer over the picture shows as a tick on the ramp where that surface gets its color; click to add a stop there or light up the one already there, Shift-click always adds, Escape or the button again switches it off; drags still move the camera), and stop count (`5/8`). Above the ramp, a **histogram** shows how much of the fractal in view each part of the ramp colors (in Clamp mode, an orange bar at an end counts the surface below Min or above Max). **Resting the pointer on a stop pin** lights up on the fractal the part that stop colors and dims the rest. **Reset** resets gradient colors, count, stop positions, midpoints, curve, and stop emissions. |
| **Palette Library** | Collapsible **3 × 8** grid of 24 curated 3D-native Oklab palettes (**Essentials**: `Graphite`, `Blue Hour`, `Carmine`, plus five mood families), with **Harmonize** (1-click harmonious palette), **From Photo…** and **Colors only** in its header (on: a tile, Harmonize or a photo replaces the colors alone and keeps stop glow, the color Source, the Curve, the Material Mask, and the stops' places when the palette has as many stops; the tiles then carry no badges; remembered between launches). Each tile shows a live mini ramp and its name, a top-left badge if it also sets glow (`☀`) or metallic veins (`✦`, a Material Mask), and an accent outline + top-right checkmark when its colors match the scene. Clicking a tile applies it and enables arrow-key stepping (`←`/`→`/`↑`/`↓`) through neighbors; a fixed-height name strip under the grid shows the full name, family, and any extra settings on hover without restarting the render. The **My Palettes** menu beside Colors only saves the gradient as a palette of your own (**Save Current Gradient…**: colors, stop places, midpoints, Curve and stop glow); saved palettes show in rows above the grid in every scene, and each has **Rename…**, **Replace with Current Gradient…** and **Move to Trash…** in the menu and on a right-click of its tile. **Show Palettes Folder** opens the folder of palette files. |
| **Color Mapping** | **Source** menu tile (Orbit, Cavity, Creases, Curvature, Rim, Strata, Radial, or Veining; Mixed part-way through a crossfade) beside **Range** (**Wrap** or **Clamp**), over a pair of number tiles: **Repeat** (`0.1–10`, logarithmic) and **Offset** (`0–1`) in Wrap mode, or **Min** and **Max** (bar `0–1.5` / typed `−2…4`; set Max below Min to invert) in Clamp mode. **Reset** puts mapping back to Orbit / Wrap / Repeat 1 / Offset 0 while keeping the palette. |
| **Upward Tint** | Starts collapsed (default **Slope amount** `0`; shows a status pill such as `45%` while collapsed when active). **Slope amount** tile (`0–1`, how much of the top color covers upward-facing surfaces like snow); once above 0, **Top color** swatch tile and **Slope angle** tile (`1°–90°`) appear underneath. **Reset** puts Upward Tint back to defaults. |

### Surface tab

| Section | Settings |
|---|---|
| **Material** | Seven named materials as buttons, highlighted when the settings match: **Chalk**, **Glazed Ceramic**, **Velvet**, **Metal**, **Coated Metal**, **Wax**, and **Glass** as **Clear** or **Frosted**. Each keeps the colors and the texture and sets Roughness, Metal, Coat, Coat roughness, Sheen, Glass and Subsurface, clears Backlight, and switches the Material Mask and any Roughness, Metal or Coat pattern of its own off (keeping Emission). **Metal Colors** menu: **Gold**, **Copper**, **Brushed Steel**, which also set a 2-stop metallic gradient with no top tint. One undo step each. No Reset: Undo reverses a pick. |
| **Finish** | **Roughness** (0–1): 1 is matte, like chalk; lower gives a shine with highlights, sharper towards 0 (polished, mirroring the sky and the shape). **Metal** (0–1): 0 is stone, plastic or paint, a colorless shine over the color; 1 is metal, whose reflections take the surface color. **Coat** (0–1, default 0): a clear glossy layer over the surface, like lacquer or glaze; the color under it comes out darker and richer. **Coat roughness** (0–1, default 0.1): how sharp the coat's reflections are, apart from the surface's own Roughness; greyed out while nothing has a coat. **Sheen** (0–1, default 0): energy-conserving velvet / mineral grazing sheen; shows **Sheen width** (`0–1`) and **Sheen color** when above 0. **Glitter smoothing** (0–1, default 0): calms the sparkle of a shiny surface whose detail is finer than a pixel, so it settles in fewer samples; higher is calmer, and a little darker and softer. Greyed out when nothing in use shines and there is no coat. |
| **Texture** | Starts closed. Micro-bump on one row: **Pattern** (**Grain**, **Pores**, **Strata**, **Grooves**), **Amount** (0–2, default 0: procedural micro-surface normal perturbation; above 1 exaggerates it) and **Size** (logarithmic `0.005–2.0`). Each pattern has a starting Size (Grain `0.025`, Pores `0.05`, Strata `0.08`, Grooves `0.5`), which Size follows from pattern to pattern until it is changed. The pattern and size are kept while Amount is 0. |
| **Light Through** | Starts closed. Three amounts, each showing its own tiles beneath it when above 0. **Backlight** (0–1, default 0): thin-edge backlighting for coral, jade, and wax; **Depth** (logarithmic `0.01–1.0`) and **Color**. **Glass** (0–1, default 0): refractive glass / crystal transmission through the solid, none on full metal; **IOR** (`1.0–2.5`, default `1.5`) and **Absorption depth** (logarithmic `0.02–5.0`, default `1.0`). **Subsurface** (0–1, default 0): multi-bounce volumetric subsurface scattering for wax, marble, jade, or opal, less with Metal and none on full metal; **Depth** (logarithmic `0.01–1.0`, default `0.15`), **Directionality** (`0–0.9`, default `0`: how straight light keeps going inside the solid, so thin parts glow with a light behind them; in cloudy glass, a haze that scatters forward) and **Color**. |
| **Material Mask** | Starts closed. A second, accent finish inside a band of a pattern. **Source** (`Off` or one of the eight structural drivers) and, while on, the **Show mask** checkbox (the Material Mask view: base black, accent white; never saved or rendered out). **Band**: the **band bar** (a histogram of the pattern's values in view with the band drawn on it: drag the band to slide it, an edge to move that edge, or press off the band to bring it to the pointer) and its **eyedropper** button (while on, a click on the fractal centers the band on the value there; Escape switches it off), then **Position**, **Band width** (`0–1` bars) and **Feather** (`0–0.5` bar; `0` is a sharp edge). **Accent**: **Roughness**, **Metal**, **Coat** (`0–1`), **Micro-bump** (`0–2`), **Tint** (`0–1`) and **Tint color**. **Own Pattern** (a group, closed at first): three menus (**Roughness**, **Metal**, **Coat**), each `Off` or one of the eight structural drivers; turning one on shows **Min** / **Max** beside it (`0–1.5` bar / `−2…4` typed; `Max < Min` inverts) and **Low** / **High** (`0–1`) beneath, and that value then ignores the mask. |
| **Emission** | Starts closed. **Source** (`Off` or one of the eight structural drivers) and **Glow color**; with a source chosen, **Where**: **Min** / **Max** (as for a driver), and **Brightness**: **Low** / **High** (curved `0–12` with extra room for 0–0.1, typed `0–100`; High starts at `0.025`). With a source chosen, says the glow is muted while Light → Global's Emissive multiplier is 0. |
| **Cut Face** | Starts closed. While Transform → Cutout is Off: one row with **Set Up Cutout →**, which opens Transform → Cutout. With Slice or Sphere on, an inline header switch (off: a note and the link) overrides the exposed cross-section with **Color** and **Color mix** (`0` keeps interior bands for banded agates; `1` paints a solid geode core), **Roughness** (default `0.15`), **Metal** and **Coat**, and **Emission** (curved `0–12`, typed `0–100`); beneath them **Edit Cutout in Transform →**. |

### Light tab

| Section | Settings |
|---|---|
| **Lights** | The **Light Stack**: a row each for the **Sun**, the extra lights (**Local 1**, **Light 2**: up to three besides the sun, the headlight among them), the **Headlight**, the **Sky** and **Emissive** (glowing surfaces). A row has **On** (off, a light gives nothing, the sun's halo goes out too, and it keeps its settings, which are saved with the scene; **Sky** off is the picture at Sky Light's Brightness 0, black where the sky is the backdrop too, and **Emissive** off the one at Emissive multiplier 0, each number kept), **S** for Solo, a dot in the light's color, its name and its brightness. Click a light's name to show its settings below; **Sky** opens Sky Light and **Emissive** opens Global. With no headlight in the scene its row is dimmed and a click adds one (a gentle light at the camera), switched on. **−** removes the light shown, **+** adds a local bulb (opposite the sun, at least 15° up, a third as bright, or brightness 1 if the sun is off; as far from the shape's middle as the camera, Fall-off 0). |
| | **S** (Solo): click to see that row alone, with the other lights, the sky, the separate backdrop and surface emission dark and the fog off, until **S** is clicked again; one row at a time. A row that is switched off is shown as if on; Sky alone keeps the fog and the backdrop; Emissive alone shows glowing surfaces against black. A notice on the picture names the soloed row and has **End**. Nothing is changed or saved, and a render never sees it (the light ball reflects Solo too). |
| | The **light ball** is shaded live by every active directional and local light, headlight fill, and the sky tint as the camera sees the scene. A solid dot lights the side you see; a hollow ring shines from behind; a local bulb adds a subtle outer halo around its dot or ring. A headlight is a diamond in the middle. The light shown has a white ring. Click a dot to show its light, drag it to move it, click elsewhere on the ball to move the shown light there, and click **Front** or **Rim** directly under the ball (or double-click a dot) to flip it front to back. |
| | The light's name (where it shines from). The rows of a light that is switched off are dimmed and can still be set. A headlight removed with **−** comes back with the settings it had until the app quits, another scene or preset is opened, or the Lights section's Reset. Under the light's first tiles, its Brightness in stops (each stop a doubling; 0 stops is brightness 1) with **½** and **×2** to halve or double it. |
| | The light's settings, on number tiles. Extra lights: **Kind** (**Local · Directional** segmented picker for non-headlight lights; read-only **Headlight** text for the headlight). Every light: **Brightness** and **Color** (its editor has a **Temperature** strip, 2000–10000 K, as a second way to set the color), with **Size** (softer shadows; curved bar 0–90°) for the sun and a directional light or **Fall-off** for a local light and a headlight. Local adds **Distance** (how far the bulb is from the spot it aims at, the shape's center until the light is aimed, in world units; changing it slides the bulb along the line to the spot; no bar: a scrub moves it one percent of its value a point; typed 0–100000), **Radius** (bulb radius in world units; 0 crisp point, curved bar 0–2, typed to 10000), **Full at** (how far from the bulb a surface gets the full Brightness; 2 for a new bulb, curved bar 0–15, typed 0.000001–1000; dimmed at Fall-off 0), **Placement** (**Fixed · Turns · Travels**: fixed in the world, turning with the camera's orbit around the shape's center, or travelling with the camera like a lamp on an arm, which keeps its place in the picture, its size and its fall-off through orbit, tilt, pan and zoom; switching doesn't move the light), **Place at Camera** (drops the bulb at the current camera position and makes it Fixed) and, while Placement is Turns or Travels, **Leave It Here** (makes the bulb Fixed where it is now, with its size, fall-off and aim, so the camera can move on without it); its Fall-off is 0 constant, 1 physical inverse-square around the Full at distance. Local also has the headlight's **Beam width** and **Soft edge**, about the way from the bulb to its aim (360, a new bulb's, shines every way), with **Aim Here** (points the beam at the point the camera orbits) and **Aim at Center** (back at the shape's center, or at the point the camera looks at for a bulb that travels; dimmed while the aim is already there); neither moves the bulb, and its Distance, Azimuth and Elevation are counted from the aim, so the light ball, a drag in the picture and the angle tiles swing the bulb round the spot it lights; Place at Camera also points the beam where the camera looks. Every light but a headlight has the **In picture** row, three switches of which one is on at a time: while one is on, a click on the surface in the picture acts on the light shown (drags still do what Move says; Escape or a second press switches it off). **Aim** (local) points the beam at the clicked spot; **Place** (local) stands the bulb off the surface there at its Distance (a bulb still aimed at the center starts a tenth of the way to the camera), aimed at the spot and Fixed; a tool the light doesn't take is dimmed; **Highlight** (the sun, directional, local) moves the light so its reflection toward the camera lands on the spot. With **Travels**, Distance, Radius and Full at count in camera distances, the bulb standing around the point the camera looks at until it is aimed elsewhere (1 is as far as the camera is; Radius and Full at have bars 0–1 and 0–4) and Azimuth and Elevation are the picture's own (azimuth 0 behind the camera, 90 the picture's right). Headlight adds **Distance** (how far ahead of the camera it is carried, as a share of the way to the point the camera orbits; 0 is at the camera), **Size** (the bulb's width seen from the camera, for softer shadows; dimmed at Distance 0), **Leave It Here** (it becomes a Fixed local light where it is, with the same bulb, fall-off and beam, shining the way the camera looks; the picture doesn't change), **Beam width** (the cone's angle about the camera's view: a spot when narrow, 360 shines every way) and **Soft edge** (0 a hard-edged circle, 1 fading from the middle; dimmed at 360); its Fall-off is 0 near and far alike, 1 a real lamp that fades with distance. The sun, a directional and a local light end with **Azimuth** and **Elevation** tiles (a scrub covers −180° to 180° and −90° to 90°; a typed azimuth wraps round); the sun and a directional light then have **Follows camera** (turns with the camera, so the picture stays lit from the same side; azimuth 0 is then behind the camera), a local light its **Placement**. |
| **Mood** | Above Lights. Six camera-relative studio, outdoor and macro moods (**Pure Black**, **Charcoal**, **Rim Lit**, **Golden Hour**, **Macro Softbox**, **Backlit Coral**) set the sun (switched on), extra lights, sky (switched on) brightness and colors (with Sky Light's Below amount back at 0), and halo together in one undo step (keeping Fog, Bounces and a headlight as it is; a separate backdrop is switched off, with a notice saying so, unless World → Backdrop's **Keep when applying a Mood** is ticked). **Macro Softbox** and **Backlit Coral** put their main light on a Local bulb that travels with the camera; Backlit Coral shows a notice pointing to Surface → Light Through → Subsurface when the shape has none. **Warm / Neutral / Cool** set only the sun and sky colors together. No Reset: Undo takes a pick back. |
| **Sky Light** | The sky's **On** box is on its row of the Light Stack, above; this section's Reset switches it back on, as Global's does Emissive's. **Brightness**, **Horizon** and **Zenith** colors; the Brightness in stops with **½** and **×2**; **Below amount** (0–1, default 0: how far the sky under the horizon is taken to the **Below** color, so less light comes from underneath; 0 is the sky as it was) and **Below** (black by default; dimmed while the amount is 0); **Halo** (the glow around the sun; 0 is off) and **Halo size** (dimmed while Halo is 0). |
| **Global** | **Bounces** (1–8: how many surfaces a light path may touch; 1 is direct light only, each step up adds one more bounce off other surfaces) and **Emissive multiplier** (curved bar 0–8, typed 0–20, default 1: scales all glowing surfaces together; 0 mutes all surface emission), with its value in stops and **½** and **×2**. |

### World tab

| Section | Settings |
|---|---|
| **Backdrop** | Starts closed. A switch in the heading (off by default: the backdrop is the sky). On: **Shape** (**Vertical**: a fade from the Horizon color below to the Zenith color above; **Radial**: a soft pool of light behind the shape), **Brightness**, and the **Horizon** and **Zenith** colors (a radial backdrop's **Edge** and **Center**) for what camera rays and fog see, while the sky still lights the shape and its reflections; for a radial backdrop, **Pool size** (default 0.35; bar 0.1–2, typed 0.05–4: how far from its middle the pool is half way to the Edge color, as a share of the picture's height); **Match Sky** copies the sky's brightness and colors into the backdrop as it is now and makes a Radial backdrop Vertical, and the backdrop stays separate. On or off: **Keep when applying a Mood** (unticked at first, remembered by the app, not saved in a scene) makes a Light → Mood leave a separate backdrop as it is, and **Edit Sky Light →** opens Light → Sky Light. Reset puts the brightness, colors, shape and pool size back and leaves the switch. |
| **Fog** | Inline header switch (starts closed): far things fade into the visible background's color. Three rows of tiles: **Distance** (how far away things are half hidden; a tile without a bar, 1 % of its value a point, 0.01–1000), **Start** (default 0; bar 0–2, typed to 10: how far in front of the camera the fog begins, in camera distances, so 1 is the orbit target and everything nearer stays clear) and **Hug ground** (0: even everywhere; higher: thick at the ground's height, thinning above); the **Scale with camera** checkbox (off by default: on, Distance and Hug ground count in camera distances instead of world units, so the haze holds as the camera zooms in; switching rewrites both numbers so the picture stays); **Light shafts** (`0–1`, default 0: volumetric scattering from the sun and extra lights casting 3D god rays and backlit haze planes) and **Directionality** (`−0.8…0.95`, default 0.6: forward-scattered sunbeams toward 0.95, even mist at 0, back-scattering below 0; dimmed while Light shafts is 0); **Tint amount** (`0–1`, default 0: how far the fog takes a color of its own instead of the background's, so it shows against a black backdrop), **Tint** (that color) and **Tint brightness** (default 1; bar 0–2, typed to 10), both dimmed while the amount is 0. |
| **Ground** | Inline header switch (starts closed): a level ground under the fractal, catching its shadows, seen from above only. Switching it on puts it at the shape's lowest point. Rows of tiles: six recipe chips (**Matte Stone**, **Obsidian**, **Still Water**, **Rippled Water**, **Mirror**, **Dark Mirror**: each sets Color, Roughness, Metal and Ripples in one undo step and keeps where the ground is, and shows selected while the ground has its values; hidden while Show Only Animated Settings is on); **Height** (a tile without a bar, 0.01 a point, ±20) beside **Touch Shape** (put it at the lowest point again); **Shape** (Endless or Disc) beside the disc's **Radius** and **Edge fade** (0–1: the share of the radius over which the rim fades into the backdrop; 0 is a hard edge; both dimmed for an endless ground); **Color**, **Roughness** (0–1: 1 is matte; lower gives a shine, a mirror at 0) and **Metal** (0–1: 0 reflects without color, most at a low angle, like stone or water; 1 is a metal, its reflection tinted by the color); **Ripples** (how steep the waves are; 0 is flat) beside **Ripple size** (the longest waves' length; dimmed while Ripples is 0); and, once Ripples is above 0, **Pattern** (Waves run along Wind direction, Rings spread from under the fractal, Choppy drifts downwind) over **Wind direction** (`−180°…180°`; dimmed for Rings) and **Water drift** (wave cycles, keyframeable on the Timeline for animated water). |

### Camera tab

| Section | Settings |
|---|---|
| **Camera** | Three rows of number tiles: **Field of view** and **Distance** (no bar; a drag moves it 1 % of its value a point); **Yaw** and **Pitch**; **Target X, Y, Z** (what the camera orbits; no bar, and a drag moves it by a share of the camera's distance). Under them, **Position** (read only). Reset puts the camera back where it starts. Camera changes are never undone (unless one adds a timeline Camera key). |
| **Lens** | Number tiles: **Aperture** (0 = everything sharp; as a percentage of the focus distance) and **Focus** (as a multiple of the camera's distance), with the distance it gives under them (Focus at); then **Bokeh** (Circle or 5–9 blades) and **Bokeh angle** (`0°–360°`), which dim while they do nothing (Aperture 0; for the angle, Circle too). Double-click the picture to focus there. A link opens Post with its **Optics** section open, where Lens distortion, Chromatic aberration, Depth aberration and Vignette are. |

### Post tab

| Section | Settings |
|---|---|
| **Tone** | Number tiles: **Exposure** (EV) and **Tone map** (AgX, ACES, Filmic, Uchimura), and **Meter**: one press sets Exposure so the bright end of the picture lands just under white (also View → Meter Exposure, ⌘E). |
| **Grade** | A **Channel** switch (All / R / G / B), then **Lift**, **Gamma** and **Gain** tiles for that channel. |
| **Tone Curve** | Closed at first. A **Channel** switch (All / R / G / B), the 5-point interactive curve graph, then **Blacks**, **Shadows**, **Midtones**, **Highlights** and **Whites** tiles. Its collapsed heading says Active while a curve bends. |
| **Bloom** | **Bloom** (0–2 curved bar), **Threshold** and **Radius** in one row; the last two dim while Bloom is 0. |
| **Optics** | **Lens distortion** (`−0.5` pincushion to `+0.5` barrel) and **Vignette**, then **Chromatic aberration** and **Depth aberration** (both in %). |
| **Grain** | **Grain** (%). |

Each section has its own Reset. Post changes never restart the picture.

## Mixer and timeline strip

The **Mixer** (`⌥⌘M`, **Mix** pill) and **Timeline** (`⌃⌘T`, **Animate** pill) are independent bottom bars under the picture (below the collapsible **Pins** strip when pins are open). Either can be toggled on or off independently without affecting other panels.

**Mixer bar** (wraps onto two lines on compact windows):

| Control | What it does |
|---|---|
| **B** menu | What B holds: Current Scene (a copy of A as it is now), any preset, any pinned snapshot, or Empty. |
| **Shuffle B** | Loads a different preset or pinned snapshot into B (⇧⌘B), nudging Mix from 0 % to 50 % when Mix was at 0 %. |
| **A**, the **Mix** bar, **B** and the % number | Off while B is empty. Click or drag the bar (Option-drag for fine, double-click for 0 %), or click the number to type. How far the picture blends from A to B: shape, colors, light (with fog) and ground. Camera, placement, lens and post stay A's, so mixing never moves the view. The inspector keeps editing A, and a note on the picture says it is showing a mix. |
| **Keep Mix** | As Mixer → Keep Mix (⌘K). |
| **Swap** | As Mixer → Swap A and B (⇧⌘K). Greyed out while every track's weight is 0 %. |
| **Tracks** | Shows or hides a second line with a weight for each part B carries: **Shape**, **Surface**, **Lights** (the sun and extra lights) and **Sky** (sky, halo, bounces, fog and ground), 0–100 %, all 100 % to start. Each weight is a number tile (drag sideways, Option for fine, click to type, Option-click for 100 %). A part moves its weight's share of the Mix bar: Shape at 0 % gives B's colors and light on A's shape. Its tiles are off while B is empty. Whether the line shows is remembered, not saved. |

The mixer works with no keys or on a key: between keys and while playing, the picture is the timeline's alone.

**Timeline:** a fixed-height transport bar, a fixed-height contextual key bar (so selecting a key never shifts the viewport), and a full-width ruler with **All keys** plus active lanes underneath.

| Control | What it does |
|---|---|
| ⏮ ◀ ▶/❚❚ ▶ ⏭ | Standard transport cluster: Go to Start (`⌥⌘←`), Previous Key (`⌘[`), Play/Pause (`Space`), Next Key (`⌘]`), and Go to End (`⌥⌘→`). |
| Time box | Where the cursor is, in seconds; type to move it. |
| Loop, Smooth camera, **Custom Camera**, **Curves** | As in the Timeline menu. Custom Camera lets you orbit freely during playback without pausing or modifying the animated Camera track (with a teal `Custom Camera · animated camera preserved` banner and a **Return** button over the picture). **Curves** swaps the key lanes for the Spline Curve Editor. |
| **Auto-Key** | Red-dot toggle (on by default): controls whether edits to keyed tracks between keys auto-insert keyframes or stay as a temporary preview until you click **Add Key** (or **Discard**). |
| **Quick Loops** menu | 1-click **Turntable 360°**, **4D Unfold 0°→360°**, **Color Flow 0→1**, and **A↔B Ping-Pong** (when Mixer B is loaded with at least one active track), plus **Close Loop (Copy Key 1 to End)** and **Stretch Keys to Length**. |
| Length & **Export Video…** | How long the animation runs, in seconds, and a direct button to open Render Video (`⇧⌘R`). |
| Contextual key bar | When a key is selected (and paused): shows its row badge (`Key`, `Camera key`, …), **Time** box, **Easing** (`Steady`, `Ease`, `Hold`), **Reset Handles** (only when the key has custom cubic Bézier handles), **Turns** (only on a Camera, Shape-lane with a Placement key, or Placement key with a later key in that track), **Duplicate**, **Delete** (`⌥⌘⌫`), **Discard** (when unkeyed preview tweaks exist on other tracks), and **Add Missing Tracks** if the moment is partial. Off a key: shows **Add Key** (plus **Discard** when Auto-Key is off with unkeyed preview tweaks) and a short status hint. |
| **Spline Curve Editor** (when **Curves** is on) | Parameter picker (**Animated** parameters listed first, then **All Parameters** grouped by track), **Smooth Tangents**, and **Init Keys [0,1]** beside a zoomable value-vs-time graph. Drag key dots horizontally (time) and vertically (value; hold `Shift` to lock one axis, `Option` to disable time snap), drag cubic Bézier handle knobs on non-flat, non-Hold segments to reshape timing, right-click a key dot for easing / **Reset Custom Handles** / **Duplicate Key** / **Delete Key**, or double-click the canvas to insert a key. |
| Ruler | Click or drag anywhere on it to move the cursor; it snaps to keys (hold Option to place it freely). Pinch to zoom; zoomed in, scroll sideways to move along the clip. |
| Zoom icons (over the lane names) | Magnifier − zooms out, magnifier + zooms in (each step doubles how much a second gets, up to 1000 points a second), the two-way arrow (Zoom to Fit) shows the whole clip. |
| **All keys** row & lane menu | One mark wherever any track has a key; it acts on every track's key at that time. The chevron hides or shows the lanes; the **+** menu adds a key to any hidden empty lane or toggles **Show Empty Lanes**. |
| **Camera, Shape, Surface, Light, Look** rows | Empty lanes are hidden by default so active rows are taller (`24 pt`). A mark acts on that lane's keys only. **+** keys that lane at the cursor; right-click the name for **Clear *name* Lane**. The chevron beside Shape, Light and Look opens the lane into one row per track (Placement and Shape; Lights and Sky; Lens and Post), remembered across launches. |
| Key marks | Click to select one (it takes the accent color and the cursor goes to it). Drag to retime it (snaps to half seconds, the cursor and, on a lane or track row, other keys; hold Option to place freely). Right-click for its easing, Full Turns to Next Key (Camera and Shape lanes, Placement rows), **Duplicate Key**, and **Delete Key**. The mark's shape is its easing: a diamond for Steady, an hourglass for Ease, a circle for Hold. A hollow mark changes nothing from its track's key before. Hover one briefly (~0.2 s) for a floating thumbnail preview card and what it changes against its track's key before (`Yaw -126° → -66°`). Clicking a lane's or track's key opens its inspector tab (Look, Lens and Post open Camera). |

While the cursor is on a key, the inspector tints the rows that key changes; a red dot left of a
row marks a setting that changes somewhere in the clip. A section heading shows the marks of
everything in it, and ◀ ◆ ▶ to step through its track's keys ([Inspector](#inspector)).

With **Auto-Key** on, editing the scene while the cursor is off a key adds a key there, in that setting's track only; a
track with no keys takes the edit everywhere instead. With **Auto-Key** off, edits to keyed tracks between keys preview at the cursor without creating keys until you click **Add Key** (or **Discard** / scrub away). A note on the picture reflects the active mode. A camera move
that adds a Camera key (off a key, or on a mark without one) is the one camera change Undo takes back.

## Render dialogs

While a render runs the Dock icon shows its progress, and a notification says when it has finished
or failed (not after Cancel, or a video you stopped).

### Render Final Image

File → Render Final Image… (⌘R). The dialog shows the size, the estimated time (from a short
trial render: "measuring time…" for a moment) and the memory it needs.

| Setting | Choices |
|---|---|
| Size | Window size, Window × 2, × 3, × 4; HD (1920 × 1080), 4K (3840 × 2160), 8K (7680 × 4320), or under an aspect lock up to three sizes of the locked shape; the destinations (iPhone Wallpaper 1320 × 2868, Instagram Portrait 1080 × 1350, Instagram Grid 1080 × 1440, Reels 1080 × 1920, MacBook 3456 × 2160, Ultrawide 3440 × 1440), each among the locked shape's sizes when the lock has its shape; Custom (width × height, 16 to 16384 pixels a side). [Final render](features/final-render.md), "Sizes that follow the aspect lock" |
| Samples | 32 to 2048 (default 128; 256–1024 looks cleaner on emissive cavities or a wide-open lens). Below 128 it notes the result will be a little grainy: final renders are never denoised. |
| Adaptive sampling | On by default. Stops shooting samples on clean backdrop and flat areas while keeping full samples on noisy crevices, metals, and out-of-focus edges (the estimate reads `up to about …` while on). Uncheck for fixed uniform sampling. |
| Format | PNG, PNG 16-bit, HDR (HEIC), OpenEXR |

**Render…** asks where to save, suggesting a dated name (the scene file's name, or "Foldscape 2026-12-01 at 19.42.07.png" before the scene is saved). The
window stays usable while it runs. A strip at the top of the picture shows progress, with
**Stop & Save** (finish the sample under way and save what's done) and **Cancel** (stop without
saving); when done, **Show in Finder** and **×** to close the strip. If the file couldn't be
written, the strip offers **Save as PNG 16-bit…**.

### Render Video

File → Render Video… (⇧⌘R). Renders the timeline frame by frame. Its time estimate comes from a
short trial render of frames spread over the chosen seconds ([Timeline and video](features/timeline-and-video.md)).

| Setting | Choices |
|---|---|
| Size | Window size, Window × 2; 720p (1280 × 720), HD (1920 × 1080, the default), 4K, or under an aspect lock three sizes of the locked shape (Window size is then the default unless the locked shape is `16:9`, whose sizes include HD); the same destinations as Render Final Image; Custom; **Draft: half size** for a quick look |
| Frame rate | 24, 25, 30 (default) or 60 fps |
| Samples | 8 to 512 (default 32; 8, 12 and 16 are drafts) |
| Adaptive sampling | On by default (active above 16 samples). Stops shooting samples on clean backdrop and flat areas while keeping full samples on noisy crevices, metals, and out-of-focus edges. |
| Seconds | From … to … (typing the timeline's length means "to the end") |
| Format | PNG sequence, PNG 16-bit sequence, H.264 movie, HEVC 10-bit movie, ProRes 422 HQ movie; for movies, **Keep frames** keeps the PNG frames after the movie is made. Render… is off when a side is over 4096 pixels for H.264 or 8192 for HEVC |

**Render…** asks for a folder (sequences) or a movie file (its frames go in a folder beside it,
"clip.mp4" → "clip frames"). If that folder already holds frames, it offers **Resume**, **Make
Movie** (all frames done, movie formats) or **Render All Again** (with Cancel); frames from another video ask before **Replace**;
too little disk space asks before **Render Anyway**. The strip shows progress, with **Stop After
Frame** and **Stop Now**; finished frames stay, and rendering the same video again resumes. While the
movie is being made from the frames, the strip has a single **Stop** (the frames stay; render the same
movie again to make it).

## Questions the app asks

| When | Choices |
|---|---|
| New Scene, Open, Quit or closing the window with unsaved changes | **Save** (Return), Cancel (Escape), Don't Save |
| Quit while a final render runs | **Keep Rendering**, Save What’s Done and Quit, Quit Without Saving |
| Quit while a video renders | **Keep Rendering**, Finish This Frame and Quit, Quit Now |
| Quit while a movie is being made | **Keep Making Movie**, Quit Now |
| Quit when the last final render's file couldn't be written | **Cancel** (then save it from the strip), Quit Without Saving |
| Launch after a crash, when unsaved changes were backed up | **Restore**, Don't Restore |
| Save as Preset… under an existing user preset's name | **Cancel**, Replace |
| Delete a user preset under Your Presets | **Move to Trash**, Cancel |

The bold choice is the default (Return).
