# Bugs

Known faults that are not fixed yet. Each gets a short session of its own: reproduce it first, with
a failing test if at all possible, then fix it; the test stays (`docs/plan.md`, Part 2). An entry
says what was seen, where and when, whether it has been reproduced, and a first guess at the cause.
A fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in [features/](features/).

- **Export time guesses are far off** (owner, 2026-12-04; direction and which dialog not yet
  known): Render Final Image's and Render Video's "about …" can be badly wrong. Not reproduced yet.
  How it works now: `RenderProgress.estimatedSeconds` scales the window's smoothed GPU time per
  frame by export pixels ÷ window pixels × samples (× frames for a video). Likely causes, biggest
  first: (1) a video is guessed from the current view only, while a frame's cost changes a lot
  along a clip; (2) the window's time includes one sample per frame plus the present pass, while
  the export batches samples with no present pass (`FinalRender.run`), so it probably overstates;
  (3) the measurement can be stale or from a debug view (it is kept per preview/refine only);
  (4) a video frame's PNG save and the movie encode aren't counted; (5) heat slow-down and pauses
  while the window is dragged. Proposed fix: when the dialog opens, time a short trial through the
  export's own code (a few samples at the export settings); for a video, time about five frames
  spread over the clip at a small size and average them, then add a measured save time per frame
  and the encode. Show "measuring…" until it has a number. First, measure guess against actual
  on a still and on a clip that flies in, so the fix can be checked against those numbers.
  → planned as "export timing", with faster draft videos (`docs/plan.md`, before Batch 4).
- **Double-clicking the title bar doesn't zoom the window** (owner, 2026-12-04): macOS should
  zoom (or minimize, per System Settings → Desktop & Dock) on a double-click in the title bar or
  the toolbar's empty space; Foldscape does nothing. Not reproduced yet. First guess: the toolbar
  fills the title bar with controls and no empty space passes the double-click to the window, or
  the window (`DocumentWindow.swift`) handles it some other way.
- **Timeline row clipped in a narrow window** (seen in 27c's screenshot, window about 1000 points
  wide): the row's left end is cut off and Add Key / Delete Key show as "Ad…" / "Del…". The mixer
  line above fits. → housekeeping, or with step 38's lane rows.
- **A light dragged to the ball's rim from behind may come back in front** (seen while reading
  `LightBall.swift`, 2026-12-02; not reproduced): the side is re-read from the last position's z on
  each move, and at the rim z is ±0. → reproduce first, with a test.
- **Quit asks "Save changes?" after every edit was undone** (seen in step 34b's on-screen check,
  2026-12-04; not reproduced): a new Untitled window, four edits each undone from the Edit menu
  (Iterations, a fold plane's Azimuth, the sun's Brightness, the per-color finish checkbox), then
  Quit still asked to save. `hasUnsavedChanges` compares the whole scene, camera included, which
  undo doesn't cover; first guess: something not undone (the camera, or the swatch popover that a
  background drag closed) differs from `savedScene`. → reproduce first, with a test.
