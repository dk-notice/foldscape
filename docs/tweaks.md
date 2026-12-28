# Tweaks

<!-- template:start intro -->
Tiny changes noticed while using or reading the project: a default, a label, a range, a stale
comment. They are done together in a `/light-step` session. An entry says what was seen, where and when, and what to do. A finished tweak is deleted from here in the
commit that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).
<!-- template:end intro -->

- **inspector.md names a relabelled button** (2026-12-27, seen by step 71-1's fact-check):
  `docs/features/inspector.md`, "How to use it", says Cutout's link is **Edit Cut Face
  Material →**; step 70-2b relabelled it "Edit Cut Face in Surface" (`ControlRegister.olderNames`).
  Use the button's label as `Inspector+Cutout.swift` has it.
- **Viewport Quality's four pop-up menus are different widths** (2026-12-28, seen in step
  73-3's window picture): View, Samples, Preview and Target fps each end at a different place,
  though `ViewportQualityPopover.menuRow` says "all the same width" (the 146 pt frame is on the
  picker, which sizes to its title inside it). Make the four the same width and right-aligned.
