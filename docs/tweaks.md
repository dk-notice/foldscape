# Tweaks

<!-- template:start intro -->
Tiny changes noticed while using or reading the project: a default, a label, a range, a stale
comment. They are done together in a `/light-step` session. An entry says what was seen, where and when, and what to do. A finished tweak is deleted from here in the
commit that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).
<!-- template:end intro -->

- **Three docs pictures are slightly out of date** (seen 2026-12-22, running
  `scripts/docs-pictures.sh` on unchanged `main`): `feature-placement-placed.jpg` and
  `preset-tidal-monolith.jpg` differ from the committed ones in about 150 bytes by at most 3
  levels, `preset-kintsugi-basalt.jpg` across the picture by at most 11. Something merged after
  they were last made (2026-12-21) changed them; which change wasn't looked for. Run the script,
  look at the three, and commit them.
