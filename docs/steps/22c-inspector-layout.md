# Step 22c — Inspector layout

Layout only: no setting, undo name, scene file or rendering change.

## What was built

- The inspector has four tabs, ordered from the object out to the viewer (`InspectorTab`):

  | Tab | Icon | Sections |
  |---|---|---|
  | Shape | `cube` | Fractal, Base Shape, Fold Planes, Pre-/Post-transform (unchanged) |
  | Surface | `paintpalette` | Material |
  | Light | `sun.max` | Light (light ball, sun, sky colors, bounces) |
  | Camera | `camera` | Camera, Lens, Post |

- View → Shape / Surface / Light / Camera: ⌥⌘1–4 (Camera moved from ⌥⌘3 to ⌥⌘4).
- A remembered "look" tab (from before this step) opens Surface: `InspectorTab(remembered:)`.
  Open/closed sections keep their own UserDefaults keys, so nothing else moves.

## Decisions

- **Why split now:** steps 23–25 add lights, ground and fog, and Batch 3 adds roughness, metal and clear
  coat. The old Look tab (material + light + post, ~30 rows with the gradient) would have doubled.
  New lighting and setting go on **Light**, new material settings on **Surface**, glow (25) on Camera with Post.
- **Post on Camera, not Light** (owner agreed 2026-12-01): exposure, vignette, grain and chromatic
  aberration are camera and film effects, and the Camera tab was the shortest.
- The Light section itself is unchanged; step 23 reshapes it around the lights list. If ground (24)
  feels out of place under "Light", the tab can be renamed then (e.g. "World").

## Tests

- `InspectorTabTests`: every tab's remembered value comes back; "look" → Surface; nothing or an unknown
  value → Shape. All 272 tests pass; reference images unchanged.
- On screen (background computer use): with `inspectorTab` set to `look` the app opened on Surface; the
  View menu lists the four tabs; Light and Camera tabs checked by screenshot (Camera, Lens, Post fit).

## What to try in the app

Click the four icons at the top of the inspector, or ⌥⌘1–4. Post settings are now at the bottom of the
Camera tab.
