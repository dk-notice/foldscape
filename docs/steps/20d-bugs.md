# Bugs after step 20 (2026-12-01)

Two bugs the step 20c reviews found, fixed in one short session.

## Half-typed numbers and inspector buttons

A number box sends its value only when it loses focus, and clicking a Mac button doesn't take
focus. Type 45 in Plane 3's Azimuth, click Remove on Plane 2: the value was lost or landed on the
wrong plane. Now every inspector button goes through `FileMenu.afterEditing` (sends the typed value,
then acts on the next run-loop turn), like the menus and strips already did: section Reset (once, in
`InspectorSection`), Add/Remove Plane, the Symmetry menu, Warm/Neutral/Cool, the gradient sets and
From planes. Pickers were left alone: the typed value and the choice are both kept, in either order.

Found on screen: `FileMenu.endTyping` used `NSApp.keyWindow`, which is nil while the app isn't
active, so in the background the typed value was dropped. It now ends typing in any window whose
first responder is the field editor (`NSTextView`).

No unit test: it's AppKit focus. Checked on screen (Plane 3 → Remove Plane 2 keeps 45 on the moved
plane, and Undo brings Plane 2 back; Scale 3.5 half-typed, then Fractal Reset → 2.75).

## Mouse wheel

A wheel has no gesture phases, so every click committed the camera: the inspector laid out per
click and, between keys, the first click added a key. Now a wheel event (no phase, no momentum
phase) calls `AppState.commitMovingCamera(afterStillFor: 0.25 s)`; any camera move or commit cancels
the wait, so a whole spin is one write. Trackpad scrolls and pinches still end on their phases.

Test: `CameraMoveTests/aMouseWheelSpinIsWrittenOnceItStops`.

## Try in the app

- Type a number in a plane's box, don't press Return, click Remove on the plane above: the number
  stays with its plane.
- With a mouse wheel between two keys, spin it: one key is added when the wheel stops, and Undo
  removes the whole spin.
