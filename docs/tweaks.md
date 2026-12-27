# Tweaks

<!-- template:start intro -->
Tiny changes noticed while using or reading the project: a default, a label, a range, a stale
comment. They are done together in a `/light-step` session. An entry says what was seen, where and when, and what to do. A finished tweak is deleted from here in the
commit that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).
<!-- template:end intro -->

## Workflow

- **A copy of the app for art sessions, apart from the step's build** (owner asked,
  2026-12-26, during Step 70e-1). Another agent making pictures launched the app from this
  checkout's `build/` folder while a step was being built there: `scripts/test.sh` refused to
  run until that copy quit, and the pictures came from the unfinished branch. To do: a script
  that builds `main` into a fixed folder outside the project (that evening's stand-in, made by
  hand: `~/Library/Caches/Foldscape/Art/`) and launches it with `--control` and a socket of its
  own; `scripts/land.py` refreshing it after each merge; one line in `AGENTS.md` telling every
  agent to run art from that copy, never from `build/`. Both copies still share the GPU, so a
  timing test can run slow while the other renders. Seen again during Step 70e-2
  (2026-12-27): computer use finds the app by its bundle ID and reached the art copy, not the
  step's build (`docs/howto.md`, "Only one Foldscape may run"), so the step's session quit the
  art copy by mistake and then could not drag in its own window at all. To settle with the
  script: how a step's check gets a window computer use can reach while an art copy runs (a
  bundle ID of its own for the art copy would do it), and a line in "Checking it works" to
  look at which copy is running (`pgrep -lf Foldscape.app`) before quitting one.
