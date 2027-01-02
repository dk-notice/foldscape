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

- [ ] **⌘Z in the middle of a slider drag** (bug fix, 2027-01-01; only the rule is tested,
  `EditDragTests`: no test can drive a bar's gesture and no scripted pointer can press a key with
  the button down; an agent, 2027-01-02, sent the Undo through `--control` while a scripted
  drag of **Post → Vignette** was under way: both values went back and stayed, the Undo
  History kept its rows and Redo, and the next drag was one step. Untried: a real ⌘Z, and
  the other controls named below): change
  **Shape → Scale** once, then drag another bar (**Post → Vignette**) and, with the button still
  down, press ⌘Z; keep moving the mouse, then let go. You should see both values back where
  they were before and staying there while you move, **Edit → Redo** still offered, and the
  Undo History (⌥⌘Z) with no new rows. A new drag on the bar then works as usual. The same on
  a number tile (**Shape → Center**), the tone curve (**Post**), a pin of the gradient ramp (pull it
  down past the tear-off point after the ⌘Z and let go: no stop is removed) and the color wheel
  in a swatch's popover: there the wheel's knob and the H, S and B boxes should go back to the
  color before the drag, and a Brightness drag after it should keep that hue.
  → `docs/features/inspector.md`

From the fixes of 2026-12-31 (the outside review's session B). An agent checked the tab switch,
the stop popover's Move Right and Only Animated on the Light and Post tabs through `--control`
and background control; these need a real pointer or a key pressed mid-drag.

- [ ] **The two macro moods by eye** (**Light → Mood**, step 90; an agent pressed both chips
  through `--control` and looked at window captures, which show no tooltip and no HDR): rest
  the pointer on **Macro Softbox** and **Backlit Coral** and read their tooltips; open a
  close-up, press **Macro Softbox**, then orbit and zoom: the light should keep its side and
  softness. Press **Backlit Coral** on a shape with thin parts and Subsurface on, and orbit:
  the glow should stay behind the shape ([Lights](features/lights.md)).
- [ ] **The sky's Below amount and the backdrop's Pool size, dragged** (step 85; an agent set
  both as numbers through `--control`, and the menu's Undo was disabled in its background
  window). On **Light → Sky Light** drag **Below amount** up from 0: the shape's underside
  should darken as you drag, and the **Below** tile stop being dimmed. On **World → Backdrop**
  switch the backdrop on, choose **Radial**, raise **Brightness**, give **Center** a light color
  (both colors start black) and drag **Pool size**: the pool behind the shape should grow and shrink. Then **Undo** twice: each drag should go back
  in one step. Page: [Sky and fog](features/sky-and-fog.md).
- [ ] **Fog's Start and tint, dragged** (step 87; an agent set them as numbers through
  `--control` and undid with its `undo`). On **World → Fog** switch fog on, set **Distance**
  to about 2 and drag **Start** up from 0: the shape's near side should clear as you drag,
  from the front backwards. Drag **Tint amount** up: the **Tint** and **Tint brightness**
  tiles should stop being dimmed and the haze take the Tint's color; pick another color in
  the Tint's editor. Then **Undo**: each drag should go back in one step. Page:
  [Sky and fog](features/sky-and-fog.md).
- [ ] **Fog's Scale with camera, clicked** (step 88; an agent switched it through
  `--control` and undid with its `undo`). On **World → Fog** switch fog on, set **Distance**
  to about 15, then tick **Scale with camera**: the picture should not change, and Distance
  should read about 2.7 (15 ÷ the camera's distance). Zoom in close to the surface: the haze
  should stay; untick it and the haze should stay too, with Distance now small. **Undo**
  from the menu: each click should go back in one step. Page:
  [Sky and fog](features/sky-and-fog.md).
- [ ] **The ground's Edge fade, dragged** (step 86; an agent set it as a number and pressed
  the recipe chips through `--control`, and undid a recipe and a Reset with its `undo`; the
  menu's Undo can't be read in a background window). On **World → Ground** switch the ground
  on, choose **Disc**, and drag **Edge fade** up from 0: the disc's rim should soften as you
  drag. Click **Mirror**, then **Edit → Undo** twice: the recipe, then the drag, should each go
  back in one step. Page: [Ground](features/ground.md).
- [ ] **Directionality by hand** (**Surface → Light Through**, step 89): set **Subsurface**
  to 1 and drag the **Directionality** tile up and down. You should see the picture restart
  as you drag and **Edit → Undo** put the drag back in one step, named "Change Subsurface
  Directionality". Then put a light behind a thin part of a shape and raise it: that part
  should glow. Set and undone through the control channel only so far; the glow was judged
  on test renders, not in the window. Page: [Surface](features/surface.md).
- [ ] **A gradient pin dragged past its neighbor** (**Color → Palette**): drag the second pin
  to the right of the third and release without moving on. You should see the pin you dragged
  outlined in the accent color and its part of the fractal lit, not the neighbor's. Page:
  [Surface](features/surface.md).
- [ ] **A palette from a photo still arrives** (**Color → Palette Library → From Photo…**,
  and a photo dragged from Finder onto the gradient ramp; changed 2026-12-31 so a photo slow
  to read can't recolor another scene, which tests cover but no agent could try: the Open
  panel and a drag from Finder are out of reach). Do each once on a scene you leave alone.
  You should see the ramp take the photo's colors as one **Undo** step, "Palette from Photo".
  Then press Play on a clip and choose a photo: the clip should stop and the colors arrive.
  Page: [Surface](features/surface.md).
- [ ] **A pin dragged right after typing:** on the default ramp click the second pin to open
  its editor, type Position 50 without Return, then at once drag that pin a little with a
  quick flick. You should see that same pin (the pink one) move from near 50 %, not from 20 %
  and not the green pin beside it, and one **Undo** put back the drag only. If the green pin
  moves instead, the click that closed the editor came before the typed number: say so, it is
  a known doubt. Page: [Surface](features/surface.md).
- [ ] **The Light Ball hidden mid-drag** (**Light**): drag the sun's dot on the ball and, with
  the button still down, press ⌥⌘1. Come back with ⌥⌘5. You should see the sun where you left
  it, the Azimuth and Elevation tiles still working, and one **Undo** ("Move Sun") putting it
  back. Page: [Lights](features/lights.md).
- [ ] **The Light Guide while a light is dragged** (**Light**, Step 83; an agent saw it still,
  placed by the control channel, not in motion): show a Local light, set **Move** to **Light**
  and drag in the picture, then orbit with **Move** on **Camera** and the Light tab open. You
  should see the circle, line and cross move with the light and stay on the picture through the
  orbit, without trailing it visibly. Then press **⌥⌘L** twice with the **View** menu opened
  in between: the guide should go and come back, and **Light Guide**'s checkmark with it (the
  checkmark was not seen by an agent). Page: [Light Guide](features/light-guide.md).
- [ ] **A Local light's Distance tile and a ball drag's Undo** (**Light**, Step 82-2,
  2027-01-01; an agent set the tile through the control channel and dragged the ball in the
  background, where the Undo menu can't be read): add a light (**+**), switch **Place** on
  and click a surface. Scrub **Distance** left and right: the number should change by about
  one percent a point with no bar showing, and the pool of light should stay on the spot
  while the bulb comes nearer or backs off. Drag the light's dot on the ball: the pool stays
  on the spot, and one **Undo** ("Move Light") puts the bulb back. Page:
  [Lights](features/lights.md).
- [ ] **A deleted palette's name** (**Color → Palette Library**): save a palette, rest the
  pointer on its tile, right-click → **Move to Trash…**, and confirm. You should see the strip
  under the grid no longer show the deleted palette's name (it shows the tile now under the
  pointer, or the active palette's). Page: [Surface](features/surface.md).
- [ ] **Quit during a retried save:** start a large final render (8K, so writing the file
  takes seconds) into a new folder, and while it renders take away the folder's write
  permission in Finder's Get Info, so the save fails. Choose the strip's **Save as PNG
  16-bit…**, pick another folder, and press ⌘Q while the strip says "saving…". You should see
  no "couldn't be written" question; the app quits once the file is there. Page:
  [Final render](features/final-render.md).

- [ ] **The Size menu under an aspect lock** (step 75; an agent read the menu's items and the
  estimate line through background control, which reads a menu without opening it and can't
  work a Save panel): choose **View → Aspect Ratio → 16:9**, switch **Portrait** on, and open
  **File → Render Final Image…**. Open **Size**. You should see four groups with a line between
  them: the window's sizes, then `Reels (1080 × 1920)` and two `9:16` sizes, then the other
  destinations, then Custom. Choose **Reels**, render it, and open the file: it should be
  1080 × 1920 and show what the locked picture showed. Page:
  [Final render](features/final-render.md).

From step 84 (Temperature). An agent set the strip through `--control` and by a click on
it under background control, and looked at window captures; a background drag closed the
editor before it reached the strip, so a real drag is untried.

- [ ] **Dragging the Temperature strip** (**Light → a light's Color swatch → Temperature**):
  drag along the strip, fast and slow, then Option-drag. You should see the editor stay
  open, the number move in steps of 50 K (more slowly with Option, still in steps of 50),
  the strip's line, the wheel's ring and the picture follow without jumping back, and one
  **Undo** step per drag ("Change Sun Color"; "Change Light Color" for an extra light or
  the headlight). Page: [Lights](features/lights.md).

## Camera and navigation

- [ ] **A double-click and a scroll under Lens distortion** (fixed 2027-01-01; tested on
  the view with its probes answered by the test; an agent, 2027-01-02, scrolled and
  double-clicked near two corners under background control and read the spot under the
  pointer and the Focus through `--control`: the spot stayed within 0.001 and the Focus
  matched the spot's depth. Untried: the ⌘-double-click, and how it looks to the eye).
  On **Post → Optics** set **Lens distortion** to `0.5`. Scroll in with the pointer on a
  detail near a corner of the picture: the detail should stay under the pointer. Raise
  **Aperture** (**Camera → Lens**), then double-click a detail near a corner: it should come into focus.
  ⌘-double-click one: it should move to the middle of the picture. Page:
  [Camera](features/camera.md).
- [ ] **The Meter's shortcut and its look on an HDR screen** (Step 80, 2027-01-01; an agent
  pressed the button and the menu item through the control channel, which can't send
  ⌘-shortcuts or show HDR): open a preset, press ⌘E with the Light tab showing, and see a
  notice "Exposure … EV" on the picture and the picture's bright end just under white, not
  flat white; then move a Local light close to the shape and press ⌘E again. ⌘Z should put
  each Exposure back in one step. Recorded on
  [Lens and post](features/lens-and-post.md), "The Meter".
- [ ] **Scrolling while a shader is prepared** (from the outside review's session C,
  2026-12-31; an agent checked the double-click through background control, where a scripted
  scroll didn't reach the picture): switch on a combination of shape options you haven't
  used since the last build (on the **Fractal** tab, check **Menger** under Folds and set
  **Softness** above 0; on the **Transform** tab set **Twist** under Space Warp), and while
  the corner says `preparing shader…` zoom in over the shape with the mouse wheel or a pinch
  (a two-finger trackpad scroll orbits unless **Trackpad Scroll Zooms** is on). You should
  see the app stay responsive (the inspector still answers) and the closer view once the new
  shape is drawn, not a frozen window. Page: [Camera](features/camera.md).

- [ ] **Gestures at the matte's edge** (step 74; an agent checked a drag, a scroll and a
  double-click in the picture and on the matte through background control, which can't send
  these): choose **View → Aspect Ratio → 1:1 (Square)**. Pinch with the pointer over the
  picture, then over the matte; Shift-drag and right-drag starting in the picture and ending
  on the matte. You should see the pinch zoom only over the picture, the two drags pan and
  carry on past the picture's edge, and nothing happen for a gesture that starts on the matte.
  Page: [Aspect lock](features/aspect-lock.md).

- [ ] **The Lock Screen guide against a real Lock Screen** (step 76; the guide's numbers are
  an estimate, since Apple publishes none): choose **View → Aspect Ratio → iPhone** and tick
  **View → Guides → Lock Screen Clock**. Hold an iPhone's Lock Screen (clock at its default
  size) beside the picture. You should see the date and the clock fall inside the band named
  `Clock`, and the flashlight and camera buttons inside the strip named `Buttons`. If they
  don't, note where they are as a fraction of the screen's height. Page:
  [Composition guides](features/composition-guides.md).

- [ ] **The Guides menu in the popover** (step 76; an agent saw the row and its title and
  used the View menu's items, but background control can't open a pop-up menu): open the
  toolbar's **Viewport Quality** popover and open **Guides**. Tick **Diagonals**, then untick
  **Show Guides**. You should see the diagonals appear on the picture at once and the row's
  title change (`Diagonals`, or `2 guides`), then every guide go and the title read `None`.
  Page: [Composition guides](features/composition-guides.md).

## Timeline and video

- [ ] **⌘Z in the middle of a key drag** (bug fix, 2027-01-01; `UndoDuringDragTests` sends the
  mouse events to the real ruler and Curve Editor, but not through a window on screen; an
  agent, 2027-01-02, sent the Undo through `--control` while a scripted drag of a ruler key,
  then of a Curve Editor dot, was under way: each key went back and stayed, Redo was kept,
  and the ruler key's next drag was one step. Untried: a real ⌘Z, and a handle's knob): make a
  Turntable 360° loop, change **Shape → Scale** on a key, then drag a key along the ruler and,
  with the button still down, press ⌘Z; keep moving, then let go. You should see the key back
  where it was and staying there, the cursor not following the mouse, and **Edit → Redo** still
  offered. Drag the key again: it moves, as one undo step. Then the same with **Curves** on:
  a key's dot, and a handle's knob (the knob should not follow the pointer after the ⌘Z).
  → `docs/features/timeline-and-video.md`

- [ ] **Zoom in while a clip plays** (the fixes of 2026-12-31): play a Turntable 360° loop, then
  scroll the mouse wheel, or pinch, in towards the shape. You should see the clip pause and the camera move
  closer. With **Custom Camera** on, the clip keeps playing and the camera still moves.
  → `docs/features/timeline-and-video.md`
- [ ] **Space right after a mouse-wheel scroll**: with a clip paused, scroll the mouse wheel to
  zoom and press Space within a quarter second. You should see the clip play on from the
  zoomed view. → `docs/features/timeline-and-video.md`
- [ ] **A pinch on the ruler cut short**: start a pinch on the timeline ruler and switch apps
  (⌘Tab) mid-pinch; come back and, with the cursor in view, press the strip's Zoom In button (the magnifier with a
  +). You should see the zoom centered on the cursor, not on where the pinch was. → `docs/features/timeline-and-video.md`
- [ ] **A pinch over the ruler's keys** (the keys became one view, 2027-01-01): with the
  pointer on a row of keys, pinch on the trackpad. You should see the ruler zoom about the
  point between the fingers, as it does over an empty stretch. → `docs/features/timeline-and-video.md`
- [ ] **Option-drag a key**: hold Option and drag a key on the ruler past a half second. You
  should see it move freely, without catching on the half second, the cursor or other keys.
  → `docs/features/timeline-and-video.md`
- [ ] **⌘Z while dragging a key**: make any edit, then drag a key on the ruler and press ⌘Z
  with the button still held, then let go. You should see the key back where it started and
  the edit before the drag undone, and Edit → Undo should not offer "Undo Move Key". → `docs/features/timeline-and-video.md`
- [ ] **VoiceOver on a key**: with VoiceOver on (⌘F5), move to a key on the ruler. You should
  hear its name and time, its easing, and what it changes; VO-Space selects it, and its
  actions (VO-Command-Space) hold the easings, Move 0.1 Seconds Later and Earlier, Duplicate
  Key and Delete Key.
  → `docs/features/timeline-and-video.md`
- [ ] **Undo while dragging a curve handle**: in the Curve Editor, drag a key's handle and press
  ⌘Z with the button held, then move on. You should see no other key's handle change.
  → `docs/features/timeline-and-video.md`
- [ ] **Shift-drag and Option-drag a curve key** (the dots became one view, 2027-01-01): in
  the Curve Editor, hold Shift and drag a key's dot mostly sideways, then mostly up. You
  should see it keep its value in the first drag and its time in the second. Then hold
  Option and drag a dot past a half second: it should move freely, without catching on the
  half second, the cursor or other keys. → `docs/features/timeline-and-video.md`
- [ ] **⌘Z while dragging a curve key**: make any edit, then drag a dot in the Curve Editor
  and press ⌘Z with the button still held, then let go. You should see the dot back where it
  started, and later edits should each still be one undo step.
  → `docs/features/timeline-and-video.md`
- [ ] **A pinch over the Curve Editor's dots, and VoiceOver on one**: with the pointer on a
  dot, pinch: the graph should zoom about the point between the fingers. With VoiceOver on
  (⌘F5), move to a dot: you should hear the setting's name and the key's time, then its
  value and easing, and VO-Space selects it. → `docs/features/timeline-and-video.md`
- [ ] *(Optional, hard to set up)* **Low disk space**: rendering a video to a nearly full disk
  asks before Render Anyway. → `docs/features/timeline-and-video.md`

## Visual hunting studio

- [ ] **Vary's tiles during a slider drag** (the fix of 2026-12-31): open **Studio → Vary**,
  then drag Fractal's Scale slowly. You should see all nine tiles stay as they were before the
  drag until you let go (the center one used to jump to the drag's first step). Page:
  [Visual hunting studio](features/studio.md).
