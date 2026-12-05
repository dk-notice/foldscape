# Timeline lanes: what other programs do, and the design chosen

Research and design, 2026-12-05, for Batch 4 (timeline lanes; [plan](../plan.md), steps 36–40).
Today each Foldscape key holds the whole scene ([Timeline and video](../features/timeline-and-video.md)),
so a camera move can't be retimed apart from a color change, and a key doesn't show what it changes.
This page records how other animation programs handle the same problem, what Foldscape takes from
them, and what it leaves. Nothing here is built yet. Once a step builds a part of it, that feature
page becomes the reference and its Decisions section says why.

**How to read the sources.** *Tried* means the program was run and the feature used. *Source* means
the program's own code or manual was read. *From knowledge* means neither: it is described from
general familiarity and may be out of date.

## The design

The goals: easy to use, deep enough to configure, and code that stays small enough to extend.

1. **Tracks in the model, lanes on screen.** There are eight tracks: Camera, Placement, Shape (the
   fractal), Surface (Color and Finish), Lights (the sun and extra lights), Sky (sky with its halo and
   Bounces, fog, and ground), Lens, and Post (including glow and grade). On screen they are grouped
   into five lanes, four named after the inspector's tabs plus Look, which takes Lens and Post out of
   the Camera tab: Camera; Shape (Placement + Shape); Surface; Light (Lights + Sky); Look (Lens + Post).
   A closed lane shows its tracks' keys merged on one row, and a disclosure arrow opens it into one
   row per track.
2. **A key holds its whole track.** Keying the camera's yaw also pins its distance, pitch and the
   rest at that moment. In return, the existing blend rules, which work on whole parts (a turn
   blended as one rotation, Mixed coloring, matching lights), keep working unchanged. Keys that hold
   a single setting were rejected: each blend rule in `Blend.swift` would have to be rewritten
   setting by setting. Keeping the tracks small keeps the cost of pinning low.
3. **A summary row on top** shows every key. Dragging a key there moves every track's key at that
   time by the same amount, which is how keys move today. The move is refused if any key would pass
   its neighbour.
4. **Lanes are always shown,** dimmed while empty. Blender and Live add rows only on demand because
   they have thousands of things that can be animated; Foldscape's list is short and known. Inside an
   opened lane, empty tracks may be hidden.
5. **The track list is data:** one list in the model of every setting, saying where it lives in
   `SceneModel` and which track holds it. The same list drives the key-to-key comparison, the hover
   summary, the inspector's markers, and a test that every setting is in exactly one track (as
   `EverySettingTests` does for the inspector's sections). The file stores tracks by name, so
   splitting one later (a lane per light) is a small conversion on load. Lanes are display only, so
   they can be regrouped without touching files or playback. Step 39's mixer weights use the same
   tracks.
6. **Each light gets an id,** so a lane per light can be added later without another file change.
7. **Edits:** an edit keys only its own track. Orbiting between keys adds a Camera key and nothing
   else. On a key, an edit changes that key. In a track with no keys, an edit changes the scene's own
   value, as Blender's auto-key "Only Insert Available" does. An edit between keys adds a key at once,
   as today. Add Key (⌥⌘K) keys every track, and a **+** on a lane keys only that lane. Clicking a key
   selects it, and the time, easing and Delete controls act on the selected key.
8. **New keys and cleared lanes:** a key added between two others takes the easing of the key before
   it, and one added before the first key gets the default (as FilmCraft does). Clearing a lane keeps
   the value it had at the cursor, so the picture doesn't jump (FilmCraft again, unlike After Effects).
9. **Seeing what a key does:** hovering a key lists what it changes against the track's previous key
   ("Yaw −126° → −66°, Distance 5.6 → 4"). A key that changes nothing is drawn hollow. Clicking a key
   highlights the inspector rows it changes. A red dot marks every setting that changes somewhere in
   the clip (Live's marker, chosen over Blender's row colors as simpler).
10. **Detail where you edit** (from Premiere): later, ◀ ◆ ▶ on each inspector section's heading jumps
    to that track's previous or next key, and one switch shows only the settings that change in the
    clip (After Effects' U).
11. **Value strips on lane rows** (After Effects' color strip, Live's curve drawn over a closed
    track): the colors fading on Surface, a small line of the distance on Camera.
12. **Between keys:** each key's easing as today (Steady, Ease, Hold), with no curve editor. The
    smooth path stays on the camera only: smoothing the shape's turn needs a different method
    (spherical spline interpolation), so it is parked.
13. **Full turns** for a perfect spin: a number on a Camera or Placement key adds whole turns on the
    way to the next key. A Spin behavior (below) could later add on top without clashing.
14. **Old files:** each old key becomes a key in every track, at the same time and with the same
    easing. Then any key equal to its neighbours on both sides is dropped, and a track whose keys are all
    equal keeps only its first. Blending is exact under
    this, so the clip plays as before; the fly-around clip (`docs/clips/fly-around.foldscape`) ends up
    with five Camera keys and one key in each other track. Converted keys need fixed ids, worked out
    from the old key and the track, or old video frame folders would no longer resume
    (`VideoFolder` compares the saved timeline, key ids included: `contents(comparedWith:timeline:)`,
    `asSaved`).

Couplings between tracks to check when building: focus is a multiple of the camera's distance, so
a dolly keeps focus (good). A light that follows the camera turns with the Camera track's yaw, which
removes the re-aiming the single timeline needs today (`Timeline.reaimed`). Touch Shape sets the
ground's height once, so it doesn't follow later Shape or Placement keys.

## What other programs do

### Blender, dope sheet (tried)

A summary row on top, then the object, its action, groups ("Object Transforms") and one row per
number (X, Y, Z Location…). A closed group shows its children's keys merged on one row, and dragging
a key on the summary or a group row moves everything under it at that time. Rows appear only once
something is keyed: the diamond beside a field, the I key, or auto-key. Auto-key's "Only Insert
Available" keys only what already has keys, the same rule as Foldscape's edit in an empty track. A
material's keys sit under the material, apart from the transforms. Orange bars mark holds (a value
unchanged between two keys). Keying Location pins Y and Z as well as X, which shows what keys holding
several values cost. The Cycles modifier repeats a curve. Downsides: one row per number (nine rows for
one object's transform), a reliance on shortcuts, and it is hard to discover what can be animated.

### After Effects (tried)

U shows only the animated settings and UU only the changed ones, even pulling Color up from deep
inside a shape's groups. One row per whole setting (Position is one row, x and y together). A color
row shows a strip of the color fading between its keys. ◀ ◆ ▶ beside each setting jump to its
previous or next key; the diamond is filled when on a key. A stopwatch starts animating a setting,
and clicking it off silently deletes all its keys. Weaknesses: a closed layer shows no keys (no
summary row), deep nesting, and a curve editor that is a common complaint. Popular plugins (Flow,
Ease and Wizz, Motion) exist mainly to give named easing presets: people prefer picking an ease to
shaping a curve.

### Ableton Live (tried)

Automation lanes are added on demand (a + in the track header, then device, then setting). A red dot
marks every automated control. Easing lives on the stretch between two breakpoints (Option-drag bends
it). A closed track still shows one chosen setting's curve over its clips. Moving an automated knob by
hand doesn't add a key: Live stops following the automation and lights "Re-Enable Automation" to go
back. Also: shapes (sine, ramp) inserted over a stretch of time, and clip modulation, a relative wobble
on top of the main automation.

### Premiere Pro, Effect Controls (tried)

The settings list and a small timeline are one panel, each setting's keys on a row beside it. A
closed group (Motion) shows its settings' keys merged. Animated settings have a blue stopwatch, the
rest grey, and every setting is listed whether animated or not. Limits: it shows only the selected
clip, in a narrow panel.

### Mandelbulber 2 (source)

Keys hold every animated setting together in one table, as Foldscape's do today, with the
interpolation chosen per setting: none, linear, Catmull-Rom, Akima, cubic, or Steffen (monotone, like
the PCHIP curve Foldscape's camera uses), each also in an "angle" version
(`one_parameter.hpp`, `enumMorphType`).

### Unreal Sequencer (from knowledge)

A Transform track keys location, rotation and scale together and opens into channels: the nearest
to "a track holds a whole part".

### Cinema 4D (from knowledge)

A circle beside every setting: filled for a key here, an outline for animated elsewhere; click to
key. A timeline with a summary row, the Vibrate tag (motion without keys), Align to Spline.

### Others (from knowledge)

Apple Motion and Cavalry have behaviors (Spin, Oscillate) as bars you stretch, with no keys. Logic
and Procreate Dreams record by performing. Jitter and Keynote offer named easing presets with one
intensity knob. Massive and FM8 show modulation as a ring around the knob. Google Earth Pro tours
fly between places or record a flight. Autodesk Fusion shows moves as bars.

### FilmCraft (source)

An open-source video editor modelled on Premiere, with keys per setting.

- **Record by performing:** while playing, it records every value as a fader is dragged. At stop it
  thins the gesture with Ramer–Douglas–Peucker (drop each point that lies within a tolerance of the
  line between its kept neighbours) plus a minimum gap between keys, and writes the result as one
  undo step, with a key at each end so the animation outside the stretch is unchanged
  (`crates/project/src/mixer.rs`, `thin_points`; `docs/architecture.md`, "Automation modes" and
  "Recording"). Modes: Touch records while held and eases back to the existing animation over 1 s;
  Latch keeps the last value until stop; Write records everything from the start. Flying
  Foldscape's camera during playback would use Touch.
- **Easing of a new key:** a key added between two others takes the easing of the key before it; one
  added before the first gets the default (`Param::set_at`; test
  `set_at_before_first_keyframe_uses_default_interp`).
- **Previous and next key** per setting (`prev_keyframe`, `next_keyframe`). Switching animation off
  keeps the value at the cursor (`toggle_animation`; test `toggle_off_keeps_value`).
- **Moving a set of keys** by one shared amount of time, refused if any key would cross a neighbour
  (`effects.moveKeyframes`).
- Not taken: keys per setting and seven Bézier easing types (the curve editor is rejected above), and
  time in whole ticks (Foldscape works out each frame as n ÷ rate from decimal seconds, so nothing
  drifts). Its evaluation (the ends hold, Hold keeps the value) matches Foldscape's `TimelineTests`.

### EffectCraft (source)

An open-source motion graphics program modelled on After Effects.

- **Roving keys give an even speed:** keys between two fixed keys are retimed in proportion to the
  length of path between them (measured with Gauss–Legendre integration), so the motion runs at one
  speed; the first and last keys never move (`crates/keyframe/src/lib.rs`, `retime_roving`, about 60
  lines). A recipe for even camera speed, as a switch on the Camera lane.
- **Behaviors as data:** 20 presets, each a one-line formula added on top of the keyed value, e.g.
  Spin Slow = value + time × 36 (one turn per 10 s), Breathe = value × (1 + 0.06 · sin(time × 1.1)),
  plus Orbit, Sway, Pendulum and Shake (`crates/engine/presets/behaviors.json`). For Foldscape that
  would be a few built-in kinds, each with a speed and an amount, and no expression language.
- **Assistants that write plain keys:** Wiggler (random keys from a seed, so renders repeat exactly),
  Smoother (fewest keys within a tolerance), Motion Sketch (record a pointer path as keys, then
  smooth) (`crates/engine/src/cmd/anim_tools.rs`). Each is one undoable command, and the timeline
  never needs to know about them afterwards.
- **Muted keys:** a key switched off is skipped by playback but stays in place
  (`crates/keyframe/src/lib.rs`, `evaluate`).
- **Stretching a group of keys** in proportion (Alt-drag; `keys.transform` in
  `crates/engine/src/cmd/key_transform.rs`) and **Time-Reverse Keyframes** (`time_reverse`).
- **The key icon's two halves** show the easing on each side. Foldscape's easing is per key, so it
  keeps one shape per key.
- Not taken: speed-and-influence handles and a graph editor (much code to match After Effects'
  numbers exactly), expressions (an interpreter), key color labels.

## Rejected or parked

- **Keys per setting** (Blender, After Effects, FilmCraft): most flexible, but each blend rule would
  be rewritten setting by setting, and the strip would have hundreds of rows.
- **Whole-scene keys that only mark what changed:** can't give separate schedules, the point of the
  batch.
- **Every track always shown** (about nine rows) instead of lanes that open: rejected for a shorter
  strip.
- **Live's safe override** (an edit between keys is only a try until kept): adds a mode to keep track
  of; Foldscape keeps adding a key at once.
- **A curve editor:** people prefer named eases (above).
- **Parked as ideas** ([ideas.md](../ideas.md)): behaviors on a lane, modulation on top of keyed
  values, a track that repeats its own keys on its own cycle, recording a camera flight, even camera
  speed, assistants that write plain keys, muted keys, stretching and reversing keys, named easing
  presets with an intensity knob, a smooth path for tracks other than the camera, a lane per light.

## Sources

- Mandelbulber 2: https://github.com/buddhi1980/mandelbulber2 (`one_parameter.hpp`, `morph.hpp`)
- Blender manual, animation editors: https://docs.blender.org/manual/fi/5.0/animation/animation_editors.html
- Blender manual, dope sheet: https://docs.blender.org/manual/en/4.0/editors/dope_sheet/introduction.html
- Blender manual, graph editor channels: https://www.blender.org/manual/en/editors/graph_editor/channels/editing.html
- Blender animation module, weak areas: https://wiki.blender.org/features/animation/module/weak_areas/
- flam3 wiki, interpolation: https://github.com/scottdraves/flam3/wiki/Interpolation
- FilmCraft: https://github.com/storytold/filmcraft (MIT/Apache)
- EffectCraft: https://github.com/storytold/effectcraft (MIT/Apache)
