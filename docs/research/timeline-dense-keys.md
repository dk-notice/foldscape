# The Timeline with many keys: what was measured, and the fix planned

Measured 2027-01-01 on `main` at commit `5e39510a` (after Step 79), on an Apple M4 Max with
macOS 27.0. Nothing was fixed in that session: this page is the before-numbers and the plan.
Both fix sessions are built ("Session 1: what it gained" and "Session 2: what it gained",
below), and a third for the Curve Editor ("Session 3: the Curve Editor"); how the code works now is on [Timeline and video](../features/timeline-and-video.md).

**The report that started it.** A 50-second clip made through the control channel, *Ground
Effect*, has 2,397 keys at 973 key times: 973 Camera, 973 Placement, 301 Lights, 75 Sky and 75
Post keys. It renders and exports correctly. With the Timeline showing, each cursor move took
about 4 s, and showing the Timeline took over 8 s.

## In short

- The slowdown is real and repeats: on a Debug build one cursor move on Ground Effect takes
  `4.1 s` with the Timeline showing and `0.18 s` with it hidden. A Release build is six to seven
  times faster and still far too slow: `0.62 s`.
- The time grows with the number of keys, and a clip does not need to be unusual to feel it:
  at 100 key times with every track keyed, a cursor move already takes `0.3 s` (Release).
- Nearly all of it is Foldscape's own work, done again for every key mark at every redraw: the
  text of each mark's tooltip, the facts for each mark's right-click menu, and the inspector's
  list of animated settings. Each is kept from being quick by something small and specific
  (below).
- Two costs are left once those are gone: a view per key mark, and an accessibility element
  per key mark. With an accessibility client attached, the second one alone costs about
  `3.3 s` a redraw on Ground Effect (Release).
- The plan is two sessions: first the three specific costs, with no change on screen; then the
  ruler draws its keys as one picture of the part in view, so its cost no longer follows the
  number of keys.

## How it was measured

`scripts/scrub-benchmark.py` ([howto.md](../howto.md#timing-a-shader-change), "A clip with many
keys") drives the built app through its control channel:

- **Dense clips.** `--keys N` repeats the benchmark's ten keys to `N` key times, 0.05 s apart,
  with all eight tracks keyed at every time. That is heavier than Ground Effect, which keys five
  tracks and only two of them at every time.
- **Timings.** `--timings` sends a command and measures until the app answers promptly again
  (a following `time` question answered within 30 ms, twice). A command's own reply comes
  before the window redraws, so the wait for the next answer is the redraw. Times under about
  30 ms are below what this can tell apart.
- **Profiles.** Without `--timings`, Time Profiler samples the app once a millisecond while a
  few events are sent one at a time, and the report lists Foldscape's functions by the main
  thread's time in each and in what it calls.

The window was 1440 × 930 points with the inspector's Fractal tab showing, the lanes closed
(All keys, Camera, Shape, Surface, Light, Look; a lane without keys is not shown, so Ground
Effect has no Surface row) and denoising off. Looping was off, except on the ten-key clip.

## Timings

Median time in milliseconds from a command until the app answers promptly again.

### Ground Effect (973 key times, five tracks keyed)

| Action | Release | Debug |
|---|---:|---:|
| Cursor moved, Timeline hidden | 109 | 184 |
| Timeline shown | 1,187 | 7,980 |
| Cursor moved between keys | 618 | 4,054 |
| Cursor moved onto a key | 628 | 4,110 |
| Key selected | 636 | 4,113 |
| Key retimed | 829 | 4,795 |
| Key edited (`key set`) | 653 | 4,358 |
| Ruler zoomed in (a press of **+**) | 1,494 | 11,622 |
| Cursor moved, ruler zoomed in | 1,579 | 11,667 |
| Ruler zoomed out (a press of **−**) | 1,472 | 11,458 |
| Timeline hidden | 192 | 233 |
| Memory, Timeline hidden → showing | 492 → 536 MB | 498 → 941 MB |

A second Release run of the same timings came within 5 % on every action; its memory read
831 → 866 MB, so the memory figures move from launch to launch by more than showing the
Timeline adds here.

The Debug column matches the report (4.1 to 4.3 s a cursor move, 8.4 s to show the Timeline),
which was taken on a Debug build.

### By the number of key times (every track keyed at each)

Release build:

| Action | 10 | 100 | 500 | 1,000 | 5,000 |
|---|---:|---:|---:|---:|---:|
| Cursor moved, Timeline hidden | under 30 | 96 | 410 | 852 | 3,930 |
| Timeline shown | 108 | 434 | 1,883 | 4,289 | 37,682 |
| Cursor moved between keys | 32 | 304 | 1,422 | 3,227 | 22,824 |
| Cursor moved onto a key | 43 | 305 | 1,520 | 3,076 | 22,913 |
| Key selected | 47 | 316 | 1,467 | 3,069 | 23,602 |
| Key retimed | 35 | 313 | 1,598 | 3,592 | 33,592 |
| Key edited | under 30 | 295 | 1,521 | 3,064 | 23,663 |
| Ruler zoomed in | 38 | 553 | 3,071 | 6,558 | 55,915 |
| Cursor moved, ruler zoomed in | 41 | 634 | 3,511 | 7,321 | 59,188 |
| Ruler zoomed out | under 30 | 366 | 2,127 | 4,365 | 37,224 |
| Memory showing, MB | 372 | 913 | 1,023 | 1,110 | 2,039 |

Debug build:

| Action | 10 | 100 | 500 | 1,000 |
|---|---:|---:|---:|---:|
| Cursor moved, Timeline hidden | under 30 | 129 | 593 | 1,198 |
| Timeline shown | 90 | 660 | 7,221 | 24,127 |
| Cursor moved between keys | 32 | 492 | 4,310 | 13,307 |
| Key selected | 42 | 508 | 4,323 | 13,365 |
| Key retimed | 37 | 510 | 4,611 | 14,340 |
| Key edited | 36 | 498 | 4,381 | 13,692 |
| Ruler zoomed in | 36 | 1,042 | 10,879 | 36,744 |
| Cursor moved, ruler zoomed in | 44 | 1,160 | 11,531 | 37,665 |

What the tables show:

- **Release grows in step with the keys up to 1,000** (ten times the keys, about ten times the
  time), **then faster**: five times the keys, 1,000 to 5,000, takes seven times as long,
  `22.8 s` a cursor move. **Debug grows faster from the start**: from 100 to 1,000 key times a
  cursor move goes from `0.49 s` to `13.3 s`, 27 times. 5,000 key times was not run on Debug.
- **Zooming in costs two to three times as much, not less** (1.8 to 2.4 times on Release,
  2.5 to 2.9 on Debug). The keys off screen are still built. Why it costs more was not
  profiled; a guess is that the scroll position changing after a first pass starts another.
- **A hidden Timeline is not free.** `0.85 s` a cursor move at 1,000 key times with the ruler
  closed is the inspector's work (below).
- **Playback keeps time, once it has started.** The clip's clock matched the wall clock at
  every size. Pressing Play costs one redraw, as long as a cursor move (`13.7 s` on Debug at
  1,000 key times). After it, at 10 to 500 key times and on Ground Effect (Release), the app
  answered a question in under a millisecond (the median of 15 to 29 asked). At 1,000 and
  5,000 key times the 3 s the benchmark plays for were used up by that first redraw, so
  answering during playback was not measured there.
- **Memory** with the Timeline showing rises by about 340 MB at 1,000 key times (Release,
  772 → 1,110 MB) and by about 590 MB at 5,000 (1,450 → 2,039 MB). What holds it was not
  looked into. Up to 1,000 key times the readings with the Timeline hidden vary between
  launches (369 to 986 MB on Release) and are not a trend.

## Where the time goes

The main thread's time for one cursor move with the Timeline showing, from Time Profiler. The
parts overlap only where said.

| Where | Ground Effect, Release | Ground Effect, Debug | 1,000 key times, Release |
|---|---:|---:|---:|
| Whole event | 607 ms | 4,028 ms | 3,069 ms |
| Building the key marks (`TimelineRuler.keyMark`), of which: | 414 ms, 68 % | 3,722 ms, 92 % | 2,074 ms, 68 % |
| · each mark's tooltip text | 233 ms, 38 % | 802 ms, 20 % | 1,563 ms, 51 % |
| · each mark's right-click menu | 127 ms, 21 % | 2,842 ms, 71 % | 408 ms, 13 % |
| The inspector's animated-setting marks (`Inspector.marks`) | 86 ms, 14 % | 134 ms, 3 % | 730 ms, 24 % |

Editing a key and showing the Timeline have the same profile. The three costs:

1. **Every mark's tooltip text is worked out at every redraw.** `keyMark` passes `.help` the
   finished text, so all 3,295 marks of Ground Effect get theirs whether or not the pointer is
   near. The text compares the key with the one before it by encoding both to JSON
   (`Track.Name.savedValues`). `KeyChangeCache` is meant to keep each result, but it empties
   itself whenever it holds more than 500, and Ground Effect has up to about 2,400 pairs of
   neighbouring keys: it would be emptied several times within one redraw (worked out from
   the counts, not watched), so most marks are compared afresh every time.
2. **Every mark's menu facts rebuild the list of moments.** The menu's content is built with
   the mark, and it asks `Timeline.canTurn(momentAt:)` and `turns(ofMomentAt:)`, each of which
   builds the whole merged list of moments again to read one entry, then searches the track's
   keys from the start (`Track.keyIndex(at:)`). That is work proportional to the square of the
   number of keys. On Debug builds keys are copied with their settings on the way
   (`initializeWithCopy for Track.Key`, 27 % of the event; whether in the list or in the
   search was not told apart), which is probably why Debug grows faster than the key count
   and why this part is 71 % there.
3. **The inspector lists what is animated at every redraw.** `Inspector.marks` walks every key
   of every track (`Timeline.animatedPaths`) through its own `KeyChangeCache`, with the same
   limit of 500. It runs whether the Timeline shows or not, and a cursor move starts it though
   the answer depends only on the keys. This is the hidden Timeline's cost.

The earlier suspicion that many small views were the main cost did not hold on these numbers.
Outside the three above, a Ground Effect redraw on Release spends about 55 ms making the marks'
views and about 105 ms in the rest: the ruler's own lists of moments, and SwiftUI's layout and
drawing (worked out by subtraction, and not split further). That is still about ten screen
frames, so it has to go too, but second.

`Track.keyIndex(at:)` looks through a track's keys one by one from the start, and
`Track.segment(at:)` from the end. `keyIndex` was 19 % of the Debug event, all of it inside the
tooltip and menu costs above; `segment` showed in no profile. A search by halving is a small,
safe change to make with the rest.

## With an accessibility client attached

One real mouse drag along the ruler was sent with computer use (20 pointer positions, Release,
Ground Effect). The app rebuilt the ruler three times for it, so pointer events are gathered,
not handled one by one. But each rebuild took about `3.8 s`: under half a second of
Foldscape's own work, as before, and about `3.3 s` of SwiftUI bringing every mark's
accessibility element up to date
(`AccessibilityViewGraph`, `AccessibilityGestureModifier`). Each mark has a label, a value,
traits and five or more actions.

That work runs only while something is reading the window through accessibility. Here it was
computer use itself. VoiceOver reads the window the same way, so it would likely cost the same;
that was not tried. So this drag does not say what a drag costs with nothing attached, and that
is still not measured.

## The fix planned

The plan and its target below are agreed, and both sessions are built before Step 80
(recommended, owner OK'd, 2027-01-01).

Nothing here limits the number of keys, thins a clip, or changes what a key holds, how it
blends, or a saved file. Every key keeps its tooltip, hover preview, menu, drag, snapping and
accessibility actions.

**Session 1: the three specific costs. No change on screen.** Built; its numbers are in the
next section.

- A mark's tooltip text is worked out when the pointer rests on that mark, not for every mark
  at every redraw.
- A mark's menu facts come from lists made once per redraw; the moments are not rebuilt per
  mark.
- `KeyChangeCache` keeps an entry for as long as its two keys are neighbours in the clip,
  with no limit of 500 (as built: pairs that are no longer neighbours are dropped once it
  holds more lists than the clip has keys).
- The inspector's animated-setting marks are kept until the keys change; a cursor move reuses
  them.
- `Track.keyIndex(at:)` and `Track.segment(at:)` search by halving (the keys are in time
  order), and the merged list of moments is kept until the timeline changes.

A guess at the result, from the shares above: Ground Effect's cursor move on Release from
about 600 ms to 100 to 150 ms, and the hidden Timeline's cost close to nothing. The session
measures it on the same scenes.

**Session 2: the ruler's keys as one picture.** Built, but for the Curve Editor; its numbers
are in "Session 2: what it gained".

- The keys of the part of the ruler in view are drawn in one canvas, as the ruler's ticks
  already are. The cursor and the selected key are drawn in layers of their own, so moving the
  cursor redraws neither the keys nor the ticks. (As built: one AppKit view draws the keys,
  the selected one among them, and draws again only when the keys, the scale, the scroll
  position or the selection change.)
- One layer takes the pointer for the whole ruler and finds the key under it from the keys'
  times: the click, the drag to retime, the hover preview, the tooltip and the right-click
  menu all act on that key.
- Accessibility lists the keys as children of the ruler and makes each one's actions when it
  is asked for, not for all of them at every redraw. Each key gets back its help text (what
  the key changes), which session 1 left to the key under the pointer.
- The Curve Editor is checked the same way and gets the same treatment if it shows the same
  cost. It was not measured in this session.
- The doubled cost on a zoomed ruler, the memory that showing the Timeline adds, and a real
  mouse drag with nothing attached are measured again here, and what is left is fixed or
  written down as a limit.

**The target.** On a Release build, with the Timeline showing and nothing reading the window
through accessibility: a cursor move, a key selected and a key edited each within one screen
frame of main-thread time (16.7 ms at 60 Hz) on Ground Effect and on 1,000 key times with every
track keyed, and a clip of 5,000 key times that stays usable. The Debug build within 50 ms on
the same two.

**How each session is checked.** The same benchmark, scenes and window as here, before and
after in one sitting. Every Timeline test that exists keeps passing unchanged; session 2 adds
tests for finding the key under a point and for the accessibility children. Rendered frames
are not touched by either session.

## Session 1: what it gained

Built 2027-01-01 and measured the same day with the same benchmark, scenes and window. The
"before" column is the tables above. Median milliseconds from a command until the app answers
promptly again.

| Action | Ground Effect, Release | Ground Effect, Debug | 1,000 key times, Release | 1,000 key times, Debug |
|---|---:|---:|---:|---:|
| Cursor moved, Timeline hidden | 109 → under 30 | 184 → under 30 | 852 → under 30 | 1,198 → 79 |
| Timeline shown | 1,187 → 393 | 7,980 → 649 | 4,289 → 964 | 24,127 → 1,282 |
| Cursor moved between keys | 618 → 128 | 4,054 → 215 | 3,227 → 223 | 13,307 → 442 |
| Key selected | 636 → 146 | 4,113 → 281 | 3,069 → 250 | 13,365 → 479 |
| Key retimed | 829 → 256 | 4,795 → 577 | 3,592 → 683 | 14,340 → 1,213 |
| Key edited | 653 → 140 | 4,358 → 440 | 3,064 → 264 | 13,692 → 767 |
| Cursor moved, ruler zoomed in | 1,579 → 303 | 11,667 → 465 | 7,321 → 546 | 37,665 → 883 |

On Release, a cursor move between keys at the other sizes: `304 → 39 ms` at 100 key times,
`1,422 → 121` at 500 and `22,824 → 1,201` at 5,000, where retiming a key still takes
`10.2 s` (`33.6 s` before).

- **Beyond the plan's list**, three more costs of the same kind showed once the first were
  gone (profiles at 1,000 key times and on Ground Effect) and went the same way: the
  settings the Curve Editor lists as animated, which the Timeline menu also asks for, were
  worked out at every redraw (a fifth of a cursor
  move there), and Duplicate's target time looked through every key time for each mark (7 %).
  An undo step's kept cameras were matched key by key (`24 ms` of each key edit on Ground
  Effect).
- **What is left** is what session 2 is for. Of Ground Effect's `136 ms` of main-thread time
  a cursor move (Release, from the profile), `56 ms` is building the key marks' views and
  nearly all the rest is SwiftUI laying them out and drawing them. The target (one screen
  frame on Release, `50 ms` on Debug) is not met yet.
- **What it cost.** A key's help text, which VoiceOver reads, is now worked out only for the
  key under the pointer, like the tooltip that shares it; the other keys have none until
  session 2 (recommended, owner OK'd, 2027-01-01).
- The tooltip, the hover preview, the right-click menu with its turns and a key drag were
  checked in the app with a real pointer.

## Session 2: what it gained

Built 2027-01-01 and measured the same day, before and after in one sitting, with the same
benchmark, scenes and window. "Before" is the app after session 1. Median milliseconds from a
command until the app answers promptly again; a time under about 30 ms is below what the
method can tell apart.

| Action | Ground Effect, Release | Ground Effect, Debug | 1,000 key times, Release | 1,000 key times, Debug |
|---|---:|---:|---:|---:|
| Timeline shown | 504 → 78 | 650 → 79 | 897 → 76 | 1,072 → 80 |
| Cursor moved between keys | 122 → under 30 | 209 → under 30 | 213 → under 30 | 469 → 37 |
| Cursor moved onto a key | 133 → 38 | 238 → 45 | 239 → 39 | 505 → 106 |
| Key selected | 135 → 41 | 262 → 94 | 242 → 41 | 484 → 106 |
| Key retimed | 235 → 46 | 574 → 291 | 672 → 85 | 1,241 → 459 |
| Key edited | 132 → 39 | 437 → 271 | 250 → 75 | 781 → 434 |
| Cursor moved, ruler zoomed in | 285 → under 30 | 448 → under 30 | 559 → under 30 | 900 → 41 |

At 5,000 key times (Release; "before" from session 1's table): a cursor move `1,201 → 34 ms`,
a key selected `88 ms`, a key retimed `10.2 s → 0.34 s`, a key edited `0.30 s`, the Timeline
shown `121 ms`.

- **A cursor move no longer costs more on a long clip.** The main thread is busy `26.5 ms` an
  event on Ground Effect and `28.6 ms` on a clip of 20 key times (Time Profiler, Release;
  the time includes drawing the picture again, which is why neither is under a screen
  frame), and `32.9 ms` at 1,000 key times with every track keyed.
- **Selecting a key** takes what it takes on a ten-key clip (`41 ms` here, `47 ms` in the
  first table): the inspector redraws for the new key.
- **The zoomed ruler no longer costs more than the whole clip**, and **showing the Timeline
  adds no memory that can be measured** (Release, hidden → showing: `1,016 → 1,006 MB` on
  Ground Effect, `1,056 → 1,073` at 1,000 key times, `1,488 → 1,490` at 5,000). Both were
  the views per key.
- **Beyond the keys view**, three more lookups merged every track's keys again at each
  redraw and now read the list kept per timeline: whether Stretch Keys to Length is on
  offer, the selected key, and each row's Add Key button (`4 ms` of a cursor move at 1,000
  key times).
- **A cursor move and a selected key now cost what they cost on a small clip; an edited key
  does not.** None is shown to be within a screen frame, the target: the picture is drawn
  again after each, on a clip of any size. An edit
  changes the timeline, and three lists are then made again from every key: the merged
  moments, the inspector's animated marks and the settings the Curve Editor lists as
  animated. At 1,000 key times with every track keyed that is most of the `86 ms` the main
  thread is busy per edit (Release): `31 ms` the animated curve settings, which the Timeline
  menu asks for, about `12 ms` each the other two. On Ground Effect an edit is `35 ms`
  against `32 ms` on a 20-key clip. The Debug build is within `50 ms` for a cursor move and
  not for a selection or an edit.
- **The Curve Editor shows the same cost the ruler had** and was not changed in this session
  (it is session 3, below): it has a view per key of the plotted setting. With it showing on Ground Effect (Release), a cursor move
  onto a key takes `234 ms`, a cursor move on the zoomed graph `421 ms`, and opening it
  `757 ms`; at 1,000 key times `504 ms`, `950 ms` and `1.5 s`. The app before this session
  gave the same numbers.
- Checked in the app with computer use: a click and a drag of a key, a click between keys,
  the tooltip, the hover preview, the right-click menu with its turns, an easing chosen from
  it, a sideways scroll over the keys, each key found and pressed as an accessibility element.

## Session 3: the Curve Editor

Built 2027-01-01 and measured the same day, before and after in one sitting, on the same
Mac and window, with `scripts/scrub-benchmark.py --curves`. "Before" is the app after
session 2.

**Profiled first.** On Ground Effect with the Curve Editor showing (Release), the main
thread was busy `219 ms` for a cursor move onto a key, `403 ms` for an edited key and
`614 ms` for opening the editor. It was not mainly the views:

- **Each dot's right-click menu was built with the dot, at every redraw**: 70 % of a cursor
  move onto a key (`153 ms`), 41 % of an edit. The menu asks whether the key can be
  duplicated, which merged every track's keys again for each of the 973 dots
  (`Timeline.duplicateTargetTime`, `Timeline.index(of:in:)`).
- **The curve was sampled again at every edit and every opening**: `157 ms`, 39 % of an
  edit. It took 36 samples between each pair of keys, 35,000 on this clip, each one a blend
  of a whole scene (`Timeline.curvePlot` → `SceneModel.blend`), where the keys are about a
  point apart on screen.
- A cursor move between keys already cost nothing that grew (`17 ms`): SwiftUI ran the
  graph's content again only when the key at the cursor changed.

**What was done.** The dots and knobs are one AppKit view that builds a key's menu when it
is asked for (`CurveKeysView`); the plot is kept until the timeline, the live scene, the
setting or the sample spacing changes; and a segment is sampled about every three points
of the graph, where it had 36 steps whatever its width ([Timeline and video](../features/timeline-and-video.md), "The Curve
Editor on a clip with many keys").

Median milliseconds from a command until the app answers promptly again (Release; under
about 30 ms is below what the method can tell apart). Ground Effect plots the camera
target's x, the first setting it lists as animated; the 1,000-key clip plots Yaw.

| Action, Curve Editor showing | Ground Effect | 1,000 key times, every track keyed |
|---|---:|---:|
| Curve Editor opened | 1,112 → 56 | 1,527 → 61 |
| Cursor moved onto a key | 213 → under 30 | 483 → 35 |
| Key selected | 227 → 36 | 490 → 37 |
| Key edited | 385 → 35 | 540 → 80 |
| Graph zoomed in (a press of **+**) | 416 → under 30 | 947 → under 30 |
| Cursor moved, graph zoomed in | 409 → under 30 | 953 → under 30 |
| Cursor moved onto a key, graph zoomed in | 420 → 34 | 984 → 32 |

The main thread's busy time on Ground Effect after (Time Profiler): `29 ms` for a cursor
move onto a key, `36 ms` for an edited key, and `76 ms` as the mean of closing and opening
the editor, which the run alternates (the `614 ms` above is the same mean).

Session 2 read `757 ms` for opening the Curve Editor on this clip where this sitting's
before-number is `1,112`; how that one was taken is not recorded. Its other figures agree
with this sitting's (`234` and `213`, `421` and `409`).

- **A cursor move, a selection and an opening now cost what they do with the ruler showing**
  (`41 ms` for a key selected there, in session 2's table).
- **An edited key at 1,000 key times is the `75 ms` it is with the ruler showing**: the three
  lists made again from every key ([bugs.md](../bugs.md)), not the Curve Editor.
- **Zoomed far in, the curve is sampled in full again.** With Scale plotted on the
  1,000-key clip (a Shape key's samples blend the fractal, a costlier blend than Yaw's,
  which is worked out from the keys' own values): an edited key `702 → 82 ms` with the whole
  clip in view, `704 → 87 ms` at 8 times, and `704 → 162 ms` at the deepest zoom (55 times),
  where opening the editor takes `231 ms` (`1,903` before). Sampling only the stretch in
  view would end that, and was not done: the value scale is fitted to the samples and would
  shift as the graph scrolled.
- Checked in the app with computer use: what the feature page lists under "Not verified".

## Not measured

- A real mouse drag with no accessibility client attached, and pinch-zooming or scrolling the
  zoomed ruler sideways: the control channel cannot send them, and computer use attaches an
  accessibility client.
- 5,000 key times on a Debug build.
- What a redraw costs with an accessibility client attached, since the keys became one view
  (`3.3 s` before): a client now gets the keys' elements when it asks, and they are made again
  only when the keys change.
- How promptly the app answers while playing at 1,000 key times and more.
- The Curve Editor at 5,000 key times, on a Debug build, and with an accessibility client
  attached; a real drag of a dot on a dense clip (the control channel's `key set` stands in
  for one movement of it).
