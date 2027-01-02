# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **A double-click or a scroll in the picture may ignore Lens Distortion** (2027-01-01; not
  tried). The double-click that focuses the lens, the ⌘-double-click that sets the orbit
  point and a scroll towards the pointer send the surface probe's ray through the pointer's
  place in the unbent picture (`ViewportView.probe(at:)`, `probeForZoom(at:)`), where the
  window shows the Shaded picture bent. A click with a light's In picture tool did the same,
  was measured (up to `0.06` of the picture off at Lens distortion `0.5`) and is fixed
  (`AppState.clickLight`, which maps the point with `ViewportRenderer.distorted` first): the
  same mapping would go in these two probes. Off by nothing at the picture's middle and most
  towards its corners.
- **The Meter overexposes a small bright shape on pure black** (2027-01-01, batch-end code
  review; worked out from the code, not tried in the app). `ExposureMeter.brightEnd` takes
  the 99th percentile of every pixel, and only when that lands on black does it take the
  99th percentile of the lit pixels instead. So with a lit shape on under 1 % of a black
  picture the Meter reads the shape's bright end, and just over 1 % it reads the shape's
  *darkest* pixels (at 1.1 % lit, about the 9th percentile of the lit part; at 2 %, the
  middle), raises Exposure by stops and burns the shape out; a slight zoom across the 1 %
  line makes the result jump. Pictures more than about a tenth lit are hardly touched.
  `ExposureMeterTests`' specimen is 0.5 % of its picture, all one brightness, so it passes.
  A fix: always take the percentile of the lit pixels (no step, and the same answer as now
  for a picture with no black in it). That moves the metered Exposure of every picture with
  pure black in it, and the Meter's two numbers were chosen by the owner on `MeterSheets`
  (`docs/features/lens-and-post.md`, Decisions), so it wants a look at the sheets again.
- **Editing a key costs more the more keys a clip has** (measured 2027-01-01, same session):
  `39 ms` on the 973-key-time clip, `75 ms` at 1,000 key times with every track keyed and
  `0.3 s` at 5,000 (Release; `0.27 s` and `0.43 s` for the first two on Debug), where a ten-key
  clip is under `30 ms` by the same timing. Each edit changes the timeline, and three lists are made again from
  every key: the merged moments (`Timeline.moments(in:)`), the inspector's animated marks
  (`KeyChangeCache.animatedPaths`) and the animated curve settings
  (`CurveParameter.animated(in:)`, `31 ms` of the `86` at 1,000 key times, asked by the
  Timeline menu though the Curve Editor is closed). A fix would bring each up to date from
  the one key that changed, or put off the last until the menu or the Curve Editor shows.
  The owner, after trying the ruler (2027-01-01): "much improved", and 5,000 keys "is an
  extreme amount". Read here as: the 5,000-key figure alone is no reason to fix this; the
  973-key clip's `39 ms` is the case that counts (an interpretation, not the owner's words).
- **The gradient ramp's histogram may still fail to follow a drag** (owner, 2026-12-30, during
  the hand checks of Steps 70-1 and 70b-2; not reproduced). The owner saw the histogram in
  **Inspector → Color** not update properly at times and couldn't say what set it off. One
  cause was found and fixed the same day: opened a fifth of a second after a change, it kept
  a wrong count
  (`GradientDriverViewportTests/aHistogramAskedForMidFrameIsCountedWhenTheFrameIsDone`). Whether that was all of it isn't
  known: with the tab open, edits sent through the control channel were followed every time,
  but a real mouse scrub of Repeat, Offset, Min or Max was not tried. Delete this entry if the
  owner doesn't see it again.
- **An Undo while a key, a curve handle or a slider is being dragged leaves the rest of that
  drag recording a step per movement** (seen in the code while fixing the review's #34,
  2026-12-31; not reproduced). The undo discards the open drag (`discardActiveEditDrag`), but
  the view's own drag state lives on, so each later movement is an edit of its own and clears
  Redo. The Light Ball already guards against it (`pictureDragDiscards`); the ruler, the Curve
  Editor and the sliders don't.
- **Scrolling in right after the shape changes can head for the old shape's surface** (seen in
  the code during review session C's code review, 2026-12-31; not reproduced). `ViewportView.zoom`
  reuses the surface found for the scroll (`zoomAnchor`) while the camera is unchanged and the
  pointer within 3 points, without checking that the shape is still the one measured. It needs
  the shape changed with the pointer and camera still (a key, the control channel). A fix:
  keep the fractal and placement with the anchor and drop it when they differ, as
  `AppState.pictureStillShows` compares them.
- **A frame the GPU failed to draw leaves its image as the one the histogram and the
  eyedropper read** (same review, 2026-12-31; not reproduced). `ViewportRenderer.encodePresent`
  sets `shownDriver` before the frame's outcome is known, and `frameFailed` doesn't put the
  earlier one back. It shows only when a picture is given up after its retries, which no
  plain run has been seen to do: opening the Color tab then counts the failed frame's image.
- **A test failed once in a full run:**
  `ControlRegisterViewTests/aStopEditorKeepsItsControlsWhenItsStopChangesNumber` (2026-12-31,
  the first full run of review session C; it passed alone and in the next full run). The
  stop's editor, a real popover on a window brought to the front, had not registered its
  controls within the 10 s the test waits. Another copy of Foldscape (the art copy) was
  running, and the run before it had driven the app through background control; whether
  either matters isn't known. If it comes back, look at whether a popover can be refused
  while another app's window is being driven. A lead (2027-01-01, the Curve Editor's bug
  session): this test failed in two full runs in a row while another suite posted
  `NSWindow.didResignKeyNotification` for a window of its own, and passed once that post was
  gone; so anything in the test host that makes a window lose the keyboard, or says one did,
  while the popover opens is a suspect.
- **A test failed once in a full run:**
  `ViewportRendererControlTests/waitForSamplesWaitsForNewSceneWhenSceneChangesMidWait`
  (2027-01-01, Step 80's last full runs: it failed in one of four, "waitForSamples resolved
  on a stale frame after the scene changed", and passed alone and in the full run after).
  The art copy was open, as in the three runs that passed. The step didn't change the test
  or `waitForSamples`; it added one test that draws an offscreen viewport on the shared
  renderer (`ExposureMeterTests/theWindowsPictureIsMeteredAsShown`), which may or may not
  matter. The test was last changed on 2027-01-01 to start again when its waiter is
  answered before it can draw: if it comes back, look at whether that early answer can
  also arrive after the scene change.
- **Glass on a part-metal surface leaves a matte non-metal part that should be glass** (seen
  in the code while fixing the review's T2 #1, 2026-12-31; not reproduced). Glass takes
  `transmission × (1 − metal)` of a sample's light and the rest goes to the whole surface,
  half-metal and half-non-metal again (`transShare` in `radiance()` and `evaluateLight()`). At
  Metal 0.5 and Glass 1 that would be half glass, about a quarter metal and about a quarter
  matte, where half glass and half metal is meant. A cousin of T2 #1, which Subsurface had
  inside the matte share; a fix would give the rest to the metal alone.
- **A test run's log will say `MDB_MAP_FULL: Environment mapsize limit reached` again one day**
  (found and slowed 2027-01-01; harmless as far as seen). The message is macOS's, not
  Foldscape's: Metal keeps a small database of the paths an app's binary archives were
  written to and read from
  (`$(getconf DARWIN_USER_CACHE_DIR)/io.github.dk-notice.Foldscape/com.apple.metal/archiveUsage.db`),
  and once it reaches 1 MB every write to it fails and logs that line (30 lines a test run;
  it had been full since 2026-12-24). The shader cache beside it is a different set of files
  and keeps working. What filled it was a new path at every write: each flush of
  `PipelineCache` wrote into a folder with a new name, in the app too, and `PipelineCacheTests`
  made folders named by a UUID. Both now keep their names (`PipelineCache.scratchFolder`), and
  the database was deleted. Measured over six full test runs after that: `128 KB` after the
  first, then about `8 KB` more a run (`229 KB` after the sixth) with no new path recorded,
  where it grew `128 KB` a run before. So it still grows, for a reason not found (a record
  per use is a guess), and at this rate fills after roughly a hundred full runs instead of
  eight. Deleting that one folder empties it again.
- **The art copy and the app share one binary archive folder, and each deletes the other's
  archive** (seen 2027-01-01 while checking a fix; not a fault a user of one copy meets).
  `PipelineCache.defaultDirectory` is a fixed path
  (`~/Library/Caches/io.github.dk-notice.Foldscape/PipelineCache`) whatever the copy's bundle
  ID, and a launch removes every archive there that isn't its own build's. With the art copy
  (a build of `main`) running beside a step's build, both archives were there at once, so the
  next launch of either removes the other's and that copy compiles its kernels again. A fix:
  name the folder after the running copy's bundle ID.

## From the outside review of 2026-12-30

An outside review (Gemini, at commit `ca8f8e89`) reported 55 points. Each was checked against the
code on 2026-12-31 by reading; none has been reproduced in the app, so a fix starts by
reproducing it (a failing test where one is possible). The numbers are the review's (`T2` is its
second tier). Where its suggested fix was found wrong or incomplete, the entry says what to do
instead. The owner chose to fix all of these before Batch F (owner, 2026-12-31), grouped into
sessions, one after another. All are done: sessions A (playback and the timeline), B (typed numbers and drags in the inspector), C (the renderer and the tests' own guards), D (distances inside the solid, and two color faults), E-1 (blends and files) and E-2 (the control channel), and the sessions of their own: #14 (padding a ramp for a blend), #3 (4D Slice on a Split-planes shape: the fix was tried and undone, and it is now a known limit in [shape.md](features/shape.md)), T2 #1 (Subsurface on a part-metal surface) and T2 #2 (a carried headlight's bulb, fixed in Step 78-2); none is left. Points found wrong or left on purpose are in
[ideas.md](ideas.md), "Not taken".
