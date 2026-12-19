# Tweaks

<!-- template:start intro -->
Tiny changes noticed while using or reading the project: a default, a label, a range, a stale
comment. They are done together in a `/light-step` session. An entry says what was seen, where and when, and what to do. A finished tweak is deleted from here in the
commit that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).
<!-- template:end intro -->

From the 2026-12-15 fresh-eyes review (low-urgency polish for any light session):

- **Swift Testing hygiene** (`FoldscapeTests/`): replace ~30 force unwraps (`!`) with
  `try #require(...)`, replace 17 `#expect(!...)` calls with `== false`, and add `.model` / `.gpu`
  `@Tag`s so pure-CPU model tests can be run on their own.
- **Small UX feedback nits** (`Foldscape/UI/AppState+Framing.swift`,
  `Foldscape/UI/ViewportView.swift`, `Foldscape/UI/MixerStrip.swift`): show brief visual feedback on
  framing/probe misses (instead of only a beep or no-op), and attach the disabled-Mixer tooltip
  outside the disabled `Group` so macOS doesn't suppress it.
- **Safe shader cleanups** (`Foldscape/Shaders/Render.metal`,
  `Foldscape/Shaders/DistanceEstimate.h`): skip the full multi-bounce path trace in
  `DebugViewAlbedo` and `DebugViewMotion`, and replace one-hot `ColourSources.weights` with an
  `int strongestPlane` index (keep `RandomStream` unchanged so reference renders stay bit-identical).

From the 2026-12-19 independent code review (low-urgency polish):

- **Tile accessibility labels** (`Foldscape/UI/StudioBrowser.swift` lines 287–299, 390–403,
  `Foldscape/UI/PinsStrip.swift` lines 97–108): add accessibility labels to preset, symmetry, and pin tiles.
- **Move preset-apply helpers onto `AppState`** (`FoldscapeTests/LightingMoodTests.swift`,
  `FoldscapeTests/MaterialPresetTests.swift`): the "one undo step" tests call `state.set` directly
  instead of the view's apply functions; move those apply functions onto `AppState` and test them directly.
- **Cross-reference `iterate()` and `iterate4D()`** (`Foldscape/Shaders/DistanceEstimate.h`): the two
  ~110-line copies are kept in step by hand; add a comment on each naming the other (don't merge them
  without a timing run).
- **Stale Swift doc comments** (noticed 2026-12-19): replace internal repo names in
  `Foldscape/UI/ControlChannel.swift` line 12 with plain hardening descriptions, and align the
  `LightAnglesDisclosure` doc comment in `Foldscape/UI/Inspector+Lights.swift` line 314 with
  `shouldExpand` (collapses static angles when filtered).
- **Thumbnail test's time limit under Metal validation** (`FoldscapeTests/ThumbnailRendererTests.swift`
  line 119, seen 2026-12-19 in both validation runs): `yieldsWhileViewportIsBusyAndResumesOnceIdle`
  gives up after 30 s, too short when validation slows the GPU tests it shares the main thread with.
  It passes in a normal run and alone under validation. Give it a longer limit, or one that doesn't
  count time spent waiting for the main thread, and confirm with both full validation runs.
