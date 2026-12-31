# Tweaks

<!-- template:start intro -->
Tiny changes noticed while using or reading the project: a default, a label, a range, a stale
comment. They are done together in a `/light-step` session. An entry says what was seen, where and when, and what to do. A finished tweak is deleted from here in the
commit that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).
<!-- template:end intro -->

- **An agent's test run may leave the owner's preferences changed** (2026-12-30, a guess at
  the cause): the owner's app had **Trackpad Scroll Zooms** and **Invert Mouse Scroll Zoom**
  both on in its saved preferences, so a two-finger drag zoomed during the hand checks;
  who ticked them is not known. A `--control` launch uses temporary preferences and the art copy its own bundle ID, so
  the suspect is an agent opening the app without `--control`. To do: see whether a recipe in
  `docs/howto.md` has an agent do that; if one does, have it put a remembered preference back.
