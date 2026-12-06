# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **An edit a hair off a key overwrites that key with the blend before it** (step 40d's fresh-eyes
  review, from the code; not yet reproduced in the app): a cursor within 0.01 s of a key counts as
  on it (`Timeline.isSameMoment`; the heading shows a filled ◆), but the picture and the inspector
  show the blend at the exact cursor (`SceneDocument.scene(at:)`). With Surface keys at 0 s (Hold)
  and 1 s and the cursor at 0.995 s, changing Roughness writes the 0 s key's colors plus the new
  roughness into the 1 s key (`editing` → `Timeline.addKey`, which snaps to the moment). First
  guess: snap the time to the moment before building the scene an edit starts from, and show that.
- **A half-typed number lands at the new cursor** (fresh-eyes review, step 40d, from the code):
  Previous Key, Next Key and Go to Start (`FoldscapeApp.swift`) don't go through
  `FileMenu.afterEditing`, and a click on a ruler key or a scrub moves the cursor before the typed
  value is sent, so it goes into the key at the new time. `currentTime`'s setter commits a camera
  being moved but not a light-ball or placement drag. First guess: one cursor-move entry point
  through `afterEditing` that commits all three moving values.
- **A key drag cut short leaves its undo step open** (fresh-eyes review, step 40d, from the code):
  if the key or ruler vanishes mid-drag (Delete Key ⌥⌘⌫ or ⌘Z with the mouse still down), the
  gesture's `onEnded` never runs (`TimelineRuler.swift`), so later edits record no undo step and
  the next key drag starts from the stale one. `SliderBar` guards this with `.onDisappear`.
- **Add Key at the timeline's very end or start can break the 0.02 s gap** (fresh-eyes review,
  step 40d, from the code): with a key at 9.985 s on a 10 s clip, a key added at 10 s stays there
  (`Timeline.addKey`: no room, so it keeps its time), can't be dragged, and moves to 10.005 s on
  the next open (`clamped()`). The gap rule is coded in `addKey`, `retimeMoment` and `clamped()`
  separately.
- **A file whose timeline or mixer won't decode opens without it, silently** (fresh-eyes review,
  step 40d): `SceneFile.Contents` reads both with `try?`, so one bad value drops every key, the
  window looks clean, and Save writes the file without them. First guess: skip only a damaged key,
  and when anything was dropped say so and make Save ask where.
