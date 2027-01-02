# Inspector

## What it does

The inspector is the panel on the right of the window that holds the scene's settings, on eight
tabs: Fractal, Transform, Color, Surface, Light, World, Camera and Post. This page is about the panel itself: its rows, its slider
and why it is laid out as it is. What each setting does is on its feature's page.

![The window in Darkroom mode: left Studio Drawer on Presets, default Fractal Dodecahedron viewport with floating HUD, and right Inspector on the Fractal tab](../images/window.jpg)

## How to use it

Every tab, section and row is listed in [controls.md, Inspector](../controls.md#inspector), with
how the number rows, color swatches and checkboxes behave. In short:

- Drag the Inspector's leading divider (`280–420 pt`, default `310 pt`, remembered across launches)
  to resize the panel, or double-click the divider to reset its width.
- Click a tab in the two rows at the top (**Fractal**, **Transform**, **Color**, **Surface**
  over **Light**, **World**, **Camera**, **Post**, each a symbol above its name), or press
  ⌥⌘1–⌥⌘8, which count along the top row and then the bottom. The tabs run from the object out
  to the finished picture: what is built, how it is bent, cut and placed, its colors, what it is
  made of, how it is lit, what surrounds it, how it is photographed, how the picture is finished. A section's
  heading opens and closes it; optional sections (**4D Slice**, **Detail Iterations**, **Backdrop**, **Fog**,
  **Ground**, and **Cut Face** while there is a cutout) carry an inline enable switch right in the heading (flipping it on expands
  the section; flipping it off collapses it), and collapsed sections show a short monochrome status
  pill only when active or modified from defaults. **Reset** puts an open section's settings back
  and leaves the other sections' (hidden while an optional section's switch is off, or while Show
  Only Animated Settings is on, where headings also stay open because Reset would reset hidden
  rows too).
- On **Surface**, the **Material** section's buttons for its seven materials (**Chalk**, **Glazed Ceramic**,
  **Velvet**, **Metal**, **Coated Metal**, **Wax**, and **Glass** as **Clear** or **Frosted**)
  highlight when matched, above a **Metal Colors** menu; **Finish**, **Texture**, **Light
  Through**, **Material Mask** and **Emission** follow on number tiles, the last four closed
  at first with a summary in their headings ([Surface](surface.md)). On
  **Light**, the **Mood** section's six camera-relative chips (**Pure Black**, **Charcoal**, **Rim Lit**,
  **Golden Hour**, **Macro Softbox**, **Backlit Coral**) sit above the **Warm / Neutral / Cool** color chips; **Lights**, **Sky
  Light** and **Global** follow on number tiles ([Lights](lights.md), [Sky and fog](sky-and-fog.md)). On **World**, **Backdrop**, **Fog** and **Ground**, each with a switch in its heading, are on number tiles too ([Sky and fog](sky-and-fog.md), [Ground](ground.md)). On **Camera**, the **Camera** section's Field of view, Distance, Yaw, Pitch and Target are number tiles over a read-only Position line, and **Lens** has tiles for Aperture, Focus, Bokeh and Bokeh angle with a link to Post ([Camera](camera.md), [Lens and post](lens-and-post.md));
  on **Shape**, **Placement** sits at the bottom and individual **Mirror Planes** sit inside a
  collapsed disclosure under **Folds**. Inactive secondary rows (the ground's **Pattern**, **Wind direction** and **Water drift**
  at `Ripples = 0`, **Top color** / **Slope angle** at `Slope amount = 0`)
  stay hidden until their parent control is above zero; a tile beside its parent's stays in place and dims instead (**Halo size** at `Halo = 0`, the sky's **Below** color at `Below amount = 0`, fog's **Directionality** at `Light shafts = 0`, its **Tint** and **Tint brightness** at `Tint amount = 0`, **Ripple size** at `Ripples = 0`, the disc's **Radius** and **Edge fade** for an endless ground).
- At the top of five tabs sits a **Mutate** bar (Gentle / Medium / Wild strength, plus a 3×3
  Variations button) for exploring visually in one undo step ([Visual hunting studio](studio.md)):
  **Mutate Shape** on Fractal and Transform, **Mutate Light** on Light, and on Color and Surface
  a dice button beside a menu of what it mutates: **Surface** (both tabs' settings), **Colors**
  or **Finish**. Mutate Shape varies its whole scope, so on Fractal it also moves settings that
  are on Transform.
- The Fractal, Transform, Color, Surface, Light and World tabs' sections show their numbers as tiles, up to three
  in a row (Detail Iterations wraps its four fold tiles into two 2-up rows when all three detail
  folds are on): drag sideways on a tile to change the value from where it is (Option: ten times
  finer), click it to type, press Up or Down while typing to nudge, Option-click to reset that one
  number. Fractal starts with two menus side by side, **Symmetry** (the mirrors) and **Form** (where the
  center sits among them). At 0 iterations its Iterations tile reads "Base shape" and Scale and
  Center dim, as Center does at Scale 1 and inert Surface rows do (Coat roughness without a coat,
  Glitter smoothing without shine, Roughness/Metal/Coat under a driver): they change nothing there,
  and all share one rule (`dimsInertControls`) that keeps them live while the clip has keys, the
  Mixer holds a scene B, or Only Animated is on. Base Shape shows only the chosen
  shape's numbers. In **Folds**, Menger, Box and Sphere are checkboxes with their numbers beside them while on; **Fold Transforms** is rows of X, Y and Z tiles under the names After, Rotation Step, Between and Before (each group's heading stays visible under Only Animated while something in that group changes, and empty tile rows collapse); **Detail Iterations** says how the iterations divide ("3 main · 9 detail"). An angle's tile shows ° after the number, Placement's Size ×. In **Space Warp**, Mirror Repeat is three buttons, X, Y and Z, each over its Spacing tile: an axis that is off dims its spacing and keeps it, and all three off is no repetition. **Cutout** picks Off, Slice or Sphere with three buttons, and **Edit Cut Face in Surface →** jumps to Surface → Cut Face. **Placement**'s Position tiles have no bar: a drag moves them 0.01 a point however far the shape already is (the ground's Height likewise, and fog's Distance at 0.5 a point). **Color** has four full-width sections fitting `265 pt`: **Palette** (direct-manipulation 2–8 stop gradient ramp with movable pins, midpoint diamonds, `Smooth`/`Linear`/`Step` curve, Reverse, inline Tune tiles, a histogram over the ramp of where its colors land on the fractal, and the eyedropper), **Palette Library** (collapsible 3 × 8 grid of 24 palettes with active checkmark, top-left glow/driver badges, arrow-key stepping, hover name strip, Harmonize, From Photo… and the My Palettes menu, with the palettes you saved in rows above the grid), **Color Mapping** (Source + Wrap/Clamp over Repeat/Offset or Min/Max tiles), and collapsible **Upward Tint** (Slope amount, defaulting to 0, with Top color and Slope angle revealed when active and a collapsed status pill). **Post** has six sections on tiles, each with its own Reset: Tone, Grade, Tone Curve, Bloom, Optics and Grain ([Lens and post](lens-and-post.md)).
- A number row is one strip: drag the bar, or click the number to type. Resting bars stay in neutral
  graphite and light up with the accent tint only on hover or drag; non-default values carry a subtle
  neutral dot beside the label (kept apart from the red timeline dot in the left margin), and
  **double-clicking** any bar resets that single parameter back to its default. Move the pointer
  above or below the bar while dragging, or hold Option, for fine control. Touching any slider while
  the timeline is playing automatically pauses playback at the shown frame and edits from there.
- With a timeline, a red dot left of a row means it changes in the clip, and a tint means the
  selected key changes it. A heading's ◀ ◆ ▶ step through its track's keys. A red dot beside a
  tab's symbol means something on that tab changes in the clip, and **Only Animated**, in a
  footer under the sections while something changes, shows only what changes in the clip
  ([Timeline and video](timeline-and-video.md), How to use it).
- Rest the pointer on any row for a tooltip: what the setting
  does and, where it helps, which way to move it ("0: all sharp. A little makes the fractal look
  small, like a macro photo").

## How it works

Which tab a setting's row is on is `InspectorTab.showing(_:)`, by the setting and not by its
timeline track: the Sky track holds the sky (Light) and also the backdrop, fog and the ground (World), the
Shape track is on Fractal and Transform (Placement's on Transform), and the Surface track on Color
and Surface. For the fractal and the material, two lists of their parts' names in `InspectorTab`
say which are on Transform and on Color. The tabs'
red dots and the "Nothing on this tab changes in the clip" line go by it, and so does the tab a
click on a timeline key opens (`InspectorTab.opened(byKeyChanging:own:)`): the row's own tab,
unless everything the key changes is on another. A lane's key on one of its tracks alone goes
by that track's tab, so the Look lane's first Post key opens Post. A Surface key that changes
only the gradient opens Color, and a Shape key that changes only Space Warp opens Transform.

Each section is an `InspectorSection` whose rows are built only while it is open. Which sections
are open and which tab shows are viewing choices: remembered across launches in the app's
preferences, not saved in scene files and not undone. The open sections are `@AppStorage` values
in `Inspector.swift`; the inspector is given the launch's own preferences
(`defaultAppStorage` in `ContentView`), so a `--control` run keeps them in its throwaway set.

A number row is a `SliderRow`: a `SliderBar` (the bar, drawn by Foldscape, with the setting's name
on it) and beside it a `NumberField` for typing (clicking into the box selects its value, as Tab
does, so typing replaces it; a second click places the cursor). A row is given one `SliderTravel` (its range,
kind and step), which holds the bar's arithmetic and no views, so tests can check it. A bar
whose places mean colors (a light's Temperature, step 84) is given a `track`: the colors are
painted along its bottom edge and it has no fill, since a temperature is a place and not an
amount; a row whose number can be only the nearest one has a fixed place for a `≈` before it:

- where a value sits along the bar, and which value a place on the bar means (a whole step on a
  stepped bar). A bar is one of four kinds: **linear** (even in the value), **logarithmic**
  (even in powers of ten, for a range that never reaches zero), **reciprocal** (even in
  1 / value, for a light's Temperature) or **curved** (the value is the
  range's top × place², so zero is still the left end and the bottom quarter of the range gets
  half the bar; for a brightness or a strength, where 0 means off; two glow bars and a far light's
  Size are steeper, see Decisions);
- where the fill starts: at zero whenever zero is inside the bar's range, otherwise at the left end;
- how far a drag moves the value: full speed near the bar, slower the further the pointer is above
  or below it (half speed about 54 points away, a quarter at 114, never below a twentieth), and
  ten times finer with Option held.

A click jumps to the pointer; dragging starts immediately and moves the value from there; with Option the press
doesn't jump; double-clicking resets that parameter to its default without jumping first. A row reports when a drag starts and ends (`Inspector.drag`; `EditDrag` decides when), so one drag is one
undo step (the Camera section's tiles don't: the camera isn't undone, except where an edit adds a Camera
key; [Files and presets](files-and-presets.md)). A press on a bar first sends a number half-typed in any box.
Undo (⌘Z) with the button still down ends that drag: the value goes back, moving on does nothing until
the next press, and Redo stays. Only that drag is ignored: an edit from anywhere else (a shortcut, the
control channel) lands as usual. Each undo, redo and history jump of a scene edit adds to an app-wide count
(`DroppedEditDrags`); a drag notes it when its undo step opens, and once the count differs `EditDrag` answers
every movement with "dropped", which the bar, the tile, the color wheel, the tone curve, the band bar
and the gradient ramp each ignore (on the ramp, letting go then tears no stop off). The Camera
section's bars and tiles stop the same way. A color popover holds the color as its own hue, saturation
and brightness: when the undo changes the scene's color it takes that one back.

A number tile is a `ScrubField`: the name, a `NumberField` and behind them a fill drawn from the
same `SliderTravel` a row would have. A transparent layer over the tile takes the mouse until
the number is being typed in. A press whose mouse movement stays under 3 points sideways is a click and
gives the box the keyboard; a longer one is a scrub, which moves the value's place in the range
by the distance moved ÷ 200 points (`SliderTravel.scrubDistance`), whatever the tile's width, and
a tenth of that with Option. From the press until the button comes up, the pointer is hidden and held where it was
pressed (`CGAssociateMouseAndMouseCursorPosition`), so it reappears in the same place, and the movements come from the mouse's own
events through a local event monitor: a tile in the right-hand column has about 125 points
between it and the edge of a full-width window, less than the 200 a whole range takes. The
pointer is given back at mouse-up, when the gesture is cancelled, when the tile goes away and
when another app comes forward. The undo step of a scrub is opened and closed by `EditDrag`, as a
bar's is. A scrub that starts while a number is half-typed in another box waits a turn for that number,
then goes on from the value as it then is: the typed number may be this tile's own (the two Split
tiles show one setting; Sphere's Outer pushes Inner). Up and Down in the box go through `SliderTravel.nudged`: a stepped value moves whole
steps, any other a hundredth of the bar (so a curved bar is nudged finely among its small
values) and never less than 0.001, the box's last decimal. A menu or picker in a row of tiles is a `controlTile` (`menuTile` for a menu): its name above
the control, with a number tile's padding, background and border, so a mixed row reads as one
(Symmetry and Form, Base Shape's Shape, Mirrors, Warp Axis). A menu in it has no button outline
of its own: with one the tile was taller than a number's, and Mirrors' "Use Main" was cut to
"Use…" in a third of a 280-point panel. A `ScrubFieldRow` is as tall as its tallest tile wants
and a `controlTile` fills that height. The menu's title is never shortened, so a long one
widens its tile: at 280 points Mirrors set to Icosahedral takes about 5 points from each of
After and Scale. A tile can have speeds of its own
(`ScrubField.scrubPerPoint` and `nudgeAmount`): Center's three scrub 0.005 a point, where a
200-point crossing of their ±2 would be 0.02, and an arrow key moves them 0.025. A tile can also
show a name in place of its number while it isn't being typed in (`valueName`): Iterations 0
reads "Base shape", and a click opens the box on the 0. The nudge runs a turn of the run loop
after a typed number is sent: in the same turn the binding still reads the old value. Tiles sit in a `ScrubFieldRow`, which shares the width evenly and tells `SettingMark`
to draw a tile's timeline marks inside it: the red dot in the tile's top right corner, since the
panel's left margin belongs to the first tile only.

A tile for a setting with no natural range has no fill (`ScrubField.showsBar` off; Placement's
Position is the first, step 69c): it scrubs by its `scrubPerPoint` and stops at the ends of the
range the setting is clamped to, which a bar would have drawn as if they meant something.

An angle's tile shows "°" after its number while it isn't being typed in (`ScrubField.unit`,
drawn over the box as a value's name is), with two decimals as a number row has; Placement's
Size shows "×" the same way. A whole
number's tile (Iterations, Passes, After) is `wholeNumberField`, and a vector's three are
`xyzTiles`, named "<label> X", "Y" and "Z". Groups of rows that repeat a label in one section
(Fold Transforms' After, Between and Before each have Rotation and Shift; every plane has
Azimuth) set `controlSection`, so the control channel calls them `Fold Transforms/After/Shift X`.

Mirror Repeat's three buttons stand for four saved values: the scene keeps a mode (Off or
Mirror) beside a flag for each axis, and a scene with the mode off still holds flags (X and Z
in a new one). A button shows `SpaceWarp.repeats(_:)`, the flag and the mode together, and a
press is `SpaceWarp.togglingRepeat(_:)`: the first axis turned on sets the mode and clears the
flags that weren't showing; the last one turned off puts the mode and flags back as a new scene
has them, so on and off again leaves the section unmodified. Each press is one undo step.
Cutout's three mode buttons and a button beside a tile (Face Camera, To Origin) are as wide as
a tile, in the same rows.

Four numbers, of three folds, are shown by two sections (UI-022 of the
[inspector review](../research/inspector-review.md)): the Menger fold's Split, the box fold's
Limit and the sphere fold's radii are single stored values that the main folds and Detail
Iterations' folds both read. Their tiles are made once (`Inspector+Folds.swift`) and placed in
Folds while the main fold is on and in Detail Iterations while the detail fold is on; when both
are, each section adds a line saying so ("Split is shared with Detail", "… shared with Main").

The Fractal section's Reset puts the center on `Fractal.defaultCentre`, and Option-click on a
Center tile puts that one axis back to it: the Vertex form of the symmetry the planes have, at the default center's
distance from the origin (√3). Planes that match no symmetry keep the center they have. An
Option-click works the default out when the reset runs (`Fractal.resetCentre`), after playback has
paused and a number still being typed has landed, so it follows the mirrors as they are then.

The Fractal section's two menus read what they show from the scene, which stores neither:
Symmetry is the symmetry whose planes the fractal has (`Symmetry.matching`), Form the named place
its center points at (`Symmetry.place(of:)`, by direction alone, so a longer or shorter center is
the same form). Either says Custom when nothing matches. Picking a Symmetry sets the planes and
fold passes and keeps the Form (`Fractal.withSymmetry`); picking a Form moves the center only
(`Fractal.withCentre`). Each is one undo step.

Base Shape's Rounding tile scrubs over 0 to `BaseShape.roundingLimit`, the shape's smallest
half-size, where the shader caps it (and to 1 at most, the setting's own range, so a box bigger
than 1 can't be made all round). The typing box still takes up to 1, and a stored value past
the limit is kept: the tile shows it with a full bar, and the first scrub down starts from the
limit, as any tile's does from the end of its bar. While the scene holds a morph, a **Morph %**
tile edits its amount; at 0 or 100 the morph is over (`Fractal.clamped()` keeps one only strictly
between its ends) and the tile goes, mid-scrub too.

**Tooltips.** Every row function takes its tooltip as a required, non-optional `help:` argument: `SliderRow`,
`ScrubField`, `scrubField`, `wholeNumberField` and `xyzTiles`, `postRow`, `toggleRow`, `checkbox` and `row`, which wraps
`LabeledContent` for menus, swatches, steppers and read-only values. The tooltip covers the whole
row, label and control; a control in it with its own `.help` (a plane's swatch, a fold plane's −
button) shows that one instead. Every color swatch has its own, so `colourSwatch` requires
`help:` too: on a row of two (Sky, Banding) each says which it is, then the row's text ("Horizon:
the sky's color low down. …"). The plane and gradient swatches show their name ("Plane 2 Color"). A tile whose label changes with the base shape changes
its tooltip too (Size, Radius; Thickness, Height, Tube Radius; Rounding, Bevel). A line of
explanation that sets nothing is a `note`, with no tooltip (`tileNote` in a section laid out in
tiles, where it starts at the panel's left edge instead of the right column). The same setting has the same words
everywhere: `Inspector.roughnessHelp` serves Finish's Roughness and the ground's.

Menus and checkboxes are `LabeledContent` rows in the `InspectorRow` style: the label
right-aligned in a fixed 92-point column. Checkboxes go through `toggleRow` (or `checkbox`, the box alone, for a fold's switch beside its tiles), and every checkbox and
every button that changes the scene through `FileMenu.afterEditing`, so a half-typed number arrives before the click
([Files and presets](files-and-presets.md)). Switching tab waits the same way, from the tab bar and from
View → Inspector Tab (⌥⌘1–8): the old tab's boxes go with the switch, and a number typed without Return was lost until
2026-12-31 (`InspectorCheckboxTests.everyTabSwitchWaitsForTyping`).

## Files

All in `Foldscape/UI/`:

- `Inspector.swift`: the panel (its width, which sections are open, which sections each tab shows, the
  Mutate bar) and the timeline marks it passes to the rows.
- `InspectorTabBar.swift`: the two rows of tabs and the Only Animated footer.
- `InspectorRows.swift`: the row functions (`row`, and for tiles `scrubField`,
  `wholeNumberField`, `xyzTiles`, `groupHeading`, and `menuTile`, `controlTile`, `colourTile` and `tileButton`
  for a menu, any control, a color swatch or a button in a tile's place), `note`, `tileNote`,
  `colourSwatch`, `toggleRow`, `checkbox` and `drag`. `scrubField`'s `owner:` puts a word before
  the label in the undo names only ("Change Mask Roughness" for a tile labelled Roughness).
- `EditDrag.swift` (one drag is one undo step), `PanelResizeHandle.swift` (the resize handle, shared with
  the Studio Drawer), `PillSegment.swift` (a pill tab's label).
- `SettingMark.swift`: `.marked(…)`, a row's tint and red dot (step 38c). Every row that shows a
  saved value is tagged with its `SettingName` path (`InspectorMarkTests`).
- `Inspector+Camera.swift`, `Inspector+Fractal.swift`, `Inspector+Placement.swift`, `Inspector+BaseShape.swift`, `Inspector+Cutout.swift`, `Inspector+Slice4D.swift`, `Inspector+Folds.swift`, `Inspector+FoldTransforms.swift`, `Inspector+DetailIterations.swift`,
  `Inspector+Colour.swift`, `Inspector+PaletteLibrary.swift`, `GradientRampEditor.swift`, `GradientHistogramView.swift`, `GradientTuneView.swift`, `Inspector+Finish.swift`, `Inspector+LightThrough.swift`, `Inspector+MaterialMask.swift`, `MaskBandBar.swift`, `MaskBandBarView.swift`, `Inspector+Lights.swift`,
  `Inspector+Sky.swift`, `Inspector+Fog.swift`, `Inspector+Ground.swift`, `Inspector+Lens.swift`,
  `Inspector+Post.swift`: the other sections.
- In the model, which settings each section's Reset puts back: `Material.withDefaultPalette()` /
  `withDefaultColorMapping()` / `withDefaultUpwardTint()` / `withDefaultFinish()` /
  `withDefaultTexture()` / `withDefaultLightThrough()` / `withDefaultMaterialMask()` /
  `withDefaultEmission()` / `withDefaultCutFace()` (`Material.swift`), `Fractal.withDefaults(_:)` (`Fractal+Sections.swift`),
  `Lighting.withDefaults(_:)` (`Lighting+Sections.swift`).
- `InspectorTab.swift` (the eight tabs, the remembered one, which tab a setting is on, and which Mutate scope a tab has), `InspectorSection.swift` (a heading
  with its inline `SectionSwitch`, collapsed status pill, Reset, and shared `InspectorDisclosure`
  sub-group), `InspectorStatus.swift` (pure-Swift collapsed status summaries), `InspectorRow.swift` (the label column).
- `WorkspaceMode.swift`, `ViewportQualityPopover.swift`, `UndoHistory.swift`, `UndoHistoryPopover.swift`, `ViewportHUD.swift`, `ContentView.swift`: four distinct independent toolbar panel toggles (`Studio`, `Mix`, `Edit`, `Animate`), Clean Canvas (`Tab`), Darkroom/System appearance, the collapsed Viewport Quality popover (with Preview resolution presets and adaptive Target fps floor), the collapsible Undo History popover (`⌥⌘Z`), floating Move and Pin HUD pills, and compact-window (`< 1050 pt`) side-panel mutual exclusion (keeping whichever side panel was opened or chosen more recently).
- `ScrubField.swift`: the number tile and its row (`ScrubFieldRow`); `Fractal.defaultCentre`
  (`Fractal+Sections.swift`): the center a Reset puts back.
- `SliderRow.swift`, `SliderBar.swift`, `SliderTravel.swift`: the number row, its bar (neutral graphite resting fill, hover/drag accent tint, modified dot, double-click reset), its
  arithmetic (`isModified`). `NumberField.swift`: the box for typing. `InspectorBars.swift`: the range and
  curve of each bar the range sheets render.
- `SpaceWarp.togglingRepeat(_:)` (`SpaceWarp.swift`): what a press of Mirror Repeat's X, Y or Z does.
- Tests: `SpaceWarpModelTests.anAxisButtonChangesOnlyItsOwnAxisAndOffAgainLeavesNoTrace`, `SliderTravelTests` (the bar's arithmetic, a tile's scrub and nudge, by an amount or by a share of the value, the far lights' Size bar, and the modified-dot threshold), `SymmetryTests.resetPutsTheCentreOnTheActiveSymmetrysVertex`, `SymmetryTests.resettingOneAxisOfTheCentreFollowsThePlanesAsTheyAre`, `SymmetryTests.theCentresFormIsNamedByItsDirectionAndPickedAlone`, `ExtendedStackTests.roundingPastItsLimitChangesNothing` (the Rounding tile's limit is the shader's), `EditDragTests` (when a drag
  opens and closes its undo step), `UndoTests` (a drag is one step), `UndoDuringDragTests` (an undo,
  a redo and a history jump each count as a dropped drag and an edit doesn't; a color popover goes
  back to the scene's color after an undo),
  `InspectorTabTests`, `SectionKeysTests` (every setting is on one tab; which tab a key opens), `InspectorStatusTests` (collapsed status pills and `InspectorDisclosure` rules), `InspectorCheckboxTests`, `InspectorHelpTests` (tooltips), `InspectorMarkTests`
  (row marks), `EverySettingTests` (each Reset puts back exactly its own settings),
  `MenuObservationTests` (a scene edit doesn't rebuild the menus),
  `WorkspaceModeTests` (panel modes, appearance, widths), `RangeSheets` (opt-in: seven tiles along
  each bar, `TEST_RUNNER_RANGE_SHEETS=1 scripts/test.sh RangeSheets`; `TEST_RUNNER_RANGE_TILE=640`
  makes the tiles 640 pixels wide for an effect too fine for 240 × 160).

## Known limits

- With macOS set to always show scroll bars, the rows are narrower by the scroller's width
  (about 15 points). At the panel's narrowest, 280 points (`265 pt` inside the scroller), the
  Mutate Shape button's name is cut short ("Mutate S…"); Fractal's, Transform's and Color's
  sections all fit cleanly at `265 pt`, and so does the Mutate bar of Color and Surface, whose
  button is the dice alone.
- The bar takes no keyboard focus (Tab goes to the number); VoiceOver gets a standard slider in
  its place.
- An Option-drag on a value past the bar's range brings it back inside the range at the first
  inward movement. Such a value can be typed, or come from a scene saved when the bar was longer:
  a headlight brighter than 4, Grain above 5 %.
- A logarithmic or reciprocal bar's range must start above zero and a curved bar's at zero
  (`SliderTravel` stops the app otherwise).
- A bar's range suits the default scene and Megastructure. Some settings depend on how big
  the scene is and have a tile without a bar instead: Position (step 69c), the ground's
  Height and fog's Distance (step 71-2), the camera's Distance (step 72-1) and a local
  light's Distance (step 82-2).
- A tile without a bar still stops at the range its setting is clamped to (Position ±5,
  Height ±20, Distance 0.01–1000) and has no bar to show that an end was reached. Their
  speeds are first guesses, not chosen on sheets. Position and Height move by an amount a
  point; fog's Distance by a share of its value (1 % a point, 5 % an arrow key), so it is as
  fine at 0.05 as at 500.
- A Spacing tile is off while its axis doesn't repeat (unless the clip has keys, the Mixer holds
  a scene B, or Only Animated is on: `dimsInertControls`): the number is kept.
- A file saved with Mirror Repeat's mode on and no axis ticked opens with all three buttons
  off, and the heading says Modified until an axis is turned on and off or the section is Reset.
- The timeline still lists what Mirror Repeat's buttons stand for: "Spatial repeat" beside
  "Repeat X", "Repeat Y" and "Repeat Z".
- Warp Axis is live while Twist and Bend are both 0, where it changes nothing.
- The speeds of Space Warp's, 4D Slice's, Cutout's and Placement's tiles (Position's 0.01 a
  point among them) are first guesses, not yet tuned by hand. An angle tile over 0° to 360° or
  ±180° moves 1.8° a point, 0.18° with Option.
- Edit Cut Face in Surface (on Transform → Cutout) opens the Surface tab with Cut Face open but doesn't scroll to it.
- On a curved bar, a scrub's first points from zero stay at 0 (values a tile would print as 0):
  about 16 of the 200 points on the Emission driver's bar, 7 on Cut Face Emission's.
- Number rows don't line up with the label column of the menus and checkboxes.
- A tile whose value is past its bar's range (typed, or from an older scene) comes back inside
  the range at the first scrub or nudge inward, as a bar's does; one further out leaves it.
- A device that reports only positions and no movement (some pen tablets) can't scrub a tile
  while the pointer is held: the number can still be typed. Not tested with one.
- Under mirrors edited by hand a Center tile has no default: no modified dot, and Option-click
  does nothing. Under a named symmetry the dot and the section's "Modified" pill measure against
  its Vertex form, so a symmetry picked with another form shows Center as changed.
- Holding Up or Down on a tile makes one undo step per repeat.
- A tile with a speed of its own needs a straight bar (`SliderTravel.scrubDistance(perPoint:)`):
  on a curved one a point has no single amount.
- Scale, Center, Detail Center, Center W, Spacing, Roughness/Metal/Coat under drivers, the mask's Roughness/Metal/Coat under drivers and its Tint color at Tint 0, Coat
  roughness, Glitter smoothing, and Headlight Size / Soft edge all dim when inert on the current
  frame and stay live while the timeline has keys, the Mixer has a scene B, or Only Animated is
  on (`dimsInertControls`). That Scale and Center do nothing at 0 iterations was measured on two
  scenes without Detail Iterations or a Space Warp.
- The morph's unit is in its tile's name ("Morph %"); only an angle's tile shows a unit after its number.
- Folds' Reset also lowers Fold Transforms' Split After when it is past the last of the planes
  put back: it counts planes.
- Folds' Reset puts back the Menger Split, the box fold's Limit and the sphere fold's radii even
  while only Detail Iterations shows them (its own Reset leaves them): each is in one Reset list,
  and Folds has the folds.
- With Only Animated on, Detail Iterations doesn't repeat the fold numbers: Folds shows them.
- The scrub speeds of the Fractal, Transform, and Color tabs' tiles (a plane's angles, Passes, the
  shifts at Center's 0.005 a point, Split After) are first guesses, not yet tuned by hand.
- Base Shape's Size, Height and Thickness are the stored numbers, half the shape's extent: a
  cylinder's Height 0.25 is a cylinder 0.5 tall.
- Form is off under mirrors edited by hand: no place among them has a name.
- The Morph % tile has no default, so no modified dot and no Option-click.
- With Show Only Animated Settings on, the tiles that aren't animated go and the rest of their
  row widen. Grade and Tone Curve show the picked channel's tiles only: when another channel is
  the animated one, the section is its Channel switch (and the curve's graph) until that
  channel is picked.
- After all the Fractal and Transform tabs' Resets, Center is the default scene's only if Fractal's Reset comes
  after Folds': it follows the planes it finds.

Not verified:

- No test draws the Symmetry and Form menus or Base Shape's tiles. Tried on the built app through
  the control channel and computer use (step 69a-1): each menu's choices and its Custom, Form off
  under mirrors edited by hand, each undo step, every shape's own tiles at 280 points, a Rounding
  scrub starting from the limit on *Undertow* (stored 0.17 on a 0.051 slab, back after one undo),
  the Morph % tile ending a morph at 0 and at 100, and Only Animated. Clicking the two menus open
  with a mouse was checked by hand (`owner`, 2026-12-30).
- No test draws "Base shape" on the Iterations tile or dims Scale and Center. Tried on the
  built app through the control channel (step 69a-2): at 0 iterations the label shows and the
  four tiles refuse a `set`; at 1 they are back. How the new speeds feel under a real mouse
  was checked by hand (`owner`, 2026-12-30).
- No test draws Folds, Fold Transforms or Detail Iterations. Tried on the built app through the
  control channel (step 69b-1), with the panel 280 points wide: each fold's switch showing and hiding
  its numbers; a Split set in Detail Iterations showing in Folds and back after one undo; both
  Resets and their undo; Between's rotation and shift kept across Mid-fold off and on; the
  "shared" lines; the count line and the collapsed pills; Only Animated with keys on a plane, a
  shift, Split and After. Scrubbing the new tiles with a mouse was checked by hand (`owner`, 2026-12-30).
- No test draws Space Warp, 4D Slice, Cutout or Placement. Tried on the built app through the
  control channel (step 69c), with the panel 280 points wide: each axis button changing its own
  axis alone, a spacing kept across off and on, Max Distance showing for inversion, for
  repetition and for both (with its "shared" line), an axis turned on and off leaving nothing
  to undo but those two steps; a typed Azimuth of 270 becoming −90, Flip Side twice at Offset
  0.7 giving the same plane, Face Camera keeping Offset, Scoop Front and To Origin keeping
  Radius 1.75 through a change of mode, the link opening Surface with Cut Face open; Placement's
  Reset and its undo leaving the camera where it was; Only Animated with keys on an axis, a
  spacing, Slice XW and Offset. Scrubbing the new tiles with a mouse, and a drag in the picture
  moving Placement's tiles, were checked by hand (`owner`, 2026-12-30).
- No test covers a number tile's view either: telling a click from a scrub, opening the box,
  the arrow keys and Escape, Option, and the pointer's shape over it. Tried on the built app
  (step 68b, by computer use and the control channel): a scrub, a click to type, Up, Up,
  Shift-Down and Escape, each change one undo step; a scrub with the app in front, the pointer
  free again afterwards; a number typed and then nudged; a dimmed
  tile taking no drag or click. Option-drag and Option-click were checked by hand (`owner`, 2026-12-30); typing after a nudge by `agent via computer use` (2026-12-28).
- No test covers the slider's view itself: the gesture, reading the Option key, the drawing,
  sending a half-typed number at a press, and closing the undo step when a row goes away mid-drag.
  That goes for ⌘Z in the middle of a drag too, on a bar, a tile, the color wheel, the tone curve,
  the band bar and the gradient ramp: the rule is tested (`EditDragTests`), each view's use of it is
  not. Mouse events sent to an unshown window, or straight to its hosting view, reach no SwiftUI
  gesture (tried 2027-01-01), and a scripted pointer can't press a key with the button down, so it
  waits for a person ([hand-checks.md](../hand-checks.md)).
- `InspectorCheckboxTests` reads only the `Inspector*` files for its checkbox and button checks: a
  checkbox in another file escapes it. A button in another file (such as the Solo notice's End in `ViewportHUD.swift`) is
  checked only where it moves the timeline's cursor, opens a Render dialog, or calls a
  scene-changing `AppState` method on the test's list.
- Writing the shown tab and the open sections to the preferences.
- No test draws the tab rows or the footer and looks at them: the eight names fitting, the red
  dot beside a symbol, the footer coming and going. Tried on the built app through the control
  channel (step 70a, as step 68c did for six tabs): each tab listing its own sections and Mutate
  bar, the names at 280, 310 and 420 points, keys that change only Rotation Step and only the
  gradient's Offset putting dots on Transform and Color alone, the empty tab's line under Only
  Animated, and the View menu's eight tab items (in **View → Inspector Tab** since step 73-3). Pressing ⌥⌘1–⌥⌘8 and clicking a key in the
  timeline were checked by hand (`owner`, 2026-12-30).
- That the tooltips pop up. Automated screen control couldn't show one, not even an older one:
  its simulated pointer moves bring up none, and SwiftUI builds no accessibility tree for a test that reads it from inside
  the app. Checked by hand (step 34c).
- No test draws the Color tab or Palette Library. Tried on the built app through the control
  channel (step 70-1, at `280 pt` with macOS always-on scroll bars = `265 pt`, and `310 pt`):
  Palette strip, 5 swatches + stepper fitting with room to spare, Reverse, Tune…, the 3 × 8
  Palette Library grid (Essentials row + 21 palettes), active checkmark on `Carmine` and
  `Basalt & Gold` plus top-left driver badge on `Basalt & Gold` and glow badges on the four
  Luminous palettes, collapsed Palette Library status pill, Color Mapping Wrap/Clamp switching, Upward Tint open and collapsed `45%` pill, Detail Iterations 4-fold 2+2
  wrap, Fold Transforms `After`/`Before` headings kept and empty rows collapsed under Only
  Animated, and `Center X`/`Coat roughness` dimming without keys and staying enabled with keys.
  Mouse hover name-strip updates, arrow-key palette stepping, and tooltips were checked by hand (`owner`, 2026-12-30).
- No test draws the interactive gradient ramp or inline Tune view. Tried on the built app through
  the control channel (step 70b-1, at `280 pt` with macOS always-on scroll bars = `265 pt`, and
  `310 pt`): default 5-stop ramp with midpoint diamonds and Curve picker, inline Tune `Hue`/`Sat`/
  `Light` tiles fitting 3-across and resetting cleanly, `Carmine` squeezed into `[0.42, 0.50, 0.58]`
  in Clamp mode on Linear and Step curves, `Gradient Color 2` popover showing single-line header
  with Move/Duplicate/Remove plus Position (`%`) and Emission, and an 8-stop glowing ramp fitting
  `265 pt` cleanly without clipping. Mouse pin dragging, downward tear-off removal, Option-drag
  fine positioning, a midpoint diamond's drag and Photo Palette Drop on the new bar were checked
  by hand (`owner`, 2026-12-30); a diamond's double-click reset and both right-click menus by
  `agent via computer use` (2026-12-28).
- No test draws the histogram or the eyedropper's tick either. Tried on the built app through
  the control channel (step 70b-2, at `310 pt`): the histogram over the default ramp in Wrap
  mode and with both orange end caps in Clamp mode (`Min 1.2`, `Max 1.5`), the eyedropper button
  on and off in the tool row beside Reverse and Tune (and the row fitting at `280 pt`), and stops 2 and 3 lit up on the default
  scene (`eyedropper highlight`). The crosshair cursor and a pin lighting its band under a resting pointer were checked
  by hand (`owner`, 2026-12-30); the tick following a real pointer and Escape by
  `agent via computer use` (2026-12-28).
- No test draws the Material Mask's band bar (step 70e-2). Tried on the built app through the
  control channel (at `310 pt`): the histogram with the band over it on Curvature, on Radial's
  fitted span and with Show mask on, a band past both ends with its two arrows, and the
  eyedropper button in the Band heading. A real drag on the bar was checked
  by hand (`owner`, 2026-12-30); the tick under a moving pointer by `agent via computer use` (2026-12-28).
- A new button, picker, menu or stepper in an `Inspector*.swift` file is one of the registering types (`ControlButton`, `ControlPicker`, `ControlMenu`, `ControlStepper`; `InspectorControlTests`, which also reads `SectionKeys.swift` and `GradientTuneView.swift`), so the [control channel](control-channel.md) can list and work it. A button built in another file escapes that test; color swatch editors register under their own section prefixes while open, and inline `Tune` registers under `Tune Gradient/…` while expanded.
- `InspectorHelpTests` misses a control placed in a section with no row around it (the Lights
  picker is one, with a tooltip per segment).
- VoiceOver reading of the toolbar quality pill.

## Rules for a new control

What a new or moved inspector control must keep to, with the test that holds each one where there is a test. The
reasons are under Decisions, below.

- A section's Reset is listed in the model (`Material`'s section resets, `Fractal.Section`,
  `Lighting.Section`); a new Shape, Surface or Light setting goes in exactly one list
  (`EverySettingTests`).
- Every checkbox, and every button that changes the scene, goes through
  `FileMenu.afterEditing`; checkboxes use `toggleRow` or `checkbox` (`InspectorCheckboxTests`).
- Every row takes a required `help:` tooltip (`row` for anything that isn't a slider;
  `InspectorHelpTests`), in the tone set in the Decisions.
- Every number with a bar is a `SliderRow` or, in a section moved to tiles, a `ScrubField`;
  a vector's axis is tagged with `marked(axis:of:)`, not an interpolated `.marked("…")`, which
  `InspectorMarkTests` reads as a wildcard. Its range and curve are chosen on a sheet
  (`RangeSheets`), and a bar the sheets render is defined once in `InspectorBars.swift` (the
  Camera, Fractal and Cutout rows define theirs in place).
- Sections live in `Inspector+…` files: `InspectorHelpTests` and `InspectorMarkTests` read
  `Inspector+…`, `InspectorCheckboxTests` reads `Inspector*`. Which tab a
  new control goes on: the Decisions; a fractal or material setting on Transform or Color
  is in `InspectorTab`'s lists (`InspectorMarkTests.everySectionIsOnOneTab`).
- Every button, picker, menu and stepper in an `Inspector*.swift` file, `SectionKeys.swift`, or
  `GradientTuneView.swift` is one of `RegisteredControls.swift`'s registering types, so the control
  channel can work it (`InspectorControlTests`); rows that repeat in one section (a fold plane's,
  a material driver's) set `controlSection` so each has a name of its own
  (`ControlRegisterViewTests.everyControlOnATabHasANameOfItsOwn`, and
  `everyControlHasANameOfItsOwnInTheOtherModes` for a sphere base shape, a sphere cutout and a
  gradient that repeats). Every `NSAlert` runs through
  `ControlAlert.run(_:)` (`ControlDialogAndNoticeTests.everyNSAlertRunsThroughControlAlert`).
- A control that is relabelled or changes section keeps its old name in
  `ControlRegister.olderNames`, so scripts written for the control channel still find it
  (`ControlRegisterViewTests.everyControlOnATabHasANameOfItsOwn` holds the Surface, Light, World and Post lists).
- A section heading's `marks:` names one track (`InspectorMarkTests.everySectionBelongsToOneTrack`),
  and a new row is a labelled row or marked, or the "only animated" filter leaves it showing.
  A control moved to another section takes its mark into that heading's `marks:` (untested).
- A control that is moved or redrawn keeps precise entry (a typed number), live preview, Undo
  and its Timeline mark, and its document key and animation track don't depend on where it
  appears (Batch E's rule for every tab; no single test holds all of it).

## Decisions

- **De-segmented toolbar pills, Clean Canvas (`Tab`), and `UndoManager`-synced Undo History popover (`⌥⌘Z`)** (step 58b). Dropping macOS 26's shared outer Liquid Glass toolbar capsule (`.sharedBackgroundVisibility(.hidden)`) turns `Studio`, `Mix`, `Edit`, and `Animate` into four visibly independent toggle pills. Bare `Tab` (handled in `AppDelegate`'s local key monitor only when no text field, sheet, or toolbar popover is active, alongside **View → Clean Canvas**) hides all docked panels and floating viewport HUD pills without overwriting persisted `UserDefaults` panel flags, auto-exiting if any panel is manually reopened. `UndoHistory` stores only lightweight action labels synchronized with `NotificationCenter` `UndoManager` notifications (`.NSUndoManagerDidUndoChange`, `.NSUndoManagerDidRedoChange`, `.NSUndoManagerDidCloseUndoGroup`) and jumps to any row via repeated `undo()`/`redo()` inside the toolbar's `UndoHistoryPopover`, keeping zero duplicate `SceneDocument` copies in memory and staying 100% consistent with `⌘Z`, `⇧⌘Z`, `fileURL`, and camera-fallback undo.
- **Darkroom calm sliders, inline section switches, status pills, and pruned/disclosed rows** (step 58a). Keeping resting `SliderBar` fills in neutral graphite (`.primary.opacity(0.16)`) and lighting the accent tint only on hover or drag removes the wall of saturated bars while keeping hover/drag state local (`@State`) so zero window-wide invalidations happen at mouse rate; a `4 pt` neutral dot beside modified labels stays distinct from the `6 pt` red timeline dot in the left margin, and double-clicking (`TapGesture(count: 2)` exclusively before `SpatialTapGesture(count: 1)`, paired with `DragGesture(minimumDistance: 2)` through `FileMenu.afterEditing`) resets that single parameter cleanly without a click-1 jump or stray undo step. Optional sections (`4D Slice`, `Fog`, `Ground`; `Box & Sphere` too until step 69b-1 made its folds two switches in Folds) carry an inline `SectionSwitch` in the heading (implemented as a capsule `Button` through `FileMenu.afterEditing`, keeping `InspectorCheckboxTests`'s `toggleRow` guarantee intact) and default collapsed on fresh launch. Collapsed status pills (`InspectorStatus`) compare against the model's `withDefaults` helpers so new settings never drift. **Field of view** stays in `Camera` rather than moving into `Lens`, keeping it on the `Camera` timeline track, under `Reset Camera`, and under `InspectorMarkTests.everySectionBelongsToOneTrack` (the collapsed `Coordinates` group it sat above until step 72-1 is gone: below, "Camera is two sections on tiles"). Inactive secondary rows (`Ripple size`/`Pattern` at `Ripples = 0`, `Halo size` at `Halo = 0`, `Top color`/`Slope angle` under `Slope amount = 0`) hide while zero unless `Show Only Animated Settings` is active, and individual `Mirror planes` tuck into an `InspectorDisclosure` sub-group that auto-opens when animated (`Glitter smoothing` did too, until step 70-2a made it Finish's last tile).
- **Docked, drag-resizable trailing Inspector, ScrollView width lock, and small segmented pickers** (bug fix, 2026-12-18). `Inspector+Colour`'s `gradientSourcePicker` (`Orbit | Cavity | Creases`) was missing `.controlSize(.small)`, so its uncompressed `.regular` width (`344 pt` including label and padding) overflowed the `310 pt` Inspector; during native `ColourSwatch` Brightness slider drags, `ScrollView` and macOS 27's `.inspector(isPresented:)` oscillated by `30 pt` (`314 ↔ 344 pt`), shifting the anchored color popover under the pointer. Adding `.controlSize(.small)` to `colouringPicker` and `gradientSourcePicker`, locking `ScrollView` and its content to `shownWidth` (with `.clipped()`), and hosting `Inspector` as a docked trailing pane in `ContentView`'s `HStack` (`280–420 pt`, default `310 pt`, capped at `340 pt` on compact windows `< 1050 pt`, remembered in `UserDefaults`, local drag state with zero per-pixel `@Observable` writes, double-click leading divider to reset) eliminates the oscillation completely and matches the left Studio Drawer's flush Darkroom chrome.
- **Quick chips and slider contrast** (step 52c; its text-only tab pills were replaced by step 68c's symbol-and-name tabs, which keep the names that removed the icon guesswork). The Material buttons (seven since step 70-2a) and Lighting Mood chips (six since step 90, two to a row) use plain `HStack` rows instead of `LazyVGrid` so `InspectorRow`'s `.firstTextBaseline` keeps row labels flush with the top row of chips, and subtle borders on `SliderBar` and the top `Mutate` strip keep contrast crisp in both Darkroom and System Light mode.
- **Darkroom chrome, independent `Studio | Mix | Edit | Animate` toolbar toggles, collapsed Viewport Quality popover, and floating HUD** (step 52a, refined 2026-12-18; owner, 2026-12-18). The window defaults to Darkroom dark chrome (`.preferredColorScheme(.dark)`, reversible via **View → Follow System Appearance**) so mineral colors and dark-backdrop specimens read accurately. One centered 4-pill independent toggle bar (`Studio | Mix | Edit | Animate`) replaces both the radio-style mode switcher and separate left/right sidebar icons—each pill lights up when open, toggles only its own panel (`⌥⌘B`, `⌥⌘M`, `⌃⌘I`, `⌃⌘T`), never closes other panels on wide windows, and remembers the layout across launches. Collapsing View, Samples, Denoise, and HDR into one Viewport Quality popover pill and moving Move (`Camera | Light | Fractal`) and Pin (`⌘B`) onto translucent canvas HUD pills trims the toolbar to five controls (panel toggles, Viewport Quality, Render, Undo History, and Shortcuts); below 1050 pt wide, opening Studio or Inspector auto-closes the opposite side panel and shrinking into compact width keeps whichever side panel was opened or chosen more recently so the viewport stays unobstructed.
- **One inspector, on the right; sections before tabs.** By step 34a the Surface tab held one
  section of about twenty rows, colors and shine mixed. It fitted on one screen, so it became two
  sections (Color, Finish), each with its own Reset, not two tabs. A second settings panel on the
  left was weighed and not taken: it would take about 300 points from the picture, and the Mac's
  habit is choosing things on the left, editing them on the right. A left sidebar is still open
  for things to browse and pick from (presets, step 45's strip of random results). The Light tab
  (about one and a half screens with the ground on) stayed whole then; step 68c gave fog and
  the ground the World tab and kept the sky with the lights: the sky lights the scene and
  Warm / Neutral / Cool set the sun and sky together. The Shape tab, the longest, waits for the
  shape review (steps 41–42).
- **A section's Reset is listed in the model, one list per section** (`Fractal.Section`,
  `Lighting.Section`, and Material's two halves), with a test that every setting is in exactly one
  list (step 34d; since step 68b the center is the one that depends on another section's, the
  planes: "Fractal's Reset puts Center…" below). Written by hand in each section, two had drifted: Fractal's Reset put back the
  whole fractal, and Base Shape's a box of size 1 where the default shape is 0.45. Ground,
  Lens, Placement and Camera each reset a whole part, keeping at most a field or two they
  name (Show, the ground's height), so they need no list. Post's six sections each name their
  few fields in place (step 72-2).
- **Tooltips, not "?" buttons,** which would add a column of icons; tooltips are the Mac's way.
  They are written for someone making pictures, not someone who knows fractals or rendering: what
  you'll see, not how it is worked out; at most one technical word, explained; never the label
  again; one or two sentences, about 25 words (step 34c). The Shape tab's came in step 34c-2,
  ahead of the shape review, so the tab is explained while it's in use; the review (step 42)
  rewrites the tips of the rows it cuts, renames or changes.
- **The tooltip is a required argument, not a modifier,** so a new row can't be built without one;
  a source test covers the way around it, a bare `LabeledContent` (step 34c). Since step 34c-2
  it can't be nil either: with no row left waiting, an optional was only a way to forget one.
- **Eight tabs in two rows of four, a symbol above each name: Fractal, Transform, Color, Surface
  over Light, World, Camera, Post** (step 70a; the
  [Surface review](../research/surface-review.md#start-with-eight-tabs)). Six in one row came
  first (step 68c; UI-010 and UI-011 of the [inspector review](../research/inspector-review.md)):
  Shape, Surface, Light, World, Camera, Post, each answering one question, from what am I
  building to how do I finish the picture. Step 70a split Shape into Fractal (Fractal, Base
  Shape, Folds, Detail Iterations) and Transform (Fold Transforms, Space Warp, 4D Slice, Cutout,
  Placement) and took Color out of Surface, which kept Finish and Cut Face (step 70-2a split Finish into six sections: [Surface](surface.md), Decisions). It came before the
  other tabs' redesigns so each is judged on the real layout, and Color gets a tab to itself for
  the gradient ramp editor. Both steps moved whole sections and redesigned none: in step 68c Fog
  and Ground went to World and Post to its own tab (it was on Camera since step 22c, when Camera
  was the shortest tab). New light and sky-light settings go on Light, what
  surrounds the shape on World, color and gradient settings on Color, other material settings on Surface, lens settings on Camera, and what
  is done to the finished picture (bloom among it) on Post.
- **World is three sections on tiles: Backdrop, Fog, Ground** (step 71-2, from the World
  walkthrough: [inspector review](../research/inspector-review.md); recommended, owner OK'd,
  2026-12-27). Backdrop came whole from Light and is first: what is behind the shape, then
  what lies between, then what is under it. It gained Match Sky, Keep when applying a Mood and
  a link to Light's Sky Light, the sky's one editor ([Sky and fog](sky-and-fog.md),
  Decisions). Ground's rows run where it is (Height, Touch Shape), how far it reaches (Shape,
  Radius), what it is made of (Color, Roughness, Metal), then ripples last, so the rows
  ripples add push nothing else down; no group heading, the Ripples tile's own name being
  one. A tile that shares a row with its parent dims where it does nothing instead of
  appearing (Directionality, fog's Tint and Tint brightness since step 87, Ripple size, Radius, Wind direction for Rings), by Halo size's
  rule from step 71-1. Pattern and Shape stay the system's segmented pickers inside a tile:
  both fit at 280 points, and the control channel still `choose`s from them under the names
  they had. A key that changes only the backdrop opens World, and its red dot is World's
  (`InspectorTab.backdropSettings`).
- **Camera is two sections on tiles: Camera, Lens** (step 72-1. From the Camera walkthrough:
  [inspector review](../research/inspector-review.md)). The camera's orbit numbers are
  always-visible tiles, no longer a collapsed Coordinates group ([camera.md](camera.md),
  Decisions). A value a section works out and doesn't set (Position, Focus at) is a line of
  its own under the tiles, its name small as a tile's is (`tileReadout`), hidden under Only
  Animated as a note is. Bokeh is a menu tile beside its angle, both dimmed at Aperture 0 by
  the rule every inert control shares (`dimsInertControls`: live while the clip has keys, the
  Mixer holds a scene B, or Only Animated is on). Distance, like Target, has no bar.
  The Lens section ends with a link that opens Post, hidden under Only Animated ([lens-and-post.md](lens-and-post.md),
  Decisions), with the Optics section open, which holds the rows it names (step 72-2). The control channel finds every
  tile under the name its row had (`Target X`, `Bokeh`); the Coordinates button is gone.
- **Post is six sections on tiles** (step 72-2): Tone, Grade, Tone Curve, Bloom, Optics,
  Grain. The order, the reasons and what the control channel still answers to:
  [lens-and-post.md](lens-and-post.md), Decisions. A channel switch (All / R / G / B) is the
  system's segmented picker inside a full-width tile, as Ground's Shape is.
- **A number tile can go without its name** (`ScrubField.showsLabel`, step 71b-2a): in the
  Light Stack each row names its light, so the brightness tile is the number alone, one line
  high. It is the same value as the named tile further down, under a name of its own for the
  control channel (`Sun Brightness` beside `Lights/Brightness`). The stack and why Sky and
  Emissive only open their sections: [lights.md](lights.md), Decisions.
- **Light is four sections on tiles: Mood, Lights, Sky Light, Global** (step 71-1, which made
  Backdrop a fifth; step 71-2 moved it to World.
  From the Light walkthrough: [inspector review](../research/inspector-review.md)). The Sky
  section, which step 68c left whole on Light, held four things. The mood and color chips set
  the sun and the extra lights too, so they are a browser of their own above Lights, like
  Surface's Material, with no Reset. The backdrop is a section with its switch in the heading,
  so the World step can move it whole. Bounces and Emissive multiplier hold for all the light
  at once and are Global. Halo stays with the sky: it is the sun's glow, but its keys are on
  the Sky track, and a heading belongs to one track. Each Reset covers what its section shows;
  Reset Backdrop keeps the switch, as Reset Fog keeps Fog's. Azimuth and Elevation are tiles
  in place of the collapsed Angles group: two tiles are as tall as the closed group was.
  Halo size keeps its place and dims at Halo 0 (it was hidden there as a row): appearing, it
  would halve the Halo tile under the mouse in the middle of a scrub.
  The control channel still takes every name a Sky row, swatch or heading had
  (`ControlRegister.olderNames`); the Angles group's button is gone and has none.
- **A tab goes by setting, not by timeline track** (step 68c): the Sky track is on Light and on
  World, and since step 70a the Shape track on Fractal and Transform and the Surface track on
  Color and Surface, so a dot per track would light both. A key that changes something on its
  lane's own tab opens that one (Fractal for the Shape lane, Surface for the Surface lane);
  otherwise the tab of what it changes. Tracks and saved files are as they were: where a
  control appears changes neither.
- **The shape's sections are in the redesign's order** (UI-012; step 68c): Fractal, Base
  Shape, Folds, Fold Transforms, Detail Iterations, Space Warp, 4D Slice, Cutout, Placement
  (the three in the middle were five until step 69b-1 merged and renamed them). Step 70a kept
  the order within each of its two tabs and moved Fold Transforms to the head of Transform.
- **Only Animated is a footer, there only while the clip animates something** (step 68c): the
  tabs need the whole width, and a switch that can do nothing takes no room.
- **The minimum width stays 280 points** (owner, 2026-12-25, from pictures of the six tabs at
  280, 300, 310 and 420 points, where each got about 42 points and its name was 10-point text).
  With four to a row each tab gets about 63 points at 280, so a name is 11-point text under a
  15-point symbol (step 70a; sizes left to Claude, owner, 2026-12-26): "Transform", the widest,
  nearly fills its tab there in the selected tab's heavier weight. The second row makes the tab
  bar about 50 points taller than the one row was.
- **The Mutate bar has three scopes, Shape, Surface and Light, and Surface's two halves** (steps 68c, 70c): Mutate Light
  leaves fog and the ground alone, so World has nothing for it to vary. Both halves of a split
  tab show their scope's bar, Mutate Shape on Fractal and Transform and Surface's on Color
  and Surface (recommended, owner OK'd, 2026-12-26; step 70a). Step 70c added the narrower
  scopes there: a menu of Surface, Colors or Finish, one choice shared by the two tabs
  (`StudioState.surfaceMutationScope`, not remembered between launches, as Strength isn't).
  Beside that menu the button is the dice alone, named "Mutate Colors" and so on to VoiceOver,
  the tooltip and the control channel: button title, two menus and the grid button need about
  320 points, and the panel's default width is 310.
- **A remembered tab named "look" opens Surface** (`InspectorTab(remembered:)`): the Look tab was
  split into Surface and Light, and the old name is still in people's preferences (step 22c).
  **"shape" opens Fractal** the same way (step 70a), and the control channel's `tab shape` too,
  so older scripts keep working (recommended, owner OK'd, 2026-12-26). The Color tab's word
  there is `color`, as on screen.
- **⌥⌘1–⌥⌘8 count in reading order**, the top row and then the bottom (recommended, owner OK'd,
  2026-12-26; step 70a). ⌥⌘8 is also macOS's Accessibility Zoom toggle, which is off unless
  someone turns its shortcuts on; then macOS takes the key and Post is reached by a click or
  the View menu.
- **The View menu holds every panel's show/hide item, and the eight tabs in a submenu**
  (step 73-3; recommended, owner OK'd, 2026-12-28). Studio Drawer, Mixer, Inspector and
  Timeline come in the toolbar pills' order, then the Pins Strip; before, the Studio Drawer's
  and the Pins Strip's were in the Studio menu, so "where do I show a panel" had two answers.
  The tab items sit in **View → Inspector Tab** to shorten the menu; a submenu's items keep
  their shortcuts (⌥⌘1–⌥⌘8). A control-channel script that named `Studio > Show Studio
  Drawer` or `View > Camera` uses `View > Show Studio Drawer` and `View > Inspector Tab >
  Camera`.
- **Number rows are one strip with the name on the bar,** drawn by Foldscape instead of the system
  slider. Before, each was two lines (label and box, then a slider), which made every tab about
  twice as long. Three looks were compared on screen: the two-line rows, this strip, and a strip
  that kept the label column. This one is the shortest and its bar is nearly twice as long as
  beside a label column, so a pixel of drag moves the value half as far. The price is the last
  known limit above (step 28a).
- **The number sits beside the bar, not on it:** a number on the bar that could be clicked to type
  would make the bar's right end undraggable (step 28a).
- **The fill starts at zero whenever zero is inside the bar's range, by rule,** so no row has to
  ask for it (step 28a).
- **Bars are chosen from render sheets, not by feel:** seven renders at places evenly spaced
  along a bar should look about evenly different (`RangeSheets`). Where the top half of an even
  bar looked alike, the bar became curved (the lights' Brightness, Sky brightness) or logarithmic (the gradient's Repeat); Grain's bar was cut from 10 % to 5 %; Fog
  Distance and the ground's Radius were widened to their typing limits (1000 and 50), because
  Megastructure needed them. Typing limits and defaults didn't change, so no saved scene does
  (step 28b).
- **The curve is a square, not a cube or a logarithm.** A logarithmic bar can't reach zero, and
  zero is "off" for a brightness. With a cube the first three of seven tiles looked alike; with
  a square none did (`SliderTravel.curvePower`, step 28b). Two glow bars are steeper (step
  70-2b's sheets; recommended, owner OK'd, 2026-12-26), because a glow's useful values are a
  hundredth of its range: the Emission driver's Low and High use a fourth power (on the square
  the second of seven tiles was already washed out; 0–0.1 now has the first 30% of the bar),
  and Cut Face Emission a cube (with a fourth power its first two tiles matched). A far
  light's Size is a cube too (step 71-3, below). A gradient
  stop's Emission keeps the square.
- **Backlight and Glitter smoothing are curved, 0–1** (step 70-2b; the Surface review, UI-031).
  Backlight's straight bar jumped at its first tile and then looked alike. Glitter smoothing
  is curved by the owner's choice (2026-12-26), from *Rime* in the review, where 0.25 already
  changed the facets a great deal; on the sheets' default scene the straight bar stepped more
  evenly.
- **A headlight's Brightness bar ends at 4, other lights' at 8.** A headlight is at or near the camera,
  and with fall-off 1 the default shape is nearly white at 1.5 and blank white at 4; a sun or a fill light gets there at about 8
  (step 28b).
- **A bar the sheets render is defined once** (`InspectorBars.swift`), and the row and
  `RangeSheets` both read it. Typed in both places, the two could disagree unseen, and the bar
  judged on a sheet was then not the bar in the window (step 29).
- **A headlight's Beam width is logarithmic, 10° to 360°** (the box takes 5° to 360°; no reason
  was recorded for the bar starting at 10). On its sheet every step from 10° to
  about 70° changed the picture and nothing did above 110°, so the spots get most of the bar;
  its right end is the all-round light a new headlight starts as. Soft edge and Fall-off are
  even from 0 to 1: their seven tiles looked evenly different (step 29). Its Distance is curved,
  0 to 1 (the box takes up to 2): inside a hollow the useful values are small. Its Size runs
  straight to its own 45° limit; a far light's bar is curved (step 29b).
- **A far light's Size bar (the sun's, and a directional extra light's) is curved, 0–90°,
  and so is its limit** (step 71-3; it was a 0–15° bar under a 45° limit since 2026-12-05).
  In 13 of 83 lit gallery pictures the size had been typed past the bar's 15° end. A sheet at
  15°, 25°, 35°, 45°, 60° and 90° with the ground on and the sun low at the side, on the
  default scene, Megastructure, Brain Coral and Sierpinski Octahedron, showed a different
  shadow at every step: a shaped one at 45°, a soft pool at 60°, almost none at 90°, with
  more grain in the shadow the wider the light. The bar's curve is a cube, not the usual
  square, so 0–15°, where a shadow's edge changes most, keeps 55 % of the bar (the square
  would leave it 41 %). A headlight's Size is its bulb and keeps 45°. The sheet's "Sun size
  on the ground" row is the one to look at: with the sun behind the camera, as in both sheet
  scenes, almost no shadow shows.
- **Looked at with 640-pixel tiles and kept** (2026-12-05), after 240 × 160 tiles showed no difference:
  - Slope angle (1–90°), with a red top color at Slope amount 1: nothing changes below about 30°
    on either shape, then it changes evenly to 90°. That comes from the shapes having few
    near-flat tops, not from the bar: a shape with flat tops uses the low end.
- **Why a bar is shorter than its typing limit, where a reason was recorded.** Found in the
  code comments and the commit history (looked up 2026-12-02):
  - Chosen on the ripple sheets (step 30c): the ground's Ripples (0–0.3 of 1) and Ripple size
    (0.02–5 of 0.01–10); [Ground](ground.md), Decisions.
  - Chosen on `RangeSheets` (step 49): each fold plane's Offset (−0.6…+0.6 of −2…2); [Shape](shape.md), Decisions.
  - Chosen on step 28b's sheets (the entries above): a headlight's Brightness (4) and Grain
    (5 %). For the other lights' Brightness (8) and Sky brightness (2) the
    sheets chose the curve and kept the end the bar already had.
  - Chosen on `RangeSheets` (step 72-3): Aperture (0–8 % of 50 %, curved) and Chromatic
    aberration (0–2.5 % of 5 %, curved); [Lens and post](lens-and-post.md), Decisions.
  - Chosen on `RangeSheets` (step 87): fog's Start (0–2 of 10) and Tint brightness (0–2 of
    10, curved like Sky brightness); [Sky and fog](sky-and-fog.md), Decisions.
  - Fold Transforms' rotations and Rotation Step, ±45° of ±180°: "the small twists that
    give useful shapes" (a comment in `Inspector+FoldTransforms.swift`; no comparison recorded).
    Rotation Step was widened from ±30° because Megastructure's −40.7° sat pinned at the end
    (step 11b).
  - Looked at on step 28b's sheets and kept, with no reason written down beyond that: Halo
    (0–5 of 20), Halo size (2–45° of 1–60°), Hug ground (0–4 of 10), the ground's Height (±5 of
    ±20), Exposure (±4 of ±10 EV), Vignette (0–2 of 4), Lift (±0.2 of ±0.5), Gamma (0.5–2 of
    0.2–5), Gain (0.5–1.5 of 0–4).
  - No reason found; each was set when its row was first added and may be chosen again on a
    sheet: Focus (0.1–10; the camera's Distance was 0.01–20 until step 72-1 took its bar away), the low end of the ground's Radius (0.5), and among the shape's settings Thickness
    (0.01–1 of 2), Rounding (0–0.5 of 1) and Cut radius (0–1 of 2), which wait for steps 41–42.
- **The Shape tab's bars were left alone in step 28b:** a range that is right for one shape is
  wrong for another, so they need sheets across the presets (the shape review, steps 41–42).
- **No scroll-to-nudge on a bar:** it would fight scrolling the inspector
  ([ideas.md](../ideas.md)) (step 28a).
- **Other rows use a fixed 92-point label column** (`InspectorRow.labelWidth`), not
  `.formStyle(.columns)`: that style makes the column as wide as the longest label, so one long label
  pushed the controls past the edge of the panel (step 12c).
- **An undo mid-drag is noticed by the dragging view, through one count for the app** (bug fix,
  2027-01-01). Before, each movement after the undo was an undo step of its own and cleared Redo.
  The picture and the light ball note `AppState.pictureDragDiscards` at the press and ignore their
  drag once it differs. A slider bar can't read an `AppState`: it is handed a value and an
  `onDrag` through its row or a color popover. Passing the count down as well would touch some
  twenty-five call sites, and a forgotten one would fail silently. So the count for value drags
  is the app's (`DroppedEditDrags`, beside `EditDrag`), not a window's: one mouse drags one thing
  at a time, and a drag only asks whether the count changed. Rejected after a review: a flag in
  `AppState` that ignored every edit between the undo and the drag's end. It also swallowed a
  load, a key edit or a control-channel command arriving meanwhile, while their side effects
  (the file's name, the cursor) still ran, and a drag that never reported its end left it set.
- **Value drags are built on `EditDrag`** (step 68a-2). It holds the open-once, close-once and
  wait-for-typing rules that each fixed a real bug, as a value with tests. A new draggable number
  uses it rather than its own flags. The tone curve's graph and the color wheel use it too: both
  kept flags of their own until 2026-12-27, without the wait for typing.
- **The tab bar and the row functions have files of their own** (step 68a-2): `InspectorTabBar.swift` holds the tabs (step 68c
  rewrote them there) and `InspectorRows.swift` holds the row functions, so each change
  stays out of `Inspector.swift`.
- **The pill segment label and the panel resize handle are written once** (step 68a-2): change `pillSegment` or `PanelResizeHandle`, not one user of it.
- **Number tiles replace number rows, a section at a time** (step 68b; owner, 2026-12-24: scrubbable
  number fields in place of the tactile instruments first planned). Three numbers fit across the
  280-point inspector where a row holds one. Fractal is first; a section keeps its rows until its
  tab's step.
- **A tile with a bar scrubs by a share of its range, as Blender's sliders do** (checked in
  Blender's source, its interface handlers file, 2026-12-25). Blender has two rules: a slider
  (`numedit_but_SLI`) crosses its range in its own width; a plain number field
  (`numedit_but_NUM`) moves 0.01 × a step picked by hand for each setting per pixel, whatever
  the range (location 0.01, focal length 1, bevel width 0.001), and a whole number 1 per 16, 2
  or 1 pixels by the size of its range. Tiles for settings with no natural range are the
  second kind: Position, the ground's Height and fog's Distance (below, "Position is the first
  tile without a bar").
- **A scrub is measured in points, not tile widths:** 200 points for the whole range
  (`SliderTravel.scrubDistance`). A tile is about 83 points wide at 280, so its own width as the
  ruler would make every value three times as touchy as on a bar. The bar's slow-down by moving
  the pointer away isn't on a tile: Option does that, and a tile has no "away" in a row of three.
- **The pointer is hidden and held still from the press to the release** (owner, 2026-12-25,
  after Softness, then named Smoothness, took three strokes to cross its range beside the window's edge; Blender's
  number fields are the owner's reference: the pointer vanishes at the click and comes back in
  the same place). Nothing gives it back mid-drag: a rule that did so for a device reporting no
  movement (a pen tablet) was removed, a mouse matters more (owner, 2026-12-25).
  Not while Foldscape is in the background, where a scripted drag would freeze the pointer of
  whoever is working. A drag's movement is read from the pointer's location when that changes and
  from `NSEvent.deltaX` when it stands still: a scripted drag's `deltaX` came without its sign.
- **A click types, so Option-click resets** (recommended, owner OK'd, 2026-12-24): a double-click,
  the bar's reset, would open the box twice.
- **Arrow keys work while the box has the keyboard, not on a focus of the tile's own** (recommended,
  owner OK'd, 2026-12-25): Tab already walks the boxes, so no second focus ring to learn. Escape
  cancels typing on a tile only; the other number boxes are left as they were.
- **No scroll to nudge on a tile either** (recommended, owner OK'd, 2026-12-25): it needs an AppKit
  piece and fights scrolling the panel, and the tile has drag, Option, typing and arrow keys
  ([ideas.md](../ideas.md)).
- **Fractal's Reset puts Center on the active symmetry's Vertex form** (UI-009; recommended, owner
  OK'd, 2026-12-24), where it had always put the dodecahedron's center, lopsided on any other
  mirrors. The default scene's own symmetry takes the default center itself, so resetting the
  default scene changes nothing. **With mirrors edited by hand it leaves Center alone** (owner,
  2026-12-25): no form is theirs, Brain Coral's three planes among them, and (1, 1, 1) or the
  dodecahedron's center would be as arbitrary as each other.
- **Fractal's ranges were chosen on render sheets** (step 69a-2; UI-005 to UI-008 of the review;
  recommended, owner OK'd, 2026-12-25), on the default shape and Brain Coral:
  - **Softness is the name on screen** of what was Smoothness, which read as a render quality
    setting; the saved key stays `foldSmoothness`. **Its tile scrubs straight over 0 to 0.3**
    (typed 0 to 2). Four bars were compared, seven tiles evenly spaced along each: curved to
    0.6 (the bar before; the first three tiles looked alike and the last three were featureless
    blobs), curved to 0.3 and a cubic curve to 0.6 (the first four alike in both), and straight
    to 0.3, the most even on both scenes. The 84 gallery stills the review counted went no
    higher than 0.166.
  - **Center scrubs 0.005 a point and an arrow key moves it 0.025.** A step of 0.025 in
    Center Y is a visible change on both scenes, and the ±2 range crossed in 200 points gave
    0.02 a point and 0.04 a key press. The range and the signed bar stay ±2.
  - **Scale keeps its speed** (0.01 a point, 0.001 with Option): on Brain Coral from 1.75 to
    1.85, steps of 0.02 changed the picture gently and steps of 0.002 not visibly.
  - **At 0 iterations the Iterations tile reads "Base shape", and Scale and Center dim.**
    Rendered there at 300 × 200, changing Scale changed no pixel and Center Y one at most;
    Softness changed 6 to 42 of 60,000, so it stays live, and so does everything else (Radial
    color changed 3,265 on the default shape). The tiles don't dim while the timeline has keys
    or the Mixer a scene B: a key at 0 iterations still gives the in-between frames its Scale
    and Center (found in the step's review).
- **Symmetry and Form are two menus, in Fractal** (step 69a-1; UI-013 and UI-014 of the review;
  recommended, owner OK'd, 2026-12-24). Before, one Symmetry menu in Fold Planes (now Folds) held a submenu
  per symmetry with the four forms in each, so changing the form meant choosing the symmetry
  again. Picking a Symmetry keeps the Form and goes to Vertex from Custom, where Reset puts the
  center. Picking a Form moves the center only: it leaves fold passes above what the symmetry
  needs. The Form button shows the short name ("Truncated"), the menu the solid's: "Truncated
  icosahedron (football)" is wider than half a 280-point panel.
- **Base Shape shows only the chosen shape's numbers, as tiles, under that shape's names** (step
  69a-1; UI-016): Radius for a cylinder's, a ring's and a sphere's Size, Height, Thickness or Tube Radius.
  A sphere (step 69d) has the Radius tile alone.
  **The tile shows the stored number, half the extent** (recommended, owner OK'd, 2026-12-25),
  not the full height: timeline keys and the Mixer show the stored one, and a tile that doubled
  it would disagree with them.
- **Rounding scrubs up to where it stops doing anything** (step 69a-1; UI-017; recommended, owner
  OK'd, 2026-12-24), `BaseShape.roundingLimit`, where its bar ran to 0.5 whatever the shape. A
  stored value past the limit is never rewritten by opening, animating or resizing: only an edit
  of Rounding itself changes it. Bevel has the same rule: the shader caps it at the box's Size.
- **A morph left by Keep Mix has a Morph % tile** (step 69a-1; owner, 2026-12-25), where it was a
  line of text that only choosing another shape or Reset could end. Either end of the tile ends
  the morph, since a morph exists only strictly between its ends.
- **Folds, Fold Transforms and Detail Iterations** (step 69b-1; UI-018 to UI-022 of the review;
  recommended, owner OK'd, 2026-12-24 and 2026-12-25). Five sections became three:
  - **Menger, Box and Sphere are three switches in Folds**, each with its numbers beside it. The
    Box & Sphere heading switch is gone: it turned both folds on again after one was switched off.
  - **A fold's number shows where its fold is on**, in Folds, in Detail Iterations or in both with
    a line saying it is shared; never a second copy of the value. Before, a detail fold's number
    appeared in a Fold Planes or Box & Sphere section that could be closed.
  - **Fold Transforms runs After, Rotation Step, Between, Before**: by how much each is used,
    not the order they run in. Before was zero in all 84 gallery stills the review counted.
  - **A section's Reset puts back what it shows** (recommended, owner OK'd, 2026-12-25): Mid-fold
    went to Fold Transforms' Reset with its rows, the box and sphere folds to Folds'. The shared
    fold numbers are Folds' to reset (Known limits).
  - **Passes is inside the Mirror Planes disclosure**, whose heading shows both counts: picking
    a Symmetry sets it, so it matters mostly with mirrors edited by hand.
  - **A mirror plane moves by arrow buttons, not by a drag** (step 69b-2; recommended, owner
    OK'd, 2026-12-25, in place of the drag agreed on 2026-12-24). A plane's tiles take every
    press for scrubbing, so a drag would need a handle and gesture code of its own; the list
    holds seven planes at most, gradient colors already move by buttons, and a button is one the
    control channel can press. A move changes the scene at the cursor only, as Add Plane and
    Remove Plane do: planes have no identity beyond their place in the list and keys can hold
    different numbers of them, so "the same mirror in every key" has no meaning to apply.
  - **Detail Iterations counts main iterations** ("3 main · 9 detail"; `IterationSchedule.split`):
    After is kept when Iterations goes below it. The line is in the open section and the
    collapsed heading's pill; in the open heading it wouldn't fit beside the key arrows, Reset
    and the switch at 280 points. The detail mirrors read "Use Main" and "Cubic" (were "Same as
    main" and "Cubic (abs)").
  - **Shifts scrub at Center's speed** (0.005 a point, 0.025 an arrow key), since both move the
    copies; a guess until tuned by hand, as the other new tiles' speeds are.
  - **The timeline names the renamed groups' settings by the new words**: "Rotation after
    folds", "Shift before folds", "Rotation between folds", "Detail iterations", "Detail after
    iteration", "Detail mirrors". The folds' numbers keep their full names there ("Fold
    passes", "Menger split", "Box fold limit", "Detail scale"): a bare "Split" or "Scale"
    would be ambiguous in a list. Saved keys and tracks are unchanged.
- **Space Warp, 4D Slice, Cutout and Placement** (step 69c; UI-023 to UI-026 of the review;
  recommended, owner OK'd, 2026-12-24 and 2026-12-25). The last four Shape sections on tiles:
  - **Mirror Repeat is three axis buttons, and the file keeps its mode and three flags**
    (recommended, owner OK'd, 2026-12-25). Dropping the mode from the model would have changed
    a saved key, a timeline track, a blend rule and every built-in preset for something only
    the buttons needed; Batch E moves controls and leaves keys and tracks alone. Turning the
    last axis off puts the mode and flags back as a new scene has them, where leaving "Mirror,
    no axes" would have marked the section Modified after on and off again.
  - **Position is the first tile without a bar** (owner, 2026-12-25: Position only): 0.01 a
    point, Blender's speed for a location, and 0.05 an arrow key. Step 71-2 added the two
    the plan named for World: the ground's Height at Position's amounts, and fog's Distance,
    a guess to tune in use (owner, 2026-12-25). Step 71-3 made fog's a share of the value,
    1 % a point and 5 % an arrow key, because its first 0.5 a point could not reach anything
    below about 1, and lowered its floor from 0.1 to 0.01: on a sheet from about 1.5 units
    away, 0.03 was the thickest fog that still showed the shape and 0.01 a flat wash, which
    a view ten times closer turns into haze (fog scales with distance exactly). The other candidates (Cutout's
    Offset and Center, the inversion's Center, Spacing, Max Distance) keep the bars chosen on
    range sheets.
  - **Cutout's mode is three buttons, not the system's segmented control,** which keeps its
    own width on macOS 26 however wide its frame (seen at 280 and 420 points), so it couldn't
    be the full-width selector the review asked to try. Off shows the buttons alone; Slice and
    Sphere each add two rows, so changing mode moves nothing below. The control channel presses
    `Cutout/Slice`; there is no `Mode` menu to `choose` from.
  - **Flip Side and To Origin** are the names of what were Flip and Center: beside a Center X
    tile a Center button read as a fourth number.
  - **Warp Axis always shows,** beside Twist and Bend, where it showed only once one was not 0:
    the row keeps its three places.
  - **Placement's turn is called Rotation,** in the section and in the timeline ("Rotation y"),
    and Size shows as a multiplier, 0.25× to 4×, on the logarithmic bar it had. The 4D center
    is "Center W" in both places. Saved keys and tracks are unchanged.
  - **The link to the cut face goes both ways** since step 70-2b: Surface → Cut Face has
    **Edit Cutout in Transform** (**Set Up Cutout** while Cutout is off).
- **Color tab, Palette Library, and shared Batch E inspector rules** (step 70-1;
  [Surface review](../research/surface-review.md) UI-030 and
  [Batch E foundation review](../research/batch-e-foundation-review.md) findings 4, 5, 9):
  - **Four full-width sections on Color** (recommended, owner OK'd, 2026-12-26; **Palette Library**
    named by owner, 2026-12-26): **Palette**, **Palette Library** (collapsible 3 × 8 grid of 24
    palettes replacing the `Palettes…` popover, with `Harmonize`, `From Photo…` and, since step 70c, `Colors only` in its header
    and a fixed-height hover name strip below), **Color Mapping**, and **Upward Tint** (collapsed
    by default with default `Slope amount = 0` and an active status pill). Dropping the 92-point
    left label column fits every Color control cleanly at `265 pt` (280 pt with always-on scroll
    bars). Each setting section resets only its own settings (`Palette`, `Color Mapping`, `Upward
    Tint`).
  - **Group headings stay under Only Animated while something in the group changes, and empty tile
    rows collapse** (recommended, owner OK'd, 2026-12-26): `groupHeading(_:marks:)`,
    `groupRows(marks:)`, and `ScrubFieldRow(marks:)` keep Fold Transforms' `After`/`Before`
    headings (and Space Warp's `Mirror Repeat`) readable without shrinking narrow tile labels or
    leaving stacked empty-row gaps.
  - **One dimming rule for inert controls (`dimsInertControls`)** (recommended, owner OK'd,
    2026-12-26): inert controls never disable while the clip has keys, the Mixer holds a scene B,
    or Only Animated is on.
  - **At most three tiles in a row** (recommended, owner OK'd, 2026-12-26): Detail Iterations
    wraps its four fold tiles into two 2-up rows (`Split`/`Limit` over `Outer`/`Inner`) when all
    three detail folds are on.
- **The tactile instruments first planned for Batch E were dropped for number tiles** (owner,
  2026-12-24): the Symmetry Triangle, the 4D Unfold rotary dial and Tilt Pad, the Cutout
  Orientation Sphere, the on-canvas ghost Cutout plane and ViewCube, the Neutral Material Pad,
  the Interactive Gradient Strip, the Kelvin Temperature Strip, the Focus & Depth-of-Field
  Scale and the 3-Zone Color Grading Wheel. The exposure histogram and focus peaking that came
  with them were not built in Batch E either. Three of these are planned steps since
  (`docs/plan.md`): focus peaking (Step 102) and the histogram (Step 109); Kelvin was built in
  step 84 as a Temperature strip in a light's color editor ([Lights](lights.md), "Color by
  temperature").
  The light balls, color swatches and gradient ramp stay.
- **A new feature is a step of its own, not a rider on a tab's step** (owner, 2026-12-24):
  Batch E's tab steps rearranged what existed. The new features became the batches after it
  ([plan.md](../plan.md)).
