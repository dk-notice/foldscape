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
- **`inspector.md` says three dropped instruments "can come back as ideas"; they are planned
  steps now** (2026-12-30, seen while tidying the plan). Its Decision on the tactile
  instruments lists the Kelvin Temperature Strip as dropped and says the exposure histogram
  and focus peaking "can come back as ideas if missed"; `docs/plan.md` has them as Steps 84,
  109 and 102. To do: say so in that Decision, naming the steps.
