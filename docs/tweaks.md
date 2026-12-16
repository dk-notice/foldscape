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
- **Release hardened-runtime build setting** (`Foldscape.xcodeproj/project.pbxproj`): set
  `ENABLE_HARDENED_RUNTIME = YES` directly in the Release build configuration instead of relying
  solely on the CLI flag in `scripts/release.sh`.
- **Safe shader cleanups** (`Foldscape/Shaders/Render.metal`,
  `Foldscape/Shaders/DistanceEstimate.h`): skip the full multi-bounce path trace in
  `DebugViewAlbedo` and `DebugViewMotion`, and replace one-hot `ColourSources.weights` with an
  `int strongestPlane` index (keep `RandomStream` unchanged so reference renders stay bit-identical).
