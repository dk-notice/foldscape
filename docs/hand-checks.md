# Hand checks

Things no test covers and automated screen control can't reach: pop-up menus, right-click menus,
keyboard shortcuts, gestures, HDR brightness, and a real download. Each one has to be tried in the
app by a person. They are gathered here so they can be done in one sitting.

How to use it: open the app (`docs/howto.md`, "Build and run"), do an item, and compare with
"You should see". Then tell a Claude session the result. It writes the result under "How it was
checked" on the page named (or files a bug in `docs/bugs.md`) and deletes the item from here, in
the same commit.

When a step leaves something that only a person can check, it adds an item here, under its area.

## Shape

- [ ] **Geode cutout (Slice & Sphere)**: on Shape → Cutout, switch Mode between Off, Slice, and Sphere on `Fractal Dodecahedron` and `Obsidian Geode`; drag Offset, Azimuth, Elevation, Radius, and Center; click Face Camera, Flip, Scoop Front, and Center after orbiting; mix an uncut scene with a sliced or scooped one in the Mixer or Timeline and check that the cut sweeps/grows smoothly without popping and undoes cleanly. → `docs/features/shape.md`

## Timeline and video

- [ ] *(Optional, hard to set up)* **Low disk space**: rendering a video to a nearly full disk
  asks before Render Anyway. → `docs/features/timeline-and-video.md`
