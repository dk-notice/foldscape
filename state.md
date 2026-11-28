# State

Updated: 2026-11-27
Current step: **0 — Skeleton** (done: gradient renders and resizes correctly, checked by screenshot)
Next step: **1a — Orbit camera in the model**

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

## Open questions

- Step 1a on its own (camera in the model plus mouse controls) has nothing new to see until the
  ray-marcher arrives in 1b. Settle at the start of 1a: show the camera some other way (for example,
  live camera values on screen), or do 1a and 1b together.

## Notes

- The step 0 code was written before the review rule existed and hasn't been through `/simplify` or `/code-review`.
- Opening the project in the Xcode app doesn't change the hand-made project file (checked 2026-11-27).

## Machine setup notes

- `xcode-select` points at `/Applications/Xcode.app` (Xcode 27.2).
- Metal Toolchain downloaded (`xcodebuild -downloadComponent MetalToolchain`).
- The Claude app has Screen Recording permission, so Claude can screenshot and resize the app window to check visuals.
