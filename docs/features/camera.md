# Camera

## What it does

An orbit camera: it circles a **target** point, like a turntable you can also tilt. Drag to orbit,
scroll or pinch to move in and out towards the spot under the pointer, and use two View menu commands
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
  flips over the top. (With the toolbar's **Move** set to Light or Fractal, a plain drag moves that
  instead; see [Lights](lights.md) and [Placement](placement.md).)
- **Scroll** or **pinch** in: camera and target close in on the surface under the pointer together,
  so that spot stays where it is on screen and grows. Over the sky they close in on the target.
  Scrolling **out** backs straight away from the target and keeps it.
- **Option-scroll** changes the field of view (5°–120°).
- **⌘-double-click** a surface: the camera stays where it is, turns to face that spot, and orbits it
  from then on. A plain **double-click** only focuses the lens there ([Lens and post](lens-and-post.md)).
- **View → Frame Shape (⌘9):** keeps the viewing direction, makes the shape's middle the target and
  backs off (or comes closer) until the whole shape fits. Works from inside the shape too.
- **View → Get Out (⇧⌘0):** keeps the direction, makes the shape's middle the target and puts the
  camera far enough out that no orbit passes through the shape. A camera already further out only
  turns to orbit the middle again. For both, a beep means there was nothing to do (for Frame Shape:
  no shape in sight).
- **View → Reset Camera (⌘0):** back to the default view.
- **Camera tab → Camera section:** Target x, y, z, Distance, Yaw, Pitch, Field of view, typed or
  dragged, and the camera's Position (read only). Its Reset is the same as ⌘0.
- Any camera move, Frame Shape and Get Out pause timeline playback first.

Camera moves are never undone: undo steps back through the shape and look and leaves the camera
where it is; ⌘0 is the way home. (Between timeline keys a move first adds a key there, and adding
the key is undoable, like any key.) The camera is saved with the scene, and presets bring their own.
The mixer never moves it (both ends share one camera). Timeline keys each hold a camera, and the
camera travels between them on a straight or a smooth path (Timeline → Smooth Camera Path).

## How it works

**What is stored.** The camera stores where it looks and from how far: target, distance, yaw, pitch
and field of view, never its position. The position is worked out from them, so the camera can't
drift off its orbit. Yaw 0, pitch 0 sits on the +z axis looking towards −z; +y is up. The formulas
for the camera's axes and each pixel's ray: [math.md, "The camera"](../math.md#the-camera). On the
CPU the camera is kept in `Double`; the GPU gets `float` at the last moment.

**Moving in and out multiplies.** Each scroll tick multiplies the distance by a factor, so a tick
feels the same at distance 10 or 0.0001, and the camera can never reach the point it heads for.
Over the sky, scrolling back returns exactly; over a surface the target has moved towards it. The distance runs from 10⁻⁶ to 10⁴. Pan moves by fractions of the
picture's height measured at the target's distance, so the scene follows the pointer at any zoom.

**Towards the pointer.** Scrolling in asks the renderer for the world point under the pointer (the
**surface probe**: a one-pixel render through the main kernel, so it marches exactly as the picture
does). Camera and target are then scaled about that point: the camera slides along its ray to the
point without turning, which keeps the point on its pixel. The probe runs once per scroll; the point
is kept while the pointer stays within 3 points and nothing else moves the camera. A wheel click
that arrives while the probe is out (about a frame) waits for its answer. ⌘-double-click uses the
same probe, then turns the camera to the point and makes it the target.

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
The renderer only measures; the model's maths decides the new camera.

**Smooth while moving.** While a drag, scroll or pinch moves the camera, the moving camera is kept
where the interface doesn't watch it, and written into the scene once the gesture ends (a mouse
wheel: once it has been still 0.25 s). Writing it on every mouse event made SwiftUI redo the whole
window's layout each time, holding a drag to 16 frames a second (step 18a). So the Camera tab's
numbers change when you let go.

## Files

- Model: `Foldscape/Model/OrbitCamera.swift` (the camera, orbit, pan, dolly, look at),
  `OrbitCamera+Framing.swift` (Frame Shape and Get Out's maths), `CameraPath.swift` (the timeline's
  smooth path); blending in `Blend.swift`.
- Renderer: `Renderer+SurfaceProbe.swift` (the point under the pointer),
  `Renderer+CameraProbes.swift` (Frame Shape and Get Out's probe pictures),
  `CameraUniforms+OrbitCamera.swift` (Double to float).
- Shaders: `Foldscape/Shaders/CameraRay.h` (each pixel's ray).
- Interface: `Foldscape/UI/ViewportView.swift` (gestures), `AppState+CameraMove.swift` (the moving
  camera), `AppState+Framing.swift` (Frame Shape, Get Out), the Camera section in `Inspector.swift`.

## How it was checked

- `OrbitCameraTests`: position and axes, pitch stops short of ±90°, yaw wraps, the dolly multiplies
  and never reaches the target, the field of view is clamped, pan moves by the visible height;
  dollying towards a point keeps it on its pixel, dollying out keeps the orbit centre, towards the
  target it equals the plain dolly; look(at:) keeps the position and centres the point; save and
  load.
- `SurfaceProbeTests` (GPU): clicks on a box face give a point on the face and on the clicked
  pixel's ray; the sky gives nothing; the lens doesn't change the answer.
- `CameraFramingTests`: the fit keeps every point inside the margin with one on it, for three
  picture shapes, orbits the given centre and is settled; a needle's tip stays ahead; Get Out's
  camera orbits the middle 1.1 × the reach away and keeps a further distance; the 26 directions
  cover every way.
- `CameraProbeTests` (GPU): Frame Shape from far, close and off to the side fits a box and orbits
  its middle, and finds a shape behind the camera; Get Out backs out of a box (also with a tiny
  target distance); scrolled into Fractal Dodecahedron and Sierpinski Octahedron, Get Out, then 60
  orbit positions: none inside; outside, Get Out does nothing or only re-centres the orbit; both work
  on a placed box.
- `CameraMoveTests`: the picture follows the move at once and the scene is written on release; a
  move between timeline keys adds one key; an edit mid-move keeps the moved camera; Open drops a move
  in progress; trackpad gestures end when the trackpad says; a wheel spin is written once it stops.
- `UndoTests.undoLeavesTheCameraAlone`; `TimelineTests`: distance blends on a log scale, yaw the short
  way round, the smooth path passes through the keys and never overshoots.
- On screen (step 22a): three wheel clicks over a pink hole kept it under the pointer, and the Camera
  tab took the new target and distance once the wheel stopped; ⌘-double-click and pinch were checked
  by hand. Step 22b: in Fractal Dodecahedron, scrolled in to distance 0.011, Get Out gave target
  (0, 0, 0), distance 1.96, same direction; drags then turned the shape about its middle with the
  camera outside. The ⌘9 and ⇧⌘0 shortcuts were checked by hand.

## Not checked

- Option-scroll (field of view) and pan have no test through the gestures; only the model's maths
  is tested.

## Known limits

- Closer than about 10⁻⁵ to the surface the picture turns blocky: GPU maths is `float`
  (deep zoom is planned, [plan.md](../plan.md), Batches 7 and 8).
- Frame Shape seen at an angle can leave the shape a little off the picture's centre (up to about a
  sixth of its height close up with a wide view): the price of orbiting its exact middle.
- Get Out always ends outside the whole shape (about 26 units out on Megastructure); it doesn't help
  exploring deep inside.
- Frame Shape right after launch, before the first frame, frames for a square picture.
- Scrolling in at a deep crack heads into it, and the picture can go dark in its shadow.
- ⌘-double-clicking an endless ground near the horizon makes a far point the target ([Ground](ground.md)).
- Moves are instant; there is no glide.
- Smooth camera path: a looping clip whose last key repeats the first turns slightly at the seam.

## History

[Step 1a](../steps/01a-camera.md) (the orbit camera and its gestures),
[18a](../steps/18a-speed-measurements.md) (the moving camera kept out of SwiftUI),
[22a](../steps/22a-pointer-camera.md) (moving at the pointer, ⌘-double-click),
[22b](../steps/22b-get-out-and-frame.md) (Frame Shape, Get Out),
[23c](../steps/23c-fractal-placement.md) (both orbit the placed shape's middle).
