# Lens and post

## What it does

The **lens** gives depth of field: one distance is sharp, nearer and farther things blur, as with a
real camera's open aperture (circular or polygonal diaphragm blades). **Post** is what happens to the finished light on its way to the
screen: exposure, a tone curve (AgX, ACES, Filmic, or Uchimura), optical bloom, vignette, grain, spectral and depth-coupled colored fringes, lens distortion, a color grade, and a 5-point Luma/RGB tone curve. **HDR highlights** let the brightest parts shine past white on a screen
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

Inspector → Camera tab for the **Lens** section, Post tab for **Post**; **HDR Highlights** in the
toolbar's **Viewport Quality** popover. Every row: [controls.md, Camera tab](../controls.md#camera-tab)
and [Post tab](../controls.md#post-tab).

- **Lens**, on number tiles: **Aperture** (0 = everything sharp; a curved bar, 0–8 %, typed up
  to 50 %) and **Focus** (a multiple of the camera's distance to its target: 1 keeps the target
  sharp; a logarithmic bar, 0.1–10). The **Focus at** line shows what that is in world units for
  the picture's camera (the Custom Camera's while that is on). **Bokeh** picks between
  **Circle** (the default) and **5–9 blades** for polygonal out-of-focus highlights, with
  **Bokeh angle** (`0°–360°`) turning the blades; both stay in place and dim while they do
  nothing (Aperture 0; for the angle, Circle too). **Double-click** the picture to
  focus on the surface there (one undo step; shows a brief HUD notice over open sky). A link
  at the foot of the section opens the Post tab with its **Optics** section open, where the
  lens effects that never restart the picture are (Lens distortion, Vignette, Chromatic
  aberration, Depth aberration).
- **Post**, six sections of number tiles, the color work first, each with its own Reset:
  - **Tone:** **Exposure** in stops (each +1 doubles the light; default +1.2) and **Tone map**
    (AgX, the default; ACES, Filmic, Uchimura), and the **Meter** button: one press sets
    Exposure so the bright end of the picture lands just under white ("The Meter", below).
    Also **View → Meter Exposure** (⌘E), for metering from any tab.
  - **Grade:** pick All, R, G or B, then **Lift**, **Gamma** and **Gain** for that channel.
  - **Tone Curve** (closed at first; its collapsed heading says Active while a curve bends): All / R /
    G / B, a 5-point monotone cubic curve on an interactive graph (drag points vertically,
    double-click to reset the channel), and a tile each for Blacks, Shadows, Midtones,
    Highlights and Whites.
  - **Bloom:** **Bloom** (0–2 curved bar, default 0) for soft optical halos around emissive
    cavities and specular glints, with **Threshold** and **Radius** beside it, dimmed while
    Bloom is 0.
  - **Optics:** **Lens distortion** (`−0.5` pincushion to `+0.5` barrel, with automatic
    edge-fit scaling so corners never clip black), **Vignette**, **Chromatic aberration**
    (radial spectral fringing) and **Depth aberration** (scales spectral fringing by distance
    from the focus plane).
  - **Grain:** film grain, in percent.

  Every effect is off or neutral by default.
- Post changes never restart the picture: the samples already gathered are shown again with the
  new settings, so you can drag Exposure on a finished picture. The lens restarts it, like any scene change.

Lens and post are part of the scene: saved, undone, and blended by timeline keys (numbers
straight, the tone map switching at halfway; between a key without bloom and one with it,
Bloom threshold and Bloom radius stay the second's, and the bokeh blades and their rotation
likewise between a key with aperture 0 and one above it). The mixer leaves them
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
denoised picture while that lasts; [Rendering](rendering.md)), in this order: radial lens distortion
→ multi-tap spectral & depth-coupled chromatic aberration (green anchored at center, red and blue
dispersed across three spectral taps each, scaled by radial distance plus primary-hit defocus
carried in the accumulation texture's alpha channel) → exposure → optional 5-level Karis-weighted
mip-pyramid optical bloom (skipped completely at Bloom 0) → vignette → tone curve (AgX, ACES,
Filmic, or Uchimura) → grade → optional 5-point Fritsch–Carlson monotone cubic tone curve (Luma,
then R/G/B; skipped when identity) → grain → HDR stretch.
Because it never touches the samples, it can run again on the kept picture at any time. Grain is
seeded by pixel position only: the same pattern every frame, and renders repeat exactly. Formulas
for each, and the tone curves compared: [math.md, "Post"](../math.md#post).

**HDR highlights:** the window draws in 16-bit float. With HDR on, light below half of white is left
as it is, and the brightest part is stretched up to the screen's current headroom (how many times
white it can show), capped at 4×, keeping its hue.

## The Meter

With lights whose brightness falls with the square of the distance, moving a light a little
at close-up scale swings the picture by stops. **Meter** (Post → Tone, or **View → Meter
Exposure**, ⌘E) sets Exposure once, from the picture on screen: the brightness that 99 % of
the picture's lit part stays under is put at 90 % of screen white. It is one undo step ("Meter
Exposure"), a brief notice on the picture says the Exposure it set, and nothing goes on
metering afterwards: move the light and press again. Nothing is saved but the Exposure. A
press pauses a playing clip first, as any edit does. In a debug view, on a picture with no
light in it, or when the picture can't be read (no sample drawn within 10 s, say), it changes
nothing, beeps and says why. The Exposure stays within its range (−10 to +10), and a change
of under a hundredth of a stop isn't made. A press while a reading is under way, or whose
picture changed during the reading, is dropped.

How it reads the picture (`ExposureMeter`, `ViewportRenderer.meteredLight()`):

- **Linear light, before the tone curve.** The present pass runs once more on the samples
  already gathered and writes the light as it stands after exposure and the vignette
  (the OpenEXR export's output) into an image half the picture's size, which the CPU reads.
  The picture on screen is clipped at white, so it couldn't tell a glint one stop over from
  one four stops over.
- **The brightest channel of each pixel**, since white is where the first channel clips.
- **A percentile of the lit pixels, not the maximum,** so a few stray sparkles don't darken
  the picture. Pure black (a black sky or backdrop behind the shape) isn't counted, so a
  shape on black is metered the same whatever its share of the picture. A picture with no
  black in it is read whole.
- **The landing level is a screen value,** turned into light through the scene's own tone
  curve: AgX reaches 90 % of white at about 2.7 times the light that ACES needs for it.
  For that the four curves are written again in Swift (`Post.ToneMap.curve`), held to the
  shader's by a test.
- It waits until the window has drawn one sample of the current scene at full size, so a
  press right after a change doesn't meter the picture before it.

## Files

- Model: `Foldscape/Model/Lens.swift`, `Post.swift` (exposure, tone map, bloom, effects),
  `Grade.swift`, `ToneCurveSpline.swift` (5-point Fritsch–Carlson spline); blending in `Blend.swift`;
  `ExposureMeter.swift` and `ToneMapCurve.swift` (the Meter's maths, and the tone curves in Swift).
- Renderer: `PresentUniforms+Post.swift`, `CameraUniforms+OrbitCamera.swift` (the lens's values),
  `Renderer.swift` (5-level bloom mip pyramid), `ViewportRenderer.swift` (post kept out of the restart check; showing the kept picture again).
- Shaders: `Foldscape/Shaders/CameraRay.h` (circular and polygonal lens rays), `Render.metal` (primary hit depth in `accumulation.a`), `Present.metal` (bloom pyramid kernels and the post stack).
- Interface: `Foldscape/UI/Inspector+Lens.swift`, `Inspector+Post.swift`, `ToneCurveGraph.swift`;
  double-click focus in `ViewportView.swift` (the arithmetic in `Model/Lens.swift`); the HDR toggle in `ContentView.swift`;
  the Meter's press in `AppState+Meter.swift`.
- Tests: `LensTests` (rays meet on the plane of focus; Aperture 0; polygonal bokeh blades and rotation), `SurfaceProbeTests` (the lens
  leaves a double-click's measure alone), `PostTests` (exposure, tone maps including Uchimura, bloom, spectral and depth-coupled CA, lens distortion, grade, 5-point tone curve spline, HDR),
  `ExposureMeterTests` (the Meter: its maths, the Swift tone curves against the shader's, its reading of the window's picture, the press and its undo step),
  `SceneFileTests` (files without lens or post), `UndoTests` (one step per drag);
  gallery and reference pictures (tone curves, exposures, a depth-of-field scene).

## Known limits

- With a wide aperture the window's denoiser keeps some grain at first, and the picture is clean
  only after many samples (about 1024; 128 is the final render default, [Rendering](rendering.md)):
  the denoiser's guide images are a single ray per pixel while the picture is the blurred average of many.
- Focus is stored as a multiple of the camera's distance, so a focus set through the Custom Camera
  lands at another world distance in a video, which uses the animated camera.
- Opening a preset or older file sets its own lens (a pinhole for files from before it existed).
- The Meter doesn't count bloom, the grade or the Tone Curve, so with any of them brightening
  the picture its bright end lands above the level metered for.
- The landing level is worked out for white light. A strongly colored bright end lands
  darker: AgX mixes the channels before its curve, so a pure red as bright as the target
  is shown well under it.
- Only pure black is left out. Behind a background that is nearly black but not quite, a
  shape covering less than about a tenth of the picture is metered by a darker part of
  itself the smaller it gets, and under 1 % by the background: it comes out too bright.
- With a light's **Solo** on, the Meter reads the soloed picture, and the Exposure it sets
  is the whole scene's.
- The Meter reads the raw samples, not the denoised picture the window blends in while a
  picture is young. Pressed on a picture of one sample it gave +2.40 EV where the same picture at 32
  samples gave +2.51 (Sierpinski Octahedron): noise counts as brightness.
- How bright a lacy shape's faces read depends on the picture's size: a pixel that holds a
  face and its holes reads darker than the face. The same scene metered +2.51 EV in a
  window 2366 pixels wide and +2.27 in one 1744 wide.

Not verified:

- Automated tests don't measure HDR brightness on a physical display; verified visually by hand.
- A picture whose bloom textures the GPU can't make (out of memory) gets no bloom, with no
  message: that frame in the window, or that saved picture, thumbnail or capture
  (`Renderer.encodePresent`). No test can make that allocation fail, so the path has never run.

## Decisions

- **The Meter's two numbers: the 99th percentile lands at 90 % of screen white** (step 80;
  `ExposureMeter.percentile`, `.landing`; recommended, owner OK'd on the `MeterSheets`
  sheet, 2027-01-01): across eight scenes this pair came closest to
  the Exposure the built-in presets were saved with while pulling a bulb twelve times too
  bright back by 1.4 stops. At 95 % a sky-backed picture's sky goes white; at 80 % every
  scene comes out darker than it was saved.
- **The Meter's percentile is of the lit pixels; pure black is never counted** (recommended,
  owner OK'd on the before and after `MeterSheets`, 2027-01-01). At first the percentile was of every pixel, and of the lit ones
  only when it fell on black. A shape on a black sky was then read at its bright end while
  it covered under 1 % of the picture and at its darkest pixels just over 1 %: on
  `MeterSheets`, the default under the Pure Black mood metered +1.47 EV from 6 times as far
  (0.8 % lit), +4.25 from 5 times (1.2 %), +2.34 from 4 times (1.8 %). Now +1.47, +1.42,
  +1.43, and +1.38 up close. Pictures with no black in them meter as before.
- **The Meter reads pixels, not averaged cells, and not the denoised picture** (step 80).
  Both were built first. Cells a 256th of the picture wide, meant to smooth a young
  picture's noise, mix a lacy shape's white faces with its dark holes: Sierpinski Octahedron
  was metered a stop too bright in the window, its faces flat white. With the denoiser's
  picture in the reading, each press moved Exposure a few hundredths of a stop (3.52, 3.45,
  3.42, 3.38 on the default scene): that picture is made for one Exposure and remembers
  earlier frames. The raw average doubles exactly with each stop, so a second press on the
  same picture changes nothing.
- **The Meter sets a saved setting once; it is not an auto-exposure switch** (step 80, as
  planned): a picture whose Exposure followed its light would no longer repeat exactly, and
  a video's would pump.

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
- **The lens's effects on the finished picture stay on Post, in its Optics section; the Lens
  section links there** (steps 72-1, 72-2). Lens distortion, the two aberrations and Vignette are worked out by the present
  pass from the kept samples, so they never restart the picture, and every Post control keeps
  that promise only while they stay there. The link opens Optics; it doesn't scroll to it. Bokeh and its angle stay in place and dim at
  Aperture 0 instead of appearing with it, the rule the Light and World tabs' tiles follow.
- **Post is six sections on tiles, the color work first: Tone, Grade, Tone Curve, Bloom,
  Optics, Grain** (step 72-2, from the Post walkthrough:
  [inspector review](../research/inspector-review.md); the order and Grain's own section:
  owner, 2026-12-27; the split: recommended, owner OK'd). It was one section of about 20
  rows with one Reset, which put the exposure back along with the grade. Each Reset now
  covers what its section shows, and there is no Reset for all of Post. Grain is alone
  because a later step adds its size beside it; its tile is half the panel wide, as beside
  another. Threshold and Radius stay in place and dim at Bloom 0 (they appeared with it as
  rows). Tone Curve became a section instead of a group inside Post, still closed at first.
  Saved files, the Post track and its settings' names are unchanged, and the control channel
  finds every row under the name it had (`Post/Bloom`, `Tone Curve group`:
  `ControlRegister.olderNames`); `Post/Reset` is gone.
- **Aperture's bar is curved, 0–8 %** (typing takes up to 50 %; step 72-3; it was straight,
  0–2 %, since step 8). On sheets of seven evenly spaced places (the default scene,
  Megastructure, Salt Garden, Shakudo Carapace) the old bar's tiles looked nearly alike and a
  close-up's useful blur, 3–6 %, could only be typed. Compared: 0–4 % squared (the first four
  tiles alike), 0–8 % cubed, the "stop-like" spacing first planned (the first four alike, 0
  to 1 %, then three big jumps), and 0–8 % squared, the most even. 2 % is at the bar's middle.
- **Chromatic aberration's bar is curved, 0–2.5 %** (typing to 5 %; step 72-3; it was
  straight, 0–0.5 %). The reference look's 0.15 % sits a quarter of the way along, and the
  fringe grows evenly from about 0.6 % up (the default scene, Megastructure, Night Lantern
  and Brain Coral, Depth aberration at 0; the kept sheet row has Brain Coral, whose pale
  edge against black shows a fringe most plainly). A 0–5 % cubed bar spent two of seven tiles on a smeared
  picture. Depth aberration's bar is unchanged.
- **Circle against five blades shows no difference in any built-in scene** (one-off sheet
  rows of step 72-3, not kept: Aperture 1–8 %, also with the focus pulled to half its distance, on the default
  scene, Megastructure, Salt Garden, Night Lantern and Bioluminescent Cavern). A guess at
  why: a blade shape needs small, very bright, isolated points out of focus, and these
  scenes have none. Nothing was changed.
- **The Curve Editor's span for Aperture and Chromatic aberration is the bar's** (0–8 %,
  0–2.5 %; step 72-3's review): a flat curve at a value the bar reaches is drawn on that
  span; a typed value past it is drawn on a span of the same height centered on the value.
- **The lens and post are uniforms, not function constants.** Measured at 2304 × 1800 on the then
  default scene: a pinhole costs the same as before the lens; Aperture 3 % took 50 ms a sample
  against 44, from rays scattered through the blur, not the lens maths. The present pass took
  0.21 ms, 0.24 with every effect and HDR on (steps 8, 9, 25b).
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
- **The grade is lift / gamma / gain, paired with a fixed 5-point monotone cubic Tone Curve spline** (steps 9, 66a): fixed horizontal anchors (`0, 0.25, 0.5, 0.75, 1`) keep timeline blending, `EverySettingTests`, `SettingName`, and `--control` deterministic while supporting an interactive curve graph in Post.
- **5-level Karis mip-pyramid Optical Bloom in `Present.metal` (step 66a).** A Karis-weighted half-res prefilter, 13-tap Jimenez downsamples, and 9-tap tent upsamples produce a wide, firefly-free optical halo around emissive cavities and metallic glints with zero extra path-tracing samples and no accumulation restart; skipped completely when `Bloom == 0`.
- **Primary depth in `accumulation.a` for Depth-Coupled CA and Lens Distortion in `Present.metal` (step 66a).** Carrying normalized primary hit depth (`ahead / targetDistance`, capped at `8.0`) in the unused alpha channel of `accumulation` keeps `LensTests.pinholeIgnoresFocus` intact, works across viewport, adaptive final renders, and video with zero extra textures, and lets both Depth aberration and Lens distortion update without restarting accumulation.
- **Multi-tap spectral CA anchored on green (step 66a).** Red and blue each integrate three spectral taps (`0.35 / 0.85 / 1.35 × dispersion`) around an unshifted green center, giving smooth prism dispersion without double-image ghosting while preserving sharp green registration.
- **Polygonal bokeh via direct triangle-sector area mapping in `CameraRay.h` (step 66a).** Uniformly samples a regular 5–9 blade polygon of circumradius 1 with zero rejection sampling; circular bokeh (`0`) keeps the exact concentric disc path.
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
