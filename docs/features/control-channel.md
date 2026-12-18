# Control channel

## What it does

Launched with `--control`, a running Foldscape window listens on a local UNIX-domain socket and
accepts plain-text commands from a terminal, script, or test harness via `scripts/control.sh`.
Commands drive `AppState` through the same actions as the menus, toolbar, and inspector: switch
presets, open or save scene files, orbit or frame the camera, trigger scoped mutations, open the
Variations grid, pin snapshots, toggle panels and viewing modes, wait for full-resolution samples to
converge, capture the viewport as a PNG, read the `NSWindow` number for full-window screenshots, and
quit cleanly.

Normal launches without `--control` open no socket and start no background queues.

```bash
open -n build/Build/Products/Debug/Foldscape.app --args --control
scripts/control.sh preset "Obsidian Geode"
scripts/control.sh wait-samples 64
scripts/control.sh capture shot.png
scripts/control.sh capture-window full-window.png
scripts/control.sh quit
```

## How to use it

Start Foldscape with `--control` (uses the default per-user socket
`$(getconf DARWIN_USER_TEMP_DIR)foldscape.sock`) or `--control <path>` / `--control=<path>` for a
custom socket path. The app prints the listening path to standard error, skips `Autosave/` recovery
and background backup writes so scripted runs neither block on restore alerts nor disturb a user's
crash backup, and removes the socket file on exit.

Send commands with `scripts/control.sh [--socket <path>] <command>` (a thin wrapper around macOS's
`nc -U` that resolves relative file paths against the caller's working directory and exits `0` on
success, `1` on an `error:` reply, missing socket, dropped connection, or `screencapture` failure,
and `2` on bad invocation):

| Category | Command | Reply / Effect |
|---|---|---|
| Inspection & capture | `help` | Lists every command and its syntax |
| | `state` | Single-line `key=value` snapshot (file, unsaved flag, workspace mode, appearance, panel states, mixer, timeline, lanes and keys, variations, pins, move target, Viewport Quality popover, shortcuts popover, view, effective samples/target and `sample-target`, preview flag, GPU ms, viewport pixels, denoise, HDR, camera) |
| | `window-id [main\|sheet]` | Main window's (or attached sheet's) `NSWindow.windowNumber` for `screencapture -o -x -l` |
| | `window-size [<w> <h>]` | Reads or resizes the outer window frame in points (`400..4096` × `300..4096`) |
| | `wait-samples [<1..16384> [<timeout-s>]]` | Wakes the viewport and waits until full-resolution refining reaches `<n>` samples (or the current effective target if omitted) for the *current* scene; errors immediately if `<n>` exceeds the active target (`sampleTarget`, `1` in debug views, or `128` during a final/video render); default timeout 60 s (`1..600`) |
| | `capture <path>` | Writes the current viewport image (denoised blend, post-processing, and debug views included) to an 8-bit sRGB PNG (`ok <w>x<h> <path>`) |
| | `capture-window <path> [main\|sheet]` | `scripts/control.sh` convenience: queries `window-id` and runs `screencapture -o -x -l` from the caller's shell |
| | `quit` | Replies `ok`, stops active renders, closes the socket, and quits without blocking on save alerts |
| Navigation & studio | `presets` | Lists built-in and user preset names, one per line |
| | `preset <name>` | Loads a preset (case-insensitive match) as one undo step |
| | `open <path>` | Opens `.foldscape`, `.json`, `.png`, or `.heic` via `SceneFile` without modal alerts |
| | `save <path>` | Writes `.foldscape`, updates `fileURL`, marks saved, and records recent files |
| | `camera [<yaw> <pitch> <dist> [<x> <y> <z>]]` | Prints camera if no args; sets orbit and optional target (rejects non-finite numbers, pitch outside `-89...89`, or `dist <= 0`; wraps yaw and clamps remaining values via `OrbitCamera.clamped()`) |
| | `reset-camera` | Resets camera to `OrbitCamera()` |
| | `frame` / `get-out` | Runs Frame Shape or Get Out and awaits the GPU probe result |
| | `mutate shape\|surface\|light [gentle\|medium\|wild]` | Runs scoped mutation (awaits the GPU camera-safety probe for `shape`, returning an error if cancelled or unresolved) |
| | `variations open [shape\|surface\|light]` / `variations close` | Opens the docked 3×3 `Vary` tab in the Studio Drawer (optionally switching scope) or leaves `Vary` (restoring the drawer's previous open state and tab) |
| | `pin` | Pins the current scene to the bottom `Pins` strip (auto-opening it) |
| | `undo` / `redo` | Runs one undo or redo step (`error:` when empty) |
| UI & viewing | `mode explore\|edit\|animate` | Switches workspace mode and applies its panel preset |
| | `appearance darkroom\|system` | Switches between Darkroom dark chrome and following macOS appearance |
| | `tab shape\|surface\|light\|camera` | Switches inspector tab and ensures the inspector is open |
| | `inspector on\|off` | Shows or hides the inspector |
| | `browser on\|off [presets\|forms\|vary]` | Shows or hides the Studio Drawer (and optionally switches tab; `symmetries` is accepted as an alias for `forms`) |
| | `pins on\|off` | Shows or hides the collapsible bottom Pins filmstrip |
| | `mixer on\|off [<0..1>]` | Shows or hides the standalone mixer bar (and optionally sets mix amount as an undo step) |
| | `timeline on\|off` | Shows or hides the standalone timeline strip |
| | `mixer-b <preset>` / `shuffle-b` | Loads a named preset into Mixer B, or runs Shuffle B |
| | `key add` / `lanes on\|off` | Adds a timeline key at the cursor / shows or hides timeline lanes |
| | `move camera\|light\|fractal` | Switches the floating viewport Move pill |
| | `quality on\|off` | Shows or hides the Viewport Quality popover |
| | `shortcuts on\|off` | Shows or hides the `?` Shortcuts & Gestures popover |
| | `view shaded\|normals\|steps\|depth\|distance\|albedo\|motion` | Switches the viewport debug view |
| | `samples <1..16384>` | Sets the viewport sample target |
| | `denoise on\|off` / `hdr on\|off` | Toggles MetalFX denoising or HDR highlights |

## How it works

`ControlChannel` opens a non-blocking POSIX `AF_UNIX` `SOCK_STREAM` listener driven by a
`DispatchSourceRead` source, combining the hardening rules from `antikythera` and `lepine`:

- **Per-user default path:** `confstr(_CS_DARWIN_USER_TEMP_DIR)` resolves macOS's private
  `/var/folders/.../T/` directory rather than shared `/tmp` or `$TMPDIR` (which apps launched via
  `open` or Finder may not inherit). Permissions are restricted to `0600` before `listen()`.
- **Safety guards:** `SIGPIPE` is ignored process-wide so disconnecting clients never terminate the
  app. Startup probes the address first (`someoneIsListening`) and refuses to hijack an active
  listener. Stale sockets from crashed runs are replaced only when `lstat()` confirms `S_IFSOCK`;
  regular files, directories, and symlinks are never deleted. `close()` uses `Synchronization.Mutex`
  to cancel the read source exactly once (whose cancel handler owns `Darwin.close(listener)` so no
  descriptor is double-closed or leaked on macOS) and checks the file's inode before `unlink()`.
- **Non-blocking accept & whole-line framing:** The accept source drains ready connections and
  hands each client socket to a concurrent background I/O queue, so a stalled or trickling client
  never blocks accepting other connections or ties up Swift's cooperative thread pool. Each
  connection reads one newline-terminated line up to 4096 bytes under a single 5-second deadline
  (updating `SO_RCVTIMEO` to the remaining time per byte). Valid lines dispatch asynchronously via
  `Task` to `@MainActor AppState.respondToControl(_:)`.
- **Zero render-hot-path overhead:** `MetalViewport` wires `@ObservationIgnored` `waitForSamples`
  and `captureViewport` closures onto `AppState`, and `DocumentWindow` records a weak `mainWindow`
  reference. During normal rendering `ViewportRenderer` checks only `!sampleWaiters.isEmpty` and
  writes nothing SwiftUI observes. `waitForSamples` verifies `lastInputs == currentInputs(for:)`
  before fulfilling, preventing a stale-scene race immediately after a preset or camera change, and
  `ViewportRenderer.deinit` cancels and fails any pending waiters so continuations never leak.
- **Viewport vs full-window capture:** `capture <path>` runs `Renderer.encodePresent` once on
  demand from `ViewportRenderer.lastPresented` into a temporary shared 8-bit sRGB texture
  (`headroom: 1`) and writes a PNG via `FinalImage.encode` off the main thread—needing no Screen
  Recording permission and working even when occluded. Full SwiftUI + Metal window screenshots use
  `window-id` paired with `screencapture -o -x -l` from the caller's shell
  (`scripts/control.sh capture-window`), which uses the caller's Screen Recording permission.

## Files

- `Foldscape/UI/ControlChannel.swift` — POSIX `AF_UNIX` listener (`DispatchSourceRead`), safety guards, framing, and `--control` argument parser.
- `Foldscape/UI/ControlCommand.swift` — command enum, line parser, `ControlError`, and `help` text.
- `Foldscape/UI/AppState+Control.swift` — `@MainActor` command execution and `state` formatter.
- `Foldscape/FoldscapeApp.swift` — `--control` startup (skipping `Autosave/`), shutdown, and prompt-free control-channel `quit`.
- `Foldscape/UI/AppState.swift`, `Foldscape/UI/AppState+Files.swift`, `Foldscape/UI/AppState+Framing.swift`, `Foldscape/UI/DocumentWindow.swift`, `Foldscape/UI/ContentView.swift`, `Foldscape/UI/MetalViewport.swift`, `Foldscape/Renderer/ViewportRenderer.swift` — `@ObservationIgnored` hooks, non-blocking file helpers, async framing helpers, weak window reference, on-demand viewport PNG capture, and sample waiter.
- `scripts/control.sh` — `nc -U` shell client with path resolution and `capture-window`.
- `FoldscapeTests/ControlChannelTests.swift` — `ControlChannelSocketTests`, `ControlCommandTests`, and `ControlDispatchTests`.

## How it was checked

- `ControlChannelSocketTests`: command round-trip, `0600` permissions, cleanup unlink, stale-socket replacement, active-listener refusal, non-socket refusal, inode-checked close, clean deallocation after `close()`, concurrent fast command while another client stalls, 4096-byte cap, unfinished-line deadline, trickling-byte whole-line deadline, and `--control` argument parsing.
- `ControlCommandTests`: parsing of every command form (including spaces and quoted arguments) and rejection of malformed inputs.
- `ControlDispatchTests`: UI/viewing state commands, `state` summary (including effective debug-view target and `sample-target`), presets/mixer/timeline/pin/mutate/undo/redo round-trips, async `mutate shape` probe success and nil failure, `shuffle-b`/`wait-samples`/`capture` dispatch, camera/reset/framing probes, save/open round-trips, `window-id`/`window-size` on an `NSWindow`, and `quit`.
- Launched `build/Build/Products/Debug/Foldscape.app --args --control`, ran `state`, `window-id`, `window-size`, `preset`, `tab`, `mixer-b`, `mixer`, `pin`, `key add`, `wait-samples 32`, `capture`, `capture-window`, `mutate shape gentle`, `undo`, `redo`, `view normals`, `wait-samples`, `capture`, and `quit` through `scripts/control.sh`; inspected the captured 1742 × 928 viewport PNGs and the full SwiftUI + Metal window PNG (toolbar, Studio Browser, viewport, Mixer/Timeline strip, and Inspector) and verified clean exit with no leftover socket or `Autosave/` files (one-off, Control channel).

## Not checked

- `window-id sheet` and `scripts/control.sh capture-window <path> sheet` with a modal `.sheet` dialog open.

## Known limits

- `capture <path>` writes the Metal viewport only (no SwiftUI toolbar, inspector, or overlays) and returns `error: no frame drawn yet` before the first frame is encoded or immediately after a restart before the next draw.
- `capture-window` requires macOS Screen Recording permission for the calling terminal or app.
- SwiftUI `.sheet` dialogs render in a child window (`window-id sheet`), separate from the main window (`window-id main`).
- UNIX socket paths on macOS are limited to 103 UTF-8 bytes (`sockaddr_un.sun_path`).
- `wait-samples` times out if the window is minimized or hidden on another Space where macOS stops ticking `MTKView`.

## Decisions

- **Off-by-default UNIX socket with POSIX sockets + `DispatchSourceRead` + `Synchronization.Mutex`:** local per-user access only, zero third-party packages; using a non-blocking `DispatchSourceRead` (with a concurrent I/O queue) instead of a blocking `Thread` + `shutdown(listener, SHUT_RDWR)` avoids Darwin's `ENOTCONN` accept-thread leak and keeps stalled clients from blocking concurrent commands. (Control channel; owner, 2026-12-17.)
- **Separate in-app viewport `capture` and shell `capture-window`:** running `Renderer.encodePresent` into a shared texture gives exact, permission-free, occlusion-proof viewport PNGs without adding ScreenCaptureKit to the app, while `window-id` + `screencapture -l` captures full SwiftUI + Metal chrome using the caller's existing Screen Recording permission. (Control channel; owner, 2026-12-17.)
- **Stale-scene check in `wait-samples` and awaited GPU actions:** checking `lastInputs == currentInputs(for:)` and awaiting `frame`, `get-out`, and `mutate shape` prevents sequential scripts from racing ahead of a scene change or probe without adding any `@Observable` writes to the frame loop. (Control channel; owner, 2026-12-17.)
- **Skip `Autosave/` and save prompts under `--control`:** skipping `startAutosaving(to: .standard)` when `--control` is active prevents scripted launches from blocking on crash-recovery alerts or overwriting/deleting an interactive session's backup, while control-channel `quit` exits cleanly without save modals. (Control channel; owner, 2026-12-17.)
