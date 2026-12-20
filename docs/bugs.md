# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

From the 2026-12-19 independent code review (unverified by running unless noted; logged to fix later):

- **Preset folder watcher has no debounce** (`Foldscape/UI/PresetFolderWatcher.swift` lines 28–41, `Foldscape/UI/AppState.swift` lines 543–549, noticed by reading 2026-12-19): a half-written preset file can be skipped until the next app activation, and every folder event re-reads every preset on the main thread. Fix later: add ~0.3 s debounce, retry once after a failed decode, and re-read only the user folder.
- **Divider drag on Vary tab overwrites remembered drawer width** (`Foldscape/UI/StudioBrowser.swift` line 203, noticed by reading 2026-12-19): ending a divider drag on the Vary tab stores the Vary-floored width as `studioDrawerWidth`.
- **Compact-window Variations button doesn't reopen the Inspector** (`Foldscape/UI/AppState+Studio.swift` lines 103–135, noticed by reading 2026-12-19): in a compact window, clicking the Inspector's Variations button closes the Inspector and closing Variations does not reopen it.
- **`workspaceMode` unreachable in UI** (`Foldscape/UI/AppState.swift` lines 462–484, noticed by reading 2026-12-19): `workspaceMode` is reachable only from the control channel, so shrinking the window always closes the Inspector.
- **MixerStrip `ViewThatFits` can flip height on B name change** (`Foldscape/UI/MixerStrip.swift` line 28, noticed by reading 2026-12-19): changing Mixer B's name can wrap the bar between one and two lines, resizing the viewport and restarting accumulation.
- **Mutation probes use fixed 4:3 aspect and unmixed `scene`** (`Foldscape/Renderer/Renderer+CameraProbes.swift` lines 212, 422, noticed by reading 2026-12-19): probes use a hardcoded 4:3 aspect instead of the viewport's aspect, and probe `scene` rather than the mixed `shownScene`.
- **Control channel edge cases** (`Foldscape/UI/AppState+Control.swift`, `Foldscape/UI/ControlChannel.swift`, `Foldscape/FoldscapeApp.swift`, noticed by reading 2026-12-19): `open` reads any path synchronously on the main thread; `samples <n>` accepts values the picker doesn't list; `mutate` can reply `ok` during playback when nothing was applied (should take `beforeScene` after `pause()`); `quit` relies on a fixed 50 ms delay; no cap on concurrent connections; an `accept()` error such as `EMFILE` spins; `preset`, `open`, `undo`, `redo`, `mutate`, and `pin` skip `FileMenu.afterEditing`.
- **Delete-preset tests touch real `~/.Trash`** (`FoldscapeTests/SceneFileTests.swift` lines 344, 387, noticed by reading 2026-12-19): `PresetLibraryTests` calls `trashItem` against the real user Trash (even though it cleans up the returned URL).

From the 2026-12-20 Batch A fresh-eyes code review (unverified by running unless noted; logged to fix later):

- **Mutate and Vary ignore Auto-Key OFF** (`Foldscape/UI/AppState+Studio.swift` line 85, `Foldscape/Model/SceneDocument.swift` line 75, noticed by reading 2026-12-20): `SceneDocument.editing(_:at:autoKey:)` defaults `autoKey = true`, so `applyMutatedScene` inserts a new keyframe between keys even when `autoKey` is off (unlike `applySymmetry` and Inspector sliders). Fix later: remove the default parameter so each caller explicitly chooses whether to honor `autoKey`, and route `applyMutatedScene` through `applySceneEdit` (or `autoKey: autoKey`).
- **Wide-viewport zoom clearance probe narrows cone to 1:1** (`Foldscape/Renderer/Renderer+SurfaceProbe.swift` lines 82–97, `Foldscape/Shaders/CameraRay.h` line 59, noticed by reading 2026-12-20): `generateRay` computes aspect from texture resolution instead of `CameraUniforms.aspect`, so `aheadTex` (7×7 square) probes a 1:1 horizontal cone even on wide windows instead of the viewport's aspect. Fix later: size `aheadTex` to match the viewport's aspect (leaving `CameraRay.h` untouched so no render bits shift) and add an off-center horizontal obstacle case to `SurfaceProbeTests`.
- **Curve Editor parameter catalog omits `material.gradientAmount` and per-color finishes/emissions in All Parameters** (`Foldscape/Model/CurveParameter.swift` lines 93–94, 107–159, `FoldscapeTests/CurveEditorTests.swift` lines 226–233, noticed by reading 2026-12-20): `CurveParameter.material` omits `material.gradientAmount`, `available(in:live:)` omits per-color finishes/emissions until already animated, and turning-parameter IDs are duplicated across three files. Fix later: add a reverse numeric-setting coverage test in `CurveEditorTests`, add `material.gradientAmount` and per-color finishes/emissions to `available(in:live:)`, and expose `CurveParameter.includesTurns`.
