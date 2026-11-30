# Step 12d — Timeline and keyframes

## What was built

- **Timeline line** in the strip under the picture, under the mixer (`TimelineRow`, `TimelineRuler`,
  `KeyMark`): Play/Pause, the cursor's time, Loop, Smooth Camera, a ruler in seconds with the keys
  and the cursor, Add Key, the key at the cursor (its time, easing Steady / Ease / Hold, Delete
  Key), Length. View → Show/Hide Mixer and Timeline (⌥⌘M).
- **Keys** hold the whole scene, camera included, at a time in seconds. A key's mark shows its easing:
  diamond steady, hourglass ease in and out, circle hold. Drag a key to retime it (snaps to half
  seconds and the cursor; Option places freely; keys never pass each other); right-click for easing
  and Delete. Click or drag on the ruler to move the cursor (snaps to keys).
- **Timeline menu**: Play/Pause (⌥Space; plain Space works too, except while typing in a box), Loop,
  Smooth Camera Path, Add Key (⌥⌘K), Delete Key (⌥⌘⌫), Previous / Next Key (⌘[ / ⌘]), Go to Start (⌥⌘←).
- **Playback** at preview quality (the window restarts every frame, so it stays at ½ resolution,
  denoised), in real time: frames that take too long are skipped.
- **Smooth camera path** (owner asked for a choice after the test clip): a switch for the whole
  animation, on by default.
- Test clip: `docs/clips/fly-around.foldscape` (five steady keys, a quarter turn each, 8 s).

## Key decisions

- **What the inspector edits** (owner agreed): with no keys the live scene, as before; on a key that
  key's scene; between keys (or before the first, after the last) the picture is the timeline's blend
  and any edit, including orbiting, first adds a key there. A note on the picture says so ("Not on a
  key · an edit adds a key at 2.4 s"). `AppState.scene` is computed from the cursor; there is no copy
  of the key to keep in step.
- **Mixer and timeline** (owner agreed): the mixer works on the key you're on (Keep Mix bakes the mix
  into it). Between keys and while playing the picture is the timeline's alone and the mixer line
  is greyed out, so what plays is what a video will show.
- **Undo**: key edits, Add / Delete / Move Key, easing, length and camera path are undoable. Cameras
  still aren't: undo restores the timeline but each key that stays keeps the camera it has now
  (`Timeline.keepCameras`); a key that comes back (undo Delete, redo Add) brings its own. So undoing
  Add Key removes its camera too. Deleting the last key leaves its scene as the live scene.
- **Viewing choices** (not saved, not undone): the cursor, playing, Loop.
- **Unsaved changes** compare the live scene, the mixer and the timeline; moving the cursor never
  counts. Save writes the picture at the cursor as `scene`, so an older Foldscape opens something sensible.
- **Blending**: neighbouring keys blend with the 12a rules plus camera (distance on a log scale, yaw
  the short way), lens and post (tone map switches halfway). Easing only reshapes `t`: smoothstep for
  ease at both ends, a quadratic for ease at one, hold waits for the next key.
- **Smooth camera**: a monotone cubic (Fritsch–Carlson, as in PCHIP) through all keys' cameras, value by
  value (target, log distance, unrolled yaw, pitch, field of view). Between two keys no value goes
  beyond theirs, so the camera never swings wider than the keys; where a value turns back it comes
  to rest at that key. Only the camera; everything else blends straight. Easing applies on top.
- **Playback clock**: the time is worked out from the clock whenever asked (`AppState.time(at:)`): the
  renderer's per-frame snapshot (`shownScene`) and the cursor's `TimelineView`. Nothing updates 60
  times a second, so the inspector doesn't redraw while playing (it is greyed out until paused).
- **Guards**: any edit pauses first; Play is greyed out during a final render (the render waits whenever
  the window previews, and playback previews non-stop), and starting one pauses playback.
- **Files**: `timeline` beside `scene` and `mixer` (keys with id, time, easing, scene; length; camera path),
  not written when empty, no version bump. Loading clamps everything and pushes keys at one time
  `minimumGap` (0.02 s) apart; a damaged timeline is dropped. Presets and rendered images stay single
  scenes: a preset replaces the key at the cursor (or adds one between keys).

## Tests

- `TimelineTests`: picture at a time, easing curves, camera/lens/post rules, key edits and order,
  smooth path (exact at keys, no overshoot, no corner, yaw the short way), files and clamping.
- `TimelineUndoTests`: what the inspector edits, auto-key, mixer only on a key, undo of each edit,
  cameras not undone, drags as one step, unsaved changes, opening a file, playback clock and pausing.
- All 183 tests pass; reference images unchanged. Renderer, shaders and pipelines untouched.
- On screen (computer use): Add Key, ruler click, auto-key by orbiting, easing, key drag with snapping,
  undo, Play/Pause, the smooth switch, "Save changes?" after a key edit, quitting clean after undo.

## Known limits

- The smooth curve's ends use the straight slope, so a looping clip whose last key repeats the first
  has a slight turn at the seam.
- Key marks are tiny targets on a narrow strip; zooming the ruler is not built.

## Try in the app

- Open `docs/clips/fly-around.foldscape`, press Space, flip the Smooth Camera button while it plays.
- New scene: Add Key at 0, click the ruler at 4 s, orbit or change a slider: a key appears there. Press
  Play. Right-click a key → Ease, play again.
- Pop-up menus, right-click menus, Space and other ⌘-shortcuts and smoothness of playback can't be
  checked with background computer use: the owner checks those by hand.
