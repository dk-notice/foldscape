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

- [ ] **4D Slice (Step 55)**: open **Shape → 4D Slice**, turn **Enable 4D slice** on, drag **Unfold**
  from 0° to 360° (also try **Slice W**, **Center w**, and **Slice XW / YW / ZW**), check that
  **Center w** dims at Scale 1 and **Reset 4D Slice** restores defaults in one Undo, then key
  **Unfold** at 0° (0 s) and 360° (4 s) on the Timeline with Loop on and confirm a smooth,
  non-collapsing inside-out morph loop (and clean 3D ↔ 4D Mixer blending). → `docs/features/shape.md`

## Timeline and video

- [ ] *(Optional, hard to set up)* **Low disk space**: rendering a video to a nearly full disk
  asks before Render Anyway. → `docs/features/timeline-and-video.md`
