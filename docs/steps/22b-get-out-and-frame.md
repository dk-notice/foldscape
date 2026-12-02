# Step 22b — Get Out and Frame Shape (2026-12-01)

Two View menu commands that move the camera. Both are camera moves like a drag: not undone, ⌘0
resets. A beep means there was nothing to do. Both keep the shape turning about its middle (owner's
reports, fixed the same day: see "How Get Out got here" below).

## What was built

- **View → Frame Shape (⌘9):** keeps the viewing direction, makes the shape's middle (the world's
  centre, where every shape is centred) the orbit centre, and backs off until the whole visible shape
  fits with an 8 % margin. Works from far away, from too close, from off to one side, and from inside.
  - Measures the shape actually seen, not the bounding ball (often much bigger). A coarse 96 × 96
    probe picture (60° field of view) from far back on the line through the world's centre, backing
    off ×3 while the shape touches its edges or the probe camera is inside; then one 160-wide picture
    from the camera that fits those points. Both sets of hit points are fitted together.
  - The fit (`OrbitCamera.framing(_:around:aspect:)`): camera on the view line through the centre, D
    back, with D the largest of |sideways offset| ÷ (half-width at depth 1) − depth past the centre,
    per point and screen axis; a shape long along the view keeps its near tip a quarter of its width
    ahead (review finding). Seen at an angle the shape can sit a little off the picture's centre (up to
    about a sixth of the height close up with a wide view): the price of orbiting its exact middle.
- **View → Get Out (⇧⌘0):** backs out of the shape: keeps the viewing direction, makes the shape's
  middle the orbit centre, and puts the camera 1.1 × the shape's reach from it, so every orbit position
  is outside the shape and a drag turns the whole shape in place. A camera already further out keeps
  its distance and only orbits the middle again; one already there beeps.
  - The reach: the farthest surface point from the middle in 96 × 96 probe pictures from 26
    directions (`OrbitCamera.aroundTheCentre`, each backed off until the shape fits), 0.1–0.3 s
    (Megastructure 1 s). From 1.1 × the reach the shape covers at most 29 % of the directions.
- Both reuse the main kernel's `.focusProbe` mode (`Renderer+CameraProbes`), so they march exactly as
  the picture does. The renderer only measures; the model's maths (`OrbitCamera+Framing`) decides.
  `AppState+Framing` pauses playback, measures the picture on screen, and drops the answer if
  something else moved the camera meanwhile.
- Plan: the inspector layout step was renamed **22c** (it had the same number).

## How Get Out got here (owner's reports, 2026-12-01)

1. **First version:** the nearest spot outside the solid, sliding the orbit centre along. The shape then
   turned about a point off to one side (orbit centre moved 0.1–0.6 in Carved Cube, ~20 in Megastructure).
2. **Second:** the nearest spot with sky in ≥ 2 % of directions, keeping the orbit centre and turning to
   it. Worse: in Fractal Dodecahedron the nearest such spot is a crevice in the porous skin (distance
   1.07, 7 % sky), facing a wall, and 6–8 of 12 orbit positions from there were black. And scrolling in
   (22a) puts the orbit centre on the surface ~0.01 ahead, so after Get Out a 60-pixel drag swung the
   view ~25° about that point.
3. **Backing out along the view until clear** (sky share ≥ 40 %): the share jumps from under 10 % to
   over half at the outer skin (Dodecahedron 1.6, Football 1.85, Cathedral 2.1), but orbiting from there
   still entered Sierpinski Octahedron's tips (44 of 60 positions) and Coral's bumps.
4. **Now:** beyond the shape's reach. From inside every preset (distance 0.5), 60 orbit positions
   around the new camera: none inside, nearest surface ≥ 0.24 away. Distances: 1.5–2.4 (Megastructure 26).

## Known limits

- Frame and Get Out orbit the world's centre: a shape moved off it (Centre, shifts, post-translation)
  turns about an empty point. Presets are centred.
- Get Out no longer helps you explore deep inside: it always ends outside the whole shape (in
  Megastructure that is ~26 out). Scrolling in still moves the orbit centre to the surface (22a), so
  dragging while zoomed in turns about that nearby point; zooming out now keeps the orbit centre (the
  owner's last report: zooming out after Get Out had sent it ~15 units behind the shape).
- ~~While mixing towards B with a different camera, the measurement uses the blended camera.~~ Not
  possible (found in 27c-3): the mixer never carries a camera.
- Frame Shape right after launch (before the first frame) frames for a square picture.

## Tests

`CameraFramingTests`: the fit keeps every point inside the margin with one on it, for three aspects,
orbits the given centre, is settled, keeps a needle's tip ahead; Get Out's backed-out camera orbits the
middle 1.1 × the reach away, keeps a further distance, and is nil when nothing changes; the 26 views
cover every way. `CameraProbeTests` on the GPU: Frame from far, close and off to the side fits the box's
corners and orbits its middle; Frame finds the shape behind the camera; Get Out backs out of the box
(also with a tiny target distance); the owner's steps (scroll into Fractal Dodecahedron and Sierpinski
Octahedron, Get Out, then 60 orbit positions: none inside); outside it does nothing, or only re-centres
the orbit. Reference images unchanged.

On screen (final version): Fractal Dodecahedron, scroll in to Target (−0.52, 0.81, −1.02), Distance
0.011 → Get Out: Target (0, 0, 0), Distance 1.96, same direction, a lit close-up of the outer surface →
drags of 60 pixels and a large one (Yaw −126° → 35°, Pitch 24° → −19°): the camera stayed outside and the
shape turned about its middle. The ⌘9 and ⇧⌘0 shortcuts: the owner's check.

## What to try

- Fractal Dodecahedron: scroll in until you're among the cubes, ⇧⌘0, then drag: the shape turns in place.
- Carved Cube, Camera tab, Distance 1.45 (red screen), then ⇧⌘0, then ⌘9: the whole cube.
- Pan far off to one side and scroll in close, then ⌘9.
