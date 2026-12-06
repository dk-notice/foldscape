# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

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
