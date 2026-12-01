# Step 22b — Get Out and Frame Shape (2026-12-01)

Two View menu commands that move the camera without turning it. Both are camera moves like a drag:
not undone, ⌘0 resets. A beep means there was nothing to do.

## What was built

- **View → Frame Shape (⌘9):** slides and zooms so the whole visible shape fills the window with an
  8 % margin, centred, looking the same way. Works from far away, from too close, from off to one
  side, and from inside the shape.
  - Measures the shape actually seen, not the bounding ball (often much bigger). A coarse 96 × 96
    probe picture (60° field of view) from far back on the line through the world's centre, backing
    off ×3 while the shape touches its edges or the probe camera is inside; then one 160-wide picture
    from the camera that fits those points. Both sets of hit points are fitted together.
  - The fit (`OrbitCamera.framing`) is exact pyramid fitting: per screen axis, the closest camera
    depth that keeps every point inside, centred; the tighter axis sets the depth, the other is
    re-centred at that depth. The new orbit target is the middle of the visible points' depth.
- **View → Get Out (⇧⌘0):** moves the camera to the nearest **open space**: outside the solid
  **with some sky in sight**. The first version stopped at "outside the solid", and on screen that
  left the camera in Carved Cube's closed middle hollow: black, no use. Now Get Out also rescues a
  camera stuck in a closed hollow.
  - Candidates (`OrbitCamera.escapeCandidates`): 24 shells of 26 directions (cube faces, edges,
    corners) around the camera, radii from 0.2 % of the camera's distance from the world's centre,
    ×1.5 per shell. Not the distance to the target: ⌘-double-click can make that tiny (review finding).
  - One GPU job tests every spot for "inside the solid" (a one-pixel probe, starting inside = negative
    distance estimate). Then nearest shell first, a sky test per shell: six 6 × 6 pictures of 90° from
    each spot outside. The first open spot wins; if the same direction one shell further is also
    outside, it goes there instead, so the camera isn't left touching a wall.
- Both reuse the main kernel's `.focusProbe` mode (`Renderer+CameraProbes`), so they march exactly as
  the picture does. The renderer only measures; the model's maths (`OrbitCamera+Framing`) decides.
  `AppState+Framing` pauses playback, measures the picture on screen, and drops the answer if
  something else moved the camera meanwhile.
- Plan: the inspector layout step was renamed **22c** (it had the same number).

## Known limits

- While mixing towards B with a different camera, the measurement uses the blended camera but the
  move edits end A's (same as 22a).
- Frame Shape right after launch (before the first frame) frames for a square picture.

## Tests

`CameraFramingTests` (the fit keeps every point inside the margin and centred for three aspects, is
settled, puts the target at mid-depth; candidates grow and look backwards first, don't depend on the
target distance; the escape spot rules). `CameraProbeTests` on the GPU with the plain box: Frame from
far, close and off to the side fits the box's corners within a probe pixel or two; Frame finds the
shape behind the camera; Get Out leaves the box nearby, works with a tiny target distance, leaves
Carved Cube's closed hollow for a spot with sky, and does nothing outside. Reference images unchanged.

On screen: Megastructure (preset camera) → Frame Shape zoomed out from 48 to 65 with the whole
shape in view. Carved Cube at distance 1.45 (red, camera inside) → Get Out moved 0.07 into a lit
channel → Frame Shape showed the whole cube, centred. The ⌘9 and ⇧⌘0 shortcuts are for the owner to
check (background control can't send ⌘-keys).

## What to try

- Carved Cube, Camera tab, Distance 1.45 (red screen), then ⇧⌘0: you're in a channel inside the cube.
  Then ⌘9: the whole cube.
- Pan far off to one side and scroll in close, then ⌘9.
- Outside the shape, ⇧⌘0 just beeps.
