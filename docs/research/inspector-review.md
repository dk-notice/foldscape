# Inspector design review

Design notes for Batch E ([finished.md](../finished.md), Steps 68a to 73-4), 2026-12-23–24.
The [current inspector](../features/inspector.md) and [control list](../controls.md#inspector)
describe the shipping UI. This review records the owner's choices and Lumen's trials. The
walkthrough started at `51ce418`. The handoff was checked against `e99bcd3`.

**Start here.** The navigation and all nine Shape sections have had a first review.
Use **Chosen** for the design direction and **Open** for questions to settle in the relevant
step proposal. A check describes how to judge a change. The layout studies have yet to be
tested with native macOS controls. Keep Step 68a behavior-neutral.

**Settled in Step 68b (2026-12-25).** The shared number gesture and the Reset rule, tried on
Fractal at 280 pt: [inspector.md](../features/inspector.md), "Decisions". Scroll to nudge was
left out; Reset leaves Center alone under mirrors edited by hand (owner).

**Settled in Step 68c (2026-12-25).** The six tabs, with existing sections moved whole and
none redesigned: [inspector.md](../features/inspector.md), "Decisions". Fog and Ground are on
World and the Sky section stays whole on Light, so the backdrop's move to World is Step 71's.
Shape's sections are in UI-012's order. The dots sit beside the symbols, Only Animated is a
footer, and the minimum width stays 280 pt (owner, from pictures at 280, 300, 310 and 420 pt).
The integration check: ⌥⌘1–6; Mutate on Shape, Surface and Light; the Mixer untouched; a
timeline key opens the tab of what it changes; the control channel's `tab` takes `world` and
`post`, and no section or control was renamed.

**Settled in Step 69a-1 (2026-12-25).** The Fractal and Base Shape layout (UI-013, UI-014,
UI-016, UI-017): [inspector.md](../features/inspector.md), "Decisions". Symmetry and Form are
two menus; the Form button shows the short name and says Custom off a named place; Base Shape
shows the chosen primitive's tiles; Rounding and Bevel scrub to their effective limit and keep
a stored excess; a morph has a Morph % tile (owner). The tiles show stored half-sizes, with
no half-height conversion (owner). The range trials (UI-005 to UI-008, UI-015) are Step 69a-2; the
Sphere primitive was built in Step 69d (2026-12-26), drawn as a fully rounded box:
[shape.md](../features/shape.md), "Decisions".

**Settled in Step 69a-2 (2026-12-25).** The Fractal range trials (UI-005 to UI-008, UI-015),
from render sheets on the Fractal Dodecahedron and Brain Coral:
[inspector.md](../features/inspector.md), "Decisions". Iterations 0 reads "Base shape", and
Scale and Center dim there; Scale keeps its speed and gains the hint; Center keeps ±2 and
scrubs four times finer; Smoothness is named Softness and scrubs straight over 0 to 0.3, a
fourth bar added to the two the trial named.

**Settled in Step 69b-1 (2026-12-25).** The Folds, Fold Transforms and Detail Iterations
layout (UI-018 to UI-022, but for reordering the planes, built in Step 69b-2 as arrow
buttons: below, "3. Folds"):
[inspector.md](../features/inspector.md), "Decisions". Passes is in the Mirror Planes
disclosure, whose heading shows both counts; a section's Reset follows what it shows; a shared
number carries a line under it ("Split is shared with Detail") where the tile's own label had
no room for the words; the count is a line in the open section and the collapsed heading's
pill; the detail mirrors read Use Main and Cubic.

**Settled in Step 69c (2026-12-25).** The Space Warp, 4D Slice, Cutout and Placement layout
(UI-023 to UI-026): [inspector.md](../features/inspector.md), "Decisions". Mirror Repeat's
buttons leave the saved mode and flags as they were; Cutout's selector is three buttons, the
system's segmented control not stretching; Position has a tile without a bar (owner). The link
back from Surface → Cut Face is Step 70's.

**Settled in Step 71-1 (2026-12-27).** The Light walkthrough, on the tab as it stood, and the
layout built from it: [inspector.md](../features/inspector.md), "Decisions". Five sections on
tiles: Mood, Lights, Sky Light, Backdrop, Global. Three choices (recommended, owner OK'd):
Azimuth and Elevation are always-visible tiles, not a collapsed Angles group; Halo stays
under Sky Light, since its keys are on the Sky track; Bounces and Emissive multiplier are a
section of their own named Global. The backdrop is a section with its switch in the heading
and stays on Light until Step 71-2 moves it to World with Match Sky and Keep backdrop. The
owner raised nothing else about the tab. Not judged yet in the app: the layout by eye, and
the tiles under the mouse ([hand-checks.md](../hand-checks.md)).

**Settled in Step 71-2 (2026-12-27).** The World walkthrough, on the tab as it stood (two
sections, Fog and Ground, on full-width bars), and the layout built from it:
[inspector.md](../features/inspector.md), "Decisions". Three sections on tiles: Backdrop
(from Light), Fog, Ground, with the ripple rows inside Ground and not a Water section of their
own. Three choices (recommended, owner OK'd): Match Sky copies the sky into the backdrop and
leaves it separate, the switch already being the way to relink; Keep backdrop is a checkbox,
Keep when applying a Mood, off at first and remembered by the app; the layout as proposed.
The owner raised nothing else about the tab. Not judged yet in the app: the layout by eye,
the tiles under the mouse, and the two guessed drag speeds
([hand-checks.md](../hand-checks.md)).

**Settled in Step 72-1 (2026-12-27).** The Camera walkthrough, on the tab as it stood (Field
of view over a collapsed Coordinates group, and Lens, on full-width bars), and the layout built
from it: [inspector.md](../features/inspector.md), "Decisions". Two sections on tiles. One
choice (recommended, owner OK'd): the camera's Distance, Yaw, Pitch and Target are
always-visible tiles, which reopens the 2026-12-19 choice to keep them collapsed, made when
they were bars. The owner raised nothing else about the tab. Not judged yet in the app: the
layout by eye, the tiles under the mouse, and Target's guessed drag speed
([hand-checks.md](../hand-checks.md)).

**Settled in Step 72-2 (2026-12-27).** The Post walkthrough, on the tab as it stood (one
section of full-width bars under one Reset, the four lens effects and Grain between Bloom and the
Grade, Threshold and Radius appearing with Bloom), and the layout built from it:
[lens-and-post.md](../features/lens-and-post.md), "Decisions". Six sections on tiles. The
split into sections with a Reset each: recommended, owner OK'd. Two choices the owner made
against or with the recommendation: the color work comes first (Tone, Grade, Tone Curve,
then Bloom, Optics, Grain; the recommendation was the old top-to-bottom order), and Grain
has a section of its own. The owner raised nothing else about the tab. Not judged yet in the
app: the layout by eye and the tiles under the mouse ([hand-checks.md](../hand-checks.md)).

**Settled in Step 73-1 (2026-12-28).** The walkthrough of the rest of the window, as it
stood: the Studio Drawer (Presets, Forms, Vary), the Pins strip, the Mixer, the Timeline with
its lanes and Curve Editor, the menu bar, the two render dialogs, and the Shortcuts, Viewport
Quality and Undo History popovers. It was read from window pictures taken through the control
channel and from the control channel's list of the menus; open menus, tooltips, right-click
menus and the Mixer's Tracks line were not pictured. Nothing was built. It came after the
eight tabs were built, so the rest of the window was judged on the real number tile and tabs
and not on sketches (recommended, owner OK'd, 2026-12-24). Every choice below:
recommended, owner OK'd.
- **Studio Drawer and Pins: no change.** They hold no numbers and already match the tabs.
- **Mixer: the A–B amount on the app's own bar, the weights on tiles** (Step 73-2). The A–B
  amount is a system slider beside a plain percent box (the only other system slider drawn is
  Brightness in the color swatch's popover); it becomes the app's own bar and number, so
  Option gives fine control as it does elsewhere. The Tracks line's four weights (Shape,
  Surface, Lights, Sky), on the app's older full-width bars, become number tiles. The control channel gets a command that shows
  and hides the Tracks line, which it could not open. **Built in Step 73-2**, with Brightness
  in the color swatch's popover on the same bar (recommended, owner OK'd, 2026-12-28) and the
  command also setting weights ([mixer.md](../features/mixer.md), Decisions).
- **Timeline: the layout stays.** Time, Length, a key's Time and Turns stay typed boxes: they
  sit in a one-line bar where a tile doesn't fit, and the ruler is already the drag. The Curve
  Editor and the ruler get one shared time scale, with nothing changing on screen (built in
  Step 73-4, where one thing did change: the Curve Editor's small ticks took the ruler's opacity).
  The timeline extras (behaviors, modulation, oscillators: [ideas.md](../ideas.md),
  "Timeline lanes, later") are new features and stay parked.
- **Menus: a small tidy** (Step 73-3). The five show/hide items for the panels go together in
  View (the Studio Drawer's and the Pins strip's are under Studio today), and the eight tab
  items move into a submenu of View, keeping their shortcuts. The items macOS adds itself
  are left alone. **Built in Step 73-3**; the submenu is **Inspector Tab**.
- **Dialogs and export: no change now.** Both render dialogs are standard macOS forms and
  match each other; Steps 74 and 75 redo their size rows, so anything else waits for them.
- **Popovers: two wording fixes** (Step 73-3). Shortcuts & Gestures still describes the old
  bars ("Drag bar", "Drag away vertically") and misses the tile's Option-click reset and the Up/Down nudge
  it has while its number is open for typing. Viewport Quality's "Not saved" becomes "Not saved with the scene".
  **Built in Step 73-3**, with a line for the bars left (Mix and a color swatch's).
- **A one-line description under each section heading: not built.** Every row has hover text,
  and a line under each heading costs height at the inspector's narrowest, 280 pt.

**Next discussion.** The Surface order (UI-027) and the
[Surface trials and mask proposals](surface-review.md) (UI-030–034) were gone through on
2026-12-26, and Color and Surface are built (the Step 70 rows in
[finished.md](../finished.md)). Light had its walkthrough in Step 71-1, World in Step 71-2, Camera in Step 72-1 and Post in Step 72-2 (above).
The rest of the window (Studio, Mixer, Timeline, menus, dialogs and export) had its walkthrough
in Step 73-1 (above). Nothing in the window is left to walk through; what Steps 73-2 to 73-4
built from it is in [finished.md](../finished.md).

## How the inspector should feel

**Chosen (owner, 2026-12-23).** Watch the main preview while dragging a control. Every movement
should update the picture. Keep the existing discovery tools and deep Undo history. Avoid
repeating mini previews and comparison controls down every section.

### UI-010 and UI-011 · Navigation

**Chosen (recommended, owner OK'd, 2026-12-23).** One fixed row across the top, with a symbol
above each visible name, in this order. The last column is a proposed division of the controls.

| Tab | Artist's question | Proposed contents |
| --- | --- | --- |
| Shape | What am I building? | Fractal, primitive, folds, transforms, warps, cuts and placement |
| Surface | What is it made of? | Palette, mapping, material, drivers, emission and cut face |
| Light | How is it lit? | Moods, sun, halo, extra lights, sky illumination, global emission and bounces |
| World | What surrounds it? | Backdrop, fog, shafts, ground, water and wind |
| Camera | How do I photograph it? | Framing, lens, focus, aperture and bokeh |
| Post | How do I finish the picture? | Exposure, tone mapping, curves, grading, bloom and other image effects |

**Replaced by eight tabs in two rows** (owner, 2026-12-26):
[Surface review](surface-review.md#start-with-eight-tabs), built in Step 70a
([Inspector](../features/inspector.md), Decisions). The six tabs below are what Step 68c built.

**Built in Step 68c**, with the dots beside the symbols, Only Animated in a footer while a
clip has animated settings, and the minimum width kept at 280 pt. Keyboard access to the tabs
themselves (Full Keyboard Access) waits in [hand-checks.md](../hand-checks.md).

**Built in Step 71-2:** a Match Sky action in World with a link to the single sky lighting
editor, and a notice when a mood relinks the backdrop. **Still open:** Ask someone to ripple the water, change just the background,
dim all glowing surfaces and lift the shadows after rendering.

**Integration check (done in Step 68c; the outcome is under "Settled in Step 68c" above).**
Existing document keys and animation tracks stay independent of where controls appear: a later
tab step keeps that.

### UI-022 · Put related controls together

**Chosen for now (recommended, owner OK'd, 2026-12-24).** Keep the switch visible and in place.
Reveal its settings beside it or directly below it. Hide them when off and retain their values.
If two active features edit the same value, show synchronized editors labeled **Shared with
Main** and **Shared with Detail**. Use one stored value, one animation target and one undo step.

Today Detail Menger can reveal Menger Split in a collapsed Fold Planes section. Try this with
Folds closed. Apply the same rule to Box Limit and the Sphere radii.

| Main fold | Detail fold in an enabled schedule | Where its value appears in the ordinary view |
| --- | --- | --- |
| Off | Off | Neither section |
| On | Off | Folds |
| Off | On | Detail Iterations |
| On | On | Both, with the shared labels |

Change Split from either section, undo once and check both fields. Also check the animated-only
view can still find keyed settings when an effect is off.

## UI-012 · Shape order

**Chosen (recommended, owner OK'd, 2026-12-23).** Keep this order. The right column traces
the existing controls into the new sections.

| Order | Section | Current source |
| --- | --- | --- |
| 1 | Fractal | Fractal plus the Symmetry menu and its form choices from Fold Planes |
| 2 | Base Shape | Base Shape |
| 3 | Folds | Planes, passes and Menger from Fold Planes, plus Box & Sphere |
| 4 | Fold Transforms | Pre-transform, Mid-fold from Fold Planes, Post-transform |
| 5 | Detail Iterations | Hybrid Schedule |
| 6 | Space Warp | Space Warp |
| 7 | 4D Slice | 4D Slice |
| 8 | Cutout | Cutout, with cut face material staying in Surface |
| 9 | Placement | Placement of the finished object |

**Open.** Start with Fractal and Base Shape open. Try concise active summaries on the other
seven headers and keep Mutate Shape as a tab action. Decide how remembered disclosure states
and section resets should follow controls that move.

### 1. Fractal · UI-013 and UI-014

**Chosen (recommended, owner OK'd, 2026-12-24).** Put Symmetry and Form side by side.
**Chosen (owner, 2026-12-24).** Follow the menus with two rows of three scrubbable numbers
as shown below. Keep exact entry. **Drop the Symmetry Triangle.** The revised layout omits
Reach. The earlier XY pad with a separate Z slider was an exploration.
**Chosen (recommended, owner OK'd, 2026-12-24).** Give each scrubbable number tile a subtle
background range-fill bar (so compact 3-across fields still show where a value sits in its
drag range) and first-class per-field reset (`⌥`-click).

```text
Symmetry ▾                  Form ▾
Iterations        Scale     Softness
Center X          Center Y  Center Z
```

**Open.** Offer Vertex, Edge, Face and Truncated with the matching solid names. Show Custom
when the center no longer matches a form. Keep symmetry selection, its planes, pass count and
center coherent. Check “Truncated icosahedron (football)” at 280 pt. Preserve the
distinction between editing a center and editing a mirror.

Try dragging anywhere in a field relative to its starting value, with no jump on press.
Option-drag gives ten times finer control. Click to type. Iterations takes whole steps and
arrow keys. Sweep Scale back and forth once, release, then edit Center Y and Softness in
separate drags. Three Undos should restore each choice in reverse. Check cancellation, typed
entry, reset, keyboard focus and keyframe indicators on each compact field.

#### UI-005 through UI-009 and UI-015 · Ranges and Reset

These were the values and tuning trials before Step 69a-2, which settled them (above). The reference scene is Fractal
Dodecahedron. Slider travel and typed limits are separate. Preserve exact input and saved
values while tuning how much movement a drag produces.

| ID | Control and example | Slider travel | Typed limits | Trial |
| --- | --- | --- | --- | --- |
| UI-005 | Iterations 12 | 0–20 | 0–20 | Label 0 as Base shape. Compare 1, 3, 8, 12 and 20 in a close-up. At zero, check Radial color before disabling anything. |
| UI-006 | Scale 2.75 | 1–3 | 1–3 | Try the hint “At 2, each copy is half the size.” At 1, Center dims. Check fine adjustment from 1.75 to 1.85 in Brain Coral. |
| UI-007, UI-015 | Center (0.618, 0, 1.618) | ±2 per axis | ±2 per axis | Keep signed travel for now. Nudge Y by 0.025 near zero without moving X or Z. Try Y = −0.1, 0 and +0.1. |
| UI-008 | Smoothness 0, proposed Softness | 0–0.6, curved | 0–2 | Compare midpoint 0.15 with 0.075. Check fine rounding and dramatic melting on both presets. |

**Evidence (Lumen, 2026-12-23).** In 400 × 250 studies at 20 samples, the Dodecahedron opened
into lace at slightly negative Y. It looked nearly solid by Smoothness 0.6 while Brain Coral
kept streaks. The original 84 gallery stills included five at zero iterations and two at 20.
Of the 79 with folds, 30 used positive softness and the highest was about 0.166. The Drifting
Ward reached Y = 2. The tests describe one artist's scenes and cameras.

**UI-009 · Chosen (recommended, owner OK'd, 2026-12-24).** In Brain Coral, Fractal Reset
after setting Scale to 1.9 restored 2.75 and changed Center from (1, 1, 1) to the dodecahedron
defaults while leaving planes put. With Symmetry inside Fractal, `Fractal → Reset` resets
Iterations, Scale and Softness and restores Center to the **active symmetry's default form**
instead of hardcoding the dodecahedron's center; `⌥`-click on a scrubbable field resets one
number at a time. Preserve protection against resetting hidden filtered rows.

### 2. Base Shape · UI-016 and UI-017

**Chosen (recommended, owner OK'd, 2026-12-24).** Keep the five existing primitives, add
**Sphere**, then show just the selected primitive's numbers in one row below the menu.

| Primitive | Fields |
| --- | --- |
| Box | Size, Rounding |
| Beveled Box | Size, Bevel |
| Cylinder | Radius, Height, Rounding |
| Ring | Radius, Tube Radius |
| Slab | Size, Thickness, Rounding |
| Sphere | Radius |

Sphere here is a new primitive. Sphere fold, Sphere Inversion and a spherical Cutout each
have a different job. *Marquee* used a box with Size and Rounding both 0.16. Keep old scenes
intact. Check the full radius range, cylinder half-height conversion, morph note, Mixer,
animation and file round trips.

**Chosen (recommended, owner OK'd, 2026-12-24).** Limit Rounding scrubbing to the current
effective range. The renderer caps it at the smallest half-dimension. Today the bar reaches
0.5 and typing reaches 1. *Undertow* stores slab Thickness 0.051 and Rounding 0.17.
Opening it, animating thickness or resizing must preserve the stored rounding until edited.
Try indicating the excess and starting the first downward drag from the effective limit.
Check Bevel separately before applying the same rule.

### 3. Folds · UI-018 and UI-019

**Chosen (recommended, owner OK'd, 2026-12-24).** Include drag reordering of mirror planes
on the redesign list. Order affects the result. Make one move one undo step. Check indexed
animation curves, custom symmetry, the split between groups and Mixer blends.

**Built in Step 69b-2 as arrow buttons, not a drag** (recommended, owner OK'd, 2026-12-25):
[inspector.md](../features/inspector.md), "Decisions". What the checks found: a curve goes by
a plane's place in the list ([timeline-and-video.md](../features/timeline-and-video.md), Known
limits); a moved built-in symmetry reads Custom; Split After keeps its number; a blend now
takes the nearer end's order ([mixer.md](../features/mixer.md), "Decisions").

**Open.** Try a Mirror Planes disclosure with count and integer Passes (1–5). Keep automatic
passes on symmetry selection. Keep 2–7 planes with Add and Remove, one Azimuth / Elevation /
Offset row per plane and read-only XYZ normals in help. Passes repeat the mirror sequence
within an iteration.

**Confirmed (owner, 2026-12-24).** Menger reveals Split. The six Between numbers and Split
After belong to Mid-fold. Keep them in Fold Transforms. Switching Menger off leaves them alone.

**Chosen (recommended, owner OK'd, 2026-12-24).** Use independent Menger, Box and Sphere
switches in Folds and drop the combined Box & Sphere master switch (which currently re-enables
both after switching off a single active fold). Apply UI-022 to Split, Limit and Inner / Outer
Radius. Explain ineffective settings in existing help or status space, including Menger at
Scale 1 or Center Z 0 and equal Sphere radii. Check main and detail independently.

### 4. Fold Transforms · UI-020

**Chosen (recommended, owner OK'd, 2026-12-24).** Each item below is one scrubbable X/Y/Z
row. Keep degrees on angles. Order the high-impact groups first—**After** and **Rotation
Step**, then **Between** (Mid-fold), then **Before** (which was zero across all 84 gallery
stills in UI-029). There are five vector rows with Mid-fold off and seven with it on.

| Group | Rows | Visibility |
| --- | --- | --- |
| After | Rotation, Shift | Always |
| Rotation Step | Per-iteration Rotation Step | Always |
| Between | Rotation, Shift | Keep Mid-fold visible. Reveal both rows for Repeat All or Split Planes. Only Split Planes adds Split After. |
| Before | Rotation, Shift | Always |

Try the Megastructure's Between shift. Turn Mid-fold off and back on. Preserve the rotation
and shift. Placement stays separate from all transforms applied during an iteration.

### 5. Detail Iterations · UI-021 and UI-022

**Open layout.** Keep the enable switch and Reset. Show a live count in the header. Try
After (integer), Mirrors and Scale on row one, Center X/Y/Z on row two and independent
Menger, Box and Sphere switches on row three. Use the agreed local disclosure rule in UI-022.

After counts completed main iterations. With 12 total and After 3, display **3 main · 9 detail**.
Lower the total to 3 and show **3 main · 0 detail** while preserving After. At zero or one
iteration, explain that two are needed. The total stays fixed. Try *Ommatidia* (3 + 11)
and *Ember Pump* (6 + 8).

Proposed **Use Main** reuses planes, passes and Mid-fold. Detail scale, center and fold
switches remain independent. Other mirror choices have their own planes and omit Between.
Try shortening Cubic (abs) to Cubic. Check all three fields at 280 pt.

### 6. Space Warp · UI-023

**Chosen (recommended, owner OK'd, 2026-12-24).** Keep these groups in order so revealing
one effect never separates the other switch from its settings.

1. **Twist, Bend, Warp Axis** stay together at the top. They share one axis menu.
2. **Sphere Inversion** shows Radius on its switch row and Center X/Y/Z directly below.
3. **Mirror Repeat** shows independent X, Y and Z buttons with aligned spacing fields beneath
   (no separate `Off / Mirror` row: all three axes off means Repeat is off; toggling any axis
   enables Mirror Repeat on that axis, **recommended, owner OK'd, 2026-12-24**). Dim an
   inactive axis's spacing and retain its value across off/on.

**Chosen (owner, 2026-12-24).** Allow any one, two or three repeat axes. Toggling Z must
leave X and Y alone. Keep their values across off/on.

**Chosen (recommended, owner OK'd, 2026-12-24).** Show **Max Distance** once below the groups
when inversion is enabled or at least one axis repeats. Mark it shared when both are active.
It limits ray travel in repeated scenes and some inversions. It leaves the spacing alone.

Try all eight axis selections and all four inversion/repeat combinations. Check Radius 1.5,
Center (0, −2, 0), Spacing (10, 7.174, 10) and Max Distance 200 at 280 pt. Turn either effect
off and check the shared limit remains when the other needs it.

| Existing control | Slider travel | Typed limits |
| --- | --- | --- |
| Twist / Bend in degrees per unit | ±90 / ±45 | ±360 / ±180 |
| Inversion Radius / Center | 0.5–3.5 / ±3 | 0.05–20 / ±20 |
| Spacing / Max Distance | 1–10 / 10–200 logarithmic | 0.5–40 / 5–1000 |

### 7. 4D Slice · UI-024

**Chosen (recommended, owner OK'd, 2026-12-24).** Two rows of three scrubbable numbers when
enabled. Suggested order follows the inspector. Row one holds Unfold, Slice W and Center W.
Row two holds Slice XW, Slice YW and Slice ZW. Keep degrees on the four angles.

### 8. Cutout · UI-025

**Chosen (recommended, owner OK'd, 2026-12-24).** Keep **Face Camera** and **Flip Side**
visible in Slice mode. Face Camera keeps the offset. Flip Side reverses both the normal and
the offset sign. Flip twice at a nonzero offset to check the same plane returns.

**Open.** Try a full-width Off / Slice / Sphere selector with no separate Mode label. Off
shows just the selector. Keep both active modes the same height and preserve edits across
mode switches. Test the buttons at 280 pt.

| Mode | First row | Second row |
| --- | --- | --- |
| Slice | Azimuth, Elevation | Offset, Face Camera, Flip Side |
| Sphere | Center X/Y/Z | Radius, Scoop Front, To Origin |

Both sphere actions should preserve Radius. Try 1.75, then To Origin and switch modes.
Keep cut face material in Surface, and include an **Edit Cut Face Material →** jump link in
active Slice and Sphere modes (**recommended, owner OK'd, 2026-12-24**), mirroring Surface →
Cut Face's link back to Shape → Cutout. Current Offset and Center travel is ±2 with ±20 typed.
Radius travels 0–2.5 with 0–30 typed. Azimuth wraps at ±180° and Elevation stops at ±90°.

### 9. Placement · UI-026

**Chosen (recommended, owner OK'd, 2026-12-24).** Keep all seven values, section Reset and
viewport manipulation. Use three rows of scrubbable numbers. Position X/Y/Z (±5) comes first,
then Rotation X/Y/Z (±180°), replacing “Turn about.” Give Size a full-width multiplier
(0.25×–4×) on the third row. Keep the logarithmic response. A drag from 0.5× to
1× should travel as far as 1× to 2×. Check viewport edits update the fields. Placement Reset
must leave the camera and folds alone.

### UI-029 · Which controls earn their space?

**Open (Lumen, 2026-12-24).** The first review counted 84 main stills from the first twelve
[Lumen galleries](https://dk-notice.github.io/lumen/#collections) and 20 built-in presets.
Counts miss exploration and animation. No removal was approved.

- *Fingerprints* uses Box alone and *Undertow in Silver* uses Sphere alone. *Fossil Reliquary*
  uses both. The later nine studies in *The Hollow Measure* and *Borrowed Time* all use both
  main folds at 12–15 iterations. Keep the question about the master switch separate from
  the artistic value of the folds.
- All nine earlier gallery scenes using Mid-fold used Repeat All and a shift. With one pass
  and zero Between transforms, Split Planes can leave geometry unchanged. Check crease color
  too. Try a hint pointing to Between.
- Before rotation and shift were zero in the gallery sample. After rotation appeared in 58
  folded scenes and Rotation Step in 31. Keep the agreed layout until reviewed.
- Of ten gallery stills using detail, four used Detail Menger and none used Detail Box or
  Detail Sphere. Try a close-up before deciding. Only *The Escapement* used 4D Slice in the
  original sample, yet it has a distinct animation role.

## Surface and other open studies

### UI-027 · Surface order

The [Surface walkthrough notes](surface-review.md) add the Shape-style tile layout,
render comparisons and open questions about shared patterns (Lumen, 2026-12-26). The owner
and Claude went through them that day and the Color and Surface tabs were built from them
([surface.md](../features/surface.md), "Decisions"), so the proposal below is where that
began, not work still open.

**Open (Lumen, 2026-12-24).** Try Material Presets and Mutate Surface at the top, with
Palette and Color Mapping open. Distinguish choosing the pigments from placing them.

| Order | Section | Proposed contents |
| --- | --- | --- |
| 1 | Palette | Gradient, swatches, count and order, stop emission, Palettes, Harmonize, From Photo, Reverse and Tune |
| 2 | Color Mapping | Source, Wrap with Repeat and Offset, Clamp with Min and Max, Top Color with slope amount and angle |
| 3 | Finish | Roughness, Metal, Coat and its roughness, Sheen and its color and roughness, Glitter Smoothing |
| 4 | Texture | Micro-bump amount, pattern and size |
| 5 | Transparency & Scattering | Transmission, IOR, Glass Depth, Translucency, Edge Depth, Backlight, Subsurface, Scatter Depth and Color |
| 6 | Emission | Independent driver, source, range, intensity, glow color and links to emitting stops and cut face |
| 7 | Cut Face | Interior color, mix, roughness, metal, coat and emission. Link to Shape → Cutout when inactive. |

Put each driver beside its property. Reveal Min, Max, Low and High there. Indicate when
Light's master multiplier mutes emission. Warn when a preset replaces colors, disables
drivers or changes emission. Try a driven finish, then Gold, Copper and Brushed Steel.
Check Coat Roughness when only the cut face uses coat.

### UI-001 and UI-028 · Color placement

**Open (owner observation, 2026-12-23, studies by Lumen, 2026-12-23–24).** The former
per-plane coloring was unsatisfying. The goal is fine red bands following individual folds
over a broad ivory surface. In the *Carmine* pair, changing only Orbit to Cavity replaced
broad contours with smaller marks. Neither directly counts hits on a chosen plane.

Try narrowing red bands with geometry, source, Repeat and Offset fixed. Then vary just the
source to see which openings get the bands. [Lace in Color](https://dk-notice.github.io/lumen/galleries/lace-in-color/) offers another fixed-geometry
comparison. Distinguish this mapping problem from the number of stops.

Two ideas would need new functionality. Try draggable positions for the currently evenly
spaced stops. Separately, try a histogram of visible surface values beside the mapping range.
It would show how often each value occurs on the visible surface.

Reading behind the proposals (documentation only, 2026-12-24) includes
[Mandelbulber's material editor, chapter 8](https://upload.wikimedia.org/wikipedia/commons/2/2d/Mandelbulber_Manual_%28Version_2.24.0.0%29.pdf#page=41),
[Mandelbulb3D's lighting panel](https://github.com/thargor6/mb3d#lighting) and Ultra Fractal's
separate [gradient](https://www.ultrafractal.com/help/gradients/editing.html) and
[layer coloring](https://www.ultrafractal.com/help/coloring/coloringsettings.html) editors.

### UI-002 through UI-004 · Range trials

**All three decided** (steps 71-3 and 72-3). Each pair was compared with the same camera and settled samples.

| ID | Control | Evidence and next check |
| --- | --- | --- |
| UI-002 | Light → Sun Size | In 13 of 83 lit gallery examples the size exceeded the slider's 15° end. Compare 15°, 25° and 35° on *Dog Rose* while preserving fine control for small lights. **Decided (recommended, owner OK'd on the sheets, 2026-12-27; step 71-3):** the limit and the bar go to 90°, on a cubed bar that keeps 0–15° at 55 % of its travel. *Dog Rose* is not in the repository, so the sheet used the default scene, Megastructure, Brain Coral and Sierpinski Octahedron. Why: [inspector.md](../features/inspector.md), "Decisions". |
| UI-003 | Camera → Aperture and Bokeh | Five blades are clear on *Marquee* and subtle on *Scarab*. Compare circle and five blades at fixed focus. Test blade visibility separately from widening the 2% slider. *Marquee* uses 3.2%. **Decided (recommended, owner OK'd on the sheets, 2026-12-27; step 72-3):** the bar goes to 8 % on a squared curve; the cubed, stop-like spacing was tried and left the low end alike. Circle against five blades showed no difference on any built-in scene, so nothing was changed there. *Marquee* and *Scarab* are not in the repository. Why: [lens-and-post.md](../features/lens-and-post.md), "Decisions". |
| UI-004 | Post → Chromatic Aberration | The bar reaches 0.5% and typing reaches 5%. *Afterimage* uses 2.2% radial aberration. Hold depth aberration fixed. Compare *The Night Garden* and *Afterimage* while keeping 0.1–0.2% easy to reach. **Decided (recommended, owner OK'd on the sheets, 2026-12-27; step 72-3):** the bar goes to 2.5 % on a squared curve, with 0.15 % a quarter of the way along; typing still reaches 5 %. Neither scene is in the repository, so the sheets used the default scene, Megastructure, Night Lantern and Brain Coral (trial rows; the kept row has Brain Coral). Why: [lens-and-post.md](../features/lens-and-post.md), "Decisions". |

For later findings, continue from UI-035. Keep the ID with the observation, evidence, trial,
check and dated decision. When a proposal becomes scheduled work, link to its step in the
[plan](../plan.md) so there is one active implementation scope.
