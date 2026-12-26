# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **A short re-render to the same movie replaces the whole movie and removes kept frames**
  (Batch D end review, 2026-12-24; read, not run): the video record doesn't hold the stretch, so
  `video start out.mp4 from=2 to=4 on-existing=resume` after a full render with `keep-frames=on`
  counts as the same video: the 2-second movie replaces `out.mp4`, and with `keep-frames` off the
  stretch's frames are deleted from the kept set. The `same-video` refusal doesn't say a movie
  will be replaced. The dialog's Make Movie path does the same.
- **With scroll bars always shown, the inspector's left margin is cut and a heading's red dot
  with it** (seen in step 69b-1, 2026-12-25, on screenshots at 280 points; the Mac's "Show scroll
  bars" is set to Always; not tried on `main`, but the step didn't touch this code). When a
  tab's sections are taller than the window, the rows sit about 8 points further left than when
  they fit, the 12-point left margin shrinks to about 4, and the timeline's red dot beside a
  heading or a full-width row (drawn 10 points left of it) is no longer visible; dots inside
  tiles still show. A guess: the scroller takes its width from the scroll view, and the rows,
  laid out at the panel's full width, are centered in what is left (`Inspector.swift`).
- **Under `--control`, opening or closing an inspector section changes the real preferences**
  (seen in step 69c, 2026-12-26: `defaults read io.github.dk-notice.Foldscape` listed
  `section.spaceWarp` and the rest after a `--control` run had pressed their headings). The
  sections' open states are `@AppStorage` in `Inspector.swift`, which writes the standard
  preferences whatever suite `AppState.forLaunch()` set aside, so a check through the control
  channel leaves the owner's sections open or closed as it left them. Not tried: whether other
  `@AppStorage` values do the same.
- **A kernel the system can't compile quits the app** (Batch D end checks, 2026-12-24; seen only
  under Metal shader validation): when Apple's compiler process (`MTLCompilerService`) dies
  mid-compile, `Renderer.makePipeline` stops the app with a `fatalError`. Under validation the
  compiler ran out of memory 15 times in one run; never seen in a plain run. A gentler end
  (retry once, then a notice) would need a decision on what the viewport shows meanwhile.
