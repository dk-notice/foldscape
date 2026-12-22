# Lens and post

## What it does

The **lens** gives depth of field: one distance is sharp, nearer and farther things blur, as with a
real camera's open aperture. **Post** is what happens to the finished light on its way to the
screen: exposure, a tone curve, vignette, grain, colored fringes, and a color grade. **HDR highlights** let the brightest parts shine past white on a screen
that can show it.

| The default (no blur, AgX tone map) | Depth of field: Aperture 2 %, Focus 0.72 × |
|---|---|
| ![The default scene](../images/feature-lights-sun.jpg) | ![The nearest cubes sharp, the rest blurred](../images/feature-lens-depth-of-field.jpg) |

Focus 0.72 × puts the sharp plane on the nearest cubes (the target, the shape's middle, is 5.6 away).

| The default (AgX) | The reference shader's look |
|---|---|
| ![The default scene](../images/feature-lights-sun.jpg) | ![Darker corners, slight fringes, grain, a warm grade](../images/feature-post-reference-look.jpg) |

The reference look is the original Shadertoy's post: Chromatic aberration 0.15 %, Vignette 1,
Grain 2 %, Grade Red gain 1.03 and Blue gain 0.95.

## How to use it

Inspector → Camera tab, **Lens** and **Post** sections; **HDR Highlights** in the
toolbar's **Viewport Quality** popover. Every row: [controls.md, Camera tab](../controls.md#camera-tab).

- **Lens:** **Aperture** (0 = everything sharp; slider 0–2 %, typed up to 50 %) and **Focus** (a
  multiple of the camera's distance to its target: 1 keeps the target sharp; log slider 0.1–10).
  The **Focus at** row shows what that is in world units for the picture's camera (the Custom
  Camera's while that is on). **Double-click** the picture to
  focus on the surface there (one undo step; shows a brief HUD notice over open sky).
- **Post:** **Exposure** in stops (each +1 doubles the light; default +1.2), **Tone map** (AgX,
  the default; ACES, Filmic), **Vignette**, **Grain**, **Chromatic
  aberration**, and the **Grade**: pick All, R, G or B, then Lift (the shadows), Gamma (the
  midtones) and Gain (mostly the highlights) for that channel. Every effect is off by default.
- Post changes never restart the picture: the samples already gathered are shown again with the
  new settings, so you can drag Exposure on a finished picture. The lens restarts it, like any scene change.

Lens and post are part of the scene: saved, undone, and blended by timeline keys (numbers
straight, the tone map switching at halfway). The mixer leaves them
alone: they stay end A's. HDR highlights is a viewing choice (on by default, not saved; grayed out when no attached screen can
show HDR, and no effect while the window is on a screen that can't); final renders have their
own HDR file type ([controls.md, Render Final Image](../controls.md#render-final-image)).

## How it works

**Depth of field** uses a thin lens: each camera ray starts at a random point on the lens and aims
at the point where the pinhole ray meets the plane of focus, so points on that plane come out sharp
and the rest spread over a disc. Over many samples the blur fills in. The maths:
[math.md, "Depth of field"](../math.md#depth-of-field).

Both settings are relative: focus is a multiple of the camera's distance, and aperture is the
lens's radius as a share of the focus distance. A fractal has no natural size and the camera's
distance runs from 10⁻⁶ to 10⁴, so the same settings give the same blur at any zoom, and Focus 1
keeps the target sharp while orbiting, panning and zooming. The price: after double-clicking a
detail in front of the target, zooming moves the plane of focus off it.

At Aperture 0 no random numbers are drawn for the lens, so the picture is exactly the pinhole one.
Double-click focus reuses the pointer's surface probe ([Camera](camera.md)) and turns its distance
into a Focus multiple (`Lens.setFocusDistance`). The debug views ignore the lens.

**Post** runs in the present pass, on the finished average of the samples (blended with the
denoised picture while that lasts; [Rendering](rendering.md)), in this order: chromatic aberration
(red read from slightly further out, blue slightly further in) → exposure →
vignette (dims light towards the corners, like a lens) → tone curve → grade → grain → HDR stretch.
Because it never touches the samples, it can run again on the kept picture at any time. Grain is
seeded by pixel position only: the same pattern every frame, and renders repeat exactly. Formulas
for each, and the tone curves compared: [math.md, "Post"](../math.md#post).

**HDR highlights:** the window draws in 16-bit float. With HDR on, light below half of white is left
as it is, and the brightest part is stretched up to the screen's current headroom (how many times
white it can show), capped at 4×, keeping its hue.

## Files

- Model: `Foldscape/Model/Lens.swift`, `Post.swift` (exposure, tone map, effects),
  `Grade.swift`; blending in `Blend.swift`.
- Renderer: `PresentUniforms+Post.swift`, `CameraUniforms+OrbitCamera.swift` (the lens's values),
  `ViewportRenderer.swift` (post kept out of the restart check; showing the kept picture again).
- Shaders: `Foldscape/Shaders/CameraRay.h` (lens rays), `Present.metal` (the post stack).
- Interface: `Foldscape/UI/Inspector+Lens.swift`, `Inspector+Post.swift`;
  double-click focus in `ViewportView.swift` (the arithmetic in `Model/Lens.swift`); the HDR toggle in `ContentView.swift`.
- Tests: `LensTests` (rays meet on the plane of focus; Aperture 0), `SurfaceProbeTests` (the lens
  leaves a double-click's measure alone), `PostTests` (exposure, tone maps, effects, grade, HDR),
  `SceneFileTests` (files without lens or post), `UndoTests` (one step per drag);
  gallery and reference pictures (tone curves, exposures, a depth-of-field scene).

## Known limits

- With a wide aperture the window's denoiser keeps some grain at first, and the picture is clean
  only after many samples (about 1024; 128 is the final render default, [Rendering](rendering.md)):
  the denoiser's guide images are a single ray per pixel while the picture is the blurred average of many.
- Focus is stored as a multiple of the camera's distance, so a focus set through the Custom Camera
  lands at another world distance in a video, which uses the animated camera.
- Opening a preset or older file sets its own lens (a pinhole for files from before it existed).

Not verified:

- Automated tests don't measure HDR brightness on a physical display; verified visually by hand.

## Decisions

- **The lens is in the scene; the camera's position is not undoable.** The lens stores no position
  (both settings are relative), so undoing a lens change leaves the camera where it is (step 8).
- **The shaded view uses a random lens point from the very first sample,** although the pixel
  position is centre-first. Centre-first was tried: the denoiser's guide images (written by the
  first sample) were then sharp where the color was blurred, and the denoiser sharpened the blur
  away until about 100 samples. With lens-sampled guides the blur holds from the first frame
  (step 8).
- **Double-click focus reuses the main kernel:** a tiny 5 × 5 ray grid of an internal debug view
  (`DebugViewFocusProbe`, not in the View menu) centered on the clicked ray (exact center ray first,
  falling back to the nearest ring hit for lacy fractal gaps). Same marcher, no extra pipelines. The
  distance is converted to "ahead along the view direction", because the plane of focus is
  perpendicular to it (steps 8, 56).
- **Aperture slider 0–2 %:** 2 % already turns most of the default view into soft patches. The box
  takes up to 50 %. Chromatic aberration slider 0–0.5 % (box to 5 %): 1 % already fringes the
  corners by about 15 pixels (steps 8, 9).
- **The lens and post are uniforms, not function constants.** Measured at 2304 × 1800 on the then
  default scene: a pinhole costs the same as before the lens; Aperture 3 % took 50 ms a sample
  against 44, from rays scattered through the blur, not the lens maths. The present pass took
  0.21 ms, 0.24 with every effect and HDR on. Glow: no measurable cost (1600 × 1000, 64 samples,
  best of 5: 8.79 against 8.71 ms a sample) (steps 8, 9, 25b).
- **Post never restarts the picture.** `ViewportRenderer` compares scenes with `post` reset to
  `Post()`; post and the HDR headroom are a separate `Look`, and `presentAgain` runs only the
  present pass on the kept samples and denoised picture (step 9).
- **Pruning `Post.glow`, `Reinhard`, `None (clip)`, and `Post.forOlderFiles` (2026-12-22).**
  Real path-traced surface emission (`gradientEmissions`, `emissionDriver`, `CutFace.emission`)
  superseded synthetic ray-marched edge glow, and `AgX` / `ACES` / `Filmic` cover every look needed.
  Missing `post` fields take today's `Post()` defaults.
- **Default AgX at +1.2 EV.** Chosen from sheets of whole looks, because light, tone map and
  albedo interact. AgX fades bright colors towards white instead of clipping to neon. The exposure
  makes up for realistic albedos (bounced light falls off as albedo^bounces): +2 with step 13a's
  earth colors, +1.2 with the lighter default gradient (steps 13a, 17b).
- **The grade is lift / gamma / gain,** not a point-curve editor (parked in [ideas.md](../ideas.md))
  (step 9).
- **The HDR stretch leaves everything below linear 0.5 untouched,** so midtones and the grade look
  the same with HDR on or off; above it the stretch grows as t⁴ and scales all three channels
  alike. The cap is 4× (`maxHeadroom`): the MacBook Pro screen it was tuned on offers up to 16×, and
  past about 4× highlights glare (step 9).
- **The window is tagged extended linear sRGB.** Screenshots before and after the change from
  untagged 8-bit matched to 0.0003 per channel (step 9).
- **Glow is summed along the ray, not taken from the closest approach.** Both were on an option
  sheet: closest approach coats the whole shape in one flat color (a ray that hits came within 0).
  The price is that Show glow and Size restart the picture (step 25b).
- **Glow size is a share of the shape's size.** In world units, 0.03 glowed on the default scene
  and barely showed on Megastructure, a much bigger shape (step 25b).
- **Gaussian falloff, e^(−(d/size)²), and a 5 % maximum.** With e^(−d/size) the bounding ball's
  edge showed as a hard circle at large sizes; with the Gaussian none shows up to 5 % (step 25b).
- **Glow is added after exposure,** so it keeps its strength when exposure changes. Defaults 2 %
  and 0.15: 1 % barely showed against the light default sky (step 25b).
- **The glow rides in the accumulation's alpha channel,** unused before, so no new texture. The
  same texture is the denoiser's colour input, so its alpha there is the glow sum, not 1; the
  present pass reads only the denoised red, green and blue and takes the glow from the raw sum.
  Don't read the denoiser's alpha (step 25b).
