# Camera

## What it does

An orbit camera: it circles a **target** point, like a turntable you can also tilt. Drag to orbit,
scroll or pinch in towards the spot under the pointer or back out, and use two View menu commands
to find your way back: **Frame Shape** fits the whole shape in the picture, **Get Out** backs out of it.

| Field of view 20° (distance 12.2) | 42° (the default, distance 5.6) | 80° (distance 2.6) |
|---|---|---|
| ![The default shape through a narrow view](../images/feature-camera-fov-20.jpg) | ![The default scene](../images/feature-lights-sun.jpg) | ![The default shape through a wide view, close up](../images/feature-camera-fov-80.jpg) |

Each picture changes the field of view and the distance together, so the shape stays about the
same size: a narrow view from far away flattens it, a wide view from close up makes the near cubes
loom.

## How to use it

Every gesture and row: [controls.md, In the picture](../controls.md#in-the-picture) and
[Camera tab](../controls.md#camera-tab).

- **Drag** orbits the target. **Right-drag** or **Shift-drag** pans: camera and target slide
  together, and the point under the pointer stays under it. Pitch stops at ±89°, so the view never
  flips over the top. (With the floating **Move** pill at the top center of the picture set to Light or Fractal, a plain drag moves that
  instead, and on Fractal Shift-drag slides the fractal; right-drag still pans; see [Lights](lights.md) and [Placement](placement.md).)
- **On a trackpad:** **two-finger drag** orbits using both X and Y movement, **Shift + two-finger
  drag** pans, and **pinch** zooms toward the surface under the pointer — all without momentum
  coasting so framing stops cleanly when fingers lift. Prefer trackpad scroll-to-zoom? Enable
  **View → Navigation → Trackpad Scroll Zooms** (remembered across launches).
- **On a mouse:** **scroll wheel** zooms in toward the surface under the pointer or backs out.
  Toggle **View → Navigation → Invert Mouse Scroll Zoom** to flip wheel direction (remembered
  across launches).
- **Surface-aware zoom & gentle recentering:** zooming **in** scales step size by clearance to the
  nearest surface ahead so a wheel tick near a front edge slows down smoothly instead of punching
  inside, and uses a small 5 × 5 ray-grid neighborhood fallback around the cursor (~±4–7 pt on
  Retina) so lacy fractal gaps still catch adjacent strands. Over open sky, the camera closes in on
  the orbit target while keeping the target fixed.
  Zooming **out** backs away from the target and gently drifts an off-center orbit target back
  toward the shape's middle (staying still when already centered, and capping lateral drift at close
  range so macro details stay framed).
- **Visible orbit pivot:** whenever a viewport gesture or camera command moves the orbit target
  (pan, ⌘-double-click, zooming toward a surface or recentering out, Frame Shape, Get Out, Reset
  Camera, or recalling a slot), a subtle center reticle flashes briefly and fades out.
- **Option-scroll** changes the field of view (5°–120°).
- **⌘-double-click** a surface: the camera stays where it is, turns to face that spot, and orbits it
  from then on. A plain **double-click** only focuses the lens there ([Lens and post](lens-and-post.md)).
- **Camera Memory Slots (`[1–4]`):** the compact `[📷 1 2 3 4]` capsule beside the top **Move** pill
  (and **View → Camera Slots**) stores up to four viewpoints saved with `.foldscape` files. Click an
  empty slot (or Option-click / press **⌃⌘1–⌃⌘4** / right-click → Save or Update) to save the current
  camera; click a filled slot (or press bare **1–4** when not typing in a box) to jump straight to
  that angle without touching the fractal, lights, or undo history (except adding a Camera key when
  the Camera track has keys and the cursor isn't on one). Right-click a slot to recall, save/update,
  or clear it.
- **View → Frame Shape (⌘9):** keeps the viewing direction, makes the shape's middle the target and
  backs off (or comes closer) until the whole shape fits. Works from inside the shape too.
- **View → Get Out (⇧⌘0):** keeps the direction, makes the shape's middle the target and puts the
  camera far enough out that no orbit passes through the shape. A camera already further out keeps its
  direction and its distance from the middle, and only moves so it orbits the middle again. For both, a beep and a brief HUD notice mean there was nothing to do (for Frame Shape:
  no shape in sight; double-clicking or ⌘-double-clicking empty sky likewise shows a brief HUD notice,
  and while the corner says `preparing shader…` either one only says "Shader still preparing").
- **View → Reset Camera (⌘0):** back to the default view.
- **Camera tab → Camera section:** number tiles for **Field of view** and **Distance**, **Yaw**
  and **Pitch**, and **Target X, Y, Z**, with **Position** (read only) under them. Distance and Target have
  no bar. A drag on Distance moves it 1 % of its value a point; one on a Target tile, 0.5 % of
  the camera's distance a point, so both are as fine in a close-up as far out.
  A typed Yaw wraps round, as orbiting does: 270 becomes −90, the same direction. Its Reset is the same as ⌘0.
- Any camera move, Frame Shape and Get Out pause timeline playback first.

Camera moves are never undone: undo steps back through the shape and look and leaves the camera
where it is; ⌘0 is the way home. (A move that adds a timeline Camera key is undoable, like any added
key.) The camera is saved with the scene, and presets bring their own.
The mixer never moves it (both ends share one camera). Keys on the timeline's Camera track hold a camera (other tracks' keys don't), and the
camera travels between them on a straight or a smooth path (Timeline → Smooth Camera Path).

## How it works

**What is stored.** The camera stores where it looks and from how far: target, distance, yaw, pitch
and field of view, never its position. The position is worked out from them, so the camera can't
drift off its orbit. Yaw 0, pitch 0 sits on the +z axis looking towards −z; +y is up. The formulas
for the camera's axes and each pixel's ray: [math.md, "The camera"](../math.md#the-camera). On the
CPU the camera is kept in `Double`; the GPU gets `float` at the last moment.

**Moving in and out multiplies.** Each scroll tick multiplies the distance by a factor, so a tick
feels the same at distance 10 or 0.0001, and the camera can never reach the point it heads for.
Over open sky with no foreground surface in the forward cone and an already-centered target,
scrolling back returns cleanly; near a front edge zoom-in scales by forward clearance, over a
surface the target moves toward it, and zooming out gently drifts an off-center target back toward
the shape's middle. The distance runs from 10⁻⁶ to 10⁴. Pan moves by fractions of the
picture's height measured at the target's distance, so the scene follows the pointer at any zoom.

**Towards the pointer & surface-aware zoom.** Scrolling or pinching in asks the renderer (`probeZoom`)
for two tiny `.focusProbe` grids in one GPU command buffer: a 5 × 5 ray grid around the pointer
(taps spaced `max(2, height / 250)` drawable pixels apart, ~±4–7 pt on Retina; exact center ray
first, falling back to the nearest ring hit so lacy fractal gaps still catch adjacent strands) and
an aspect-matched forward cone (7 rows tall, width scaled to the viewport's aspect) covering the central 65 % of the viewport to find `nearestAhead`. Camera and
target scale about the surface point along its ray so that spot stays on its pixel, and
`OrbitCamera.surfaceAwareDollyFactor` scales/caps step travel against `nearestAhead` so a wheel tick
over a gap or far wall slows smoothly near a front edge instead of punching inside. The anchor is
reused while the pointer stays within 3 points, nothing else moves the camera, the fractal and its
placement are the ones measured (a key or the control channel can change the shape under a still
pointer; with Custom Camera on over a playing clip the shape may change), the picture is bent
as it was, and more than half
the measured clearance remains (refreshing once half the gap closes). A wheel click that arrives
while the probe is out (about a frame) waits for its answer. ⌘-double-click and double-click focus
use the same 5 × 5 neighborhood fallback (`probeSurface`).

The window shows the Shaded picture bent by [Lens distortion](lens-and-post.md), and a probe's
ray goes through the unbent one. So all three probes ask at the point where the window reads
the picture under the pointer (`ViewportRenderer.distorted`, as the eyedroppers and a light
tool's click do): with Lens distortion at `0.5`, a quarter in from a corner, that is `0.09` of
the picture away from the pointer's own place. A debug view is shown unbent and is probed
where the pointer is.

The probe runs the shape's own kernel and never compiles one. While the window is still
waiting for a new combination of shape options to compile ([Rendering](rendering.md), "The
window never compiles a kernel itself"), nothing is measured: the picture still shows the last
shape. A scroll that has to measure then zooms plainly, as over open sky, and keeps no anchor,
so the first tick after the shape is drawn measures afresh; a double-click is refused with the
notice "Shader still preparing" before it pauses playback or asks.

**Timeline zoom-path coupling.** Between two timeline Camera keys whose distances differ, both
straight blends (`OrbitCamera.blend`) and smooth camera paths (`Timeline.smoothCamera`) couple
`target` progress to normalized log-distance progress `s(t) = (d(t) − d_a) / (d_b − d_a)` (via
`expm1` in straight blends, blending smoothly back to the cubic spline when distances match in
smooth paths). Zooming closely onto a surface between keys therefore flies straight along the ray
instead of plunging inside the fractal at mid-blend.

**Orbit pivot reticle.** `ViewportView` draws the brief center crosshair on a `CALayer` sublayer
triggered by an unobserved `AppState.onPivotMoved` callback whenever `moveCamera` or `resetCamera`
moves `camera.target` (not when typing Target X/Y/Z in the Inspector, scrubbing, or loading a file),
adding zero SwiftUI observation or layout work during drags and scrolls.

**Frame Shape** measures the shape actually seen, not its [bounding ball](../math.md#the-bounding-ball)
(often much bigger): a coarse 96 × 96 probe picture from far back along the view line through the
shape's middle (backing off ×3 while the shape touches the edges), then a 160-wide picture from the
camera that fits those points. From all the surface points found, it works out how far back on the
view line the camera must be for every point to fit with an 8 % margin.

**Get Out** measures the shape's **reach**: the farthest surface point from its middle, in 96 × 96
probe pictures from 26 directions. It puts the camera 1.1 × the reach from the middle, so every
orbit position is outside the shape. This takes 0.1–0.3 s (about 1 s on Megastructure).

Both measure the shape alone (a ground is switched off in their copy of the scene) and orbit the
shape's middle: the [placement](placement.md)'s position, the world's centre for an unplaced shape.
The renderer only measures; the model's maths decides the new camera. If the camera, the fractal
or its placement changed while the GPU measured (an undo, the mixer), the answer is dropped.

**Smooth while moving.** While a drag, scroll or pinch moves the camera, the moving camera is kept
where the interface doesn't watch it, and written into the scene once the gesture ends (a mouse
wheel: once it has been still 0.25 s). Writing it on every mouse event made SwiftUI redo the whole
window's layout each time, holding a drag to 16 frames a second (step 18a). So the Camera tab's
numbers change when you let go.

## Files

- Model: `Foldscape/Model/OrbitCamera.swift` (the camera, orbit, pan, dolly, surface-aware dolly
  scaling, gentle zoom-out recentering, look at), `OrbitCamera+Framing.swift` (Frame Shape and Get
  Out's maths), `CameraPath.swift` (the timeline's smooth path with log-distance target coupling),
  `CameraSlots.swift` (the four saved camera viewpoints); blending in `Blend.swift`.
- Renderer: `Renderer+SurfaceProbe.swift` (5 × 5 cursor neighborhood probe and aspect-matched forward
  clearance probe), `Renderer+CameraProbes.swift` (Frame Shape and Get Out's probe pictures),
  `CameraUniforms+OrbitCamera.swift` (Double to float).
- Shaders: `Foldscape/Shaders/CameraRay.h` (each pixel's ray).
- Interface: `Foldscape/UI/ViewportView.swift` (mouse/trackpad routing, surface-aware zoom, `CALayer`
  pivot reticle), `ViewportHUD.swift` (`CameraSlotsPill`, `MoveTargetPill`, `ViewportModeBorder`,
  `ViewportNoticeBanner`), `AppState+CameraMove.swift` (the moving camera and camera slots),
  `AppState+Framing.swift` (Frame Shape, Get Out), the Camera section in `Inspector+Camera.swift`.
- Tests: `OrbitCameraTests` (the camera's maths, surface-aware dolly, zoom-out recentering, save and
  load), `SurfaceProbeTests` (GPU: center hit, lacy-gap neighborhood fallback, forward clearance),
  `CameraFramingTests` (Frame Shape and Get Out's maths), `CameraProbeTests` (GPU: Frame Shape and
  Get Out on real shapes), `CameraMoveTests` (the moving camera, trackpad/mouse routing, navigation
  preferences, pivot callback, camera slots), `EveryDocumentPartTests` & `SceneFileTests` (camera
  slot file persistence, clamping, damaged-file recovery), `UndoTests` (undo leaves the camera
  alone), `TimelineTests` (coupled zoom-path camera blending and smooth path).

## Known limits

- Closer than about 10⁻⁵ to the surface the picture turns blocky: GPU maths is `float`
  (double-float deep zoom is in [plan.md](../plan.md)'s Optional backlog).
- Frame Shape seen at an angle can leave the shape a little off the picture's centre (up to about a
  sixth of its height close up with a wide view): the price of orbiting its exact middle.
- Get Out always ends outside the whole shape (about 26 units out on Megastructure); it doesn't help
  exploring deep inside.
- Frame Shape right after launch, before the first frame, frames for a square picture.
- Scrolling in at a deep crack heads into it, and the picture can go dark in its shadow.
- ⌘-double-clicking an endless ground near the horizon makes a far point the target ([Ground](ground.md)).
- Moves are instant; there is no glide.
- Smooth camera path: a looping clip whose last key repeats the first turns slightly at the seam.

Not verified:

- Trackpad pan and Option-scroll routing are unit-tested through `ViewportView.scrollAction`, but
  raw AppKit `NSEvent` delivery (mouse Shift- or right-drag pan, physical pinch, mouse Option-scroll)
  has no automated UI test. The physical pinch was checked by hand (`owner`, 2026-12-30); mouse Shift- or
  right-drag pan and mouse Option-scroll are not verified.

## Decisions

- **Drags are measured from pointer positions, not the event's `deltaX`/`deltaY`.** Synthesized
  events (remote control, screen recorders, automated checks) often leave the deltas at zero, and
  the drag would do nothing (step 1a).
- **Angles are stored in degrees**, so a saved scene's camera can be read and edited by hand
  (step 1a).
- **The moving camera is kept out of SwiftUI's sight (`AppState.movingCamera`).** A time profile of
  a real drag showed the main thread 100% busy, about half of it in `NSHostingView.layout`, and the
  renderer's draw at 0.4%. Fixed, the same drag went from 16 to 30 frames a second, measured once on
  an M4 Max when the window was capped at 60 Hz (step 18a).
- **Zooming out gently recenters an off-center target toward the shape's middle** (revisited and
  approved in step 56, updating steps 22a/22b). Backing away from the pointer used to fling the
  target ~15 units behind the shape, so step 22b kept the target fixed; pulling out after a deep
  macro close-up then left the pivot stuck on an outer edge until Frame Shape or Get Out. Drifting
  toward `placement.position` capped at `0.35 × Δdistance` (converging smoothly via `1 − old/new`
  at full-shape distance) keeps macro close-ups framed while pulling back, stays pinned when already
  centered, and re-centers naturally once the whole shape is back in view.
- **Trackpad two-finger drag orbits (Shift pans) and Pinch zooms, with zero momentum coasting**
  (step 56). Separating trackpad (`hasPreciseScrollingDeltas`) from mouse wheel avoids accidental
  coasting into surfaces; `View → Navigation → Trackpad Scroll Zooms` restores scroll-zoom on
  trackpads, and `Invert Mouse Scroll Zoom` flips mouse wheels (both remembered in `UserDefaults`).
- **Camera Memory Slots `[1–4]` persist in `.foldscape` scene files** (`CameraSlots` in
  `SceneDocument` / `SceneFile`, omitted when empty, step 56). Saving or clearing a slot is undoable
  (like Mixer B or a Timeline key); recalling a slot moves only the camera and never alters the
  fractal or undo history (except adding a Camera key when the Camera track has keys and the cursor
  isn't on one).
- **Timeline camera target progress couples to log-distance `s(t)`** (step 56). Blending `target`
  linearly in time while `distance` blends logarithmically pulled the camera behind the surface
  mid-zoom; coupling to `(d(t) − d_a) / (d_b − d_a)` keeps zoom transitions exact along the view ray,
  blending smoothly back to `MonotoneCubic` on constant-distance smooth-path pans.
- **A wheel click waits for the probe's answer** instead of zooming towards the target meanwhile, so
  even the first click of a scroll heads for the pointer (step 22a).
- **⌘-double-click, and no glide.** Shift is taken by pan and Option by the light. The turn is
  instant by choice; a short glide was left for later (step 22a).
- **Frame Shape keeps a long shape's near tip a quarter of its width ahead of the camera.** A
  needle seen end-on fits the picture with its near tip at the camera itself (`OrbitCamera.framing`,
  guarded by `CameraFramingTests.framingKeepsANeedleTipAhead`) (step 22b).
- **Frame Shape and Get Out make the shape's middle the target, whatever was the target before.**
  Scrolling in leaves the target on the surface about 0.01 ahead; from there a 60-pixel drag swung
  the view about 25°. With the middle as target a drag turns the whole shape in place. The price is
  the off-centre picture under Known limits (step 22b).
- **Get Out goes beyond the shape's reach; three nearer answers were tried and dropped** (step 22b):
  - The nearest spot outside the solid, sliding the target along: the shape then turned about a
    point off to one side (0.1–0.6 off in Carved Cube, about 20 in Megastructure).
  - The nearest spot with sky in at least 2% of directions: in Fractal Dodecahedron that is a
    crevice in the skin facing a wall, and 6–8 of 12 orbit positions from it were black.
  - Backing out along the view until 40% of directions are sky: outside the skin (Dodecahedron
    1.6, Football 1.85, Cathedral 2.1), but orbiting from there still entered Sierpinski
    Octahedron's tips (44 of 60 positions) and Coral's bumps.
  - Beyond the reach: from inside every preset, 60 orbit positions around the new camera, none
    inside and the nearest surface at least 0.24 away.
- **The margin is 1.1 × the reach.** From there the shape covers at most 29% of the directions
  around the camera (a cap of half-angle asin(1/1.1)), so the view is mostly sky wherever the orbit
  goes (step 22b).
- **The middle is the placement's position, not a measured centre.** A shape pushed off its own
  middle by the Fractal tab's Center or shifts turns about an empty point after Frame Shape or Get
  Out. Accepted: the presets are centred (steps 22b, 23c).
- **Both commands pause playback first and drop the answer if the camera or the placement changed
  while they measured.** During playback the camera changes every frame, so no answer would still
  be valid when it arrived (steps 22b, 23c).
- **The probe distances scale with the placement's size**, so a shape placed at size 4 or ¼ is
  measured from as far away, in its own terms, as an unplaced one (step 23c).
- **The Camera section's numbers are always-visible tiles** (step 72-1). They were a collapsed
  Coordinates group of full-width bars under Field of view (step 58a); as tiles they take three
  rows where the bars took five, and Light's Azimuth and Elevation are always visible too. The
  Target tiles have no bar and scrub by a share of the camera's distance (0.5 % a point, an
  arrow key 2.5 %), not Placement's fixed 0.01: the camera's distance may be anything from 0.000001 to 10000
  (`OrbitCamera.distanceRange`), and a fixed amount would be right at one distance only. The
  share is a first guess, not yet tuned by hand. Distance has no bar either and scrubs by 1 %
  of its value a point (an arrow key 5 %), fog's Distance's speeds: its bar covered 0.01–20,
  and a scrub from a camera closer than 0.01 jumped to the bar's end.
