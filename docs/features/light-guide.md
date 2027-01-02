# Light Guide

## What it does

Draws the shown Local light over the window's picture, so you can see where its bulb is, what
it aims at and how wide its beam is while you place it:

- a **circle** at the bulb, as big as its **Radius** looks from the camera, with a dot at its
  middle (the dot alone for a point light, Radius `0`);
- a **line** from the bulb to the spot it aims at;
- a **cross** on that spot;
- for a narrowed beam (**Beam width** of 150° or less), a **dashed ring** about the aim: the
  beam's rim at the aim's distance.

It is a layer of the window only: no saved image, video, pin or thumbnail has it, and showing
or moving it never restarts the picture.

## How to use it

- Show a Local light in the Light tab ([Lights](lights.md)). The guide is drawn while lights
  are being worked on: while the **Light** tab is showing (with the inspector open), the
  toolbar's **Move** picker is on **Light**, or one of the light's **In picture** tools is on.
  Otherwise it is hidden, so it is out of the way in any other tab.
- **View → Light Guide** (`⌥⌘L`) switches it off altogether, or on again. On at first;
  remembered across launches. It is not part of the scene: not saved in a scene file, not
  undone.
- Only a Local light has a guide. The sun and a directional light are infinitely far away
  (the light ball shows their direction), and a headlight rides on the camera's line of sight.
- With the bulb behind the camera its circle goes, the line runs off the picture's edge
  towards it, and the cross stays. With the aim behind the camera the cross goes instead.
- A light that was never aimed has its cross on the middle it stands around: the shape's
  placed middle, or the point the camera looks at for a light that travels with the camera.
- The guide is drawn through the shape: a bulb or an aim behind a wall looks the same as one
  in the open.

The [control channel](control-channel.md)'s `state` reports the guide drawn now as
`light-guide=` (`none`, or for example `bulb:0.412,0.305/aim:0.5,0.5/ring`: the bulb's and the
aim's places, 0 to 1 across and down the picture, a part that isn't drawn left out, and `ring`
when a beam's rim is drawn; `line` when only a line or an outline is, with neither middle
in front of the camera). `capture-window` shows the guide and `capture` doesn't.

## How it works

`LightGuide` (the model) works out where each part falls in the picture, 0 to 1 across and
down. A world point goes through the camera's own pinhole projection (the one `generateRay`
in `CameraRay.h` uses), then through [Lens Distortion](lens-and-post.md): the window bends
the finished picture, so a guide that wasn't bent the same way would sit beside what it marks
near the edges. The present pass knows, for a point it shows, where to read the picture
(`distortUV()`); the guide needs that the other way round, which is solved per point (a
quadratic for pincushion, a few Newton steps for barrel). Only the Shaded view is bent.

- **The bulb's circle** is the rim of the bulb's ball as the camera sees it: the circle where
  lines from the eye touch the ball, which is nearer the camera and smaller than the ball's
  equator. It is drawn through 128 points, each projected, so it is right off-center, close
  up and in a bent picture.
- **The aim line** is cut where it passes behind the camera. The stretch of it within a
  quarter of a picture of the picture's edges is drawn in 64 pieces spaced evenly across the
  picture, so it bows with a bent picture however far off its ends are. A pincushion picture
  never shows its far corners: there the line runs on to the last point that can be placed.
- **The beam's ring** is a circle about the aim, square to the beam, of radius
  *distance × tan(beam width ÷ 2)*. A beam wider than 150° gets none: the ring would be
  several pictures wide.

The window draws the result with Core Animation layers on the picture's own view
(`ViewportView`), a dark line under a light one so it reads on any picture, as the orbit
pivot's crosshair is drawn. The viewport's renderer reports the scene each frame is drawn from
(`ViewportRenderer.onSceneDrawn`), and the guide is worked out from that scene, so it follows
an orbit, a light drag and a playing clip with nothing for SwiftUI to watch. The layers sit on
the picture's view, so they end at the picture's edge under any [aspect lock](aspect-lock.md).

## Files

- `Foldscape/Model/LightGuide.swift`: the guide's parts and the projection.
- `Foldscape/UI/ViewportView.swift` (the layers), `AppState+LightGuide.swift` (when it is
  drawn, and for which light), `MetalViewport.swift` (the hand-over each frame),
  `ViewportState.swift` (the switch), `ViewMenu.swift`.
- Tests: `LightGuideTests` (the bulb, the aim and the line's ends drawn where the picture
  shows them, in a wide and an upright picture, unbent and at both ends of Lens Distortion's
  range, for a light held each way; the line bowing with the picture, and following a bent
  picture to its edge with the bulb behind the camera; the outline touching
  the bulb's ball; no outline for a point light or from inside the bulb; a bulb behind the
  camera; the ring's size and which beams get one; which lights have a guide, when it is
  drawn, the switch remembered, and `state`'s line).

## Known limits

- **The circle is the bulb's Radius as set, not the shape that lights a surface.** The
  renderer samples a disc turned to face each surface point and shrinks it near a wall
  ([Lights](lights.md)), so close to a surface the lit shape is smaller than the circle.
- **No occlusion.** The guide doesn't know where the shape is: it is drawn the same in front
  of a wall, behind it or inside it.
- **The ring is the beam's rim at the aim's distance, not the pool on the surface.** On a
  surface that is tilted, or nearer or farther than the aim, the lit pool has another shape;
  and a beam that meets the shape before its aim lights that nearer part. **Soft edge** fades
  the beam inwards from the rim the ring marks.
- The lens's blur moves nothing: the guide marks where a sharp picture would have the point.
- A line whose two ends are both more than 64 picture sizes off the picture isn't drawn, even
  if its middle would cross the picture.
- During a fast orbit the guide can be a frame ahead of the picture: the layers move at once,
  the picture when its frame is shown.
- No test looks at the drawn pixels: the tests check the numbers the drawing uses, and the
  drawing was looked at in the built app. How it feels while a light is dragged is a
  [hand check](../hand-checks.md).

## Decisions

- **Drawn by the window, never by the renderer** (step 83; recommended, owner OK'd,
  2027-01-01). As for the composition guides, "never in a render" then holds by construction,
  and a guide that moves costs no restart of the picture.
- **Fed from the frame loop, not from SwiftUI** (step 83). The camera changes at frame rate
  during an orbit, and nothing SwiftUI observes may ([Rendering](rendering.md)). The renderer
  reports the frame's scene; it is handed nothing back.
- **Shown only while lights are worked on, with a switch that is on at first** (step 83;
  recommended, owner OK'd, 2027-01-01). Rejected: a switch that is off at first and shows the
  guide in every tab, and no switch at all (Move: Light only).
- **Local lights only** (step 83; recommended, owner OK'd, 2027-01-01). A headlight carried
  ahead of the camera would be a circle dead center.
- **The beam's ring and `state`'s `light-guide=`** were added to the plan's outline, aim line
  and cross (step 83; recommended, owner OK'd, 2027-01-01): the ring is the one thing about a
  spotlight the outline didn't show, and the line lets an agent check the guide by numbers.
- **The bulb's circle is called its Radius, not its lit size** (step 83): see Known limits.
  From the step's research ([lighting and camera ideas](../research/lighting-and-camera-ideas.md), `L14`).
- **Dimming the guide where the light is behind or inside the shape is Step 118**
  (`docs/plan.md`), which needs a sharp depth of the first hit.
