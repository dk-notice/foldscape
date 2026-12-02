# Step 27a — Bug and small tweaks

The one open bug and the "Small tweaks" list from `docs/ideas.md`, done together. 27b (autosave) is
its own session.

## Changed

- **Fold twice** (bug, found in 26): its checkbox made its own `Toggle`, so a click didn't wait for a
  half-typed number to be sent first. It now uses `Inspector.toggleRow` like every other inspector
  checkbox. `InspectorCheckboxTests` reads every `Foldscape/UI/Inspector*.swift` file and fails if any
  makes its own `Toggle(` (only `toggleRow`, in `Inspector.swift`, may). A click can't be driven from a
  test, so it checks the source. A checkbox in a file not named `Inspector…` escapes it.
- **Tab tooltips** (`InspectorTab.contents`): Light "Lights, sky, ground, fog", Camera "Camera, lens,
  post, glow".
- **Headlight's name:** `Lighting.describe(_:seenFrom:)` (`LightChoice.swift`) gives "Headlight 1: at
  the camera", "Light 2: upper left, in front". The Light tab's title and picker tooltips and the
  light ball's VoiceOver text all use it; the ball used to say "Light 1" for a headlight.
- **US spelling on screen:** "Center x / y / z" was already done; the Symmetry menu's tooltip
  ("center") and two debug-view captions ("gray") were fixed. Scanned every string literal for
  colour / centre / grey / -ise words.
- **Dated render names:** Render Final Image (and Save as PNG after a failed save) suggests
  "Megastructure 2026-12-01 at 19.42.07.png", macOS screenshot style (`RenderFileName`, after the
  owner's gpucaster-mac), so repeated renders never ask "Replace?". The stem is the scene file's name, or
  "Foldscape" before it's saved. **Videos keep the scene's name:** choosing the same movie again is how a
  stopped video resumes, and a dated name would hide that.
- **Preset sheet:** `PresetColoringSheets` (opt-in, `TEST_RUNNER_PRESET_SHEETS=1`) renders every
  built-in preset as it is (Planes coloring: the presets predate the gradient) beside the same
  preset with `gradientAmount = 1` and its default gradient colors, 360×240 at 128 samples. From it
  the owner switched **Fractal Dodecahedron** and **Fractal Football** to Gradient (both were near-white
  in Planes); the rest stay Planes. Their gallery images were re-approved after the owner saw them.

## Tests and checks

- 370 tests (365 passed, 5 opt-in sheets skipped). New: `InspectorCheckboxTests`,
  `RenderFileNameTests` (the format in UTC, and a second later is another name),
  `LightHandlingTests.aHeadlightIsCalledAHeadlight`. Reference images: only the two switched
  presets' gallery pictures changed.
- On screen (background computer use): typed 10 into Plane 3's azimuth without Return, then clicked
  Fold twice: the azimuth took 10, Symmetry showed Custom, Fold twice came on with its Shift rows.
  Undo turned Fold twice off, a second Undo put the azimuth back: two steps, in order.
- Not checkable in the background: tooltips (no hover) and the Save panel's suggested name; the owner
  checks those by hand.
- `/code-review`: two nits. The test's scope (now in its comment); the failed-save box uses the time
  and file name at that moment, not the render's (left).

## Try in the app

- Hover the inspector's tab icons: Light and Camera list what they hold now.
- File → Render Final Image…: the save box suggests a name with today's date and time.
- Shape tab: type a number in a fold plane box, don't press Return, click Fold twice: the number sticks.
