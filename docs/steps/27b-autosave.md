# Step 27b — Autosave (crash backup)

A safety net for long tweaking sessions: unsaved changes are backed up quietly, and after a crash,
Force Quit or power cut the next launch offers them back. Save, Open and the scene file are unchanged.

## How it works

- **Backup** (`Autosave`, Model): two files in `~/Library/Application Support/Foldscape/Autosave/`.
  `Scene.foldscape` is an ordinary scene file (scene, mixer, timeline, camera included), written the
  way Save writes one. `Source.json` names the scene file those changes belong to (`{}` when the scene
  was never saved).
- **When** (`AppState+Autosave`): every 15 seconds (owner chose), only while `hasUnsavedChanges` is
  true, and only when something differs from the last backup. Writing takes well under a millisecond.
- **Removed** when the scene counts as saved (`markSaved`: Save, Open, a preset on a saved scene),
  when undo leads back to the saved scene (next tick), and on any clean quit
  (`AppDelegate.applicationWillTerminate`, after "Save changes?" is answered, Don't Save included).
  So a backup found at launch means the app didn't quit cleanly.
- **At launch** (`AppDelegate.state` → `startAutosaving`): an alert "Foldscape quit unexpectedly.
  Restore your unsaved changes to “Name”?" (or "…your unsaved scene?" if it had no file), buttons
  **Restore** (default) and **Don't Restore** (deletes it). A file opened from Finder at launch waits
  until this is answered, then asks "Save changes?" as usual.
- **Restore** opens the scene file as saved (if it still exists and reads), then loads the backup on
  top as one undo step, "Restore Unsaved Changes": the window shows the unsaved dot, Save writes to
  the file, Undo goes back to the file as saved. If the file was deleted since, the restored scene is
  Untitled, so Save asks where rather than recreating it unseen. The backup is written again at once,
  so a second crash still finds it.
- A backup that can't be read (damaged, or a newer file version) is deleted without asking.

## Decisions

- **Not a document app** (`DocumentGroup` autosave means one window per file, ruled out in 12c), and not
  macOS window restoration (that brings back windows, not edits). A timed backup file is the simple fit.
- **15 s** (owner): at most 15 s of work lost; the comparison and write cost nothing measurable.
- Undo history isn't restored, only the scene.

## Tests

`AutosaveTests` (11): round trip of both files; nothing written when nothing is unsaved; unsaved
changes written; saving removes the backup at once; undoing back to the file removes it at the next
tick; an unchanged scene isn't written again; restore brings changes back unsaved, re-backed-up, and
undoable to the file; restore without a file is Untitled; restore for a deleted file forgets it; a
damaged backup reads as none.

On screen (branch build): set Scale to 2.5, the backup appeared within 15 s; `pkill -9` the app, the
backup survived; relaunch showed the Restore question; Restore brought back Scale 2.5, and Quit then
asked "Save changes?"; Don't Save quit and removed the backup.

## Try in the app

Change something, wait 15 seconds, then Force Quit Foldscape (⌥⌘Esc). Open it again: it asks to
restore your changes.
