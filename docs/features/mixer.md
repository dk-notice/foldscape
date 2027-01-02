# Mixer

## What it does

Blends the current scene (**A**) towards another shape and look (**B**) with one slider. In between
you get shapes neither end has. Keep one you like and edit it as an ordinary scene. The camera stays
put, so the view doesn't move while you mix.

| A: the default scene | Mix 50 % towards Brain Coral | Mix 100 %: Brain Coral's shape and look |
|---|---|---|
| ![The default dodecahedron](../images/feature-lights-sun.jpg) | ![An in-between shape, partly dodecahedron, partly brain coral](../images/feature-mixer-coral-50.jpg) | ![Brain Coral's shape and warm reef colors under the default camera](../images/feature-mixer-coral-100.jpg) |

B is the Brain Coral preset. All three are seen from the default scene's camera: B brings its shape,
colors and light, not its camera.

Each of B's parts can take its own share of the mix (step 39). With Shape's weight at 0 %, the mix
brings Brain Coral's colors and light but keeps A's shape:

![The default dodecahedron in Brain Coral's warm reef colors and light](../images/feature-mixer-coral-colors.jpg)

Crossfading between different symmetries pairs fold planes by nearest direction and keeps the
scaling center inside the blended wedge, so intermediate shapes stay solid:

| Default (Icosahedral) | 50 % towards Sierpinski Octahedron | Sierpinski Octahedron |
|---|---|---|
| ![The default dodecahedron](../images/feature-lights-sun.jpg) | ![Solid sculpted polyhedron halfway between dodecahedron and octahedron](../images/feature-mixer-octahedron-50.jpg) | ![Sierpinski Octahedron preset](../images/preset-sierpinski-octahedron.jpg) |

## How to use it

Click **Mix** in the toolbar (or View → Show / Hide Mixer, ⌥⌘M) to toggle the Mixer bar under the picture independently of the Timeline and sidebars. Every control: [controls.md, Mixer and timeline strip](../controls.md#mixer-and-timeline-strip).

- **B** menu: Current Scene (a copy of A as it is now, named "Copy of A"), any built-in or saved
  preset, any pinned snapshot, or Empty.
- **Shuffle B** (⇧⌘B, button beside the B menu): loads a different built-in preset, user preset or
  pinned snapshot into B without repeating the current B. If the Mix bar is at 0 %, it nudges
  Mix to 50 % so a blend appears immediately (otherwise Mix stays where you put it); one Undo
  reverts both B and Mix.
- The **Mix** bar between **A** and **B**, with its number: how far the picture has moved towards
  B. A click jumps to the pointer and a drag follows it; with Option held the drag starts from
  where the value is and is ten times finer; a double-click goes back to A (0 %).
- **Tracks** opens a second line with a weight for each of the four timeline tracks B carries:
  **Shape**, **Surface**, **Lights** and **Sky** (0–100 %, all 100 % to start), each on a number
  tile: drag it sideways (Option for fine), click to type, Option-click for 100 %. A track moves its
  weight's share of the Mix bar: Shape at 0 % keeps A's shape wherever the bar is; Shape at
  50 % with Mix at 80 % takes the shape 40 % of the way. Each weight drag is one undo step.
- While mixing, a note on the picture says `Showing mix · 40 % towards Brain Coral · the inspector shows
  A`; with a track below 100 % it says `Showing mix · 40 % towards Brain Coral · Shape stays A, Sky 50 % ·
  the inspector shows A`. The inspector always edits
  A, so a change there changes A and the mix follows.
- **Keep Mix** (Mixer menu, ⌘K): the picture as it is becomes A, and the slider goes back to 0. B
  stays, for mixing on.
- **Swap A and B** (⇧⌘K): B becomes A, so you can edit it, and the slider becomes 100 % minus what
  it was, so the picture stays the same at any slider position. The old A becomes B, named
  "Previous A". (One exception, at a share of exactly 50 %: a switch with no in-between that differs between
  A and B, such as an endless ground against a disc, takes the other end's value after the swap.)
  With weights, each track's share becomes 100 % minus what it was (the slider takes the largest new
  share, and each weight its share of that), and a track at 0 % isn't swapped: A keeps its part and B its own. With
  every weight at 0 % there is nothing to swap, and Swap is grayed out.
- With a timeline, the mixer works on the key at the cursor: off a key (between keys, before the
  first or after the last) and while playing the picture is the timeline's alone, and the mixer
  (with its Tracks line) is grayed out ([Timeline and video](timeline-and-video.md)). Keep Mix
  stores the mix where an edit at the cursor goes: in the key of each track keyed there, in a new
  key for a track keyed elsewhere, and in the live scene (the whole clip) for a track with no keys.
- **A mix reaches a video only through Keep Mix.** Playback and video renders show the timeline's
  keys without the mixer, and Add Key stores A without the mix, so a mix showing on screen isn't in
  the key it adds. Keep Mix first.

The mixer is saved in the scene file beside the scene, and every change to it (one slider or weight
drag, a B choice, Keep Mix, Swap) is one undo step. Choosing a preset or opening a picture changes A and keeps
B. Save as Preset and Render Final Image take the picture on screen, mix included.

## How it works

**On the CPU.** The renderer never sees the mixer. Each frame the app blends A towards B into one
ordinary scene and hands that over, so the shaders don't know a blend happened
([how-it-works.md, Mixer and timeline](../how-it-works.md#mixer-and-timeline)). At 0 the picture is
exactly A and at 100 % exactly B, with every weight at 100 %; per track, a share of 0 is exactly A's and one of 100 % exactly B's: the blend is skipped at the ends.

**What B carries:** the fractal (shape, base shape, fold planes, transforms), the material, the
lighting (sun, extra lights, sky, fog) and the ground. The camera, the fractal's placement, the
lens and post stay A's. In timeline terms these are four tracks (`Mixer.Channel.tracks`): Shape,
Surface, Lights, and Sky (the sky, halo, bounces, fog and the ground).

**Weights per track** (`Mixer.Weights`, step 39). A track's share is the slider's amount times its
weight. With every weight at 100 % the mix is one blend, exactly as before weights existed.
Otherwise each track is copied from a blend at its own share (tracks at the same share use one
blend), so every blend rule below still applies, track by track.

**Each setting has a blend rule** (code in `Model/Blend.swift`). The timeline blends every setting
between keys; the mixer uses the same rules for what B carries (the camera, placement, lens and
post rules below apply between timeline keys only). A new setting needs one. Every result stays
in the setting's range. The rules:

- **Numbers and colors** (in linear light) blend straight. Whole numbers (iterations, bounces) are
  rounded.
- **Angles** that are orientations (rotations, the sun's azimuth, the camera's yaw) go the short way
  round, so 170° to −170° passes 180°. The rotation step is a rate (degrees per iteration), so it
  blends straight. The 4D Slice angles (**Unfold**, **Slice XW/YW/ZW**) also blend straight so
  keying 0° to 360° on the timeline sweeps one complete seamless loop instead of standing still.
- **Sizes and distances on a log scale**, so ½ to 2 passes 1 halfway: the camera's distance,
  the placement's size, Space Warp's max march distance, the fog's distance, the ground's ripple size, and the surface's bump size and translucency, glass and scatter depths. Other sizes (base shape, light, ground
  radius and edge fade, halo) blend straight.
- **Placement:** position straight, the turn as one rotation the shortest way (quaternions), size on
  a log scale.
- **Fold planes:** the two lists are paired by nearest normal (the one-to-one assignment maximizing
  total normal alignment, instead of raw list index) so planes don't sweep across opposite
  directions during a crossfade. When counts differ, each extra plane in the longer list pairs with
  its nearest plane in the shorter list; normals are averaged and rescaled to length 1, and plane
  offsets blend straight. The output keeps the longer list's order; with as many planes at each
  end it takes A's order up to 50 % and B's from there (exactly at 50 %, the same one of the
  two whichever end is A), and Swap A and B gives the same planes. When both ends place their scaling center
  inside their own folded wedge, the blended center is folded through the blended planes so linear
  interpolation never drags it behind a tilted mirror. Fold passes take the larger. **Mid-fold**
  (`foldsTwice`) is on if either end has it, with the off end's Between **Shift** and
  **Rotation** starting at 0 (angles blend the short way round) and **Split After** keeping the
  value of the end that splits, against an end with Mid-fold off or on Repeat all. Two ends that
  both split blend it as a rounded whole number; Repeat all against Mid-fold off stays Repeat
  all; with Mid-fold off at both ends the stored numbers blend. It is always clamped to
  `0…(blended plane count − 1)`. **Menger fold** is on if either end has
  it, keeping the active
  end's **Split** when only one end uses Menger fold (in main or active detail
  iterations), or blending straight when both use it or neither does, matching Box fold.
- **Detail Iterations:** when both ends are on (or both off, preserving stored settings for Keep Mix),
  every field blends directly (scale and center straight, **After** rounded, the detail **Mirrors** and
  the detail switches at 50 %). When one end is off and the other is on, the schedule stays enabled
  strictly between the ends and eases detail scale and detail center from the off end's main scale
  and center so `.same`-fold hybrids enter continuously and Swap A and B stays symmetric.
  The Menger Split, the box fold's Limit and the sphere fold's radii check whether each end uses that fold in either
  main or active detail iterations (so a detail-only sphere fold fades in smoothly from radii 0 when
  the other end uses no sphere fold at all). While the detail Mirrors are **Use Main** and both ends'
  detail centers start inside their own wedges, the detail center is folded back inside the blended
  wedge, as the main center is.
- **Space Warp:** **Twist** and **Bend** blend straight from `0` (if only one end twists or bends,
  **Warp Axis** stays on the active end's axis; otherwise switches at 50 %). **Sphere Inversion**
  switches at 50 % when only one end has it on (keeping the active end's center and radius) and
  blends center and radius straight when both ends share the same on/off state. **Mirror Repeat**'s
  axes switch at 50 % when both ends repeat (or neither does), while spacing blends straight;
  when only one end repeats, repetition switches on or off at 50 % while keeping the active
  end's axes and spacing (when both are off, stored values still blend for Keep Mix).
  **Max Distance** blends on a log scale.
- **Box and sphere folds:** Box fold is on if either end has it, at the limit of the end that has it
  (both on or both off: the limits blend), so it jumps on as soon as the mix leaves the end without it.
  Sphere fold is on if either end has it, the other end's radii starting at 0, which turns nothing inside
  out: the fold grows in smoothly. Main and detail iterations share one pair of radii, so with the
  sphere fold in the main iterations at one end and only in the detail ones at the other, the radii
  blend between the two ends' values and each stage's fold comes on at full size as soon as the mix
  leaves the end without it.
- **Base shapes:** the same kind blend setting by setting;
  otherwise the shape morphs from A's towards B's (below). An end that is already a morph merges
  with matching shapes; with more than two shapes that don't blend with each other, the two heaviest
  are kept.
- **Cutout:** both ends on the same kind (including both off) blend all fields smoothly (azimuth the
  short way round). **Off ↔ Sphere** stays Sphere and grows the radius smoothly from 0 to the active
  end's radius. **Off ↔ Slice** stays Slice and sweeps the offset smoothly in from just outside the
  two ends' bounding ball (from twice the Max Distance when either end, or the blend itself, is
  tiled or unbounded) to the active end's offset. **Slice ↔ Sphere** retracts the first cutout
  smoothly to the intact shape at 50 %, then opens the second from 50 % to 100 %. Every case is
  symmetric under Swap A and B.
- **4D Slice:** both ends on blend every field straight (so 0° → 360° loops seamlessly); both ends
  off keep 4D off while blending stored values so Keep Mix preserves them. **3D ↔ 4D** (one end off,
  one on) stays enabled strictly between the ends and blends the active end's parameters from 0 at
  the 3D end. Every case is exact at the ends and symmetric under Swap A and B (smooth at the 3D end
  for sharp-fold presets without Split planes whose `foldPasses` cover the symmetry and whose
  `centre` lies inside the wedge; steps at the 3D boundary otherwise — see Known limits below).
- **Coloring:** Gradient stops (colors, emissions, positions, and midpoints) pair in sorted order
  and blend straight so bands glide smoothly across the fractal; with different stop counts, the
  shorter ramp is padded with copies of its own stops until both counts match (the same ramp
  exactly, so the blend starts without a jump, and Swap A ↔ B stays symmetric), and the **Gradient curve** switches at
  50 %. Different **Gradient sources** crossfade smoothly by blending their source weights and
  keeping the two heaviest in canonical order (so Swap A and B keeps the exact mix and morphs
  never pop at 50 %; a part-way Keep Mix shows "Mixed"). Offset blends straight (it is not
  wrapped: 0 to 1 runs the colors one whole loop).
- **Material Mask:** a mask on at one end only keeps that end's Source and band. Its accent
  starts from the other end's base Roughness, Metal, Coat and Micro-bump, with no Tint, so the
  band grows out of the surface around it. With a mask at both ends, the band and the accent
  blend straight and the Source switches at 50 %; a Tint at one end only keeps that end's color.
- **Material drivers:** a driver on at one end only keeps that end's source and Min–Max window. Its
  Low and High start from the other end's single value (no glow, for Emission). A driven glow keeps the driven end's Glow color. When both ends drive a
  channel from different sources, the source switches at 50 % while Min, Max, Low and High blend.
  Choosing a driver's source in the inspector, or applying a material preset, ends a fade that a
  kept mix left part-way.
- **Lights:** the sky straight; extra lights pair up by place in the list. A local light that travels with the camera at both ends blends its camera-relative numbers; travelling at one end only, the other end is read as a travelling light for the view, the two blend, and Placement flips at halfway with the bulb where it is; a local light's aim blends as its place does, so its beam never jumps ([lights.md](lights.md), Decisions). A light switched off at one end only (the sun too) stays where the lit end has it and fades by its brightness; the sky and the Emissive multiplier, switched off at one end only, fade the same way. A light on one end only
  fades in (or out); a headlight and a local light in one place blend as one lamp, the headlight read as the travelling local light it is ([lights.md](lights.md), Decisions); any other two kinds in one place dim to nothing at halfway and swap there.
  When one end of a light follows the camera and the other doesn't, it blends in the world and the
  switch flips at halfway.
- **Fog, ground and glow** on one end only fade in with the blend instead of popping (the fog
  thins, the ground dissolves, the glow's strength fades). Hidden at both ends, each stays hidden
  and its stored values blend as if shown, so Swap A and B keeps them. One of those values does
  show: a fog that hugs the ground follows the ground's height even while the ground is hidden,
  so it glides between the two heights with the mix.
- **A fog that scales with the camera against one that doesn't:** Distance and Hug ground
  are blended in camera distances, each end written for its own camera, and the switch flips
  at the halfway point with the two numbers rewritten for the camera of that moment, so the
  thickness never jumps (as a light whose Placement is Travels at one end only). On the
  Timeline the cameras are the Camera track's at the two Sky keys' times and now: a Sky key
  holds no camera.
- **The fog's Start and Tint amount** blend straight where fog shows at both ends (or at
  neither); the tint's color and brightness are the end's that uses them (both, where both
  ends have a tint). Fog at one end only keeps that end's Start and tint whole while it thins in.
- **The sky's Below color** fades in by its amount; its color is the end's that uses it. **A
  radial backdrop** grows out of one that is a fade (or out of the sky, where one end has no
  separate backdrop) at its own Pool size.
- **Ripples** on one end only grow in that end's size and pattern (a flat end's own are not used).
- **Settings of an effect that is off at one end** stay the other end's, while what switches
  the effect fades it: the sun's halo strength and size where the sun is switched off (the
  sun's brightness fades the halo with it), the Upward Tint's color and **Slope angle** where
  **Slope amount** is 0, **Bloom threshold** and **Bloom radius** where **Bloom** is 0, and the
  bokeh blades and their rotation where the aperture is 0. Bloom and bokeh blend on the
  Timeline only: the mixer doesn't blend lens or post. On at both ends, or off at both, they
  blend as they are. With per-track weights that put Lights and Sky at different shares, the
  sun shown isn't the one the Sky track's blend fades, so the halo blends straight to B's.
- **Switches with no in-between** (tone map, endless ↔ disc, the ripples' pattern, follows camera) change at halfway, as
  do two exactly opposite plane normals (they have no average).
- **Timeline only:** easing reshapes `t` and nothing else; with more than two keys, a smooth camera
  path is a monotone cubic through all of them instead of a straight blend (a light that follows the
  camera on one key and not the next is placed again after the path's turn).

**Two different base shapes morph** (a box towards a ring, or towards a sphere): the shader
works out both shapes' distances and blends them, `d = (1 − t)·d₁ + t·d₂`, so one shape melts into the
other. Keep Mix part-way leaves a morph in the scene; the Base Shape section then shows a **Morph %**
tile ("towards Ring"); scrubbing it to 0 or 100, or choosing another shape, ends the morph. A morph uses the slower extended shader
([how-it-works.md, Function constants](../how-it-works.md#function-constants)). The maths:
[math.md, "Base shapes"](../math.md#base-shapes).

## Files

- Model: `Foldscape/Model/Mixer.swift` (what B holds: `Mixer.Channel`; `applied(to:)`,
  `swapped(with:)`), `MixerWeights.swift` (`Mixer.Weights`), `Blend.swift` (every rule),
  `ShapeMorph.swift`.
- Shaders: `Foldscape/Shaders/DistanceEstimate.h` (the morph, in `iterate()`).
- Interface: `Foldscape/UI/MixerStrip.swift`, `MixerWeightsRow.swift` (the Tracks line),
  `MixLabel.swift` (the note on the picture),
  `AppState.swift` (`shownScene`, `keepMix`, `swapMixerEnds`).
- Tests: `MixerTests` (the blend rules, saving, morphs on the GPU), `MixerWeightTests` (the four
  tracks), `EverySettingTests` (no setting skipped by a blend or a Swap), `UndoTests`,
  `UnsavedChangesTests`, `BoundingBallTests` (a morph stays inside the ball), `GalleryTests` (Mix
  halfway), `MorphSheets` (opt-in).

## Known limits

- **Extreme scale or offset mismatches can still thin out a blend.** Nearest-normal plane matching
  and wedge-safe center folding keep built-in symmetries and presets solid across crossfades, but
  hand-edited scenes with very high scale or large positive plane offsets can still leave a sparse
  mid-blend.
- B is always seen from A's camera: a much bigger B (such as Fossil Reliquary from a close macro
  view) puts the camera inside it. Choose the bigger scene as A.
- A blend that turns on megastructure options uses the slower extended shader, and the first such
  blend in a run builds its pipeline (a short pause).
- Swap always names the new B "Previous A".
- Off ↔ Slice on a tiled or unbounded shape: a camera more than one Max Distance from the shape's
  middle could still see far copies cut.
- Iterations step one level at a time, so a slow mix between different iteration counts shows
  detail popping in.
- Only two ends: no third scene.
- Weights go by track, so the sun and the extra lights move together (both Lights), and so do the
  sky and the ground (both Sky).
- Mixing a 3D scene (`slice4D` off) with a 4D scene steps at the 3D end when the scene has
  under-passed `foldPasses`, a `centre` outside the folded wedge, `foldSmoothness > 0` or
  Mid-fold → Split planes ([Shape](shape.md#known-limits)).

- Dragging on screen: an agent tried the Mix bar's click, drag and double-click reset
  (`agent via computer use`, 2026-12-28); Option's fine drag and the weight tiles' drag,
  Option-click and typing were checked by hand (`owner`, 2026-12-30). The bar and the tiles were
  seen in window pictures at 1440 and 900 points wide, with values set through the control
  channel.

Not verified:

- How long a mix with four different shares takes per frame (up to four blends on the CPU instead
  of one) was not timed; orbiting with uneven weights felt no different on screen.

## Decisions

- **A fold's switch comes on as the mix leaves the end without it; plane order flips at 50 %**
  (step 69b-2; recommended, owner OK'd from render sheets of each rule beside a flip at 50 %,
  2026-12-25). Box fold, Menger fold and a one-sided Detail Iterations have no setting that
  does nothing, so the shape jumps once under either rule. On as soon as the mix leaves the
  other end puts the jump at that end, where a clip reads it as a cut at the key, and leaves
  the whole blend for the morph; a flip at 50 % left the first half still, or changing only
  A's own settings, and put the jump in the middle. Mid-fold off against Split planes is smooth
  already at one pass (a split with no shift or rotation then folds exactly as no split does;
  with more passes each group is repeated on its own, so the two can differ) and a flip at
  50 % would add a jump. Split planes against Repeat all stepped through one shape per plane; the end that
  splits now keeps its number. Plane order is another case: neither end is "off", and one
  end's order for the whole blend made only the other end jump, so the nearer end's order is
  used. On the sheets the order hardly showed between built-in symmetries, whose passes sort
  every point whatever the order.
- **Nearest-normal plane matching and wedge-safe scaling center** (step 49). Padding a shorter plane
  list with its last plane paired Icosahedral's third mirror (−0.81, −0.50, 0.31) against
  Octahedral's diagonal planes, creating nearly opposite mirrors whose wedge shrank to the origin.
  Exact maximum-dot injective matching (at most 7 planes, so branch-and-bound finishes in
  microseconds) plus matching extra planes to their nearest partner in the shorter list cured
  Cathedral and Carved Cube. Sierpinski Octahedron still shrank to specks at 50 % because linear
  interpolation dragged `centre` behind a tilted diagonal mirror; folding `mix.centre` through
  `mix.planes` whenever both ends' centers sit inside their own wedges keeps it solid, continuous at
  both ends, and Swap-symmetric (verified on `MorphSheets` and `MixerTests`).
- **Every blend changes a copy of A (`var mix = a`) instead of building a new value.** (One
  exception: `Fractal.blendShapes` makes a `ShapeMorph` where neither end has one to copy.) Every setting has
  a default, so a value built with the memberwise initializer silently resets any setting left
  out of the call; a copy keeps A's instead, and `EverySettingTests` then fails because that
  setting doesn't move. Found by an outside code review after 25 step reviews had passed it. The
  results are bit for bit what the old code gave (a text dump of blends between four scenes at
  five amounts, compared before and after; step 27d).
- **A weight per track, times the main amount, rather than four separate amounts** (step 39). The
  main slider still sweeps the whole mix, and 0 % holds a track at A wherever the slider is. The
  tracks are the timeline's (Shape, Surface, Lights, Sky), so the mixer and the lanes split a scene
  the same way. Owner chose bars over on/off switches (2026-12-05): 0 % covers off, and part-way
  shares are possible.
- **The amount is on the inspector's bar, the weights on number tiles** (step 73-2;
  recommended, owner OK'd, 2026-12-28). The amount was a system slider, which has no fine
  control; it is a `SliderBar` and not a tile because a crossfader is a place between two ends,
  so a click should jump there. The weights were four full-width bars, in two rows in a narrow
  window; as tiles (no wider than 130 points each, and shrinking) they take one row at any window
  width (seen at 900 points). The bar carries the name "Mix", so the strip's heading went.
- **Swap works track by track** (step 39). Each track's share becomes 1 − its share; the new
  amount is the largest share and each weight its share of that, so the picture stays the same
  (with every weight at 1 this is 1 − amount and weights of exactly 1, as before). A track at
  weight 0 isn't swapped, and B keeps its own part for it: building the new B from the whole scene
  lost B's part there (found in step 39's review).
- **Weights are saved in `mixer.weights` only when one isn't 1**, so files from before step 39,
  and files that never touch the weights, are written as before.
- **The mixer rests between keys for every track** (owner decided 2026-12-05, step 40). With
  tracks it could keep working on tracks that have no keys, but then it would be on in some places
  for some tracks, and a paused picture would show a mix that playback doesn't.
- **What B carries is listed in one type, `Mixer.Channel`** (its fields, two initializers,
  `written(into:)`, `blended(into:_:)` and `clamped()`). `written(into:)` is both the picture at
  100 % and what Swap makes the scene; before, `Mixer.applied(to:)` and `AppState.swapMixerEnds`
  each copied the four parts themselves. Whether B carries a new part is a choice, so the test
  can't make it: it fails until the part is in `Channel` or on its `partsThatStayWithA` list
  (step 27d).

- **Blended on the CPU, and skipped at 0, with every track's share at 0, or with no B.** The renderer, shaders and pipelines need to
  know nothing about the mixer, and a scene that isn't mixing is handed over untouched, so adding or
  changing a blend rule can't move the reference pictures (step 12a).
- **In the file: `mixer` beside `scene`, written only when in use.** Files and presets from before
  the mixer read as before, with no version bump. A B that lacks material or lighting falls back to
  current defaults (`init()`), like a scene does, and a damaged mixer is left out rather than losing
  the scene, with an alert, and Save then asks where ([Files and presets](files-and-presets.md)).
- **Shapes morph by blending their distances straight, with no easing curve.** Judged by eye from
  renders at 0, 25, 50, 75 and 100 % of box → ring, box → slab and Megastructure's slab → ring: the
  change looked even enough (step 12b).
- **A kept morph is saved (`fractal.shapeMorph`: `shape`, `amount`), only when there is one.** Keep
  Mix and Save as Preset take the picture on screen; unsaved, a kept morph would snap to one end on
  reopening. Older files and the built-in presets have no such key and read as before. On loading,
  an amount of 0 or less drops the morph, 1 or more makes the second shape the shape, and a damaged
  morph is dropped (step 12b).
- **No function constant for the morph.** The morph check costs megastructure-style scenes about 4 %
  (7.3–7.4 → 7.6–7.9 ms per sample; the default scene, with the extended shader off, was unchanged
  at 15.4; measured at step 12b, 1600 × 1000, 64 samples, best of 5, three alternating rounds). A
  constant of its own would double the possible pipelines (then 504 → 1008) to win that back
  (step 12b).
- **Only two shape slots, so a third shape pushes out the lightest.** A kept morph is two weighted
  shapes; mixing it towards a third kind keeps the two heaviest. So a kept morph carries on
  unchanged as Mix leaves 0, and the jump comes where B's shape outweighs one of A's: 70/30
  slab/ring towards a box swaps the ring for the box at about 23 % (step 12b).
- **The morph's bounding ball is the larger of the two shapes' reaches, and its test uses tight
  shapes on purpose.** A first version of `morphStaysInsideTheBoundingBall` with random shifts
  passed even with the second shape's reach removed: the shifts made the ball too big for the reach
  to matter. It now uses no shifts, a small centre, one small and one big shape (step 12b).
- **Shuffle B nudges Mix from 0 % to 50 %** (owner, 2026-12-16, step 51a). Clicking Shuffle B while
  Mix sits at 0 % would otherwise show no visual change until the slider is dragged; moving it to
  50 % gives an immediate blend while preserving any non-zero position already set, and Undo reverts
  both B and Mix as one step.
- **The strip takes its own space under the picture; the note sits on the picture.** The strip never
  covers the render, and the "Showing mix" note shows even with the strip hidden: the inspector
  shows A's settings whenever the picture is a mix (step 12c).
