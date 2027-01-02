# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **Under the Backlit Coral mood the Meter lands 2 to 3 stops from the Exposure saved with
  the scene** (seen 2027-01-01 on `MeterSheets`, before and after the Meter's fix for
  shapes on black; not a fault of that fix). *Gills* meters −3.45 EV against −0.31 saved and
  *A Second Match* about −1.9 against +0.69: the molten backlight's hot rim is the bright
  end, and the rest of the shape goes dim. *Selvedge* goes the other way (+1.93 against
  −0.30). Whether the Meter should read such a picture differently is the owner's to decide
  on sheets (`docs/features/lens-and-post.md`, Decisions).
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
- **After a frame the GPU failed to draw, the histogram already on screen stays as it was**
  (noticed 2027-01-01 while fixing which image a failed frame leaves to read; not reproduced
  with a real failure). The readers no longer take the failed frame's image, but nothing
  counts the histogram again or clears it until a later refresh (reopening the Color tab,
  the next good frame that is due one). Shows only after a picture is given up.
- **After an Undo in the middle of a Curve Editor drag, the rail's readout shows the undone
  time and value until the button is let go** (2027-01-01, code review of the fix for the
  rest of that drag; not tried). `railStatus` in `TimelineCurveEditor` reads the drag's own
  last values while the drag's state exists. Nothing is written; the readout is stale.
- **An Undo in the middle of a key's drag leaves the cursor where the drag carried it**
  (noticed 2027-01-01 while fixing the rest of that drag; so before the fix too). A dragged
  key that carries the cursor with it goes back on ⌘Z, the cursor doesn't: it isn't part
  of the document, so Undo has nothing to put back.
- **A test failed in four full runs, cause not found:**
  `ControlRegisterViewTests/aStopEditorKeepsItsControlsWhenItsStopChangesNumber` (2026-12-31,
  the first full run of review session C; and two full runs in a row on 2027-01-01, in the
  Curve Editor's bug session, while `CurveKeysTests` posted
  `NSWindow.didResignKeyNotification` for a window of its own; it passed alone and in the
  runs after). The stop's editor, a real popover on a window brought to the front, was not
  in the register after the press and the 10 s the test then waits ("the stop's editor
  opened"). Looked at on 2027-01-02, with the art copy running as before:
  - Two things make that exact failure on purpose, each a notice posted with the popover
    open: `NSWindow.didResignKeyNotification` for the test's own window, and
    `NSApplication.didResignActiveNotification`. The popover closes (it is a transient
    one) and stays closed. Neither was seen to happen by itself: the test's window has no
    title bar and never has the keyboard, and the test host was never the active app in
    the runs watched. A guess, and the lead left: started while someone is at the Mac the
    host may become the active app, and a click into another app then posts the second
    notice for real. Not tried: it takes the keyboard away from whoever is at the Mac.
  - Ruled out: a resign-key notice posted for another window (before the press, after it,
    and five more times with the popover open; and the old
    post put back in `CurveKeysTests` for four full runs, beside the one
    `UndoDuringDragTests` still posts: the only two such notices in the whole run where they were logged, both
    3 s or more before the press); a real alert run in the host with the popover open; another
    window of the host asking for the keyboard; the main thread held for 10 s while the press is
    answered.
  - Measured in full runs: the main thread's run loop goes up to 13 s without a pass in
    the run's first 20 s, so the test takes about 20 s and its first wait alone outlasts
    its 10 s; the popover was still found on the first look every time (0.1 s after the
    press at most).
  - Eight full runs, no failure. Nothing was changed for it.
  - Failed again in a full run later on 2027-01-02 (a branch that changed only comments
    and docs), with the same message; it passed in the next full run. Whether someone
    was at the Mac then wasn't noted.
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
- **Two tests that could fail by chance, not seen to** (found by reading, 2027-01-02; neither
  seen failing). The viewport tests' view can draw a frame of its own beside the ones a test
  asks for (the harness's `init` says so), and two tests have a stretch where one would fail
  them. A fix for both: take the view's delegate away for that stretch, as
  `ViewportRendererControlTests/waitForSamplesWaitsForNewSceneWhenSceneChangesMidWait` does.
  - `ViewportRendererTests/theMotionViewIsGrayOnceTheCameraStops` expects the picture to show
    motion after its one moving frame. A stray frame 0.15 s or more after that one was asked
    for (`stillDelay`; a full run has stalled the main thread for longer) restarts the Motion
    view: the picture is gray again, or not there yet and `picture()` throws.
  - `GradientDriverViewportTests/lightingUpAStopDimsTheRestAndKeepsEverySample`, at its end,
    clears the lit stop, waits for a capture, then calls `drawOneFrame`. A stray frame during
    the capture presents the new look, so `drawOneFrame` has nothing left to draw and fails
    after its 30 s ("no frame was drawn").

  The other three uses of `drawOneFrame` were read too: a stray frame changes nothing they
  check.

## From the outside review of 2026-12-30

An outside review (Gemini, at commit `ca8f8e89`) reported 55 points. Each was checked against the
code on 2026-12-31 by reading; none has been reproduced in the app, so a fix starts by
reproducing it (a failing test where one is possible). The numbers are the review's (`T2` is its
second tier). Where its suggested fix was found wrong or incomplete, the entry says what to do
instead. The owner chose to fix all of these before Batch F (owner, 2026-12-31), grouped into
sessions, one after another. All are done: sessions A (playback and the timeline), B (typed numbers and drags in the inspector), C (the renderer and the tests' own guards), D (distances inside the solid, and two color faults), E-1 (blends and files) and E-2 (the control channel), and the sessions of their own: #14 (padding a ramp for a blend), #3 (4D Slice on a Split-planes shape: the fix was tried and undone, and it is now a known limit in [shape.md](features/shape.md)), T2 #1 (Subsurface on a part-metal surface) and T2 #2 (a carried headlight's bulb, fixed in Step 78-2); none is left. Points found wrong or left on purpose are in
[ideas.md](ideas.md), "Not taken".
