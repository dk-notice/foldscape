# Tweaks

<!-- template:start intro -->
Tiny changes noticed while using or reading the project: a default, a label, a range, a stale
comment. They are done together in a `/light-step` session. An entry says what was seen, where and when, and what to do. A finished tweak is deleted from here in the
commit that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).
<!-- template:end intro -->

- **One docs picture is slightly out of date** (seen 2026-12-22, running
  `scripts/docs-pictures.sh` on unchanged `main`): `feature-placement-placed.jpg` differs from
  the committed one in about 150 bytes by at most 3 levels (two retired preset pictures noticed
  in the same run were removed during preset curation). Something merged after it was last made
  (2026-12-21) changed it; which change wasn't looked for. Run the script, look at it, and commit
  it.
