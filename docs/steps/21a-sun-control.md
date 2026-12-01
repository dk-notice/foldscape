# Step 21a — Sun follows camera, Move picker, sun drag (2026-12-01)

The sun used to be fixed in the world and could only be moved with two sliders. Now it can follow the
camera, and it can be dragged in the picture.

## What was built

- **Follows camera** (Look → Light, a checkbox under Sun elevation). `Lighting.sunFollowsCamera`, saved
  in the scene (missing in older files = off), undoable. When on, `sunAzimuth` is measured from the
  camera's turn (`OrbitCamera.yaw`): 0 lights from behind the camera, 90 from the picture's right. Only
  the turn follows: elevation stays the world's, so tilting the view never drops the sun below the
  horizon (owner agreed). Turning it on or off converts the azimuth so the light doesn't move
  (`withSunFollowingCamera`). The renderer gets the world direction: `LightingUniforms(_:cameraYaw:)`.
  No shader change.
- **Move picker** in the toolbar (`MoveTarget`: Camera, Sun), a viewing choice. With Sun, a drag swings
  the sun; Shift-drag, right-drag and scroll still move the camera (the sun is infinitely far: nothing
  to slide or bring nearer). **Option-drag** swings the sun whatever is picked.
- **Sun drag** (`Lighting.swingSun`, `AppState+SunMove`): the sun moves like a dot on a ball in front
  of the camera: right → lit more from the picture's right, up → higher. When the sun is behind the
  scene, left and right swap (the far side of the ball); the side is decided once at the press, so the
  sun doesn't stall at the edge. 0.3° per point, like orbiting. Like the camera (18a), the light while
  dragging lives in `movingLighting`, unobserved, and is written at mouse-up as one undo step
  ("Move Sun"). A camera commit landing mid-drag (the wheel's 0.25 s timer) leaves the dragged sun alone.

## Blending (mixer and timeline)

Same switch on both ends: azimuths blend as before. Different switches: both suns are turned into world
directions (each with its own key's camera), blended, and the switch flips at the halfway point with
the sun kept where it is, so the light never jumps. The mixer uses the scene's one camera for both ends.
On a smooth camera path the timeline corrects for the curve's turn (found in review).

## Known limits

- While mixing towards B, a sun drag moves A's sun, as inspector edits do; at Mix 1 the picture shows
  only B's light, so the drag shows nothing until the mix moves back.
- The inspector's azimuth and elevation update when the drag ends, not during it (as the Camera tab).

## Tests

`SunControlTests` (10): saved and older files, switching never moves the sun, following keeps the light
fixed in the picture while orbiting, azimuth 0 / 90 meaning, undo, mixed switches blend without a jump
(straight and smooth paths), drag direction on both sides, one undo step on release, camera commit
mid-drag. Reference images unchanged (the switch is off by default).

Checked on screen (background control): Sun picked → drag moved the light, camera still; one Undo put
it back; Follows camera on → no jump; orbit → still lit from the same side. Option-drag can't be sent
in the background: the owner checks it.

## Try in the app

- Pick the sun icon in the toolbar and drag in the picture: the shadows swing. ⌘Z undoes the whole drag.
- Back on Camera, hold Option and drag: the sun moves without switching the picker.
- Look → Light → Follows camera on, then orbit: the shape stays lit from the same side of the screen.
