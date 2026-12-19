# Files and presets

## What it does

Keeps your work. A scene saves as a `.foldscape` file (plain JSON) with its mixer and timeline.
**Presets** are ready-made scenes in the Presets menu and visual browser, 14 built in, plus any you save. **Undo** steps
back through every change except camera moves. A **crash backup** offers unsaved changes back if
Foldscape quits unexpectedly.

| Brain Coral | Obsidian Geode | Kintsugi Basalt | Tidal Monolith |
|---|---|---|---|
| ![Brain Coral](../images/preset-brain-coral.jpg) | ![Obsidian Geode](../images/preset-obsidian-geode.jpg) | ![Kintsugi Basalt](../images/preset-kintsugi-basalt.jpg) | ![Tidal Monolith](../images/preset-tidal-monolith.jpg) |

Four of the built-in presets, each as it opens (its own camera). All 14 are in the
[README](../../README.md#the-built-in-presets).

## How to use it

Every command: [controls.md, File](../controls.md#file), [Edit](../controls.md#edit) and
[Presets](../controls.md#presets).

- **File → New Scene (⌘N)** resets the entire workspace (scene, camera, mixer, timeline, pinned
  snapshots, and transient modes such as Move, Solo, and debug view) back to a clean default
  `Untitled` scene without closing the window, asking "Save changes?" first if needed.
- **File → Save (⌘S) / Save As… (⇧⌘S)** writes the scene, camera included, with the mixer and the
  timeline. **Open… (⌘O)** opens a `.foldscape` file, an older `.json` scene, or a PNG or HEIC
  [final render](final-render.md) made by Foldscape: a picture's scene replaces A as a preset does,
  keeping the mixer's B and the timeline, and Save then asks where to save. **Open Recent** lists
  recent scenes, also in the Dock icon's menu. Double-clicking a `.foldscape` file in Finder opens it
  in Foldscape's one window.
- **Unsaved changes** put a dot in the window's close button. New Scene, Open, Open Recent, a Finder open,
  closing the window and Quit then ask `Do you want to save the changes to “Name”?` with **Save**,
  Cancel and Don't Save. (While a final render or video runs, the window can't be closed; Quit asks
  about the render first.) Undoing back to the saved scene clears the dot. Moving the timeline's
  cursor doesn't count as a change; moving the camera does, and undo doesn't move it back (bar a key's
  camera, below), so after orbiting the dot stays until you save.
- **Presets → a preset** loads its whole scene: shape, placement, colors, light, ground, camera, lens
  and post. It replaces A (with a timeline, it keys the tracks it changes at the cursor, as any edit
  does), and keeps the mixer's B. One undo step.
- **Presets → Save as Preset…** saves the picture as it is on screen (a mix included) under a name you
  type (slashes and colons in it become dashes); a saved preset of the same name is replaced
  without asking. Saved presets are listed below the built-in ones in the Presets menu and under
  **Your Presets** in the Studio Drawer, where right-clicking a user preset offers **Rename…**
  (refuses name collisions with an alert, leaving both presets untouched) and **Delete** (asks to
  confirm, then moves the file to the Trash). **Show Presets Folder** opens
  `~/Library/Application Support/Foldscape/Presets/` directly in Finder (making it if needed) so
  your `.json` preset files are visible right away; presets added, renamed, or deleted there in
  Finder sync live (via `PresetFolderWatcher`, plus on app activation), and deleting an
  already-removed preset refreshes cleanly without error.
- **Edit → Undo (⌘Z) / Redo (⇧⌘Z)** name what they undo ("Undo Change Scale"). One slider drag, one
  typed value, one click, one Reset, one preset or one Open is one step. The camera is never undone:
  not its moves in the picture, its rows in the Camera tab, or its Reset. The one exception is
  a timeline's: a camera move that adds a Camera key is undoable, and undoing it removes the key
  with its camera ([Timeline and video](timeline-and-video.md)). So undoing a shape change
  after orbiting keeps the view you have. Undoing an Open also puts back which file Save writes to.
- **After a crash, Force Quit or power cut**, the next launch asks `Foldscape quit unexpectedly.
  Restore your unsaved changes to “Name”?` (or `…your unsaved scene?` if it had no file), with
  **Restore** and Don't Restore. Restore opens the file as saved, then puts your changes on top as one
  undo step ("Restore Unsaved Changes"): the dot shows, Save writes to the file, Undo goes back to it as
  saved (and a second Undo to the scene Foldscape started with). If the file has gone, no longer
  reads, or the file or backup has a damaged part, the changes come back Untitled and Save asks
  where.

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
                                                        "settings": { "camera": { … } } }, … ] } } }
```

The mixer and timeline are written only when in use, so a preset or a final render's scene is one
plain scene. `scene` is the picture at the cursor; opened, it becomes the live scene, which gives
the settings of tracks with no keys. A file with
timeline keys says version 2; one without stays version 1, which Foldscape 1.3 and older read fully.
Timelines saved before step 37a (whole-scene keys) convert on loading
([Timeline and video](timeline-and-video.md)). The JSON is indented with its fields sorted, so files compare
cleanly and can be edited by hand.

**Older files always open.** The version goes up only for a change old code can't read safely; a new
setting doesn't need one, because a field missing from a file takes its default. Everything read is
clamped to its allowed range, so a damaged or hand-edited file can't crash the renderer. A file
whose scene won't decode is refused. A damaged timeline key (a setting of the wrong type, say) is
left out and the other keys load; a timeline or mixer that won't decode at all is left out whole,
keeping the scene. Either way an alert says what was left out (`Part of “Spiral” couldn't be read.
2 timeline keys were damaged and left out. …`), and the window opens as Untitled, so Save asks
where instead of writing over the file and losing that part for good (`SceneFile.LeftOut`). A file from a newer Foldscape is
refused with a message naming its version. Older files open but needn't keep their look: a missing
setting takes today's default. The exception is material, light and post: missing, they take the
look from before step 13a (`forOlderFiles`), because today's defaults would make those files glare.

**Presets are scene files** too. The built-in ones are `Foldscape/Presets/*.preset.json`, copied
into the app when it is built; yours are `.json` files in the Presets folder. Every built-in preset
stores every setting, so changing a default never changes a preset; a preset you save does too.
When a new setting is added, `BuiltInPresetTests` fails until the files are written out again
(`TEST_RUNNER_WRITE_PRESETS=1 scripts/test.sh BuiltInPresetTests/writePresetsOut`), which keeps
each preset's look: it saves the scene the app already reads from the file.
The six centered museum-specimen presets (*Fractal Dodecahedron*, *Sierpinski Octahedron*,
*Ivory Radiolarian*, *Obsidian Geode*, *Kintsugi Basalt* and *Glazed Celadon*) share a matched
centered framing, scale and dark studio backdrop so Mixer and Shuffle B crossfades stay smooth
(step 51b).

**Undo** keeps the scene's parts (shape, placement, light, ground, material, lens, post), the mixer
and the timeline in one value, and each step stores a copy of it. The camera sits outside that value:
orbiting would bury a shape change under dozens of steps, and undoing one camera field after moving
on lands on a view you never had. With a timeline, keys that stay keep the camera they have now
([Timeline and video](timeline-and-video.md)). A number box sends its value only on Return or when
it loses focus. The inspector's buttons and checkboxes, the File, Presets and Mixer menus, the
Timeline menu's Play and key commands (Add, Delete, Previous, Next, Go to Start), the timeline
strip's Play, Add Key, Delete Key and + buttons, and the ruler (a click or drag on it, a click on a
key, a key's right-click menu) first send a half-typed number, then act, so nothing typed is lost
or lands on the wrong row or key. Pickers and the Loop and Smooth Camera Path switches don't need
to, since they leave the cursor where it is; nor do the View menu's camera commands. Dragging a key
sends the number as the drag starts: it lands where it was typed (the cursor moves only with the
key it is on), but Undo takes it back together with the move.

**Unsaved = compared, not counted.** The dot shows when the scene (camera included), the mixer or the
timeline differs from what was last opened or saved, so undoing back clears it. A preset counts as
saved only over a scene that was already saved, so earlier edits still make Quit ask.

**The crash backup.** Every 15 seconds, while there are unsaved changes that differ from the last
backup, the app writes them to `~/Library/Application Support/Foldscape/Autosave/`: `Scene.foldscape`
(an ordinary scene file) and `Source.json` (which file they belong to). Writing takes well under a
millisecond. Saving, opening a file, undoing back to the saved scene, or any clean quit (Don't Save
included) removes it. So a backup found at launch means the app didn't quit cleanly. Not a document
app's autosave: one window renders one scene, and macOS's document apps mean a window per file.

## Files

- Model: `Foldscape/Model/SceneFile.swift` (reading, writing, versions), `SceneFile+Image.swift`
  (the scene inside a picture), `PresetLibrary.swift`, `Autosave.swift`, the `forOlderFiles` values
  in `Material.swift`, `Lighting.swift` and `Post.swift`, each model struct's `init(from:)` and
  `clamped()`.
- Interface: `Foldscape/UI/AppState+Files.swift` (new, open, save, "Save changes?", Open Recent),
  `AppState.swift` (`load`, undo, `reloadPresets`), `AppState+Autosave.swift`, `FileMenu.swift`,
  `PresetsMenu.swift`, `PresetFolderWatcher.swift` (live `O_EVTONLY` folder watcher for Finder edits),
  `DocumentWindow.swift` (closing the window quits through the same questions as Quit),
  `NumberField.swift`.
- Presets: `Foldscape/Presets/`. The file type: `Foldscape-Info.plist`. It holds only the file-type
  declarations; Xcode merges it into the Info.plist it generates (`GENERATE_INFOPLIST_FILE` and
  `INFOPLIST_FILE` are both set on purpose).

## How it was checked

- `SceneFileTests`: a round trip keeps every value; the file starts with the format and version; a
  newer version is refused; corrupted scene data with a valid Foldscape header throws `DecodingError`;
  missing fields keep their defaults; files from before base shapes, lens,
  post or the gradient open as they used to; bad values and `NaN` are clamped on load; too few planes are
  topped up.
- `DamagedFileTests`: a file with one damaged key out of three opens with the other two and
  reports one left out (this failed before the fix: no keys, no report); the same for an old
  whole-scene key; a timeline or mixer that won't decode is reported; an undamaged file reports
  nothing; the alert's wording; a damaged file opens Untitled and counts as saved, a whole one
  keeps its name.
- `BuiltInPresetTests`: each built-in preset file is exactly what saving its own scene writes, so
  none lacks a setting or holds a value out of range; a failure names the settings that differ.
  When the files were first written out in full, every value already in them was checked to be
  unchanged (one-off, housekeeping 2026-12-04).
- `EverySettingTests`: a scene with every setting changed from its default comes back from a save
  and load with every setting as it was, also as the mixer's end B and in a timeline key;
  clamping changes none of them; loading it is undone and redone in every setting but the camera.
  The settings are read from the saved JSON, and a setting still at its default in the test's
  scene fails the test, so a new setting can't be left out. A setting that is nil by default (not
  in the JSON) is found by reflection. Checked by breaking it: a dummy part and a dummy material
  setting, each without a loading line, failed the save-and-load test by name, and both survived
  clamping and undo with no line of their own (one-off, step 27d).
- `EveryDocumentPartTests`: a document with every part (live scene, mixer, timeline) changed, and
  a check that no part is left at its default, is kept by `AppState`, comes back through the bytes
  Save writes (`AppState.fileContents`, which the crash backup writes too) and the path Open takes,
  and is undone and redone. So a part added to `SceneDocument` and never stored, saved or undone
  fails a test. Checked by breaking it: a dummy part failed the first check until the test gave it
  a value, then failed the storing and the saving checks (one-off, 2026-12-05).
- `PresetLibraryTests`: a saved preset comes back by name; unreadable files are skipped; a missing
  folder means no presets; every built-in preset loads (and all six curated museum specimens exist);
  renaming a user preset cleans slashes, allows case-only renames, handles Finder-created trailing-dot
  names, and refuses collisions without touching either file; deleting a user preset moves the file
  to the Trash and removes it from the library; externally added or removed presets sync live via
  `PresetFolderWatcher`, deleting or renaming an already-removed preset refreshes `userPresets`
  cleanly so no stale tile lingers, and rename/delete work even when `userFolder` has no trailing
  slash.
- `UndoTests`: a whole slider drag, a symmetry pick, a color drag, a light drag, a gradient set, a lens
  or post drag is one step; each typed value is its own; undo leaves the camera alone; a drag that
  ends where it started adds no step; loading a scene undoes shape and file, also outside an event.
- `UnsavedChangesTests`: starts saved; edit then undo is saved again; a camera move (including a
  pending mouse-wheel move, which commits before saving) and the mixer
  count; saving and opening a file mark it saved; a preset counts as saved only over a saved scene;
  `File → New Scene` resets the document, camera, pins, and transient viewing modes back to a clean
  `Untitled` state while remaining undoable.
- `AutosaveTests`: nothing written with nothing unsaved; unsaved changes written, an unchanged scene
  not again; saving removes the backup at once, undoing back to the file at the next tick; cancelling
  the autosave loop during a clean quit doesn't recreate a removed backup; automated `--control` and
  Xcode test-host launches (`XCTestConfigurationFilePath`) skip starting autosave; restore
  brings changes back unsaved and undoable to the file; without a file it is Untitled; for a deleted
  file, or one or a backup with a damaged part, it forgets the file; a damaged backup reads as none.
- `GalleryTests`: an old step 4 file, the v1.0 default file and a timeline from before step 37a
  (whole-scene keys), stored in the tests, still render as approved, and so does every preset.
- `InspectorCheckboxTests`: every inspector checkbox, and every button that changes the scene, sends half-typed numbers first; so does everything outside `AppState` that moves the timeline's cursor, plays, or edits a key from the ruler (it reads the source, since a click can't be driven from a test).
- On screen (computer use): step 12c checked the dot, Save to a new file, Open Recent, "Save changes?"
  on Close, Quit and a Finder open (each button), and a Finder open with the app closed and running
  (one window). Step 27b: an edit, the backup within 15 s, `pkill -9`, relaunch, Restore brought the
  edit back, and Don't Save at Quit removed the backup. Step 20d: a half-typed number followed by
  Remove Plane and by a Reset. Bug fix 2026-12-05: a file with three Camera keys, the middle one's
  camera edited to text, opened from Finder (`open -g`): the alert read "Part of “Damaged Spiral”
  couldn't be read. 1 timeline key was damaged and left out. …", the window was Untitled with no
  unsaved dot, and the timeline showed the keys at 0 s and 4 s.
- Title-bar double-click (macOS 27.0, double-click action set to Fill): Foldscape's window ignored
  it, while TextEdit filled the screen. Foldscape with its toolbar removed filled the screen; with
  only a gray view and a one-button toolbar it didn't. A small separate SwiftUI app with a one-button
  toolbar ignored it too (unified and compact toolbar styles), and so did a plain AppKit window with
  a unified toolbar; the expanded style, with the title on its own row, filled the screen. So it is
  a macOS fault, not Foldscape's. Window → Fill filled Foldscape's window (one-off, 2026-12-04).
- "Save changes?" after every edit was undone (one-off, 2026-12-04): a build that logged which
  part of the scene differed when Quit asked. Four edits (Iterations, a fold plane's Azimuth, the
  sun's Brightness, the per-color finish checkbox) each undone from the Edit menu: Quit didn't ask.
  The checkbox, a swatch's popover closed by dragging on the picture, then Undo: Quit asked, and
  only the camera differed; the drag had turned the view.
- Checked by hand (`v2.0`, 2026-12-16): loading built-in presets from the Presets menu, editing and
  saving a user preset via Save as Preset, and reloading it from below the built-in presets.
- Checked by hand (`v2.1`, 2026-12-18): saving a user preset (`+`) in the Studio Drawer, right-clicking
  **Rename…** (including duplicate-name refusal), and right-clicking **Delete** (confirmation alert
  moving the file to Finder's Trash) all worked as described.

## Not checked

- Older files' looks are checked only for the two old scene files in the gallery, not for every
  version in between (the old timeline there has today's default shape, so it checks the
  conversion, not an old look).

## Known limits

- One window, one scene: no tabs or second window, and no version history (macOS's document apps
  need one window per file).
- Undo history isn't kept across launches, nor restored with a crash backup.
- Undoing a New Scene or Open leaves the unsaved dot on (and undoing New Scene restores the document and file link, not camera, pins, or transient viewing modes).
- A drag on the picture that closes a popover (a color swatch's) also turns the view, as a click
  outside a popover does in other Mac apps. The view is saved and never undone, so after undoing
  every edit, Quit still asks "Save changes?" (see "How it was checked").
- A file saved by a later Foldscape with a higher version number won't open. Foldscape 1.3 and
  older refuse version 2 files (timelines with keys).
- On macOS 27.0, double-clicking the title bar often doesn't fill the window, though sometimes
  it does (checked with the Mac's double-click action set to Fill; Zoom not tried). It is a macOS fault: other windows whose title
  shares a row with the toolbar do the same (see "How it was checked"). Window → Fill still
  works. Check again after a macOS update.

## Decisions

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
  screen text changed: labels say "color", the keys stay `planeColours`, `sunColour`. A new setting
  is a new optional key whose absence means its default (or "off"), not a version bump. That is how
  the mixer, the timeline, the kept morph and every later scene part were added (steps 12a to 12d).
- **`mixer` and `timeline` sit beside `scene`, not inside it, and an empty one isn't written.**
  `SceneModel` stays one picture, so presets and the scene inside a rendered image are plain scenes,
  and files and presets from before the mixer read as before (steps 12a, 12d).
- **Missing material, lighting or post take `forOlderFiles`, not today's defaults (material and
  lighting also in a mixer's B, which holds no post).** Without it a file from before post existed would open at today's AgX exposure with the newer,
  paler colours and blow out. Files saved since step 13a hold every field, so they aren't affected.
  The `forOlderFiles` numbers are a file-format promise: don't retune them with the defaults.
  Guarded by `SceneFileTests`, `MixerTests` and the two old files in `GalleryTests` (step 13a).
- **A fractal with planes but no `foldPasses` reads 1 pass, not the default 5.** Files from before
  symmetries fold once through their own planes; only a file with no planes either takes today's
  planes and the passes they need. Guarded by `SymmetryTests.foldPassesLoadAndClamp` (step 17b).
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
  alone: the typed value and the choice are both kept, in either order. `endTyping` looks for the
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
  scene is Untitled, so Save asks where instead of recreating the file unseen. A backup that can't
  be read (damaged, or from a newer version) is deleted without asking (step 27b).
- **A damaged timeline or mixer opens with a warning, and the window forgets the file.** Before,
  one bad value dropped every key without a word, and Save wrote the file without them (found by
  step 40d's review). A damaged key is skipped on its own (`Timeline.Reading`); a damaged mixer
  goes whole, since end B is one picture. Refusing the file was rejected: the scene still opens.
  Keeping the file's name with a warning was rejected: one ⌘S would still lose the damaged part,
  which a hand edit of the original can often repair. Restoring a crash backup follows the same
  rule (bug fix, 2026-12-05).
