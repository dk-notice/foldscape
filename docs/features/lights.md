# Lights

## What it does

The fractal is lit by the sun and the sky (see [Sky and fog](sky-and-fog.md)), plus up to three
extra lights. An extra light is **directional** (far away, like a second sun), **local** (a
free-standing 3D sphere or point bulb placed spherically around the shape, dropped inside a
hollow with **Place at Camera**, set off a surface by a click on it (**Place**), or made to **travel** with the camera like a lamp on an arm and left where it is with
**Leave It Here**,
with physical distance fall-off and a radius, all round or narrowed to a **beam** aimed at a
spot, a spotlight), or the
**headlight** (a light at the camera that reaches into crevices and insides: a gentle fill light
when new, narrowed to a beam like a torch's, or carried a little ahead of the camera like a
lantern). Every directional and local light can be placed by eye on a light ball, dragged in the
picture, or typed in as angles (a local bulb goes round the spot it aims at, so its beam stays
on what it lights); the headlight travels with the camera and shines where it looks,
until **Leave It Here** turns it into a local light standing where it was.
Every light, the sun too, has an **On** switch: off, it lights nothing and keeps its settings.
Three tools work by a click on the surface in the picture: **Aim** points a local light's beam
at the spot, **Place** stands its bulb off the surface there, and **Highlight** moves any light
but a headlight so that its reflection lands there.

| The sun alone (the default) | Plus a directional fill light | Plus a headlight |
|---|---|---|
| ![The default scene, lit by the sun](../images/feature-lights-sun.jpg) | ![A fill light lifts the shadow side](../images/feature-lights-fill.jpg) | ![A headlight lights the crevices](../images/feature-lights-headlight.jpg) |

The fill light lifts the side the sun leaves in shadow; the headlight lights the hollows facing the
camera.

| Inside a hollow (Sierpinski Octahedron, moved in) | The headlight switched on | Narrowed to a 45° beam, brightness 1 | Carried ahead: Distance 0.3, Fall-off 0.5 |
|---|---|---|---|
| ![A sunlit shape seen from inside a dark hollow](../images/feature-lights-hollow.jpg) | ![The headlight fills the hollow evenly](../images/feature-lights-hollow-headlight.jpg) | ![A narrow beam lights a spot in the middle](../images/feature-lights-hollow-spot.jpg) | ![A lantern ahead of the camera casts soft shadows](../images/feature-lights-hollow-ahead.jpg) |

| Close local bulb wrap (default shape, Distance 2.4, Radius 0.3) | Cavity bulb inside a Sphere Cutout hollow (Distance 0.25, Radius 0.15) | A local spotlight (Distance 4, Radius 0.1, Beam width 28°, Soft edge 0.5) |
|---|---|---|
| ![A warm free-standing local bulb wrapping closely around the front right of the default shape](../images/feature-lights-local-wrap.jpg) | ![A warm local bulb parked inside a scooped Sphere Cutout hollow illuminating the inner walls while the outer shell stays cool](../images/feature-lights-local-cavity.jpg) | ![The same bulb further out and narrowed to a beam: a soft-edged pool of light on one side of the shape, the rest left to the dim sun and sky](../images/feature-lights-local-spot.jpg) |

All three local-light pictures dim the sun and sky so the bulb's close inverse-square fall-off, radial cavity shadows and beam stand out.

| The **Macro Softbox** mood (Fossil Reliquary) | The **Backlit Coral** mood (Undertow, with Roughness 0.3, Subsurface 1, Depth 0.4, Directionality 0.75) |
|---|---|
| ![A pale knobbly shape on black, lit softly from the upper right, its hollows in shadow](../images/feature-lights-mood-macro-softbox.jpg) | ![A twisted ribbon of thin fins on black, its thin fins glowing warm where the light behind them comes through](../images/feature-lights-mood-backlit-coral.jpg) |

Both moods hold their main light on a bulb that travels with the camera. Backlit Coral's picture has Subsurface switched on: its glow is light coming through thin parts.

## How to use it

Inspector → Light tab, **Lights** section. Every row: [controls.md, Light tab](../controls.md#light-tab).

- **The Light Stack** heads the section: a row for the sun, each extra light, the headlight,
  the sky and glowing surfaces (**Emissive**). A row has an **On** box, an
  **S** for Solo, a dot in the light's color (a diamond for the headlight, a gray ring for a
  light that gives nothing), its name, and its brightness as a small number tile, the same
  number as the tile below. So the lights can be balanced against each other in one place.
- **Pick a light:** click a light's name in the stack to show its rows below. **Sky** opens
  the Sky Light section and **Emissive** the Global section, which hold their settings.
  **+** adds a local bulb where a fill light would
  go (opposite the sun and at least 15° up, a third as bright, or brightness 1 with the sun
  off), as far from the shape's middle as the camera is, lighting near and far alike (Fall-off
  0). **−** removes the extra light shown.
- **On**, the box at the start of a light's row, switches that light off and on. Off, it lights nothing
  (the sun's halo goes out with it), its rows are dimmed but can still be set, and its dot on
  the ball is small and gray. Its settings are kept and saved with the scene.
- **Sky** and **Emissive** have the same box. Sky off is the picture at Sky Light's
  Brightness 0: the sky gives no light, and where the sky is the backdrop too, that goes
  black (a separate backdrop, World → Backdrop, stays). Emissive off is the Emissive
  multiplier at 0: no surface glows. Either number stays on its tile and comes back with the
  switch. A mood switches the sky on and leaves Emissive as it is. The two boxes belong to
  the Sky Light and Global sections' settings: those sections' Reset switches them back on,
  and the Lights section's Reset leaves them.
- **The headlight** has the stack's Headlight row. With no headlight in the scene the row is
  dimmed, and a click on it adds one, switched on (it is one of the three extra lights, so with
  three others the row isn't offered). From then on it stays in the scene, and **On** switches it like any light;
  **−** removes it to make room, and picked again it comes back with the settings it had,
  until another scene or preset is loaded or the section is Reset. A new headlight is a fill
  light: at the camera, all round, fall-off 0, brightness 0.25, size 30°.
- **The light ball** is a live-lit sphere standing for the scene as the camera sees it, shaded in
  real time by every active directional and local light (sun + extra lights), headlight fill, and
  sky tint, its lower half taken to the sky's **Below** color by **Below amount**
  ([Sky and fog](sky-and-fog.md)) (and showing only the soloed light while a **Solo** is on), with a dot per light in its
  color. A solid dot lights the side you see; a hollow ring shines from behind, towards the camera
  (rim light, tracing a grazing crescent along the sphere's edge). A local bulb shows a subtle
  outer halo around its dot or ring; a headlight is a diamond in the middle. The shown light has a
  white ring. Click a dot to show its light, drag it to move it (if the ball goes away with
  the button down, its tab switched with ⌥⌘1–8, the light is written where it was left), click elsewhere on the ball to
  move the shown light there, click **Front** or **Rim** directly under the ball (or double-click
  a dot) to flip it front ↔ behind. A press while a number box is still being typed in waits a
  moment for that number to land, so the typed value is kept and is its own undo step
  (`TypingHandoff`). Under the ball, the light's name says where it shines from ("Light 1: right,
  in front", "Local 1: upper left, in front", "Headlight 2: at the camera").
- **In the picture:** switch the floating **Move** pill at the top center of the picture to **Light**
  (tinted warm amber with the active light's name and a subtle amber viewport perimeter hairline),
  then drag: the shown directional or local light swings in camera view space, matching the light
  ball (right → lit more from the right on screen, up → higher on screen, even at steep camera
  pitch; a local bulb goes round the spot it aims at, at its current Distance: the shape's
  center until the light is aimed). **Option-drag** does the
  same whatever Move says. With a headlight shown, dragging leaves the camera still and displays
  a brief HUD notice instead of silently orbiting the camera. Rows and gestures:
  [The Move picker](../controls.md#the-move-picker).
- **The tiles:** for extra lights other than the headlight, **Kind** switches between
  **Local** and **Directional** (keeping Azimuth, Elevation, Follows camera, Brightness, and Color;
  a bulb that travels with the camera becomes a Directional light that turns with it, from
  where the bulb is).
  Every light starts with Brightness and Color (its editor has a **Temperature** strip:
  below, "Color by temperature"); the sun and a directional light have Size
  between them (softer shadows, 0 to 90°; its bar is curved, so the small sizes, where shadows
  change most, get half of it, and its right end is a light a quarter of the sky wide, a
  scrim overhead), a local light and a headlight Fall-off. The sun, directional and local
  lights end with **Azimuth** and **Elevation** tiles, then **Follows camera** (the sun and a
  directional light) or **Placement** (a local light). A scrub on Azimuth
  stops at ±180°; a typed Azimuth wraps round: 270 becomes −90, the same direction.
- **The local light's tiles:**
  - **Distance:** how far the bulb is from the spot it aims at, in world units, along the
    light's direction. A light that was never aimed aims at the shape's placed center
    (`placement.position`), so for it this is the distance from the center. Scrubbing or
    typing it slides the bulb along the line to the spot, nearer or farther, and the aim
    stays: after **Place** it is how far off the surface the bulb stands. The tile has no
    bar: a scrub moves it one percent of its value a point and an arrow key five, and the
    number shows up to four significant digits, so it is as fine in a deep zoom as on a whole
    shape; typed, it takes `0…100000`.
  - **Radius:** the bulb's physical radius in world units (`0` gives crisp point shadows; larger
    values soften shadow edges and close wrap; curved bar `0…2`, typed up to `10000`).
  - **Full at:** how far from the bulb a surface gets the light's full Brightness (2 units for a
    new bulb; curved bar `0…15`, typed `0.000001…1000`). Nearer is brighter, farther darker. Dimmed
    at Fall-off 0, where distance doesn't count.
  - **Fall-off:** how fast the light fades with distance (`0` constant, `1` physical inverse-square
    around the **Full at** distance).
  - **Beam width** and **Soft edge:** the headlight's two tiles (below), about the way from the
    bulb to its aim. At 360 the bulb shines every way, as a new one does; narrower, it is a
    spotlight.
  - **Aim Here** and **Aim at Center** say where the beam points. A new light aims at the middle of what it stands around: the shape's center,
    or the point the camera looks at for a bulb that travels. **Aim Here** points it at the
    point the camera orbits now, the middle of the picture (the shape's center only until the
    view is panned); **Aim at Center** puts it back, and is dimmed while the aim is there.
    Neither moves the bulb: its Distance, Azimuth and Elevation are counted from the aim, so
    they change to say the same place from the new spot. From then on the bulb swings around
    that spot, by a drag or its tiles, and the beam stays on it. Each is one undo step.
  - **Placement** says how the bulb is held. Switching never moves the light in the picture
    or changes its bulb or fall-off, and its beam stays on the same spot: the numbers are
    converted. One undo step. A bulb that turns or travels carries its aim with it.
    - **Fixed:** it stays where it is in the world.
    - **Turns:** it turns with the camera's orbit around the shape's center (what **Follows
      camera** does for the sun). Tilting, panning and zooming leave it where it is.
    - **Travels:** it rides with the camera like a lamp on an arm. It stands around the point the
      camera looks at (its aim, until it is aimed elsewhere), follows the camera's turn and tilt, and Distance, Radius and Full at
      count in camera distances (Distance 1 is as far from its aim as the camera is from that point; Radius and Full at have bars
      `0…1` and `0…4`), so it keeps its place in the picture, its size and its fall-off
      when you orbit, tilt, pan or zoom. Azimuth and Elevation are then the picture's own:
      Azimuth 0 from behind the camera, 90 from the picture's right, Elevation up the picture.
      Option-click puts its three tiles back to Distance 1, Radius 0.1 and Full at 1.
  - **Place at Camera:** drops the bulb at the viewport camera's current world position and makes
    it **Fixed**, with its beam pointing where the camera looks, so you can pull back and
    leave it anchored inside a hollow (one undo step).
  - **Leave It Here** (shown while Placement is Turns or Travels): makes the bulb Fixed where
    it is now, with the size, fall-off and aim it has, so the camera can move on without it: carry
    a lamp into a room, leave it, pull back. One undo step, "Leave Light Here". It does what
    choosing Fixed does; with Lights keys in the Timeline it is an edit at the cursor like any
    other (keyed there with Auto-Key on, or once the previewed edit is keyed), and from the
    key before it the lamp then rides with the camera and stops where it was left.
- **The Light Guide** draws the shown Local light over the picture while the Light tab is
  open, Move is on Light or an In picture tool is on: its bulb, a line to its aim, a cross
  on the aim and the rim of a beam of 150° or less
  ([Light Guide](light-guide.md)).
- **In picture** (a row of three switches above Azimuth and Elevation, one on at a time): the
  tools that work by a click on the surface, the ground included. While one is on the pointer
  over the picture is a crosshair and every click acts on the light shown, as one undo step;
  drags still do what **Move** says, and a double-click doesn't focus the lens. A tool the
  light shown doesn't take is dimmed (Aim and Place for the sun and a directional light).
  **Escape**, a second press, another tab, a collapsed Lights section, picking the headlight
  or showing only animated settings switches it off, and so does either eyedropper (Color
  and Surface tabs), which takes the picture's clicks in the same way; picking another light
  keeps it on. A click on the sky, or with the camera inside the shape, says "No surface
  under the pointer"; one while the shape's shader is still being prepared does nothing and
  says "Shader still preparing"; one with a tool left on for a light it doesn't take says so
  ("Place works on a Local light").
  - **Aim** (a local light): points the beam at the clicked spot, which is on a surface,
    where **Aim Here** takes the point the camera orbits. The bulb stays. Undo name "Aim Light".
  - **Place** (a local light): puts the bulb off the surface at the spot, on the side the
    surface faces, aims it at the spot and makes it **Fixed**, as Place at Camera does. How
    far off: the bulb's **Distance** as it is, so a distance you set carries from one
    click to the next; a bulb still aimed at the center (or with a Distance of 0) has
    no stand-off of its own and starts a tenth of the way from the spot to the camera, and at least
    one and a half times its Radius.
    Then set **Distance**, and swing the bulb round the spot with the ball, a drag or the
    angle tiles. Undo name "Place Light".
  - **Highlight** (the sun, a directional or a local light): moves the light to where a mirror
    at the spot would show it to the camera, so its highlight sits there. A directional light
    and the sun turn; a local bulb goes onto that line, as far from the spot as it was, keeps
    its Placement and aims at the spot, so Distance then slides it along the line with
    the highlight kept. Undo name "Place Highlight".
  - A headlight rides on the camera: the row is not shown for it.
- **Lighting Moods (Mood section, above Lights):** six one-click camera-relative moods (**Pure Black**,
  **Charcoal**, **Rim Lit**, **Golden Hour**, **Macro Softbox**, **Backlit Coral**) set the sun, extra lights, sky brightness/colors, and
  halo together with `Follows camera` on so they light the subject consistently from any camera
  angle while leaving Fog and Bounces untouched. The two macro moods (step 90) are for close-ups
  and floating specimens on black, and hold their main light on a Local bulb that **Travels**
  with the camera, so it keeps its place in the frame, its size and its fall-off at any zoom:
  **Macro Softbox** is a big, near, soft bulb from the upper right, with the sun as a faint
  cool rim from behind; **Backlit Coral** is a molten orange bulb behind the shape and to the
  left, with the sun as a low warm key from the right. Backlit Coral's glow is light through
  thin parts, so it needs Surface → Light Through → **Subsurface** (with **Directionality**
  up for the strongest glow); applied to a shape with none, a notice on the picture says where
  to switch it on, and the backlight then only draws a rim along the dark edges. A mood does not
  change Exposure: after Backlit Coral on a thin shape, **Meter** (⌘E) usually helps. **Warm**, **Neutral**, and **Cool** below them set
  only the sun and sky colors. Each is one undo step. A mood also takes Sky Light's **Below
  amount** to 0, and its chip goes out while that amount is above 0
  ([Sky and fog](sky-and-fog.md)). A mood switches the sun on and replaces
  the extra lights, but leaves a headlight as it is, on or off. A mood switches a separate backdrop
  (World → Backdrop) off, so the backdrop is the mood's sky, and a notice on the picture says
  so; with that section's **Keep when applying a Mood** ticked it leaves the backdrop alone.
- **The headlight's tiles:**
  - **Distance:** how far ahead of the camera the light is carried, along the view, as a share
    of the way to the point the camera orbits (0 at the camera, 1 at that point; the box takes
    up to 2). Carried ahead it is a lantern in the scene: things near the camera get less of
    it, and its shadows show. Pushed into a wall it goes dark: pull it back.
  - **Size:** the bulb's width as it looks from the camera, for softer shadows. Dimmed at
    Distance 0, where there are no shadows to soften.
  - **Beam width:** the cone's whole angle, about the way the camera looks (a local light's:
    about the way to its aim). 20° is a torch's spot,
    100° a flood that covers most lenses, 360 shines every way.
  - **Soft edge:** 0 ends the beam in a hard-edged circle; 1 fades it all the way from the middle.
    Wider than 180° the edge counts for less and less, down to nothing at 360, where the row is
    dimmed.
  - **Fall-off:** how fast the light fades with distance. 0 lights near and far alike, which is
    what a fill light wants; 1 is a real lamp, four times as bright at half the distance.
  - **Leave It Here** (under Distance and Size): the headlight becomes a **Fixed** local light in the same place in the list of lights, standing
    where the headlight was, with the same bulb, fall-off, color and beam, shining the way
    the camera looked: the picture doesn't change, and the camera can then move on without
    it. One undo step, "Leave Headlight Here". Its numbers are the local light's from then
    on (Radius and Full at in world units, an aim one camera distance ahead of
    the bulb, and that distance as its Distance). The Headlight row is free again: switched on, it brings a headlight with the
    settings the one left behind had. With Lights keys in the Timeline it is an edit at the
    cursor like a local light's: from the key before it the lamp rides with the camera and
    stops where it was left.
- **Follows camera:** the light turns with the camera, so orbiting keeps the picture lit from the
  same side. Azimuth 0 then lights from behind the camera, 90 from the picture's right. Only the turn
  follows: elevation stays the world's, so tilting the view never drops a light below the horizon.
  Switching it on or off doesn't move the light in the picture, also with Custom Camera on.
- **Solo:** click a row's **S** to see that light alone, with every other light and the sky dark, and the fog
  off (it takes the sky's color, so it would black out far things). It stays on until **S** is
  clicked again, so the light's brightness can be scrubbed while it is seen alone; one row at
  a time. A row that is switched off is shown as if on. **Sky** alone keeps the fog and the
  backdrop; **Emissive** alone shows glowing surfaces against black. While a Solo is on, a
  notice on the picture says which ("Solo: Sun · preview only") with **End** to switch it off;
  opening another scene, a preset or a pin ends it too, and adding or removing a light ends one on an extra light. Only the window's picture changes: nothing is saved or undone, and
  final renders and videos never see it.
- **Stops:** under a light's tiles, its Brightness also reads in stops ("−1.6 stops"): each
  stop is a doubling, and 0 stops is brightness 1. **½** and **×2** move it one stop down or
  up, as far as the number goes; each is one undo step. Sky Light's Brightness and Global's
  Emissive multiplier have the same line.

The Lights section's Reset puts the sun back to its default, removes the extra lights and shows the
sun's rows. Each drag,
click or typed value is one undo step ("Move Sun", "Move Light", "Add Light", …). Undo during a
light or fractal drag ends that drag: moving on with the button held does nothing until the next
press.

**Mixer and timeline:** lights pair up by place in the list. Two of the same kind blend setting by
setting (azimuth the short way round; a local light's distance, radius, Full at, fall-off and aim straight, so between two aims the bulb keeps going round the moving spot; a
headlight's distance and fall-off, and either's beam and edge, by value, so a spot widens smoothly into a flood). A
local light that travels with the camera at both ends blends its camera-relative numbers, so it
keeps travelling. One that travels at one end only moves without a jump: the other end is read
as the travelling light it would be for the camera at that end, the two blend as travelling
lights do, and Placement flips at halfway with the bulb kept where it is and its beam on the same spot. So a lamp left behind
at a key (**Leave It Here**) rides with the camera up to that key and stays there, and in the
Timeline the cameras are the Camera track's at each Lights key's time, wherever its own keys are. A
light on one end only fades in from brightness 0, and so does a light that is there at both
ends but switched off at one: it stays where the lit end has it and fades by its brightness, so
Keep Mix halfway keeps a light that is on at half its brightness. A headlight and a local light in one place
blend as one lamp: the headlight is read as the local light that travels with the camera in its
place, so it never dims, and between the two ends the light is a local one. Any other two kinds in one place (such as
Directional ↔ Local): the first dims to 0 at halfway, then the second rises, so no light pops. Ends
that differ in Follows camera blend in the world and switch at halfway without a jump.

## How it works

The renderer is a path tracer (see [math.md, "Path tracing, briefly"](../math.md#path-tracing-briefly)).
A small bright light is almost never hit by a randomly bounced ray, so on primary hits and 1st-bounce
indirect hits (`bounce < 2`) it sends one **shadow ray** straight at each active light (next event
estimation), and on deeper indirect bounces (`bounce ≥ 2`) with multiple lights it samples one
eligible light: if nothing is in the way, the light's contribution is added. Each directional light,
like the sun, aims its shadow ray at a Sobol point on its disc, so one sample has a hard shadow and
the average has soft edges as wide as the light's Size.

A **local light** (`LightKindLocal`) sits at `aim + localDistance * direction(cameraYaw:)`
in world space (`Light.localPosition`): its angles and distance are counted from the point it
aims at (`Light.aimPoint`, below), which is `placement.position` for a light that was never
aimed. Unlike a headlight, its `Brightness` is defined at a world reference distance
saved with the light (`Light.referenceDistance`, the **Full at** tile; 2 units for a new bulb and
for a file from before it was saved), so zooming or orbiting the camera never alters its
intensity. One that **travels with the camera** (`Light.travelsWithCamera`) stores its angles in
the camera's frame and its distance, radius and reference as multiples of the camera's distance,
and sits at `aim + localDistance × camera.distance × (its direction turned into the
world by the camera's right, up and forward)`, its aim being the camera's target until it is aimed. The renderer's uniforms are where that is turned
into world units (`ExtraLightUniforms`), so the shader sees a local light like any other and no
kernel changes. The inverse-square factor stops growing at the bulb's surface, as a round lamp's
light does: a surface inside the bulb gets what its surface gives. A point bulb has no surface,
so the factor stops a hundredth of **Full at** away, at 10,000×, and no bulb's limit is nearer
than that (the fog's light shafts keep the older limit, a tenth of Full at: Decisions). The
factor is then raised to `falloff`. When `localRadius > 0`, each sample picks a stratified point on the facing
disc perpendicular to `center - p` via `concentricDisc()` (clamped to `0.9 * centerDist` when very
close), keeping every sample at or beyond the bulb's center while softening shadows. Its shadow
rays pass `tMax = distance` through the unified `shadowUnoccluded()` march, and from `bounce ≥ 2`
onward `extraLightWeight()` applies conservative tangent-plane culling using `bulbRadius`, and
the beam's estimate when the light has one.

A local light's **aim** is saved as an offset (`Light.aimOffset`) from the middle of what the
light stands around, in the terms its place is in: world units from the shape's placed middle
for a Fixed light, the same turned with the camera's yaw for one that Turns, and the camera's
frame and distances from the camera's target for one that Travels. Zero, where a light
starts, is that middle. The uniforms turn it into the beam's axis in the world, the unit
vector from the bulb to the aim (`Light.beamAxis`: the opposite of the light's direction), and the shader applies the headlight's
beam about it. Changing the angles or the distance therefore moves the bulb round or along
the line to the aim and never the aim; moving the aim with the bulb left in place is one
function, `Light.stand(at:aimedAt:…)`, which writes both from two points in the world in the
terms the light is held in. Aiming, Place, the highlight and a Placement switch
(`Light.held`) all go through it.

A **headlight** is a point at the camera, or, with Distance above 0, that share of the camera's
orbit distance ahead of it along the view. Its Brightness is what a surface facing it receives one
orbit distance away from it. With Fall-off 1, nearer surfaces get more and farther ones less, with the
square of the distance (up to the bulb's surface, or a hundredth of the orbit distance for a
point: the local light's limit); zooming in keeps what you look at
equally lit. Fall-off raises that factor to its own power: 0.5 fades with the distance itself, 0
not at all, so Brightness is then what every facing surface gets. At the camera its shadows fall
straight away from the viewer, so it shows none of its own. Carried ahead they show, and the bulb
gets a width: a ball that looks Size degrees wide from the camera (so it grows with
Distance and is a point at the camera). Each sample takes a point on the disc the ball shows to the lit surface as the light's place
(for the shadow ray, the distance and the beam), as a local bulb does, which softens the
shadows' edges as the sun's disc does.
A headlight is the same lamp as a local light that travels with the camera
(`Light.asTravellingLocal`): on the camera's line of sight, its aim one camera distance
straight ahead of the bulb (Distance 1, from behind the camera), with Radius Distance × tan(Size / 2) and Full at 1. The renderer gets the same numbers from either, which is what
**Leave It Here** and a blend between the two kinds use.
Point/headlight shadow rays (`shadowUnoccluded()`) pass `tMax = distance` into `march()` so rays
stop at the light rather than continuing to the far side of the bounding ball.

On primary hits and 1st-bounce indirect hits (`bounce < 2`), every active light is evaluated in
uniform order for coherent SIMD shadow marching and zero light-selection noise. From `bounce ≥ 2`
onward on multi-light scenes, lights strictly behind the surface tangent plane or outside a point
light's beam (a headlight's, or a local light's with Radius 0) are culled locally, and one eligible light is sampled using a defensive 80 %
power-weighted + 20 % uniform PDF (`evaluateLight()`, `directionalLightWeight()`,
`extraLightWeight()`), keeping multi-light transport unbiased (`SamplingTests`).

A click with one of the **In picture** tools measures a spot (`SurfaceSpot`: a point and the
way the surface faces there) with the surface probe behind double-click focus: a 5 × 5 patch of
rays about a fiftieth of the picture's height across (at least 10 pixels), rendered twice in one GPU job, once for the distance along each ray
and once as the Normals debug view, whose color is turned back into the normal. The point is
the middle ray's (or the nearest one that hit, on a lacy edge); the normal is the mean over the
rays that landed beside it. Place and the highlight use it turned to face the camera by at
least about 3° (a measured one can point a little away on a crease). The mirrored way is the law of reflection about that normal, `2 (v · n) n − v` for
the way `v` to the camera. Placing, aiming and the highlight are then the model's arithmetic
(`Light+Spot`), in the terms the light is held in, so they work for a bulb that turns or
travels with the camera too. The window shows the Shaded picture bent by
[Lens distortion](lens-and-post.md) and the probe's ray goes through the unbent one, so the
click is first taken to where the window reads the picture there
(`ViewportRenderer.distorted`, as the eyedroppers do).

Where an extra light is for one sample, how far the shadow ray goes and how much of the light's
brightness arrives (the fall-off, times the beam for a headlight or a local light that has one) is worked out in one function,
`extraLightReach()`. The surface (`evaluateLight()`), the exit of a subsurface walk
(`sssExitDirectLight()`) and the fog's light shafts (`volumetricFogLight()`) all call it, so the
three always agree; each adds only what is its own (the surface's answer, the fog between the
scatter point and the light). The sun is not an extra light and keeps a line of its own in each.

The **beam** is one more factor: 1 inside the inner cone, 0 outside the outer one, eased between
(t²(3 − 2t), on the cosine of the angle, at the light, from the beam's axis: the way the camera looks for a headlight, the way to its aim for a local light). The outer cone is half the Beam
width; the inner one is narrower by the Soft edge's share. Past 180° the soft edge shrinks, to
nothing at 360, where the beam is switched off altogether. This is the spotlight of most 3D
programs (Blender's "spot size" and "blend"). A surface outside the beam sends no shadow ray.
An all-round light is sent with both cosines below −1, and the shader skips the beam for it.

The extra lights are a plain loop over up to three lights in the shader, not a
[function constant](../how-it-works.md#function-constants). A light at brightness 0 is skipped, and
a light switched off is sent to the GPU at brightness 0 (`Light.effectiveBrightness`), so the
switch needs nothing in the shader; the sun's halo is a multiple of the sun's light and goes
out with it. Extra
lights don't show in the sky (no halo), like studio lights; the sun does (the halo,
[Sky and fog](sky-and-fog.md)).

The ball and the names use the light's direction in the camera's terms (right, up, towards the
viewer), including the camera's tilt, so the ball matches the picture. Left, right, upper and lower
count past about 22°.

**Cost** (step 23a all-bounces baseline on M4 Max, 1600 × 1000, milliseconds per sample; since
step 61b extra lights trace one shadow ray per active light only on bounces 0–1 and one sampled
eligible light from bounce 2 onward—see [Rendering](rendering.md), Decisions for current multi-light
timings):

| Scene | none | 1 directional | 2 | 3 | headlight |
|---|---|---|---|---|---|
| Default | 8.94 | 11.40 | 14.18 | 16.63 | 11.60 |
| Megastructure | 5.84 | 7.32 | 8.74 | 9.98 | 7.66 |

### Color by temperature

A light's color editor has a **Temperature** strip under the color wheel (step 84), for the
sun, an extra light and the headlight. It is a second way to set the color, not a setting:
a scene file, a preset and the Timeline hold the color and nothing else, and two keys blend
as colors, so a blend from 2500 K to 9000 K passes through the colors in between, which are
close to the temperatures in between but not exactly them.

- **The color** of a temperature is a black body's: the point of the Planckian locus at that
  temperature (Krystek's 1985 approximation, good from 1000 to 15000 K; coefficients as on
  Wikipedia's "Planckian locus"), turned into linear sRGB and scaled so its largest channel
  is 1 (`ColourTemperature`). Setting a temperature keeps the color's largest channel, so a
  dimmed color stays as dim.
- **White is about 6500 K**, the screen's own white (D65): there is no white balance to
  move it, so 5500 K "daylight" is slightly warm (`1, 0.85, 0.75`). At 2000 K the color is
  about `1, 0.26, 0.01`; at 10000 K about `0.61, 0.70, 1`. No temperature gives exactly
  `1, 1, 1`: the curve passes a little to the pink side of the screen's white, so 6500 K is
  `1, 0.94, 0.99` and plain white reads as about 6535 K.
- **The strip is even in 1 / temperature** (mireds, a million divided by the kelvins), the
  scale on which equal steps look like equal changes of color: its middle is 3333 K, not
  6000 K (`SliderTravel`'s `reciprocal` scale). A drag moves in steps of 50 K, with Option
  too (slower, not finer); a typed number isn't snapped to them: it is kept to the whole
  kelvin, within 2000 to 10000.
- **Read back from the color:** the strip shows the temperature whose color is nearest, in
  whole kelvins (a scan in even steps of mireds, then a golden-section search). A color
  within `0.06` a channel of that temperature's color (both with their largest channel 1)
  counts as it, which takes in plain white (`0.055` off) and the built-in suns; any other
  shows `≈` before the number (a green, a magenta, a blend half way between a warm and a
  cool lamp, a color warmer than 2000 K, which sits at the strip's end).
- The [control channel](control-channel.md) sets and reads it as a number while the editor
  is open: `press Lights/Sun Color`, then `set Sun Color/Temperature = 3200`; for an extra
  light or the headlight, `press Lights/Light Color` and `set Light Color/Temperature = …`.

## Files

- Model: `Foldscape/Model/ColourTemperature.swift` (a temperature's color and the nearest temperature to a color), `Foldscape/Model/Lighting.swift` (the sun, the list of lights, `sun` as a `Light`),
  `Light.swift` (kinds, the fill light, the headlight, clamping), `Light+View.swift` (the ball
  maths, swinging, names), `Light+Spot.swift` and `SurfaceSpot.swift` (placing off a spot, the highlight), `LightChoice.swift`, `LightingMood.swift` (camera-relative studio and
  outdoor lighting moods), `LightSource.swift` (a stack row and what Solo shows for it),
  `Stops.swift`; blending in `Blend.swift`.
- Renderer: `Renderer+SurfaceProbe.swift` (`probeSpot`, the spot under a click), `LightingUniforms+Lighting.swift` (world directions, a local light's world position, radius, reference distance and beam axis, a headlight's place and bulb radius, and the beam's two cones for the GPU).
- Shaders: in `Foldscape/Shaders/PathTracer.h`, `radiance()` (the direct and stochastic light
  loops), `evaluateLight()` and `shadowUnoccluded()` (unified shadow march), `extraLightReach()`
  (where an extra light is and how much arrives, for the surface, subsurface and fog),
  `directionalLightWeight()` and `extraLightWeight()` (unbiased local culling and importance
  weights), `lightNearness()` (a local light's or headlight's fall-off with distance, written once), `towardsLight()` (a Sobol point on a light's disc).
- Interface: `Foldscape/UI/Inspector+Lights.swift`, `Inspector+LightStack.swift` (the stack's
  rows, Solo, the stops line), `Inspector+Mood.swift`, `LightBall.swift`,
  `AppState+Lights.swift` (adding, removing, the headlight's switch, Solo, halve and double), `AppState+LightMove.swift`
  (the drags, Front/Rim flipping, Follows camera, a local light's Placement, Place at Camera, Leave It Here, Aim Here and Aim at Center), `AppState+LightClick.swift` and `LightClickTool.swift` (the In picture tools), `MoveTarget.swift`.
- Sheets: `FoldscapeTests/HeadlightSheets.swift` (the headlight's settings in five views from
  inside hollows), `NewBulbSheets.swift` (the light **+** adds, on four scenes of very
  different sizes).
- Tests: `ColourTemperatureTests` (the curve against published points, the colors from orange through white to blue, a temperature read back from its own color at any brightness, and a color off the curve marked as only near), `ExtraLightTests` (extra lights, local light saving/clamping/blending, placement around
  `placement.position`, `Place at Camera`, zoom-independent inverse-square fall-off and occlusion,
  the headlight's beam, fall-off, switch and carried distance, on the GPU too; the close-up
  limit of a local bulb and a point bulb, and a carried headlight lighting as a local bulb in
  its place does; a local light's beam: an older file's light kept all round, the cones and
  axis sent to the GPU, a local spotlight lighting as a headlight's beam does and its pool
  following the aim, Aim Here and Aim at Center; each light's On
  switch saved, sent as no light and blended, the sky's and the glow's too),
  `TravellingLightTests` (a local light that travels with the camera: switching Placement leaves
  it where it is, it keeps its place, size and fall-off in the frame through orbit, tilt, pan
  and zoom, saving, an older file's light, blending, a travelling end handed over to a fixed or
  turning one in place in a blend, the Timeline and the Mixer, Leave It Here, its beam kept on the same spot through a Placement switch and a blend, and on the GPU; a headlight sent to the renderer as the local light it is written as, left behind with Leave It Here, also while a clip plays, and handed over to a local light in a blend without dimming), `LightSpotTests` (a local light counted from its aim: one never aimed standing where it did, Distance sliding the bulb along the line to its aim, the ball, a drag and the angle tiles taking it round the aim at the same distance, aiming and the aim buttons leaving the bulb where it is, an aimed bulb kept in place however it is held; the In picture tools: Place, the stand-off it starts from and keeps, the highlight for a directional and a local light however it is held, a normal turned to face the camera, each click as one undo step, a click on the sky or with the wrong light, an answer about an older picture dropped, and the control channel's click), `SurfaceProbeTests` (the spot's point and normal on a box's faces and the ground, on the GPU), `SamplingTests`
  (multi-light indirect transport linearity for directional, headlight, and point/finite-radius local
  bulbs), `SunControlTests` (Follows camera, sun drags), `LightBallTests` (the
  ball, its sides, live shading), `LightingMoodTests` (the six moods), `LightHandlingTests`
  (Move → Light, names, Solo of a light, the sky and the glow, halve and double, stops), `HeadlightSheets` (opt-in sheet), `RangeSheets` (a local light's Radius and Full at bars, and a travelling light's two); `GalleryTests` and `ReferenceImageTests` cover the sun and sky in warm, neutral and
  orange colors.

## Known limits

- Temperature sets a light's color only: the sky's, the backdrop's and a glow's swatches
  have no strip, and there is no white balance, so white stays at about 6500 K.
- A temperature is not stored: a color edited by the wheel afterwards, or blended between
  two Timeline keys, shows the nearest temperature, with `≈` when it has left the curve.
- A black (Brightness 0) has no color to read: the strip then shows the temperature of the
  hue and saturation the editor still holds, which is white's (about 6535 K) when the
  editor was opened on a black.
- Typing the number the strip already shows sends nothing, as in every number box, so a
  color marked `≈` can't be made that temperature by retyping it: click the strip, or type
  another number first.
- A wide sun or directional light (Size past about 45°) leaves more grain in its shadows at
  the same sample count: its samples are spread over a bigger part of the sky.
- An extra light's Azimuth and Elevation tiles have no default: no modified dot, and
  Option-click does nothing. A new light is placed against the sun as it then is, not at fixed
  angles. The sun's two go back to the default scene's.
- Primary hits and 1st-bounce indirect hits (`bounce < 2`) still trace one shadow ray per active
  light (for noise-free direct lighting and 1st-bounce GI); deeper bounces (`bounce ≥ 2`) trace one
  stochastically chosen eligible light per bounce.
- Local lights are studio bulbs invisible to camera rays (no glowing sphere appears in the frame),
  and placing a local light inside solid geometry blocks its shadow rays (pull it out or drop it
  inside an open cavity with **Place at Camera**).
- Between a travelling end and a fixed or turning one, the bulb's path is the camera's: with a
  moving camera it is not a straight line through the world, and its size and fall-off follow
  the zoom until the blend ends.
- Between a Headlight key and a Local key the light is a local one, so the inspector shows a
  local light's tiles there, and the Light Stack's Headlight row shows no headlight. The Curve
  Editor's lines for its Distance, Radius, Full at, angles and aim step at the Headlight key:
  the key holds the headlight's own numbers, and the blend starts from the local light the
  headlight is read as.
- A headlight left behind by a camera more than 1000 units from its target gets a **Full at**
  of 1000, the tile's limit, where the headlight's was the camera's distance: with a Fall-off
  above 0 the light left is dimmer than the headlight was.
- A local light's aim shows only as the pool of light: nothing in the picture or on the light
  ball marks it, and there are no tiles for its place (the Curve Editor plots it); **Distance**
  says how far from the bulb it is.
- **Aim Here** aims at the point the camera orbits, which is not always on a surface: the
  beam passes through that point and lights whatever is on its way. (**Aim** in the picture
  takes a point on a surface.)
- Swinging a bulb that stands off a surface takes it round the spot on a ball of its
  Distance: past about a quarter turn from the way the surface faces it is behind the surface
  or inside the shape, and its pool goes dark. Nothing stops it there.
- A scene saved with a local light whose aim had been moved, before its place was counted
  from the aim (steps 81-1 to 82, all 2027-01-01), opens with that bulb somewhere else: moved
  by as much as the aim was off the center, still pointing at its spot. A light never aimed
  is where it was.
- A bulb standing on its aim (Distance 0) can't be scrubbed away from it: a share of nothing
  is nothing. Type a Distance.
- Between two keys or Mixer ends whose aims differ, the bulb's path is its angles and
  distance about the moving aim, not a straight line between its two places.
- **Place** stands the bulb along the way the surface faces and doesn't look for other walls:
  in a narrow hollow it can land inside the far wall, where its light is shut off. Bring it in
  with Distance.
- The way a surface faces is the mean over a patch about a fiftieth of the picture's height
  across. On a fine, lacy surface that is the way the patch faces as a whole, not one facet's,
  so a highlight may sit beside the clicked pixel. It is the normal the Normals view shows,
  so Micro-bump and a ground's ripples tilt it.
- **Highlight** places the light by a mirror's rule whatever the surface is: on a matte
  surface there is no highlight to see, only the light turned towards the spot, and another
  part of the shape in the way still shadows it.
- The In picture tools act on the light as the window's camera sees the scene, paused: a
  click while a clip plays stops it first. While mixing they change end A's light.
- Nothing under the pointer shows what a click will hit before it is made.
- A bulb standing exactly on its own aim (Distance 0) has no way to
  point, and shines all round whatever its Beam width.
- The beam is measured from each sample's point on the bulb, so a wide bulb (a large Radius)
  blurs the beam's edge beyond what Soft edge says.
- For a bulb that travels with the camera, **Aim Here** and **Aim at Center** do the same: its
  center is the point the camera orbits.
- A blend between a travelling end and a fixed or turning one is not held to the tiles' ranges
  on the way, so a key added in the middle of one in a very deep zoom can hold a number past
  its tile's range, which is pulled back to the range when the file is next opened.
- Switching Placement keeps the light in place only inside the tiles' typed ranges (Distance
  to 100000, Radius to 10000, Full at to 1000, in world units or camera distances as the new
  Placement counts): past them the number stops at its end and the light moves. That takes a
  bulb set up in a very deep zoom and then made to travel, or the reverse.
- A travelling light follows the camera the picture is drawn with: with Custom Camera on, that
  is the camera you look through, for a final image too; a video uses the Timeline's camera.
- While mixing, the ball and drags show and move end A's lights.
- Lights straight on overlap the headlight's diamond in the middle of the ball; a press there picks
  the shown light first.
- The angle boxes update when a drag ends, not during it.
- A light exactly side-on has no side: rounding decides whether the next ball drag starts in
  front or behind. Typed angles can put it there, and so can a picture drag to straight up or
  down in view space at any camera pitch; a ball drag can't.
- Keep Mix halfway between a Directional light and a Local light or a Headlight keeps a light
  at (near) brightness 0. (A Headlight and a Local light blend as one lamp.)
- The headlight stays on the camera's view: it can be carried ahead, not to the side, and not
  aimed away from the view.
- A headlight's Distance is a share of the orbit distance, which inside a hollow may be much more than the
  hollow's depth: a small Distance can already put the light in the far wall, and the picture
  goes dark. The bar is curved to give the small values room.
- A wide bulb adds grain, and where it reaches into a wall that part of it is shut off.
- A beam is round, whatever the picture's shape.
- A light that is switched off still holds one of the three places.
- A headlight removed with **−** is remembered only while the app runs and the scene stays;
  switched off instead, it is saved with the scene.
- A click on the stack's **Sky** or **Emissive** row opens its section but doesn't scroll to
  it; with the section already open nothing changes on screen.
- Stops are measured against brightness 1, not between lights: the sun, a local bulb, a
  headlight and the sky each measure brightness their own way, so equal numbers are not equal
  light.
- With the sky switched off its dot in the stack keeps its colors; only the row's name is
  dimmed. The Sky Light and Global sections' rows are not dimmed while their row is off.
- With "only animated" on, the Light Stack shows only when the Lights section does (the sun or
  an extra light changes in the clip). It then keeps a light's row only while one of that
  light's values changes (the row is also the way to its settings below), and the Sky and
  Emissive rows only while their own switch or brightness does; the headlight's empty place
  and **+** and **−** go (recommended, owner OK'd, 2026-12-31). In a row that stays, the On
  box shows only when the switch itself is animated.
- A new bulb's Distance is the camera's distance when **+** is pressed: it doesn't follow the
  camera afterwards (set its **Placement** to Travels for that), and with the camera inside the shape the bulb may start inside a wall
  (pull it out, or use **Place at Camera**).
- A scene may hold several headlights (a file from before step 29, or a Keep Mix between ends
  whose headlights sit in different places in the list). They all stay, each with a numbered row in
  the stack ("Headlight 2") and its own switch; the row that adds a headlight is offered only when there is none.
- VoiceOver reads every light's name from the ball but can't move them; the number boxes can.

Not verified:

- No test presses the inspector's Reset, which also forgets the remembered headlight and ends
  a Solo on an extra light.
- No test draws the Solo notice on the picture or presses its End.
- No test checks that a wider bulb softens a shadow: that was judged on `HeadlightSheets`
  (Size 0 to 45° at Distance 0.3).
- No stored picture uses the default (Cool) colors.

## Decisions

- **Kelvin is a way to set a light's color, never a saved setting** (step 84; recommended,
  owner OK'd, 2027-01-01). A stored temperature would be a second source of a light's color
  beside the swatch: every file, preset, blend and Timeline track would have to say which
  one counts. So the strip writes the color and reads the nearest temperature back.
  It lives in the color editor, not on the light's row of tiles, which already holds up to
  four (the other option offered; the owner chose the editor). It writes the color in
  linear light, keeping the largest channel: through hue and saturation a dark color
  drifted off its temperature (the screen curve's toe), and the strip read back a
  different number than it was given.

- **An extra light is placed and measured in one function, `extraLightReach()`; the estimate
  that picks a light is not a caller.** The surface, a subsurface exit and the fog each had a
  copy of the bulb sampling, the beam edge and the fall-off, so a new kind of light or a change
  to the fall-off had to be made three times and nothing compared them. `extraLightWeight()`
  keeps its own arithmetic on purpose: it judges a whole bulb to choose a light, and must not
  be zero because one sample falls outside the beam. The function returns a share of the
  light's brightness, not a color, so each caller multiplies in its old order and the
  arithmetic is the one it was; the one exception is the fog, whose fall-off now squares the
  distance as the other two do (x² + y² + z², where it took the length and squared it), a
  last-digit difference. No new `march()` call, so no new copy of the distance
  function. (step 77)
- **A light stops getting brighter at its bulb's surface; a point bulb a hundredth of its
  reference distance away** (`lightNearness()`, step 78-2; recommended, owner OK'd,
  2027-01-01). Until then the limit was a tenth of the reference distance whatever the bulb's
  size (100×), so a small bulb parked in a hollow lost its inverse square just where the walls
  were, and a wide one kept growing brighter inside itself. The surface is where a round lamp
  is brightest. The hundredth (10,000×) is there because nothing else caps a sample's light: a
  wall touching a point bulb would speckle the picture. It is the lower bound for every bulb,
  so scrubbing Radius up from 0 never makes the picture jump. The headlight takes the same
  limit, its reference being the orbit distance (owner, 2027-01-01).
- **Fog keeps the old limit, a tenth of the reference distance** (`lightNearness()`'s
  `inFog`, step 78-2). A wall is rarely that near a light, but fog is on every camera ray that
  starts at a headlight or passes a bulb, and the haze a point light adds grows as one over
  the limit: at a hundredth it measured about ten times brighter (220 against 18 times an
  even light's haze in `FogRenderTests`' scene), half of it from rare samples carrying
  10,000×, which speckle. So fog pictures are as they were.
- **A carried headlight's bulb is sampled as a local bulb is: the disc it shows to the lit
  point, never wider than 0.9 of the way to its middle** (`extraLightReach()`, step 78-2). The
  whole ball's surface was sampled until then, its far side and the part behind the lit
  surface too, so a surface nearer than the bulb's radius got well under half its light (the
  outside review of 2026-12-30, T2 #2). Both kinds now share the lines, and
  `ExtraLightTests` holds a headlight against a local bulb in its place.
- **The Move picker chooses what a drag moves; there is no click-to-select.** A directional light
  has no position in the picture to click on. Which light is shown in the inspector is a viewing
  choice: not saved, not undone (steps 21a, 23b).
- **Only the turn follows the camera, not the tilt.** With Follows camera on, azimuth is measured
  from the camera's turn and elevation stays the world's; otherwise tilting the view could drop a
  light below the horizon. Switching it converts the azimuth so the light stays put
  (`withFollowingCamera`). (step 21a)
- **A picture drag moves the light in camera view space and decides front or behind once, at the
  press.** Rotating in view-space spherical angles matches `LightBall` even at steep camera pitch;
  behind the scene left and right swap (the far side of a ball), and deciding the side once keeps
  the light from stalling at the rim. Speed 0.3° per point, the same as orbiting (steps 21a, 56).
- **A dragged light lives in `AppState.movingLighting`, which SwiftUI doesn't observe.** Writing the
  scene on every mouse event makes SwiftUI lay out the whole window each time
  ([Rendering](rendering.md), Decisions). It is written once on release, as one undo step. A camera
  move written mid-drag (a mouse wheel's rest) must leave the dragged light alone:
  `SunControlTests.cameraCommitDuringASunDragLeavesTheSun`. (steps 21a, 21b)
- **The ball's dots follow the camera only when a camera move is written into the scene** (end of a
  drag or gesture, a mouse wheel's rest), never per frame, for the same reason. Measured with a
  temporary redraw log: one long orbit drag = one ball redraw, at mouse-up. (step 21b)
- **Live-lit `LightBall` uses pure-Swift spherical shading (`LightBall.Shading`) instead of Metal
  or layered radial gradients** (step 52c). A 96 × 96 CPU sphere rasterizer computes true view-space
  normals with diffuse Lambert, soft specular, grazing back-rim glow for `z < 0` lights, sky
  hemisphere ambient, and Reinhard tone mapping—keeping `LightBall` free of Renderer/Metal imports,
  updating during drags via local `@State dragged` with zero `@Observable` writes, and making front
  vs rim shading directly unit-testable.
- **Explicit Front / Rim toggle under the ball** (step 52c). Double-click-to-flip stays, while
  the **Front | Rim** control makes switching sides discoverable in one click (and handles exact
  side-on lights by nudging half a degree onto the chosen side).
- **Camera-relative Lighting Moods (`LightingMood`) alongside Warm / Neutral / Cool** (step 52c).
  Setting `followsCamera = true` on that step's four moods (`Pure Black`, `Charcoal`, `Rim Lit`, `Golden Hour`) keeps key
  and rim lighting predictable from any camera orbit angle while leaving Fog, Bounces, and the
  tint-only Warm / Neutral / Cool buttons intact.
- **The two macro moods are lights and sky only, on a travelling bulb, with the sun as the
  second light** (step 90; the reach: recommended, owner OK'd, 2027-01-01; the values: owner,
  2027-01-01, candidates E and C on `MoodSheets`, judged on ten scenes from the Lumen gallery).
  The plan's line had them made "from the lights, sky, ground and fog": left out, because a
  chip that rewrites the World tab is hard to take back by hand, and black comes from a sky at
  brightness 0. The bulb travels because only that kind keeps its place behind the shape at
  any tilt and its size at any zoom. The sun stays on as the rim or the key instead of a third
  light, which keeps "a mood switches the sun on". Macro Softbox's Fall-off is `0.5`: at `1`
  the far half of a wall-to-wall close-up went dark. Backlit Coral's backlight stands `130°`
  round from the camera, not straight behind: nearer `180°` it put no rim on a shape without
  Subsurface. A mood can't switch Subsurface on (it is the Surface tab's), hence the notice;
  when the mood also switches a backdrop off, one notice says both, since most saved scenes
  have a backdrop and its notice alone hid the hint.
- **A mood's chip compares what a local light reads** (step 90): its Placement, Distance,
  Radius, Full at, Fall-off, beam and aim, for a Local light only. A directional light keeps
  whatever those fields hold, so they are not compared for it. A mood with a new kind of
  light, or a new number a light reads, adds it to `Lighting.matches(_:)`, or its chip
  stays lit after that number changes.
- **A mood is the lights and the sky; the backdrop is not part of what it matches** (step
  71-2). A mood's chip stays lit with a separate backdrop on, kept through the mood or switched
  on afterwards (until then it went out): the backdrop is World's, and a chip that went out
  would say the lights had changed. Whether a mood keeps the backdrop:
  [Sky and fog](sky-and-fog.md), Decisions.
- **Azimuth and Elevation are two tiles under the light's other numbers** (step 71-1; a
  collapsed Angles group of two number boxes from step 52c until then). The ball stays the way
  to aim by eye; the tiles take no more room than the closed group did and need no opening.
  (steps 21b, 52c, 71-1)
- **Straight up or down keeps the old azimuth** (`Light.setInView`): azimuth means nothing there.
  Past the ball's rim a drag is held half a degree short of side-on, on the side it started
  (step 21b; `LightBall.Drag`). The side is decided once, at the press: read again from the
  last position's depth, it was lost at the rim, where the depth is −0 and `< 0` calls that the
  front, so a light dragged from behind past the rim came back in front. Held exactly side-on, a
  light let go there had no side for the next drag; half a degree keeps it and doesn't show in
  the picture (the name already says neither within about 3°).
- **The sun is handled as a `Light`** (`Lighting.sun`), so the sun and the extra lights share one
  blend rule, one Follows camera conversion and the ball maths. The sun's fields in the file are
  unchanged. (steps 23a, 23b)
- **Ends that differ in Follows camera blend as world directions** and the switch flips at halfway
  with the light kept where it is. On a curved camera path the timeline also corrects each such
  light for the curve's turn (`Timeline.reaimed`); without it the light jumped
  (`SunControlTests.mixedSwitchesDontJumpOnASmoothPath`). (steps 21a, 23a)
- **At most three extra lights, a fixed loop, no function constant** (`Lighting.maxExtraLights`,
  `MaxExtraLights` in `SharedTypes.h`; `SharedTypesTests` keeps them equal). A scene without extra
  lights costs the same as before the feature: 8.94 against 8.90 ms per sample on the default scene,
  5.84 against 5.77 on Megastructure (M4 Max, 1600 × 1000, 32 samples, best of 5, 2026-12-01). A
  light at brightness 0 is skipped before it draws random numbers, so it changes neither the time
  nor the picture. (step 23a)
- **Stochastic single-light selection runs from `bounce ≥ 2` onward, not on bounces 0–1.**
  Originally skipped in step 23a; benchmarked in step 61b ([Rendering](rendering.md), Decisions).
  Selecting one light on bounce 0 or bounce 1 added direct / 1st-bounce GI variance and SIMD
  divergence, lowering net efficiency (`1.04×` / `1.34×` on `Fractal Dodecahedron`, `0.86×` /
  `1.78×` on a 4-light satin scene). Keeping bounces 0–1 coherent and switching uniformly at
  `bounce ≥ 2` (with back-face/beam culling and an 80/20 defensive power PDF) improves both GPU
  time and efficiency (`2.19×` on 4-Light Satin, `1.41×` on `Obsidian Geode`). (steps 23a, 61b)
- **Headlight brightness is defined at the camera's orbit distance,** so zooming in keeps the
  subject equally lit. The fall-off is measured from the surface point, not from the shadow ray's start a few tolerances off the surface:
  that made it 7 % too bright, caught by
  `ExtraLightTests.headlightLightsWhatTheCameraSeesWithInverseSquareFalloff`. (step 23a)
- **A new light is a third as bright as the sun,** and has brightness 1 when the sun is
  off (switched off or at brightness 0), because a third of nothing would add an invisible
  light. (step 23a)
- **Every light has one On switch; there is no separate Mute** (step 71b-1). Off keeps every
  setting, and the renderer gets the light at brightness 0, which the shader already skipped
  before drawing random numbers: the picture is the one without that light, and no kernel
  changes. The sun's is `sunIsOn`, an extra light's `isOn`; a file without the key opens with
  the light on, so a sun saved at brightness 0 stays as it was.
- **A light off at one end of a blend fades by its brightness where the lit end has it**
  (`Light.blend`, through `Blend.fading`, the rule of the fog and the ground). Blending the
  switch itself would pop at halfway. Off at both ends the stored settings blend, so Swap and
  Keep Mix lose nothing. (step 71b-1)
- **The headlight's switch mutes it in place** (step 71b-1; from step 29 until then, off
  removed it). In the scene it is saved with its settings, and a mood leaves it alone
  (`Lighting.applying`): it is the camera's own lamp, not part of the lights a mood arranges
  around the shape, and a mood's chip stays lit with one present. The cost: off, it still
  holds one of the three places, so **−** stays the way to free it.
- **+ adds a local bulb at the camera's distance with Fall-off 0** (`Light.bulb`, step 71b-1;
  a directional fill light until then). Chosen on `NewBulbSheets`: a bulb at a fixed 3.5
  units with a real lamp's fall-off lit Brain Coral (camera 2.2 units out) well and
  Megastructure (48 units) not at all, at any brightness the bar allows, because a local
  light's brightness is measured 2 units from it (a new bulb's **Full at**). As far out as the camera it is outside
  whatever the camera is outside of, and with Fall-off 0 its strength doesn't hang on the
  shape's size, so it takes the fill light's brightness. Fall-off above 0 makes it a lamp.
- **Kind reads Local · Directional,** the new light's kind first; a `Parallel` checkbox was
  the other candidate, a second word for Directional. (step 71b-1)
- **A new headlight is a fill light: all round, fall-off 0, brightness 0.25.** It is mostly used
  from inside a hollow of a sunlit shape, to lift the dark a little. On `HeadlightSheets` (five
  such views) the lamp of step 23a (inverse square, brightness 0.5) burnt the near walls white
  before the back of the hollow was lit, in one view the whole picture, and no brightness fixed
  it: the walls are at every distance, and the light's strength hangs on the camera's orbit
  distance, which means little inside a hollow. With fall-off 0 the same five views were evenly
  lifted, and brightness 0.1 to 0.5 read as "a little light". A photographer gets the same by
  putting a big lamp far behind the camera. A headlight in an older file keeps fall-off 1 and
  its brightness. (step 29)
- **Fall-off is a setting, between 0 and 1,** not a switch: 0.25 to 0.5 keeps some depth (near
  things a little brighter) without the glare. (step 29)
- **The beam starts all round.** A beam narrower than the lens looks like a torch: good as an
  effect, wrong for a fill light, which must reach everything in view. A soft-edged 100° beam
  was the other candidate; it only darkened the corners. (step 29)
- **The bulb has a width only when carried ahead.** A headlight at the camera has its shadows
  behind what casts them, so there is nothing to soften; tried on the sheets as a ball of light
  around the camera, it added grain and, inside a hollow, sank into the walls and went dark
  (step 29). Size is therefore the width the bulb shows from the camera: at Distance 0 it is a
  point whatever Size says, which also keeps older files' headlights (Size about 4.6°) drawing
  as before. A new headlight's 30° gave soft shadows without much grain at Distance 0.3
  (`HeadlightSheets`, step 29b).
- **Distance carries the light along the view, as a share of the orbit distance.** A share
  keeps working while zooming, where a length in the world would not. On the view only: a
  light held to one side would need two more settings and a place on the light ball. Its bar
  is curved, 0 to 1 (`RangeSheets`: even steps from 0.03 to 0.7). (step 29b)
- **Brightness is measured one orbit distance from the light,** wherever the light is, so
  carrying it ahead changes where it shines from, not how strong it is. (step 29b)
- **The stack's Headlight row stands for one headlight,** not "add another": the dimmed row
  that adds one is there only while the scene has none (the picker's torch from step 71b-1
  until step 71b-2a). A headlight removed with **−** is remembered in
  `ViewportState.lastHeadlight` (not saved, not undone) until another scene is loaded or the
  Lights section is Reset. The headlight stays one of the three extra lights: a fourth light
  in the shader would cost every scene and shift every later random number (`Random.h`), and
  the file would need a second place for it. (steps 29, 71b-1)
- **Past 180° the soft edge shrinks to nothing at 360.** Otherwise a wide beam with a soft edge
  still dimmed what the camera sees (at Soft edge 1 a 359° beam faded all the way from the middle), the
  bar's right end was not the all-round light, and a blend through 360 jumped by about 6 %.
  Exactly 360 switches the beam off, so an older file's headlight draws as before.
  (`ExtraLightTests.aBeamJustUnderAllRoundStillLightsEverythingInView`, step 29)
- **The beam's angle and the fall-off's distance are measured to the surface point,** not to the
  shadow ray's start a few pixel widths off it: that moved the beam's edge by up to half a
  degree on a face seen square on
  (`ExtraLightTests.theBeamLightsItsConeAndFadesAtTheEdge`). (step 29)
- **The Light Stack has no label column** (step 71b-2a): its rows need the panel's whole
  width at 280 points. The picker it replaced had none either: beside a label it wanted more
  than the panel's width and every row shifted sideways (step 29).
- **Extra lights have no halo in the sky,** like studio lights: only the sun shows there. (step 23a)
- **The sun's brightness doesn't change with its Size** (as in the Shadertoy reference): Size only
  softens shadows. The same holds for extra directional lights. (step 5)
- **The sun and a directional light may be 90° wide; a headlight's bulb stops at 45°**
  (`Lighting.sunSizeRange`, `Light.headlightSizeRange`; step 71-3). The sheets and the bar's
  curve: [inspector.md](inspector.md), "Decisions". A wide light is drawn nowhere in the sky
  and in no reflection yet: only its shadows and shading show it.
- **Solo darkens the sky too, and changes only the window's picture** (`AppState.pictureScene`):
  the scene, undo, final renders, presets and Keep Mix never see it. (step 23b)
- **Solo is a switch that stays on, one row at a time** (step 71b-2a; a button held down from
  step 23b until then). With a Solo on every row the use is to scrub a light while seeing it
  alone, which a held button can't do. What a held button made impossible, forgetting it is
  on, is covered by the notice on the picture, which stays as long as the Solo does. A Solo
  on an extra light is kept by the light's place in the list, so it ends whenever the number
  of extra lights changes (one added or removed, an undo) or a mood replaces them: otherwise
  it came back by itself on whichever light next took that place. Another scene, a preset or a pin
  ends any Solo (`AppState.cancelTransientWork()`).
- **Solo shows a light that is switched off** (`Lighting.soloed`; step 71b-2a, a black picture
  in step 71b-1): asked for alone, black says nothing. The switch itself is not changed. The
  Sky and Emissive rows the same (step 71b-2b).
- **Sky and Emissive have an On switch like a light's** (`skyIsOn`, `emissiveIsOn`; step
  71b-2b). Off is sent to the renderer as brightness 0 (`effectiveSkyBrightness`,
  `effectiveEmissiveMultiplier`), which the shader already handled, so no kernel changes and
  off is exactly the picture at 0 with the number kept. Sky off therefore blacks out a
  backdrop that is the sky, and the fog that takes its color; keeping the backdrop lit was
  the other candidate, and would have made "off" mean something brightness 0 doesn't. A
  separate backdrop is World's and stays. In a blend, on at one end only fades by the
  brightness with the lit end's colors, the lights' rule (`Lighting.blend`). A mood sets the
  sky, so it switches it on and its chip needs it on; it leaves Emissive alone. Both are on
  the Sky track beside the numbers they switch, and a file without the keys opens with both
  on. Match Sky copies the sky's stored brightness, also while the sky is off. On the
  timeline the switch is in the stack, under the Lights heading, which belongs to another
  track: so Sky Light's Brightness and Global's Emissive multiplier carry the switch's mark
  as well, and "only animated" shows them for a clip that only switches the row. The Curve
  Editor plots a key with the row off at 0, where the blend fades it
  (`CurveParameter.isPresent`), not at its stored number.
- **The stack lists Sky and Emissive but their settings stay in Sky Light and Global** (step
  71b-2a): their values are on the Sky track and a section's heading belongs to one track
  ([inspector.md](inspector.md), "Rules for a new control"), so the rows only open those
  sections. The stack replaced the `Sun · 1 · 2 · torch` picker and the On and Solo row
  under the ball.
- **Stops are measured against brightness 1** (`Stops`; step 71b-2a). A ratio to the sun was
  the other candidate, the photographer's "fill two stops under key"; it would mislead here,
  because the kinds of light define brightness differently (a local bulb 2 units from it, a
  headlight one orbit distance away, the sky as what it gives all round).
- **A headlight can't be dragged; trying to drag one in Move: Light (or with Option-drag) leaves the
  camera still and shows a brief HUD notice** instead of silently orbiting the camera, so an
  unintended light drag never disturbs a framed view (updated in step 56 from step 23b).
- **"In front" / "behind" in a name follow the ball's solid or hollow dot,** except within about 3°
  of side-on, where the name says neither. The shown light's white ring has a dark gap so it stays
  apart from a white dot. (step 23b)
- **The beam costs nothing measurable.** With an all-round real-lamp headlight: 11.30 ms per
  sample before step 29 and 11.34–11.39 after on the default scene, 8.27 and 8.23–8.30 on
  Megastructure (M4 Max, 1600 × 1000, 64 samples, best of 5, old and new builds run in turn).
- **A fixed or turning local light's reference distance is in world units, not
  `camera.distance`** (step 65b; a fixed `2.0` until step 78-1 saved it with the light). A
  headlight scales with orbit distance so zooming keeps the subject evenly lit, whereas a
  free-standing bulb inside a cavity or beside a specimen must keep constant physical output while
  the camera moves.
- **A local light's Distance and angles are counted from its aim, not from the middle it
  stands around** (step 82-2; recommended, owner OK'd, 2027-01-01, from the second opinions
  asked on step 82; around `placement.position` from step 65b until then). It is the model of
  studio lighting programs: the ball, a picture drag, Front | Rim and the angle tiles swing
  the bulb round the spot it lights at a constant distance, and Distance is the stand-off, so
  the separate Distance to Aim tile of step 82 went. The aim starts at the middle, so a light
  that was never aimed reads exactly as before, and `LightBall`, **Front | Rim** and
  **Move: Light** still need no angle model of their own. Moving the fractal carries a fixed
  light's aim and bulb with it. The renderer gets the same world position and axis as before:
  no shader or kernel changed.
- **Aiming leaves the bulb and rewrites its numbers** (`Light.aim(at:)`, through
  `Light.stand`; step 82-2). The other reading, the numbers kept and the bulb carried along
  with the aim, would make Aim Here throw a carefully placed lamp across the scene. Aim at
  Center the same, and it ends with the aim exactly zero, which is what dims the button.
- **Scenes with a moved aim saved before step 82-2 are not converted** (recommended, owner
  OK'd, 2027-01-01). Their bulbs open somewhere else (Known limits). Telling an old file
  from a new one would take a marker key in every file from now on, for scenes made during
  one day; older files needn't keep their look (`state.md`).
- **A local light's Distance has no bar and scrubs by a share of its value** (step 82-2;
  recommended, owner OK'd, 2027-01-01), as the camera's Distance and Fog's do. After Place in
  a deep zoom it is a number like 0.00002, and a bar with ends (0 to 15 until then) pinned
  such a value to its lower end at the first point of a scrub, the fault step 82's review
  found on the Distance to Aim tile.
- **Place at Camera makes the light Fixed** (step 65b): dropping a bulb at the camera turns
  `followsCamera` (and travelling) off so backing out leaves it parked inside the hollow.
- **Travelling with the camera is a third placement, not a new meaning for Follows camera**
  (step 78-1; recommended, owner OK'd, 2027-01-01). Follows camera adds the camera's turn only,
  around the shape's middle, and every older file and mood counts on that: changed, their lights
  would move. So a local light has a switch of its own, `travelsWithCamera`, and the inspector
  shows the three ways as one **Placement** picker. While it is on, `followsCamera` is not read.
  Only a local light travels: the switch left on another kind is ignored, and a travelling
  light made Directional turns with the camera from where it is (`Light.changed(to:…)`).
- **A travelling light's numbers are multiples of the camera's distance, and its angles are
  the camera's** (step 78-1), as `Lens` is relative: a fractal has no natural size, so a lamp
  set up at one zoom must be the same lamp at another. The angles use the light ball's frame
  (right, up, towards the viewer), so the ball, the picture drags and Front | Rim need no
  second set of maths. The model keeps the relative numbers and the uniforms turn them into
  world units, so the shader and its kernels are unchanged.
- **Switching Placement converts the numbers so the light stays put** (`Light.held`, step
  78-1), as switching Follows camera always did: position, bulb radius and reference distance
  are worked out in the world and written back in the new terms.
- **The reference distance is saved and shown as Full at** (step 78-1; recommended, owner
  OK'd, 2027-01-01). A travelling light needs it in camera distances, and making such a light
  Fixed has to write a world number somewhere: hidden, that number could be neither seen nor
  changed. A file without it opens at 2 units, as before.
- **The bars' ranges: Radius 0 to 1 and Full at 0 to 4 for a Travels bulb, Full at 0 to 15
  for a Fixed or Turns one** (step 78-1; recommended, owner OK'd on the range sheets,
  2027-01-01). A Travels bulb's upper half of Full at burns the default scene out and is
  headroom for a lower Exposure; a fixed bulb's brightness goes with the scene's size, so its
  bar is wide (the Megastructure fixture is still dim at 6.7).
- **A travelling end and a fixed or turning end blend in the camera's terms, not the world's**
  (step 79; recommended, owner OK'd, 2027-01-01; they stepped at halfway in step 78-1). The end
  that doesn't travel is written as a travelling light for its own end's camera (`Light.held`),
  the two blend as travelling lights, and how the light is held flips at halfway in place.
  Blended as world positions, a lamp carried to a spot and left there would cut a straight line
  while the camera turned, and its size would stop following the zoom; this way it rides with
  the camera and stops exactly where it was left. `Light.blend` therefore takes each end's
  whole view and now's (`Light.Frames`: the camera and the shape's placed middle) where it
  took the camera's turn: the Timeline gives the Camera and Placement tracks' at each Lights
  key's time, the Mixer its one view for both ends.
- **Leave It Here is Placement's Fixed under a name of its own** (step 79; recommended, owner
  OK'd, 2027-01-01). Switching Placement already kept the position, radius and Full at, so the
  button adds no second way of pinning, only one that can be found by what it is for, and its
  own undo name.
- **A headlight left behind becomes a local light, and the two kinds blend as one lamp** (step
  81-2; recommended, owner OK'd, 2027-01-01). A headlight is exactly a local light that
  travels with the camera on its line of sight (`Light.asTravellingLocal`; the renderer's
  numbers are the same, which `TravellingLightTests` holds), so Leave It Here is that light
  made Fixed, with no new kind and no new setting. Every Headlight ↔ Local pair in one place
  blends through it, not only one the button made: a marker saying where a light came from
  would be a hidden setting in the file. The blended light is a local one from just past the
  Headlight end, because off the camera's line of sight it is no headlight. A Directional
  light has no place, and still dims out and swaps with either.
- **A local light's beam is the headlight's, about the way to an aim point** (step 81-1;
  recommended, owner OK'd, 2027-01-01). The same two settings (`beamWidth`, `beamEdge`), the
  same cones and the same lines in the shader, which now asks whether a light has a beam
  instead of whether it is a headlight: Local is both the point light and the spotlight of
  other 3D programs, with no new kind. No kernel grew and no stored picture changed; time per
  sample stayed inside the noise of two runs.
- **The aim is an offset from the middle of what the light stands around, zero at the start**
  (`Light.aimOffset`, step 81-1; recommended, owner OK'd, 2027-01-01), not a point that has
  to be captured first. So narrowing the beam works at once, aimed at the shape (or, for a
  travelling bulb, at what the camera looks at), and the aim is held the way the bulb is: it
  turns or travels with it, and `Light.held`, Follows camera and the blend convert it as they
  convert the place. A point, not a direction: moving the bulb keeps the beam on its spot.
  Since step 82-2 it is also what the bulb's place is counted from.
- **A light from a file without an aim is all round, unless it is a headlight** (`Light`'s
  decoder, step 81-1). Before this step a beam showed only on a headlight, but a local or
  directional light could carry beam numbers that showed nowhere; read as meant, they would
  turn an old scene's bulb into a spotlight. A file written since always has the aim, and a
  light written by the control channel's `patch` or a key edit counts as new without naming
  one (`ScenePatch`).
- **The In picture tools are switches in the light's rows, and a click is a press and release
  in one place** (step 82; recommended, owner OK'd, 2027-01-01). They take the picture's
  clicks exactly as the eyedroppers do, through the same code in `ViewportView`, so drags
  keep working and the Move picker stays what chooses a drag's target (no click-to-select).
  On the Move pill they would have been nearer the click, but the pill was full and the
  control channel already presses inspector switches.
- **How far off the surface a placed bulb stands is the owner's to set, not a rule** (owner,
  2027-01-01): a fixed share of the camera's distance was refused. **It is the bulb's
  Distance, so nothing new is saved** (step 82: a Distance to Aim tile worked out from the
  bulb's place and its saved aim; recommended, owner OK'd, 2027-01-01, after second opinions
  from two other models; step 82-2 made Distance itself that number). The
  first plan, a tile tied to the clicked spot only until the bulb was next moved, would have
  been lost on reopening the file. Place aims the bulb at the spot, so the stand-off survives
  a save, and it works for any local light, placed by a click or not.
  Only a bulb with no aim of its own starts from the framing (`Light.standOff`).
- **The spot's normal is read from the Normals debug view, through the probe's own camera**
  (`Renderer.probeSpot`, step 82), not a new output of the probe: the debug view is chosen by
  a uniform, so no kernel changed and no stored picture could. It is the mean over the patch
  because one pixel's normal on a crinkled surface can point far off the way the surface
  faces, and a lamp is placed by it.
- **The aim's two buttons are no longer dimmed for an all-round bulb** (step 82): the aim is
  also what the bulb's Distance and angles are counted from.
- **Place at Camera aims the beam where the camera looks** (step 81-1; recommended, owner
  OK'd, 2027-01-01): left aimed at the shape's middle, a bulb dropped inside a hollow would
  rarely have its beam on what is in view.
- **Local bulbs sample the facing disc via `concentricDisc()` rather than the full sphere** (step
  65b). Sampling a perpendicular disc of radius `min(bulbRadius, 0.9 * centerDist)` preserves 2D
  Owen-Sobol stratification and guarantees every sample lies at or beyond the bulb center's
  distance (preventing samples from landing behind the center or collapsing fall-off near walls).
- **Local rectangular softboxes and a procedural studio dome were deferred** (owner, 2026-12-22;
  step 65b). On matte/mineral surfaces a wide local sphere bulb already provides close wrap, while
  NEE-only large area panels add highlight noise on mirrors without BSDF-to-light MIS; a procedural
  studio dome in `Sky` belongs with refractive glass (Step 67) if mirror-sharp studio reflections
  are wanted later.
