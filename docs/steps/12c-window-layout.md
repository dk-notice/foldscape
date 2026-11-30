# Step 12c — Window layout

Layout and Mac basics only: no setting, rendering or undo change. The scene file's contents are
unchanged; only its name ending is new (`.foldscape`).

## What was built

- **Inspector tabs** (`Inspector`, `InspectorTab`): icons at the top, Shape (fractal, base shape, fold
  planes, transforms), Look (material, light, post), Camera (camera, lens). View → Shape / Look / Camera
  (⌥⌘1–3) switch tabs and open the inspector if it's hidden.
- **Xcode look**: labels right-aligned in a fixed 92-point left column, wrapping onto two lines when long
  (`InspectorRow`, a `LabeledContentStyle`); plain bold headings with a thin line that open and close their
  section, Reset on the right (`InspectorSection`). Slider rows: label and number box on one line, the
  slider under them in the right column (`SliderRow`). Panel 280–420 points, 320 by default.
- **Remembered across launches** (UserDefaults, not scene files): the tab, which sections are open (fold
  planes and transforms start closed), whether the mixer strip shows.
- **Toolbar** (`ContentView`): debug view, samples, Denoise, HDR, Render Final Image, mixer strip,
  inspector. The View menu keeps ⌘1–⌘7 and ⌘D.
- **Mixer strip** under the picture (`MixerStrip`): B menu, A ━●━ B slider, amount, Keep Mix, Swap.
  View → Show/Hide Mixer (⌥⌘M). It's a `VStack` so 12d can add the timeline as a second line. Takes its
  own space, never covers the picture. While mixing, "Showing mix · 40 % towards B · the inspector shows A"
  sits bottom-right on the picture (`MixLabel`), even with the strip hidden.
- **Mixer menu**: Keep Mix (⌘K), Swap A and B (⇧⌘K).
- **Mac basics** (`AppState+Files`, `DocumentWindow`):
  - Scenes save as `.foldscape` (JSON inside, `SceneFile` unchanged). Declared in `Foldscape-Info.plist`
    (repo root, merged with the generated Info.plist through `INFOPLIST_FILE`): Finder opens them in
    Foldscape; `.json`, PNG and HEIC are opened as Viewer (never claimed).
  - File → Open Recent (macOS's own list, `NSDocumentController`, so the Dock icon menu has it too).
  - The unsaved-changes dot in the red button, the file's icon beside the title (shows on hover),
    "Untitled" until saved.
  - "Save changes?" (Save / Cancel / Don't Save) before Open, Open Recent, a Finder open, closing or
    quitting. Save on an untitled scene shows the save panel; cancelling it cancels the whole action.
- No window tabs (`NSWindow.allowsAutomaticWindowTabbing = false`).

## Key decisions

- **Unsaved = compared, not counted:** `hasUnsavedChanges` is scene (camera included, owner agreed) or
  mixer ≠ what was last opened or saved. Undoing back clears the dot. An opened file or picture becomes
  the saved state; a preset does only if nothing was unsaved before, so earlier edits still make Quit ask.
  Undoing an Open leaves the dot on (safe direction; not worth tracking).
- **Not a document app** (`DocumentGroup`): one window per file, and the renderer is built around one
  window. So no autosave or version history.
- **One place asks before quitting:** a close (red button, ⌘W, Close All) goes through Quit: `CloseGuard`
  sits in front of SwiftUI's window delegate (forwarding everything else) and calls `NSApp.terminate`.
  `applicationShouldTerminate` asks, in order: an unsaved finished render (its file failed), a running
  final render, unsaved changes. Nothing is stopped or saved until every question is answered; Cancel at
  any keeps everything. A number box still being typed in is committed first (terminate again next turn).
- **Files from Finder** go to `AppDelegate.application(_:open:)`. The scene uses
  `.handlesExternalEvents(matching: windowIsOpen ? [] : ["*"])`: with the window open SwiftUI must leave
  them alone (a `WindowGroup` makes a new window and renderer per file; a `Window` scene closes and
  reopens its window, and closing quits). Before the window exists (app launched by opening a file) the
  scene must take the event, or no window appears; the delegate holds the file until `state` arrives.
  `handlesExternalEvents(preferring:allowing:)` on the view did not stop the second window.
- **Not `.formStyle(.columns)`:** its label column is as wide as the longest label ("Chromatic
  aberration"), which pushed the Look tab past a 320-point panel and made the panel width jump between
  tabs. The fixed column is how Xcode does it. Grade switch reads All / R / G / B to fit.

## Tests

- `UnsavedChangesTests`: starts saved, edit then undo, camera and mixer count, save, opened file,
  preset over saved vs unsaved scene. All 141 tests pass; reference images unchanged.
- On screen (computer use): all three tabs, remembered tab and sections, View menu commands, mixer strip
  and label (a scene file with a 40 % mix), Keep Mix from the menu, the dot, Save to a new file, Open
  Recent, "Save changes?" on Close / Quit / Finder open (Cancel, Save, Don't Save), Finder open with the
  app closed and running (one window), quitting during a final render with unsaved edits (Save What's Done,
  then Cancel at the second question: app stays, render continues).

## Try in the app

- Click the three icons at the top of the inspector, or ⌥⌘1–3. Close Fold Planes, quit, relaunch: it stays
  closed, on the same tab.
- Toolbar: switch to Normals, change samples, toggle Denoise.
- Mixer strip: B → a preset, drag the slider: the label appears bottom-right. ⌘K keeps the mix.
- Change anything: the red button gets a dot. ⌘Q asks "Save changes?". Save as a `.foldscape` file, then
  double-click it in Finder with Foldscape closed, and again while it's open with an edit: it asks first,
  and never opens a second window.
- Pop-up menus and ⌘-shortcuts weren't clickable in the background: check the toolbar pop-ups, the B menu
  and ⌥⌘1–3 / ⌘K by hand.

## Rode along (after the merge)

- **Color wheel** in the color popover (`ColourWheel`): hue around the circle (red on the right, then
  clockwise), saturation outwards from the grey centre, drawn at the current brightness (hue stops and
  centre grey made at that brightness, so each point shows the color it picks). Brightness slider with sun
  icons, H/S/B boxes for exact values. One drag = one undo step, also when a drag is cancelled
  (`@GestureState`). Dragging through the exact centre keeps the hue. Maths in `HSBColour.wheelPoint` /
  `setWheelPoint`, tested in `HSBColourTests`.
- **US spelling on screen:** "color" in labels, popover titles, undo names, the Albedo key and the PNG
  16-bit text. Code names and file keys stay "colour" (`CLAUDE.md`).
- Background computer use can't drag on a popover or commit its boxes reliably: the wheel drag and its
  look at low brightness are for the owner to check by hand.
