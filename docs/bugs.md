# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **A kernel the system can't compile quits the app** (Batch D end checks, 2026-12-24; seen only
  under Metal shader validation): when Apple's compiler process (`MTLCompilerService`) dies
  mid-compile, `Renderer.makePipeline` stops the app with a `fatalError`. Under validation the
  compiler ran out of memory 15 times in one run; never seen in a plain run. A gentler end
  (retry once, then a notice) would need a decision on what the viewport shows meanwhile.
