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

- **Preset folder watcher has no debounce** (`Foldscape/UI/PresetFolderWatcher.swift` lines 28–41, `Foldscape/UI/AppState.swift` lines 675–679, 891–897, noticed by reading 2026-12-19): a half-written preset file can be skipped until the next app activation, and every folder event re-reads every preset on the main thread. Fix later: add ~0.3 s debounce, retry once after a failed decode, and re-read only the user folder.
- **`workspaceMode` unreachable in UI** (`Foldscape/UI/AppState.swift` lines 794–819, noticed by reading 2026-12-19): `workspaceMode` is reachable only from the control channel, so shrinking the window always closes the Inspector.
- **Control channel edge cases** (`Foldscape/UI/AppState+Control.swift`, `Foldscape/UI/ControlChannel.swift`, `Foldscape/FoldscapeApp.swift`, noticed by reading 2026-12-19): `open` reads any path synchronously on the main thread; `samples <n>` accepts values the picker doesn't list; `mutate` can reply `ok` during playback when nothing was applied (should take `beforeScene` after `pause()`); `quit` relies on a fixed 50 ms delay; no cap on concurrent connections; an `accept()` error such as `EMFILE` spins; `preset`, `open`, `undo`, `redo`, `mutate`, and `pin` skip `FileMenu.afterEditing`.
- **Delete-preset tests touch real `~/.Trash`** (`FoldscapeTests/SceneFileTests.swift` lines 398, 441, 541, noticed by reading 2026-12-19): `PresetLibraryTests` calls `trashItem` against the real user Trash (even though it cleans up the returned URL).
- **Flaky timing race in `ViewportRendererControlTests.waitForSamplesWaitsForNewSceneWhenSceneChangesMidWait`** (`FoldscapeTests/ControlChannelTests.swift` lines 1020–1026, seen 2026-12-20 during a full `scripts/test.sh` run): the 64 × 48 1-sample GPU frame submitted on line 1020 can finish before `harness.setScene(updated)` runs on line 1023, resolving `waitForSamples` legitimately before the scene change and failing `#expect(finished == false)`. Passed immediately on re-run.
