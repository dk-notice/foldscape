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
