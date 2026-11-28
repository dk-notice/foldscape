# State

Updated: 2026-11-27
Current step: **0 — Skeleton** (not started)

## Decided

- Name: Foldscape (working name).
- Native macOS app: SwiftUI + Metal, Apple Silicon.
- UI: SwiftUI, including the inspector panels (not Dear ImGui).
- First formula family: KIFS (fold planes, rotate, scale, distance to a small shape).
  Mandelbox and pseudo-Kleinian come later.
- Rendering target: progressive path tracer with next event estimation, a sun with an angular size,
  a sky, thin-lens depth of field, and a post stack (tone map, curves, grain, vignette, chromatic aberration).
- Build step by step. Readable code and usable docs matter more than speed.
- A 2D Fractint-style app is a separate project for later.

## Open questions (settle in step 0)

- Minimum macOS version. Suggested: 14.
- Xcode project layout and test target setup.
- Git: local repository to start; remote later?
