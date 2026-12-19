# Hand checks

Things no test covers and automated screen control can't reach: pop-up menus, right-click menus,
keyboard shortcuts, gestures, HDR brightness, and a real download. Each one has to be tried in the
app by a person. They are gathered here so they can be done in one sitting.

How to use it: open the app (`docs/howto.md`, "Build and run"), do an item, and compare with
"You should see". Then tell a Claude session the result. It notes the result in the commit that
deletes the item from here (or files a bug in `docs/bugs.md`); a limit the check found goes under
"Known limits" on the page named.

When a step leaves something that only a person can check, it adds an item here, under its area.

## Timeline and video

- [ ] *(Optional, hard to set up)* **Low disk space**: rendering a video to a nearly full disk
  asks before Render Anyway. → `docs/features/timeline-and-video.md`
