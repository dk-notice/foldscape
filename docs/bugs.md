# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a bigger
one gets a `/next-step` session of its own ("Kind of session" there). An entry says what was seen, where and when, whether it has been reproduced, and a first guess at the cause.
A fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in [features/](features/).
<!-- template:end intro -->

- **Reopening the open file keeps the keys' current views** (found in step 35's review, from the
  code; not yet reproduced in the app): key ids are saved in the file, so opening the file that is
  already open, after orbiting on a key (cameras are never undone) and answering Don't Save, keeps
  that key's orbited view instead of the saved one. `AppState.load` goes through `set`, which keeps the camera
  of every key in both timelines (`SceneDocument.keepingCameras(of:)`). First guess: a load should
  bring its keys' cameras, as it brings the live camera.
