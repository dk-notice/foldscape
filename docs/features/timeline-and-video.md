# Timeline and video

## What it does

Animates the scene. The timeline has eight **tracks** (Camera, Placement, Shape, Surface, Lights,
Sky, Lens, Post), each with its own **keys**: a key holds that track's settings at a time in seconds,
and between two keys of a track its settings blend from one to the next. Play it in the window, then render it as a PNG sequence
or a movie (H.264, HEVC 10-bit or ProRes). A stopped video resumes where it stopped.

| Key 1 at 0 s (the default scene) | Halfway, 2 s | Key 2 at 4 s: orbited 60°, Warm light |
|---|---|---|
| ![The default scene](../images/feature-lights-sun.jpg) | ![The shape turned about 30°, the light in between](../images/feature-timeline-2s.jpg) | ![The shape turned 60°, a warmer sky](../images/feature-timeline-4s.jpg) |

Two keys four seconds apart; the second changes two things (the camera's turn and the light's
colors) so the blend shows both.

## How to use it

Click **Animate** in the toolbar (or View → Show / Hide Timeline, ⌃⌘T) to toggle the Timeline strip under the picture independently of the Mixer and sidebars. Every control: [controls.md, Mixer and timeline strip](../controls.md#mixer-and-timeline-strip)
and [Timeline menu](../controls.md#timeline).

- **Transport bar & Export Video…:** the top line holds a standard transport cluster (**⏮ Start**, **◀ Previous Key**, **▶ / ❚❚ Play / Pause**, **▶ Next Key**, **⏭ End**), the cursor time box, **Loop**, **Smooth camera**, **Custom Camera**, **Curves**, the **Auto-Key** toggle, the **Quick Loops** menu, **Length**, and a direct **Export Video…** button (`⇧⌘R`). In narrower windows the bar automatically compacts to shorter labels or icon pills at the same fixed height so it never wraps or resizes the viewport.
- **Add Key & contextual key controls:** **Add Key** (`⌥⌘K`) stores the scene as it is, camera included, at the cursor as a key in every track (or fills in any unkeyed tracks on a partial moment). When a key is selected (and paused), the fixed-height contextual bar below the transport line shows only that key's controls: its row badge (`Key`, `Camera key`, `Shape key`, …), **Time**, **Easing** (`Steady`, `Ease`, `Hold`), **Reset Handles** (only when the selected key has custom cubic Bézier timing handles), **Turns** (only when the selected key can turn toward a later key), **Duplicate**, and **Delete** (`⌥⌘⌫`). Off a key, those controls stay hidden so the bar shows **Add Key** and a quiet status hint instead of a row of greyed-out boxes.
- **Auto-Key:** an explicit **Auto-Key** toggle with a red indicator dot sits on the bar (and in the `Timeline` menu), **on** by default (remembered across launches). With Auto-Key **on**, editing an already-keyed track between keys inserts a new key in that track at the cursor automatically (a note on the picture says `Not on a key · editing an animated part adds a key at 2.4 s`); an unkeyed track edits the live scene everywhere. With Auto-Key **off**, editing a keyed track between keys updates a temporary preview at the cursor without creating keyframes—click **Add Key** (or a lane's **+**) to commit those tweaks, click **Discard**, or scrub away / press Play to drop them.
- **Custom Camera (free-camera preview override):** toggle **Custom Camera** on the bar (or `Timeline → Custom Camera Preview`) to orbit, zoom, pan, or recall Camera Slots `[1–4]` freely—even while an animation is playing—without pausing playback or touching the animated Camera track. A translucent teal banner (`Custom Camera · animated camera preserved`) appears over the viewport with a one-click **Return** button. Custom Camera is a viewing choice only: it is never saved in files and never affects exported videos.
- **Quick Loops, Close Loop & Stretch Keys:** the **Quick Loops** menu on the bar (and in the `Timeline` menu) builds seamless loops in one undoable click, enables Loop, and jumps to `0 s`:
  - **Turntable 360°** — keys the Camera track at `0 s` and the end with `+1` full turn (Steady).
  - **4D Unfold 0°→360°** — enables 4D Slice and keys the Shape track from `0°` to `360°` (Steady).
  - **Color Flow 0→1** — switches to Gradient coloring and keys the Surface track's Gradient Offset from `0` to `1` (Steady).
  - **A↔B Ping-Pong** — when Mixer B is loaded with at least one active track (weight > 0 %), keys active Mixer tracks at `0 s` (A), midpoint (B), and the end (A) with Ease easing, resetting the Mixer slider to A.
  - Because the first three each write only their own track, you can layer Turntable, 4D Unfold, and Color Flow together in three clicks.
  - **Close Loop** copies Key 1's settings of every keyed track to the end (`length`) as one undo step so any custom animation loops back seamlessly.
  - **Stretch Keys to Length** proportionally rescales every key's timestamp so keys fill `0…length` (one undo step).
- **Spline Curve Editor (`Curves`):** click **Curves** on the transport bar (or `Timeline → Show Curve Editor`, remembered across launches, off by default) to swap the key-lanes area in place for a graph of any numeric parameter over time (sharing the ruler's zoom, pinch, and playhead, with its own horizontal scroll offset).
  - **Parameter picker:** lists every animated numeric parameter under **Animated** at the top, going by what playback shows (a light that fades in or out by its **On** switch is animated; the unchanged settings of a light only one key has are not) (auto-selecting the first animated one before you pick one explicitly or after opening a file, falling back to **Scale** when nothing is animated), followed by **All Parameters** grouped by track underneath (including per-color Surface emissions). Logarithmic settings (such as `Distance`, `Size`, `Fog distance`, `Ripple size`) plot on a log vertical axis, and wrapping angles (including `Turntable 360°` yaw turns and Placement turns) unroll continuously without `±180°` jumps.
  - **Direct 2D key dragging & double-click insert:** click a key dot to select its track key, drag horizontally to retime (snapping to half-seconds, cursor, and other keys; hold `Option` to disable snap) and vertically to edit the parameter's value (hold `Shift` to lock horizontal or vertical motion), or double-click the canvas to insert a key at that time and value. Right-click a key dot for its easing, **Reset Custom Handles** (shown when custom handles are active), **Duplicate Key**, and **Delete Key**.
  - **Cubic Bézier timing handles:** drag the circular handle knobs extending from the selected key (or any key with custom handles on a non-flat, non-Hold segment) to shape acceleration and deceleration between keys. Switching to a different easing in the contextual bar, clicking **Reset Handles**, or choosing an easing / **Reset Custom Handles** in the key-dot context menu clears custom handles back to standard easing.
  - **`Smooth Tangents`:** computes overshoot-free Fritsch–Butland monotone slopes across the plotted parameter's keys and sets matching cubic Bézier handles in one undo step—flat at endpoints and peaks/valleys, and continuous through rising or falling middle keys (Hold segments are left stepped).
  - **`Init Keys [0,1]`:** adds missing keys at the clip's start (`0 s`) and end (`Length`) on the selected parameter's track using current values (preserving any middle keys), in one undo step.
- **Active-only lanes by default:** under the ruler, **All keys** shows a mark wherever any track has a key. Below it, empty lanes are hidden by default so active lanes get taller (`24 pt`) rows. Click the **+** menu beside `All keys` to add a first key to any hidden lane (`Camera`, `Shape`, `Surface`, `Light`, `Look`) or toggle **Show Empty Lanes** (remembered across launches, also in `Timeline → Show Empty Lanes`). The chevron beside `All keys` folds all lanes away. Each shown lane has a **+** button to key only that lane and right-click **Clear *name* Lane**.
- **Opening a lane.** The arrow beside Shape, Light or Look opens that lane into a row per track,
  under it: Placement and Shape; Lights and Sky; Lens and Post. Each track row has its
  own marks, **+** and right-click **Clear *name* Track** (`Clear Sky Track`), and its key is selected and edited on its own
  (the key label says `Sky key`), so a Sky key can be retimed, eased or deleted without touching
  the Lights key at the same moment. Turns go on a Placement row's key. A track with no keys is
  dimmed. Which lanes are open is remembered, like folding.
- **Zooming the ruler.** The three small icons over the lane names zoom the ruler out (a
  magnifier with −), in (a magnifier with +, doubling how much each second gets) and back to the
  whole clip (a two-way arrow, Zoom to Fit); a trackpad pinch over
  the ruler zooms about the point between the fingers. Zoomed in, scroll sideways (or drag the
  scroller) to move along the clip. The buttons keep the cursor where it is when it is in view.
  A cursor moved out of view (Next Key, a typed time) brings the ruler with it, and while playing
  the ruler turns the page when the cursor reaches its edge. The most zoom gives 1000 points a
  second, where two keys at the closest they may be (0.02 s) are 20 points apart. The zoom isn't
  saved.
- **Key marks:** click one to select it (it takes the accent color); the contextual key bar acts on
  it, so a selected Surface key changes only Surface. Drag one to retime it (it snaps to half
  seconds, the cursor and, on a lane or track row, other keys, where they stood when the drag began; Option places it freely). Moved less than a gap (0.02 s) off a moment another row's key still holds, it rejoins that moment. A lane's or track's key can pass
  other rows' keys but never its neighbour in the same row. Right-click for its easing, Full Turns (where supported), **Duplicate Key**, and **Delete Key**. **Duplicate Key** places a copy up to 1 s after the key (or halfway to the next key, falling back before the key when at the end) and selects the copy. The mark's shape is its **easing**: a diamond for Steady (through the key at an even speed),
  an hourglass for Ease (slows to a stop at the key), a circle for Hold (stays as this key until
  the next, then jumps). A **hollow** mark changes nothing from its track's key before.
- **Full turns.** With a Camera or Shape lane's key selected, **Turns** (a box with arrows, or
  right-click → Full Turns to Next Key) adds whole turns on the way to the next key: a Camera key
  orbits, a Shape key spins the shape about the world's up axis through its middle, keeping its
  tilt. Two keys holding the same view with Turns 1 and Steady easing make one perfect spin;
  negative turns go the other way (positive is anticlockwise seen from above), up to 20 either way;
  the menu offers −2 to +3. The turns belong to the Camera or Placement key and run to that
  track's next key (on the Shape lane, the next Placement key, which may not be the lane's next
  mark). The control is hidden from the contextual key bar on All keys, on the other lanes, while playing, and where there is
  no such key or no later one (a Shape mark keying only the fractal, a track's last key). With Hold
  easing the turns don't show (the key holds until the jump). A key added inside a spin shares the
  turns, so no turn is lost or moved (on the smooth camera path the speed just around the new key can
  change a little); deleting a middle key passes its turns to the key before,
  deleting the first drops them, and deleting the last drops the spin into it (the new last key
  gets 0 turns). The
  hover list says `Then +1 full turn to the next key` on the key and `+1 full turn on the way
  here` on the next, which is drawn solid even when its values match; the next key also gets the
  tint, as the key where the spin arrives.
- **Hover a key mark** for ~0.2 s to open a floating preview card above the timeline showing a live `SceneThumbnail` of the scene at that key alongside what it changes against its track's key before, one line each:
  `Distance 5.6 → 3.36`, `Yaw -126° → -66°`. On a lane of two tracks or on All keys, each
  track's lines come under its name (`Shape:`), and tracks whose first key it is are named on one
  line (`First key: Placement, Shape`; on All keys where every track starts, `First key of every
  track`; on a one-track lane, `First key: where this track starts`).
  A color says only `Gradient color 3 changed`. Past eight lines the tooltip list ends `and 5 more` (the floating preview card shows up to five lines).
- **Marks in the inspector.** A red dot left of a row means its setting changes somewhere in the
  clip (between two keys of its track; a track with one key changes nothing). While the cursor is
  on a key, the rows that key changes against its track's key before are tinted: a lane's key
  tints only its lane's rows, an All keys key every track's, a first key nothing; nothing is
  tinted while playing. A section heading carries the marks of everything in it, so a mark on a
  closed section, another light or a coloring not shown still shows. A vector's rows are marked
  axis by axis (`Position y`). Clicking a lane's or track's key opens its inspector tab, or the tab of what
  the key changes when none of that is on its own: a Sky key that only changes fog or the ground
  opens World, a Look key that only changes Post settings opens Post. Clicking an All keys key
  leaves the tab as it is.
- **◀ ◆ ▶ on a section heading** step through that section's track: ◀ and ▶ move the cursor to
  its key before or after (greyed out where there is none, and while playing), and the key is
  selected in the strip, so the tint and Delete Key, easing and Turns act on that track alone. If
  the track is one of a closed lane's two (Placement and Shape, Lights and Sky, Lens and Post),
  the lane opens first; with the lanes folded away the All keys mark is selected, which acts on
  every track there. ◆ is filled while the cursor is on one of the track's keys; hollow, a click
  adds a key to that track at the cursor (`Add Sky Key` in Undo), greyed out while playing or
  where no key can be added. A filled ◆ does nothing. The
  three show only while the track has keys, so on the Fractal and Transform tabs every Shape-track heading
  (Fractal, Base Shape, Folds, Fold Transforms and the rest) steps through the same keys.
- **Only the animated settings.** **Only Animated** in the footer under the inspector's sections (or View
  → Show Only Animated Settings) shows only the rows with a red dot. A section with nothing
  animated goes, one with something animated shows open even if it was closed (and is closed
  again after), notes and button rows go, and a tab with nothing animated says `Nothing on this
  tab changes in the clip.` The Lights section shows one light's rows at a time, so when the
  picked light doesn't change but another does, it switches to that one. A red dot beside a tab's symbol
  says something on it changes. The footer is there only while
  something changes (the View menu's item is greyed out otherwise), and the switch is off at each launch.
- **Play** (Space or ⌥Space) plays from the cursor in real time (from the beginning when the cursor is at the end). **Loop** (on by default) starts
  again at the end. **Smooth camera** (on by default) flows the camera through the keys on a curve;
  off, it goes straight from key to key and turns at each. **Length** is how long the animation
  runs. Shortening it past the cursor moves the cursor to the new end and drops a tweak not keyed
  (Auto-Key off).
- **File → Render Video… (⇧⌘R)**, greyed out with no keys or while a render runs, opens the video
  dialog ([controls.md, Render Video](../controls.md#render-video)): **Size** (HD by default; under an [aspect lock](aspect-lock.md) the sizes of the locked shape,
  and Window size by default when HD isn't one of them: [Final render](final-render.md), "Sizes that follow the aspect lock"),
  **Draft: half size**, **Frame rate** (30 by default), **Samples** (32 by default; below 32 or at half
  size it's a draft), **Adaptive sampling** (on by default; stops clean backdrop and flat areas early
  above 16 samples), **Seconds** from and to, **Format**, and for movies **Keep frames**. Its estimate
  line shows the size, frame count, time (`up to about …` when Adaptive sampling is active) and disk space, and says when the size is a different shape from the window's picture. The time reads "measuring time…" for a
  moment while it times up to eight frames spread over the chosen seconds. When the seconds, frame
  rate or shape change it times them again, and the old time stays until the new one is ready.
- **Render…** asks for a folder (a PNG sequence) or a movie file. A movie's frames go in a folder
  beside it, named after it: `clip.mp4` → `clip frames/`. The strip at the top of the picture shows
  `Video 960 × 540 · 27 of 60 frames done · 128 / 256 samples · 49 s left`, with **Stop After Frame**
  and **Stop Now**.
- **To resume,** render the same video into the same folder (or to the same movie name). The dialog
  asks: Resume (only the missing frames) or Render All Again. With every frame already there, a
  movie offers Make Movie (straight to making the movie) and a PNG sequence only Render All Again or
  Cancel. Frames of a different video ask before Replace, and so does a `video.foldscape` with no
  `video-render.json` beside it (a scene someone saved under that name, which a render would
  overwrite); too little disk space asks before Render
  Anyway. Render All Again and Replace delete the chosen stretch's old frames when the render starts,
  so a stopped run holds only new frames there and is reported as stopped.

A script can read all of this, direct it and edit keys at an exact time without a click (the
keys with their ids, a key's settings, the scene at any time, the cursor, playback, lanes and
zoom; add, set, move, copy and delete a key, its easing, turns and handles): [Control channel,
The timeline](control-channel.md#the-timeline). It can also render the video to a folder or
movie path, answering the dialog's questions on its command line: [Control channel, Rendering a
video](control-channel.md#rendering-a-video).

The timeline is saved in the scene file and undoable: a key edit, Add, Delete or Move Key, easing,
length and the camera path. As everywhere, cameras aren't undone: undo puts the keys back but each
key keeps the camera it has now, except a key that comes back (undoing Delete) brings its own.
Undo while a key on the ruler, or a key or handle in the Curve Editor, is being dragged ends that
drag: the key goes back, and moving on with the button held does nothing until the next press.
Opening a file brings every key's saved camera, even when it is the file already open (orbiting on a
key, then reopening and answering Don't Save, gives the saved view back). The cursor, playing and Loop are viewing choices, not saved. Video settings are remembered while the app
runs, not saved.

## How it works

**Tracks.** Which settings each track holds is one list in the model, `TrackSetting.all`: whole
parts (`camera`, `fractal`, `material`, …) except the lighting, which two tracks share: the sun and
extra lights are Lights; the sky, halo, bounces and fog, with the ground, are Sky. A key holds its whole
track, so each track blends with the existing rules, which work on whole parts. One rule looks
across tracks: the halo is the sun's, so between two Sky keys it is blended knowing whether the
sun is lit at each (`Timeline.sunIsLit(for:)`, from the Lights track's keys: the key of that
moment if there is one; between two Lights keys, lit all the way when either has the sun on), and a halo keyed where the sun is off
doesn't blend into the one where it is lit ([Mixer](mixer.md), the blend rules). A track with no keys
shows the live scene's settings. The strip's marks are *moments* (`Timeline.Moment`): times where
a track has a key. The All keys row shows the moments of every track, a lane's row those of its
tracks (`Timeline.moments(in:)`, `Lane.tracks`). Moving, easing or deleting a mark acts on the keys
it stands for; a moved mark stops short of its neighbours in the same row, and within a gap of
another lane's key it joins that moment, so two All keys marks are never closer than
`Timeline.minimumGap`. A moment is hollow (`changes` false) when nothing moves on the way to any
key in it: the key equals its track's key before, and the key before adds no turns
(`Track.moves(into:)`); a track's first key always counts as a change.

**Full turns.** A key's `turns` (`Track.Key`) apply to the stretch after it. Playback blends the
two keys as usual, then turns the result by `turns × 360° × t` (`SceneModel.turn(by:in:)`): the
Camera track adds it to the yaw, the Placement track puts a turn about the world's up axis in
front of the placement's rotation. At both ends that is a whole number of turns, so the keys stay
exact. The smooth camera path adds each key's turns into the yaw it unrolls before fitting the
curve, so the curve keeps spinning one way. Inserting a key inside a turning stretch
(`Track.insert`) works out the angle the stretch covers up to that point (on the Placement track
the turn about up, `Rotation.upTurn`, measured on the blend itself) and gives each new stretch the
whole turns that bring its short way closest to its share; a Camera key on the smooth path uses
the yaw actually played there (`Timeline.smoothYawTurned`), since a smooth curve through one more key
bends differently. Removing a middle key adds its turns to the key
before (`Track.removeKey`); removing the first drops them; and a track's last key always has 0, so
removing the last drops the spin into it. The inspector's red dot and tint
count a spin (`Timeline.turnedPaths`): Yaw, or Rotation y, or all three of a tilted shape's
angles, since a spin about up moves every angle then.

**Rows and the selected key.** The strip's rows of keys are `KeyRow`s (in the model): All keys,
a lane (`Lane`) or one track of an opened lane, each standing for a list of tracks. Lanes and rows
are display only: they are never saved. `KeyRow.shown(lanes:open:timeline:showEmptyLanes:)` lists
the rows from whether the lanes show, which are open, and whether empty lanes are hidden
(`AppState.keyRows`, with `TimelineViewState.showsEmptyLanes` false by default). Which row's key is selected is a
viewing choice in `AppState` (`selectedRow`): set by clicking a row's mark, kept while the cursor
stays on it (a drag carries it along), and dropped when the cursor moves away, when its key goes,
or when its row is hidden by folding the lanes, hiding empty lanes, or closing its lane
(`selectedKeyRow`). With no row selected the key controls act on the All keys row. Every key edit
in `AppState` takes the row it acts on.

**Ruler zoom.** The ruler's rows sit in a horizontal scroll view drawn `zoom` times the visible
width. The zoom is local view state of the strip, not `AppState`: a pinch changes it at gesture
rate. After a zoom the scroll offset is set so the time at an anchor stays put
(`TimelineRuler.offset(keeping:…)`): the pinch's starting point, else the cursor if in view, else
the middle. The ticks are drawn only for the stretch in view, and the cursor is a narrow layer that
moves, since a ruler at 1000 points a second can be wider than one layer may be drawn.

The Curve Editor's graph is drawn on the same strip of time, from the same code: `TimeScale`
turns seconds into points, draws the ticks and labels and finds what a drag snaps to, and
`TimeScroll` is the zoomed scroll view itself (pinch, the anchor after a zoom, keeping the cursor
in view, turning the page while playing). Each panel puts its own rows or graph inside it.

**What a key changes** (its tooltip). The two keys' settings are turned into their saved form
(the JSON a key is written as) and compared value by value, so a setting added to the model is
compared without a line of new code (until it is named it shows as its saved path, `fractal.foo
changed`, at the end of the list). Each value's on-screen name, unit and order come from one
table, `SettingName.all` (`camera.yaw` → "Yaw", degrees; `lights[1].brightness` → "Light 2
brightness"); a list of numbers is one value, shown per axis (`Rotation y`) or, for a color or a fold plane's direction,
as "changed"; a list of items (lights, fold planes) also gives its length (`Extra lights 1 → 2`).
Numbers are rounded as the inspector shows them, and a change that rounds away is left out
("Changes too small to show" if nothing is left). The text is worked out for the key under the
pointer only (`TimelineRuler`'s `tooltipMark`), or when VoiceOver asks for a key's help, and its lists are kept by the two keys' ids and checked against their settings
(`KeyChangeCache`). The lists of pairs that are no longer neighbours in their track are
dropped once the cache holds more lists than the clip has keys.

**The inspector's marks** use the same comparison without the rounding: `changedPaths` lists the
saved paths that differ between two keys, a list of numbers per item (`placement.position[1]`), and
`SettingMarks` holds two sets of them, what the selected key changes and what changes anywhere in
the clip. Each inspector row is tagged with the paths it shows (`.marked("camera.yaw")`, a light's
row with its index, a section heading with the starts of its rows' paths), and is marked when a
path in the set is that path or under it (`material.dark` covers `material.dark[1]`). `Inspector`
gets the sets from its own `KeyChangeCache` and passes them down through the environment
(`SettingMark`): what the selected key changes at each redraw, and what changes anywhere in
the clip only when the timeline has changed since (`AppState.timelineChanges` counts its
writes), since that answer depends on the keys alone.

**Speed while scrubbing and editing a keyed scene** (step 68b-2). Three things keep the main
thread's work per mouse event down, each found with `scripts/scrub-benchmark.py`
([howto.md](../howto.md#timing-a-shader-change), "Main-thread time while scrubbing"):

- Finding a moment by its time or id (`Timeline.moment(at:)`, `momentIndex(at:)`, `index(of:)`,
  Previous and Next Key, `canTurn(momentAt:)`, `turns(ofMomentAt:)`,
  `duplicateTargetTime(forMomentAt:in:)`) builds the list of moments without comparing keys
  (`moments(in:comparingKeys:)`); `moment(at:)` works out `Moment.changes` for the one moment
  it returns. `moments(in:)`, the strip's list and the one key edits use, still works it out
  for every key, comparing each key's whole scene with the one before it.
- `AppState` keeps the scene at the cursor (`scene`, the one every inspector row reads) until
  the live scene, the timeline, the cursor or the tweaks not keyed change, and the key at the
  cursor (`keyIndexAtCursor`) until the timeline or the cursor changes; each of those clears
  the kept value when it is set. A view that read a kept value is still redrawn by a change to
  what it was made from (`access(keyPath:)`).
- A key's right-click menu is built when it is asked for, for that one key ("The keys are one
  view", below), not with every mark at every redraw.

**Speed on a clip with many keys** (the bug session of 2027-01-01, the first of two). Work that
grew with the number of keys at every redraw is done once per timeline, or for one key:

- `AppState` keeps each row's merged list of moments (`moments(in:)`) and the settings the
  Curve Editor lists as animated (`animatedCurveParameters`; the Timeline menu asks for the
  first, to enable its curve items) until the
  timeline changes, cleared in its `didSet` like the scene at the cursor.
- A key's tooltip text, the inspector's animated marks and `KeyChangeCache`: above.
- A key is found in its track by halving (`Track.keyIndex(at:)`, `segment(at:)`; the keys are
  in time order), and `hasKey(before:)` / `hasKey(after:)` read the first and last key.
- A key's menu asks whether it can turn by the key's time (`Timeline.canTurn(momentAtTime:in:)`,
  `turns(ofMomentAtTime:in:)`), which the row's list already holds; Duplicate's target time
  finds the nearest other moment by halving; and an undo step's kept cameras are matched by
  key id through a dictionary (`keepCameras(from:)`).

**The keys are one view** (the second session, 2027-01-01). `RulerKeysView` is one AppKit
view over the part of the ruler in view:

- It draws the keys of that part as one picture, and again only when the keys, the scale, the
  scroll position or the selection change: a cursor move between keys redraws nothing.
- It takes the pointer for the whole ruler. `RulerKeys` finds the key under a point from the
  keys' times, by halving: on the point's row, the key nearest sideways within its click
  target (21 points square round an 11-point mark). A press on a key is a click or a drag of
  that key; a press anywhere else moves the cursor. The right-click menu is built when it is
  asked for, and the pointer resting on a key is what opens its tooltip and hover preview.
- It lists every key, in view or not, to accessibility clients (VoiceOver, computer use) as a
  button with its name, easing, help text and actions (select, move by a tenth of a second,
  the easings, Duplicate, Delete). The list is made when a client first asks and kept until
  the keys change. The view itself is the "Time ruler": its value is the cursor's time, and
  two actions move the cursor by a tenth of a second.

`TimelineRuler` keeps what each of those leads to: the drag's undo step and snapping, the
selection, the menu's items, the tooltip's text. An undo with the button still down drops the
drag's step without the ruler hearing of it (the key is still there, so the keys view has
nothing to cancel): the ruler notes the count of dropped drags at the drag's start
(`DroppedEditDrags`, [Inspector](inspector.md), Decisions) and, once it differs, moves nothing
more, neither the key nor the cursor that travels with it. The Curve Editor does the same for a
key (a Camera key's value, written past undo, included) and for a handle. A mouse-up lost to an
alert or another app ends a key drag when the window loses the keyboard, on the ruler as in the
Curve Editor: left open until the next press, the drag's undo step took in every edit made
meanwhile.

**The Curve Editor on a clip with many keys** (the third session, 2027-01-01). The same cure,
and one of its own:

- Its key dots and handle knobs are one AppKit view, `CurveKeysView`, over the part of the
  graph in view. It draws them as one picture and takes the pointer for the whole graph;
  `CurveKeys` finds what is under a point by halving (a dot before a knob, and of several
  the nearest; a dot's click target is 20 points square round a 10-point mark, a knob's 18
  round 7). A press on a dot or a knob is a click or a drag of it, a press anywhere else
  moves the cursor, and a double-click in the plot (both clicks off the dots and knobs, and
  below the band of seconds) adds a key. A drag ends when the button comes up, when its
  key or knob goes, and when the window stops being the key window (an alert, another app). A key's right-click menu is built
  when it is asked for: built with every dot at every redraw, the menus were 70 % of a
  cursor move onto a key. The dots and knobs are listed to accessibility clients when one
  asks, each dot a button with its name, value and a press that selects it; the view itself
  is the "Curve time ruler", its value the cursor's time.
- The plotted curve is kept by `AppState` (`curvePlot(for:sampleSpacing:)`) until the
  timeline, the live scene, the plotted setting or the sample spacing changes, and it is
  sampled about as finely as the graph can show: a segment is cut into steps no longer than
  three points of the graph (between one and a half and three as drawn, by the doubling
  below), one shorter than that is its two keys alone, and none gets more than the 36 steps
  it had
  (`Timeline.curvePlot`'s `sampleSpacing`). Every sample blends a whole scene, so 36 of them
  between each pair of keys a point apart was `0.16 s` of each edit and each opening on a
  clip of 973 key times. The spacing is taken at the next doubling of the zoom, so a pinch
  samples the curve again when it crosses one, not at every step.

`TimelineCurveEditor` keeps what each of those leads to: a drag's undo step, snapping and
axis lock, the selection, the menu's items, the tooltip's text.

**Inspector navigation** (step 40b). A section's track comes from the paths its heading is
marked with (`Track.Name.holding`, each path's first name looked up in `TrackSetting.all` by
`TrackSetting.track(of:)`; `InspectorMarkTests.everySectionBelongsToOneTrack` checks every
section names one). `SectionKeys` draws the ◀ ◆ ▶ from that track's key times; a jump is
`AppState.goToKey(of:forward:)`, which uses `Timeline.previousKeyTime(before:in:)` /
`nextKeyTime(after:in:)` and selects the row standing for the track (`KeyRow.showing`), opening a
closed two-track lane first. The filter is `WorkspaceState.showsOnlyAnimated`, in effect only while
`Timeline.animatesAnything` (`filtersInspector`). It reaches the rows through the environment:
`SettingMark` hides a marked row that isn't animated, and turns `hidesUnmarkedRows` off for what
an animated one holds; `InspectorRow` hides every other labelled row while it is on;
`InspectorSection` hides or opens whole sections. Bare views that aren't rows, like the light
picker, stay.

**Where an edit goes.** `SceneDocument` (in the model) holds the live scene, the mixer, the
timeline and saved camera slots, and decides what an edit at the cursor does. It compares the edited scene with the scene
there, setting by setting (`TrackSetting.all`), and only the tracks that differ take the edit: a
track with a key at the cursor changes it, a track with keys elsewhere gets a new key there when
`autoKey` is on (otherwise `AppState` holds it in `unkeyedPreview` until committed or discarded), a
track with no keys changes the live scene. A cursor within half a gap (0.01 s) of a mark is on
it (`Timeline.isSameMoment`): the paused picture, the inspector and an edit all use the scene at
that mark (`SceneDocument.scene(at:)`), each track its own key there exactly, even one a few
milliseconds off the mark (a lane's key dragged against its neighbour can stop there), so an edit
there changes the key and nothing else.
Playback and the video dialog's trial render use the exact time (`playingScene(at:)`), as a video
does. A new key takes the easing of the mark already at that
time, if any (so the mark keeps its shape), otherwise that of its track's key before it, and Steady
before the first. Clearing a lane (`clearTracks`) leaves its tracks' settings as they are at
the cursor in the live scene, so the picture there doesn't jump. Deleting a mark that was a track's last key
leaves that track's settings, as they were there, in the live scene; deleting the last mark makes the
whole scene, camera included, the live scene. For undo it gives the document with the live
camera put aside (`withoutLiveCamera`), and brings a recorded state back with today's cameras
(`keepingCameras(of:)`). `AppState` keeps the window's part (the cursor, playback and the undo manager)
and stores the live scene, mixer, timeline and camera slots as observed properties (Decisions). A camera set
while playing (worked out from the cursor's scene, not the playing picture) only pauses; other
edits pause, then apply, and so does a value typed in the Camera tab, to the frame shown. A camera set (orbiting, the Camera tab) is not undone, except when it
adds a key (`SceneDocument.addsKey`): then it is an undo step, "Add Key".

**Spline curve editor & cubic Bézier timing handles.** Each `Track.Key` holds optional `inHandle` and `outHandle` (`CurveHandle(dx, dy)` in `0…1`, omitted from saved JSON when `nil`, clamped on load, always `nil` on a track's first key's `inHandle`, last key's `outHandle`, and Hold keys' `outHandle`). When neither handle is set on a segment, `Timeline.shaped` runs the exact legacy formulas; when either handle is set (and the leaving key is not Hold), `CurveHandle.evaluate` solves the monotonic cubic Bézier `x(s) = u` via safeguarded Newton–Raphson + bisection and returns `t = y(s) ∈ 0…1` so `Blend.swift` and `CameraPath.smoothCamera` stay untouched. `CurveParameter` maps every numeric setting (matching `SettingName` paths and `TrackSetting` tracks) to typed `get`/`set` closures with log-space plotting and continuous angle unrolling. `Timeline.smoothTangents(for:)` computes Fritsch–Butland monotone slopes `m_k` and maps them to handles with `dx = 1/3` and `dy = (1/3) · (m_k / s_i)`, which mathematically always stays inside `0…1` without overshoot or clamping distortion. `Timeline.initKeys(for:over:)` inserts missing start/end keys without disturbing existing middle keys. A key that lacks the plotted setting (an extra light, a fold plane on a key with fewer planes, or the brightness of a sun, extra light, sky or Emissive that is switched off at that key) shows a dimmed dot, draggable in time only (`CurveParameter.isPresent`). It holds the nearest real key's value (the brightness of a light, sky or Emissive that is missing or switched off plots 0, as playback shows it); between two keys that both lack the setting the curve joins their dots. A flat curve, or a setting with no keys, is drawn on the setting's usual span; when its value lies outside that span, on one of the same height centered on the value (`CurveParameter.flatPlotSpan`). A key or handle drag started while typing in a number box waits one turn for the typed value to commit, so the typed value keeps its own undo step (`TypingHandoff`; the timeline ruler's key drags do the same). Vertical drags on non-Camera tracks record one undo step via `beginEditDrag` / `endEditDrag`; Camera value drags write directly to the Camera key (matching Foldscape's camera-undo rule) while retiming and handle edits remain undoable.

**The picture at a time.** Each track on its own: before its first key it is that key, after its
last the last, and between two keys their blend: the same rules as the [Mixer](mixer.md), plus the parts the mixer
leaves alone: the camera (distance on a log scale with `target` progress coupled to
`(d(t) − d_a) / (d_b − d_a)` so deep zooms fly straight along the view ray without plunging inside
the fractal, and the turn the short way round), the fractal's
placement (position straight, the turn as one rotation, size on a log scale), lens and post (the
tone map switches halfway). A light held differently at one key and the next (following or
travelling with the camera at one only) reads the view at each of the two keys' times and now from
the Camera track and the Placement track's position (the live scene's while a track has no keys). Easing only
reshapes how fast the blend runs: smoothstep with Ease at both keys, a quadratic with Ease at one,
and Hold waits for the next key. Like the mixer, this all happens on the CPU; the renderer gets one
ordinary scene ([how-it-works.md, Mixer and timeline](../how-it-works.md#mixer-and-timeline)).

**The smooth camera** is a monotone cubic (Fritsch and Carlson's, as in PCHIP) through every
Camera key's camera, value by value: target, distance (on a log scale), yaw, pitch and field of view.
When adjacent keys differ in distance, target interpolation couples to normalized log-distance
progress `s(t) = (d(t) − d_a) / (d_b − d_a)` (blending smoothly back to the cubic spline when
distances match so constant-distance pans keep smooth curves). Between two
keys each value stays between theirs, so the camera never swings wider than the keys, the usual
trouble with splines. Where a value turns back (yaw swinging left, then right) the camera comes to
rest at that key. Only the camera follows the curve; every other track blends straight.

**Older files** (before step 37a) hold keys of the whole scene. On loading, each becomes a key in
every track at the same time with the same easing; then a key equal to its neighbours on both sides
is dropped, and a track whose keys are all equal keeps only its first. The clip plays as before: a
track between equal keys stands still whatever the easing, and on the smooth path a key's slope is
0 beside a still stretch with or without the dropped key. Converted key ids come from the old key's
id and the track (`UUID(convertedFrom:track:)`), the same on every load, so an old video folder
still resumes.

**The mixer and the timeline.** The mixer works on the key at the cursor. Off a key (between keys,
before the first or after the last) and while playing the picture is the timeline's alone, and the
mixer and its Tracks line are grayed out, so what plays is what a video shows. A video never
includes a mix: Keep Mix stores it first, where an edit at the cursor goes (the key of each track
keyed there, a new key for a track keyed elsewhere, the live scene for a track with no keys). Add Key stores the scene without the mix too.

**Playback** works out the time from the clock whenever something asks (the renderer each frame,
the cursor), so nothing SwiftUI watches changes 60 times a second (the cursor line and time readout are drawn
apart) and a slow frame skips ahead: playback keeps to
real time. It plays the window's moving preview: smaller, denoised ([Rendering](rendering.md)).
Touching an inspector slider, a menu or strip edit, or a camera move (unless Custom Camera is on) pauses playback at the shown
frame first, and starting a final render pauses it too. So do Undo and Redo, a double-click in
the picture, zooming in towards the pointer (it asks the picture for the surface there, and the
answer only fits the frame it was measured on), and a click of the gradient's or the mask's
eyedropper. With Custom Camera on, zooming in and a ⌘-double-click leave the clip playing, as
its other camera moves do; a plain double-click sets the focus, an edit, and pauses. Play first
writes a camera move still on its way into the scene (a mouse wheel's waits a quarter second).

**A video** renders one [final render](final-render.md) per frame. Frame `n` shows the timeline at
`n ÷ frame rate` seconds, never the playback clock, so an 8-second video at 30 frames a second is
frames 0 to 239 and the last is 1/30 s before the end (a looping clip doesn't show its first picture
twice). Frame `n`'s random numbers start at sample `n × 65536`: the grain changes from frame to frame
(chosen by eye over grain fixed to the screen) and still repeats exactly.

**Frames first, always.** Each frame is written as `frame_00012.partial.png` and renamed when whole,
so a frame file that exists is complete, even after a crash. Frame numbers count from the timeline's
start, so a re-rendered stretch slots in. The folder also holds `video.foldscape` (the timeline and
the live scene, an ordinary scene file) and `video-render.json` (size, frame rate, samples, whether
adaptive sampling is active (`usesAdaptiveSampling`, so older draft folders at 16 samples or fewer
still resume), format, noise rule; older folders without `adaptiveSampling` decode as non-adaptive). Resume
compares both with the video about to render: the same means its finished frames are kept. Because
the noise and adaptive convergence checks depend only on pixel, sample and frame, a resumed video is
identical to one rendered in one go.

**Saving while the next frame renders.** Once a frame's last sample is done, its picture is made
on the GPU (a fraction of a second), and then it is compressed and written on a CPU core while the
GPU renders the next frame. Up to three frames are written at once; a fourth waits for one of them.
So saving only holds up the video where one save takes longer than three renders. Stop
and Stop Now both wait for frames already being written, so every frame that finished rendering
is kept. A save that fails ends the video before the next frame starts.

**The time estimate** renders up to eight frames of the chosen stretch small, from its first frame to
its last, through the final render's trial ([Final render](final-render.md), How it works), and
averages their cost: a clip's frames can differ ten times in cost. Saves (PNG and H.264 frames
0.03 s per megapixel; PNG 16-bit, and the 16-bit frames behind HEVC and ProRes, 0.07 s) overlap the
next frame, so each frame after the first costs its render or a third of its save, whichever is
longer, and only the last frame's save adds its whole time. A movie adds 0.02 s per megapixel per
frame for making it. A resumed video is estimated as if every frame were rendered.

**Movies** are made from the PNG frames after the last one, off the main thread
(`Making movie “clip.mp4” · 40 of 60 frames · 2 s left`). The movie is written inside the frames
folder, read back to check its frame count and length, moved to its name, and only then are the
frames removed (unless Keep frames). Removing touches only Foldscape's own files: anything else in the
folder stays, and keeps the folder. When the folder holds frames outside the stretch rendered
(a whole video's kept frames, then a movie of seconds 2 to 4), the stretch's frames stay too,
and the strip says "Frames kept": removing them would cut a hole in the kept set. Choosing that
video's own movie as the stretch's destination replaces it with the shorter movie; the
Resume / Make Movie question says so, naming the frames the new movie will hold.

| Format | Frames | Notes |
|---|---|---|
| PNG sequence | 8-bit | |
| PNG 16-bit sequence | 16-bit | |
| H.264 movie (`.mp4`) | 8-bit | plays anywhere; at most 4096 pixels a side; quality 0.85 |
| HEVC 10-bit movie (`.mp4`) | 16-bit | no banding in smooth gradients; at most 8192 a side; quality 0.75 |
| ProRes 422 HQ movie (`.mov`) | 16-bit | for editing |

H.264 at 0.85 and HEVC at 0.75 both leave a mean error of about 1.7/255 at 128 samples (measured on
the fly-around clip). Past an encoder's size limit macOS would crash the app, so the dialog stops a
too-big movie before it renders (a red note, Render greyed out). Movies are tagged with Rec. 709
colors but the **sRGB transfer curve**: with the usual Rec. 709 curve, QuickTime shows the mid-tones
lighter than the PNGs.

## Files

- Model: `Foldscape/Model/SceneDocument.swift` (where an edit goes, Auto-Key filtering, what undo puts back),
  `SettingName.swift` (every saved value's on-screen name), `KeyChanges.swift` (what a key
  changes, a mark's tooltip lines, the changed paths), `SettingMarks.swift` (what the inspector
  marks),
  `Lane.swift` (which tracks each lane shows), `KeyRow.swift` (the strip's rows, active-only lane filtering, and the tracks
  each stands for),
  `Timeline.swift` (tracks, moments, easing, the picture at a time, previous and next key, the file
  form), `Timeline+Actions.swift` (Quick Loops, Close Loop, Duplicate Key, Stretch Keys to Length),
  `CurveHandle.swift` (normalized cubic Bézier timing handles and solver), `CurveParameter.swift`
  (typed numeric parameter catalog, log/angle plotting, animated-parameter discovery),
  `Timeline+Curves.swift` (curve sampling, direct key/handle updates, `Smooth Tangents`, `Init Keys [0,1]`),
  `Track.swift` (one track's keys and blend, full turns and how they split), `TrackSetting.swift` (which settings each track
  holds), `Playback.swift`
  (the playing clock),
  `CameraPath.swift` (the smooth path), `Rotation.swift` (angles and rotations; `upTurn`), `Blend.swift`, `VideoRenderSettings.swift` (choices, frames,
  drafts, limits), `VideoFolder.swift` (the folder, resume, removing frames), `VideoRenderPlan.swift`
  (what is already at the destination and the disk space: the questions the dialog asks before
  it starts).
- Interface: `Foldscape/UI/TimelineRow.swift` (transport bar, Curves toggle, Quick Loops menu, contextual key controls, and lane labels),
  `TimelineRuler.swift` (the ruler, what a click, drag or menu choice on a key does, shared `PlaybackCursor`, the zoom buttons, and debounced hover preview trigger),
  `RulerKeysView.swift` (the keys as one view: drawing, the pointer, the accessibility children), `RulerKeys.swift` (which key is under a point, which are in view), `CurveKeysView.swift` and `CurveKeys.swift` (the same two for the Curve Editor's dots and knobs), `ActionMenuItem.swift`,
  `TimeScale.swift` (the scale of seconds and the zoomed scroll view the ruler and the Curve Editor share),
  `TimelineCurveEditor.swift` (toggleable graph view, parameter picker, 2D key drag, draggable Bézier handles, `Smooth Tangents`, `Init Keys [0,1]`),
  `KeyMark.swift`, `KeyRow+Display.swift`
  (rows' and lanes' names on screen, what each track's keys hold; a track's own name is
  `Track.Name.title` in `Foldscape/Model/Track.swift`),
  `ViewportHUD.swift` (`CustomCameraBanner` and `KeyThumbnailPreviewCard`),
  `KeyChangeCache.swift` (tooltip lines and changed paths kept between redraws), `SettingMark.swift`
  (a row's tint and red dot; the rows' tags are in the `Inspector+…` files), `AppState+Timeline.swift` (cursor, playback, Quick Loops, Close Loop, Duplicate, Stretch, curve editing), `AppState+Keys.swift` (adding, deleting and moving single keys, easing, turns, length), `TimelineViewState.swift` (which lanes show, the Curve Editor switch, the hover preview), `ClockLayerView.swift` (the playing time, kept out
  of SwiftUI), `VideoRender.swift` (frame by frame, saves alongside), `MovieWriter.swift`, `VideoRenderDialog.swift`,
  `VideoRenderStrip.swift`, `AppState+VideoRender.swift`. The time estimate:
  `Foldscape/Model/ExportEstimate.swift` (which frames to try, the arithmetic) and
  `Foldscape/Renderer/ExportTrial.swift` (the trial render).
- Example clip: `docs/clips/fly-around.foldscape` (five keys, a quarter turn each, 8 s, the older
  box shape).
- Tests: `TimelineTests` (blending, easing, the smooth path, the file form, the playing clock, the moment lookups agreeing with the strip's list),
  `SceneAtCursorTests` (the kept scene and key at the cursor after every kind of change, and a view that read the kept scene still redrawn),
  `TimelineActionsTests` (Quick Loops, Close Loop, Duplicate Key, Stretch Keys to Length, Auto-Key OFF preview/commit/discard, Custom Camera playback override, Go to End),
  `CurveEditorTests` (cubic Bézier solver, legacy easing bit-identity, handle JSON omission/round-trip/clamping, `Smooth Tangents`, `Init Keys [0,1]`, `CurveParameter` catalog/unrolling, `AppState` 2D drag/handles/undo/Camera key persistence, and `--control` curve commands),
  `SceneDocumentTests` (where an edit goes), `TimelineUndoTests` (undo, selection, opening a file),
  `UndoDuringDragTests` (the real ruler and Curve Editor in unshown windows, mouse events sent to their keys views: after an undo mid-drag the rest of a key's, a Camera key's or a handle's drag moves nothing, the cursor stays and Redo stays; a key added, a control-channel edit and a file opened meanwhile all land; a ruler drag whose mouse-up is lost ends when the window loses the keyboard),
  `TrackTests` (the tracks), `LaneTests`, `FullTurnsTests`,
  `RulerZoomTests`, `RulerKeysTests` (the key under a point, the keys in a stretch, what a press, a drag and a vanished key report, the accessibility children), `CurveKeysTests` (the same for the Curve Editor's dots and knobs, and a double-click), `KeyChangesTests` (a key's tooltip lines and names), `SettingMarksTests` and
  `InspectorMarkTests` (what the inspector marks), `SectionKeysTests` (◀ ◆ ▶ on a tab),
  `InspectorCheckboxTests` (typing finishes before a cursor move), `TypingHandoffTests` (a key drag started while typing waits for the typed value), `VideoRenderTests` (frames, resume,
  stop and cancel, the folder), `VideoRenderPlanTests` (when the dialog asks to resume, replace or
  render on a nearly full disk), `MovieTests` (every codec, colors, timing), `ExportEstimateTests` (the
  time estimate's arithmetic), `GalleryTests` (the fly-around clip), `CameraMoveTests` (a wheel spin
  adds one key).

## Known limits

- **Editing a key costs more on a clip with many keys**: each edit makes three lists again
  from every key (the merged moments, the inspector's animated marks, the animated curve
  settings). About `40 ms` on a clip of 973 key times, `75 ms` at 1,000 key times with every
  track keyed and `0.3 s` at 5,000 (Release build); moving the cursor no longer grows with
  the keys. It is in [bugs.md](../bugs.md); the
  numbers are in [the measurements](../research/timeline-dense-keys.md).
- **With the Curve Editor zoomed far in on a clip with many keys, an edit samples the whole
  curve at full detail again**: at 1,000 key times with every track keyed and the graph at
  its deepest zoom, an edited key takes `0.16 s` (Release build) where it takes `0.08 s`
  with the whole clip in view. A key dragged there moves in steps that long.
- In the Curve Editor, a Shift-drag and an Option-drag of a key, ⌘Z with a key or a handle
  held, a pinch over the dots and VoiceOver on a dot have not been tried since the dots and
  knobs became one view ([hand checks](../hand-checks.md)).
- A pinch with the pointer over the ruler's keys, an Option-drag of a key, ⌘Z with a key
  held and VoiceOver on a key have not been tried since the keys became one view
  ([hand checks](../hand-checks.md)).
- An All keys mark, or a two-track lane's own mark (Shape, Light, Look), is drawn with the
  easing of the first track's key there, even when other tracks' keys at that time ease
  differently; open the lane to see each.
- With macOS set to always show scroll bars, the zoomed ruler's scroller may cover the bottom
  row (not tried).
- A key's tooltip compares lists item by item: removing the first of two extra lights lists the
  other light's settings as light 1's changes (lights have no ids yet). Colors say only
  "changed".
- Smooth camera: a looping clip whose last key repeats the first turns slightly at the seam (the
  curve's ends use the straight slope).
- Curve Editor: beside a key that lacks a fold plane, the played curve can start from another
  plane's offset, so it can step away from the held dot. A curve is named by a plane's place in
  the list ("Fold plane 2 offset"), so at a key whose planes were moved (Folds' arrows) it shows
  whichever mirror is second there; playback pairs the planes by direction, not by place.
  Between two keys with as many planes in a different order, the played curve steps halfway,
  where the blend changes from one key's order to the other's.
- Full turns: a shape spins only about the world's up axis, and only the Camera and Shape lanes
  take turns (not All keys). Between two differently tilted Placement keys, a key added inside a
  spin keeps its direction but the new stretches follow a slightly different path, since each turns
  the short way between its own ends.
- Iterations step one level at a time, so an animation between different counts shows detail
  popping in.
- Resume can't tell frames rendered by an older build of Foldscape from new ones. Frames are
  counted whatever the capitals of their names (`FRAME_00001.PNG`), as the usual Mac disk reads them. Replace counts
  another video's frames outside the stretch as this video's from then on (the question says so).
- Movies tagged with the sRGB curve may look slightly different in non-Apple players.
- Playback can't run during a final render (the render waits whenever the window previews).

- **Spline Curve Editor timing handles are per-track and clamped to `0…1`:** because keys hold whole tracks (`Blend.swift`), custom cubic Bézier handles reshape the timing of every setting on that track's segment and never overshoot beyond the key values. On a segment where the plotted parameter is flat (same value at both keys), handle knobs are hidden because easing timing does not move a constant value.
- With the inspector filtered and the cursor at a time before an extra light is added (on a key
  that doesn't have it), the Lights section is left as its heading and the Light Stack: the
  light that changes isn't in the scene there.

Not verified:

- Since the keys became one view (2027-01-01), checked on the built app with computer use: a
  click and a drag of a key and a click between keys (each with a real pointer and in the
  background), the tooltip, the hover preview, the right-click menu with **Full Turns to
  Next Key**, an easing chosen from it, a sideways scroll over the keys, and a key found and
  pressed as an accessibility element. Not seen on screen: a track's last key's menu without
  the turns item, a control-click, ⌘Z with a key held, and VoiceOver itself.
- The low-disk-space alert on a disk that is really full (hard to set up; remains in
  [hand-checks.md](../hand-checks.md); when it is asked is tested with a pretend amount of free
  space, `VideoRenderPlanTests`) and the too-big warning in the video dialog.
- Step 40a's pinch zoom can't be sent by computer use, nor sideways scrolling in the
  background (full-screen control scrolled the zoomed ruler sideways, 2027-01-01); the
  lanes' open state surviving a relaunch was seen once (Light reopened).
- Step 38d's right-click Full Turns menu and the hover lines weren't looked at on screen (the
  lines are tested). A played spin was checked by hand and works; nothing more was recorded.
- The size estimates aren't tested, nor how close the time estimate comes (only its arithmetic and
  the trial's frames, `ExportEstimateTests`; the comparison in Decisions was one-off).
- Step 57a's transport bar, contextual selected-key bar, active-only taller lanes, layered Quick
  Loops, Custom Camera banner, Auto-Key off state, and responsive `1440×930` / `1040×760` /
  `900×650` layouts were verified live by `agent via --control` + `capture-window`; mouse
  hover-dwell thumbnail preview timing and live orbiting during playback with Custom Camera on
  were checked by hand (`owner`, 2026-12-30); the feel of an Auto-Key OFF slider tweak, Add Key and
  Discard is not verified.
- The Curve Editor's missing-light fix (light session, 2026-12-20) was checked live by `agent via --control` + `capture-window`: a clip whose first key has no extra light and whose second has Light 1 at brightness 2 plots `Light 1 brightness` rising from 0 to 2, with the first key's dot dimmed.
- Step 57b's Spline Curve Editor toggle, empty state, `Init Keys [0,1]`, `4D Unfold` + `Smooth Tangents` Bézier handles, unrolled `Turntable 360°` yaw plot, exact Y-axis ticks, `Reset Handles` contextual button, and `1440×930` / `900×650` layouts were verified live by `agent via --control` + `capture-window`; interactive mouse feel for 2D key dragging (`Shift` axis lock / `Option` free snap), Bézier handle dragging, double-click key insert, and key context menu were checked by hand (`owner`, 2026-12-30).
- The Curve Editor's one view for dots and knobs (bug session, 2027-01-01) was checked on the built app with computer use: a dot selected through accessibility, a click between keys, a drag of a dot in time and value and its one undo step, a drag of a handle's knob, a double-click that adds a key, the right-click menu and an easing chosen from it, a dot's tooltip, the zoom buttons, and the 973-key clip drawn at fit and zoomed in. Not tried: Shift and Option during a drag, ⌘Z with the button held, a pinch over the dots, VoiceOver ([hand checks](../hand-checks.md)).

## Decisions

- **The strip's numbers stay typed boxes** (Step 73-1's walkthrough; recommended, owner OK'd,
  2026-12-28): Time, Length, and a key's Time and Turns are not number tiles. They
  sit in a one-line bar where a tile doesn't fit, and the ruler is already the drag. Not built
  either: the extras parked in [ideas.md](../ideas.md), "Timeline lanes, later", which are
  new features.
- **The scene at the cursor is kept, and the moment lookups skip the key comparison** (step
  68b-2; measured, not guessed). On a clip of 10 keys with every track keyed, at 2 events a
  second, the Debug build's main thread was busy `253 ms` per cursor move between keys and
  `251 ms` per change to a number on a key, the frames that draw the picture again after each
  event included; `71` and `98 ms` after. (At 5 a second the old build could not keep up; a
  release build there: `60` and `84 ms` before, `51` and `58 ms` after.) Before,
  `Timeline.moments(in:)` was 60–74 % of that time and `AppState.scene` 40–49 % (the two
  overlap), and the strip's key menus about a fifth of a change on a key. What is left is
  mostly SwiftUI's own layout and the picture being drawn again (`ViewportRenderer.draw`,
  18 %). Still above 5 % and left: the strip redraws its marks at every edit on a key (8 %; it
  reads the keys' scenes to tell a filled mark from a hollow one), and the cheap moments list
  (8–10 %, spread over a dozen callers of under 3 % each). Measured and left alone, each under
  5 %: the Mixer and Timeline menus rebuilding, a mark's hover text (`changeSummary`), the
  inspector's marks, the two `KeyChangeCache`s, and the lights' camera turns in a blend. A
  sort-free build of the moments list was tried and gained nothing.
  Kept values are cleared in the `didSet` of what they are made from, not compared with it:
  comparing a timeline costs more than the blend it would save.

- **On a clip with many keys, work that follows the number of keys is done once per timeline
  or for one key** (bug session, 2027-01-01; measured before and after on a 973-key-time
  clip and on 10 to 5,000 key times: [the dense-timeline
  measurements](../research/timeline-dense-keys.md)). A cursor move on that clip went from
  `618` to `128 ms` (Release). Three choices a later change could undo by mistake: a key's
  tooltip text is given to `.help` only for the key under the pointer (given to every mark it
  was 38 % of a redraw; the tooltip still comes up, checked with a real pointer), which also
  leaves the other keys without the help text VoiceOver reads until the second session
  (recommended, owner OK'd, 2027-01-01); `KeyChangeCache` has no fixed limit: it drops the pairs
  that are no longer neighbours once it holds more lists than the clip has keys (emptied past 500 lists it forgot most of a long clip
  within one redraw); and what is kept in `AppState` is cleared in the timeline's `didSet`,
  the inspector's animated marks being kept against `timelineChanges`, a count of its writes,
  for the reason above: comparing two timelines costs more than it saves.

- **The edit rules are model code (`SceneDocument`), testable without the window or an undo
  manager.** Lanes (Batch 4) rewrite where an edit at a time goes and how keys are kept; with the
  rules in the model, that work changes tested code, not the window's. Cursor, playback and undo
  grouping stay in `AppState`: they are the window's, and so is pausing instead of writing a camera
  set while playing. The live scene, mixer, timeline and camera slots stay four
  observed properties there, each written only when it changes, so a view that reads only the
  timeline doesn't redraw at every slider step (steps 35, 56).

- **In the file: `timeline` beside `scene` and `mixer`, not written when empty.** The timeline
  holds `length`, `cameraPath` and `tracks`, each track's keys under its name with `id`, `time`,
  `easing`, `turns` (only when not 0, step 38d), `inHandle` / `outHandle` (only when non-nil and active, step 57b) and `settings` (only that track's, named as in the scene's JSON); a track with no keys
  isn't written. A file with keys says version 2, since a version 1 reader would drop the tracks
  without a word; a file without keys stays version 1, so older Foldscapes still open presets and
  pictures. An easing, camera path or track this version doesn't know reads as Steady, Smooth or
  nothing, and a damaged key is left out, the other keys loading; a timeline that won't decode at all is
  left out whole. Either way the window says so and Save asks where
  ([Files and presets](files-and-presets.md)).
- **Eight tracks, five lanes later; a key holds its whole track.** Keys holding single settings
  would mean rewriting every blend rule setting by setting; whole-part keys keep the rules as they
  are. The track list is data (`TrackSetting.all`), so the comparisons, hover lists and mixer
  weights of steps 38–39 read the same list, and `TrackTests` fails for a setting in no track. The
  design and the alternatives: [research/timeline-lanes.md](../research/timeline-lanes.md)
  (step 37a).
- **An edit keys only the tracks it changes** (as Blender's "Only Insert Available"), compared
  setting by setting with the scene at the cursor; a track with no keys takes the edit in the live
  scene rather than gaining a first key, so a timeline of camera keys alone leaves the colors free.
  A new key takes the mark's easing where there is a mark (else the mark's shape could change on
  its own), otherwise its track's previous key's, as FilmCraft does. Any edit that adds a key is an
  undo step, a camera move included; before, a camera move was one only between marks, so a Camera
  key added on a Shape-only mark couldn't be undone (step 37b).
- **A cursor near a mark shows and edits that mark; playback doesn't snap.** The cursor already
  counted as on a key within half a gap (the filled ◆, Delete Key), and an edit changed that key,
  but started from the blend at the exact cursor: with keys at 0 s (Hold) and 1 s and the cursor
  at 0.995 s, a Roughness change wrote the 0 s key's colors into the 1 s key. Snapping only the
  paused picture and edits keeps playback, videos and the docs pictures exactly as before; the
  price is that a paused cursor up to 0.01 s off a key shows the key rather than the blend there
  (step 40d's bug fix).
- **Moving the cursor sends a half-typed number first, and commits anything still being
  dragged.** A typed value and a light or fractal drag belong to the key at the cursor where they
  were made; Previous Key, Next Key, Go to Start, a click on a key, a scrub, Play and a key's
  right-click menu used to move on first, so they landed in the key at the new cursor. All of them
  go through `FileMenu.afterEditing`, and `AppState.currentTime` commits a moving light and
  placement as it already did a moving camera (step 40d's bug fix).
- **The strip: fixed-height transport bar + fixed-height contextual key bar, active-only taller lanes by default** (revised in step 57a from step 38a's permanently greyed-out bar and always-shown empty lanes). Both bars stay fixed height (`26 pt` + `24 pt`, using horizontal `ViewThatFits` variants instead of wrapping) so selecting/deselecting a key or narrowing the window never resizes the viewport or restarts accumulation. Empty lanes are hidden by default (with a `+` menu on `All keys` to key any hidden lane or toggle **Show Empty Lanes**), raising row height from `18 pt` to `24 pt` for easier hit targets while keeping typical 1–2 lane clips shorter.
- **Composable per-track Quick Loops** (step 57a). `Turntable 360°`, `4D Unfold 0°→360°`, and `Color Flow 0→1` each replace only their own track (`camera`, `shape`, `surface`), so all three can be layered together cleanly in three clicks without wiping each other out; `A↔B Ping-Pong` animates active Mixer tracks and resets Mix to A.
- **Explicit Auto-Key with transient unkeyed preview** (step 57a, revisiting step 36's parked safe override). Auto-Key starts on to preserve direct keyframing; turning it off lets edits to keyed tracks between keys preview live at the cursor (`AppState.unkeyedPreview`) without inserting accidental keys or dirtying `hasUnsavedChanges`, committing on **Add Key** or discarding cleanly on scrub/Play/Discard.
- **Custom Camera overrides `shownScene.camera` only** (step 57a). Keeping the free preview camera purely in `AppState` (`usesCustomCamera`, `customCamera`, `movingCamera` bypassed from `scene`) lets viewport drags/scrolls run at full frame rate during playback without pausing, without touching Camera keys or `hasUnsavedChanges`, and without affecting exported videos (`VideoRender` reads `timeline` directly).
- **In-place Spline Curve Editor with whole-track `[0, 1]` cubic Bézier handles** (step 57b). Swapping the key-lanes area for a `176 pt` curve editor (`20 pt` time ruler + `156 pt` plot height) inside the Timeline strip preserves viewport height on compact windows while sharing ruler zoom and `PlaybackCursor`. Storing optional `inHandle` / `outHandle` clamped to `0…1` directly on `Track.Key` (omitted from JSON when `nil` or on first/last/Hold boundaries) keeps `Blend.swift` untouched, existing files byte-identical, and every blended scene safely clamped; `Smooth Tangents` uses Fritsch–Butland monotone slopes (`dx = 1/3`, `dy = (1/3) · m/s`) which always land inside `0…1` without overshoot; `Init Keys [0,1]` adds missing `0 s` and `Length` keys using current values so middle keys and existing work are preserved (owner OK'd 2026-12-19).
- **The ruler and the Curve Editor share one time scale** (step 73-4). The Curve Editor was built with a copy of the ruler's scale, tick loop, snapping, scrolling and zoom buttons, and the copies had begun to drift: the minor ticks were at 40 % opacity on the ruler and 35 % in the Curve Editor. Both now draw from `TimeScale` and `TimeScroll`, with the ruler's 40 %; a change to how time is laid out is made once. The Curve Editor's handles are placed once for their stems and their knobs (`handlePlaces`).
- **Hover key thumbnails render as a non-interactive viewport overlay** (step 57a). Using an `.allowsHitTesting(false)` overlay card (`KeyThumbnailPreviewCard`) directly over `MetalViewport` after a 220 ms hover dwell avoids macOS `NSPopover` focus-stealing/click-eating and `ScrollView` clipping while reusing `ThumbnailRenderer`'s draft-first cache.
- **The key controls act on the selected key, not on every key at the cursor.** A lane's key
  is selected by clicking it; anything else that moves the cursor selects the All keys row, so
  Previous Key then Delete Key still removes the whole moment as before. Folding the lanes drops
  the selection, so a hidden row's key is never the one deleted (step 38a).
- **A key's tooltip compares the keys' saved form,** not the model's fields one by one: a setting
  added later is compared with no new code, and `KeyChangesTests.everySavedValueHasAName` fails
  until it has a name in `SettingName.all`. The lists are cached by the strip: worked out at every
  redraw they cost 15 ms for 60 marks, at mouse rate while scrubbing (step 38b).
- **Inspector marks: a tint for the selected key, a red dot for the clip, marks on headings too.**
  The red dot is Live's mark for an automated control, chosen over Blender's row colors as
  simpler (step 36). The tint follows the selected key, as the key controls do, so it never
  disagrees with what Delete Key acts on. Headings carry their rows' marks, open or closed: a
  closed section's open state is a remembered preference, so a key doesn't open it. Rows are
  tagged by hand with `SettingName` paths rather than derived from key paths: Swift can't turn a
  key path into the saved name, and the Lights track saves the sun's values by names of their own
  (`sunAzimuth`); `InspectorMarkTests` catches a missing or misspelled tag (step 38c).
- **Full turns are a number on the key that starts the stretch, about the world's up axis for the
  shape.** It replaces the old way to a perfect spin, four evenly spaced Steady keys turned 0°,
  120°, −120°, 0° (two keys always go the short way, so 0° to 360° didn't move). A number beat a
  Spin button that writes keys (step 36). Up rather than the shape's own
  axis: it is the axis the camera orbits, and a tilted shape keeps its tilt like a record on a
  turntable; a per-key axis choice was offered and not taken. All keys has no Turns, since it
  would mean both the camera and the shape. Saved only when not 0, so files and video folders
  without turns stay as they were. A key added inside a spin shares the turns rather than leaving
  them all on the first stretch, which would spin double speed then stop (step 38d).
- **Lanes open into tracks; empty tracks are shown, dimmed** (step 40a). The design allowed
  hiding them (research, "The design", 4), but a lane has at most two tracks, so hiding saves a
  row at most and would make a + vanish. Camera and Surface hold one track each and don't open.
  A track row's key is a selection of its own, so the key controls never act on a track row the
  owner can't see.
- **The Curve Editor's dots and knobs are one AppKit view too, and its curve is sampled by
  what the graph can show** (bug session, 2027-01-01, the third). The profile came before
  the fix and changed it: the time was not the views themselves but each dot's right-click
  menu, built with the dot at every redraw (70 % of a cursor move onto a key), and the curve
  sampled afresh at every edit. Where two dots' click targets overlap, the one nearest the
  pointer is pressed (before, the later key's view lay on top). The sample spacing is three
  points of the graph: the curve is a 2-point line, and the 36 steps a segment had are about
  3 points apart on a ten-key clip at the window's usual width, so a clip that looked right
  looks the same. Sampling only the stretch in view was not done: the value scale is fitted
  to the samples, and it would shift as the graph scrolled. What that leaves is under Known
  limits.
- **The ruler's keys are one AppKit view, not a SwiftUI view each** (bug session, 2027-01-01).
  With a view per key, SwiftUI built, laid out and (with an accessibility client attached)
  described every key at every redraw, so a cursor move cost more with every key
  ([the measurements](../research/timeline-dense-keys.md)). A SwiftUI `Canvas` would have
  fixed the drawing but not the rest: SwiftUI has no way to give a key's accessibility
  element or menu only when asked, and AppKit asks a view for each (the tooltip is still
  SwiftUI's, its text set for the key the view reports the pointer on). Two things
  follow. Where two keys' click targets overlap, the key nearest the pointer is the one
  pressed (before, the later key's view lay on top). And the "Time ruler" is the view
  itself, a group with no press: as a child element of its own (tried first) a client's
  click between keys pressed it and the cursor stayed, where a real click knows where it
  landed. The cursor's tenth-of-a-second moves are actions on it, not an adjustable value.
  What a key or the view tells the ruler when it goes mid-press is sent after SwiftUI's
  update, when the ruler's state may be written.
- **Ruler zoom: buttons as well as a pinch, up to 1000 points a second** (step 40a). Buttons are
  easy to find and can be driven by background computer use; a pinch can't. The cap puts two keys
  at `Timeline.minimumGap` 20 points apart; 200 points a second hardly zoomed a short clip in a
  wide window. Playback is followed four times a second by turning the page, not every frame,
  which would change what SwiftUI watches at frame rate (`rendering.md`).
- **A moved lane key joins a key of another lane within one gap.** Otherwise two All keys marks
  could sit closer than `minimumGap`, and moving one would then be refused (step 38a).
- **Hollow means nothing moves on the way to the key:** equal to the track's key before, compared
  as whole isolated key scenes (only the track's own settings differ between them), and the key
  before adds no turns (step 38d); easing isn't compared (a key equal to the one before leaves its stretch
  still whatever the easing). A track's first key always counts as a change (step 38a).
- **Old timelines convert to the fewest keys that play the same.** Keys equal to both neighbours
  are dropped, so the fly-around clip becomes five Camera keys and one key in each other track; the
  first and last key of a track that changes are never dropped (that could turn a three-key smooth
  path into a straight two-key one); a track that never changes keeps only its first. Light ids were left for later: a missing id can come from the light's
  place in the list, so no file change waits on it (step 37a).
- **Keys are kept at least 0.02 s apart (`Timeline.minimumGap`), also on loading.** Two keys at one
  time would divide by zero on the smooth camera path (step 12d). On loading, a key this pushes past
  3600 s is dropped and reported, and a key whose `id` repeats an earlier key's gets a new one, the
  same on every load. A key added with no room a gap
  away (a key at 9.985 s on a 10 s clip, Add Key at 10 s) joins its neighbour's key instead.
- **Per-frame noise, offset `n × 65536`.** Chosen by eye from two clips of the fly-around (960 × 600,
  128 samples), one with the grain fixed to the screen and one changing every frame. Their ProRes
  files were the same size, so changing grain cost no bit rate there. 65536 is more samples than
  any frame can have, so no two frames share random numbers. It goes in through the final render's
  existing random offset: no shader change (step 14a).
- **Resume compares the timeline as a file gives it back (`VideoFolder.asSaved`).** Loading clamps
  and fills in defaults, so the timeline in memory would not equal its own saved copy. Key ids are
  part of the comparison: a timeline rebuilt with new keys is another video even if it looks the
  same (step 14a). Of the live scene only the settings of tracks with no keys are compared
  (`Timeline.untracked`): none once every track has keys, so folders written before step 37a,
  which saved the first frame's scene there, still match (step 37a).
- **The renderer never sees the timeline.** `VideoRender` sits in the interface layer, asks a frozen
  copy of the timeline for the scene at `n ÷ rate`, and hands each scene to an ordinary final
  render (step 14a).
- **H.264 gets 8-bit frames; HEVC 10-bit and ProRes get 16-bit ones**
  (`VideoRenderSettings.Format.frameFormat`), the same frames a PNG 16-bit sequence writes. 8-bit
  HEVC was left out: H.264 is the "plays anywhere" choice, and HEVC's point here is 10 bits
  (step 14b).
- **Constant quality, no choice in the dialog; H.264 0.85, HEVC 0.75.** The two encoders' scales
  differ: these two leave the same error (about 1.7/255, fly-around at 128 samples). HEVC at 0.85
  spent twice the bytes for 1.1/255. At equal error HEVC was only about 15 % smaller
  (step 14b).
- **Size limits are measured, and checked before `AVAssetWriterInput` is made.** H.264 refused 4112
  wide (4096 × 4096 works); HEVC took 8704 (8192, its standard's 8K, is the limit used); ProRes
  took 11520. Past the limit AVFoundation raises an Objective-C exception, which Swift can't catch,
  so `MovieWriter` asks `canApply(outputSettings:)` first and the dialog refuses earlier still
  (step 14b).
- **The movie's session ends at `frames ÷ rate`,** so the last frame lasts a whole frame and a
  one-frame movie works (step 14b).
- **Estimates come from measurements on the fly-around clip.** Movies: H.264 and HEVC about 0.18
  bytes per pixel per frame at 128 samples and twice that below 128 (grain compresses badly), ProRes
  about 1.1 either way (640 × 360, step 14b). PNG frames measured 1.7 bytes per pixel (960 × 540,
  256 samples, step 14a), so the dialog's "up to" figure is a safe upper bound.
- **A video's time is estimated from eight frames spread over the stretch,** not from the view at
  the cursor: along a clip that flies in a frame's cost rose elevenfold, and the trial over eight
  frames came within 5 % of 32 frames rendered in full. Saves and movie making are constants per
  megapixel (8-bit frames 0.03 s, 16-bit 0.07 s; H.264 0.011, HEVC 0.017, ProRes 0.019 s, all counted as
  0.02), measured on HD frames (export timing a).
- **Up to three frames are written while the next renders** (`VideoRender.savesAtOnce`). Saving
  a frame is CPU work (PNG compression), rendering is GPU work, so they hardly slow each other.
  More than one save at once matters where a save outlasts a render: a 4K 16-bit frame at 4
  samples saved in 0.5 s and rendered in 0.38 s, and one save at a time left that clip at 10.7 s
  against 6.9 s with three. Two came within 3 % of three; three was kept for Macs with slower
  cores. A queue without a limit wouldn't finish sooner (the slower side sets the pace) and would
  hold every waiting frame in memory: at most three keeps it to about 450 MB at 4K 16-bit (the
  GPU's picture and the CPU's copy of each, plus the next frame's picture waiting for a slot). (export timing b)
- **Each save counts itself and notes its error when it ends,** not when the task group is next
  asked: the group is asked only once three saves are queued, so a failed save was seen three
  frames late, minutes at high samples, and the strip's frame count lagged by three. (export
  timing b)
- **"Draft" means below 32 samples or half size.** The line was at 128 until the default became 32;
  it moved so the default isn't called a draft. The movie size estimate still doubles below 128:
  that is a measurement, not the draft rule (step 16).
- **A mouse wheel commits the camera after 0.25 s of stillness.** A wheel has no gesture phases, so
  every click used to commit: the inspector laid out per click and, between keys, the first click
  added a key. Any camera move or commit cancels the wait, so a whole spin is one write and one
  key. Trackpad scrolls and pinches still end on their phases (step 20d).
- **The fly-around clip stores the older box shape.** When the default shape became the
  dodecahedron, the clip (which had no shape of its own) would have flown through it instead of
  around something (step 17b).
- **◀ ◆ ▶ on every section heading, only while its track has keys** (step 40b, after
  Premiere's and After Effects' key navigator, put on headings rather than every row as the
  design said, since a key holds its whole track). Hidden for a track without keys, so the
  repeated arrows on the Shape track's sections appear only once the shape is animated, and the
  headings show at a glance which tracks move. A filled ◆ does nothing: After Effects deletes the
  key there, but one misclick would lose a key, and Delete Key already does it (owner,
  2026-12-05). A jump selects the track's key and opens a closed two-track lane, since that lane's
  mark stands for both tracks' keys and Delete Key would remove the other one too (found in
  review).
- **"Only animated" keeps the tabs, with a red dot on each animated tab** (owner chose it over
  one list across tabs, as After Effects' U, 2026-12-05). Sections with something animated open
  while filtering without changing their remembered open state; Reset is hidden then, since it
  would also reset the rows hidden. The switch is a viewing choice, off at launch so the inspector
  never opens looking half empty, and has no effect while nothing changes.
- **Movies are tagged with the sRGB curve, not Rec. 709.** Read back color-managed, as QuickTime
  does, greys and colors match the PNGs within 3 (ProRes) or 5 (H.264, HEVC); tagging Rec. 709
  failed that check.
- **The trial's time estimate beat the view at the cursor.** On a clip flying in from twice to a
  quarter of the default distance (0.18 s per HD frame at the start, 1.99 s at the end, 32 samples),
  the old guess would have been 0.37 × the real time; the trial predicted 1.03 ×.
- **A stretch never quietly shortens a kept video's movie or thins its frames** (recommended,
  owner OK'd, 2026-12-26). After a whole render with Keep frames, a movie of seconds 2 to 4 to the
  same path counted as the same video: Resume replaced the long movie with the short one, and
  with Keep frames off the stretch's frames were deleted from the kept set. Now frames outside
  the stretch are the sign (`VideoRenderPlan.replacesALongerMovie`; the folder's record doesn't
  hold the stretch): the dialog's question says what the movie will hold, the control channel's
  `resume` is refused, and the stretch's frames stay. Rejected for now: re-rendering a stretch
  and remaking the whole movie from all the frames, a feature of its own.
