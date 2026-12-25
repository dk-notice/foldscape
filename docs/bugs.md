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
- **A kernel the system can't compile quits the app** (Batch D end checks, 2026-12-24; seen only
  under Metal shader validation): when Apple's compiler process (`MTLCompilerService`) dies
  mid-compile, `Renderer.makePipeline` stops the app with a `fatalError`. Under validation the
  compiler ran out of memory 15 times in one run; never seen in a plain run. A gentler end
  (retry once, then a notice) would need a decision on what the viewport shows meanwhile.
- **`FinalRenderTests/stopWhilePausedEndsTheRender` fails now and then in a full run**
  (2026-12-24, step 67c-1, first seen while about 50 kernels were compiling): "the render was
  still waiting 10 s after Stop". On 2026-12-25 (step 67c-3) it failed in 11 of 24 full runs: 8
  of 19 that came after a shader edit and 3 of 5 with nothing to compile; alone it passes. Guess, from reading: the
  test's fixed 10 s wait is too short while other tests hold the main thread, not a fault in
  Stop (`isStopping` is only touched on the main actor and the pause loop checks it every 50 ms).
  A steadier test is written out in [tweaks.md](tweaks.md), "Tests-still-lean pass".
