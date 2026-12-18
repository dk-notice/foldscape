# Hand checks

Things no test covers and automated screen control can't reach: pop-up menus, right-click menus,
keyboard shortcuts, gestures, HDR brightness, and a real download. Each one has to be tried in the
app by a person. They are gathered here so they can be done in one sitting.

How to use it: open the app (`docs/howto.md`, "Build and run"), do an item, and compare with
"You should see". Then tell a Claude session the result. It writes the result under "How it was
checked" on the page named (or files a bug in `docs/bugs.md`) and deletes the item from here, in
the same commit.

When a step leaves something that only a person can check, it adds an item here, under its area.

## Darkroom shell & Inspector

- [ ] **Live-lit `LightBall`, Front/Rim, Angles & quick chips (step 52c):** open the **Light** tab,
  drag a light dot across the live-lit `LightBall` and hold **Solo**, click **Front** and **Rim**
  under the ball (and double-click a dot), expand and collapse **Angles** (and add two keys with
  different sun azimuths to confirm **Angles** auto-opens), click **Pure Black**, **Charcoal**,
  **Rim Lit**, and **Golden Hour** in Sky and **Chalk** / **Glazed** / **Gold** in Surface →
  Finish, and check contrast in both Darkroom and **View → Follow System Appearance** (Light mode).
  *You should see* smooth live sphere shading during drags with no UI stutter, crisp front vs rim
  illumination, active chip highlights, and one-step Undo (`⌘Z`) on every preset or side flip.
  → `docs/features/lights.md`, `docs/features/inspector.md`
- [ ] **Viewport Quality popover, panel toggles & Follow System Appearance (step 52a):** click the
  `32 · Denoise` toolbar pill and switch View, Samples, Denoise, and HDR; click the independent
  **Studio | Mix | Edit | Animate** toolbar pills (and press `⌥⌘B`, `⌥⌘M`, `⌃⌘I`, `⌃⌘T`) to verify
  each toggles only itself; pin a snapshot (`⌘B`) to confirm the bottom **Pins** strip opens
  automatically and hides/re-shows via the count pill or `⌥⌘P`; toggle **View → Follow System
  Appearance** in macOS Light mode and back. *You should see* a clean popover matching the window's
  theme, independent panel toggles, an immediately visible bottom Pins strip, and the floating
  Move/Pin pills staying legible over both light and dark chrome. → `docs/features/inspector.md`,
  `docs/features/studio.md`

## Visual hunting studio

- [ ] **Studio Drawer resize & Your Presets Rename/Delete (step 52b):** drag the trailing edge of
  the left Studio Drawer wider and narrower, double-click the divider to reset width, switch to
  **Vary** (`⌥⌘V`) to verify auto-widening beside the live canvas, save a test user preset (`+`),
  right-click it under **Your Presets** to test **Rename…** (including refusing a colliding name),
  and right-click **Delete** to confirm the alert and verify the file lands in Finder's Trash.
  → `docs/features/studio.md`
- [ ] **Camera-safe & visible Shape Variations / Mutate Shape:** load `Bioluminescent Cavern`, open
  Variations (`⌥⌘V`) → **Shape** at **Wild** strength, click **Roll Again** a few times, and click
  **Mutate Shape** repeatedly in the Shape tab. *You should see* no solid-red tiles, no red
  viewport, and no stranded totally-black frames, with your camera framing staying steady.
  → `docs/features/studio.md`

## Timeline and video

- [ ] *(Optional, hard to set up)* **Low disk space**: rendering a video to a nearly full disk
  asks before Render Anyway. → `docs/features/timeline-and-video.md`

## Release

- [ ] **A real download.** From the latest GitHub release, download the app, move it to
  Applications and open it. *You should see* it open normally, with no warning that it can't be
  checked. → `docs/features/releases.md`
