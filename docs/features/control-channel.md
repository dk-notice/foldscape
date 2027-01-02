# Control channel

## What it does

Launched with `--control`, a running Foldscape window listens on a local UNIX-domain socket and
accepts plain-text commands from a terminal, script, or test harness via `scripts/control.sh`.
Commands drive `AppState` through the same actions as the menus, toolbar, and inspector: switch
presets, open or save scene files, orbit or frame the camera, measure the distance to the surface at
the middle of the picture, apply a partial scene edit written as JSON, trigger scoped mutations, open the
Variations grid, pin snapshots, toggle panels and viewing modes, list the inspector's controls (and its open popovers) and work one by name (press a button, set a number, checkbox or color, choose a menu item), list and invoke menu-bar items, read and answer open alerts and sheet dialogs, read back the last on-screen notice, read the timeline as JSON (its keys, a key's settings, the scene a video shows at any time), direct it (length, cursor, play, loop, lanes, ruler zoom) and edit its keys at an exact time (add, set, move, copy, delete, clear, easing, turns, handles), render the timeline as a video to a folder or movie path (check, start, status, wait, stop), wait for full-resolution samples to
converge, capture the viewport as a PNG, render a final PNG at an exact size independent of the window, read the `NSWindow` number for full-window, sheet, or alert screenshots, and
quit cleanly.

Normal launches without `--control` open no socket and start no background queues.

```bash
open -n build/Build/Products/Debug/Foldscape.app --args --control
scripts/control.sh preset "Gossamer Cage"
scripts/control.sh patch '{"material":{"roughness":0.2,"metal":1}}'
scripts/control.sh probe-center
scripts/control.sh eyedropper pick 0.5 0.5
scripts/control.sh light-click place 0.5 0.5
scripts/control.sh tab light
scripts/control.sh controls
scripts/control.sh press Add Light
scripts/control.sh choose Kind = Local
scripts/control.sh set Lights/Radius = 0.5
scripts/control.sh key add shape@3 '{"fractal":{"scale":2.4}}'
scripts/control.sh keys shape
scripts/control.sh eval 1.5 fractal.scale camera.yaw
scripts/control.sh video start "out/my loop.mp4" format=h264 size=1280x720 fps=24
scripts/control.sh video wait
scripts/control.sh wait-samples 32
scripts/control.sh capture shot.png
scripts/control.sh render "House of Windows.png" 1680 2100 512
scripts/control.sh capture-window full-window.png
scripts/control.sh quit
```

## How to use it

Start Foldscape with `--control` (uses the default per-user socket
`$(getconf DARWIN_USER_TEMP_DIR)foldscape.sock`) or `--control <path>` / `--control=<path>` for a
custom socket path. The app prints the listening path to standard error, isolates `AppState`
preferences in memory (`MemoryDefaults`; nothing is left on disk), skips `NSDocumentController`
Open Recent recording, skips `Autosave/` recovery and background backup writes so scripted runs
neither block on restore alerts nor disturb interactive preferences, recent files, or crash
backups, and removes the socket file on exit.

Send commands with `scripts/control.sh [--socket <path>] <command>` (a thin wrapper around macOS's
`nc -U` that resolves relative file paths against the caller's working directory and exits `0` on
success, `1` on an `error:` reply, missing socket, dropped connection, or `screencapture` failure,
and `2` on bad invocation):

| Category | Command | Reply / Effect |
|---|---|---|
| Inspection & capture | `help` | Lists every command and its syntax |
| | `state` | Single-line `key=value` snapshot (file, unsaved flag, workspace mode, appearance, panel states, mixer, `mixer-tracks` and `mixer-weights`, timeline, lanes, empty-lanes, curves, curve-param, auto-key, custom-camera, cursor time and keys, variations, pins, move target, Viewport Quality popover, shortcuts popover, clean-canvas flag, Undo History popover and `history-index`, `preview-res`, `fps-floor`, view, effective samples/target and `sample-target`, preview flag, GPU ms, viewport pixels, `aspect` (the [aspect lock](aspect-lock.md): `free`, `9:16`, a Custom shape by its numbers), `guides` (the [composition guides](composition-guides.md) drawn now: `none`, or names such as `thirds,center-cross`), `light-guide` (the [Light Guide](light-guide.md) drawn now: `none`, or its bulb's and aim's places in the picture, such as `bulb:0.412,0.305/aim:0.5,0.5/ring`, or `line` when neither middle is in front of the camera), denoise, HDR, and the camera, written as `camera` prints it) |
| | `window-id [main\|sheet\|alert]` | Main window's, attached sheet's, or open modal alert's `NSWindow.windowNumber` for `screencapture -o -x -l` |
| | `window-size [<w> <h>]` | Reads or resizes the outer window frame in points (`400..4096` × `300..4096`) |
| | `wait-samples [<1..16384> [<timeout-s>]]` | Wakes the viewport and waits until full-resolution refining reaches `<n>` samples (or the current effective target if omitted) for the *current* scene; errors when the GPU fails to draw the picture; errors immediately if `<n>` exceeds the active target (`sampleTarget`, `1` in debug views, or `128` during a final/video render); default timeout 60 s (`1..600`) |
| | `capture <path>` | Writes the current viewport image (denoised blend, post-processing, and debug views included) to an 8-bit sRGB `.png` file (`ok <w>x<h> <path>`); refuses other extensions and refuses stale frames when the scene changed since the last draw; errors when the GPU failed to draw the frame |
| | `render <path.png> <w> <h> <samples> [adaptive\|uniform]` | Renders a raw 8-bit sRGB [final PNG](final-render.md) with the frozen `shownScene` embedded at exact dimensions (`16..16384` × `16..16384`) and sample target (`1..2048`, adaptive by default unless `uniform` is given), independent of the window or display; replies `ok <w>x<h> samples=<done> <path>` only after saving; reports busy, cancelled, invalid, or failed jobs without a dialog |
| | `capture-window <path> [main\|sheet\|alert]` | `scripts/control.sh` convenience: queries `window-id` and runs `screencapture -o -x -l` from the caller's shell |
| | `quit` | Replies `ok`, closes the client socket, then aborts any open modal, stops active renders, closes the listener, and quits without blocking on save alerts |
| Navigation & studio | `presets` | Lists built-in and user preset names, one per line |
| | `preset <name>` | Loads a preset (case-insensitive match) as one undo step |
| | `open <path>` | Opens a regular `.foldscape`, `.json`, `.png`, or `.heic` file off the main thread via `SceneFile` without modal alerts (refuses other extensions and directories) |
| | `save <path>` | Writes `.foldscape` (refuses other extensions), updates `fileURL`, and marks saved (skips Open Recent under `--control`) |
| | `camera [<yaw> <pitch> <dist> [<x> <y> <z>]]` | Prints the camera if no args: `yaw=-126.0 pitch=24.0 dist=5.6 target=0.0,0.0,0.0 fov=42.0`. Every number is written the shortest way that reads back as the same value (a deep zoom's distance reads `dist=0.000145`, or `dist=2.7e-05` when smaller), so the reply's yaw, pitch, distance and target sent back as arguments put the camera exactly where it was, looking the same way (the field of view isn't an argument and stays as it is). With args, sets orbit and optional target and replies `ok` and the camera (rejects non-finite numbers, pitch outside `-89...89`, or `dist <= 0`; wraps yaw and clamps remaining values via `OrbitCamera.clamped()`). `reset-camera`, `frame` and `get-out` reply with the camera the same way |
| | `reset-camera` | Resets camera to `OrbitCamera()` |
| | `frame` / `get-out` | Runs Frame Shape or Get Out and awaits the GPU probe result |
| | `meter` | Runs the Meter ([Lens and post](lens-and-post.md), "The Meter") and awaits it: `ok exposure=2.25 bright-end=1.2221`, the Exposure now set and the picture's bright end as it was shown before (linear light before the tone curve). Pauses a playing clip first. An error in a debug view, on a picture with no light, or when the picture changed during the reading |
| | `probe-center` | Marches the one ray through the middle of the picture on screen and replies `ok hit=true distance=<d> inside=false` (the surface, or the ground if shown, `<d>` from the camera along its forward axis, with up to seven significant digits: `2.31416`, `0.000145`, `2.7e-05`), `ok hit=false inside=false` (sky), or `ok hit=false inside=true` (the camera is inside the shape); changes nothing in the scene (like every command that reads it, it first commits a number being typed in the inspector) |
| | `eyedropper at <x> <y>` | What the gradient ramp's eyedropper shows for a point of the picture (`0..1` across and down): `ok value=<driver> position=<0..1 along the ramp>` (plus ` below-min` or ` above-max` in Clamp mode), or `ok none` where the gradient gives less than half the color (sky, ground, a face mostly under Upward Tint, a cut face in its own color) or in a debug view. Reads the picture on screen; changes nothing |
| | `eyedropper pick <x> <y> [new]` | The eyedropper's click there, as one undo step: `ok added <stop> position=<p>`, `ok found <stop>` (a stop already sits there; it is lit up on the fractal instead), or `ok none`; `new` adds even on a stop (Shift-click). An error when the ramp is full. The stop stays lit up, as after `eyedropper highlight`, until `eyedropper highlight off` (the mouse's own click puts it out when the pointer next moves), or, with the ramp on screen, until a stop is removed (undoing the add included) or the Palette section leaves the screen |
| | `eyedropper highlight <stop>\|off` | Lights up on the fractal the part a gradient stop colors (stop numbers from 1), as resting the pointer on its pin does: `ok highlight <stop>` or `ok highlight off`, an error for a stop the ramp doesn't have; `capture` and `capture-window` show it |
| | `eyedropper mask at <x> <y>` | The Material Mask's pattern at a point of the picture (step 70e-2): `ok value=<pattern value> weight=<0..1, how much of the accent the band gives it>`, or `ok none` off the fractal (sky, ground), in a debug view other than Material Mask, or before the first picture. An error with the mask off. Reads the picture on screen; changes nothing |
| | `eyedropper mask pick <x> <y>` | The mask eyedropper's click there, as one undo step: the band's Position becomes the pattern's value at that point, kept inside Position's range (`ok position=<p>`), or `ok none` where `eyedropper mask at` answers none. An error with the mask off |
| | `eyedropper mask histogram` | The histogram on the mask's band bar: `ok span=<low>..<high> bins=128 filled=<bins in use> peak=<pattern value> below=<share> above=<share> heights=<one digit 0–9 per bin>`, or `ok none` with no fractal in view or in a debug view other than Material Mask. `span` is the pattern values at the bar's two ends. An error with the mask off. Both histograms are of the settled picture: right after a change send `wait-samples 1` first, since while the new picture's first frame is being drawn the reply is the last histogram counted, which may be of a much earlier picture, or `ok none` |
| | `light-click aim\|place\|highlight <x> <y>` | A click with one of the shown light's In picture tools at a point of the picture (`0..1` across and down), as one undo step (step 82): `ok <tool> point=<x>,<y>,<z> normal=<x>,<y>,<z>` (the surface point found and the way it faces as measured, before Place and Highlight turn it to face the camera; up to seven significant digits), plus ` distance=<d>` for a local light (its Distance, from the spot it aims at; `distance-to-aim=` until step 82-2). An error on the sky, with the camera inside the shape or while the shape's shader is still preparing, and for a tool the shown light doesn't take (Aim and Place need a Local light, no tool works on a headlight), when the picture changed while the surface was measured, and before the window's renderer is ready. Works whether or not the tool's switch is on; pauses a playing clip |
| | `eyedropper histogram` | The histogram over the gradient ramp: `ok bins=128 filled=<bins in use> peak=<0..1 along the ramp> below-min=<share> above-max=<share> heights=<one digit 0–9 per bin>`, or `ok none` without a gradient-colored fractal in view. It is of the settled picture: right after a change send `wait-samples 1` first, since while the new picture's first frame is being drawn the reply is the last histogram counted, which may be of a much earlier picture, or `ok none` |
| | `patch <json>` | Merges a partial scene edit onto the live scene as one undo step (`Patch Scene`): `patch {"material":{"roughness":0.2}}` changes that one value. Uses a scene file's `scene` keys (`fractal`, `placement`, `lighting`, `ground`, `material`, `lens`, `post`); values are clamped like a loaded file's; replies `ok patch`, or `ok patch (no change)`. Refuses `camera`, a key the scene doesn't have (`error: unknown key 'material.roughnes'`; inside a list's entry, `unknown key 'lighting.lights[0].brightnes'`), a `null`, a number out of a `Double`'s range, and a value of the wrong type |
| | `mutate shape\|surface\|colors\|finish\|light [gentle\|medium\|wild]` | Runs scoped mutation (pauses playback and awaits the GPU safety/brightness probe in every scope, returning an error if cancelled or unresolved) |
| | `variations open [shape\|surface\|colors\|finish\|light]` / `variations close` | Opens the docked 3×3 `Vary` tab in the Studio Drawer (optionally switching scope) or leaves `Vary` (restoring the drawer's previous open state and tab) |
| | `pin` | Pins the current scene to the bottom `Pins` strip (auto-opening it) |
| | `undo` / `redo` | Runs one undo or redo step (`error:` when empty) |
| UI & viewing | `mode explore\|edit\|animate` | Switches workspace mode and applies its panel preset |
| | `appearance darkroom\|system` | Switches between Darkroom dark chrome and following macOS appearance |
| | `tab fractal\|transform\|color\|surface\|light\|world\|camera\|post` | Switches inspector tab and ensures the inspector is open. `shape`, the tab before it was split, still answers as `fractal` |
| | `inspector-width <280..420>` | Sets the inspector panel's width in points, as dragging its divider does, and ensures the inspector is open (a window under 1050 pt wide still shows at most 340 pt) |
| | `inspector on\|off` | Shows or hides the inspector |
| | `browser on\|off [presets\|forms\|vary]` | Shows or hides the Studio Drawer (and optionally switches tab; `symmetries` is accepted as an alias for `forms`) |
| | `pins on\|off` | Shows or hides the collapsible bottom Pins filmstrip |
| | `mixer on\|off [<0..1>]` | Shows or hides the standalone mixer bar (and optionally sets mix amount as an undo step) |
| | `mixer-tracks on\|off [shape\|surface\|lights\|sky=<0..1> ...]` | Shows or hides the mixer's Tracks line (seen only while the mixer bar shows: `mixer on`), and sets the weights named, together one undo step, "Change Mixer Weights"; the reply lists all four weights. Weights are refused, with nothing changed, where the window's tiles are off: B empty, between keys, or while playing |
| | `timeline on\|off` | Shows or hides the standalone timeline strip ([reading and directing it](#the-timeline) has its own commands) |
| | `mixer-b <preset>` / `shuffle-b` | Loads a named preset into Mixer B, or runs Shuffle B |
| | `key add` / `key duplicate` / `lanes on\|off` / `empty-lanes on\|off` | Adds or duplicates a timeline key at the cursor ([at an exact time](#editing-keys): `key add shape@3`) / shows or hides timeline lanes / shows or hides empty lanes |
| | `quick-loop turntable\|unfold4d\|colorflow\|pingpong` / `close-loop` / `stretch-keys` | Applies a 1-click Quick Loop, closes the loop by copying Key 1 to the end, or stretches keys to fill the clip length |
| | `time [<seconds>]` / `auto-key on\|off` / `custom-camera on\|off` | Moves the paused timeline cursor (alone, reads it back exactly: `time=1.2345`) / toggles Auto-Key / toggles Custom Camera preview override |
| | `curves on\|off [<parameter-id>]` / `smooth-tangents` / `init-keys` | Toggles the Spline Curve Editor (optionally selecting a numeric parameter id) / runs `Smooth Tangents` / runs `Init Keys [0,1]` |
| | `move camera\|light\|fractal` | Switches the floating viewport Move pill |
| | `quality on\|off` | Shows or hides the Viewport Quality popover |
| | `shortcuts on\|off` | Shows or hides the `?` Shortcuts & Gestures popover |
| | `clean-canvas on\|off` | Enters or exits Clean Canvas (`Tab`) without overwriting saved panel preferences |
| | `history on\|off` / `history-jump <index>` | Shows or hides the Undo History popover (`⌥⌘Z`), or jumps directly to a recorded history state index |
| | `preview-res auto\|full\|720p\|540p\|360p\|180p` / `fps-floor 30\|60\|120` | Sets the moving-preview resolution preset or adaptive Auto frame-rate floor |
| | `view shaded\|normals\|steps\|depth\|distance\|albedo\|motion\|mask` | Switches the viewport debug view |
| | `samples 16\|32\|64\|128\|256\|512\|1024` | Sets the viewport sample target to one of the Viewport Quality picker's choices |
| | `denoise on\|off` / `hdr on\|off` | Toggles MetalFX denoising or HDR highlights |

### The inspector's controls

`patch` changes a value without touching its control. These four commands work the controls
themselves, so a script can show that a button, slider or menu does its job.

| Command | Reply / Effect |
|---|---|
| `controls` | One line per control now showing in the inspector, top to bottom: `Section/Name`, its kind (`button`, `toggle`, `number`, `color`, `menu`), its value, and `enabled` or `disabled`, separated by tabs; a menu has one more field, `items: A \| B \| C` |
| `press <control>` | Presses a button, flips a checkbox or switch, or toggles a color swatch's editor popover open or closed |
| `set <control> = on\|off` | Ticks or clears a checkbox or a section's switch (`(no change)` when it is already so) |
| `set <control> = <number>` | Sets a slider row, number tile, number box or stepper, in the units the row shows. The reply gives the value the row then shows, so a clamped number is visible |
| `set <control> = <r> <g> <b>` | Sets a color swatch (linear light, as scene files store it); a light's open color editor also takes a temperature in kelvins, `set Sun Color/Temperature = 3200` (`Light Color/Temperature` for an extra light or the headlight) |
| `choose <control> = <item>` | Picks an item of a pop-up menu or segmented picker by its title (`...` is read as `…`, as `menu` and `answer` read it); an item in a submenu is `Submenu > Item` |

### The timeline

The first table reads the timeline and directs it without changing a key; [Editing
keys](#editing-keys) changes them, and [Rendering a video](#rendering-a-video) renders them.

**Naming a key.** A `<key>` is a row and a time, `shape@3`, or the start of its id,
`id:7f3a9c1e` (four characters or more, from `keys`; the id is saved in the file and stays when
the key is retimed). A `<row>` is a track (`camera`, `placement`, `shape`, `surface`, `lights`,
`sky`, `lens`, `post`), a lane (`lane:camera`, `lane:shape`, `lane:surface`, `lane:light`,
`lane:look`) or `all`, as on the strip, but it needs no lane to be open or showing. Two keys at
the same time on different tracks are `shape@3` and `sky@3`; `all@3` is both. A time within
0.01 s of a key names it, as the cursor does.

| Command | Reply / Effect |
|---|---|
| `timeline info` | JSON: `length`, `cameraPath`, `cursor` (the playing time while playing), `onKey`, `playing`, `loop`, `autoKey`, `tracks` (each track's `keys` count and `times`), the `selection` (`row`, `time` and `id` of the key the strip's key controls act on: `row` is `all` when no lane's or track's key is selected, and the id is then the first track's key there; `null` off a key and while playing), `notInVideo`, and the `strip` (`showing`, `lanes`, `emptyLanes`, `openLanes`, the `rows` shown, `curves` and `curveParameter`, and `zoom`, `null` while the strip is hidden) |
| `keys [<row>]` | JSON: the clip's `length` and `keys`, a list of every key of every track, or of the row's tracks, in track order, each with `track`, `id`, `time`, `easing` (`steady`, `ease`, `hold`), `turns`, `inHandle` and `outHandle` (`{"dx", "dy"}` or `null`), and `changes` (false for a key drawn hollow) |
| `key show <key> [<path> …]` | JSON: `row`, `time` and `keys`, a list (of one for a track's key) with each key as in `keys` plus its `settings`, only its own track's; with paths, `values` in their place. On `all@…` or a lane there is one entry per track keyed there, each answering for the paths its track holds; a path none of them holds is an error |
| `eval <seconds> [<path> …]` | JSON: `time`, `keyed`, and the `scene` a video's frame at that time is rendered from, or just the `values` at the paths. Moves nothing: not the cursor, the selection or the document. A time past the clip's length is an error |
| `length [<seconds>]` | Reads or sets the clip's length (`1..3600`, one undo step). It can't end before its last key: the reply gives the length stored |
| `play` / `pause` | Plays from the cursor (from the start when the cursor is at the end), or stops on the frame shown. `play` is refused with no keys or during a render |
| `loop on\|off` / `camera-path smooth\|straight` | The Loop switch (a viewing choice) / the camera's path through its keys (one undo step) |
| `go start\|end` / `go prev\|next [<track>]` | Moves the cursor to the start, the end, or the key before or after it (the start or the end where there is none), and replies `ok go next time=4 on-key=true`. With a track, `prev` and `next` keep to that track's keys and select the key there, as an inspector heading's ◀ ▶ do; where that track has none that way it is an error |
| `key select <key>` | Moves the cursor to the key and selects its row, showing the lanes and opening a two-track lane if needed. A Camera or Surface key's row is its lane (`lane:camera`) |
| `lane open\|close shape\|light\|look` | Opens a lane into its two tracks' rows, or closes it; the reply lists the rows now shown (an open lane's rows show only with `lanes on`, and for a lane without keys only with `empty-lanes on`) |
| `zoom in\|out\|fit` | Presses the ruler's zoom buttons; the reply gives the zoom (1 shows the whole clip). Needs the strip showing |
| `preview commit\|discard` | With Auto-Key off, an edit between keys is only previewed. `commit` keys the tracks that hold such a tweak, at the cursor, as one undo step (an error when none is waiting); `discard` drops the tweaks. Moving the cursor to another moment (`time`, `go`, `key select`) or `play` drops them too, as in the window: commit first |

```bash
scripts/control.sh keys surface
scripts/control.sh key show surface@0 material.gradientOffset
scripts/control.sh eval 3 camera.yaw material.gradientOffset
scripts/control.sh go next shape
scripts/control.sh key select sky@0
```

```json
{
  "keyed": true,
  "time": 3,
  "values": {
    "camera.yaw": -18,
    "material.gradientOffset": 0.3
  }
}
```

- **Paths** name a value as a scene file's `scene` does, the names `patch` takes:
  `fractal.scale`, `lighting.fog`, a list's item by its place from 0
  (`lighting.lights[0].brightness`). A path may name a whole part (`camera`). An unknown path is
  an error that lists the names there.
- **What a video shows.** `eval` reads the timeline at exactly that time, as a video frame does
  (frame `n` is `eval` at `n ÷ frame rate`). The window can show more, listed under
  `notInVideo`: `tweaksNotKeyed` (the tracks with an Auto-Key-off tweak waiting),
  `customCamera`, and `mixer` (a mix on the key at the cursor). A paused cursor within 0.01 s of
  a key shows that key; `eval` doesn't snap. With no keys (`"keyed": false`) `eval` gives the
  live scene, and there is no video to render.
- **Numbers** are written the shortest way that reads back as the same value: a scale set to
  1.716 reads `1.716`.

#### Editing keys

Each names its key as above (`shape@3`, `all@3`, `id:7f3a9c1e`; `key add` a row and a time,
`key clear` a row), so none depends on what is selected or which lanes show, and none moves the
cursor. Only `key clear` reads where the cursor is. Like every edit, one sent while the clip
plays stops it on the frame shown first; a refused one leaves it playing.

| Command | Effect |
|---|---|
| `key add <row>@<seconds> [<json>]` | A key in each of the row's tracks that has none there, holding what the clip shows at that time (a track without keys: the live scene), so the picture doesn't jump; the `<json>` is laid over it. Where every track of the row is keyed already it is an error: use `key set` |
| `key set <key> <json>` | Changes the values the `<json>` names in that key and leaves its others. On `all@3` or a lane, each track's key takes its own part |
| `key move <key> <seconds>` | Retimes the key (on a row of several tracks, each track's key there, together). It keeps its place among its track's keys: a time at or past a neighbour is an error |
| `key copy <key> <seconds>` | A key at that time with the same settings and easing (not its turns or handles), past other keys if need be. Onto a key of the same track it replaces that key's settings |
| `key delete <key>` / `key clear <row>` | Removes the key (each track's key there) / every key of the row's tracks. A track left without keys keeps, as the live scene's, the settings it showed there (`clear`: at the cursor) |
| `key ease <key> steady\|ease\|hold` | The key's easing; as in the window, this clears its custom handles |
| `key turns <key> <whole turns>` | Whole turns on the way to the next key, `-20..20`, on a Camera or Placement key that has a next key |
| `key handle <key> in\|out <dx> <dy>` / `key handle <key> reset` | A cubic Bézier timing handle, each number `0..1`: `in` shapes the arrival from the key before, `out` the departure to the next / back to the easing's own curve |

```bash
scripts/control.sh key add all@0
scripts/control.sh key add camera@6 '{"camera":{"yaw":0}}'
scripts/control.sh key turns camera@0 1
scripts/control.sh key add shape@3 '{"fractal":{"scale":2.4}}'
scripts/control.sh key copy shape@0 6
scripts/control.sh key ease shape@3 ease
```

```json
{
  "changed": true,
  "edit": "add",
  "keys": [
    {
      "changes": true,
      "easing": "steady",
      "id": "b0113253-0b4f-44a1-bccb-d7bfc928889e",
      "inHandle": null,
      "outHandle": null,
      "time": 3,
      "track": "shape",
      "turns": 0,
      "values": {
        "fractal.scale": 2.4
      }
    }
  ],
  "notes": [],
  "row": "shape",
  "undo": "Add Shape Key"
}
```

- **The `<json>`** is a partial edit as `patch` takes it, under the same names, and may name
  `camera` for a Camera key. Every value it names must belong to a track the edit keys:
  `key set shape@3 {"material":…}` is an error that says `material` is a surface value. Values
  are clamped like a loaded file's, and the reply's `values` give them as stored. The shell
  needs the JSON in single quotes.
- **One undo step, or refused whole.** An edit that can't be done as asked (a key that isn't
  there, a misspelled name, a time past the clip's end, a move past a neighbour) changes
  nothing. The reply's `undo` is the step's name in the Edit menu, or `null` when nothing
  changed. Changing the camera a Camera key already holds makes no undo step, since cameras are
  never undone (a note says so, also when the same edit changed other values and so did make a
  step: undo then leaves the camera). That covers `key set` and a `key copy` onto a Camera key
  already there. Adding, moving or deleting a Camera key, and a copy that makes a new one, are
  undone like any other.
- **The reply** is JSON: `edit`, `row`, `changed`, `undo`, the `keys` it made or changed as
  `keys` lists them (with `values` for a `<json>`), `removed` for `delete` and `clear`, and
  `notes`, one line for each thing adjusted on the way:
  - `key add` and `key copy`: a time within 0.01 s of a moment joins it, and one closer than
    0.02 s is kept 0.02 s away (`asked 4.015 s: stored at 4.02 s, …`); with no room to stand
    0.02 s from both neighbours it joins the nearer;
  - `key move`: a time closer than 0.02 s to its own track's neighbour is kept 0.02 s away, and
    one closer than 0.02 s to another track's key joins that moment;
  - a key added inside a spin shares its turns with the key before, and a deleted key hands
    its turns on (`the camera key at 0 s now has 0 turns (it had 1)`);
  - an easing change, a neighbour set to Hold, or a deleted neighbour clears custom handles
    (`… lost its custom out-handle`), and a key left last in its track has 0 turns;
  - a copy that replaced a key's settings, and a track left with no keys.
- **A tweak not keyed** (Auto-Key off) makes every key edit an error until it is kept or
  dropped with `preview commit|discard`: the window's own key edits drop it without a word.

### Rendering a video

`video` renders the timeline to a path given by name: a folder for a PNG sequence, or a `.mp4`
file (`.mov` for ProRes) for a movie, whose frames go in a folder beside it (`clip.mp4` →
`clip frames/`). It is the Render Video dialog's render ([Timeline and
video](timeline-and-video.md)) without the dialog, its file panel or its questions: what the
dialog would ask is answered on the command line, or the command is refused with an error that
names the option to add.

| Command | Reply / Effect |
|---|---|
| `video check <path> [<option>=<value> …]` | JSON, and nothing is written and no frame of the video rendered: the `path` and `framesFolder`, the `settings` in effect, the `frames` (`count`, `first`, `last`, `seconds`, and `toRender`), what is `existing` there (`frames`: `none`, `same-video` or `other-video`; `framesDone`; `movie`), the `disk` (`neededBytes` at most, `freeBytes`, `low`), `notes`, and `wouldStart` with the `refusal` when it wouldn't. With `estimate=on` also an `estimate` (`seconds`, and a `note` such as `up to about 2 min`), from the dialog's short trial render, which takes a few seconds and is not run while another render is |
| `video start <path> [<option>=<value> …]` | Starts the render and replies as soon as it is under way, with `video check`'s JSON, `"started": true` in place of `wouldStart` and `refusal`. What `check` reports as a `refusal` is here an error, and nothing starts |
| `video status` | JSON: `"state": "idle"` before any video; while one runs `rendering`, `stopping` or `making-movie`, with `frames`, `framesDone`, `runFraction` (of this run's own work) and `secondsLeft`; afterwards the last video's report (below) |
| `video wait [<timeout-s>]` | Waits for the video under way to end, then replies with its report. A video that failed is an `error:` line (`video status` still has the report). With a timeout (`1..86400` s; none unless given), still rendering then is an error and the render carries on. Only one waits at a time: a newer `video wait` ends an older one with an error |
| `video stop [now]` | Stops after the frame under way, or `now` at once, dropping that frame; finished frames stay. While the movie is being made either one stops it, and every frame stays. Replies at once: `video wait` gives the report |

| Option | Values (the Render Video dialog's; left out, the first listed) |
|---|---|
| `format=` | `png`, `png16`, `h264`, `hevc10`, `prores` |
| `size=` | `hd` (1920 × 1080), `720p`, `4k`, `window`, `window2x`, or `<w>x<h>` (each side `16..16384`; an odd side is made even). The names mean these sizes whatever the aspect lock; a destination's size is given as `<w>x<h>` |
| `half=` | `off`, `on` (Draft: half size) |
| `fps=` | `30`, `24`, `25`, `60` |
| `samples=` | `32`, `8`, `12`, `16`, `64`, `128`, `256`, `512` |
| `adaptive=` | `on`, `off` (it runs only above 16 samples: `settings.adaptive` says whether it will) |
| `from=`, `to=` | Seconds; the whole clip. A time past the clip's end is an error |
| `keep-frames=` | `off`, `on`: keep a movie's frames after it is saved (a movie format only) |
| `on-existing=` | `resume`, `restart` or `replace`: what to do with frames or a movie already there (below). Left out, anything there is a refusal |
| `low-disk=` | `allow`: start although the frames could take more than the disk has free. Left out, too little disk is a refusal |

An option left out takes the value above, not what the Render Video dialog last held, so the
same line always means the same video; the dialog's own choices are left as they were.

| At the destination | no `on-existing` | `resume` | `restart` | `replace` |
|---|---|---|---|---|
| Nothing | starts | starts | starts | starts |
| Frames of this same video | refused | renders the missing frames (none missing: straight to the movie) | deletes the stretch's frames, renders all | as `restart` |
| Frames of another video (another timeline, size, frame rate, samples or format) | refused | refused | refused | deletes the stretch's frames, renders anew |
| A movie at the path and no frames | refused | refused: nothing to resume | renders, then replaces the movie | as `restart` |
| A movie at the path, and frames of this same video outside the stretch | refused | refused: the movie is most likely longer than the stretch | renders the stretch again, then replaces the movie with the stretch's | as `restart` |

Only Foldscape's own files in the frames folder are ever deleted: `frame_00000.png` on, a
half-written `frame_….partial.png` or `movie.partial.…` left by an earlier run, and the folder's
`video.foldscape` and `video-render.json`, which every start writes anew. A `video.foldscape`
with no `video-render.json` beside it isn't a render's own, so that folder counts as holding
another video (`other-video`) and only `on-existing=replace` writes over it. A movie is made only
when every frame of the stretch is there, checked by reading it back, and only then put at its
path, in place of whatever file was there (and its frames removed, unless `keep-frames=on` or
the folder holds frames outside the stretch, below).

A stretch (`from=`, `to=`) rendered to the path of a movie whose frames were kept would put a
shorter movie in its place, and `resume` doesn't agree to that: the refusal says which frames
the new movie would hold. Give the stretch a movie path of its own, or `on-existing=restart`.
A stretch stopped part-way there is carried on with `restart` too, which renders its frames again.

Whenever the folder holds frames outside the stretch, whichever video they were rendered for,
the stretch's frames stay in the folder with them after the movie is made, even with
`keep-frames=off`: removing them would cut a hole in a kept set. `video check` says so under
`notes`, and the report's `framesFolder` names the folder.

A stretch to the path of a movie whose frames are gone needs `restart` like any movie there;
what the old movie held isn't known, so the refusal and the note say which frames the new one
will hold.

`replace` with `from=` or `to=` deletes only that stretch's frames. Another video's frames
outside it stay, and from then on count as this video's, so a later `resume` of a longer stretch
would keep them: the reply's `notes` say so when it happens. Use an empty folder for a whole new
video.

**The report** of a finished video is read back from the file: a movie's `width`, `height`,
`frameRate`, `seconds`, `frames` (counted to the end) and `codec` (`avc1` H.264, `hvc1` HEVC,
`apch` ProRes 422 HQ) are what the movie file holds, not what was asked for. A PNG sequence's
size is its first frame's and `frames` the files there; a PNG holds no frame rate, so that and
`seconds` come from the request. A stopped or failed video reports `framesDone` of `frames`, its
`framesFolder`, and for a failure the `error`.

```json
{
  "bytes": 12710744,
  "codec": "avc1",
  "format": "h264",
  "frameRate": 24,
  "frames": 144,
  "framesFolder": null,
  "height": 720,
  "path": "/Users/me/foldscape/build/acceptance demo/six second loop.mp4",
  "seconds": 6,
  "state": "finished",
  "width": 1280
}
```

**A whole animation by commands.** Six seconds that loop: the camera goes once round while the
shape's scale eases to 2.4 and back. The render is stopped part-way and resumed, and ends as a
144-frame H.264 movie at a path with spaces:

```bash
open -n build/Build/Products/Debug/Foldscape.app --args --control
mkdir -p "build/acceptance demo"
scripts/control.sh length 6
scripts/control.sh key add all@0
scripts/control.sh key copy all@0 6
scripts/control.sh key turns camera@0 1
scripts/control.sh key add shape@3 '{"fractal":{"scale":2.4}}'
scripts/control.sh key ease shape@3 ease
scripts/control.sh video check "build/acceptance demo/six second loop.mp4" format=h264 size=1280x720 fps=24 samples=32 estimate=on
scripts/control.sh video start "build/acceptance demo/six second loop.mp4" format=h264 size=1280x720 fps=24 samples=32
scripts/control.sh video status
scripts/control.sh video stop
scripts/control.sh video wait
scripts/control.sh video start "build/acceptance demo/six second loop.mp4" format=h264 size=1280x720 fps=24 samples=32 on-existing=resume
scripts/control.sh video wait
scripts/control.sh quit
```

### Menus, alerts, dialogs and notices

| Command | Reply / Effect |
|---|---|
| `menus [<Menu [> Submenu]>]` | Lists menu-bar items (`Menu > Item` or `Menu > Submenu > Item`), `enabled` or `disabled`, and `checked` when ticked, separated by tabs (after refreshing SwiftUI's dynamic menus) |
| `menu <Menu > Item>` | Invokes a menu-bar item by its `>`-separated title path (case-insensitive, matching `...` to `…` and `'` to `’`), refusing disabled items and submenus; replies immediately with `(alert: "…")`, `(dialog: "…")`, or `(panel: "…")` when the item opens a modal or sheet |
| `alert` | Reports the open modal `NSAlert`, file panel (`NSOpenPanel`/`NSSavePanel`), or SwiftUI sheet dialog (`Render Final Image` / `Render Video`): `kind`, `title:`, `message:`, `field:` (when an alert has a text box), and `buttons:` tagged with `(default)`, `(cancel)`, `(destructive)`, or `(disabled)`; replies `none` when nothing is open |
| `answer <button> [= <text>]` | Answers an open alert or sheet dialog by button title (optionally filling an alert's text field first, e.g. `answer Save = Pin 1`), or cancels a file panel (`answer Cancel`); appends `(alert: "…")`, `(panel: "…")`, or `(dialog: "…")` if answering opens a follow-up modal |
| `notice [clear]` | Reads back the viewport HUD notice (`showing: <text>` while visible, `last: <text>` after it auto-clears, or `none`), or clears both with `notice clear` |

While a modal alert or file panel is open, non-modal commands fail immediately with `error: an alert is open ("…"): read it with 'alert' or answer it with 'answer'` instead of blocking; `alert`, `answer`, `notice`, `window-id`, `quit`, and `help` keep responding normally.

```bash
scripts/control.sh choose Symmetry = Octahedral
scripts/control.sh choose Form = Face: Octahedron
scripts/control.sh set Enable Fog = on
scripts/control.sh press Fog/Reset
```

- **Only what is showing is listed:** the current tab (`tab world`), open sections (`press Fog
  section`), rows not hidden by another setting. A section's header is `<Title> section`
  (value `open` or `closed`), its switch `Enable <Title>`, a sub-group `<Title> group`.
- **Undo:** an edit to the scene is one undo step, as the click or drag would be. The camera's
  rows make none (the camera isn't undone), nor does a viewing choice (a tab, the light or
  grade picker, opening a section).
- **Names:** the row's label, case ignored. Where several controls showing share a label
  (`Reset`, `Radius`), give the section too: `Fog/Reset`. A bare shared label is refused with
  the list of matches. Fold planes are `Folds/Plane 2/Azimuth`, a fold transform's tiles
  `Fold Transforms/After/Rotation X`, a material driver's tiles
  `Material Mask/Metal/Min`, an effect's own tiles `Light Through/Backlight/Depth`, and a heading's ◀ ◆ ▶ (shown while its track has keys)
  `Lights/Previous Light key`, `Add Light key`, `Next Light key`. The rows of the picked
  light are the only light rows showing: pick another with `press Show Light 2` (the Light
  Stack's rows are named by place, whatever the kind: `Show Sun`, `Light 1 On`,
  `Solo Light 1`, `Light 1 Brightness`, then `Solo Sky Light`, `Sky Brightness`,
  `Solo Emissive`, `Emissive Brightness`; with no headlight, `Headlight On` adds one).
- **A name from before a control was relabelled or moved still finds it** (`ControlRegister.olderNames`):
  step 70-2a split Surface's Finish section and relabelled rows of it, so `set Translucency = 0.2`
  answers `ok set Light Through/Backlight = 0.2`, and `Finish/Metal driver/Min` or `Material Drivers/Metal/Min` (the section the Material
  Mask replaced in step 70e-1) is `Material Mask/Metal/Min`. Step 71-1 split Light's Sky section in four, so `set Sky/Halo = 0.5` answers `ok set Sky Light/Halo = 0.5` (`Sky brightness` is a name in use again since step 71b-2a: with Lights open it is the Light Stack's tile, `Lights/Sky Brightness`, the same number as `Sky Light/Brightness`), `Separate backdrop` is `Backdrop/Enable Backdrop` (on World since step 71-2, so `tab world` first), and two sections on Light have a `Brightness`, the backdrop's being World's: name the section (`Lights/Brightness`). Step 72-2 split Post in six, so `set Post/Bloom = 0.3` answers `ok set Bloom/Bloom = 0.3`, `Tone Curve group` is the Tone Curve section's heading and `Reset Curve` its Reset; `Post/Reset` is gone (each section has its own). A name now in use always wins over an older one. A control
  that is gone has no older name: the Satin and Polished Stone buttons and the `More finishes…`
  menu; the `Headlight` button, the `Light` picker and the shown light's `On` checkbox, whose
  place the Light Stack's rows took in step 71b-2a (`press Headlight On` adds a headlight, `set Light 1 On = off` switches a light); and Gold and Copper, once buttons, are items of a menu (`choose Metal colors = Gold`).
  The Metal and Glass materials' buttons are `Material/Metal material` and
  `Material/Glass material`, since `Metal` and `Glass` alone are Finish's and Light Through's
  numbers.
- **A disabled control refuses** (`error: 'Finish/Coat roughness' is disabled`), as does the
  wrong verb for a control's kind, or a menu item that isn't there (the error lists the items).
- Each command waits for the window to redraw before replying, so the next `controls` shows
  the rows the action revealed or removed.

## How it works

`ControlChannel` opens a non-blocking POSIX `AF_UNIX` `SOCK_STREAM` listener driven by a
`DispatchSourceRead` source, hardened against socket hijacking, descriptor leaks, and stalled clients:

- **Per-user default path:** `confstr(_CS_DARWIN_USER_TEMP_DIR)` resolves macOS's private
  `/var/folders/.../T/` directory rather than shared `/tmp` or `$TMPDIR` (which apps launched via
  `open` or Finder may not inherit). Permissions are restricted to `0600` before `listen()`.
- **Safety guards:** `SIGPIPE` is ignored process-wide so disconnecting clients never terminate the
  app. Startup probes the address first (`someoneIsListening`) and refuses to hijack an active
  listener. Stale sockets from crashed runs are replaced only when `lstat()` confirms `S_IFSOCK`;
  regular files, directories, and symlinks are never deleted. `close()` uses `Synchronization.Mutex`
  to cancel the read source exactly once (whose cancel handler owns `Darwin.close(listener)` so no
  descriptor is double-closed or leaked on macOS) and checks the file's inode before `unlink()`.
- **Non-blocking accept, concurrency cap & whole-line framing:** The accept source drains ready connections and
  hands up to 16 concurrent client sockets to a concurrent background I/O queue (rejecting extra
  connections immediately and backing off 100 ms on `accept()` errors such as `EMFILE` instead of
  spinning), so stalled or trickling clients never block accepting other connections, exhaust file
  descriptors, or tie up Swift's cooperative thread pool. Each connection reads one newline-terminated
  line up to 4096 bytes under a single 5-second deadline (updating `SO_RCVTIMEO` to the remaining
  time per byte). Valid lines dispatch asynchronously via `Task` to `nonisolated AppState.respondToControl(_:)`,
  which handles modal-safe commands on the main run loop's `.commonModes` and runs all other commands on `@MainActor` (committing any focused inspector number field via `FileMenu.finishEditing()` before mutating
  commands). After writing `"ok\n"` and closing the `quit` client socket, `ControlChannel`'s
  `onReplyWritten` callback schedules clean shutdown on the main run loop's `.commonModes` with no fixed delay.
- **Zero render-hot-path overhead:** `MetalViewport` wires `@ObservationIgnored` `waitForSamples`
  and `captureViewport` closures onto `AppState`, and `DocumentWindow` records a weak `mainWindow`
  reference. During normal rendering `ViewportRenderer` checks only `!sampleWaiters.isEmpty` and
  writes nothing SwiftUI observes. `waitForSamples` verifies `lastInputs == currentInputs(for:)`
  before fulfilling, preventing a stale-scene race immediately after a preset or camera change, and
  `ViewportRenderer.deinit` cancels and fails any pending waiters so continuations never leak.
- **`patch` merges into the scene's own JSON:** `ScenePatch` writes the live scene out with `JSONEncoder`, lays the patch over it (an object key by key; a number or a list, such as the gradient's stops, whole), reads the result back with `JSONDecoder`, and clamps it. The decoder so always sees every key, and a section the patch doesn't name is handed back untouched. A patch key missing from the patched scene written out again is taken for a misspelling, and is an error. A `null` is refused too: the decoder reads it as a missing key, which takes a default. The edit then goes through the same `AppState` path as an inspector edit, so with timeline keys it follows Auto-Key as a slider would: with Auto-Key off, a value on a track keyed elsewhere is only previewed, the reply is still `ok patch`, and there is no undo step.
- **The inspector's controls (and popovers) register themselves:** under `--control`, `AppState` holds a `ControlRegister`. Every inspector button, picker, menu, stepper, checkbox, slider row, number tile, number box and color swatch writes an entry into it each time SwiftUI builds the control: its section and name, its value, whether it is enabled (read from the environment, so any `.disabled` above it counts), and the closure a click runs. The entry leaves when the control leaves the screen. The buttons, pickers, menus and steppers are the registering types of `RegisteredControls.swift` (`ControlButton`, `ControlPicker`, `ControlMenu`, `ControlStepper`, `ControlToggle`); `SliderRow`, `ScrubField`, `NumberField` and `ColourSwatch` register inside themselves. An entry is written only between the control's `onAppear` and `onDisappear`, so a view SwiftUI builds without showing leaves nothing behind. Color swatch editors (including gradient stop pins in `GradientRampEditor`) register under their own section prefixes (`<Swatch>/…`) only while open, and clear their section (`ControlRegister.removeSection`) as soon as dismissal starts so rapid reopening never hits fading-out duplicates; `press` on a swatch or stop pin toggles its popover open or closed. A stop's editor that turns to another stop while open (its `Position` carried the stop past a neighbor, or another pin was pressed) keeps its controls, renamed to the new number (`Gradient Color 2/Position` becomes `Gradient Color 4/Position`). (`Palette Library` and inline `Tune` sit on the Color tab, registering under `Palette Library/…` and `Tune Gradient/…` while open.) `press`, `set` and `choose` call the registered closure (`press` and `choose` a turn of the main queue after the command's own run-loop block, as `menu` invokes its item and `answer` presses a dialog's button, so a button that opens an alert itself can't hold the reply: `ControlAlertAndNoticeTests.aButtonThatOpensAnAlertItselfStillRepliesAtOnce`), which is the button's own action (most begin with `FileMenu.afterEditing`), a picker's own binding, or for a number the same begin-drag, set, end-drag a click on the bar makes: one undo step. The register is not observed and a normal launch has none, so the rows then register nothing. Each entry also records where its control sits in the scrolling content (with open popovers grouped last), which gives `controls` its top-to-bottom order. After acting, a command waits for the main run loop to settle (`ControlAlert.performAndWaitForUI` or `AppState.viewsUpdated`) before replying. `press` and `choose` reply at once when the button or menu item opens an alert, naming it (`ok choose Palette Library/My Palettes (alert: "Save Palette")`): the Palette Library's My Palettes menu is the inspector menu whose items ask a question (step 70d): `choose Palette Library/My Palettes = Save Current Gradient…`, then `answer Save = Reef`; a saved palette's items are `Reef > Rename…`, `Reef > Replace with Current Gradient…` and `Reef > Move to Trash…`, and its tile is pressed as `My Palettes/Reef`, a section of its own, so one named like a built-in palette is told apart.
- **Menus, modal alerts, dialogs and notices:** `ControlMenuBar` walks `NSApp.mainMenu`, calling `menu.delegate?.menuNeedsUpdate?(menu)` before `menu.update()` so SwiftUI rebuilds dynamic titles and items (`Clean Canvas` ↔ `Exit Clean Canvas`, `Show` ↔ `Hide`, user presets, `Camera Slots`) and refreshes enabled states and checkmarks, then invokes items via `performActionForItem(at:)`. Every `NSAlert` in Foldscape runs through `ControlAlert.run(_:)` (`ControlDialogAndNoticeTests.everyNSAlertRunsThroughControlAlert`), and `FinalRenderDialog` / `VideoRenderDialog` publish a lightweight `ControlAlert.Dialog` snapshot while open under `--control`. Because `NSAlert.runModal()` enters `NSModalPanelRunLoopMode` and pauses `DispatchQueue.main` (and therefore Swift's `@MainActor`), `AppState.respondToControl(_:)` is `nonisolated` and dispatches `alert`, `answer`, `notice`, `window-id`, `quit`, and post-action settling onto the main run loop via `CFRunLoopPerformBlock` in `.commonModes` — keeping the socket responsive while an alert is up and returning immediately if a `menu`, `press` or `choose` action opens an alert. `ViewportState.showNotice` also records `lastNotice` so `notice` still reads the last HUD message after its auto-clear timer fires.
- **Editing keys:** `KeyEdit` (in the model) takes the document and gives the whole document
  after the edit, or throws with nothing changed; `AppState` then makes it the document as one
  undo step, through the function the Curve Editor's edits use. Each edit is the strip's own
  (`Timeline.addKey`, `retimeMoment`, `setEasing`, `setTurns`, `setHandles`,
  `SceneDocument.deleteKey` and `clearTracks`), so a key made by a command is no different from
  one made by a click. A `<json>` is `ScenePatch`, laid over what the clip shows there (`key
  add`) or over the named keys' settings put side by side in one scene (`key set`), after each
  value's track is looked up in `TrackSetting.all`. The notes on turns and handles come from
  comparing the timeline before and after, key by key by id, so one of those changed by a
  function called here is reported without being named; a time note compares the time asked
  with the time stored, and the others are written where they happen. Camera values set on a key that was already there are
  written straight to the key, as a drag in the Curve Editor writes them: the undo path keeps
  every existing key's camera.
- **Reading and directing the timeline:** a key is found from its name by `KeyReference` (in the model): a row's moment at a time, or the one key whose id starts as given. `TimelineReadback` writes the JSON: a key's summary straight from `Track.Key`, a scene through `JSONEncoder` as `patch` reads it, and a key's settings as the parts of its scene its track holds (`TrackSetting.all`), put back under `lighting` where a saved Lights or Sky key leaves that level out. `eval` is `SceneDocument.playingScene(at:)`, which playback and the video dialog's trial render read; it wraps `Timeline.scene(at:over:)`, the function `VideoRender` reads. The JSON text is written by `TimelineReadback.text`, since `JSONSerialization` writes 0.3 as `0.29999999999999999`. The directing commands call what the strip's controls call (`setTimelineLength`, `play`, `goToKey(of:forward:)`, `setCameraPath`); `preview commit` is Add Key for just the tracks with a tweak waiting. The ruler's zoom is the strip's own view state (a pinch changes it at gesture rate), so `TimelineRow` hands `AppState` a closure while it shows (`rulerZoom`, not observed), and `zoom` presses through it.
- **Rendering a video:** `VideoRequest` (in the model) reads the line: the options are taken from the right, a word at a time while each is `name=value`, and what is left is the path, so a path with spaces needs no quoting on the socket. `VideoRenderPlan` then sets the video against its destination: what the frames folder holds (`VideoFolder.contents`: nothing, this same video, or another), how many of the stretch's frames are there, whether a movie is at the path, and the disk space needed and free. The Render Video dialog builds the same plan after its file panel and turns each finding into an alert; `video start` gives the plan the request's `on-existing` and `low-disk` and gets back whether to keep the finished frames, or the refusal. So a command can't start a render the dialog would have asked about; for what is already there and the disk space, it needs an answer only where the dialog would ask. (It is stricter elsewhere: a time past the clip's end is an error where the dialog clamps, and a sequence's folder can't be named like a movie.) The render is the dialog's own (`AppState.startVideoRender`, with the request's settings in place of the dialog's): `VideoRender`, its frames folder, resume, and `MovieWriter`. `video start` returns once that task exists; `video wait` looks every 50 ms for it to end, and gives up when a newer wait has begun: the socket can't tell a wait that its client hung up, and each would otherwise hold one of the channel's 16 connections until the video ended. The last video and how it ended are kept on `AppState` (not observed), and the report is made when asked for: `MovieWriter.describe` opens the movie with AVFoundation and counts its frames to the end, the same reading that `MovieWriter.check` does before a movie is put in place; a sequence's size is read from its first frame's header by ImageIO.
- **`probe-center` is one ray:** `Renderer.probeCenter` renders a 1 × 1 picture in the surface probe's debug mode (the mode behind double-click focus, Frame Shape and Get Out) through a pinhole copy of the camera, at the detail of the viewport's height in pixels, so the ray stops where the picture's middle pixel does.
- **Viewport vs full-window capture:** `capture <path>` verifies `lastInputs == currentInputs(for: view)` so the pixels and embedded scene metadata always match, then runs `Renderer.encodePresent` once on demand from `ViewportRenderer.lastPresented` into a temporary shared 8-bit sRGB texture (`headroom: 1`) and writes a PNG via `FinalImage.encode` off the main thread—needing no Screen Recording permission and excluding overlapping windows (though the viewport must have drawn the current scene first; macOS pauses `MTKView` when minimized or on another Space). Full SwiftUI + Metal window screenshots use
  `window-id` paired with `screencapture -o -x -l` from the caller's shell
  (`scripts/control.sh capture-window`), which uses the caller's Screen Recording permission.
- **Exact-size final PNG render:** `render <path.png> <w> <h> <samples> [adaptive|uniform]` peels the trailing options from the right so file paths with spaces need no quoting (`scripts/control.sh` resolves `$2` against the caller's working directory). `AppState.performControl` commits any focused text box first; then, before starting GPU work, `AppState.renderFinalFromControl` validates the `.png` extension, destination path (not a directory, parent folder exists), and busy state (`isRendering` and waiting `unsavedFinalRender`), pauses playback, and freezes `shownScene` (Shaded view, mixer applied, Solo ignored) just like `FinalRenderDialog`. It reuses `MetalViewport`'s `makeFinalRender` closure and runs `FinalRender.run` + `FinalRender.save(as: .png, to:)` while holding an anti-sleep activity assertion and populating `finalRender` / `isSavingFinalRender` (so `isRendering` blocks overlapping renders, the viewport yields at 128 samples, and the strip's Cancel or control-channel `quit` cancels it cleanly), without firing macOS notifications or leaving a post-render banner or `unsavedFinalRender` behind.

## Files

- `Foldscape/UI/ControlChannel.swift` — POSIX `AF_UNIX` listener (`DispatchSourceRead`), safety guards, framing, and `--control` argument parser.
- `Foldscape/UI/ControlCommand.swift` — command enum, line parser, `ControlError`, and `help` text.
- `Foldscape/UI/AppState+Control.swift` — `nonisolated` modal-safe command router (`respondToControl`), `@MainActor` command execution, and `state` formatter.
- `Foldscape/UI/AppState+ControlVideo.swift` — the `video` commands and their replies; `Foldscape/Model/VideoRequest.swift` — a request's path and options; `Foldscape/Model/VideoRenderPlan.swift` — what is at the destination, the answers it needs, and a path that suits its format (the Render Video dialog's checks too).
- `Foldscape/UI/AppState+ControlTimeline.swift` — the timeline's read, direct and key-edit commands; `Foldscape/Model/KeyReference.swift` — naming and finding a key; `Foldscape/Model/TimelineReadback.swift` — the JSON; `Foldscape/Model/KeyEdit.swift` — the key edits.
- `Foldscape/UI/ControlRegister.swift` — the register; `Foldscape/UI/RegisteredControls.swift` — the registering control types and the `.control(…)` modifier; `Foldscape/UI/AppState+ControlRegister.swift` — `controls`, `press`, `set`, `choose`.
- `Foldscape/UI/ControlAlert.swift` — tracked `NSAlert` runner (`ControlAlert.run(_:)`), sheet dialog snapshots (`ControlAlert.Dialog`), `alert` / `answer` formatting and execution, and `.commonModes` main-run-loop dispatch.
- `Foldscape/UI/ControlMenuBar.swift` — `menus` and `menu` over `NSApp.mainMenu` (`menuNeedsUpdate:` + `update()`, disabled-item refusal, and `performActionForItem(at:)`).
- `Foldscape/Model/ScenePatch.swift` — the `patch` merge; `Foldscape/Model/FinalRenderSettings.swift` — export side and sample limits (`sideRange`, `sampleRange`); `Foldscape/Renderer/Renderer+CameraProbes.swift` — `probeCenter`.
- `Foldscape/AppDelegate.swift` — starting the channel under `--control` (skipping `Autosave/`), shutdown, and prompt-free control-channel `quit` (stopping any open modal); `Foldscape/UI/AppState+Launch.swift` — the preferences kept in memory (`MemoryDefaults`) and no Open Recent recording.
- `Foldscape/UI/AppState.swift`, `Foldscape/UI/ViewportState.swift`, `Foldscape/UI/AppState+Files.swift`, `Foldscape/UI/AppState+Autosave.swift`, `Foldscape/UI/AppState+FinalRender.swift`, `Foldscape/UI/AppState+Framing.swift`, `Foldscape/UI/FileMenu.swift`, `Foldscape/UI/PresetsMenu.swift`, `Foldscape/UI/FinalRenderDialog.swift`, `Foldscape/UI/VideoRenderDialog.swift`, `Foldscape/UI/Inspector+Colour.swift`, `Foldscape/UI/GradientRampEditor.swift`, `Foldscape/UI/GradientTuneView.swift`, `Foldscape/UI/ColourSwatch.swift`, `Foldscape/UI/DocumentWindow.swift`, `Foldscape/UI/ContentView.swift`, `Foldscape/UI/MetalViewport.swift`, `Foldscape/Renderer/ViewportRenderer.swift` — `@ObservationIgnored` hooks, notice history, dialog snapshots, popover registration, tracked alerts, non-blocking off-main-thread file helpers, async framing helpers, async text-edit commit (`FileMenu.finishEditing`), weak window reference, on-demand viewport PNG capture, and sample waiter.
- `scripts/control.sh` — `nc -U` shell client with path resolution and `capture-window`.
- `FoldscapeTests/ControlChannelTests.swift` — `ControlChannelSocketTests`, `ControlCommandTests`, `ControlDispatchTests`, and `ViewportRendererControlTests`; `ScenePatchTests` and `CameraProbeTests` in their own files; `FoldscapeTests/ControlRegisterTests.swift` — `InspectorControlTests`, `ControlRegisterTests`, `ControlRegisterCommandTests` and `ControlRegisterViewTests`; `FoldscapeTests/ControlMenuAndAlertTests.swift` — `ControlMenuBarTests`, `ControlDialogAndNoticeTests` and `ControlAlertAndNoticeTests`; `FoldscapeTests/ControlVideoTests.swift` — `VideoRequestTests`, `VideoRenderPlanTests` and `ControlVideoTests`.
- Tests: `ControlChannelSocketTests` (the socket: permissions, cleanup, stale and active sockets, size and time limits, concurrent-connection cap, post-reply `quit` callback, `--control` parsing), `ControlCommandTests` (the command parser), `ControlDispatchTests` (commands run against `AppState` with stubbed viewport hooks, `open` extension/directory guards, playback-safe `mutate`, active text-edit commit, launch isolation, stale-frame capture rejection, and exact-size `render` validation, GPU pixel parity with `FinalRender`, PNG reopen, busy/cancel/save-failure handling), `ViewportRendererControlTests` (real `ViewportRenderer` `waitForSamples` and PNG `captureViewport` behavior), `ScenePatchTests` (a patch changes only what it names, is clamped, and is refused when it can't apply), `CameraProbeTests.probeCenterFindsTheFaceTheSkyAndTheInside` (the real GPU probe on a box), `InspectorControlTests` (no inspector file, nor `SectionKeys.swift` or `GradientTuneView.swift`, makes a button, picker, menu, toggle or stepper that doesn't register), `ControlRegisterTests` (finding a control by name, section cleanup, and the list's order), `ControlRegisterCommandTests` (what `press`, `set` and `choose` accept and refuse, on a register filled by hand), `ControlRegisterViewTests` (the real inspector, `PaletteLibraryView`, `GradientTuneView`, `GradientRampEditor`, and `ColourSwatch` in unshown windows: Add Light, Kind, a number set, Palette Library, inline Tune Gradient, ramp pin, and swatch `set`/`press` work as clicks do, a light's Temperature set through the channel (it keeps the color's brightness, is one drag and answers with the temperature it set), a saved palette's tile is pressed as `My Palettes/<name>` apart from a built-in one of the same name and the My Palettes menu's items reach each saved palette, and with every setting changed and keys on a track, no two controls on a tab share a full name), `ControlMenuBarTests` (real `NSMenu` listing with checkmarks/disabled state, ellipsis matching, invocation, and refusal of disabled items and submenus), `ControlTimelineTests` (the timeline's commands on an `AppState`: keys at one time on two tracks told apart, a key's own settings under scene-file names, a missing key or path refused with what is there, `eval` matching the played scene while moving nothing and leaving out a tweak not keyed, `preview commit` keying only the tweaked track as one undo step, and the cursor, transport, selection, lanes and length), `ControlKeyEditTests` (the key edits on an `AppState`: a partial edit keeping a key's other values and other tracks' keys; `set`, `add`, `copy` and `delete` undone back to the document before; the refusals it makes leaving the document, the cursor, the undo step on top and playback as they were; a Camera key's values set without an undo step; and the notes for a time kept clear or joined, turns shared inside a spin, cleared handles, a replaced copy and an emptied track), `VideoRequestTests` (a video's path with spaces kept apart from its options, the defaults, and a misspelled or out-of-range option refused), `VideoRenderPlanTests` (which answer each thing at the destination needs, too little disk with a pretend amount free, the note on another video's frames left outside a replaced stretch, and which paths suit which format), `ControlVideoTests` (the `video` commands on an `AppState` with a real renderer making 48 × 32 frames: a movie stopped by `video stop`, refused until told to resume, resumed for only the missing frames and reported from the file; HEVC, ProRes and both PNG sequences each to their own kind of path; another video's frames refused until `replace`; a frame that can't be written reported as a failure and then resumed; a newer `video wait` taking over from an older one, and its timeout; and a video that can't start saying why), `ControlDialogAndNoticeTests` (command parsing, source check that every `NSAlert` uses `ControlAlert.run(_:)`, `notice` showing/last/clear, sheet dialog readback/answering), and `ControlAlertAndNoticeTests` (one at a time, since each runs a real alert: a live modal `NSAlert` read, text-filled, and answered from a detached task without deadlocking `DispatchQueue.main`, and `choose` on a menu item that opens an alert replying at once).

## Known limits

- `capture <path>` writes the Metal viewport only (no SwiftUI toolbar, inspector, or overlays), returns `error: no frame drawn yet` before the first frame is encoded or immediately after a restart before the next draw, and returns `error: viewport hasn't drawn the current scene yet` if the scene changed since the last rendered frame (run `wait-samples` first).
- `render` writes 8-bit sRGB `.png` files only (with the scene embedded); 16-bit PNG, HDR HEIC, and OpenEXR exports use the Render Final Image dialog.
- `patch` must fit on one command line (4096 bytes with the verb). A list is replaced whole: an entry written with only some of its fields takes defaults for the rest, and an entry past what the scene keeps (a fourth light) is dropped without its keys being checked. A few values are left out of a saved scene at their usual value (a material driver's `amount` at 1), and a patch that sets one to that value is refused as an unknown key. A value that was clamped is not reported: read it back from a saved file. With the mixer showing a blend, the patch edits the scene under it (A), as the inspector does.
- `controls`, `press`, `set` and `choose` reach the inspector and its color swatch popovers, not the toolbar, the Studio drawer, or the mixer and timeline strips (all toolbar and menu actions are reachable via dedicated commands or `menu`). Inside the inspector they don't reach the light ball, a slider's double-click reset, a number tile's Option-click reset and arrow keys, the gradient ramp's bar click, pin drag/tear-off and midpoint diamonds, the Palette Library's hover strip and arrow-key stepping, or a swatch's color wheel drag or right-click menu. Outside the inspector, the Solo notice's End on the picture isn't reached (press the row's `Solo …` again).
- `press From Photo…` (or `menu File > Open…` / `Save As…`) opens a system file panel (`NSOpenPanel`/`NSSavePanel`): `alert` reports it and `answer Cancel` dismisses it, but the channel cannot pick a file path in it (use `open` / `save`).
- `press`, `choose` and `menu` reply once the window has redrawn (or an alert has opened). An action that finishes later (Mutate, Touch Shape, `menu View > Frame Shape` / `Get Out`, `press Meter` / `menu View > Meter Exposure`, each waiting for the GPU) may not be done: use `mutate`, `frame`, `get-out` or `meter`, which await it.
- They run a control's action and read its enabled state. They don't show that the control is drawn where a pointer can reach it: a row covered by another view would still answer. A screenshot (`capture-window`) covers that.
- `set` on a number goes through the row's own binding, so it takes any value the number box would (often more than the bar's range), and a slider with steps isn't snapped to them.
- The line is split at its first `=`, so a control whose name held one couldn't be given (none does today; a menu item may).
- `light-click` acts on the light the Light tab shows: pick one with `press Lights/Show Light 1` (or `Show Sun`). The switches the mouse uses are `Lights/Aim in Picture`, `Lights/Place in Picture` and `Lights/Highlight in Picture`; the bulb's stand-off is its `Lights/Distance` tile (`set`).
- `eyedropper` reads the picture on screen, not the scene: right after an edit, wait for the new picture first (`wait-samples`), or the answer is the old picture's. The button that switches the mouse's eyedropper on is `Palette/Eyedropper` (`press`), the mask's `Material Mask/Mask eyedropper`; the `eyedropper` commands work with either on or off. The band bar's drag has no command: set `Material Mask/Position` and `Material Mask/Band width`. The histogram comes from about 24,000 pixels, so a share of a few thousandths is a rough number.
- `probe-center` measures one ray: on a lacy shape the middle may look through a gap that the pixels around it don't. It doesn't say whether a wide lens's edge is inside the shape, which Mutate's own check does.
- `video`: the path is one argument to `scripts/control.sh`, so one with spaces is quoted there. A path can't end in a word of the form `name=value` (lower-case letters and dashes before the `=`): it would be read as an option, and refused as an unknown one.
- `video` takes the dialog's frame rates and sample counts, not any number; a `<w>x<h>` size is the dialog's Custom. `size=window` follows the window as it is when the command runs.
- `video check`'s `neededBytes` is the most the frames could take (a PNG usually takes less) plus a guess at the movie; `estimate` on a resume is for every frame, as in the dialog. Too little disk was tried only with a pretend amount of free space (`VideoRenderPlanTests`), not on a full disk.
- `video stop` waits like the strip's Stop After Frame; while the render is paused because the window follows the mouse it acts once the pause ends (a final render's Stop doesn't wait for the pause).
- `video status` reports the last video of this launch, one started from the dialog included; nothing of it is kept after quitting. A video started by `video start` leaves no banner in the window and sends no notification.
- The demo above was run on the built app (`agent via --control`, 2026-12-24, M4 Max): `video check` estimated 103 s; stopped at 34 of 144 frames after 20 s, the resumed 110 took 64 s; macOS's `avmediainfo` read the 12.7 MB movie as H.264, 1280 × 720, 24 fps, 6.000 s, and frames pulled from 0 s and 3 s showed the turn and the smaller scale.
- A key edit's `<json>` shares `patch`'s limits: the command line is at most 4096 bytes, a list (the gradient's stops, the extra lights) is replaced whole, and a value left out of a saved scene at its usual value can't be set to that value.
- `key move` can't take a key past its track's neighbour: `key copy` it there, then `key delete` it (two undo steps, and the copy has a new id). `key copy` carries the settings and easing, not turns or handles.
- `key handle … in|out` on a row of several tracks is refused unless every key there can take that handle; name the track's own key.
- The key edits were also run on the built app: a six-second clip keyed by commands alone showed the same marks on the strip as `keys` listed (Camera at 0, 1.5 and 6 s; Shape at 0, 3 and 6 s, the middle one an hourglass after `key ease`), with scale 2.4 at the cursor on the key set to it (`agent via --control` + `capture-window`, 2026-12-24).
- `key show` and `eval` reply with as much as they are asked for: a whole scene is a few hundred lines. A reply has no size limit; a command line is still at most 4096 bytes.
- `zoom` works only while the strip shows, and can't scroll the zoomed ruler or pinch. `go prev|next <track>` selects the track's key through the strip's rows: with the lanes folded away the All keys row is selected, as with ◀ ▶.
- `zoom`, `key select` and playback's readback were checked on the built app, not by a test: after `zoom in` twice a 10 s clip's ruler showed 0 to 2.25 s, `key select sky@0` opened the Light lane and showed the Sky key selected (`Sky key` in the key bar), and `timeline info` a second into `play` gave the playing time with no selection (`agent via --control` + `capture-window`, 2026-12-24).
- `eval` rounds nothing, so a blended value can read `2.0999999999999996`. Its `camera` on the smooth path is the path's, not the straight blend of two keys.
- `capture-window` requires macOS Screen Recording permission for the calling terminal or app.
- SwiftUI `.sheet` dialogs render in a child window (`window-id sheet`), and modal `NSAlert` panels render in their own window (`window-id alert`), separate from the main window (`window-id main`). Both `capture-window <path> sheet` and `capture-window <path> alert` were verified live against `Render Final Image` and `Replace` alerts (`agent via --control`, 2026-12-22).
- UNIX socket paths on macOS are limited to 103 UTF-8 bytes (`sockaddr_un.sun_path`).
- `wait-samples` times out if the window is minimized or hidden on another Space where macOS stops ticking `MTKView`.

## Decisions

- **Off-by-default UNIX socket with POSIX sockets + `DispatchSourceRead` + `Synchronization.Mutex`:** local per-user access only, zero third-party packages; using a non-blocking `DispatchSourceRead` (with a concurrent I/O queue) instead of a blocking `Thread` + `shutdown(listener, SHUT_RDWR)` avoids Darwin's `ENOTCONN` accept-thread leak and keeps stalled clients from blocking concurrent commands. (Control channel; owner, 2026-12-17.)
- **Separate in-app viewport `capture` and shell `capture-window`:** running `Renderer.encodePresent` into a shared texture gives exact, permission-free viewport PNGs free of overlapping windows without adding ScreenCaptureKit to the app, while `window-id` + `screencapture -l` captures full SwiftUI + Metal chrome using the caller's existing Screen Recording permission. (Control channel; owner, 2026-12-17.)
- **Stale-scene check in `wait-samples` and awaited GPU actions:** checking `lastInputs == currentInputs(for:)` and awaiting `frame`, `get-out`, and `mutate` prevents sequential scripts from racing ahead of a scene change or probe without adding any `@Observable` writes to the frame loop. (Control channel; owner, 2026-12-17.)
- **`patch` over an MCP server or a partial scene file:** a hand-written partial `.foldscape` file is a trap, because a section missing from a file takes default values (`init()`), not the live scene's values; merging into the live scene's JSON keeps everything the patch doesn't name. An unknown key is an error because the decoder would otherwise skip a misspelling without a word. An MCP server inside the app was rejected: a shell-less client can wrap `scripts/control.sh` from outside. (Step 65a-2; owner, 2026-12-22.)
- **Controls register themselves, instead of the app reading its accessibility tree:** tried first, since macOS already describes every control that way. From inside the app only AppKit-backed controls answered (text boxes, segmented pickers); SwiftUI's buttons, toggles and sliders were missing, and setting `AXEnhancedUserInterface` or `AXManualAccessibility` on the app didn't bring them. Reading the tree from outside works but needs the calling app to hold macOS Accessibility permission, which not every agent's app has. A register costs a line where each kind of control is defined and a source test to keep new controls in it. (Step 65c-1; recommended, owner OK'd, 2026-12-22.)
- **`Name = value` with a bare name:** `scripts/control.sh` joins its arguments with spaces, so quotes typed in a shell never arrive; `=` marks where a name of several words ends. The section is needed only where a label repeats, so most commands read like the row (`set Scale = 2.5`). (Step 65c-1.)
- **No `light` command:** the Light Stack's rows are registered controls like any other (`press Show Light 2`). Pointer drags in the picture stay out (`docs/ideas.md`); its clicks with a tool have commands of their own (`eyedropper pick`, `light-click`). (Step 65c-1.)
- **Isolate preferences, Open Recent, and `Autosave/` under `--control`:** launching `AppState.forLaunch()` on preferences kept in memory (`MemoryDefaults`; until 2027-01-01 a suite with a throwaway name, whose file in `~/Library/Preferences` could not be removed for good: over 18,000 had piled up) with `recordsRecentFiles = false` and skipping `startAutosaving(to: .standard)` keeps scripted runs from overwriting interactive preferences, polluting File → Open Recent, blocking on crash-recovery alerts, or disturbing a real session's backup, while control-channel `quit` exits cleanly without save modals. The window's own `@AppStorage` values (the inspector's open sections) go to the same store: `ContentView` hands it to the inspector with `defaultAppStorage` (`ControlDispatchTests.theInspectorKeepsItsOpenSectionsWhereTheLaunchKeepsItsPreferences`; before 2026-12-26 they went to the real preferences). Set on the window's whole content instead, a `--control` launch opened no window. (Control channel; owner, 2026-12-17, preference and Open Recent isolation added 2026-12-19.)
- **Modal-safe `.commonModes` dispatch and `ControlAlert.run(_:)`:** `NSAlert.runModal()` enters `NSModalPanelRunLoopMode`, which pauses `DispatchQueue.main` and Swift's `@MainActor`. Routing every `NSAlert` in the app through `ControlAlert.run(_:)` (checked by `ControlDialogAndNoticeTests.everyNSAlertRunsThroughControlAlert`) and dispatching `alert`, `answer`, `notice`, `window-id`, `quit`, and post-action settling via `CFRunLoopPerformBlock` in `.commonModes` keeps the socket responsive while an alert is open, avoids fragile private `_NSAlertPanel` subview scraping, and refuses other commands cleanly instead of deadlocking. Process-wide modal tracking (`AppState.tracksModalAlerts`) is on under `--control` and off by default in `AppState.forTests()` so parallel tests never interfere. (Step 65c-2; recommended, owner OK'd, 2026-12-22.)
- **A button's action never runs inside a command's run-loop block** (outside review of 2026-12-30, T2 #15): `press`, `choose`, `menu` and a dialog's `answer` check the control inside the block and queue its action on the main queue. The marker `performAndWaitForUI` waits for is queued two turns out, so it follows both that action and the turn most actions wait themselves (`FileMenu.afterEditing`); one turn out, it ran before the action's own work and a reply could miss the alert or panel it opens (found in review; not seen to happen). Run inside the block, an action that opens an alert itself holds the reply until the alert closes, which only another command can do. No button did so when this was fixed; the rule is for the next one (`ControlAlertAndNoticeTests.aButtonThatOpensAnAlertItselfStillRepliesAtOnce`). An alert's or a file panel's own button is still clicked inside the block: it only ends a modal session, and the main queue may be waiting behind that session.
- **`patch` checks a list's entries against the patched scene's, place by place** (outside review, #16): clamping keeps a list's order and only cuts its end (`Fractal.clamped()`, `Lighting.clamped()`), so entry *n* of the patch is entry *n* of the scene. A list whose clamping reordered or filtered its entries would need another way.
- **Menu bar via `NSApp.mainMenu` with `menuNeedsUpdate:` + `update()`:** calling `NSMenu.update()` alone validates existing items but leaves SwiftUI's dynamic titles (`Clean Canvas` ↔ `Exit Clean Canvas`, `Show` ↔ `Hide`, dynamic presets) stale; calling `menu.delegate?.menuNeedsUpdate?(menu)` first keeps `menus` and `menu` accurate without maintaining a duplicate menu registry. (Step 65c-2.)
- **Register the inspector popovers, not the toolbar or Studio drawer:** `ColourSwatch` and `GradientRampEditor` stop editors (plus `PaletteBrowserPopover` before step 70-1 moved it inline as `Palette Library` and `GradientTunePopover` before step 70b-1 moved it inline as `GradientTuneView`) are unreachable any other way and only mount while open (so they never clutter `controls`), whereas every toolbar button already has a dedicated command or menu item, and registering the Studio drawer's lazy preset/form/vary grids would flood `controls` with 40+ tiles. (Step 65c-2; updated steps 70-1, 70b-1; recommended, owner OK'd, 2026-12-22.)
- **Exact-size `render` defaults to adaptive sampling (`[adaptive|uniform]`), accepts `1...2048` samples, validates paths up front, and skips notifications/banners:** defaulting to adaptive matches `FinalRenderDialog` independently of prior dialog edits while letting scripts request `uniform` explicitly; `1...2048` keeps the dialog's 2048 ceiling without forbidding fast low-sample drafts; pre-checking `.png`, non-directory, and parent folder avoids wasting minutes of GPU work on a bad path; and skipping macOS notifications and sticky post-render banners keeps unattended multi-render runs from blocking or cluttering screenshots while still sharing `finalRender` / `isRendering` for busy rejection and Cancel. (Step 65d; recommended, owner OK'd, 2026-12-22.)
- **The timeline is read back as JSON, named by track and time, under scene-file names** (step 65e). The older replies are `key=value` lines, fine for a few flags; keys with handles and a scene's nested values need a structure a script can parse, so the new read commands reply with JSON and the old ones stay as they were. A key is `shape@3` rather than "the selected key", so a script never depends on which row was clicked, whether a lane is open, or the inspector's tab; the id form exists because a time changes when a key is retimed. Values use the scene's names (`lighting.fog`) even for a Lights or Sky key, saved without `lighting`: one set of names for `patch`, `eval` and `key show`. `eval` reads the exact time with no snapping and no preview, because its purpose is to say what a video frame will hold; what the window adds is listed apart (`notInVideo`). (Recommended, owner OK'd, 2026-12-24.)
- **A video is started by one line that answers the dialog's questions ahead, and is refused where an answer is missing** (step 65g; recommended, owner OK'd, 2026-12-24). The dialog asks before it deletes frames or fills a disk; a script can't be asked, so `on-existing=` and `low-disk=` are the answers, and without them anything already at the destination is an error that names the option. `resume` and `restart` are refused on another video's frames, so a script that believes it is carrying on the same video learns that the timeline or a setting changed, instead of quietly rendering a second video over the first; `replace` is the one answer that deletes whatever frames are in the stretch. Options left out take fixed defaults rather than the dialog's remembered choices, so a line means the same video on every run. `video start` returns at once and `video wait` is a command of its own, unlike `render`, which holds its reply until the PNG is saved: a video takes minutes to hours, and a script needs `status` and `stop` meanwhile. The report's numbers are read back from the file, because the point of the channel is that an agent checks its own work. The time estimate runs only on request: its trial render takes seconds of GPU time that a script checking a path shouldn't pay.
- **Key edits name their key, are refused rather than bent, and report what the timeline adjusted** (step 65f; recommended, owner OK'd, 2026-12-24). The strip's edits act on the selected key at the cursor and quietly fit a request to what is possible: a dragged key stops short of its neighbour. A script can't see that, so a time past the clip's end is an error, as for `eval`, and so is a move at or past a neighbour of the same track, which the window would have stopped 0.02 s short. The small adjustments the timeline needs (keys at least 0.02 s apart, turns shared inside a spin, handles cleared by an easing) are still made, and each is a line in the reply. A copy may pass other keys: it makes a new key in time order, and it is how a loop is closed. A Camera key's values follow the app's rule that cameras are never undone, rather than this step changing that rule for one command. `key add` holds what the clip shows at its time rather than the scene at the cursor, as Add Key does: the command has no cursor, and a key that changes nothing until it is edited is the safe start.
- **Camera replies print numbers that read back exactly; `probe-center` prints up to seven significant digits** (recommended, owner OK'd, 2026-12-31): `camera`, `state`, `reset-camera`, `frame` and `get-out` write yaw, pitch, distance, target and field of view as Swift's shortest text for the same `Double`, so a reply is a way to keep a shot's position and direction (`camera` takes no field of view). They were fixed decimals (two for yaw and pitch, three for distance and target, one for the field of view, four for the probe), which read a deep zoom's camera as `dist=0.000`, a distance `camera` refuses, and two targets apart in the fifth decimal as one. The probe's distance is measured on the GPU in single precision, so more than seven digits would be noise. Don't go back to fixed decimals for tidier text (`ControlDispatchTests.aDeepZoomsCameraReadsBackFromItsReply`, `probeCenterKeepsAVerySmallDistance`).
