# Tweaks

<!-- template:start intro -->
Tiny changes noticed while using or reading the project: a default, a label, a range, a stale
comment. They are done together in a `/light-step` session. An entry says what was seen, where and when, and what to do. A finished tweak is deleted from here in the
commit that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).
<!-- template:end intro -->

- **`docs/howto.md`, "Tests", doesn't say how to name a test that takes arguments**
  (2027-01-02, noticed while fixing glass on a part-metal surface). `scripts/test.sh
  Suite/name` adds only `()`, so a test with arguments named without its labels runs nothing;
  it needs `Suite/name(label:)`. Say so there, or have the script refuse a name that matches
  no test.
- **Two comments in the viewport tests' harness say more than is true** (2027-01-02, found
  while fixing the stale-frame test). A paused `MTKView` with `enableSetNeedsDisplay` can
  still deliver a tick, so "no display-link frames between the test's own" and
  `drawOneFrame`'s "Paused around it" don't strictly hold; a test that needs the view quiet
  takes its delegate away, as the stale-frame test now does. Correct the comments, and look
  at whether another viewport test leans on them.
