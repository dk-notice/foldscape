# Step 23b — Handling the lights (2026-12-01)

Every light can now be picked, seen and moved like the sun: a dot per light on the light ball, one
picker for all lights, names in plain words, a Solo button, and a toolbar **Move** picker of
**Camera / Light**. Ideas from gpucaster-mac (`docs/ideas.md`, From gpucaster-mac).

## What was built

- **One Lights section** (owner agreed, instead of separate Light and Extra Lights sections): a
  picker **Sun · 1 · 2 · 3** with + (fill light), flashlight (headlight) and − (remove the shown
  extra light); the ball; a name line with **Solo**; then the shown light's rows (Kind for extras;
  Azimuth, Elevation, Follows camera, Size for directional lights; Brightness, Color). Reset puts the
  sun back to its default and removes the extras. The sky, its colors, Warm / Neutral / Cool and
  Bounces moved to a new **Sky** section (own Reset).
- **The picked light** (`AppState.selectedLight`, a `LightChoice`: `.sun` or `.extra(i)`) is a
  viewing choice: not saved, not undone. `shownLight` falls back to the last extra light, then the
  sun, when the picked one goes (undo, another key, a file).
- **Light ball, every light** (`LightBall`): each light a dot in its color (grey and small when off);
  solid in front, hollow behind; a **headlight** is a small diamond in the middle (it sits at the
  camera) and can't be dragged. The shown light has a white ring (with a dark gap, so it stays apart
  from a white dot). Press a dot: its light is picked; drag it to move it; double-click to flip it
  front / behind. Press the ball off every dot: the shown light jumps there.
- **Names** (`Light.placeName`): from the camera's view: "Upper left, in front", "Right, behind",
  "Straight on", "Directly behind", "Nearly straight on", "At the camera" (headlight). Left, right,
  upper, lower count past about 22°; "in front" / "behind" follow the ball's solid / hollow dot
  (unless within ~3° of side-on). Shown as "Light 2: upper left, in front" under the ball.
- **Solo** (`SoloButton`): hold it and the window shows only the shown light: every other light and
  the sky at brightness 0 (`Lighting.soloed`, owner chose a dark sky). Only the window's picture
  (`AppState.pictureScene`); the scene, undo, final renders, presets and Keep Mix never see it.
  Released also when the button disappears mid-press.
- **Move: Camera / Light**: Light moves the shown light with a drag in the picture, as Option-drag
  always does. With a headlight shown, a drag moves the camera (which carries the headlight). One
  undo step per drag, "Move Sun" or "Move Light".
- **Model**: the ball maths moved from `Lighting` (sun only) to `Light+View` (`inView`, `setInView`,
  `swing`, `isBehindScene`); the sun's old functions call these through `Lighting.sun`.
  `LightChoice` + `Lighting.light(_:)` / `setLight` / `changeLight` / `soloed` reach one light.
  `AppState+SunMove` became `AppState+LightMove` (`moveLight`, `placeLight`, `flipLight`,
  `commitMovingLight`, `setFollowsCamera`).

## Tests

`LightHandlingTests` (11): an extra light goes where the ball says (tilted, turned camera, switch on
and off); a headlight is straight on and named "At the camera"; names for each direction (front,
behind, above, corners, side, near the axis); the default sun's name matches its hollow dot; Solo
keeps only the chosen light and the sky off; Solo changes only `pictureScene`; a picture drag moves
the picked extra light as one undo step and leaves the sun; a picked headlight can't be dragged; a
ball drag of an extra light is one undo step; flipping an extra light; the shown light falls back.
Older tests moved to the new names. All reference and gallery images unchanged.

Checked on screen (background control): + added light 1, ringed and named "Light 1: right, in
front"; clicking the sun's dot picked the sun; Move: Light + an upward drag raised light 1 only;
one Undo restored it; dragging light 1's dot on the ball moved it; the flashlight added a diamond in
the middle, "Headlight 3: at the camera"; with it picked a drag orbited the camera.
Checked by the owner by hand: holding Solo, and Option-drag moving the picked light (background
control can't hold a button or drag with a modifier). Not checked: the picker segments' hover names.

## Known limits

- While mixing, the ball shows and moves end A's lights (as every inspector edit).
- Lights straight on overlap the headlight's diamond in the middle; a press there picks the shown
  light first, otherwise the nearest.
- VoiceOver reads every light's name from the ball but can't move them; the number boxes can.

## Try in the app

- Light tab: + adds a fill light; click its dot, drag it around the ball; double-click to put it behind.
- Hold **Solo** to see what the shown light alone does; let go to see all again.
- Toolbar Move → Light, then drag in the picture: the picked light swings. Pick a headlight and the
  drag orbits instead.
