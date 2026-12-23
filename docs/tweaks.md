# Tweaks

<!-- template:start intro -->
Tiny changes noticed while using or reading the project: a default, a label, a range, a stale
comment. They are done together in a `/light-step` session. An entry says what was seen, where and when, and what to do. A finished tweak is deleted from here in the
commit that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).
<!-- template:end intro -->

- **Antigravity's sandbox retries** (Gemini, after Step 65b, 2026-12-22): in its default sandbox,
  git writes (`commit`, `checkout -b`, `fetch`), `scripts/test.sh` and renaming the session each
  fail once before succeeding with `BypassSandbox: true`. Add a line to
  `.agents/rules/foldscape.md` saying to use the bypass for those from the first call.
- **`state.md`'s time for `scripts/docs-pictures.sh` is old** (2026-12-22): "Test speed left as
  it is" gives 50 s, measured 2026-12-06; Gemini reported about 3.5 minutes after Step 65b.
  Measure it, and put the current figure there.
