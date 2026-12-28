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

- [ ] **Step 73-3 — The moved menu items' shortcuts, by keyboard**: open **View** and say whether
  the panels' order and the **Inspector Tab** submenu suit you. *(Each of the five show/hide items
  and a tab item invoked through the menu, the titles flipping between Show and Hide, and both
  popovers' wording in window pictures: `agent via --control`, 2026-12-28.)* *(⌥⌘B and ⌥⌘P pressed twice each, the Studio Drawer
  and Pins Strip hiding and coming back, and ⌥⌘1 to ⌥⌘8 going through the eight tabs in order:
  `agent via computer use`, 2026-12-28.)* → `docs/features/inspector.md`
- [ ] **Step 73-2 — The Mixer's bar and tiles, and the swatch's Brightness, by mouse**: (1) show
  the **Mixer** (⌥⌘M), put a preset in **B**, and Option-drag the **Mix** bar: it should move finely
  from where it is; (2) press **Tracks** and scrub a weight tile (Option-drag for fine, Option-click
  for 100 %, click to type) — say if the tiles are hard to aim or too narrow; (3) click a color
  swatch in **Inspector → Color** and drag its **Brightness** bar, plain and with Option — say
  whether you miss the sun symbols at its ends. *(The bar, the tiles at 1440 and 900 pt wide, the
  weights' values and the Brightness bar seen in window pictures by `agent via --control`,
  2026-12-28; no drag was sent.)* *(⌥⌘M showing the Mixer, a click on the Mix bar jumping to the
  pointer, a drag as one undo step and a double-click going back to 0 %: `agent via computer use`,
  2026-12-28; an agent's mouse events carry no Option key.)* → `docs/features/mixer.md`
- [ ] **Step 71-1 — The Light tab on tiles, by eye and by mouse**: in **Inspector → Light**:
  (1) say whether the four sections (**Mood**, **Lights**, **Sky Light**,
  **Global**) read well and whether "Global" is the right name; (2) scrub the sun's
  **Brightness**, **Size**, **Azimuth** and **Elevation** tiles (Option-drag for fine,
  Option-click to reset) — say if any is hard to aim, and whether Azimuth stopping at ±180°
  gets in the way; (3) add a light, make it **Local**, and scrub **Distance** and **Radius**;
  switch the **Headlight** on and scrub **Beam width**. *(Layout at 280 and 310 pt for the sun, a local light
  and a headlight, Only Animated, every Reset and its undo name, and the Sky rows' older
  control names verified by `agent via --control`, 2026-12-27.)*
  → `docs/features/inspector.md`, `docs/features/lights.md`
- [ ] **Step 71b-2b — Sky's and Emissive's On boxes, by eye**: in **Inspector → Light →
  Lights**: (1) switch **Sky** off and on — say whether the backdrop going black with it
  (when there is no separate Backdrop) is what you expect, and whether the dimmed name is
  enough to show it is off; (2) on a glowing scene (**Bioluminescent Cavern**) switch
  **Emissive** off and on, and with it off open **Surface → Emission** on a scene with an
  Emission source: its heading should read `Muted`, with a note naming the switch (not
  checked by the agent or a test). *(Both switches at 280 and 310 pt, the number kept,
  undo, save and reopen, Solo of a sky that is off, and a mood switching the sky on verified
  by `agent via --control`, 2026-12-27.)*
  → `docs/features/lights.md`
- [ ] **Step 71b-2a — The Light Stack, by eye and by mouse**: in **Inspector → Light →
  Lights**, with two or three lights added: (1) say whether the stack reads at a glance (On,
  **S**, dot, name, number) and whether the selected row is clear enough; (2) click **S** on a
  light and scrub its number in the stack — say whether seeing it alone while scrubbing is
  what you wanted, and whether the yellow notice on the picture is hard to miss; press its
  **End**; (3) press **½** and **×2** under a light's tiles and say whether the stops line is
  where you would look for it; (4) click **Sky** and **Emissive** with their sections closed
  and open — say if a click that opens nothing visible is confusing. *(Rows for the sun, a
  local, a directional and a headlight at 280 and 310 pt, a switched-off light soloed and
  shown, Solo of the sky, a soloed light removed, halve and double, Show Sky Light opening a
  closed section, and a render while soloed verified by `agent via --control`, 2026-12-27.)*
  → `docs/features/lights.md`
- [ ] **Step 71b-1 — Light switches, the headlight's row and the new bulb, by eye**: in **Inspector →
  Light**: (1) switch the **Sun** off and on with **On** — say whether dimmed rows and the
  small gray dot on the ball say "off" clearly enough; (2) click the dimmed **Headlight** row
  in the stack (it adds the headlight), switch it off with **On**, and say whether a headlight that is off
  reads differently enough from one that is on; (3) press **+** on a small scene and on a big
  one (Megastructure) — say whether the new bulb is a useful start in both, and whether
  "Local" is what you expect **+** to add. *(Sun off and on with the picture at each, the
  torch adding a headlight, a headlight saved off and reopened off, + adding a Local bulb at
  the camera's distance, Rim Lit keeping the headlight with its chip lit, a value set on a
  light that is off, and the layout at 280 pt verified by `agent via --control`, 2026-12-27;
  the bulb's starting values chosen on `NewBulbSheets`.)*
  → `docs/features/lights.md`
- [ ] **Step 71-3 — The wide Size bar and fog's Distance, by mouse**: (1) in **Inspector →
  Light**, scrub the sun's **Size** from 0 to 90° — say whether the small sizes (0–15°, a
  little over half of the travel) are still easy to aim and whether the top end comes too fast;
  (2) in **World → Fog**, drag **Distance** from 40 down to about 0.05 and back up to 500 —
  say whether one drag speed serves both ends, and press the arrow keys (5 % a press).
  *(Size set to 60, 80 and 90° on the sun and a directional light, a headlight's Size stopped
  at 45°, Distance stopped at 0.01, and the window's picture at each, verified by `agent via
  --control`, 2026-12-27; a drag can't be sent with its real speed.)*
  → `docs/features/inspector.md`
- [ ] **Step 72-2 — The Post tab on tiles, by eye and by mouse**: in **Inspector → Post**:
  (1) say whether the six sections read well in their order (Tone, Grade, Tone Curve, Bloom,
  Optics, Grain) and whether a Reset per section is missed as one Reset for all of Post;
  (2) drag **Exposure** on a finished picture: it should follow without the samples starting
  again; (3) raise **Bloom** from 0 and watch **Threshold** and **Radius** light up beside
  it; (4) in **Grade**, pick **R** and drag **Gain**, then open **Tone Curve** and drag a
  point on the graph and its tile; (5) drag **Chromatic aberration** and **Grain**: is the
  low end easy to hold? *(All six sections at 280 pt, every tile set and clamped, the tone
  map chosen, each channel's tiles under the names they had, each Reset and its undo,
  Threshold and Radius dimmed at Bloom 0, the collapsed pills, the Lens link opening Optics,
  and Only Animated with keys on Vignette and Red gain verified by `agent via --control`,
  2026-12-27; no agent can drag a tile.)*
  → `docs/features/lens-and-post.md`, `docs/features/inspector.md`
- [ ] **Step 72-3 — The Aperture and Chromatic aberration bars, by mouse**: (1) in
  **Inspector → Camera**, on a close-up (Salt Garden), drag **Aperture** from 0 to its end
  (8 %): does the blur grow at an even pace, and is a slight blur (under 1 %) easy to hold?
  (2) in **Post → Optics**, drag **Chromatic aberration** to its end (2.5 %): is 0.1–0.2 %
  easy to hold, and is the top end strong enough? *(The bar's fill at 2 % (half) and 0.15 %
  (a quarter), values typed past each bar (12 % kept, 9 % stopping at 5 %), Optics' Reset and
  undo verified by `agent via --control`, 2026-12-27; no agent can drag a tile.)*
  → `docs/features/lens-and-post.md`
- [ ] **Step 72-1 — The Camera tab on tiles, by eye and by mouse**: in **Inspector → Camera**:
  (1) say whether the Camera section reads well with its numbers always showing (Field of view
  and Distance, Yaw and Pitch, Target, Position), or whether they should fold away again;
  (2) drag a **Target** tile, far from the shape and deep in a close-up — it moves 0.5 % of the
  camera's distance a point: too fast or too slow? (3) drag **Distance** (1 % of its value a
  point: too fast or too slow, and is its bar missed?), **Yaw** and **Pitch** and watch the
  picture follow; (4) raise **Aperture** from 0 and watch **Bokeh** light up, then pick a blade
  count and watch **Bokeh angle** light up; (5) say whether the link's wording, "Distortion, aberration, vignette:
  Post → Optics" (step 72-2), is clear. *(Both sections at 280 and 310 pt, every tile set and clamped (Yaw 270
  wrapping to −90, Pitch stopping at 89), Bokeh and its angle dimmed at Aperture 0, both Resets,
  undo of the lens edits, the link opening Post, Only Animated with Camera keys, and a Custom
  Camera edit leaving the clip's camera alone verified by `agent via --control`, 2026-12-27;
  no agent can drag a tile.)*
  → `docs/features/inspector.md`, `docs/features/camera.md`, `docs/features/lens-and-post.md`
- [ ] **Step 71-2 — The World tab on tiles, by eye and by mouse**: in **Inspector → World**:
  (1) say whether **Backdrop**, **Fog**, **Ground** read well in that order, and Ground's rows
  in theirs (Height, Shape and Radius, Color and finish, Ripples); (2) switch **Backdrop** on,
  press **Match Sky**, scrub its **Brightness**, and say whether the wording of **Keep when
  applying a Mood** and of the notice a mood shows without it is clear; (3) switch **Fog** on
  and drag **Distance** — say whether 1 % of its value a point (step 71-3) is too fast or too slow, near 0.1 and near 200;
  (4) switch **Ground** on and drag **Height** (0.01 a point) — too slow for a big scene?
  (5) raise **Ripples** from 0 and watch the rows that appear under it. *(All three sections at
  280 and 310 pt, every tile set and clamped, Match Sky and its undo, a mood with Keep off
  (backdrop off, notice shown, one undo) and on (backdrop kept, chip lit), the link to Sky
  Light, each Reset and its undo, Only Animated with a keyed backdrop and World's red dot
  verified by `agent via --control`, 2026-12-27; no agent can drag a tile.)*
  → `docs/features/inspector.md`, `docs/features/sky-and-fog.md`, `docs/features/ground.md`
- [ ] **Step 70-2b — Cut Face and the Surface ranges, by mouse**: in **Inspector → Surface**:
  (1) with Transform → Cutout on **Slice**, switch **Cut Face** on and scrub **Emission** from
  0 — a faint glow should be easy to hold; say if the bar is too slow or too fast further up;
  (2) in **Emission**, pick a **Source** and scrub **High** between 0 and 0.1 — the same
  question; (3) scrub **Backlight** and **Glitter smoothing** near 0 — say if either now
  wastes its low end (Glitter smoothing stepped more evenly on a straight bar on the sheets);
  (4) in **Texture**, set **Grooves** and raise **Amount** past 1 on a scene of your own — say
  if 2 is ever useful or only noise; (5) rest the pointer on **Set Up Cutout** and **Edit
  Cutout in Transform** for their tooltips. *(Both links, the one-row form with Cutout off,
  the three rows at 280 pt, the swatch dimming at Color mix 0, Reset, Size following the
  pattern and keeping a changed value, Amount stopping at 2 and High starting at 0.025
  verified by `agent via --control`, 2026-12-26.)* → `docs/features/surface.md`,
  `docs/features/inspector.md`
- [ ] **Step 70-2a — Surface sections, by mouse**: in **Inspector → Surface** (try at `280 pt`
  with always-on scroll bars too): (1) scrub **Roughness**, **Sheen**, **Glitter smoothing**,
  Texture's **Amount** and **Size**, and **Backlight** with the mouse (Option-drag for fine,
  Option-click to reset) — say if any is hard to aim; (2) raise **Backlight**, **Glass** and
  **Subsurface** one at a time — each effect's own tiles should appear directly beneath it and
  go again at 0, without the rows below jumping more than that; (3) click **Velvet**, then
  **Chalk** — the velvet rim should go; set a Texture first and it should stay through both;
  (4) choose a **Metal Colors** item — the palette should be replaced, and one Undo should bring
  it back; (5) in **Material Mask → Own Pattern**, pick a source for **Metal** — Min, Max, Low and High
  should appear and Finish's Metal tile dim; (6) rest the pointer on **Glass** and
  **Subsurface** for the full-metal line in their tooltips, and on a material button;
  (7) say whether the order of the sections and what starts open suit you. *(Layout at `280 pt`
  with always-on scroll bars, the seven buttons and Metal Colors menu, every section open and
  collapsed with its summary pill, each effect's tiles appearing, a driver's and Emission's
  tiles, the muted-glow note with Emissive multiplier 0, Reset Light Through and its undo name,
  Only Animated showing only keyed tiles with their headings and no Reset, and the older
  control names verified by `agent via --control`, 2026-12-26.)* →
  `docs/features/surface.md`, `docs/features/inspector.md`
- [ ] **Step 70b-2 — Histogram, band highlight and the eyedropper, by mouse**: in **Inspector →
  Color → Palette**: (1) orbit the default scene — the histogram over the ramp should follow the
  picture without stutter or blanking; (2) rest the pointer on a stop pin and drag it — the lit band
  should follow; drag a pin down off the bar to remove it and nothing should stay lit; (3) with the
  **eyedropper** on, the pointer over the picture should be a crosshair; **Shift-click** a spot
  already picked — it should add another stop; one Undo per stop; (4) judge the dimming on a dark
  scene and on an HDR screen: is the lit band easy to find, and is the rest still readable? *(A pin
  under the pointer dimming the rest of the fractal, the eyedropper's white tick following the
  pointer along the histogram and ramp, a click adding a stop there and a second click on the same
  spot adding none, a drag in the picture orbiting with no stop added, a click then Escape switching
  the eyedropper off, and the histogram changing with the orbit: `agent via computer use`,
  2026-12-28; switching tabs switching it off: `agent via --control`, 2026-12-28.)* Recorded on
  [surface.md](features/surface.md), "Decisions".
- [ ] **Step 70b-1 — Direct-manipulation gradient ramp & inline Tune, by mouse**: in **Inspector →
  Color → Palette**: (1) click **Carmine** in Palette Library, switch Color Mapping to **Clamp**,
  and drag the left and right ivory pins inward around crimson — the crimson band should narrow
  smoothly in the viewport and undo in one `⌘Z` step; try **Option-drag** for 10× finer movement;
  (2) with the **Step** curve, drag a **midpoint diamond** — it should move the sharp cut; (3) drop
  an image file (`.png`, `.jpg`, or `.heic`) from Finder onto the ramp bar and try **From Photo…**
  in Palette Library; (4) toggle **Tune** on and scrub **Hue**, **Sat**, and **Light** tiles (plus
  **Option-click** reset). *(Layout at `280 pt` with always-on scroll bars = `265 pt` and `310 pt`,
  default 5-stop and 8-stop ramps with glow badge and midpoint diamonds, Curve switching
  Smooth/Linear/Step, Carmine thin-band Clamp render, stop popover with Position % + Emission +
  Move/Duplicate/Remove, and inline Tune Hue/Sat/Light + Reset verified by `agent via --control`,
  2026-12-26.)* *(A pin dragged along the bar and past its neighbor, a click on the bar adding a
  stop, a pin dragged down off the bar showing the red border and × and going on release, a midpoint
  diamond dragged and reset by double-click, and both right-click menus (the bar's Distribute Stops
  Evenly, Reset Midpoints, Reverse Gradient; a pin's Edit Color…, Move Left, Move Right, Duplicate
  Stop, Remove Stop): `agent via computer use`, 2026-12-28.)* → `docs/features/surface.md`,
  `docs/features/inspector.md`
- [ ] **Step 70e-2 — The mask's band bar, by mouse**: in **Inspector → Surface → Material Mask**,
  with a **Source** chosen (try Curvature): (1) **drag the band** along the bar and watch the
  picture: the accent should move across the shape; (2) **drag one edge** towards the other: it
  should stop there; a click near an edge without moving should change nothing; (3) with the
  **eyedropper** on, the pointer over the picture should be a crosshair, a drag should still orbit,
  and closing the section or switching tabs should switch it off; (4) tick **Show mask** and drag
  the band and use the eyedropper again; (5) choose Source **Radial**: the numbers under the bar's
  ends should fit the shape, and stay put while you drag the band; (6) judge whether the bar's
  height, the band's blue over the gray histogram and the edge's 5-point grab suit you. *(The
  histogram on Curvature and on Radial's fitted span, the click centering the band, Show mask with
  the bar, a band past both ends with its arrows, and the layout at `310 pt` verified by `agent via
  --control`, 2026-12-27. No real drag on the bar was made by an agent: the drag's arithmetic is
  tested, the gesture is not.)* *(The band dragged along the bar with Position following (undo named
  Move Mask Band), one edge dragged with the other staying put (Resize Mask Band), a press away from
  the band jumping its middle to the pointer, the eyedropper's tick following the pointer, a click
  centering the band there, and Escape switching it off: `agent via computer use`, 2026-12-28.)* →
  `docs/features/surface.md`
- [ ] **Step 70e-1 — Material Mask, by eye and mouse**: in **Inspector → Surface → Material
  Mask**: (1) choose a **Source** (try Curvature), then scrub **Position**, **Band width** and
  **Feather**: the accent (polished metal at first) should move across the shape with no
  jumps; (2) tick **Show mask**: black base, white accent, gray feather, dark blue around the
  shape; untick it, or choose Source **Off**, and the picture should come back; (3) raise
  **Tint** and pick a **Tint color**: only the band should take it; (4) with Texture's Amount
  up, set the accent's **Micro-bump** to 0: the band should be smooth in grainy stone; (5) open
  **Own Pattern** and give Metal a source: the accent's Metal tile and Finish's should dim;
  (6) open a scene of yours saved with material drivers: it should look as it did, with the
  drivers as a mask where they shared a pattern and range (a file whose keys or Mixer B
  would convert differently keeps its drivers under Own Pattern, with the mask off); (7) pick **Basalt & Gold**,
  **Kintsugi** or **Verdigris** in Color → Palette Library, then a plain palette: the veins
  should come and go; (8) judge whether the accent's starting values (Roughness 0.15, Metal 1)
  and the section's layout suit you. *(A mask set, Show mask on and off, the View menu's item,
  the layout at `280 pt`, an own pattern switched on, and a driver scene from before the step
  opening as a mask verified by `agent via --control`, 2026-12-26.)*
  → `docs/features/surface.md`
- [ ] **Step 70d — My Palettes, by mouse and keyboard**: in **Inspector → Color → Palette
  Library**, with a palette saved (**My Palettes → Save Current Gradient…**): (1) **right-click**
  its tile: Replace with Current Gradient… and Show Palettes Folder should do what they say, and
  Move to Trash… should put the file in the Trash; (2) click a saved tile, then press **→**, **↓**,
  **↑**, **←**: the arrows should step from the saved row into the built-in grid and back, one `⌘Z`
  each (an agent's arrow presses did nothing: `docs/bugs.md`); (3) **Show Palettes Folder**, copy a
  palette's `.json` under a new name in Finder, switch back to Foldscape: the copy should appear;
  (4) `⌘Z` after applying a saved palette should bring the old gradient back. *(Save, a taken name
  asking before replacing, apply with and without Colors only, Rename and Replace through the menu,
  the Trash question, and the layout at `280 pt` verified by `agent via --control`, 2026-12-26.)*
  *(Save Current Gradient… with a typed name putting a checked tile under a My Palettes heading, the
  tile's right-click menu (Rename…, Replace with Current Gradient…, Move to Trash…, Show Palettes
  Folder), Rename… renaming it, Move to Trash… asking and removing the tile (in the control launch's
  temporary folder, not the real Trash), and the name strip reading the name and “My Palettes”:
  `agent via computer use`, 2026-12-28.)* → `docs/features/surface.md`
- [ ] **Step 70c — Colors Only and the Mutate bar's menu, by eye**: (1) in **Inspector →
  Color**, judge the Mutate bar: a dice button alone beside the **Surface / Colors / Finish**
  menu (its title didn't fit); is the dice clear enough without a word? (2) on a scene with a
  look you like, choose **Finish**, **Wild**, open Variations: the eight tiles should keep your
  colors and differ in shine, texture and light through; choose **Colors**: the reverse; are
  the Finish variations different enough to be worth browsing? (3) tick **Colors only** in
  Palette Library, apply `Basalt & Gold` then `Magma Core`: no veins and no glow should
  appear, and the tiles should carry no badges. *(Only the colors changing with Colors only
  on, Finish and Colors each leaving the other half's saved values alone, the layout at
  `280 pt` and `310 pt`, and the five-scope row in Variations verified by `agent via
  --control`, 2026-12-26.)* → `docs/features/studio.md`, `docs/features/surface.md`
- [ ] **Step 70-1 — Color tab and Palette Library, by mouse & keyboard**: in **Inspector →
  Color**: (1) click `Graphite`, then press **→**, **↓**, **←**, **↑** — each arrow press should
  step to the neighboring palette as one `⌘Z` undo step and move the checkmark and outline (an
  agent's arrow presses after a real click did nothing: `docs/bugs.md`); edit a swatch color — the
  checkmark should clear; (2) scrub **Repeat**, **Offset**, **Min**, **Max**, **Slope amount**, and
  **Slope angle** tiles with a mouse (and Option-drag / Option-click reset) and rest the pointer on
  tiles and palette swatches for their tooltips. *(Layout at `280 pt` with always-on scroll bars and
  `310 pt`, 5 swatches + stepper fit, 3 × 8 grid, active checkmark + top-left glow/driver badges,
  collapsed Palette Library and `45%` Upward Tint pills, Wrap/Clamp switching, separate Resets,
  Detail Iterations 4-fold wrap, Fold Transforms `After`/`Before` headings + empty-row collapse
  under Only Animated, and `dimsInertControls` verified by `agent via --control`, 2026-12-26.)*
  *(The name strip under the grid showing a tile's full name, family and extra effects under the
  pointer (Bioluminescence, Basalt & Gold): `agent via computer use`, 2026-12-28.)* →
  `docs/features/inspector.md`, `docs/features/surface.md`
- [ ] **Step 69c — Space Warp, 4D Slice, Cutout and Placement, by mouse**: in **Inspector →
  Shape**: (1) in **Placement**, drag **Position X** — the shape should slide about 0.01 a
  point, with no bar on the tile; say if that is too fast or too slow. Drag **Size** from 0.5×
  to 1×, then 1× to 2× — the two should be the same length of drag; (2) with **Move** set to
  **Fractal**, drag in the picture — Placement's Rotation tiles should follow, and Shift-drag
  should move Position; (3) in **Space Warp**, click **X** and **Z** under Mirror Repeat, drag
  a **Spacing**, click **Z** off — X should stay, and Z's spacing dim with its number kept;
  (4) in **Cutout**, pick **Slice**, drag **Azimuth** and **Offset** — say if either is hard
  to aim; click **Edit Cut Face in Surface →** — Surface should open with Cut Face showing;
  (5) rest the pointer on a mode button and on **Flip Side** for their tooltips. *(The layout
  at 280 pt, every axis selection, Max Distance, the wrap of a typed Azimuth, Flip Side twice,
  To Origin and Scoop Front keeping Radius, the link, Placement's Reset and Only Animated
  verified by `agent via --control`, 2026-12-25.)* → `docs/features/inspector.md`
- [ ] **Step 69b-1 — Folds, Fold Transforms and Detail Iterations, by mouse**: in **Inspector →
  Fractal**: (1) open **Mirror Planes** and drag a plane's **Azimuth** and **Offset** — say if
  either is too fast or too slow to aim (an agent's drags moved them about 1.4° and 0.0044 a point);
  (2) in **Fold Transforms**, drag **After → Shift X** and **Rotation X** — same question; rest the
  pointer on a tile for its tooltip; (3) turn on **Detail Iterations**, tick its **Menger** — a
  **Split** tile should appear under the switches, and with Folds' Menger on too both sections
  should say it is shared; drag **After** — the "3 main · 9 detail" line should follow. *(The layout
  at 280 pt, each switch's numbers, the shared value and its one undo, both Resets, Between kept
  across Mid-fold off and on, the count and Only Animated verified by `agent via --control`,
  2026-12-25.)* *(Menger, Box and Sphere each showing its numbers beside it, and **Limit** and
  **Outer** dragged with the picture following: `agent via computer use`, 2026-12-28.)* →
  `docs/features/inspector.md`
- [ ] **Step 69a-2 — How the Fractal tiles feel under the hand**: in **Inspector → Fractal →
  Fractal** on the default scene: drag **Center Y** with **Option** held — it should move ten times
  more finely than a plain drag. *(The label, the dimming, the names and each tile's range verified
  by `agent via --control`, 2026-12-25; the speeds by `SliderTravelTests`.)* *(A plain drag of
  Center Y at about 0.005 a point with no jump, Up moving it by 0.025, Softness stopping at 0.3
  under the drag and taking a typed 0.6 with the bar full, and Iterations dragged to 0 reading “Base
  shape” with Scale and Center dimmed and the box opening on 0: `agent via computer use`,
  2026-12-28; an agent's mouse events carry no Option key.)* → `docs/features/inspector.md`
- [ ] **Step 69d — The Sphere, by mouse**: in **Inspector → Fractal → Base Shape**, choose
  **Sphere** with Iterations at 0: (1) rest the pointer on **Radius** — a tooltip should come up (an
  agent resting the pointer there 2.5 s saw none); (2) Option-drag **Radius** — it should move ten
  times more slowly. *(The menu item, the single tile, the ball at 0, 3 and 12 iterations, Reset,
  and a save and reopen verified by `agent via --control`, 2026-12-26.)* *(The ball with its one
  Radius tile, a drag of Radius, and Undo bringing back the shape before: `agent via computer use`,
  2026-12-28.)* → `docs/features/shape.md`
- [ ] **Step 69a-1 — The Symmetry and Form menus, by mouse**: in **Inspector → Fractal**: (1) with
  the panel dragged to its narrowest, click **Symmetry** and **Form** — each menu should still open
  and fit; (2) in **Base Shape**, Option-drag **Rounding** — it should move ten times more slowly.
  *(Each menu's choices and Custom, Form off under hand-edited mirrors, the undo steps, every
  shape's tiles at 280 pt, a Rounding scrub from its limit on Undertow, the Morph % tile and Only
  Animated verified by `agent via --control` and `agent via computer use`, 2026-12-25.)* *(At the
  panel's width as launched: Symmetry opening with Tetrahedral, Octahedral and Icosahedral and a
  pick changing the shape, Form's four items each naming a solid with the button showing only the
  short name, and a tooltip coming up on the menus: `agent via computer use`, 2026-12-28.)* →
  `docs/features/inspector.md`

- [ ] **Steps 68c and 70a — The eight tabs**: (1) with a Shape key that changes only Twist, click
  it in the timeline — the inspector should open **Transform**; with a Surface key that changes only
  a gradient color, **Color**; (2) rest the pointer on a tab — a tooltip should say what it holds
  (an agent resting the pointer 2 to 4 s on Transform, Color and Camera saw none, though tiles'
  tooltips came up); (3) with fog keyed on the Sky track (turn Fog on, add a Sky key, move the
  cursor, change Fog Distance, add another), click that key in the timeline — the inspector should
  open **World**; a Sky key that changes Sky brightness should open **Light**; a Look-lane key that
  only changes Exposure should open **Post**; (4) Tab through the window with Full Keyboard Access
  on — the eight tabs should each take the focus and Space should choose one. *(Each tab's sections,
  the names at 280, 300, 310 and 420 pt, the red dot on World alone for a fog key, the Only Animated
  footer appearing with keys and going without, the empty-tab line, and View → World verified by
  `agent via --control`, 2026-12-25; the eight tabs' sections, names at 280, 310 and 420 pt and dots
  on Transform and Color alone, 2026-12-26.)* *(⌥⌘1 to ⌥⌘8 showing Fractal, Transform, Color,
  Surface, Light, World, Camera and Post in turn: `agent via computer use`, 2026-12-28.)* →
  `docs/features/inspector.md`

- [ ] **Step 68b — Number tiles: Option, the pointer and a held key**: In **Inspector → Fractal →
  Fractal**: (1) with the window against the right edge of the screen, drag **Softness** from 0 to
  the right with a real mouse or trackpad — the pointer should vanish as soon as you press and stay
  gone until you let go, one drag should reach 0.3, dragging back left should lower it, and the
  pointer should reappear where you pressed; (2) hold **Option** and drag on **Scale** — it should
  move ten times more slowly than a plain drag, from where it was; (3) change **Center Y**, then
  **Option-click** it — it should go back to its default as one `⌘Z` step named "Reset Center Y",
  and the dot beside its name should go; (4) rest the pointer on a tile — it should become the
  left-right resize arrow; (5) drag a tile, switch apps mid-drag (`⌘Tab`) and come back — one `⌘Z`
  should undo the drag. *(A scrub from the value with no jump, click to type with the value
  selected, Up, Up, Shift-Down, Escape cancelling a typed number, each change as one undo step, a
  number typed and then nudged (and one typed past the range left alone by Up), a dimmed tile taking
  no drag or click, a scrub with the app in front and the pointer free afterwards (scripted mouse
  events, which can't show the held pointer still reporting movement), Center dimmed at Scale 1,
  Reset on Brain Coral, an Octahedral form and the default scene, and the six tiles at 280 pt
  verified by `agent via computer use` and `agent via --control`, 2026-12-25.)* *(Iterations
  climbing under repeated Up and stopping at 20, Scale nudged, typed 2 and nudged to 2.02 with `⌘Z`
  going back to 2 and then to the nudged value, and a tile's tooltip coming up: `agent via computer
  use`, 2026-12-28. An agent's mouse events carry no Option key and show no pointer, and it can't
  switch apps with the button down.)* → `docs/features/inspector.md`
- [ ] **Step 68a-2 — A slider drag cancelled by switching apps (nothing should have changed)**:
  Drag a slider, switch to another app mid-drag (`⌘Tab`) and come back — the drag should have ended, and one `⌘Z` should undo it. *(A plain drag as one undo step, a drag started while a number box is being typed in as two steps, `⌘Z` of each, double-click reset of a slider as one "Reset Scale" step with no jump, dragging and double-click reset of both panel dividers, and the resize cursor over a divider, during a drag and gone afterwards, verified by `agent via computer use`, 2026-12-25; Option-drag for a fine move checked by `owner`, 2026-12-25.)* → `docs/features/inspector.md`
- [ ] **Step 65b — Local light pointer drags (`LightBall` & `Move: Light`)**: In **Inspector →
  Light → Lights**, add a **Local** light and try **Front | Rim** on its **LightBall**, then drag in
  the picture with **Option** held or **Move: Light** — the bulb should orbit smoothly around the
  shape at its **Distance**, updating both the live-lit ball and viewport. *(Controls,
  `Distance`/`Radius`/`Fall-off` sweeps, and `Place at Camera` verified by `agent via --control`,
  2026-12-22.)* *(The halo dot dragged on the LightBall: Azimuth and Elevation following, Distance
  kept, the picture relit, one undo step (Move Light): `agent via computer use`, 2026-12-28.)* →
  `docs/features/lights.md`
- [ ] **Step 58b — Hover-only Studio/Vary badges, bare `Tab` Clean Canvas & live orbit Preview
  presets**: (1) In **Studio → Presets** and **Vary**, verify `B` and `Pin` badges stay hidden until
  hovered, appear smoothly on hover, and clicking a preset highlights it with the `2 pt` accent
  border (keeping the highlight when you orbit, clearing it when you edit a slider). (2) Open
  **Viewport Quality** (`32 · Denoise ⌄`), switch **Preview** between `Auto`, `720p`, `360p`, and
  `180p` (and **Target fps** between `30`, `60`, `120 fps` in `Auto`) while orbiting a heavy preset
  like *Gossamer Cage* — confirm smooth denoised orbiting and matching `preview (360p)` status
  readout. *(Menu `View → Clean Canvas`, toast notice, and `Undo History` live jump verified by
  `agent via --control`, 2026-12-22.)* *(Bare Tab entering Clean Canvas (with its notice) and
  leaving it, and Tab inside an Inspector number box moving the focus to the next box with the
  panels staying: `agent via computer use`, 2026-12-28.)* → `docs/features/inspector.md`,
  `docs/features/studio.md`, `docs/features/rendering.md`
- [ ] **Step 58a — Slider hover tint, double-click reset & collapsed status pills**:
  1. Hover over and drag any Inspector slider (e.g. `Scale` or `Exposure`) — resting bars should stay neutral graphite, light up with the accent tint only while hovered or dragged, and reset cleanly to default when double-clicked (one undo step for scene sliders).
  2. Collapse modified sections (`4D Slice`, `Folds`, `Fog`, `Ground`) and confirm each shows its short monochrome status pill (`45°`, `Box · Sphere`, `Rippled`, etc.) while untouched sections show none. *(Inline enable switches, non-default dots, and hidden-at-zero secondary rows verified by `agent via --control`, 2026-12-22.)* → `docs/features/inspector.md`

## Camera and navigation

- [ ] **Step 56 — Trackpad & Mouse feel, Headlight drag notice & Camera Slot shortcuts**:
  1. On a trackpad: verify two-finger drag orbits cleanly in both X and Y with zero momentum coasting, **Shift + two-finger drag** pans, **Pinch** zooms smoothly without coasting, and **View → Navigation → Trackpad Scroll Zooms** switches trackpad scroll back to zoom.
  2. On a mouse: verify scroll-in slows down smoothly near a front edge (and catches lacy gaps on *Brain Coral* / *Sierpinski Octahedron*), scroll-out gently recenters an off-center pivot as you pull back, and **View → Navigation → Invert Mouse Scroll Zoom** flips wheel direction.
  3. Switch **Move** to **Light** (or hold **Option**), tilt the camera steeply (~60°), and drag the Sun — it should move right/up in screen space matching `LightBall`. Switch on the **Headlight** and drag in **Move: Light** — the camera should stay still and show the HUD notice banner.
  4. Click an empty `[1–4]` camera slot (or press `⌃⌘1`), orbit somewhere else, save `[2]`, press bare `1` and `2` to bounce between views (seeing the brief center pivot reticle when target moves), and Option-click / right-click to overwrite or clear. *(Navigation menu toggles/checkmarks and `View → Camera Slots` save/recall/clear verified by `agent via --control`, 2026-12-22.)* → `docs/features/camera.md`, `docs/features/lights.md`

## Timeline and video

- [ ] **Step 73-4 — pinch and snapping after the shared time scale**: open **Animate** with a few
  keys. On the ruler, and again with **Curves** on: (1) pinch to zoom in and out: the point under
  the fingers should stay put; (2) drag the cursor along the ruler: it should catch each key with a
  tick of the trackpad, and not with Option held; (3) drag a key sideways: it should catch the
  cursor (unless the cursor is on that key and moves with it) and, on a lane's or track's row and in
  the Curve Editor, other keys (not on the All keys row); (4) zoomed in, press Play: when the cursor
  leaves the view the strip should turn the page. You should see no difference from before, but for
  the Curve Editor's small ticks, a touch stronger. *(The window captured at 18 moments on the old
  and new builds, the same in the strip pixel for pixel before the ticks' change and differing only
  in those ticks after it, and the zoom buttons through `zoom`, verified by `agent via --control`,
  2026-12-28; a pinch and a real drag can't be sent.)* *(On the ruler: the cursor let go 2 points
  from a key landing on the key and 7 points away staying where it was, and a key let go 3 points
  from a half second landing on it, as one undo step: `agent via computer use`, 2026-12-28.)* →
  `docs/features/timeline-and-video.md`
- [ ] **Housekeeping, 2026-12-26 — a stretch to a kept video's movie**: render a short clip as
  a movie with **Keep frames** on. Then **Render Video…** again with **Seconds** set to part of
  it, choose the same movie in the Save panel and agree to replace it. You should see the
  "All N frames are already rendered" question end with "The movie will hold only frames a–b
  (… s): it replaces “name.mp4”, which is most likely longer…"; after **Make Movie**, the strip
  should say "Frames kept in …" and the frames folder still hold every frame. *(The refusal,
  the note, the shorter movie and the frames staying verified by `agent via --control`,
  2026-12-26; the dialog's wording can't be reached: a Save panel can't be driven.)* →
  `docs/features/timeline-and-video.md`

- [ ] **Step 68b-2 — Scrubbing and dragging on a keyed scene feel smoother, and nothing looks
  different**: open a scene with a dozen keys (or run **Quick Loops → Turntable 360°** and add keys
  on a few tracks), then (1) drag the cursor along the ruler and (2) drag **Scale** on a key: both
  should feel smooth; (3) rest the pointer on a key mark and read its tooltip; (4) right-click a
  key: **Duplicate Key** should be dimmed only where there is no room beside the key, and **Full
  Turns to Next Key** should never show on the All keys row. *(The window captured at six moments on
  the old and new builds, the same but for the "ms per sample" readout, and the profile of real
  drags, verified by `agent via computer use` and `agent via --control`, 2026-12-25; tooltips and
  right-click menus can't be opened in the background.)* *(A right-click on a Camera lane's key with
  a key after it listing Steady, Ease, Hold, Full Turns to Next Key, Duplicate Key and Delete Key; a
  Shape lane's key that keys only the fractal listing no Full Turns (turns belong to the Camera and
  Placement tracks): `agent via computer use`, 2026-12-28.)* → `docs/features/timeline-and-video.md`
- [ ] **Light 2026-12-20 — Typing, then dragging a key keeps two undo steps**: type a new value in
  an Inspector number box (e.g. `Scale`) and, without pressing Return, drag a key on the timeline
  ruler; press ⌘Z once. You should see: the key move undone and the typed value kept; a second ⌘Z
  undoes the typed value. Repeat with a Bézier handle in the Curve Editor (**Curves**). *(The same
  with a key dot in the Curve Editor: a typed Scale, then the dot dragged; one ⌘Z undid the move and
  kept the typed value, a second undid the typed value: `agent via computer use`, 2026-12-28.)*
  Records in `docs/features/timeline-and-video.md`.
- [ ] **Step 57b — Spline Curve Editor 2D key drag, Bézier handle feel & double-click insert**:
  (1) Open **Animate** (Timeline), toggle **Curves** on, pick `Scale`, and click **Init Keys [0,1]**
  on an unkeyed parameter — two key dots at `0 s` and `Length` should appear on the graph with exact
  Y-axis ticks. (2) Drag a key dot holding `Shift` (it should keep to one axis) and holding `Option`
  (no time snapping). (3) After dragging a handle knob, choose **Reset Custom Handles** from the key
  dot's right-click menu (or switch to a different easing in the bar) — the handles should reset
  cleanly. *(A key dot dragged sideways and down with the curve following and `⌘Z` undoing the whole
  drag in one step, a double-click on the canvas inserting a key, Smooth Tangents, a handle knob
  dragged with the curve bending and no overshoot, and Reset Handles appearing in the key bar and
  resetting them: `agent via computer use`, 2026-12-28.)* → `docs/features/timeline-and-video.md`
- [ ] **Step 57a — Hover key thumbnail previews & live Custom Camera orbit during playback**: Open
  **Animate** (Timeline), run **Quick Loops → Turntable 360°**, press **Space** to play, toggle
  **Custom Camera** on, and orbit/zoom smoothly with the pointer while playback runs. *(Playback
  with Custom Camera banner/Return and Auto-Key OFF preview without adding keys verified by `agent
  via --control`, 2026-12-22.)* *(The pointer resting on a key mark bringing up the preview card
  with a rendered thumbnail and the change summary above the timeline: `agent via computer use`,
  2026-12-28.)* → `docs/features/timeline-and-video.md`
- [ ] *(Optional, hard to set up)* **Low disk space**: rendering a video to a nearly full disk
  asks before Render Anyway. → `docs/features/timeline-and-video.md`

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
