# Files and presets

## What it does

Keeps your work. A scene saves as a `.foldscape` file (plain JSON) with its mixer, timeline and
saved camera slots (`[1–4]`). **Presets** are ready-made scenes in the Presets menu and visual browser, 20 built in, plus any you save. **Undo** steps
back through every change except camera moves. A **crash backup** offers unsaved changes back if
Foldscape quits unexpectedly.

| Brain Coral | Undertow | East Gate | Night Lantern |
|---|---|---|---|
| ![Brain Coral](../images/preset-brain-coral.jpg) | ![Undertow](../images/preset-undertow.jpg) | ![East Gate](../images/preset-east-gate.jpg) | ![Night Lantern](../images/preset-night-lantern.jpg) |

Four of the built-in presets, each as it opens (its own camera). All 20 are in the
[README](../../README.md#the-built-in-presets).

## How to use it

Every command: [controls.md, File](../controls.md#file), [Edit](../controls.md#edit) and
[Presets](../controls.md#presets).

- **File → New Scene (⌘N)** resets the workspace (scene, camera, mixer, timeline, camera slots, and
  transient modes such as Move, Solo, and debug view) back to a clean default `Untitled` scene
  without closing the window, asking "Save changes?" first if needed. Pinned snapshots stay saved
  for the session (as with Open); the Pins strip collapses out of the way until you reopen it.
- **File → Save (⌘S) / Save As… (⇧⌘S)** writes the scene, camera included, with the mixer, timeline
  and camera slots. **Open… (⌘O)** opens a `.foldscape` file, an older `.json` scene, or a PNG or
  HEIC [final render](final-render.md) made by Foldscape: a picture's scene replaces A as a preset
  does, keeping the mixer's B, the timeline and camera slots, and Save then asks where to save.
  **Open Recent** lists recent scenes, also in the Dock icon's menu. Double-clicking a `.foldscape`
  file in Finder opens it in Foldscape's one window.
- **Unsaved changes** put a dot in the window's close button. New Scene, Open, Open Recent, a Finder open,
  closing the window and Quit then ask `Do you want to save the changes to “Name”?` with **Save**,
  Cancel and Don't Save. (While a final render or video runs, the window can't be closed; Quit asks
  about the render first.) Undoing back to the saved scene clears the dot. Moving the timeline's
  cursor doesn't count as a change; moving the camera does, and undo doesn't move it back (bar a key's
  camera, below), so after orbiting the dot stays until you save.
- **Presets → a preset** loads its whole scene: shape, placement, colors, light, ground, camera, lens
  and post. It replaces A (with a timeline, it keys the tracks it changes at the cursor, as any edit
  does), and keeps the mixer's B and camera slots. One undo step.
- **Presets → Save as Preset…** saves the picture as it is on screen (a mix included) under a name you
  type (slashes and colons in it become dashes); if a saved preset of the same name already exists
  (case-insensitively), it asks before replacing it with **Cancel** as the default. Saved presets are listed below the built-in ones in the Presets menu and under
  **Your Presets** in the Studio Drawer, where right-clicking a user preset offers **Rename…**
  (refuses name collisions with an alert, leaving both presets untouched) and **Delete** (asks to
  confirm, then moves the file to the Trash). **Show Presets Folder** opens
  `~/Library/Application Support/Foldscape/Presets/` directly in Finder (making it if needed) so
  your `.json` preset files are visible right away; presets added, renamed, or deleted there in
  Finder sync live (via `PresetFolderWatcher`, debounced ~0.3 s on a background serial queue with
  user-only reloads and one automatic retry for half-written files, plus on app activation), and
  deleting an already-removed preset refreshes cleanly without error. Only an ordinary file of
  at most 8 MB is read as a preset (a preset is about 10 KB); a link to a scene file kept
  elsewhere works. A file named just `.json` is passed over, in presets and in palettes: it
  would have no name to show, rename or delete by.
- **Saved palettes** (a gradient saved from the Color tab's Palette Library) are files too, in
  `~/Library/Application Support/Foldscape/Palettes/`: [Surface](surface.md), "My Palettes".
- **Edit → Undo (⌘Z) / Redo (⇧⌘Z)** name what they undo ("Undo Change Scale"). One slider drag, one
  typed value, one click, one Reset, one preset or one Open is one step. The camera is never undone:
  not its moves in the picture, its tiles in the Camera tab, or its Reset. The two exceptions are
  a timeline's Camera key (a camera move that adds a Camera key is undoable, and undoing it removes
  the key with its camera; [Timeline and video](timeline-and-video.md)) and a **Mutate Shape** or
  **Pick Shape Variation** fallback that had to back out or re-frame the camera (one Undo restores
  both shape and camera together, and Redo reapplies both). So undoing a shape change
  after orbiting keeps the view you have. Undoing an Open also puts back which file Save writes to.
- **After a crash, Force Quit or power cut**, the next launch asks `Foldscape quit unexpectedly.
  Restore your unsaved changes to “Name”?` (or `…your unsaved scene?` if it had no file), with
  **Restore** and Don't Restore. Restore opens the file as saved, then puts your changes on top as one
  undo step ("Restore Unsaved Changes"): the dot shows, Save writes to the file, Undo goes back to it as
  saved (and a second Undo to the scene Foldscape started with). If the file has gone, no longer
  reads, or the file or backup has a damaged part, the changes come back Untitled and Save asks
  where. A backup that can't be read is kept in `Autosave/Unreadable <date> at <time>/` (the
  newest two), and an alert says where.

Viewing choices are not in the file and not undone: the debug view, the Samples target, Denoise, HDR
highlights, the render and video settings, the timeline's cursor, Loop, which inspector tab and
sections are open.

## How it works

**A scene file** is JSON with a format name and a version number:

```json
{ "format": "foldscape-scene", "version": 2,
  "scene": { "camera": { … }, "fractal": { … }, … },
  "mixer": { "amount": 0.4, "b": { … } },
  "timeline": { "length": 10, "tracks": { "camera": [ { "time": 0, "easing": "ease",
                                                        "settings": { "camera": { … } } }, … ] } },
  "cameraSlots": { "1": { "target": [0, 0, 0], "distance": 5.6, … } } }
```

The mixer, timeline and camera slots are written only when in use, so a preset or a final render's
scene is one plain scene. `scene` is the picture at the cursor; opened, it becomes the live scene,
which gives the settings of tracks with no keys. A file with
timeline keys says version 2; one without stays version 1, which Foldscape 1.3 and older read fully.
Timelines saved before step 37a (whole-scene keys) convert on loading
([Timeline and video](timeline-and-video.md)). The JSON is indented with its fields sorted, so files compare
cleanly and can be edited by hand.

**Older files always open.** The version goes up only for a change old code can't read safely; a new
setting doesn't need one, because a field missing from a file takes its default. Everything read is
clamped to its allowed range, so a damaged or hand-edited file can't crash the renderer. A file
whose scene won't decode is refused. A damaged timeline key (a setting of the wrong type, say) is
left out and the other keys load; a timeline, mixer or camera slots block that won't decode at all
is left out whole, keeping the scene. Either way an alert says what was left out (`Part of “Spiral” couldn't be read.
2 timeline keys were damaged and left out. …`; the count includes keys with no room before 3600 s), and the window opens as Untitled, so Save asks
where instead of writing over the file and losing that part for good (`SceneFile.LeftOut`). A file from a newer Foldscape is
refused with a message naming its version. Any missing setting takes today's default (`init()`).
The one conversion: a scene saved before the Material Mask (no `mask` key in its material)
opens with its Roughness, Metal and Coat drivers as a mask where they share a pattern and
range, looking as it did. A file whose scene, Mixer B and timeline keys wouldn't all convert
into masks that blend smoothly keeps its drivers throughout, so an old clip plays as it did
([Surface](surface.md), "Decisions"). One more value is read differently by the file's age: a local or
directional light in a file without an aim (`aimOffset`, saved since step 81-1) opens all
round whatever Beam width it carries, because a beam showed only on a headlight until then
([Lights](lights.md), "Decisions"). And one is not converted: a local light's Distance and
angles are counted from its aim since step 82-2, so a scene saved in steps 81-1 to 82 with a
moved aim opens with that bulb in another place ([Lights](lights.md), "Known limits").

**Presets are scene files** too. The built-in ones are `Foldscape/Presets/*.preset.json`, copied
into the app when it is built; yours are `.json` files in the Presets folder. Before reading
one, `PresetLibrary` opens it once (following a link, and without waiting on a pipe) and asks
the open file what it is and how big: a pipe or a device would hold the window until
something wrote to it, and a file over `PresetLibrary.largestFile` would be read whole into
memory; both are counted as unreadable. Every built-in preset
stores every setting, so changing a default never changes a preset; a preset you save does too.
When a new setting is added, `BuiltInPresetTests` fails until the files are written out again
(`TEST_RUNNER_WRITE_PRESETS=1 scripts/test.sh BuiltInPresetTests/writePresetsOut`), which keeps
each preset's look: it saves the scene the app already reads from the file.
The six centered museum-specimen presets (*Fractal Dodecahedron*, *Gossamer Cage*,
*Shakudo Carapace*, *Sierpinski Octahedron*, *Undertow* and *Verdigris*) share a matched
centered framing, scale and dark studio backdrop so Mixer and Shuffle B crossfades stay smooth
(step 51b, refreshed 2026-12-22).

**Undo** keeps the scene's parts (shape, placement, light, ground, material, lens, post), the mixer,
the timeline and saved camera slots in one value, and each step stores a copy of it. The live camera sits outside that value:
orbiting would bury a shape change under dozens of steps, and undoing one camera field after moving
on lands on a view you never had. With a timeline, keys that stay keep the camera they have now
([Timeline and video](timeline-and-video.md)). A number box sends its value only on Return or when
it loses focus. The inspector's buttons and checkboxes, the File, Presets and Mixer menus, the
Timeline menu's Play and key commands (Add, Delete, Previous, Next, Go to Start), the timeline
strip's Play, Add Key, Delete Key and + buttons, and the ruler (a click or drag on it, a click on a
key, a key's right-click menu) first send a half-typed number, then act, so nothing typed is lost
or lands on the wrong row or key. Quit commits it too, even while another app is active. The
pickers that change what the number boxes show (a click on a light's name in the Light Stack, a press on a light ball's dot,
the Grade channel, Custom Camera) wait like buttons. Other pickers and the Loop switch don't need
to, since they leave the cursor where it is (Smooth Camera Path and the View menu's camera commands do wait through
`FileMenu.afterEditing`). Dragging a key, or
pressing the light ball, waits a turn for the number to land (`TypingHandoff`): it lands where it
was typed and is its own undo step.

**Unsaved = compared, not counted.** The dot shows when the scene (camera included), the mixer, the
timeline or saved camera slots differ from what was last opened or saved, so undoing back clears it. A preset counts as
saved only over a scene that was already saved, so earlier edits still make Quit ask.

**The crash backup.** Every 15 seconds, while there are unsaved changes that differ from the last
backup, the app writes them to `~/Library/Application Support/Foldscape/Autosave/`: `Scene.foldscape`
(an ordinary scene file), `Source.json` (which file they belong to) and Owner.json (which running
copy of the app the folder is: process number and start time). Writing takes well under a
millisecond. Saving, opening a file, undoing back to the saved scene, or any clean quit (Don't Save
included) removes it. So a backup found at launch means the app didn't quit cleanly. A second running
copy (`open -n`, or a Debug build beside the installed app) backs up to its own `Autosave 2` (up to
9), and a backup left there by a crash is offered at a later launch. Not a document
app's autosave: one window renders one scene, and macOS's document apps mean a window per file.

## Files

- Model: `Foldscape/Model/SceneFile.swift` (reading, writing, versions), `SceneFile+Image.swift`
  (the scene inside a picture), `PresetLibrary.swift`, `Autosave.swift`, each model struct's
  `init(from:)` and `clamped()`.
- Interface: `Foldscape/UI/AppState+Files.swift` (new, open, save, "Save changes?", Open Recent),
  `AppState.swift` (`load`, undo), `StudioState.swift` (`reloadPresets`, `reloadUserPresets`, `saveUserPreset`), `AppState+Autosave.swift`, `FileMenu.swift`,
  `PresetsMenu.swift`, `PresetFolderWatcher.swift` (debounced `O_EVTONLY` folder watcher on a private serial queue for Finder edits),
  `DocumentWindow.swift` (closing the window quits through the same questions as Quit),
  `NumberField.swift`.
- Presets: `Foldscape/Presets/`. The file type: `Foldscape-Info.plist`. It holds only the file-type
  declarations; Xcode merges it into the Info.plist it generates (`GENERATE_INFOPLIST_FILE` and
  `INFOPLIST_FILE` are both set on purpose).
- Tests: `SceneFileTests` (round trip, versions, defaults, clamping), `DamagedFileTests` (a
  damaged file opens and reports what was left out), `BuiltInPresetTests`, `EverySettingTests` and
  `EveryDocumentPartTests` (no setting or document part can be left out of save, load, clamping or
  undo), `PresetLibraryTests` (save, rename, delete, folder watcher), `UndoTests`,
  `UnsavedChangesTests`, `AutosaveTests`, `QuitTypingTests` (Quit ends typing first), `GalleryTests` (old files and every preset still render
  as approved), `InspectorCheckboxTests` (half-typed numbers are sent first).

## Known limits

- One window, one scene: no tabs or second window, and no version history (macOS's document apps
  need one window per file).
- Undo history isn't kept across launches, nor restored with a crash backup.
- Undoing a New Scene or Open leaves the unsaved dot on (and undoing New Scene restores the document and file link, not camera or transient viewing modes; pinned snapshots stay untouched across New Scene).
- A drag on the picture that closes a popover (a color swatch's) also turns the view, as a click
  outside a popover does in other Mac apps. The view is saved and never undone, so after undoing
  every edit, Quit still asks "Save changes?".
- An older Foldscape build running alongside doesn't know the Owner.json mark, so it can take or
  delete another copy's backup.
- A file saved by a later Foldscape with a higher version number won't open. Foldscape 1.3 and
  older refuse version 2 files (timelines with keys).
- On macOS 27.0, double-clicking the title bar often doesn't fill the window, though sometimes
  it does (checked with the Mac's double-click action set to Fill; Zoom not tried). It is a macOS fault: other windows whose title
  shares a row with the toolbar do the same. Window → Fill still
  works. Check again after a macOS update.
  Tried on macOS 27.0: Foldscape with its toolbar removed fills; a plain AppKit window and a small
  SwiftUI app with a unified or compact toolbar ignore it; the expanded toolbar style (title on its
  own row) fills.

Not verified:

- Older files' looks are checked only for the two old scene files in the gallery, not for every
  version in between (the old timeline there has today's default shape, so it checks the
  conversion, not an old look).

## Decisions

- **A new document part and a new setting are held by tests, not by memory.** A part beside
  the scene, mixer, timeline and camera slots in `SceneDocument` is stored by
  `AppState.document` and saved through `SceneFile.Contents` (`EveryDocumentPartTests` fails
  until it is); the built-in presets store every setting (`BuiltInPresetTests` fails until
  they are written out again). Every place each needs a line:
  [howto.md, "Adding a scene part"](../howto.md#adding-a-scene-part-eg-step-12s-mixer-or-timeline).
- **`clamped()` changes a copy of the value, and undo stores the whole scene.** Before step 27d
  nine `clamped()` functions built a new value with the memberwise initializer, and
  `AppState.Undoable` held the scene's parts one by one: a new setting left out of a `clamped()`
  compiled and silently reset to its default, and a new part left out of `Undoable` wasn't undone. Now a setting with no line of its own is
  kept unclamped, and undone. Undo records the whole `SceneDocument` with the default camera in
  place of the live one (`withoutLiveCamera`, step 35), so two states that differ only in the view
  still compare equal. The loading code
  (`init(from:)`) still names every field: `EverySettingTests` is what catches a missing line
  there (step 27d).

- **File keys are never renamed, and the version goes up only when old code can't read a file
  safely.** That happened once: version 2 for the timeline's tracks (step 37a), written only by
  files with keys.
  Every saved scene and preset holds today's key names, so they stay as they are even where the
  screen text changed: labels say "color", the keys stay `gradientColours`, `sunColour`. A new setting
  is a new optional key whose absence means its default (or "off"), not a version bump. That is how
  the mixer, the timeline, the kept morph and every later scene part were added (steps 12a to 12d).
- **`mixer`, `timeline` and `cameraSlots` sit beside `scene`, not inside it, and an empty one isn't
  written.** `SceneModel` stays one picture, so presets and the scene inside a rendered image are
  plain scenes, and files and presets from before those features read as before (steps 12a, 12d, 56).
- **Missing fields take today's `init()` defaults (2026-12-22).** Legacy compatibility shims
  (`forOlderFiles` on `Material`/`Lighting`/`Post`, `Fractal.LegacyKeys.shapeSize`, pre-step-11a
  `foldPasses` fallback, and pre-step-37a whole-scene timeline conversion) were removed with the
  owner's approval so model decoding stays simple and uniform. Every saved scene and preset holds
  today's key names (`sunColour`, `gradientColours`), and unknown or removed keys are ignored on load.
  Since then one conversion was added, on the owner's word (2026-12-26): drivers saved before
  the Material Mask open as a mask (step 70e-1; [Surface](surface.md), "Decisions").
- **A file with no shape, or half of one, takes today's default for what is missing.** Accepted when
  the default became the dodecahedron: a section that lists planes but leaves out centre or scale
  mixes them with the new defaults. Only hand-made or very old files do that; anything the app
  saved has every field (step 17b).
- **Number boxes are `NumberField`, not SwiftUI's `TextField(value:format:)`.** That one sends every
  keystroke (typing "0.6" drew the shape at 0 and left three undo steps), and while focused it
  ignores outside changes, then writes its stale number back when focus leaves. `NumberField` edits
  plain text and parses it only on Return or focus loss (step 3).
- **Buttons, checkboxes and menus act through `FileMenu.afterEditing`.** A number box sends its
  value only when it loses focus, and clicking a Mac button doesn't take focus: 45 typed in Plane
  3's box followed by Remove on Plane 2 was lost or landed on the wrong plane. Pickers are left
  alone: the typed value and the choice are both kept, in either order. The exceptions are choices
  that change what the number boxes show (a click on a light's name in the Light Stack, a press on a light ball's dot, the Grade
  channel, Custom Camera): they wait like buttons, or a number typed for the sun would be set on
  light 1. `endTyping` looks for the
  window whose first responder is the field editor, not `NSApp.keyWindow`, which is nil while the
  app is in the background (step 20d). Moving the timeline's cursor waits too (key commands, the
  ruler, a key's menu): the typed number belongs to the key at the old cursor, and used to land in
  the key at the new one (step 40d's bug fix).
- **`AppState.inUndoGroup` opens its own undo group when none is open.** A slider reports the end of
  its drag after the mouse event has finished, and accessibility presses aren't events at all; the
  undo manager's automatic group would then stay open and the next edit would join the same step
  (step 3).
- **Undoing an Open leaves the unsaved dot on.** Knowing that the scene is saved again would need
  the saved state tracked through undo; the dot staying on only asks once too often, never too
  seldom (step 12c).
- **Not a document app (`DocumentGroup`), and no window tabs.** A document app means a window per
  file, and the renderer is built around one window. So Open Recent, the dot and "Save changes?" are
  done by hand, `NSWindow.allowsAutomaticWindowTabbing` is off, and the crash backup is a timed file
  rather than document autosave. macOS window restoration was no substitute: it brings back
  windows, not edits (steps 12c, 27b).
- **Closing the window goes through Quit, so one place asks.** `CloseGuard` sits in front of
  SwiftUI's window delegate and calls `NSApp.terminate`; `applicationShouldTerminate` asks about a
  finished render that couldn't be saved, a running final render, a running video, then unsaved
  changes. Nothing is stopped or saved until every question is answered, so Cancel at any of them
  keeps everything. A number box being typed in is committed first, and Quit runs again on the next
  run-loop turn (step 12c).
- **Finder opens: `.handlesExternalEvents(matching: windowIsOpen ? [] : ["*"])`.** With the window
  open SwiftUI must not see the file: a `WindowGroup` would make a second window and renderer, and a
  `Window` scene closes and reopens its window (and closing quits). Before the window exists the
  scene must take the event or no window appears; `AppDelegate` holds the file until the app is
  ready. `handlesExternalEvents(preferring:allowing:)` on the view was tried and did not stop the
  second window. `.json`, PNG and HEIC are declared as Viewer, so Foldscape never claims them
  (step 12c).
- **The crash backup: every 15 seconds, and removed on every clean quit.** 15 s is the most work a
  crash can lose; comparing and writing cost nothing measurable. Because Don't Save removes it too,
  a backup found at launch can only mean a crash. After Restore the backup is written again at
  once, so a second crash still finds it. If the scene's file was deleted meanwhile, the restored
  scene is Untitled, so Save asks where instead of recreating the file unseen (step 27b). A backup
  that can't be read (damaged, or from a newer version, which may still open it) is moved aside with
  an alert, not deleted.
- **A damaged timeline, mixer or camera slots block opens with a warning, and the window forgets
  the file.** Before, one bad value dropped every key without a word, and Save wrote the file
  without them (found by step 40d's review). A damaged key is skipped on its own (`Timeline.Reading`);
  a damaged mixer or `cameraSlots` block goes whole. Refusing the file was rejected: the scene still
  opens. Keeping the file's name with a warning was rejected: one ⌘S would still lose the damaged
  part, which a hand edit of the original can often repair. Restoring a crash backup follows the
  same rule (bug fix, 2026-12-05; camera slots added in step 56).
