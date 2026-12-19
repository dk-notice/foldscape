# Inspector

## What it does

The inspector is the panel on the right of the window that holds the scene's settings, on four
tabs: Shape, Surface, Light and Camera. This page is about the panel itself: its rows, its slider
and why it is laid out as it is. What each setting does is on its feature's page.

![The window in Darkroom mode: left Studio Drawer on Presets, default Fractal Dodecahedron viewport with floating HUD, and right Inspector on the Shape tab](../images/window.jpg)

## How to use it

Every tab, section and row is listed in [controls.md, Inspector](../controls.md#inspector), with
how the number rows, color swatches and checkboxes behave. In short:

- Drag the Inspector's leading divider (`280–420 pt`, default `310 pt`, remembered across launches)
  to resize the panel, or double-click the divider to reset its width.
- Click a tab pill (**Shape**, **Surface**, **Light**, **Camera**), or press ⌥⌘1–⌥⌘4. A section's
  heading opens and closes it; **Reset** puts its own settings back and leaves the other sections'.
  While Show Only Animated Settings is on, headings don't open or close and Reset is hidden (it
  would reset the hidden rows too).
- On **Surface → Finish**, six one-click **Material** quick chips (**Chalk**, **Satin**, **Stone**,
  **Glazed**, **Gold**, **Copper**) highlight when matched and sit above **More finishes…** (all
  eleven presets). On **Light → Sky**, four camera-relative **Mood** chips (**Pure Black**,
  **Charcoal**, **Rim Lit**, **Golden Hour**) sit above the **Warm / Neutral / Cool** color chips.
- At the top of the **Shape**, **Surface** and **Light** tabs sits a **Mutate** bar (Gentle / Medium /
  Wild strength, plus a 3×3 Variations button) for exploring that tab's settings visually in one
  undo step ([Visual hunting studio](studio.md)).
- A number row is one strip: drag the bar, or click the number to type. Move the pointer above or
  below the bar while dragging, or hold Option, for fine control. Touching any slider while the
  timeline is playing automatically pauses playback at the shown frame and edits from there.
- With a timeline, a red dot left of a row means it changes in the clip, and a tint means the
  selected key changes it. A heading's ◀ ◆ ▶ step through its track's keys, and the filter
  button at the right of the tabs shows only what changes in the clip
  ([Timeline and video](timeline-and-video.md), How to use it).
- Rest the pointer on any row for a tooltip: what the setting
  does and, where it helps, which way to move it ("0: all sharp. A little makes the fractal look
  small, like a macro photo").

## How it works

Each section is an `InspectorSection` whose rows are built only while it is open. Which sections
are open and which tab shows are viewing choices: remembered across launches in the app's
preferences, not saved in scene files and not undone.

A number row is a `SliderRow`: a `SliderBar` (the bar, drawn by Foldscape, with the setting's name
on it) and beside it a `NumberField` for typing (clicking into the box selects its value, as Tab
does, so typing replaces it; a second click places the cursor). A row is given one `SliderTravel` (its range,
kind and step), which holds the bar's arithmetic and no views, so tests can check it:

- where a value sits along the bar, and which value a place on the bar means (a whole step on a
  stepped bar). A bar is one of three kinds: **linear** (even in the value), **logarithmic**
  (even in powers of ten, for a range that never reaches zero) or **curved** (the value is the
  range's top × place², so zero is still the left end and the bottom quarter of the range gets
  half the bar; for a brightness or a strength, where 0 means off);
- where the fill starts: at zero whenever zero is inside the bar's range, otherwise at the left end;
- how far a drag moves the value: full speed near the bar, slower the further the pointer is above
  or below it (half speed about 54 points away, a quarter at 114, never below a twentieth), and
  ten times finer with Option held.

A press jumps to the pointer and the drag moves the value from there; with Option the press
doesn't jump. A row reports when a drag starts and ends (`Inspector.drag`), so one drag is one
undo step (the Camera section's rows don't: the camera isn't undone, except where an edit adds a Camera
key; [Files and presets](files-and-presets.md)). A press on a bar first sends a number half-typed in any box.

**Tooltips.** Every row function takes its tooltip as a required, non-optional `help:` argument: `SliderRow`,
`numberRow`, `xyzRows`, `postRow`, `angleRow`, `toggleRow` and `row`, which wraps
`LabeledContent` for menus, swatches, steppers and read-only values. The tooltip covers the whole
row, label and control; a control in it with its own `.help` (a plane's swatch, a fold plane's −
button) shows that one instead. Every color swatch has its own, so `colourSwatch` requires
`help:` too: on a row of two (Sky, Banding) each says which it is, then the row's text ("Horizon:
the sky's color low down. …"). The plane and gradient swatches show their name ("Plane 2 Color"). A row whose label changes with the base shape changes
its tooltip too (Thickness, Tube; Rounding, Bevel). A line of
explanation that sets nothing is a `note`, with no tooltip. The same setting has the same words
everywhere: `Inspector.roughnessHelp` and `metalHelp` serve the surface, each color's swatch and
the ground's Roughness.

Menus and checkboxes are `LabeledContent` rows in the `InspectorRow` style: the label
right-aligned in a fixed 92-point column. Checkboxes go through `toggleRow`, and every checkbox and
every button that changes the scene through `FileMenu.afterEditing`, so a half-typed number arrives before the click
([Files and presets](files-and-presets.md)).

## Files

All in `Foldscape/UI/`:

- `Inspector.swift`: the tabs, which sections are open, the row functions (`row`, `numberRow`, `xyzRows`), `note`, `colourSwatch`,
  `toggleRow` and `drag`, and the timeline marks it passes to the rows.
- `SettingMark.swift`: `.marked(…)`, a row's tint and red dot (step 38c). Every row that shows a
  saved value is tagged with its `SettingName` path (`InspectorMarkTests`).
- `Inspector+Camera.swift`, `Inspector+Fractal.swift`, `Inspector+Placement.swift`, `Inspector+BaseShape.swift`, `Inspector+Cutout.swift`, `Inspector+Slice4D.swift`, `Inspector+FoldPlanes.swift`,
  `Inspector+Transforms.swift`, `Inspector+Colour.swift`, `Inspector+Finish.swift`, `Inspector+Lights.swift`,
  `Inspector+Sky.swift`, `Inspector+Fog.swift`, `Inspector+Ground.swift`, `Inspector+Lens.swift`,
  `Inspector+Post.swift`, `Inspector+Glow.swift`: the other sections.
- In the model, which settings each section's Reset puts back: `Material.withDefaultColours()` /
  `withDefaultFinish()` (`Finish.swift`), `Fractal.withDefaults(_:)` (`Fractal+Sections.swift`),
  `Lighting.withDefaults(_:)` (`Lighting+Sections.swift`).
- `InspectorTab.swift` (the four tabs and the remembered one), `InspectorSection.swift` (a heading
  with its Reset), `InspectorRow.swift` (the label column).
- `WorkspaceMode.swift`, `ViewportQualityPopover.swift`, `ViewportHUD.swift`, `ContentView.swift`: independent toolbar panel toggles (`Studio | Mix | Edit | Animate`), Darkroom/System appearance, the collapsed Viewport Quality popover, floating Move and Pin HUD pills, and compact-window (`< 1050 pt`) side-panel mutual exclusion.
- `SliderRow.swift`, `SliderBar.swift`, `SliderTravel.swift`: the number row, its bar, its
  arithmetic. `NumberField.swift`: the box for typing. `InspectorBars.swift`: the range and
  curve of each bar the range sheets render.

## How it was checked

- `SliderTravelTests`: value and place on linear, logarithmic, curved and stepped bars; the
  fill's start; the slow-down by distance and by the fine key; the bar's ends.
- The opt-in `RangeSheets` renders, for each number listed in it, seven tiles at places evenly spaced
  along its bar, on the default scene and on Megastructure
  (`TEST_RUNNER_RANGE_SHEETS=1 scripts/test.sh RangeSheets`). Its bars are the inspector's own:
  each is defined once, in `InspectorBars.swift`, and read by the row and by the sheet
  (Position's three rows read its range only). `TEST_RUNNER_RANGE_TILE=640` makes the tiles
  640 pixels wide (two-thirds as tall) for an effect too fine for 240 × 160: a lens's blur, a soft shadow.
- Step 28b's ranges were chosen on those sheets, each bar beside the one it replaced; on screen,
  a headlight's 0.5 sat about a third of the way along its bar, a drag to the middle gave
  0.991, one Undo took it back, and a typed 6 pinned the bar at its end (one-off, step 28b).
- `UndoTests.wholeSliderDragIsOneUndoStep`.
- `InspectorTabTests`: each tab's stored name opens that tab; a stored "look" opens Surface;
  nothing or an unknown name opens Shape.
- `InspectorCheckboxTests`: every checkbox in the `Inspector*` files goes through `toggleRow`, and
  every button there calls `FileMenu.afterEditing` first, except the tab buttons and a section's
  fold arrow, which change only the view (it reads the source, since a click can't be driven from
  a test).
- `InspectorHelpTests`: no `Inspector+…` file builds a bare `LabeledContent`; the rest is held by
  the compiler, since `help:` has no default and can't be nil. A bare `LabeledContent` put back on
  Base Shape's Cut along made it fail, naming the file and line, and `help: nil` there no longer
  compiled (one-off, step 34c-2).
- Every tooltip was read against the model, renderer and shaders by a separate agent, for truth
  (directions, what greys a row out, "+1 lets in twice the light") and for the style below;
  its corrections were made (one-off, step 34c). The same for the Shape tab's: one was wrong (a
  drag with Move: Fractal turns the shape; Shift-drag slides it) and was fixed (one-off, step 34c-2).
- `EverySettingTests.theShapeResetsSplitEveryFractalSetting` and
  `theLightResetsSplitEveryLightingSetting`: every fractal setting is put back by exactly one
  Shape tab section, every lighting setting by exactly one Light tab section (whether the fog
  shows by none). Fractal's Reset also taking the base shape made the first fail (one-off, step 34d).
- On screen (step 34d): Scale and Base Shape's Size typed, Fractal's Reset put back Scale only,
  Base Shape's Reset Size only (to 0.45), and one Undo brought the Size back (one-off, step 34d).
- On screen (step 28a): a drag on a bar, one Undo taking the whole drag back, typing a number,
  whole-number Iterations, all four tabs.
- On screen (step 34a): Roughness and Slope amount dragged, then Finish's Reset put back
  Roughness only and Color's Reset Slope amount only, each one Undo; switching View from Shaded
  to Distance Estimate left every toolbar item where it was (one-off, step 34a).
- Checked by hand (`v2.0`, 2026-12-16): touching an inspector slider (including Option-drag) during
  timeline playback paused cleanly at the shown frame, and color-swatch tooltips (Banding, Sky
  Horizon) showed the row's explanation.
- `WorkspaceModeTests`: fresh-launch `Explore` + Darkroom defaults, mode switching (`Explore` / `Edit` / `Animate`) and persistence of manual overrides and appearance across launches, clean upgrade from pre-`workspaceMode` preferences, compact-window (`< 1050 pt`) side-panel mutual exclusion vs wide-window coexistence, Viewport Quality pill summary formatting, Studio Drawer width clamping, persistence, and `Vary` auto-widening, and right Inspector width clamping, persistence, and leading-edge drag arithmetic.
- Verified live via `--control` + `scripts/control.sh capture-window` across `1440×930`, `1100×760`, and `900×650` in `Explore`, `Edit`, and `Animate` modes, Normals debug view, Mixer wrap, compact bottom HUD row, and `< 1050 pt` Studio↔Inspector auto-collapse (one-off, step 52a), and across all four polished Darkroom Inspector tabs (text-pill tab bar, Material Finish and Lighting Mood quick chips, live-lit `LightBall` + Front/Rim + Angles disclosure, System appearance, and retaken `docs/images/window.jpg`; one-off, step 52c).
- Checked by hand (`v2.1`, 2026-12-18): the Viewport Quality popover (`32 · Denoise`, switching View, Samples, Denoise, and HDR), independent **Studio | Mix | Edit | Animate** toolbar pills and shortcuts (`⌥⌘B`, `⌥⌘M`, `⌃⌘I`, `⌃⌘T`), **View → Follow System Appearance** in macOS Light mode and back, Surface finish quick chips (`Chalk`, `Glazed`, `Gold`) with one-step Undo, and the docked resizable right Inspector (smooth divider resize, double-click reset, and rock-steady width during color-swatch Brightness drags) all worked as described.

## Not checked

- No test covers the slider's view itself: the gesture, reading the Option key, the drawing,
  sending a half-typed number at a press, and closing the undo step when a row goes away mid-drag.
- `InspectorCheckboxTests` reads only the `Inspector*` files: a checkbox or button in another file
  (such as `SoloButton.swift`) escapes it.
- Writing the shown tab and the open sections to the preferences.
- That the tooltips pop up. Automated screen control couldn't show one, not even an older one:
  its simulated pointer moves bring up none, and SwiftUI builds no accessibility tree for a test that reads it from inside
  the app. Checked by hand (step 34c).
- `InspectorHelpTests` misses a control placed in a section with no row around it (the Lights
  picker is one, with a tooltip per segment).
- VoiceOver reading of the toolbar quality pill.

## Known limits

- The bar takes no keyboard focus (Tab goes to the number); VoiceOver gets a standard slider in
  its place.
- An Option-drag on a value past the bar's range brings it back inside the range at the first
  inward movement. Such a value can be typed, or come from a scene saved when the bar was longer:
  a headlight brighter than 4, Grain above 5 %.
- A logarithmic bar's range must start above zero and a curved bar's at zero (`SliderTravel`
  stops the app otherwise).
- A bar's range suits the default scene and Megastructure. Position, the ground's Height and
  fog's Distance depend on how big the scene is, so on a much bigger or smaller one part of
  their bars does nothing.
- Number rows don't line up with the label column of the menus and checkboxes.

## Decisions

- **Docked, drag-resizable trailing Inspector, ScrollView width lock, and small segmented pickers** (bug fix, 2026-12-18). `Inspector+Colour`'s `gradientSourcePicker` (`Orbit | Cavity | Creases`) was missing `.controlSize(.small)`, so its uncompressed `.regular` width (`344 pt` including label and padding) overflowed the `310 pt` Inspector; during native `ColourSwatch` Brightness slider drags, `ScrollView` and macOS 27's `.inspector(isPresented:)` oscillated by `30 pt` (`314 ↔ 344 pt`), shifting the anchored color popover under the pointer. Adding `.controlSize(.small)` to `colouringPicker` and `gradientSourcePicker`, locking `ScrollView` and its content to `shownWidth` (with `.clipped()`), and hosting `Inspector` as a docked trailing pane in `ContentView`'s `HStack` (`280–420 pt`, default `310 pt`, capped at `340 pt` on compact windows `< 1050 pt`, remembered in `UserDefaults`, local drag state with zero per-pixel `@Observable` writes, double-click leading divider to reset) eliminates the oscillation completely and matches the left Studio Drawer's flush Darkroom chrome.
- **Darkroom Inspector tab pills, quick chips, and slider contrast** (step 52c). Replacing the icon-only tab strip with a Darkroom segmented pill bar (`Shape | Surface | Light | Camera`) matches the left Studio Drawer's visual language and removes icon guesswork while staying unclipped at the 280 pt minimum inspector width. Material Finish (`Chalk`, `Satin`, `Stone`, `Glazed`, `Gold`, `Copper`) and Lighting Mood (`Pure Black`, `Charcoal`, `Rim Lit`, `Golden Hour`) chips use plain `HStack` rows instead of `LazyVGrid` so `InspectorRow`'s `.firstTextBaseline` keeps row labels flush with the top row of chips, and subtle borders on `SliderBar` and the top `Mutate` strip keep contrast crisp in both Darkroom and System Light mode.
- **Darkroom chrome, independent `Studio | Mix | Edit | Animate` toolbar toggles, collapsed Viewport Quality popover, and floating HUD** (step 52a, refined 2026-12-18; owner, 2026-12-18). The window defaults to Darkroom dark chrome (`.preferredColorScheme(.dark)`, reversible via **View → Follow System Appearance**) so mineral colors and dark-backdrop specimens read accurately. One centered 4-pill independent toggle bar (`Studio | Mix | Edit | Animate`) replaces both the radio-style mode switcher and separate left/right sidebar icons—each pill lights up when open, toggles only its own panel (`⌥⌘B`, `⌥⌘M`, `⌃⌘I`, `⌃⌘T`), never closes other panels on wide windows, and remembers the layout across launches. Collapsing View, Samples, Denoise, and HDR into one Viewport Quality popover pill and moving Move (`Camera | Light | Fractal`) and Pin (`⌘B`) onto translucent canvas HUD pills trims the toolbar to four controls; below 1050 pt wide, opening Studio or Inspector still auto-closes the opposite side panel so the viewport stays unobstructed.
- **One inspector, on the right; sections before tabs.** By step 34a the Surface tab held one
  section of about twenty rows, colors and shine mixed. It fitted on one screen, so it became two
  sections (Color, Finish), each with its own Reset, not two tabs. A second settings panel on the
  left was weighed and not taken: it would take about 300 points from the picture, and the Mac's
  habit is choosing things on the left, editing them on the right. A left sidebar is still open
  for things to browse and pick from (presets, step 45's strip of random results). The Light tab
  (about one and a half screens with the ground on) stays whole: the sky lights the scene and
  Warm / Neutral / Cool set the sun and sky together. The Shape tab, the longest, waits for the
  shape review (steps 41–42).
- **A section's Reset is listed in the model, one list per section** (`Fractal.Section`,
  `Lighting.Section`, and Material's two halves), with a test that every setting is in exactly one
  list (step 34d). Written by hand in each section, two had drifted: Fractal's Reset put back the
  whole fractal, and Base Shape's a box of size 1 where the default shape is 0.45. Ground, Glow,
  Post, Lens, Placement and Camera each reset a whole part, keeping at most a field or two they
  name (Show, the ground's height, Post's glow), so they need no list.
- **Tooltips, not "?" buttons,** which would add a column of icons; tooltips are the Mac's way.
  They are written for someone making pictures, not someone who knows fractals or rendering: what
  you'll see, not how it is worked out; at most one technical word, explained; never the label
  again; one or two sentences, about 25 words (step 34c). The Shape tab's came in step 34c-2,
  ahead of the shape review, so the tab is explained while it's in use; the review (step 42)
  rewrites the tips of the rows it cuts, renames or changes.
- **The tooltip is a required argument, not a modifier,** so a new row can't be built without one;
  a source test covers the way around it, a bare `LabeledContent` (step 34c). Since step 34c-2
  it can't be nil either: with no row left waiting, an optional was only a way to forget one.
- **Post is on the Camera tab, not Light.** Exposure, vignette, grain and chromatic aberration are
  camera and film effects, and Camera was the shortest tab. New light, ground and fog settings go
  on Light, new material settings on Surface, glow with Post (step 22c).
- **A remembered tab named "look" opens Surface** (`InspectorTab(remembered:)`): the Look tab was
  split into Surface and Light, and the old name is still in people's preferences (step 22c).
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
  bar looked alike, the bar became curved (the lights' Brightness, Sky brightness, Glow
  Strength) or logarithmic (the gradient's Repeat); Grain's bar was cut from 10 % to 5 %; Fog
  Distance and the ground's Radius were widened to their typing limits (1000 and 50), because
  Megastructure needed them. Typing limits and defaults didn't change, so no saved scene does
  (step 28b).
- **The curve is a square, not a cube or a logarithm.** A logarithmic bar can't reach zero, and
  zero is "off" for a brightness. With a cube the first three of seven tiles looked alike; with
  a square none did (`SliderTravel.curvePower`, step 28b).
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
  to the 45° limit, where a far light's bar stops at 15° (step 29b).
- **A far light's Size bar (the sun's, and a directional extra light's) is curved, 0–15°**
  (2026-12-05). Its 240 × 160 tiles showed nothing, because in both sheet scenes the sun is
  behind the camera and casts almost no visible shadow. With the ground on and the sun low at the
  side (the sheet's "Sun size on the ground" row) and 640-pixel tiles, Megastructure's
  shadows went from sharp to soft in the first seventh of the even bar, and the right half looked
  alike. On the curved bar the seven tiles soften about evenly.
- **Looked at with 640-pixel tiles and kept** (2026-12-05), after 240 × 160 tiles showed no difference:
  - Aperture (0–2 %): the blur grows evenly along the bar on both scenes.
  - Chromatic aberration (0–0.5 %): the fringes at the frame's edge grow evenly.
  - Slope angle (1–90°), with a red top color at Slope amount 1: nothing changes below about 30°
    on either shape, then it changes evenly to 90°. That comes from the shapes having few
    near-flat tops, not from the bar: a shape with flat tops uses the low end.
  - Fold detail (0–1), with Planes coloring: on Megastructure every step changes the colors; on the
    default shape the right half looks alike, which is that shape's fold colors.
- **Why a bar is shorter than its typing limit, where a reason was recorded.** Found in the
  code comments and the commit history (looked up 2026-12-02):
  - Chosen on the ripple sheets (step 30c): the ground's Ripples (0–0.3 of 1) and Ripple size
    (0.02–5 of 0.01–10); [Ground](ground.md), Decisions.
  - Chosen on `RangeSheets` (step 49): each fold plane's Offset (−0.6…+0.6 of −2…2); [Shape](shape.md), Decisions.
  - Chosen on step 28b's sheets (the entries above): a headlight's Brightness (4) and Grain
    (5 %). For the other lights' Brightness (8), Sky brightness (2) and Glow Strength (1) the
    sheets chose the curve and kept the end the bar already had.
  - Aperture, 0–2 % of 50 %: 2 % already turns most of the default view into soft patches
    (step 8a). Chromatic aberration, 0–0.5 % of 5 %: 1 % already fringes the corners by about
    15 pixels on a Retina window (step 9; it was 0–1 %). Both are also on
    [Lens and post](lens-and-post.md).
  - The transforms' Rotation about and Rotation step, ±45° of ±180°: "the small twists that
    give useful shapes" (a comment in `Inspector+Transforms.swift`; no comparison recorded).
    Rotation step was widened from ±30° because Megastructure's −40.7° sat pinned at the end
    (step 11b).
  - Looked at on step 28b's sheets and kept, with no reason written down beyond that: Halo
    (0–5 of 20), Halo size (2–45° of 1–60°), Hug ground (0–4 of 10), the ground's Height (±5 of
    ±20), Exposure (±4 of ±10 EV), Vignette (0–2 of 4), Lift (±0.2 of ±0.5), Gamma (0.5–2 of
    0.2–5), Gain (0.5–1.5 of 0–4).
  - No reason found; each was set when its row was first added and may be chosen again on a
    sheet: the camera's Distance (0.01–20), Focus (0.1–10), the low ends of Fog Distance (1)
    and the ground's Radius (0.5), and on the Shape tab Thickness
    (0.01–1 of 2), Rounding (0–0.5 of 1) and Cut radius (0–1 of 2), which wait for steps 41–42.
- **The Shape tab's bars were left alone in step 28b:** a range that is right for one shape is
  wrong for another, so they need sheets across the presets (the shape review, steps 41–42).
- **No scroll-to-nudge on a bar:** it would fight scrolling the inspector
  ([ideas.md](../ideas.md)) (step 28a).
- **Other rows use a fixed 92-point label column** (`InspectorRow.labelWidth`), not
  `.formStyle(.columns)`: that style makes the column as wide as the longest label, so one long label
  pushed the controls past the edge of the panel (step 12c).
