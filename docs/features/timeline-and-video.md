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

**Animate** mode (⌃⌘3) shows the standalone Timeline strip under the picture; View → Show / Hide Timeline (⌃⌘T) toggles it in any mode independently of the Mixer. Every control: [controls.md, Mixer and timeline strip](../controls.md#mixer-and-timeline-strip)
and [Timeline menu](../controls.md#timeline).

- **Add Key** (⌥⌘K) stores the scene as it is, camera included, at the cursor, as a key in every
  track. On a mark where only some tracks have a key, it adds keys to the others. Click or drag on
  the ruler to move the cursor (it snaps to keys), then change the scene or orbit: a key is added
  there by itself, in that setting's track only. A note on the picture says so:
  `Not on a key · editing an animated part adds a key at 2.4 s`.
- **An edit keys only its own track.** Orbiting adds or changes a Camera key and nothing else;
  changing a plane color, a Surface key. On a key of that track the edit changes the key; between its
  keys (or before the first, after the last) it adds one; in a track with no keys it changes the
  scene everywhere, as without a timeline. So the camera can move on one schedule while the colors
  change on another.
- **Rows of keys** under the ruler. **All keys** has a mark wherever any track has a key, standing
  for every track's key at that time. Then one row per **lane**: Camera; Shape (placement and
  shape); Surface (color and finish); Light (sun, extra lights, sky, fog and ground); Look (lens and
  post). A lane's mark stands for its own tracks' keys only. A lane with no keys is dimmed; its **+**
  keys just that lane at the cursor, and right-clicking its name offers **Clear *name* Lane** (e.g. Clear Shape Lane; grayed out while playing or while the lane has no keys). The arrow
  beside All keys folds the lanes away for a bigger picture.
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
- **Key marks:** click one to select it (it takes the accent color); the key time, easing and Delete Key controls act on
  it, so a selected Surface key changes only Surface. Drag one to retime it (it snaps to half
  seconds, the cursor and, on a lane or track row, other keys; Option places it freely). A lane's or track's key can pass
  other rows' keys but never its neighbour in the same row. Right-click for its easing and Delete
  Key. The mark's shape is its **easing**: a diamond for Steady (through the key at an even speed),
  an hourglass for Ease (slows to a stop at the key), a circle for Hold (stays as this key until
  the next, then jumps). A **hollow** mark changes nothing from its track's key before.
- **Full turns.** With a Camera or Shape lane's key selected, **Turns** (a box with arrows, or
  right-click → Full Turns to Next Key) adds whole turns on the way to the next key: a Camera key
  orbits, a Shape key spins the shape about the world's up axis through its middle, keeping its
  tilt. Two keys holding the same view with Turns 1 and Steady easing make one perfect spin;
  negative turns go the other way (positive is anticlockwise seen from above), up to 20 either way;
  the menu offers −2 to +3. The turns belong to the Camera or Placement key and run to that
  track's next key (on the Shape lane, the next Placement key, which may not be the lane's next
  mark). The box is greyed out on All keys, on the other lanes, while playing, and where there is
  no such key or no later one (a Shape mark keying only the fractal, a track's last key). With Hold
  easing the turns don't show (the key holds until the jump). A key added inside a spin shares the
  turns so the motion stays as it was; deleting a middle key passes its turns to the key before,
  deleting the first drops them, and deleting the last drops the spin into it (the new last key
  gets 0 turns). The
  hover list says `Then +1 full turn to the next key` on the key and `+1 full turn on the way
  here` on the next, which is drawn solid even when its values match; the next key also gets the
  tint, as the key where the spin arrives.
- **Hover a key mark** to see what it changes against its track's key before, one line each:
  `Distance 5.6 → 3.36`, `Yaw -126° → -66°`. On a lane of two tracks or on All keys, each
  track's lines come under its name (`Shape:`), and tracks whose first key it is are named on one
  line (`First key: Placement, Shape`; on All keys where every track starts, `First key of every
  track`; on a one-track lane, `First key: where this track starts`).
  A color says only `Plane 3 color changed`. Past eight lines the list ends `and 5 more`.
- **Marks in the inspector.** A red dot left of a row means its setting changes somewhere in the
  clip (between two keys of its track; a track with one key changes nothing). While the cursor is
  on a key, the rows that key changes against its track's key before are tinted: a lane's key
  tints only its lane's rows, an All keys key every track's, a first key nothing; nothing is
  tinted while playing. A section heading carries the marks of everything in it, so a mark on a
  closed section, another light or a coloring not shown still shows. A vector's rows are marked
  axis by axis (`Position y`). Clicking a lane's key opens that lane's inspector tab (Look opens
  Camera); clicking an All keys key leaves the tab as it is.
- **◀ ◆ ▶ on a section heading** step through that section's track: ◀ and ▶ move the cursor to
  its key before or after (greyed out where there is none, and while playing), and the key is
  selected in the strip, so the tint and Delete Key, easing and Turns act on that track alone. If
  the track is one of a closed lane's two (Placement and Shape, Lights and Sky, Lens and Post),
  the lane opens first; with the lanes folded away the All keys mark is selected, which acts on
  every track there. ◆ is filled while the cursor is on one of the track's keys; hollow, a click
  adds a key to that track at the cursor (`Add Sky Key` in Undo), greyed out while playing or
  where no key can be added. A filled ◆ does nothing. The
  three show only while the track has keys, so on the Shape tab every Shape-track heading
  (Fractal, Base Shape, Fold Planes, the transforms) steps through the same keys.
- **Only the animated settings.** The filter button at the right of the inspector's tabs (or View
  → Show Only Animated Settings) shows only the rows with a red dot. A section with nothing
  animated goes, one with something animated shows open even if it was closed (and is closed
  again after), notes and button rows go, and a tab with nothing animated says `Nothing on this
  tab changes in the clip.` The Lights section shows one light's rows at a time, so when the
  picked light doesn't change but another does, it switches to that one. A red dot on a tab's icon
  says something on it changes. The switch is
  greyed out while nothing changes, and it is off at each launch.
- **Play** (Space or ⌥Space) plays from the cursor in real time (from the beginning when the cursor is at the end). **Loop** (on by default) starts
  again at the end. **Smooth camera** (on by default) flows the camera through the keys on a curve;
  off, it goes straight from key to key and turns at each. **Length** is how long the animation
  runs.
- **File → Render Video… (⇧⌘R)**, greyed out with no keys or while a render runs, opens the video
  dialog ([controls.md, Render Video](../controls.md#render-video)): **Size** (HD by default),
  **Draft: half size**, **Frame rate** (30 by default), **Samples** (32 by default; below 32 or at half
  size it's a draft), **Seconds** from and to, **Format**, and for movies **Keep frames**. Its estimate
  line shows the size, frame count, time and disk space. The time reads "measuring time…" for a
  moment while it times up to eight frames spread over the chosen seconds. When the seconds, frame
  rate or shape change it times them again, and the old time stays until the new one is ready.
- **Render…** asks for a folder (a PNG sequence) or a movie file. A movie's frames go in a folder
  beside it, named after it: `clip.mp4` → `clip frames/`. The strip at the top of the picture shows
  `Video 960 × 540 · 27 of 60 frames done · 128 / 256 samples · 49 s left`, with **Stop After Frame**
  and **Stop Now**.
- **To resume,** render the same video into the same folder (or to the same movie name). The dialog
  asks: Resume (only the missing frames) or Render All Again. With every frame already there, a
  movie offers Make Movie (straight to making the movie) and a PNG sequence only Render All Again or
  Cancel. Frames of a different video ask before Replace; too little disk space asks before Render
  Anyway.

The timeline is saved in the scene file and undoable: a key edit, Add, Delete or Move Key, easing,
length and the camera path. As everywhere, cameras aren't undone: undo puts the keys back but each
key keeps the camera it has now, except a key that comes back (undoing Delete) brings its own.
Opening a file brings every key's saved camera, even when it is the file already open (orbiting on a
key, then reopening and answering Don't Save, gives the saved view back). The cursor, playing and Loop are viewing choices, not saved. Video settings are remembered while the app
runs, not saved.

## How it works

**Tracks.** Which settings each track holds is one list in the model, `TrackSetting.all`: whole
parts (`camera`, `fractal`, `material`, …) except the lighting, which two tracks share: the sun and
extra lights are Lights; the sky, halo, bounces and fog, with the ground, are Sky. A key holds its whole
track, so each track blends with the existing rules, which work on whole parts. A track with no keys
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
whole turns that bring its short way closest to its share. Removing a middle key adds its turns to the key
before (`Track.removeKey`); removing the first drops them; and a track's last key always has 0, so
removing the last drops the spin into it. The inspector's red dot and tint
count a spin (`Timeline.turnedPaths`): Yaw, or Turn about y, or all three of a tilted shape's
angles, since a spin about up moves every angle then.

**Rows and the selected key.** The strip's rows of keys are `KeyRow`s (in the model): All keys,
a lane (`Lane`) or one track of an opened lane, each standing for a list of tracks. Lanes and rows
are display only: they are never saved. `KeyRow.shown` lists the rows from whether the lanes show
and which are open (`AppState.keyRows`). Which row's key is selected is a viewing choice in
`AppState` (`selectedRow`): set by clicking a row's mark, kept while the cursor stays on it (a drag
carries it along), and dropped when the cursor moves away, when its key goes, or when its row is
hidden by folding the lanes or closing its lane (`selectedKeyRow`). With no row selected the key
controls act on the All keys row. Every key edit in `AppState` takes the row it acts on.

**Ruler zoom.** The ruler's rows sit in a horizontal scroll view drawn `zoom` times the visible
width. The zoom is local view state of the strip, not `AppState`: a pinch changes it at gesture
rate. After a zoom the scroll offset is set so the time at an anchor stays put
(`TimelineRuler.offset(keeping:…)`): the pinch's starting point, else the cursor if in view, else
the middle. The ticks are drawn only for the stretch in view, and the cursor is a narrow layer that
moves, since a ruler at 1000 points a second can be wider than one layer may be drawn.

**What a key changes** (its tooltip). The two keys' settings are turned into their saved form
(the JSON a key is written as) and compared value by value, so a setting added to the model is
compared without a line of new code (until it is named it shows as its saved path, `fractal.foo
changed`, at the end of the list). Each value's on-screen name, unit and order come from one
table, `SettingName.all` (`camera.yaw` → "Yaw", degrees; `lights[1].brightness` → "Light 2
brightness"); a list of numbers is one value, shown per axis (`Turn about y`) or, for a color or a fold plane's direction,
as "changed"; a list of items (lights, fold planes) also gives its length (`Extra lights 1 → 2`).
Numbers are rounded as the inspector shows them, and a change that rounds away is left out
("Changes too small to show" if nothing is left). The strip keeps each key's list between
redraws (`KeyChangeCache`, by the two keys' ids, checked against their settings).

**The inspector's marks** use the same comparison without the rounding: `changedPaths` lists the
saved paths that differ between two keys, a list of numbers per item (`placement.position[1]`), and
`SettingMarks` holds two sets of them, what the selected key changes and what changes anywhere in
the clip. Each inspector row is tagged with the paths it shows (`.marked("camera.yaw")`, a light's
row with its index, a section heading with the starts of its rows' paths), and is marked when a
path in the set is that path or under it (`material.dark` covers `material.dark[1]`). `Inspector`
works the sets out at each redraw from its own `KeyChangeCache` and passes them down through the
environment (`SettingMark`).

**Inspector navigation** (step 40b). A section's track comes from the paths its heading is
marked with (`Track.Name.holding`, each path's first name looked up in `TrackSetting.all` by
`TrackSetting.track(of:)`; `InspectorMarkTests.everySectionBelongsToOneTrack` checks every
section names one). `SectionKeys` draws the ◀ ◆ ▶ from that track's key times; a jump is
`AppState.goToKey(of:forward:)`, which uses `Timeline.previousKeyTime(before:in:)` /
`nextKeyTime(after:in:)` and selects the row standing for the track (`KeyRow.showing`), opening a
closed two-track lane first. The filter is `AppState.showsOnlyAnimated`, in effect only while
`Timeline.animatesAnything` (`filtersInspector`). It reaches the rows through the environment:
`SettingMark` hides a marked row that isn't animated, and turns `hidesUnmarkedRows` off for what
an animated one holds; `InspectorRow` hides every other labelled row while it is on;
`InspectorSection` hides or opens whole sections. Bare views that aren't rows, like the light
picker, stay.

**Where an edit goes.** `SceneDocument` (in the model) holds the live scene, the mixer and the
timeline, and decides what an edit at the cursor does. It compares the edited scene with the scene
there, setting by setting (`TrackSetting.all`), and only the tracks that differ take the edit: a
track with a key at the cursor changes it, a track with keys elsewhere gets a new key there, a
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
and stores the live scene, mixer and timeline as observed properties (Decisions). A camera set
while playing (worked out from the cursor's scene, not the playing picture) only pauses; other
edits pause, then apply. A camera set (orbiting, the Camera tab) is not undone, except when it
adds a key (`SceneDocument.addsKey`): then it is an undo step, "Add Key".

**The picture at a time.** Each track on its own: before its first key it is that key, after its
last the last, and between two keys their blend: the same rules as the [Mixer](mixer.md), plus the parts the mixer
leaves alone: the camera (distance on a log scale, the turn the short way round), the fractal's
placement (position straight, the turn as one rotation, size on a log scale), lens and post (the
tone map switches halfway). A light that follows the camera at one key and not the next takes the
camera's turn from the Camera track (or the live camera's while that track has no keys). Easing only
reshapes how fast the blend runs: smoothstep with Ease at both keys, a quadratic with Ease at one,
and Hold waits for the next key. Like the mixer, this all happens on the CPU; the renderer gets one
ordinary scene ([how-it-works.md, Mixer and timeline](../how-it-works.md#mixer-and-timeline)).

**The smooth camera** is a monotone cubic (Fritsch and Carlson's, as in PCHIP) through every
Camera key's camera, value by value: target, distance (on a log scale), yaw, pitch and field of view. Between two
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
Touching an inspector slider, a menu or strip edit, or a camera move pauses playback at the shown
frame first, and starting a final render pauses it too.

**A video** renders one [final render](final-render.md) per frame. Frame `n` shows the timeline at
`n ÷ frame rate` seconds, never the playback clock, so an 8-second video at 30 frames a second is
frames 0 to 239 and the last is 1/30 s before the end (a looping clip doesn't show its first picture
twice). Frame `n`'s random numbers start at sample `n × 65536`: the grain changes from frame to frame
(chosen by eye over grain fixed to the screen) and still repeats exactly.

**Frames first, always.** Each frame is written as `frame_00012.partial.png` and renamed when whole,
so a frame file that exists is complete, even after a crash. Frame numbers count from the timeline's
start, so a re-rendered stretch slots in. The folder also holds `video.foldscape` (the timeline and
the live scene, an ordinary scene file) and `video-render.json` (size, frame rate, samples, format, noise rule). Resume
compares both with the video about to render: the same means its finished frames are kept. Because
the noise depends only on pixel, sample and frame, a resumed video is identical to one rendered in
one go.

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
folder stays, and keeps the folder.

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

- Model: `Foldscape/Model/SceneDocument.swift` (where an edit goes, what undo puts back),
  `SettingName.swift` (every saved value's on-screen name), `KeyChanges.swift` (what a key
  changes, a mark's tooltip lines, the changed paths), `SettingMarks.swift` (what the inspector
  marks),
  `Lane.swift` (which tracks each lane shows), `KeyRow.swift` (the strip's rows and the tracks
  each stands for),
  `Timeline.swift` (tracks, moments, easing, the picture at a time, previous and next key, the file
  form), `Track.swift` (one track's keys and blend, full turns and how they split), `TrackSetting.swift` (which settings each track
  holds), `Timeline+OldFiles.swift` (converting whole-scene keys), `Playback.swift`
  (the playing clock),
  `CameraPath.swift` (the smooth path), `Rotation.swift` (angles and rotations; `upTurn`), `Blend.swift`, `VideoRenderSettings.swift` (choices, frames,
  drafts, limits), `VideoFolder.swift` (the folder, resume, removing frames).
- Interface: `Foldscape/UI/TimelineRow.swift` (the controls and lane labels),
  `TimelineRuler.swift` (the ruler and its rows of keys), `KeyMark.swift`, `KeyRow+Display.swift`
  (rows' and lanes' names on screen, what each track's keys hold; a track's own name is
  `Track.Name.title` in `Foldscape/Model/Track.swift`),
  `KeyChangeCache.swift` (tooltip lines and changed paths kept between redraws), `SettingMark.swift`
  (a row's tint and red dot; the rows' tags are in the `Inspector+…` files), `AppState+Timeline.swift` (cursor and playback), `ClockLayerView.swift` (the playing time, kept out
  of SwiftUI), `VideoRender.swift` (frame by frame, saves alongside), `MovieWriter.swift`, `VideoRenderDialog.swift`,
  `VideoRenderStrip.swift`, `AppState+VideoRender.swift`. The time estimate:
  `Foldscape/Model/ExportEstimate.swift` (which frames to try, the arithmetic) and
  `Foldscape/Renderer/ExportTrial.swift` (the trial render).
- Example clip: `docs/clips/fly-around.foldscape` (five keys, a quarter turn each, 8 s, the older
  box shape).

## How it was checked

- `FullTurnsTests`: two equal Camera keys orbit evenly (+1, −1 and +3 turns), and the keys stay
  exact; turns add to the short way; the smooth path spins one way, a turn per stretch, and never
  turns back; a tilted shape spins about the up axis (its rotation matrix compared at a quarter,
  half and three quarters); only Camera and Placement keys, and never a last key, take turns; a
  key added anywhere inside a 3-turn spin, holding the picture there, leaves the motion unchanged
  (Camera and Placement); one added between differently tilted keys keeps the spin's direction;
  deleting a key passes its turns on; the end of a spin is solid and the hover lines read as
  above; the inspector marks Yaw, Turn about y, or all three angles when tilted; turns are saved
  only on keys that have them, read back, kept in range and off a last key.
- On screen, step 38d (background computer use, the default scene): Camera and Shape keys at 0 s
  and 4 s were drawn hollow at 4 s; with the Camera key at 0 s selected the Turns box came on,
  and its up arrow set 1; at 1 s Yaw read −36° (the start's −126° plus a quarter turn) with a red
  dot, and the 4 s Camera key was drawn solid. Turns 1 on the Shape key: at 1 s Turn about y read
  90°, the only Placement row with a red dot. Playback ran and paused at 5.91 s on the start's
  picture.
- With the Placement split put back to sharing the turns in proportion to time, the tilted-keys
  test still passed: it guards the spin's direction but didn't separate the two rules (one-off,
  step 38d).

- `TimelineTests`: no keys give no picture; keys are exact and the ends hold; halfway is the half
  blend; Hold waits; easing shapes; camera distance on a log scale and yaw the short way; the tone
  map switches halfway; blends stay clamped; adding at a key replaces its scene; adding with no room a gap
  from a key (at the clip's very end or start) joins that key; keys stay in order and never pass
  each other; the length never cuts off the last key; the smooth path passes exactly
  through keys, never overshoots, has no corner at a key and turns the short way; keys at one time
  are pushed apart; the timeline is saved and read back, an empty one isn't written, a bad one is
  clamped or dropped; Previous and Next Key skip the key under the cursor; the playing clock loops
  or stops.
- `SceneDocumentTests`: an edit with no keys, on a key and between keys (it adds a key from the
  blend there); between keys an edit keys only the tracks it changes, and orbiting only Camera; an
  edit in a track with no keys changes the live scene while other tracks have keys; the camera
  and the colors built on two schedules by editing at the cursor play each on its own; a new key's
  easing (the track's key before it, Steady before the first, the mark's on a mark); Add Key fills
  a mark only some tracks key; clearing a track keeps its value at the cursor; deleting the last key keeps its scene and camera, deleting another (every track keeping a
  key) leaves the live scene; undo ignores the live camera but sees a key's; a state that comes back keeps today's
  cameras, except a key that comes back; a cursor a hair (0.005 s) off a key shows that key and an
  edit there changes only the edited value in it; on a mark, a Camera key 0.005 s off it (after a
  Hold) is shown and edited, not the held camera; an edit 0.015 s from a key lands 0.02 s from it
  and the cursor then shows it; playback beside a key shows the exact blend.
- `TimelineUndoTests.movingTheCursorWritesADraggedLightAndPlacementWhereTheyWereMoved`: a light
  and the fractal still being dragged go into the key at the old cursor when the cursor moves.
  `InspectorCheckboxTests.everyCursorMoveAndRulerKeyEditWaitsForTyping`: key commands, Play, the
  ruler and a key's right-click menu send a half-typed number first
  ([Files and presets](files-and-presets.md)).
- `LaneTests`: every track is in exactly one lane; a lane shows its tracks' keys merged; moving a
  lane's key moves only its tracks, passes other lanes' keys and stops short of its own; within a
  gap of another key it joins that moment; easing and Delete act on one lane; deleting a lane's
  last key keeps its settings; a lane's + keys only its tracks; clearing a lane keeps the picture;
  a key equal to the one before is marked as changing nothing; only a two-track lane opens, its
  tracks listed right under it.
- `RulerZoomTests`: the zoom stays between the whole clip and 1000 points a second; zooming keeps
  the anchored time in place; the scroll offset never passes either end.
- `KeyChangesTests`: every value a key saves has a name, and every name is of a saved value; a
  Camera key lists distance and yaw; a color says changed, a turn lists its axis; lights are
  numbered and counted; tone map and grain use the inspector's words; a morph is one line; a
  change too small to show is left out; a mark's lines on one track and on several, an unchanged
  key listing nothing, first keys on one line; the cut-off, never ending on a heading; two mixed colorings tell apart.
- `TimelineUndoTests`: what the inspector edits with no keys, on a key and between keys (an edit adds
  a key); the mixer acts only on a key; undoing Add Key removes its camera, other undos leave cameras
  alone; retime, easing, delete and camera path undo; a key drag is one step; deleting the last key
  keeps the picture; keys count as unsaved but the cursor doesn't; opening a file brings its
  timeline, and reopening the open file after orbiting on a key brings that key's saved camera (undoing the
  reopen brings back a discarded edit, not the orbit); an orbit that adds a Camera key on a mark where only Shape has one is an undo step;
  the playback time follows the clock; editing pauses playback, and a camera set while
  playing only pauses; nothing plays without keys; Delete Key removes only the selected lane's key
  and the selection goes with it; a dragged lane key stays selected; a lane's + and Clear Lane are
  undoable, and clearing the Camera lane keeps the view; a track row's key is deleted alone,
  closing its lane or folding the lanes drops its selection, a track's + and Clear Track are
  undoable, and a Placement row's key takes turns while a Shape row's can't.
- `VideoRenderTests`: frames evenly spaced and stopping before the end; a stretch keeps the
  timeline's frame numbers; even sizes and half-size drafts; the folder recognises its own video and
  sees frames without a record as another; every frame a PNG with its scene; the noise changes every
  frame; **resume renders only the missing frames and their pixels are identical**; Stop finishes the
  frame under way; Cancel keeps finished frames, including the ones still being written; a save
  that fails stops the video before another frame renders; a movie is saved and its frames removed, Keep frames
  keeps them; finished frames go straight to the movie; removing frames touches only Foldscape's files.
- `MovieTests`: every codec writes every frame at `n ÷ rate`; read back color-managed, as QuickTime
  does, greys and colors match the PNGs within 3 (ProRes) or 5 (H.264, HEVC), and the movie is tagged with the sRGB
  curve (tagging the Rec. 709 curve instead failed this while it was built); a short movie fails the check; a one-frame movie lasts one frame; too big
  is an error, not a crash; cancelling leaves no movie.
- `TrackTests`: every setting is in exactly one track; each track plays on its own and a track
  without keys shows the live scene; deleting a track's only key keeps its settings; an edit on a
  key adds keys only to tracks it changes, with the moment's easing; a key is saved with only its
  track's settings, and a file without keys stays version 1; an old clip (easings, a hold, a light
  that starts following the camera, still stretches) converts and every frame at 24 fps matches
  the old playback (kept in the test as `OldTimeline`) on both camera paths, and so does the
  gallery's fly-around clip; converting twice gives the same ids, so an old video folder resumes.
- `GalleryTests`: a frozen copy of the fly-around clip (a file from before step 37a), between two
  keys, matches its stored picture.
- `CameraMoveTests.aMouseWheelSpinIsWrittenOnceItStops`: a wheel spin is one camera write, so
  between keys it adds one key.
- On screen (computer use): step 12d checked Add Key, a ruler click, a key added by orbiting, easing,
  a key drag with snapping, undo, Play and Pause, the smooth switch and "Save changes?" after a key
  edit. Step 14a: the dialog, a 60-frame draft into a folder, Stop Now (25 of 60 kept), and Resume
  after deleting a frame (the re-rendered frame was byte-identical). Step 14b: a 60-frame H.264
  draft, frames folder removed, played in QuickTime with the window's colors (the owner clicked the
  Save panel). Step 37a: the fly-around clip opened converted with its five marks; between keys,
  an edit added a key and undo removed it; Delete Key and its undo brought the same view back; Play
  ran; quitting asked nothing. Step 37b: a key at 0 s, a zoom at 4 s (a Camera key), Repeat
  changed at 2 s (a mark appeared, the view unchanged); at 4 s the colors were still the new ones,
  and after deleting the 4 s mark the view at 2 s went back to the 0 s framing with the new colors
  kept, so neither edit had pinned the other's track. Step 38a: a key at 0 s, a zoom at 4 s and
  a Scale change at 2 s landed in the Camera and Shape lanes only; the Shape key selected, set to
  Hold, dragged to 3 s and on past the Camera key to 5 s (the Camera key stayed); a Look + there
  drew a hollow mark; Delete Key removed only the Shape key, and Undo brought it back; the lanes
  folded away and back. In a window tiled to half the screen (the strip about 700 points wide)
  the controls took two lines with nothing cut off; before the two-line layout, "Timeline" wrapped
  and Add Key and Delete Key were cut short. Step 40a (background computer use, the fly-around
  clip): Shape and Light opened into Placement and Shape, Lights and Sky; at 2 s the Sky row's +
  added a hollow Sky key and nothing on Lights; clicking it selected it alone (label `Sky key`,
  the Light tab opened) and Delete Key removed only it, the Camera key at 2 s staying; three
  zoom-ins showed 0 to about 1.6 s with labels every 0.05 s and a scroller; zoomed in at 2 s, the
  cursor stayed in place, and playing from there the ruler turned the page (showing 4.2–6.1 s at
  5.4 s); Fit showed the whole clip again. The first cap, 200 points a second, barely zoomed an
  8 s clip in a wide window and was raised to 1000.
- With `camera.pitch`'s name removed from `SettingName.all`,
  `KeyChangesTests.everySavedValueHasAName` failed and named it (one-off, step 38b).
- Working out the tooltips of a ten-key clip with every track keyed (60 marks) took 15 ms per
  redraw uncached and 1.1 ms with `KeyChangeCache`, debug build (one-off, step 38b).
- On screen, step 38b: with a pointer hover (full-screen control), the Camera key at 4 s listed
  distance and yaw, the All keys mark at 3 s `Shape:` and its Scale, the Surface key at 2 s
  Gradient repeat and Roughness, the first Shape mark `First key: Placement, Shape` and the first
  All keys mark `First key of every track`.
- `SettingMarksTests`: changed paths per axis, a path covering only what is under it, an added
  light marking its rows, a key's marks (none for a first key, a lane limiting them), and what a
  clip animates. `InspectorMarkTests` reads the `Inspector+…` files: every tag names a saved
  value, and every saved value but the two fades and the light count has a tagged row. With
  `camera.yaw`'s tag misspelled and `post.glow.size`'s tag moved to another path, both tests
  failed and named them (one-off, step 38c).
- On screen, step 38c (background computer use, the fly-around clip): clicking the Camera key at
  2 s opened the Camera tab and showed red dots on the Camera heading, Distance, Yaw and Pitch,
  none on Field of view, the same rows tinted; on the Surface tab with the All keys key at 4 s
  selected, dragging Metal added a Surface key, and Metal and the Finish heading got the dot and the
  tint, Color none; an All keys key at 2 s left the Shape tab showing; the Surface key at 4 s
  opened Surface; the Look key at 0 s opened Camera, with nothing tinted.
- With the old undo rule put back (a camera set undoable only between marks),
  `TimelineUndoTests.orbitingThatAddsACameraKeyIsUndoable` failed (one-off, step 37b).
- With the Lights track's camera turn left out, `TrackTests.aConvertedClipPlaysAsBefore` failed on
  the sun's and a light's azimuth (one-off, step 37a).
- Time estimate against actual (export timing a, M4 Max, in the app): a clip flying in from twice
  to a quarter of the default distance cost 0.18 s per HD frame at 32 samples at its start and
  1.99 s at its end. Over 32 frames the old guess, from the view at the cursor, would have been
  0.37 × the real time; the trial predicted 1.03 ×. On screen, the fly-around clip's first 2 s
  (60 HD frames, 32 samples, PNG) were estimated at 51 s and took about 55 s (one-off, export
  timing a).
- Saving while the next frame renders, against saving in between (export timing b, M4 Max,
  default shape turning 30°): 30 HD frames at 32 samples 20.5 → 19.0 s; at 8 samples
  6.8 → 5.1 s; 20 4K PNG 16-bit frames at 4 samples 18.1 → 10.7 s with one save at a time, 7.1 s
  with two, 6.9 s with three. Every frame byte-identical before and after. On screen, 30 HD frames
  at 32 samples were estimated at 15 s and took about 16 s (one-off, export timing b).
- `cancelKeepsFinishedFrames` and `aFailedSaveStopsTheNextFrame` each failed with a fault planted
  (a save abandoned on cancel; a failed save noticed only when three are queued) (one-off, export
  timing b).

- `SectionKeysTests`: a path's track and a section's; every track on one tab; ◀ ▶ step
  through one track's keys and skip the one under the cursor; a jump selects the track's shown
  row, and one into a closed Shape lane opens it so Delete Key removes only the Placement key; ◆
  keys only its track (`Add Surface Key`); the switch does nothing while nothing changes.
- On screen, step 40b (background computer use, the fly-around clip): the Light tab's headings
  showed a filled ◆ at 0 s with both arrows greyed; on the Camera tab ▶ moved the cursor to 2 s,
  selected the Camera lane's key and tinted Distance, Yaw and Pitch, while Lens and Post showed a
  hollow ◆; the filter left only those three rows, the Light tab said `Nothing on this tab changes
  in the clip.`, and only the Camera tab had a dot; the Sky heading's ◆ added a Sky key at 2 s,
  which Undo removed; View → Show Only Animated Settings toggled the filter. After a Lights key
  (Brightness) and a Surface key (Fold color) at 4 s, the filter showed only Fold color on Surface
  and the Lights heading, the light picker and Brightness on Light, with dots on three tabs.
- The step 40c-2 cleanup changed no result: a throwaway test wrote the timeline's and mixer's
  results to JSON (the scene sampled every 0.31 s over 12 s, every row's moments, hover lines and
  changed paths, the edits, mixer weights, swap, export estimates; key ids renumbered) before and
  after, byte-identical; the gallery sheet byte-identical; `scripts/docs-pictures.sh` changed none
  of the 71 pictures; `OrbitBenchmark` GPU median 11.7–12.0 ms on both builds, with frame rates
  varying as much on `main` as on the branch (one-off, step 40c-2).
- On screen after the cleanup, step 40c-2 (background computer use, a scene with keys on
  different schedules, turns and a mixer with Shape at 0 %): clicking the Camera lane's key at
  2 s selected it, opened the Camera tab and tinted Yaw, with Turns 1 (split from a spin); typing
  2 turns and Undo put back 1; the Camera heading's ▶ went to the 4 s key; dragging the Surface
  key from 10.5 s snapped it to 9.5 s alone, and Undo put it back; Zoom In twice kept the cursor
  in view and Fit showed the whole clip; Tracks showed Shape 0 % and the others 100 %.
- Checked by hand (`v2.0`, 2026-12-16): Only Animated with extra lights (switching to an animated
  extra light and picking a newly added light), deleting a key mid-drag (`⌥⌘⌫`) without breaking
  undo, Space playback and `⇧⌘R`, smooth default playback, video dialog pop-ups (Size, Frame rate,
  Format), lane/key right-click menus (including Full Turns), marks cleared while playing and
  dot/◀ ◆ ▶/filter tooltips, trackpad pinch and sideways scroll on the ruler, and Quit prompts
  during a video render and movie assembly.

## Not checked

- Low-disk-space warning before video export (hard to set up; remains in [hand-checks.md](../hand-checks.md))
  and the too-big warning in the video dialog.
- Step 40a's pinch zoom and sideways scrolling can't be sent by background computer use; the
  lanes' open state surviving a relaunch was seen once (Light reopened).
- Step 38d's right-click Full Turns menu and the hover lines weren't looked at on screen (the
  lines are tested). A played spin was checked by hand and works; nothing more was recorded.
- The size estimates aren't tested, nor how close the time estimate comes (only its arithmetic and
  the trial's frames, `ExportEstimateTests`; the comparison under How it was checked was one-off).

## Known limits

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
- Full turns: a shape spins only about the world's up axis, and only the Camera and Shape lanes
  take turns (not All keys). Between two differently tilted Placement keys, a key added inside a
  spin keeps its direction but the new stretches follow a slightly different path, since each turns
  the short way between its own ends.
- Iterations step one level at a time, so an animation between different counts shows detail
  popping in.
- Resume can't tell frames rendered by an older build of Foldscape from new ones. Replace counts
  another video's frames outside the stretch as this video's from then on (the question says so).
- Movies tagged with the sRGB curve may look slightly different in non-Apple players.
- Playback can't run during a final render (the render waits whenever the window previews).

- With the inspector filtered and the cursor at a time before an extra light is added (on a key
  that doesn't have it), the Lights section is left as its heading and the light picker: the
  light that changes isn't in the scene there.

## Decisions

- **The edit rules are model code (`SceneDocument`), testable without the window or an undo
  manager.** Lanes (Batch 4) rewrite where an edit at a time goes and how keys are kept; with the
  rules in the model, that work changes tested code, not the window's. Cursor, playback and undo
  grouping stay in `AppState`: they are the window's, and so is pausing instead of writing a camera
  set while playing. The live scene, mixer and timeline stay three
  observed properties there, each written only when it changes, so a view that reads only the
  timeline doesn't redraw at every slider step (step 35).

- **In the file: `timeline` beside `scene` and `mixer`, not written when empty.** The timeline
  holds `length`, `cameraPath` and `tracks`, each track's keys under its name with `id`, `time`,
  `easing`, `turns` (only when not 0, step 38d) and `settings` (only that track's, named as in the scene's JSON); a track with no keys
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
- **The strip: a control line above a full-width ruler, rows always shown, folding optional.**
  Step 38a moved the controls off the ruler's line so the ruler gets the whole width; in a narrow
  strip the line breaks in two (`ViewThatFits`) instead of cutting buttons short, which fixed
  "Ad…" / "Del…" in a window about 1000 points wide. The selected key's label has a fixed width,
  so selecting a lane's key can't switch between one line and two mid-click. Five lanes add about
  90 points of height, so the arrow beside All keys folds them away, remembered like Show Mixer
  (step 38a).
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
  time would divide by zero on the smooth camera path (step 12d). A key added with no room a gap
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
  repeated arrows on the Shape tab's five sections appear only once the shape is animated, and the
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
