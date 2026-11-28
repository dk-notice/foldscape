# State

Updated: 2026-11-27
Current step: **1c — Debug views** (done: every view checked by screenshot, tests pass, reviewed, merged).
**Step 1 is complete.**
Next step: **2 — First KIFS** (Menger-style `distanceEstimate()`, iteration count as a function constant,
first reference-image test). Steps 2 and 3 were swapped; see `docs/plan.md`.

## Decided

- Name: Foldscape (working name).
- Native macOS app: SwiftUI + Metal, Apple Silicon.
- **Minimum macOS 26.** Every Apple Silicon Mac can run it, and it unlocks shader logging and the MetalFX
  denoiser. We use the classic Metal API, not Metal 4.
- **Xcode project with synchronized folders**, hand-made, no generator tool. Shared scheme `Foldscape`.
- **One test target, `FoldscapeTests`, using Swift Testing**, hosted in the app so tests can use the GPU.
- **Git:** `main` plus one branch per step, merged when the step is done. Remote: private GitHub repo
  https://github.com/dk-notice/foldscape (`origin`).
- Code lives in `Foldscape/{Model,Renderer,Shaders,UI}`; the repo root holds the project, docs and reference.
- Swift 6 with main-actor isolation by default (`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`).
- Bundle ID `local.foldscape.Foldscape`, signed to run locally (no developer account).
- UI: SwiftUI, including the inspector panels (not Dear ImGui).
- First formula family: KIFS. Mandelbox and pseudo-Kleinian later.
- Rendering target: progressive path tracer with next event estimation, a sun with an angular size,
  a sky, thin-lens depth of field, and a post stack.
- Build step by step. Readable code and usable docs matter more than speed.
- **Working rules (revised 2026-11-27):** the owner doesn't review code; they approve plans by what
  they'll see, and check results in the app. A step is done when it works on screen (screenshot), tests pass,
  it has had `/simplify` or `/code-review`, and docs are current. Docs are written for future sessions.
  Glossary dropped. Licensing rules dropped (private project, not shared or sold). Details in `CLAUDE.md`.
- A 2D Fractint-style app is a separate project for later.
- **1a visibility:** a live camera readout plus a debug sky (grid, horizon, sun), not 1a+1b together.
- **Camera controls:** drag orbit, right/Shift-drag pan, scroll or pinch dolly, Option-scroll field of view,
  View → Reset Camera (⌘0). Double-click is kept free for focus in step 7. Details in `docs/steps/01a-camera.md`.
- One window for now (New Window removed; closing it quits the app); the camera readout stays as a debug view.
- Scroll/swipe "up" dollies closer (owner confirmed it feels right).
- **1b marcher** (details in `docs/steps/01b-sphere.md`): the formula lives only in
  `Shaders/DistanceEstimate.h` (`distanceEstimate()` + `boundingRadius`); rays are clipped to the bounding
  ball instead of a max distance; hit tolerance is one pixel's width; 256 max steps, running out counts as a
  hit; tetrahedron normals; simple sun + sky-fill lighting.
- **1c debug views** (details in `docs/steps/01c-debug-views.md`): Shaded, Normals, Steps, Depth, Distance
  Estimate on View → ⌘1–⌘5, with a key overlay bottom-left. The choice is a plain uniform
  (`FrameUniforms.debugView`), not a function constant, because it changes no loop. It lives in `AppState`, not the
  model (not saved, not undone). Camera inside the shape is detected (`MarchEnd::startedInside`) and shown dark red.
- **Plan order (2026-11-27):** First KIFS is now step 2, scene model + inspector is step 3, so the marcher meets
  a real fractal sooner. Step 3's model includes the fractal settings from step 2.
- **Camera math** is documented in `docs/math.md`, "The camera".
- **Colour:** shading is in linear light; the drawable is sRGB, so the GPU encodes on write.
- **Default window 1440×930 points**, the shape of the owner's screen (1728×1117 points).
- **Trying a change:** Claude builds, then gives the owner a one-line `open …/Foldscape.app` command to run, not "open Xcode and press ⌘R".

## Open questions

- None.

## Notes

- The step 0 code was reviewed along with step 1a (`/code-review` on the 1a branch).
- Step 4 (save/load) must clamp camera values on load: a saved pitch of ±90° gives NaN rays.
- The owner should confirm ⌘1–⌘5 and the View-menu checkmark: Claude can't press ⌘-shortcuts or read
  checkmarks in the background (it switched views through the menu items, which work).
- If the path tracer (step 5) shares the main kernel, check whether the debug-view branch costs registers;
  if so, make the debug view a function constant.
- `maxSteps` is a plain shader constant. If it becomes user-adjustable, make it a function constant (CLAUDE.md rule).
- `FrameUniforms.time` is unused since the gradient went; kept for later animation. Remove it if still unused at step 5.
- Shift/right-drag pan, Option-scroll and pinch can't be driven by Claude's automation; the owner checked
  them by hand (2026-11-27) and they work.
- Opening the project in the Xcode app doesn't change the hand-made project file (checked 2026-11-27).

## Machine setup notes

- `xcode-select` points at `/Applications/Xcode.app` (Xcode 27.2).
- Metal Toolchain downloaded (`xcodebuild -downloadComponent MetalToolchain`).
- The Claude app has Screen Recording permission, so Claude can screenshot and resize the app window to check visuals.
- Background computer-use can drag, scroll and use menus in Foldscape (bundle `local.foldscape.Foldscape`). Launch the built app from `build/Build/Products/Debug/Foldscape.app`.
