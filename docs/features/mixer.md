# Mixer

## What it does

Blends the current scene (**A**) towards another shape and look (**B**) with one slider. In between
you get shapes neither end has. Keep one you like and edit it as an ordinary scene. The camera stays
put, so the view doesn't move while you mix.

| A: the default scene | Mix 50 % towards Coral | Mix 100 %: Coral's shape and look |
|---|---|---|
| ![The default dodecahedron](../images/feature-lights-sun.jpg) | ![An in-between shape, partly dodecahedron, partly coral](../images/feature-mixer-coral-50.jpg) | ![Coral's shape and pink colors under the default camera](../images/feature-mixer-coral-100.jpg) |

B is the Coral preset. All three are seen from the default scene's camera: B brings its shape,
colors and light, not its camera.

## How to use it

View → Show Mixer and Timeline (⌥⌘M) shows the strip under the picture; the mixer is its first
line. Every control: [controls.md, Mixer and timeline strip](../controls.md#mixer-and-timeline-strip).

- **B** menu: Current Scene (a copy of A as it is now, named "Copy of A"), any built-in or saved
  preset, or Empty.
- **A ━●━ B** slider and the % box: how far the picture has moved towards B.
- While mixing, a note on the picture says `Showing mix · 40 % towards Coral · the inspector shows
  A`. The inspector always edits A, so a change there changes A and the mix follows.
- **Keep Mix** (Mixer menu, ⌘K): the picture as it is becomes A, and the slider goes back to 0. B
  stays, for mixing on.
- **Swap A and B** (⇧⌘K): B becomes A, so you can edit it, and the slider becomes 100 % minus what
  it was, so the picture stays the same at any slider position. The old A becomes B, named
  "Previous A". (One exception, at exactly 50 %: a switch with no in-between that differs between
  A and B, such as an endless ground against a disc, takes the other end's value after the swap.)
- With a timeline, the mixer works on the key at the cursor: between keys and while playing the
  picture is the timeline's alone, and the mixer line is greyed out ([Timeline and
  video](timeline-and-video.md)). Keep Mix on a key stores the mix in that key.
- **A mix reaches a video only through Keep Mix.** Playback and video renders show the timeline's
  keys without the mixer, and Add Key stores A without the mix, so a mix showing on screen isn't in
  the key it adds. Keep Mix first.

The mixer is saved in the scene file beside the scene, and every change to it (one slider drag, a B
choice, Keep Mix, Swap) is one undo step. Choosing a preset or opening a picture changes A and keeps
B. Save as Preset and Render Final Image take the picture on screen, mix included.

## How it works

**On the CPU.** The renderer never sees the mixer. Each frame the app blends A towards B into one
ordinary scene and hands that over, so the shaders don't know a blend happened
([how-it-works.md, Mixer and timeline](../how-it-works.md#mixer-and-timeline)). At 0 the picture is
exactly A and at 100 % exactly B: the blend is skipped at the ends.

**What B carries:** the fractal (shape, base shape, fold planes, transforms), the material, the
lighting (sun, extra lights, sky, fog) and the ground. The camera, the fractal's placement, the
lens and post stay A's.

**Each setting has a blend rule** (code in `Model/Blend.swift`). The timeline blends every setting
between keys; the mixer uses the same rules for what B carries (the camera, placement, lens and
post rules below apply between timeline keys only). A new setting needs one. Every result stays
in the setting's range. The rules:

- **Numbers and colors** (in linear light) blend straight. Whole numbers (iterations, bounces) are
  rounded.
- **Angles** that are orientations (rotations, the sun's azimuth, the camera's yaw) go the short way
  round, so 170° to −170° passes 180°. The rotation step is a rate (degrees per iteration), so it
  blends straight.
- **Five sizes and distances on a log scale**, so ½ to 2 passes 1 halfway: the camera's distance,
  the placement's size, the fog's distance, the glow's size, the ground's ripple size. Other sizes (base shape, light, ground
  radius, halo) blend straight.
- **Placement:** position straight, the turn as one rotation the shortest way (quaternions), size on
  a log scale.
- **Fold planes:** the normals are averaged and rescaled to length 1. The shorter list repeats its
  last plane, which changes nothing at that end (folding twice through one plane mirrors nothing),
  then the normals blend. Fold passes take the larger. Fold twice is on if either end has it, the
  other end's shift starting at 0 (no change for the symmetric presets, a small jump for hand-made
  planes).
- **Base shapes:** the same kind and cut axis (or a cut on one end only) blend setting by setting;
  otherwise the shape morphs from A's towards B's (below). An end that is already a morph merges
  with matching shapes; with more than two shapes that don't blend with each other, the two heaviest
  are kept.
- **Coloring:** Planes ↔ Gradient crossfades (the shader mixes the two finished colors, so a
  part-way Keep Mix shows "Mixed"). Gradient colors blend one by one; with different counts the
  shorter ramp is resampled at the longer one's steps, so no color pops in. Offset blends straight,
  not the short way round: 0 to 1 runs the colors one whole loop.
- **Roughness and Metal per color** (step 33b) is on part-way if either end has it; an end
  without it counts each of its colors as its surface's Roughness and Metal, so it keeps its
  look. Each color's two numbers blend straight; the gradient's are resampled like its colors.
- **Lights:** the sky straight; extra lights pair up by place in the list. A light on one end only
  fades in (or out); two different kinds in one place dim to nothing at halfway and swap there.
  When one end of a light follows the camera and the other doesn't, it blends in the world and the
  switch flips at halfway.
- **Fog, ground and glow** on one end only fade in with the blend instead of popping (the fog
  thins, the ground dissolves, the glow's strength fades).
- **Ripples** on one end only grow in that end's size and pattern (a flat end's own are not used).
- **Switches with no in-between** (tone map, endless ↔ disc, the ripples' pattern, follows camera) change at halfway, as
  do two exactly opposite plane normals (they have no average).
- **Timeline only:** easing reshapes `t` and nothing else; with more than two keys, a smooth camera
  path is a monotone cubic through all of them instead of a straight blend (a light that follows the
  camera on one key and not the next is placed again after the path's turn).

**Two different base shapes morph** (a box towards a ring, or cuts along different axes): the shader
works out both shapes' distances and blends them, `d = (1 − t)·d₁ + t·d₂`, so one shape melts into the
other. Keep Mix part-way leaves a morph in the scene; the Base Shape section then shows "Morphing
30 % towards Ring", and choosing another shape ends it. A morph uses the slower extended shader
([how-it-works.md, Function constants](../how-it-works.md#function-constants)). The maths:
[math.md, "Base shapes"](../math.md#base-shapes).

## Files

- Model: `Foldscape/Model/Mixer.swift` (what B holds: `Mixer.Channel`; `applied(to:)`), `Blend.swift` (every rule),
  `ShapeMorph.swift`.
- Shaders: `Foldscape/Shaders/DistanceEstimate.h` (the morph, in `iterate()`).
- Interface: `Foldscape/UI/MixerStrip.swift`, `MixLabel.swift` (the note on the picture),
  `AppState.swift` (`shownScene`, `keepMix`, `swapMixerEnds`).

## How it was checked

- `MixerTests`: Empty or Mix 0 leaves the scene alone; at 100 % the shape and look are B's; angles
  the short way; plane normals stay unit length; fewer planes repeat their last; the switches follow
  the rules; different kinds morph, a cut on one end grows, different cut axes morph, a kept morph
  blends on smoothly, three kinds keep the two heaviest; Swap at 50 % keeps the picture; blends stay
  in range; the mixer is saved, an empty one isn't written, a bad one is clamped and a damaged one
  keeps the scene. Three of them render on the GPU: repeating the last plane, and folding twice with
  no shift, draw the same picture as before; swapping at 50 % keeps the picture.
- `UndoTests`: one Mix drag is one undo step; Keep Mix and Swap keep the picture; a preset keeps B,
  a file replaces it. `UnsavedChangesTests`: a mixer change counts as unsaved.
- `EverySettingTests`: between two scenes that differ in every setting but six (switches and kinds
  that must match for their neighbours to blend), no setting is still at A's value both a quarter
  and three quarters of the way through a timeline blend, nor through the mixer if B carries its
  part (except fold passes and the gradient's count, which take the larger end); the mixer
  changes nothing else; at 100 % the carried parts are exactly B's;
  Swap exchanges exactly those parts, and at 25, 40 and 75 % the mixed scene is the same after
  it (`swappingTheEndsKeepsTheMixedScene`); every scene part is either carried by B or on the test's
  list of parts that stay A's. The settings are read from the scene's saved JSON, so a new one is
  checked without being added to a list. Checked by breaking it: a dummy part and a dummy
  material setting with no blend line failed the blend tests by name (one-off, step 27d).
- `BoundingBallTests.morphStaysInsideTheBoundingBall`: every pair of shape kinds at 25, 50 and 75 %
  stays inside the bounding ball (checked by breaking it: dropping the second shape's reach fails).
- `GalleryTests`: "Mix halfway" (Megastructure halfway to Fractal Dodecahedron, a morph) matches its
  stored picture.
- On screen (step 12b): Swap A and B at exactly 50 % leaves the picture unchanged. Step 12c: the
  strip, the note on the picture (from a scene file with a 40 % mix), and Keep Mix from the menu.
  Step 27d: Swap at 40 % from the menu (the picture settles to the same one, B becomes
  "Previous A" at 60 %), and undoing it.

## Not checked

- The B menu is a pop-up, which background computer use can't open: no recorded on-screen check of
  choosing B.
- No test renders a mix between two of the named symmetries, which can show nothing (below);
  the gallery's "Mix halfway" blends Megastructure's three axis planes with icosahedral ones,
  and does show a shape.

## Known limits

- **A mix between unrelated fold-plane sets can show nothing.** Averaging the normals plane by plane
  doesn't give a symmetry, and part-way the shape can disappear. Rendering the default scene towards
  Sierpinski Octahedron showed nothing from about 25 % to 75 % (also from far away, so the camera
  wasn't inside it); towards Cathedral and Carved Cube, nothing at 50 %. Towards Coral and Sierpinski
  Icosahedron the halfway shape shows.
- B is always seen from A's camera: a much bigger B (Megastructure from the default view) puts the
  camera inside it. Choose the bigger scene as A.
- A blend that turns on megastructure options uses the slower extended shader, and the first such
  blend in a run builds its pipeline (a short pause).
- Swap always names the new B "Previous A".
- Iterations step one level at a time, so a slow mix between different iteration counts shows
  detail popping in.
- Only two ends: no third scene or per-part weights.

## Decisions

- **Every blend changes a copy of A (`var mix = a`) instead of building a new value.** (One
  exception: `Fractal.blendShapes` makes a `ShapeMorph` where neither end has one to copy.) Every setting has
  a default, so a value built with the memberwise initializer silently resets any setting left
  out of the call; a copy keeps A's instead, and `EverySettingTests` then fails because that
  setting doesn't move. Found by an outside code review after 25 step reviews had passed it. The
  results are bit for bit what the old code gave (a text dump of blends between four scenes at
  five amounts, compared before and after; step 27d).
- **What B carries is listed in one type, `Mixer.Channel`** (its fields, two initializers,
  `written(into:)`, `blended(into:_:)` and `clamped()`). `written(into:)` is both the picture at
  100 % and what Swap makes the scene; before, `Mixer.applied(to:)` and `AppState.swapMixerEnds`
  each copied the four parts themselves. Whether B carries a new part is a choice, so the test
  can't make it: it fails until the part is in `Channel` or on its `partsThatStayWithA` list
  (step 27d).

- **Blended on the CPU, and skipped at 0 or with no B.** The renderer, shaders and pipelines need to
  know nothing about the mixer, and a scene that isn't mixing is handed over untouched, so adding or
  changing a blend rule can't move the reference pictures (step 12a).
- **In the file: `mixer` beside `scene`, written only when in use.** Files and presets from before
  the mixer read as before, with no version bump. A B that lacks material or lighting takes the
  older look (`forOlderFiles`), like a scene does, and a damaged mixer is dropped rather than losing
  the scene ([Files and presets](files-and-presets.md); steps 12a, 13a).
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
  constant of its own would double the possible pipelines (504 → 1008) to win that back
  (step 12b).
- **Only two shape slots, so a third shape pushes out the lightest.** A kept morph is two weighted
  shapes; mixing it towards a third kind keeps the two heaviest. So a kept morph carries on
  unchanged as Mix leaves 0, and the jump comes where B's shape outweighs one of A's: 70/30
  slab/ring towards a box swaps the ring for the box at about 23 % (step 12b).
- **The morph's bounding ball is the larger of the two shapes' reaches, and its test uses tight
  shapes on purpose.** A first version of `morphStaysInsideTheBoundingBall` with random shifts
  passed even with the second shape's reach removed: the shifts made the ball too big for the reach
  to matter. It now uses no shifts, a small centre, one small and one big shape (step 12b).
- **The strip takes its own space under the picture; the note sits on the picture.** The strip never
  covers the render, and the "Showing mix" note shows even with the strip hidden: the inspector
  shows A's settings whenever the picture is a mix (step 12c).
