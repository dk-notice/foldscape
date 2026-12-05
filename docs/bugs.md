# Bugs

Known faults that are not fixed yet. Each gets a short session of its own: reproduce it first, with
a failing test if at all possible, then fix it; the test stays (`docs/plan.md`, Part 2). An entry
says what was seen, where and when, whether it has been reproduced, and a first guess at the cause.
A fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in [features/](features/).

- **Timeline row clipped in a narrow window** (seen in 27c's screenshot, window about 1000 points
  wide): the row's left end is cut off and Add Key / Delete Key show as "Ad…" / "Del…". The mixer
  line above fits. → housekeeping, or with step 38's lane rows.

- **Reopening the open file keeps the keys' current views** (found in step 35's review, from the
  code; not yet reproduced in the app): key ids are saved in the file, so opening the file that is
  already open, after orbiting on a key (cameras are never undone) and answering Don't Save, keeps
  that key's orbited view instead of the saved one. `AppState.load` goes through `set`, which keeps the camera
  of every key in both timelines (`SceneDocument.keepingCameras(of:)`). First guess: a load should
  bring its keys' cameras, as it brings the live camera.
