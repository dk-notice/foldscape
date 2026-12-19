# Hand checks

Things no test covers and automated screen control can't reach: pop-up menus, right-click menus,
keyboard shortcuts, gestures, HDR brightness, and a real download. Each one has to be tried in the
app by a person. They are gathered here so they can be done in one sitting.

How to use it: open the app (`docs/howto.md`, "Build and run"), do an item, and compare with
"You should see". Then tell a Claude session the result. It notes the result in the commit that
deletes the item from here (or files a bug in `docs/bugs.md`), naming **who** checked (`owner`,
`agent via --control`, or `agent via AXUIElement`) and **what** was exercised—never an unattributed
"checked by hand"; a limit the check found goes under "Known limits" on the page named.

When a step leaves something that only a person can check, it adds an item here, under its area.

## Shape

- [ ] **Step 53 — Smoothness slider, Mixer & Timeline**: in `Inspector → Shape → Fractal`, drag
  the **Smoothness** bar (`0…0.6`), type a value above `0.6` (up to `2`), and click Fractal's
  **Reset** — sharp V-creases should round cleanly into organic curves without artifacts and reset
  to `0`. Load a second preset into Mixer B and sweep the Mix slider between a smooth shape and a
  sharp one (smooth transition with no jump), then key two **Smoothness** values on the Timeline
  and play back (red dot on the row, smooth interpolation). → `docs/features/shape.md`

## Timeline and video

- [ ] *(Optional, hard to set up)* **Low disk space**: rendering a video to a nearly full disk
  asks before Render Anyway. → `docs/features/timeline-and-video.md`

## Files and presets

- [ ] **Duplicate preset Replace confirmation**: save a user preset (e.g. from a Pin as `Pin 1`),
  then save another preset with the same name (`Pin 1` or `pin 1`). You should see a warning alert
  asking `Replace “…”?` with **Cancel** as the default (pressing Return cancels without overwriting;
  clicking **Replace** overwrites the preset and updates the list). → `docs/features/files-and-presets.md`

## Visual hunting studio

- [ ] **Empty variation tile & Mutate beep**: on an extreme/empty scene where `Mutate` cannot find
  a visible candidate, clicking **Mutate Shape** or **Mutate Light** should play the system beep
  and leave the scene unchanged; opening the **Vary** tab should draw empty, non-clickable tiles
  for unresolved slots instead of duplicating another tile or the base scene. → `docs/features/studio.md`
- [ ] **Forms tab thumbnails during Inspector drag & smooth Iterations after Presets**: open the
  Studio Drawer's **Forms** tab and drag any Inspector slider (e.g. Scale or Exposure) — all 12
  symmetry tiles should stay visible throughout the drag and refresh smoothly on release without
  blanking to spinners. Switch to **Presets**, let **Fossil Reliquary** or **Glazed Celadon**
  render its thumbnail, load it, wait a moment, and drag **Iterations** — the slider should track
  smoothly without main-thread compile hitches. → `docs/features/studio.md`
