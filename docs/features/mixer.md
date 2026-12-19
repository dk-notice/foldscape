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
  pinned snapshot into B without repeating the current B. If the Mix slider is at 0 %, it nudges
  Mix to 50 % so a blend appears immediately (otherwise Mix stays where you put it); one Undo
  reverts both B and Mix.
- **A ━●━ B** slider and the % box: how far the picture has moved towards B.
- **Tracks** opens a second line with a weight for each of the four timeline tracks B carries:
  **Shape**, **Surface**, **Lights** and **Sky** (0–100 %, all 100 % to start). A track moves its
  weight's share of the main slider: Shape at 0 % keeps A's shape wherever the slider is; Shape at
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
- **Five sizes and distances on a log scale**, so ½ to 2 passes 1 halfway: the camera's distance,
  the placement's size, the fog's distance, the glow's size, the ground's ripple size. Other sizes (base shape, light, ground
  radius, halo) blend straight.
- **Placement:** position straight, the turn as one rotation the shortest way (quaternions), size on
  a log scale.
- **Fold planes:** the two lists are paired by nearest normal (the one-to-one assignment maximizing
  total normal alignment, instead of raw list index) so planes don't sweep across opposite
  directions during a crossfade. When counts differ, each extra plane in the longer list pairs with
  its nearest plane in the shorter list; normals are averaged and rescaled to length 1, and plane
  offsets blend straight. The output keeps the longer list's order (or a canonical choice on equal
  length) so Swap A and B gives the exact same planes. When both ends place their scaling center
  inside their own folded wedge, the blended center is folded through the blended planes so linear
  interpolation never drags it behind a tilted mirror. Fold passes take the larger. Fold twice is on
  if either end has it, the other end's shift starting at 0 (no change for the symmetric presets, a
  small jump for hand-made planes).
- **Box and sphere folds:** Box fold is on if either end has it, at the limit of the end that has it
  (both on or both off: the limits blend), so it jumps on as soon as the mix leaves the end without it.
  Sphere fold is on if either end has it, the other end's radii starting at 0, which turns nothing inside
  out: the fold grows in smoothly.
- **Base shapes:** the same kind and cut axis (or a cut on one end only) blend setting by setting;
  otherwise the shape morphs from A's towards B's (below). An end that is already a morph merges
  with matching shapes; with more than two shapes that don't blend with each other, the two heaviest
  are kept.
- **Cutout:** both ends on the same kind (including both off) blend all fields smoothly (azimuth the
  short way round). **Off ↔ Sphere** stays Sphere and grows the radius smoothly from 0 to the active
  end's radius. **Off ↔ Slice** stays Slice and sweeps the offset smoothly in from just outside the
  two ends' bounding ball to the active end's offset. **Slice ↔ Sphere** retracts the first cutout
  smoothly to the intact shape at 50 %, then opens the second from 50 % to 100 %. Every case is
  symmetric under Swap A and B.
- **4D Slice:** both ends on blend every field straight (so 0° → 360° loops seamlessly); both ends
  off keep 4D off while blending stored values so Keep Mix preserves them. **3D ↔ 4D** (one end off,
  one on) stays enabled strictly between the ends and blends the active end's parameters smoothly
  from 0 at the 3D end. Every case is exact at the ends and symmetric under Swap A and B.
- **Coloring:** Planes ↔ Gradient crossfades (the shader mixes the two finished colors, so a
  part-way Keep Mix shows "Mixed"). Gradient colors and per-color emissions blend one by one; with
  different counts the shorter ramp is resampled at the longer one's steps, so no color or glow
  pops in. Different **Gradient sources** (Orbit, Cavity, Creases) crossfade smoothly by blending
  their `(orbit, cavity, crease)` weights and keeping the two heaviest in canonical order (so Swap
  A and B keeps the exact mix and morphs never pop at 50 %; a part-way Keep Mix shows "Mixed").
  Plane blend and Offset blend straight (Offset is not wrapped: 0 to 1 runs the colors one whole
  loop).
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

- Model: `Foldscape/Model/Mixer.swift` (what B holds: `Mixer.Channel`; `applied(to:)`,
  `swapped(with:)`), `MixerWeights.swift` (`Mixer.Weights`), `Blend.swift` (every rule),
  `ShapeMorph.swift`.
- Shaders: `Foldscape/Shaders/DistanceEstimate.h` (the morph, in `iterate()`).
- Interface: `Foldscape/UI/MixerStrip.swift`, `MixerWeightsRow.swift` (the Tracks line),
  `MixLabel.swift` (the note on the picture),
  `AppState.swift` (`shownScene`, `keepMix`, `swapMixerEnds`).

## How it was checked

- `MixerTests`: Empty or Mix 0 leaves the scene alone; at 100 % the shape and look are B's; angles
  the short way; plane normals stay unit length; fewer planes match extra planes to their nearest
  partner in the shorter list (`fewerPlanesRepeatTheirLast`); reordered planes match by nearest
  normal, blend offsets and stay Swap-symmetric (`planesMatchByNearestNormalAndBlendOffsets`); the
  blended center stays inside the blended wedge (`blendedCentreStaysInsideWedgeAndSwapsCleanly`);
  the switches follow the rules; different kinds morph, a cut on one end grows, different cut axes
  morph, a kept morph blends on smoothly, three kinds keep the two heaviest; Swap at 50 % keeps the
  picture; blends stay in range; the mixer is saved, an empty one isn't written, a bad one is
  clamped and a damaged one keeps the scene. Four tests render on the GPU: repeating the last plane,
  and folding twice with no shift, draw the same picture as before; swapping at 50 % keeps the
  picture; morphing the default Icosahedral shape halfway to Sierpinski Octahedron, Cathedral Vault,
  Kintsugi Basalt, Ivory Radiolarian and Tetrahedral symmetry stays solid (`morphBetweenSymmetriesStaysSolidAtHalf`).
  `MorphSheets` renders 0–100 % crossfade strips across built-in symmetries and plane offsets.
- `MixerWeightTests` (step 39): the weights' four tracks hold exactly what B carries; Shape at 0
  gives B's colors, light and ground with A's shape; each track at 0 keeps every one of its
  settings A's while the others mix as usual; a weight scales the amount; every weight at 0 isn't a
  mix and can't be swapped; full weights mix exactly as without weights, and Swap gives them back
  at exactly 1; Swap leaves B's own part in B for a track at 0; weights save, aren't written when
  all are 1, are clamped on loading (a missing one is 1); a weight change is one undo step.
  `EverySettingTests.swappingWithWeightsKeepsTheMixedScene`: Swap with uneven weights (one at 0)
  keeps the mixed scene at 25, 40, 75 and 100 %; the file and clamping tests use a mixer with every
  weight changed.
- `UndoTests`: one Mix drag is one undo step; Keep Mix and Swap keep the picture; a preset keeps B,
  a file replaces it. `UnsavedChangesTests`: a mixer change counts as unsaved.
- `EverySettingTests`: between two scenes that differ in every setting except the switches and kinds
  that must match for their neighbours to blend, no setting is still at A's value both a quarter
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
  "Previous A" at 60 %), and undoing it. Step 39, from a scene file with Coral in B, Mix 100 % and
  Shape at 0 %: Coral's colors on the default shape with the note "Shape stays A"; the Tracks
  line; dragging Shape to 50 % (an in-between shape, note "Shape 50 %"); Swap there (the picture
  unchanged, Mix 50 %, Shape 100 %, the others 0 %, the inspector showing Coral's shape); Undo
  twice (the swap, then the drag in one step); Keep Mix (the picture kept, Mix back to 0 %, the
  weights kept).
- Checked by hand (`v2.0`, 2026-12-16): Mixer B pop-up menu, Shuffle B (`⇧⌘B`, nudging 0 % Mix to
  50 %), solid cross-symmetry morphs through 50 % (towards Sierpinski Octahedron), smooth gradient
  source crossfades (`Mixed` after Keep Mix), and box/sphere folds blending cleanly through the
  mixer.

## Not checked

- The Tracks line's two-by-two layout in a narrow window was not seen on screen (the test window
  was wide enough for one line).
- How long a mix with four different shares takes per frame (up to four blends on the CPU instead
  of one) was not timed; orbiting with uneven weights felt no different on screen.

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
- Iterations step one level at a time, so a slow mix between different iteration counts shows
  detail popping in.
- Only two ends: no third scene.
- Weights go by track, so the sun and the extra lights move together (both Lights), and so do the
  sky and the ground (both Sky).

## Decisions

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
  the mixer read as before, with no version bump. A B that lacks material or lighting takes the
  older look (`forOlderFiles`), like a scene does, and a damaged mixer is left out rather than losing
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
