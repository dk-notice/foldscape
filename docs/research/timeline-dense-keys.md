# The Timeline with many keys: what was measured, and the fix planned

Measured 2027-01-01 on `main` at commit `5e39510a` (after Step 79), on an Apple M4 Max with
macOS 27.0. Nothing was fixed in this session: this page is the before-numbers and the plan.
Once a fix is built, [Timeline and video](../features/timeline-and-video.md) becomes the
reference and says what changed.

**The report that started it.** A 50-second clip made through the control channel, *Ground
Effect*, has 2,397 keys at 973 key times: 973 Camera, 973 Placement, 301 Lights, 75 Sky and 75
Post keys. It renders and exports correctly. With the Timeline showing, each cursor move took
about 4 s, and showing the Timeline took over 8 s.

## In short

- The slowdown is real and repeats: on a Debug build one cursor move on Ground Effect takes
  `4.1 s` with the Timeline showing and `0.18 s` with it hidden. A Release build is about six
  times faster and still far too slow: `0.62 s`.
- The time grows with the number of keys, and a clip does not need to be unusual to feel it:
  at 100 key times with every track keyed, a cursor move already takes `0.3 s` (Release).
- Nearly all of it is Foldscape's own work, done again for every key mark at every redraw: the
  text of each mark's tooltip, the facts for each mark's right-click menu, and the inspector's
  list of animated settings. Each is kept from being quick by something small and specific
  (below).
- Two costs are left once those are gone: a view per key mark, and an accessibility element
  per key mark. With an accessibility client attached, the second one alone costs about `3 s`
  a redraw on Ground Effect (Release).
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

The window was 1440 × 930 points with the inspector's Fractal tab showing, the default lanes
(All keys, Camera, Shape, Surface, Light, Look), denoising off and looping off.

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
- **Zooming in costs twice as much, not less.** The keys off screen are still built, and a
  zoomed ruler seems to be built twice per event. Why twice was not profiled; a guess is that
  the scroll position changing after the first pass starts a second one.
- **A hidden Timeline is not free.** `0.85 s` a cursor move at 1,000 key times with the ruler
  closed is the inspector's work (below).
- **Playback keeps time.** The clock played 3.08 s of the clip in 3.08 s at every size on
  Release, and the app answered within a millisecond while playing; pressing Play itself costs
  one redraw, as long as a cursor move. On Debug at 1,000 key times that first redraw took
  13.7 s.
- **Memory** with the Timeline showing rises by about 340 MB at 1,000 key times (Release,
  772 → 1,110 MB) and by about 590 MB at 5,000 (1,450 → 2,039 MB). What holds it was not looked into. The readings with the Timeline hidden
  vary between launches (369 to 986 MB at different sizes) and are not a trend.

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
   itself whenever it holds more than 500, and Ground Effect needs about 2,300: it is emptied
   several times within one redraw, so most marks are compared afresh every time.
2. **Every mark's menu facts rebuild the list of moments.** The menu's content is built with
   the mark, and it asks `Timeline.canTurn(momentAt:)` and `turns(ofMomentAt:)`, each of which
   builds the whole merged list of moments again to read one entry, then searches the track's
   keys from the start (`Track.keyIndex(at:)`). That is work proportional to the square of the
   number of keys. On Debug builds the list copies every key with its settings
   (`initializeWithCopy for Track.Key`, 27 % of the event), which is why Debug grows faster
   than the key count and why this part is 71 % there.
3. **The inspector lists what is animated at every redraw.** `Inspector.marks` walks every key
   of every track (`Timeline.animatedPaths`) through its own `KeyChangeCache`, with the same
   limit of 500. It runs whether the Timeline shows or not, and a cursor move starts it though
   the answer depends only on the keys. This is the hidden Timeline's cost.

The earlier suspicion that many small views were the main cost did not hold on these numbers:
outside the three above, a Ground Effect redraw on Release spends about 55 ms making the marks'
views and about 50 ms in SwiftUI's own layout and drawing (worked out by subtraction, so rough).
That is still three to six screen frames, so it has to go too, but second.

`Track.keyIndex(at:)` and `Track.segment(at:)` search a track's keys from the start. Outside
the menu facts they were a small share (19 % of the Debug event, inside the two costs above),
and a binary search is a small, safe change to make with the rest.

## With an accessibility client attached

One real mouse drag along the ruler was sent with computer use (20 pointer positions, Release,
Ground Effect). The app rebuilt the ruler three times for it, so pointer events are gathered,
not handled one by one. But each rebuild took about `3.8 s` instead of `0.6 s`: the extra
`3.3 s` was SwiftUI bringing every mark's accessibility element up to date
(`AccessibilityViewGraph`, `AccessibilityGestureModifier`). Each mark has a label, a value,
traits and five or more actions.

That work runs only while something is reading the window through accessibility. Here it was
computer use itself. VoiceOver reads the window the same way, so it would likely cost the same;
that was not tried. So this drag does not say what a drag costs with nothing attached, and that
is still not measured.

## The fix planned

Nothing here limits the number of keys, thins a clip, or changes what a key holds, how it
blends, or a saved file. Every key keeps its tooltip, hover preview, menu, drag, snapping and
accessibility actions.

**Session 1: the three specific costs. No change on screen.**

- A mark's tooltip text is worked out when the pointer rests on that mark, not for every mark
  at every redraw.
- A mark's menu facts come from lists made once per redraw; the moments are not rebuilt per
  mark.
- `KeyChangeCache` keeps an entry for as long as its two keys are in the clip, with no limit
  of 500.
- The inspector's animated-setting marks are kept until the keys change; a cursor move reuses
  them.
- `Track.keyIndex(at:)` and `Track.segment(at:)` search by halving (the keys are in time
  order), and the merged list of moments is kept until the timeline changes.

A guess at the result, from the shares above: Ground Effect's cursor move on Release from
about 600 ms to 100 to 150 ms, and the hidden Timeline's cost close to nothing. The session
measures it on the same scenes.

**Session 2: the ruler's keys as one picture.**

- The keys of the part of the ruler in view are drawn in one canvas, as the ruler's ticks
  already are. The cursor and the selected key are drawn in layers of their own, so moving the
  cursor redraws neither the keys nor the ticks.
- One layer takes the pointer for the whole ruler and finds the key under it from the keys'
  times: the click, the drag to retime, the hover preview, the tooltip and the right-click
  menu all act on that key.
- Accessibility lists the keys as children of the ruler and makes each one's actions when it
  is asked for, not for all of them at every redraw.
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

## Not measured

- A real mouse drag with no accessibility client attached, and pinch-zooming or scrolling the
  zoomed ruler sideways: the control channel cannot send them, and computer use attaches an
  accessibility client.
- The Curve Editor with many keys.
- 5,000 key times on a Debug build.
- What holds the memory that showing the Timeline adds.
- Why a zoomed ruler costs twice as much.
