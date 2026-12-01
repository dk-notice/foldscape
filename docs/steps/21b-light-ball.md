# Step 21b — Light ball (2026-12-01)

The sun can now be placed by eye: Look → Light starts with a ball standing for the scene as the camera
sees it, the sun a dot on it. Built as gpucaster-mac's light ball (`LightControls.mm`, owner's choice).

## What was built

- **`LightBall`** (UI): a shaded grey ball, 132 points. The dot is in the sun's colour (grey and small
  when the sun is off). **Solid** = the sun lights the side we see; **hollow ring** = it shines from
  behind the scene, towards the camera.
  - Drag the dot: the sun follows; it stays on its side (front or behind) for the whole drag. Past the
    rim it's held at the rim (side-on).
  - Press elsewhere on the ball: the sun jumps there, on the side it was on, and can be dragged on.
  - Double-click the dot: flips front ↔ behind at the same spot ("Sun in Front" / "Sun Behind").
- **The maths** (Model, `Lighting`): `sunInView(of:)` gives the way to the sun in the camera's terms
  (right, up, towards the viewer), *including the camera's tilt*, so the ball matches the picture.
  `setSunInView(_:of:)` turns a ball point back into azimuth and elevation, stored as world angles or
  camera-turn angles as **Follows camera** says. Straight up or down keeps the old azimuth.
- **A drag** goes through `AppState.placeSun` → `movingLighting` (unobserved, as 21a's picture drag), so
  only the ball and the picture redraw; release = one undo step, "Move Sun". A half-typed angle is sent
  at the press, before the drag.
- A gray caption under the ball says what the dots mean and that a double-click flips the sun (owner
  asked: the double-click was the way behind the shape, but nothing said so).
- Sun azimuth and elevation lost their sliders (owner agreed): the ball does that job; the boxes stay
  for exact numbers.

## Known limits

- The dot follows the camera each time a move is written into the scene: at the end of a drag or a
  trackpad gesture, and with a mouse wheel each time it rests 0.25 s. Never per frame (step 18a's rule).
  Measured with a temporary `_printChanges()` log: one long orbit drag = one ball redraw, at mouse-up.
  The owner saw it move "during" a move, i.e. at those commits; it costs nothing visible.
- While mixing, the ball shows and moves end A's sun (as every inspector edit).
- VoiceOver reads the ball's value but can't move it; the number boxes under it can.

## Tests

`LightBallTests` (5): a ball point gives back the same point with the tilted default camera, switch on
and off; reading and placing back changes nothing; right / up / middle mean what they show; a ball
drag is one undo step; flipping mirrors front to back and undoes. Reference images unchanged.

Checked on screen (background control): dot drawn hollow for the default sun (behind, upper left);
dragging it relit the picture, one Undo restored the exact angles; a click on the ball moved the sun
there; a double-click flipped it to a solid dot; orbiting moved the dot (sun fixed in the world).

## Try in the app

- Look → Light: drag the dot on the ball and watch the shadows. ⌘Z undoes the whole drag.
- Double-click the dot to put the sun behind the shape (rim light) or back in front.
- Turn on Follows camera and orbit: the dot stays put, like the lighting.
