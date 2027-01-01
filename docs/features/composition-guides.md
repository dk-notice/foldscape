# Composition guides

## What it does

Draws thin lines over the window's picture to compose by, and marks the parts of a phone's
screen that something else will cover. They are a layer of the window only: no saved image,
video, pin or thumbnail has them.

| Guide | What it draws | Where |
|---|---|---|
| Thirds | two lines each way, a third of the way in from each edge | any frame |
| Golden Ratio | two lines each way, 38.2 % of the way in from each edge (the golden section grid, sometimes called the phi grid) | any frame |
| Diagonals | the picture's two diagonals, corner to corner | any frame |
| Center Cross | a small cross at the picture's middle | any frame |
| Lock Screen Clock | the date and clock near the top of an iPhone's Lock Screen, and the strip at the bottom with the flashlight and camera buttons | the upright iPhone frame |
| Reels Safe Area | the top and bottom bands the Reels app covers with its header, caption and buttons | an upright `9:16` frame |

The last two dim the covered part, outline it and name it. They belong to one frame each: in
any other shape their menu items are greyed out and nothing is drawn.

## How to use it

- **View → Guides**, or the **Guides** row of the toolbar's **Viewport Quality** popover. Each
  guide has a checkmark; several can be on at once.
- **Show Guides** (`⌥⌘G`) hides or shows the ticked guides without changing which are ticked.
  Ticking a guide while they are hidden shows them. Show Guides with nothing to draw in the
  frame (nothing ticked, or only a phone's guide in another frame) ticks Thirds as well. Its
  own checkmark is on while something is drawn.
- A phone's guide needs that phone's frame: choose **View → Aspect Ratio → iPhone** for the
  Lock Screen, or **16:9** with **Portrait** on for Reels ([Aspect lock](aspect-lock.md)). A
  Custom frame typed as the same shape (`1080 : 1920`) counts. A phone's guide that is ticked
  stays ticked under another shape and comes back with its own.
- With no aspect lock (Free) the four general guides cover the whole picture.
- The choice is remembered across launches. It is not part of the scene: it isn't saved in a
  scene file, isn't undone, and opening a preset leaves it alone.

Clicks, drags and scrolling go through the guides to the picture. The guides end at the
picture's edge, never on the matte, and stay in Clean Canvas, since they have a switch of
their own.

The [control channel](control-channel.md)'s `state` reports the guides drawn now as `guides=`
(`none`, or names such as `thirds,center-cross,lock-screen-clock`), its `menu` command
switches them (`menu View > Guides > Thirds`), `capture-window` shows them and `capture`
doesn't.

## How it works

`CompositionGuides` (the model) holds which guides are ticked and whether they are shown, and
gives each guide's lines and covered areas as fractions of the picture. The center cross alone
needs the picture's shape, so that its two arms are the same length on screen.

`CompositionGuidesOverlay` (the view) draws them with a SwiftUI `Canvas` laid over the
picture's own view inside `PictureFrame`, so it always has the picture's size. While no guide
is drawn there is no canvas at all. Each line is
drawn twice, a wider dark stroke under a light one, so it reads on a bright picture and on a
dark one. The overlay takes no input and is hidden from accessibility.

The renderer never sees the guides. Final renders, videos, pins, thumbnails and the control
channel's `capture` all come from the renderer, which is why none of them can show a guide.

Whether a frame is a phone's is decided by its ratio, within the 1 % the export sizes use
(`ExportSizes.isSameShape`), not by which menu item was chosen.

## Files

- `Foldscape/Model/CompositionGuides.swift`: the guides, their lines and covered areas, which
  frame offers which, and reading and writing the preferences.
- `Foldscape/UI/CompositionGuidesOverlay.swift`: the drawing. `PictureFrame` lays it over the
  picture.
- `Foldscape/UI/ViewMenu.swift` and `ViewportQualityPopover.swift`: the controls.
- Tests: `CompositionGuidesTests` (where each guide's lines fall, the center cross's equal
  arms, which frame offers a phone's guide, the covered areas, Show Guides, the preferences)
  and `PictureFrameTests` (with every guide ticked in a free picture, so the four general ones
  drawn, the picture is still the same view and a click at its middle reaches it).

## Known limits

- **The Lock Screen's numbers are an estimate, not a measurement.** Apple publishes no layout
  for the Lock Screen. The clock band is drawn from 11.5 % to 29 % of the height and the bottom
  strip from 86.5 % down, judged from the look of an iPhone's Lock Screen, not measured on a
  device ([hand checks](../hand-checks.md)). Since iOS 26 the clock can be stretched much
  taller than this, and widgets under the clock take more room.
- **The Reels numbers are unofficial.** Instagram publishes none for ordinary Reels. The bands
  are the top and bottom 250 of 1920 pixels, the figure creator guides commonly give; the
  buttons down the right edge are not marked.
- No golden spiral: it has four orientations and needs a way to pick one.
- No test looks at the drawn pixels: the tests check the numbers the drawing uses, and the
  drawing itself was checked in the built app.
- Choosing a guide from the popover's **Guides** menu wasn't tried in the built app: automated
  control can't open a pop-up menu in the background ([hand checks](../hand-checks.md)). The
  row and its title were seen, and the View menu's items, which set the same values, were
  used.

## Decisions

- **A viewing choice, drawn by the window** (step 76; recommended, owner OK'd, 2026-12-31).
  The plan's "never in a render" holds by construction: the renderer has no input for the
  guides, so nothing that saves a picture needs a rule to leave them out. Drawn in the shader,
  every export path would need one.
- **Several at once, with one Show Guides switch** (step 76; recommended, owner OK'd,
  2026-12-31). Thirds with a center cross is a common pair; the switch compares the picture
  with and without them in one key press, without ticking each again.
- **The golden ratio is the grid, not the spiral** (step 76; recommended, owner OK'd,
  2026-12-31): see Known limits.
- **Diagonals run corner to corner** (step 76). The other meaning, 45° lines from each corner
  (the "diagonal method" some photo editors draw), coincides with it only in a square; corner
  to corner is the line a diagonal composition follows in the frame it will be seen in.
- **A phone's guide is offered by the frame's ratio and only there** (step 76). In another
  frame the covered bands would mark nothing real. By ratio, so a Custom `1080 : 1920` counts.
- **The Reels safe area joined this step** (step 76; owner, 2026-12-31), from
  [ideas](../ideas.md).
