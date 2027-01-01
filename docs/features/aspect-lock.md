# Aspect lock

## What it does

Holds the window's picture to a chosen shape (`16:9`, `4:5`, an iPhone screen, …) with a dark
matte around it. Without it the picture fills whatever room the panels leave, so opening the
inspector changes what is in the frame. With it, opening or closing a panel can make the picture
smaller or larger, but never changes what it shows.

The shapes, in the menu's order:

| Shape | Upright (Portrait on) | Good for |
|---|---|---|
| Free | | the picture fills the room it has (the default) |
| 1:1 (Square) | | Instagram square, album art |
| 5:4 | 4:5 | Instagram portrait, an 8 × 10 print |
| 4:3 | 3:4 | iPad, a classic photo; upright, Instagram's profile grid |
| 3:2 | 2:3 | photo prints, the 35 mm frame |
| 16:10 | 10:16 | a MacBook's screen |
| 16:9 | 9:16 | video and TV; upright, Reels, Stories and Shorts |
| 2.39:1 (Cinema) | 1:2.39 | cinema, and an ultrawide monitor (3440 × 1440) |
| iPhone (9:19.5) | on its side, 19.5:9 | an iPhone wallpaper |
| Custom | | any two numbers; the frame is at most 4 : 1 |

## How to use it

- **View → Aspect Ratio**, or the **Aspect** row of the toolbar's **Viewport Quality** popover.
- **Portrait** (in both places) stands the frame upright; it is greyed out where there is
  nothing to turn (Free, the square, a square Custom). It is kept when the shape changes, so
  an upright `16:9` becomes an upright `3:2`. Choosing **iPhone** switches Portrait on, since
  that screen is upright; switch it off for a phone on its side.
- **Custom:** choosing it from the menu opens the popover, where its two boxes are. They are a
  ratio or a pixel size, width then height: `4 : 5` is an upright frame, and so is
  `1080 : 1350`; typing one switches Portrait on. The numbers stay as typed; a shape further
  from square than 4 : 1 gives a 4 : 1 frame.
- The choice is remembered across launches. It is not part of the scene: it isn't saved in a
  scene file, isn't undone, and opening a preset or someone else's scene leaves it alone.

The height of the picture always shows the same part of the scene, because the camera's field of
view is measured top to bottom. A wider shape shows more at the sides and a narrower one less:
changing the shape is not a crop of the picture that was there.

Clicks, drags and scrolling on the matte do nothing. A drag that starts in the picture carries
on when the pointer leaves it. The pills and notices stay where they were, over the whole room,
matte included, and so does the colored hairline that shows Move is on Light or Fractal.
The [composition guides](composition-guides.md) are drawn inside the picture only.

What follows the picture's shape follows the lock: **Render Final Image…**'s *Window size* is the
locked picture's size (in **Export Video…** too) and both dialogs list sizes of the locked
shape, with the destination that shape is for ([Final render](final-render.md), "Sizes that
follow the aspect lock"), **Frame Shape** fits the shape into the
locked frame, Mutate and Variations check their candidates in it, and the
[control channel](control-channel.md)'s `capture` saves the picture alone (`capture-window`
shows the matte). Its `state` reports the lock as `aspect=` (`free`, `9:16`, a Custom shape by
its numbers).

## How it works

The picture's own view is made smaller and centered in the room; nothing draws into part of a
full-size view. The renderer's size, the camera's aspect, and every click, zoom, eyedropper and
probe already measured from that view, so they follow the lock without knowing of it, and no
shader does either.

`AspectLock` (the model) fits the largest rectangle of the shape into the room in whole pixels,
with whole-pixel gaps, so the drawable has exactly the fitted size and the picture is never
resampled. The side it works out is rounded to the nearest pixel: `2.39:1` in a room 2366
pixels wide is 2366 × 990. `PictureFrame` (the view) lays the picture out there over the matte.
A free picture gets no size at all and fills the room as before.

The lock lives in `ViewportState` with the other viewing choices and is written to the
preferences when it changes.

## Files

- `Foldscape/Model/AspectLock.swift`: the shapes, Portrait, the Custom numbers, names, the fit,
  and reading and writing the preferences.
- `Foldscape/UI/PictureFrame.swift`: the picture inside its matte. `ContentView` puts the Metal
  viewport in it.
- `Foldscape/UI/ViewMenu.swift` and `ViewportQualityPopover.swift`: the controls.
- Tests: `AspectLockTests` (the fit in odd-sized rooms, Portrait, the iPhone, Custom and its
  limits, the preferences) and `PictureFrameTests` (a change of shape resizes the same view).

## Known limits

- A panel that leaves too little room makes the picture smaller, and a resized picture starts
  its samples again. What the frame shows doesn't change.
- A shape is exact only to the nearest pixel.
- No test drives the real Metal view inside the frame: `PictureFrameTests` uses a stand-in, and
  the pointer's mapping in a locked picture was checked once in the built app.
- Pinch, Shift-drag and right-drag that start at the matte's edge weren't tried: automated
  control can't send them ([hand checks](../hand-checks.md)).

## Decisions

- **A viewing choice, not saved with the scene** (step 74; recommended, owner OK'd,
  2026-12-31). Saved with the scene, every preset opened could change the frame, when the point
  is to judge every trial in the same one; it would also need a blend rule, a Timeline track and
  every built-in preset written out again. A scene that remembers its own shape could be added
  later as an optional key in the file.
- **The view is made smaller; no picture rectangle is passed around** (step 74; recommended,
  owner OK'd, 2026-12-31). Every consumer already measured from the view. The picture must stay
  one view whatever the shape (no `if` between a free and a locked layout): a second view is a
  second renderer, which compiles its kernels again.
- **The list of shapes** (step 74; recommended, owner OK'd, 2026-12-31): every shape someone
  composes for is in this list, so the export's destinations need only add pixel sizes. `5:4` is
  there for Instagram's `4:5`; `21:9` has no entry because an ultrawide monitor is `2.39:1`.
  Left to Custom: `1.85:1`, `2:1` and A-series paper.
- **Portrait is kept across shapes, and the iPhone switches it on** (step 74). Someone composing
  upright pictures stays upright while trying shapes; an iPhone on its side is the rare case.
- **A Custom frame is at most 4 : 1, and its numbers are kept as typed** (step 74): Frame Shape
  and the Mutate probes measure no longer a frame than that (`Renderer.safeAspect`), and a
  longer one would be framed as if it were shorter. The limit is applied to the frame, never
  to the numbers: the two boxes are filled one at a time, and cutting a half-typed `16 : 1`
  down to `4 : 1` made `4 : 9` of the `9` typed next.
- **The matte takes no input, and the HUD stays over the whole room** (step 74). A point outside
  the picture has no place in it to aim at; and in a narrow upright frame the pills would crowd
  each other.
