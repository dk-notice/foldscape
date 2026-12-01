# Step 22b — Get Out and Frame Shape (2026-12-01)

Two View menu commands that move the camera. Both are camera moves like a drag: not undone, ⌘0
resets. A beep means there was nothing to do. Both keep the shape turning about its middle (owner's
report after the first version, fixed the same day: see "Orbit centre" below).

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
- **View → Get Out (⇧⌘0):** moves the camera to the nearest **open space** and turns it to keep
  looking at its orbit centre. Open space: outside the solid with sky in at least **2 %** of
  directions (`Renderer.openSky`).
  - Candidates (`OrbitCamera.escapeCandidates`): 24 shells of 26 directions (cube faces, edges,
    corners) around the camera, radii from 0.2 % of the camera's distance from the world's centre,
    ×1.5 per shell. Not the distance to the target: ⌘-double-click can make that tiny.
  - One GPU job tests every spot for "inside the solid" (a one-pixel probe, starting inside = negative
    distance estimate). Then nearest shell first, the sky share from each spot outside: six 48 × 48
    pictures of 90°. The first open spot wins; one shell further the same way when that is open too,
    so the camera isn't left touching a wall.
- Both reuse the main kernel's `.focusProbe` mode (`Renderer+CameraProbes`), so they march exactly as
  the picture does. The renderer only measures; the model's maths (`OrbitCamera+Framing`) decides.
  `AppState+Framing` pauses playback, measures the picture on screen, and drops the answer if
  something else moved the camera meanwhile.
- Plan: the inspector layout step was renamed **22c** (it had the same number).

## Orbit centre and open space: what the owner found, what was measured

The first version slid the orbit centre along with the camera (Get Out) and put it at the visible
points' middle depth (Frame). The owner saw the shape turn about a point off to one side. Measured
offscreen, Get Out had moved the orbit centre 0.1–0.6 units in Carved Cube, up to 1.3 in Fractal
Dodecahedron and ~20 in Megastructure.

The Megastructure jumps had a second cause: the sky check. Its 6 × 6 pictures counted any surface
within a ray's (wide) width as a hit, which closed the gaps between Megastructure's slabs, so from
anywhere among them it found no sky and searched far away. Sky share at 48 × 48:

| Where | Sky |
|---|---|
| Megastructure among its slabs (window shows sky between them) | 12–22 % |
| Carved Cube from outside | 96 % |
| Fractal Dodecahedron at distance 0.3 (black, two small sky patches) | 0.4 % |
| Carved Cube's channels and middle hollow | 0–0.6 % |

"Any sky" left the camera in a black channel beside a pinhole; 2 % separates the two groups.

Reviewed and kept: when the orbit centre is near and the move large, the camera turns a lot to face it.
Sliding the centre along instead brought the off-centre pivot back (Dodecahedron moves are often twice
the target distance), and facing the shape's middle or the ⌘-double-clicked spot is a sensible view.

## Known limits

- Frame orbits the world's centre: a shape moved off it (Centre, shifts, post-translation) turns about
  an empty point. Presets are centred.
- The sky share counts the six pictures' pixels as equal, though corner pixels cover less of the view;
  harmless at today's margins (0.6 % against 12 %).
- While mixing towards B with a different camera, the measurement uses the blended camera but the
  move edits end A's (same as 22a).
- Frame Shape right after launch (before the first frame) frames for a square picture.

## Tests

`CameraFramingTests`: the fit keeps every point inside the margin with one on it, for three aspects,
orbits the given centre, is settled, keeps a needle's tip ahead; candidates grow, look backwards
first, and don't depend on the target distance. `CameraProbeTests` on the GPU: Frame from far, close
and off to the side fits the box's corners and orbits its middle; Frame finds the shape behind the
camera; Get Out leaves the box nearby keeping the orbit centre, works with a tiny target distance,
leaves Carved Cube's closed hollow and its solid for open space, stays put among Megastructure's slabs
(four distances), and does nothing outside. Reference images unchanged.

On screen (after the fixes): Carved Cube at distance 1.45 (red) → Get Out to dim but visible walls,
Target still (0, 0, 0), camera turned ~1° → Frame Shape: whole cube, centred, Target (0, 0, 0) → a big
drag: the cube turned about its middle. Megastructure at distance 3 → Get Out: nothing moved. The ⌘9
and ⇧⌘0 shortcuts: the owner's check.

## What to try

- Carved Cube, Camera tab, Distance 1.45 (red screen), then ⇧⌘0: you're in a channel inside the cube.
  Then ⌘9: the whole cube.
- Pan far off to one side and scroll in close, then ⌘9.
- Outside the shape, ⇧⌘0 just beeps.
