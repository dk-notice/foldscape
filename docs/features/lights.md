# Lights

## What it does

The fractal is lit by the sun and the sky (see [Sky and fog](sky-and-fog.md)), plus up to three
extra lights. An extra light is either **directional** (far away, like a second sun) or a
**headlight** (a point at the camera that reaches into crevices and insides). Every directional light
can be placed by eye on a light ball, dragged in the picture, or typed in as angles; a headlight
always sits at the camera.

| The sun alone (the default) | Plus a fill light (+) | Plus a headlight |
|---|---|---|
| ![The default scene, lit by the sun](../images/feature-lights-sun.jpg) | ![A fill light lifts the shadow side](../images/feature-lights-fill.jpg) | ![A headlight lights the crevices](../images/feature-lights-headlight.jpg) |

The fill light lifts the side the sun leaves in shadow; the headlight lights the hollows facing the
camera.

## How to use it

Inspector → Light tab, **Lights** section. Every row: [controls.md, Light tab](../controls.md#light-tab).

- **Pick a light:** the picker **Sun · 1 · 2 · 3** shows one light's rows. **+** adds a fill
  light (opposite the sun and at least 15° up, a third as bright, or brightness 1 with the sun off), the flashlight adds a headlight (brightness 0.5),
  **−** removes the extra light shown.
- **The light ball** is the scene as the camera sees it, with a dot per light in its color. A solid
  dot lights the side you see; a hollow ring shines from behind, towards the camera (rim light). A
  headlight is a diamond in the middle. The shown light has a white ring. Click a dot to show its
  light, drag it to move it, click elsewhere on the ball to move the shown light there,
  double-click a dot to flip it front ↔ behind. Under the ball, the light's name says where it
  shines from ("Light 1: right, in front", "Headlight 2: at the camera").
- **In the picture:** toolbar **Move → Light**, then drag: the shown light swings (right → lit more
  from the right, up → higher). **Option-drag** does the same whatever Move says. With a headlight
  shown, the drag orbits the camera, which carries it. Rows and gestures:
  [The Move picker](../controls.md#the-move-picker).
- **The rows:** Azimuth and Elevation (degrees, number boxes), **Follows camera**, Size (softer
  shadows) for directional lights; Brightness and Color for every light.
- **Follows camera:** the light turns with the camera, so orbiting keeps the picture lit from the
  same side. Azimuth 0 then lights from behind the camera, 90 from the picture's right. Only the turn
  follows: elevation stays the world's, so tilting the view never drops a light below the horizon.
  Switching it on or off doesn't move the light.
- **Solo:** hold it to see the shown light alone, with every other light and the sky dark (fog too,
  since it takes the sky's color). Only the window's picture changes: nothing is saved or undone, and
  final renders never see it.

The Lights section's Reset puts the sun back to its default, removes the extra lights and shows the
sun's rows. Each drag,
click or typed value is one undo step ("Move Sun", "Move Light", "Add Light", …).

**Mixer and timeline:** lights pair up by place in the list. Two of the same kind blend setting by
setting (azimuth the short way round). A light on one end only fades in from brightness 0. Two
different kinds in one place: the first dims to 0 at halfway, then the second rises, so no light
pops. Ends that differ in Follows camera blend in the world and switch at halfway without a jump.

## How it works

The renderer is a path tracer (see [math.md, "Path tracing, briefly"](../math.md#path-tracing-briefly)).
A small bright light is almost never hit by a randomly bounced ray, so at every hit point it also
sends one **shadow ray** straight at each light (next event estimation): if nothing is in the way, the
light's contribution is added. Each directional light, like the sun, aims its shadow ray at a random
point of its disc, so one sample has a hard shadow and the average has soft edges as wide as the
light's Size.

A **headlight** is a point at the camera. Its Brightness is what a surface facing it receives at the
camera's orbit distance; nearer surfaces get more and farther ones less, with the square of the
distance. So zooming in keeps what you look at equally lit. Close to the lens it is capped at 100×.
Its shadows fall straight away from the viewer, so it shows none of its own.

The extra lights are a plain loop over up to three lights in the shader, not a
[function constant](../how-it-works.md#function-constants). A light at brightness 0 is skipped. Extra
lights don't show in the sky (no halo), like studio lights; the sun does (the halo,
[Sky and fog](sky-and-fog.md)).

The ball and the names use the light's direction in the camera's terms (right, up, towards the
viewer), including the camera's tilt, so the ball matches the picture. Left, right, upper and lower
count past about 22°.

**Cost** (M4 Max, 1600 × 1000, milliseconds per sample): each light adds one shadow ray per bounce,
about 25–28% per light.

| Scene | none | 1 directional | 2 | 3 | headlight |
|---|---|---|---|---|---|
| Default | 8.94 | 11.40 | 14.18 | 16.63 | 11.60 |
| Megastructure | 5.84 | 7.32 | 8.74 | 9.98 | 7.66 |

## Files

- Model: `Foldscape/Model/Lighting.swift` (the sun, the list of lights, `sun` as a `Light`),
  `Light.swift` (kinds, the fill light, the headlight, clamping), `Light+View.swift` (the ball
  maths, swinging, names), `LightChoice.swift`; blending in `Blend.swift`.
- Renderer: `LightingUniforms+Lighting.swift` (world directions for the GPU).
- Shaders: in `Foldscape/Shaders/PathTracer.h`, `radiance()` (the loop over the lights),
  `extraLight()` (one extra light's shadow ray), `towardsLight()` (a random point of a light's disc).
- Interface: `Foldscape/UI/Inspector+Lights.swift`, `LightBall.swift`, `SoloButton.swift`,
  `AppState+Lights.swift`, `AppState+LightMove.swift` (the drags), `MoveTarget.swift`.

## How it was checked

- `ExtraLightTests`: saved and older files (no extra lights); at most three, clamped; missing fields
  keep their defaults; the fill light faces away from the sun; blends (fade in, kinds swapping in the
  dark, same kinds setting by setting, mixer ends exact); adding and removing are one undo step each.
  On the GPU: an extra directional light draws the same picture as the sun (within 1e-4); a headlight
  alone gives 0.5 × brightness × (5 / d)² in the middle of a box face; a red and a blue light show at
  once.
- `SunControlTests`: Follows camera is saved; switching it never moves the sun; a following sun stays
  put in the picture while orbiting; azimuth 0 lights from behind the camera; mixed switches blend
  without a jump (straight and smooth camera paths); drag directions; a drag is one undo step.
- `LightBallTests`: a ball point comes back as the same point with the tilted default camera; the
  ball's directions mean what they show; a ball drag is one undo step; flipping mirrors front to back.
- `LightHandlingTests`: an extra light goes where the ball says; names for each direction; the
  default sun's name matches its hollow dot; Solo keeps only the shown light and changes only the
  window's picture; a picture drag moves the picked extra light only; a picked headlight can't be
  dragged; a headlight is called "Headlight 1: at the camera"; the shown light falls back when its
  light goes.
- The gallery and reference pictures cover the sun and sky in warm, neutral and orange colors. No stored
  picture uses the default (Cool) colors.
- On screen (steps 21a, 21b, 23a, 23b): a sun drag moved the light with the camera still, one Undo put
  it back; Follows camera on caused no jump and kept the lit side while orbiting; ball drags, clicks
  and double-clicks; + lifted the default shape's shadow side; a headlight at 1.5 washed the default
  shape nearly white, at 0.5 it opened the crevices; inside Megastructure a headlight lit the dark
  slabs; Move → Light dragged light 1 only; a picked headlight's drag
  orbited. Checked by hand: Option-drag, holding Solo, and the picker's hover names.

## Not checked

- No on-screen check of a colored light is recorded (the color popover was not driven); the GPU
  test with a red and a blue light covers the maths.

## Known limits

- Each extra light makes a sample 25–28% slower. If that hurts, the standard fix is one light picked
  at random per bounce; not done.
- While mixing, the ball and drags show and move end A's lights.
- Lights straight on overlap the headlight's diamond in the middle of the ball; a press there picks
  the shown light first.
- The angle boxes update when a drag ends, not during it.
- Keep Mix halfway between two different kinds keeps a light at (near) brightness 0.
- VoiceOver reads every light's name from the ball but can't move them; the number boxes can.

## Decisions

- **The Move picker chooses what a drag moves; there is no click-to-select.** A directional light
  has no position in the picture to click on. Which light is shown in the inspector is a viewing
  choice: not saved, not undone (steps 21a, 23b).
- **Only the turn follows the camera, not the tilt.** With Follows camera on, azimuth is measured
  from the camera's turn and elevation stays the world's; otherwise tilting the view could drop a
  light below the horizon. Switching it converts the azimuth so the light stays put
  (`withFollowingCamera`). (step 21a)
- **A picture drag decides front or behind once, at the press.** Behind the scene, left and right
  swap (the far side of a ball). Deciding it again during the drag made the light stall at the
  ball's edge. Speed 0.3° per point, the same as orbiting. (step 21a)
- **A dragged light lives in `AppState.movingLighting`, which SwiftUI doesn't observe.** Writing the
  scene on every mouse event makes SwiftUI lay out the whole window each time
  ([Rendering](rendering.md), Decisions). It is written once on release, as one undo step. A camera
  move written mid-drag (a mouse wheel's rest) must leave the dragged light alone:
  `SunControlTests.cameraCommitDuringASunDragLeavesTheSun`. (steps 21a, 21b)
- **The ball's dots follow the camera only when a camera move is written into the scene** (end of a
  drag or gesture, a mouse wheel's rest), never per frame, for the same reason. Measured with a
  temporary redraw log: one long orbit drag = one ball redraw, at mouse-up. (step 21b)
- **Azimuth and Elevation are number boxes, without sliders.** The ball does the sliders' job;
  the boxes stay for exact values. (step 21b)
- **Straight up or down keeps the old azimuth** (`Light.setInView`): azimuth means nothing there.
  Past the ball's rim a drag is held at the rim (side-on), on the side it started. (step 21b)
- **The sun is handled as a `Light`** (`Lighting.sun`), so the sun and the extra lights share one
  blend rule, one Follows camera conversion and the ball maths. The sun's fields in the file are
  unchanged. (steps 23a, 23b)
- **Ends that differ in Follows camera blend as world directions** and the switch flips at halfway
  with the light kept where it is. On a curved camera path the timeline also corrects each such
  light for the curve's turn (`Timeline.reaimed`); without it the light jumped
  (`SunControlTests.mixedSwitchesDontJumpOnASmoothPath`). (steps 21a, 23a)
- **At most three extra lights, a fixed loop, no function constant** (`Lighting.maxExtraLights`,
  `MaxExtraLights` in `SharedTypes.h`; `SharedTypesTests` keeps them equal). A scene without extra
  lights costs the same as before the feature: 8.94 against 8.90 ms per sample on the default scene,
  5.84 against 5.77 on Megastructure (M4 Max, 1600 × 1000, 32 samples, best of 5, 2026-12-01). A
  light at brightness 0 is skipped before it draws random numbers, so it changes neither the time
  nor the picture. (step 23a)
- **One random light per bounce was not built.** It would hold the cost at one shadow ray for a
  little more grain early on. Left out because the window already shrinks its preview to keep up
  and most scenes use one or two lights. (step 23a)
- **Headlight brightness is defined at the camera's orbit distance,** so zooming in keeps the
  subject equally lit. The fall-off is measured from the surface point, not from the shadow ray's start a few tolerances off the surface:
  that made it 7 % too bright, caught by
  `ExtraLightTests.headlightLightsWhatTheCameraSeesWithInverseSquareFalloff`. (step 23a)
- **New lights' brightness: headlight 0.5, fill light a third of the sun's.** A headlight at 1.5
  turned the default shape nearly white on screen; 0.5 opens the crevices and keeps the colours. A
  fill light gets brightness 1 when the sun is off, because a third of nothing would add an
  invisible light. (step 23a)
- **Extra lights have no halo in the sky,** like studio lights: only the sun shows there. (step 23a)
- **The sun's brightness doesn't change with its Size** (as in the Shadertoy reference): Size only
  softens shadows. The same holds for extra directional lights. (step 5)
- **Solo darkens the sky too, and changes only the window's picture** (`AppState.pictureScene`):
  the scene, undo, final renders, presets and Keep Mix never see it. (step 23b)
- **A headlight can't be dragged; with one shown, a picture drag orbits the camera,** which is what
  moves it. (step 23b)
- **"In front" / "behind" in a name follow the ball's solid or hollow dot,** except within about 3°
  of side-on, where the name says neither. The shown light's white ring has a dark gap so it stays
  apart from a white dot. (step 23b)
