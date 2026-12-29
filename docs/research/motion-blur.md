# Motion blur and long exposure: the method, the traps, and what it could make

Research and design, 2026-12-29, for Batch M ([plan](../plan.md), Steps 143–148). Motion blur
was dropped on 2026-11-30 as a realism feature for video. It is reopened as a photographic
tool: a shutter that stays open while the scene moves. Nothing here is built. Once a step
builds a part of it, that feature page becomes the reference and its Decisions section says why.

**How to read the claims.** *Checked* means the code was read on 2026-12-29 and the file is
named. *Measured* means a number taken from a rendered film. *Untested* means reasoning only:
nobody has rendered it.

## What it is

Today every sample of a picture sees the scene at the same moment
([Rendering](../features/rendering.md)), so each video frame is perfectly crisp. With a
shutter, each sample sees the scene at its own moment inside a window of time. Whatever held
still stays sharp; whatever moved is spread along its path.

One setting covers two uses, and only the window's length differs:

- **Motion blur in video:** a window shorter than a frame (1/120 s). Fast moves stop strobing.
- **Long exposure in a still:** a window of seconds. A stretch of the Timeline becomes one
  picture.

## Why now

The films being made with Foldscape hold the camera still while the shape moves. One of them, a
6-second clockwork loop at 60 fps and 1080 × 1080, was measured frame by frame (the mean
difference between each frame and the one before, and consecutive frames at the three fastest
moments). *Measured:*

- The shape turns in bursts of about 5 frames, then rests for about 10: four ticks a second.
- At the fastest moment the tips of its spikes move roughly 70 pixels between two consecutive
  frames (read by eye from the two frames).
- Every frame is crisp, so the eye gets two sharp, different pictures 1/60 s apart.

At 1/120 s those tips would streak about 35 pixels. With 32 samples that is about a pixel
between one sample's moment and the next, close enough to read as a streak and not as a row of
copies. Thin features moving faster than that would separate into copies ("pearling") and need
more samples. *Untested.*

Blur does not turn a jump into a glide. Where a move starts or stops inside one frame, the cure
is easing in the Timeline.

## The method

1. **Each sample at its own moment.** The scene for a sample comes from
   `Timeline.scene(at:over:)`, on the CPU, and reaches the renderer as an ordinary scene
   snapshot. The renderer still knows nothing of the Timeline. *Checked:*
   `Renderer.encodeSample` already takes a scene per call, builds every uniform from it and
   looks up the kernel from it, so no shader changes.
2. **Moments chosen from the sample index,** the same for every pixel and tile of that sample,
   so a render repeats exactly (the rule in `state.md` that random numbers come from pixel and
   sample index only). A low-discrepancy sequence spreads the first few samples across the
   whole window, so a render stopped early still covers all of it.
3. **Sum in linear light, post once.** The samples add up as they do now. Each sample's lens
   (focus and aperture) is its own moment's, so a focus pull blurs too. Post, and the one
   focus value the present pass uses for Depth aberration, come from the scene at the nominal
   moment (the frame's time, or the Timeline cursor), never from the last sample's. Bright
   highlights then streak at full strength before tone mapping.
4. **Brightness does not depend on the window's length.** The sum is divided by the number of
   samples as now. A real camera gathers more light in a longer exposure; here the shutter is
   chosen for the look alone.
5. **Shutter shapes by spacing the moments, not by weighting the samples.** A soft-edged
   window, or one that dwells on its last moment, is made by placing more samples where the
   shutter should count for more (mapping evenly spread numbers through the inverse of the
   shape's cumulative curve). Every sample keeps equal weight, so neither the kernel nor the
   adaptive sampling's noise estimate changes.

Rejected: blurring the finished frame along motion vectors, as games do. It follows camera
movement only, and here the folds move: surfaces appear, vanish and change shape inside the
window.

## The unit: seconds

Film cameras give the shutter as an angle (180° is half of each frame), which keeps the look
the same at any frame rate. Foldscape stores the shutter in **seconds** of Timeline time, with
0 as off:

- *Checked:* the Timeline has no frame rate. It exists only in `VideoRenderSettings`, chosen at
  export. A still has none at all, so an angle would mean nothing in Final Render.
- One number then covers 1/250 s, a 2 s exposure, and a window longer than a frame (trails
  that overlap from frame to frame).
- A file saved without the setting opens with it off, as any new setting does.

The control shows it as a photographer's fraction (1/120). The video dialog shows the
equivalent angle at the chosen frame rate: angle = 360 × seconds × frame rate.

## Traps in the code

Places that assume the scene holds still during one picture. What the code does today is
*checked* in each case; what a shutter would do to it is reasoning, *untested*.

- **The beam prepass** (`FinalRender`, `Renderer.canUseBeamPrepass`): one coarse pass, made
  from one scene before the first sample, tells every later sample where there is only sky.
  A part that moves into those blocks later in the window would be cut off. It is already
  skipped when the lens has an aperture; a moving scene needs the same.
- **Adaptive sampling** (on by default in both Final Render and Render Video;
  `FinalRenderSettings.adaptiveMinSamples` is 16): a block of pixels that looks settled after
  the first check stops taking samples. Something that crosses the block later in the window
  would be missing. Spreading the moments (the method's point 2) covers a short window; a long
  exposure with a small moving light can still miss, so it needs adaptive sampling off or a
  later first check.
- **Kernels:** `FinalRender.run` compiles the kernel for one scene before it starts. A window
  that crosses a key where a structural option switches on needs every kernel in the window
  ready first, or the render stalls on a compile.
- **Looping is not saved.** `AppState.loops` is a viewing choice used only for playback. A
  window near the start or end of a loop should wrap around the seam; on a clip that doesn't
  loop it must stop at the end instead. Until the file says which, the same file would render
  two ways.
- **The window's still picture** (`ViewportRenderer`): any change of scene but its post
  settings restarts it, and the still denoiser's guide images and the gradient driver image
  are written on the first sample only. Showing a blurred picture in the window means keying
  the restart on the nominal scene, leaving the denoiser out, and taking the driver image
  from the nominal moment.
- **A still is not drawn from the Timeline alone.** Final Render draws `AppState.shownScene`:
  the scene at the cursor with the Mixer's blend and, in free-camera preview, another camera.
  Samples built from `Timeline.scene(at:over:)` alone would lose both, and the long exposure
  would differ from the window. The trial's proposal needs a rule for it.
- **Depth is averaged.** The picture's fourth channel sums each sample's depth, and Depth
  aberration reads the mean. At a moving edge that mean mixes near and far.
- **One snapshot per picture is an architecture rule** (`AGENTS.md`, "Architecture": a changed
  snapshot resets accumulation), and `FinalRender` takes one scene. A shutter render feeds
  one picture a snapshot per sample, so the rule needs rewording for it.
- **A key holds its whole track.** A shutter stored in `Lens` is keyed with focus and aperture;
  a shutter key must not disturb a focus pull.
- **Settings checklist:** a setting the GPU never sees goes in `SettingReachesGPUTests`'
  `staysOnTheCPU`, with the rest of "Rules a step in any area can break" in `state.md`.
- **Records:** the video folder's record must hold the shutter, so a resumed video matches
  (`VideoFolder.Record`). A picture's stored scene is one moment with no Timeline, so
  reopening a long-exposure still gives back its nominal scene, and rendering that again gives
  no blur. The export's time estimate must measure
  a blurred frame.

## What it could make

All *untested*: each is a consequence of the method, and none has been rendered.

**Controls**

- **Timing:** the window centered on the moment, trailing it (a wake behind the action), or
  leading it.
- **Shape:** even; soft (both ends fade); rear curtain (a sharp final pose with its trail
  behind, as a flash fired at the end of a long exposure gives); strobe (a few short pulses,
  which stamp crisp phases of a movement into one picture, as in Marey's and Edgerton's
  photographs).
- **Blur per track:** blur the shape while the camera move stays sharp, or blur only the
  lights. No real camera can do this; it follows from the Timeline holding each track apart.

**Pictures**

- **A print of a whole loop:** the exposure covers the loop, so parts that rest come out sharp
  and parts that move become veils.
- **Light painting:** a light swept during the exposure lights the shape as no single light
  can, and shows in polished surfaces as a ribbon.
- **Still water:** the ground's ripples drift during the exposure and smooth to a mist under a
  sharp shape.
- **Cutaways:** a Cutout plane swept through the shape shows the outside as a ghost over the
  inside. The same with the 4D slice angle.
- **A focus sweep:** focus moved through the exposure wraps a glow around what is in front of
  and behind the subject.

**The doubt.** Dense fractal detail in the midtones may average to grey fog. The guess is that
long exposures hold up when highlights are much brighter than their surroundings (metal or a
coat against a dark backdrop), or when the shutter dwells on one pose. The trial's sheets
decide.

Not wanted: tinting early and late samples different colors (keying a real light's color does
this properly), and a curve editor for the shutter's shape.

## Open questions

- Where the setting is stored (`Lens`, or beside the Timeline) and whether it has keys.
- How the exposure is seen before rendering: in the paused window, or as a small separate
  preview.
- Which shape is the default, chosen on render sheets.
- Whether long exposures need Final Render sample choices above 2048, today's highest.

## Sources

- Cook, Porter and Carpenter, *Distributed Ray Tracing* (SIGGRAPH 1984): samples spread over
  the shutter's time, the method used here.
- Shutter angle: the rotary disc shutter of film cameras. From knowledge.
- The code read for this page, and an artist's brief written from using Foldscape through the
  [control channel](../features/control-channel.md).
