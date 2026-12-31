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

## Inspector

Nothing waiting.

## Camera and navigation

Nothing waiting.

## Timeline and video

- [ ] **Zoom in while a clip plays** (the fixes of 2026-12-31): play a Turntable 360° loop, then
  scroll the mouse wheel, or pinch, in towards the shape. You should see the clip pause and the camera move
  closer. With **Custom Camera** on, the clip keeps playing and the camera still moves.
  → `docs/features/timeline-and-video.md`
- [ ] **Space right after a mouse-wheel scroll**: with a clip paused, scroll the mouse wheel to
  zoom and press Space within a quarter second. You should see the clip play on from the
  zoomed view. → `docs/features/timeline-and-video.md`
- [ ] **A pinch on the ruler cut short**: start a pinch on the timeline ruler and switch apps
  (⌘Tab) mid-pinch; come back and, with the cursor in view, press the strip's Zoom In button (the magnifier with a
  +). You should see the zoom centered on the cursor, not on where the pinch was. → `docs/features/timeline-and-video.md`
- [ ] **Undo while dragging a curve handle**: in the Curve Editor, drag a key's handle and press
  ⌘Z with the button held, then move on. You should see no other key's handle change.
  → `docs/features/timeline-and-video.md`
- [ ] *(Optional, hard to set up)* **Low disk space**: rendering a video to a nearly full disk
  asks before Render Anyway. → `docs/features/timeline-and-video.md`

## Visual hunting studio

Nothing waiting.
