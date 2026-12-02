# Step 22a — Camera moves at the pointer (2026-12-01)

Two camera moves that use the surface under the cursor: zooming goes where you point, and
⌘-double-click makes a spot the orbit centre. Step 22 was split: 22b is Get Out and Frame.

## What was built

- **The surface probe** (`Renderer+SurfaceProbe`, was `Renderer+FocusProbe`): returns the world
  point of the surface under a window point (nil on the sky or with the camera inside). Same one-pixel
  render of the main kernel as step 8. Double-click focus now derives its depth from that point
  (`dot(point − camera, forward)`), with the same result as before.
- **Scroll and pinch towards the pointer** (`ViewportView.zoom`): camera and orbit target are scaled
  about the surface point (`OrbitCamera.dolly(by:towards:)`). The camera slides along its ray to the
  point without turning, so the point stays on its pixel; the distance to it only multiplies, so the
  camera never passes through. Over the sky it zooms to the target as before. Option-scroll (field of
  view) is unchanged.
  - **Zooming out** backs straight away from the orbit centre and leaves it where it is, and forgets the
    scroll's surface point (changed 2026-12-01, owner's report in step 22b: zooming out away from a point
    pushed the orbit centre ~15 units behind the shape, so dragging swung the shape about an empty spot;
    zooming in again then headed for the stale point).
  - One probe per scroll: the point is kept while the cursor stays within 3 points and nothing else has
    moved the camera (`ZoomAnchor`). A wheel click that arrives while the probe is out (about a frame)
    is held and applied when it answers (`pendingZoom`), so even the first click heads for the pointer;
    the move is written into the scene after that (`finishZoom`).
- **⌘-double-click** (`OrbitCamera.look(at:)`): the camera stays where it is and turns to the clicked
  surface, which becomes the orbit target. Instant (owner chose; a short glide could come later).
  ⌘ because Shift is pan and Option is the sun. Plain double-click still only focuses.
- Camera moves stay out of undo, as before; ⌘0 resets.

## Known limits

- ~~While mixing towards B with a different camera, the probe looks through the blended camera but the
  move edits end A's.~~ Not possible (found in 27c-3): the mixer never carries a camera, so both ends
  share end A's.
- Zooming at a deep crack heads into it: the picture can go dark as the camera enters the shadow.

## Tests

`OrbitCameraTests` (+3): dolly towards a point keeps it on its pixel, never arrives, and in-then-out
returns to the start; towards the target equals the plain dolly; look(at:) keeps the position and
centres the point. `SurfaceProbeTests` (was `FocusProbeTests`): the point lies on the box face and on
the clicked pixel's ray. Reference images unchanged. On screen: three wheel clicks over a pink hole kept
it under the cursor and the Camera tab took the new target and distance once the wheel stopped.
⌘-double-click and pinch (background control can't send them): checked by the owner, working as expected.

## What to try

- Scroll over a detail near the edge of the picture: it grows where it is instead of sliding away.
- ⌘-double-click a bump, then drag: the view orbits around it.
- Pinch on a trackpad over a detail: same as scrolling.
