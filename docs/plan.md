# Build plan

The work ahead, in order. Each step ends with something visible on screen (or a measured result),
committed. What is already built, batch by batch and step by step, is in
[finished.md](finished.md); how each feature works now and why it is built that way (its
"Decisions") is on its page in `docs/features/`; the detail of a step is in its commits
(`git log --grep "Step 22d"`).

# Part 2 — improving a working app

How the work goes is in `AGENTS.md` ("How we work") and `/next-step`: one step per branch and
session, a plan agreed before any code, a review before each merge. What a batch end checks is
in `docs/howto.md`, "Batch-end checks". Releases are skipped while only the owner uses the app
(`state.md`, "Owner decided"). Each step below has a heading of its own, deleted when the step
is finished ([finished.md](finished.md) keeps its row).

## Visual target (owner, 2026-12-15)

Matte mineral, coral, bone, and carved-stone KIFS macro photography plus smooth, hypnotic
shape-morph loops (inspired by Tamas Melykuti's Kaleo gallery at
https://blood2oo1.github.io/fractals/gallery/index.html):
- Two main framings: museum specimens floating on pure black or soft cyclorama vignettes, and
  wall-to-wall macro close-ups with deep shadow in crevices.
- Color that follows structure (symmetry veins, cavity-to-tip gradients, restrained mineral tones)
  plus glowing emissive pockets inside dark cavities.
- Visual discovery by eye—no fractal math required to find interesting shapes and build morph loops.

---

## Upcoming steps (recommended, owner OK'd, 2026-12-24)

Batches A to D are built ([finished.md](finished.md)). What is left before the Polish batch
is Batch E. No new rendering or shape feature is scheduled before the release; the parked
candidates are in [ideas.md](ideas.md).

### Batch E — Inspector redesign

Read the [inspector review](research/inspector-review.md) before proposing Batch E work. It
holds the owner's choices (**Chosen**) and what each step's proposal still has to settle
(**Open**).

What is built so far (the number tile, the eight tabs, Shape's sections) and why is in
[inspector.md](features/inspector.md), "Decisions". Rules for every step still to come:

- A single number is edited on a number tile (`ScrubField`). The light balls, color swatches
  and gradient ramp stay; the tactile instruments first planned were dropped (owner,
  2026-12-24; the list: [inspector.md](features/inspector.md), "Decisions").
- Every step keeps precise entry, live preview, Undo and Timeline marks, and leaves document
  keys and animation tracks independent of where a control appears.
- **Only Shape (now the Fractal and Transform tabs) has been reviewed.** Each other tab's step starts with a walkthrough with the
  owner, recorded in the review, just before the step, so it is judged on the real number field
  and tabs and not on sketches (recommended, owner OK'd, 2026-12-24).
- **A new feature is a step of its own, not a rider on a tab's step** (owner, 2026-12-24): a
  tab step rearranges what exists. The gradient ramp editor (70b) and the lights rework (71b)
  each follow the step that lays out their tab. An idea picked at a walkthrough becomes a step
  the same way; the rest stay in [ideas.md](ideas.md).
- **Which settings get a tile without a bar** is settled at each tab's step: a setting with no
  natural range (the ground's Height, fog's Distance) is scrubbed by a fixed amount per point,
  a guess when the step lays it out and tuned later (owner, 2026-12-25;
  [inspector.md](features/inspector.md), "Decisions").

**Done when** (recommended, owner OK'd, 2026-12-26): every tab's numbers are on tiles; each
tab's walkthrough is recorded in the review; no item of this batch is left in
[hand-checks.md](hand-checks.md); the batch-end checks are run and noted in
[finished.md](finished.md).

The steps, each building on the one before.

#### Step 70-1: Color tab

First half of the Color and Surface work, following the [Surface review](research/surface-review.md)'s
chosen order (`Color → Gradient ramp editor → Surface → Colors Only / Finish Only → Custom palettes`).
Read the [Surface review](research/surface-review.md) (UI-030) and the [inspector review](research/inspector-review.md)
(UI-001, UI-027, UI-028).
- Built first, as shared pieces the Color and Surface tabs both use (recommended, owner OK'd,
  2026-12-26; the [Batch E foundation review](research/batch-e-foundation-review.md), findings 4 and 5):
  - **A group's heading stays under "only animated" while something in the group changes in
    the clip**, and a row with no tile left takes no room. Today Fold Transforms drops After
    and Before there, so two animated tiles both read "Rotation X". Fold Transforms gets it
    too. Still to settle in the proposal: the heading kept, or the group written into the
    tile's name.
  - **One rule for dimming a tile or row whose number does nothing now**: not while the clip has keys
    or the Mixer a scene B, as Scale already does at 0 iterations (step 69a-2). It replaces
    the plain conditions on Center at Scale 1, detail Center and Center W, and on Surface's
    Roughness, Metal and Coat rows under a driver, Coat roughness with nothing coated
    (`Material.coatRoughnessShows`) and Glitter smoothing with no shine (`Material.hasShine`). Check first which of those a key can actually lock out.
- At most three tiles in a row. Detail Iterations puts four in one with all three detail
  folds on; look at it at the panel's narrowest and wrap it if the numbers are cut (the same
  review, finding 9).
- The new layout should fit 265 points: with macOS set to always show scroll bars, today's
  Colors row loses its stepper at the panel's narrowest ([inspector.md](features/inspector.md),
  Known limits; seen 2026-12-26).
- Already chosen for the Color tab (the review, UI-030): the Palette, Color Mapping and Upward
  Tint groups; three Essentials palettes, 24 in all; the 3 × 8 palette grid on the tab in place
  of the `Palettes…` popover (leaving header/row places for Step 70c's Colors Only switch and
  Step 70d's My Palettes). The default Slope amount goes from 0.45 to 0, which changes the
  launch look: show the owner the launch scene before and after.
- Ideas to weigh there, none agreed ([ideas.md](ideas.md)): soft fold-color edges, color by
  face, finer gradient bands.

#### Step 70b: The gradient ramp editor

Owner asked 2026-12-24; a step of its own (owner, 2026-12-24). Follows Step 70-1 directly so
the Color tab's ramp format is settled before Surface, Colors Only/Finish Only, and Custom
palettes build on it. The points under "Still to settle" are its proposal's open questions.

Replace the passive Gradient strip and `Colors` swatch row/stepper with a direct-manipulation
ramp: click the bar to add a stop, drag a pin off to remove it, movable stop positions,
midpoint diamonds for band width, a `Smooth`/`Linear`/`Step` curve, whole-palette `Tune`
folded in (`surface-review.md`, UI-030), a surface-value histogram above the bar, a viewport
hover/click probe to drop or select a stop at a clicked fractal spot, and a stop-hover band
highlight in post without restarting accumulation. Photo Palette Drop and the swatch
color/emission popovers are kept.
- Still to settle: the maximum stop count (e.g. 8), the Mixer/Timeline blend rule for stops at
  different positions, whether viewport probing uses a modifier key or an eyedropper toggle,
  and whether it splits into the ramp and shader first, then the histogram, probe and
  highlight.

#### Step 70-2: Surface tab

Second half of the Color and Surface work. Starts with the Surface walkthrough (Finish and Cut
Face; UI-027 and the [Surface review](research/surface-review.md), UI-030–032). Shared Material
Masks and further rendering ideas (UI-033–034) remain parked ([ideas.md](ideas.md)); the
Material Mask design in UI-033 is slated as a separate step after Step 70b, ideally after Batch
E, reusing 70b's histogram and viewport probe.
- Already chosen for the Surface tab (the review, UI-030 and UI-031): a Reset per group, a
  curved bar for Translucency and Glitter smoothing (judged on a render sheet first), a
  muted-glow note on the emission rows, and tooltips for Transmission and Subsurface on full
  metal.
- Cut Face gets the link back to Transform → Cutout that Step 69c's **Edit Cut Face Material →**
  has no partner for.
- Open from the [Surface review](research/surface-review.md) to settle at the walkthrough:
  the Finish/Texture/Light-through/Emission group layout (UI-030), trimming material presets to
  the seven starting points and separating Gold/Copper/Brushed Steel metal colors (UI-032),
  judging Micro-bump `Grooves` on a folded shape (UI-031), and keeping `Material drivers` light
  if Material Mask later supersedes its Roughness/Metal/Coat rows (UI-033).

#### Step 70c: Colors Only and Finish Only

Chosen 2026-12-26 (recommended, owner OK'd; the review, UI-030 and UI-032); a step of its own,
after both the Color and Surface tabs are laid out. "Change one half, keep the other", both ways.

- **Colors Only:** a switch in the palette grid's header. On, applying a palette changes the
  colors alone and keeps the mapping, finish, stop glow and drivers. Today a plain palette
  also clears stop emission and resets the Roughness driver.
- **Finish Only:** Mutate, Variations and the material presets can change the finish while
  keeping the palette and where its colors land. Today Gold, Copper and Brushed Steel replace
  the palette, and Gentle, Medium and Wild all change it.
- Still to settle: where Finish Only sits (a scope beside Mutate Surface, a switch on the
  presets, or both), and whether Colors Only is remembered between launches.

#### Step 70d: Custom palettes

Chosen 2026-12-26 (recommended, owner OK'd; the review, UI-030); a step of its own, after Step
70b (so saved palettes use the gradient ramp editor's stop/midpoint/curve format directly with
no migration) and Step 70c. Save the current gradient as a named palette and reuse it in other
scenes, from a My Palettes row at the top of the palette grid.
- Still to settle: where saved palettes are kept, whether one stores colors alone or also
  glow and drivers, renaming and deleting, and whether palettes can be shared as files (new
  exposure, the owner's call).

#### Step 71: Light and World

Starts with the walkthrough. The Sun Size range trial (UI-002) and the review's Match Sky
note. Splits the Sky section, which Step 68c left whole on Light: the backdrop rows belong on
World (the owner asked on 2026-12-25 whether Sky belongs there; kept whole until this
walkthrough, recommended, owner OK'd). Ideas to weigh there, none agreed: click to light a spot, a headlight off to one side,
a procedural studio dome, studio flags and black cards.

#### Step 71b: Sun toggle, a dedicated headlight and Local by default

Owner asked 2026-12-24; a step of its own (owner, 2026-12-24). The points under "Still to
settle" are its proposal's open questions.

Give the Sun an explicit On/Off toggle (keeping its brightness and angles, and muting the sun
disc and halo when off), treat the Headlight/Lantern as its own toggleable light, and make
**Local** the default when adding extra lights, with Directional still available, plus
per-light mute toggles.
- Still to settle, first raised in the Step 71 walkthrough: whether the Headlight stays one
  of the 3 extra-light slots or gets a slot of its own, how old files and moods map, and
  whether Directional is a compact `Parallel` toggle or a `Local | Directional` choice.

#### Step 72: Camera and Post

Starts with the walkthrough. The Aperture, Bokeh and Chromatic Aberration range trials
(UI-003, UI-004). Ideas to weigh there, none agreed: an aspect ratio lock, roll, lens shift,
orthographic projection, tilted focus and focus stacking ("Photographic framing and focus").

#### Step 73: The rest of the window

Starts with the walkthrough of the Studio, Mixer, Timeline, menus, dialogs and export, which
the review hasn't covered. Ideas to weigh there, none agreed: a one-line description
under each section heading, and the timeline extras ("Timeline lanes, later").
- Rider (whole-project simplify, 2026-12-22; one of the candidates six read-only reviewers
  found, not applied because each needs a look on screen, a timing run, or touches many
  docs): the Curve Editor's `TimeScale`, `Follow`, snapping,
  tick loop and zoom buttons copy `TimelineRuler`'s (already drifted: minor-tick opacity 0.4
  against 0.35); one shared scale type would save about 65 lines. Its handle geometry is
  also worked out twice (stems and knobs).

### Polish batch (placeholder; recommended, owner OK'd, 2026-12-20)

Starts when the owner says building is done. Steps are written then, from the audit's findings.

- **Feature freeze:** recorded in `state.md` as the owner's decision, so no session (Claude Code
  or Antigravity) builds a new feature until the batch is done.
- **Audit (read-only):** one reviewer per factor below, given the code and the factor only, each
  reporting ranked findings with a concrete failure case; a second, independent audit from the
  other agent (Claude Code or Antigravity). Nothing is fixed during the audit.
- **Known inputs to the audit:** the parked guards and cleanups in [ideas.md](ideas.md),
  "Profiling and code cleanup" (with what the tests-still-lean pass left, which the owner did
  not take), and one simplify candidate (whole-project simplify, 2026-12-22; not applied): `Fractal`'s
  bounding radius repeats its main-stage sums for the detail stage (about 20 lines). Left
  alone because the number goes to the GPU and the order of additions is its last digit.
- **Triage:** findings go to `docs/bugs.md`, `docs/tweaks.md` and `docs/ideas.md`; the owner
  picks fix / keep / drop with `/triage`.
- **Fix in priority order** (factors 1–3 first), each fix a normal step or light session with a
  test written first; then hand-check sittings through `docs/hand-checks.md`.
- **Re-score** with a fresh reviewer that isn't shown earlier scores, then a public release.

Factors, with scores from a Claude review on 2026-12-20 and the targets (done when every factor
meets its target). The scores are taken again at the start of the batch, before the audit, since
Batch E will have changed the code they describe; the ten factors stay as the areas the batch
works on (owner, 2026-12-24):

| # | Factor | 2026-12-20 | Target |
|---|---|---|---|
| 1 | Correctness and silent failure modes | 6 | 8 |
| 2 | Security, trust boundaries and data integrity | 8 | 9 |
| 3 | State ownership, concurrency and lifecycle | 6 | 8 |
| 4 | Architecture, layer boundaries, single source of truth | 7 | 9 |
| 5 | Failure handling, recovery and debuggability | 7 | 8 |
| 6 | Test signal and blind spots | 7 | 8 |
| 7 | Structural performance and resource ceilings | 6 | 8 |
| 8 | Changeability and future-edit safety | 7 | 8 |
| 9 | Simplicity vs. premature abstraction | 8 | 9 |
| 10 | Readability, naming and doc truthfulness | 7 | 9 |
| | Overall | about 7 | about 8.5 |

---

## Optional / lower-priority backlog (only if missed later)
- **Fly camera (WASD):** only if deep interior presets like `Bioluminescent Cavern` feel cramped with orbit, Shift-pan, scroll-toward-pointer, and `Get Out`.
- **Double-float deep zoom (~10⁻¹²):** only if the ~10⁻⁵ float zoom wall gets in the way of making pictures (research stays in `docs/research/deep-zoom-precision.md`).
