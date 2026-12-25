# Testing

What Foldscape's tests check, how, and what they don't. The recipes (running one test, approving
pictures, timing) are in [howto.md](howto.md); each feature page in [features/](features/) lists its
own test suites under "Files" and what isn't verified under "Known limits".

## Running them

```bash
scripts/test.sh                                          # everything
scripts/test.sh SceneFileTests                           # one suite
scripts/test.sh SceneFileTests/roundTripKeepsEveryValue  # one test
```

The script builds the app, runs the tests and prints one line (`Passed: 1035 tests, 1010 passed,
0 failed, 25 skipped (40 s incl. build)`) plus each failure's message; the full log is `build/test.log`. It exits 1 on
any failure. It exists because running `xcodebuild test` by hand goes wrong in quiet ways: the run
waits silently while this checkout's app is open (the script refuses to start then), a Swift
Testing name without `()` runs nothing (it adds them), and an old result is easy to mistake for a
new one (it deletes the last one first).

A full run after a shader edit has every kernel to compile again. It compiles the ones the last
runs asked for side by side while the tests start ([Rendering](features/rendering.md), "Warming
the tests' kernels"); a run of named suites doesn't.

There is one test target, `FoldscapeTests`, written with Swift Testing and hosted in the app (the
tests run inside a copy of Foldscape, so they use the real renderer on the Mac's GPU). 1035 tests;
the 25 opt-in ones (below) are skipped unless asked for. Every active suite or test is tagged
`.model` (pure CPU) or `.gpu` (Metal/MetalFX/movie pipelines) in `TestTags.swift` so pure-CPU tests
can be filtered on their own in Xcode. A test that takes arguments runs once per
argument: Xcode's test navigator lists each argument as its own case, while the script's total
counts each test once. (`scripts/check-docs.py` fails
when the total here is not the number of `@Test` in `FoldscapeTests/`.)

## Kinds of test

| Kind | What it does | Example |
|---|---|---|
| Model | Plain Swift values: saving and loading, defaults for missing fields, clamping bad values, blend rules | `SceneFileTests.roundTripKeepsEveryValue` saves a scene with every value changed and reads it back |
| Undo and app state | An `AppState` built for tests drives edits as the inspector would; checks undo steps and unsaved-changes tracking | `UndoTests.wholeSliderDragIsOneUndoStep` |
| CPU–GPU layout | Every struct shared with the shaders has the size and field offsets Metal gives it (written out by hand in the test; the fields most likely to shift, not every one) | `LightingUniformsLayoutTests.lightingUniformsMatchesMetalLayout` |
| GPU maths kernels | Small test-only shaders (`FoldscapeTests/*Check.metal`) run one shader function on many points and return the numbers, through one helper (`TestGPU`; `PipelineKeyTests` encodes its many-kernel job itself) | `BoundingBallTests.shapeStaysInsideTheBoundingBall` (for 60 random fractals, points on shells at and beyond the ball's radius must be outside the shape) |
| Model to GPU | Each setting changed alone must change what the renderer sends the GPU, or which kernel it picks | `SettingReachesGPUTests.everySettingChangesWhatTheGPUIsSent` (settings read from the saved form, like `EverySettingTests`) |
| Rendered and measured | Renders a small picture offscreen and measures something in it: brightness, where an edge is, whether two pictures match | `FurnaceTests.whiteBoxDisappears`; `FogRenderTests.fogHidesTheHorizonLine` |
| Reference pictures | Renders a fixed scene and compares it with an approved PNG within a tolerance | `ReferenceImageTests`, `GalleryTests` (below) |
| Files written | Final renders and videos write real files to the temporary folder, which are read back | `FinalRenderTests.everyFormatWritesItsFile`, `MovieTests` |
| Source check | Reads the app's source files and looks for a pattern that a test can't catch by clicking | `InspectorCheckboxTests`: every checkbox in the `Foldscape/UI/Inspector*.swift` files goes through `toggleRow`, and every button there calls `FileMenu.afterEditing` first unless it only changes the view (one in another file escapes it); every place in `Foldscape/UI` outside `AppState`, or in `FoldscapeApp.swift` or `AppDelegate.swift`, that moves the timeline's cursor, plays, or edits a key from the ruler calls it on that line or the line before, and every listed call that changes the scene from a button or menu there (load a preset or snapshot, fill or keep the mixer, mutate, a key, a light, a camera slot, an undo jump) or opens a Render dialog sits inside one still open at the call and opened at most six lines above (a new scene-changing `AppState` method escapes it until its name is added to the list); also, every change of which light, grade channel or camera the number boxes show waits for typing, and no view sets a value it read from the scene before pausing; `InspectorControlTests`: no `Inspector*.swift` file, nor `SectionKeys.swift` or `GradientPopovers.swift`, makes a SwiftUI button, picker, menu, toggle or stepper of its own, so each registers for the control channel; `ControlAlertAndNoticeTests.everyNSAlertRunsThroughControlAlert`: no file outside `ControlAlert.swift` calls `.runModal()` on an `NSAlert`, so every alert is readable and answerable over the control channel; `InspectorHelpTests`: no `Inspector+…` file builds a bare `LabeledContent` (a control placed in a section with no row around it escapes it) |

Renders in tests are offscreen, with random numbers taken from the pixel and sample number only, so
the same scene gives the same picture every run. The reference, gallery and furnace renders are raw
(no denoiser); only `DenoiserTests`, `GuideImageTests` and some opt-in pictures run the denoiser.

## What each area's tests cover

Suites are named as in the code; a file can hold several (`FogTests.swift` holds `FogModelTests`,
`FogRenderTests` and `FogUndoTests`).

| Area | Suites | What they check |
|---|---|---|
| [Shape](features/shape.md) | `SymmetryTests`, `FoldPassesRenderTests`, `FoldPlaneAngleTests`, `SmoothFoldingTests`, `CutoutTests`, `Slice4DTests`, `MengerAndScheduleTests`, `SpaceWarpModelTests`, `SpaceWarpGPUTests`, `IterationDetailTests`, `BoundingBallTests`, `SafeDistanceTests`, `ColourSourcesTests`, `ExtendedStackTests`, `FractalUniformsLayoutTests` | Fractal's Reset puts the center on the Vertex form of the symmetry the mirrors have and leaves it under mirrors edited by hand; symmetry planes sort every point; named polyhedra; fold passes; plane angles and offsets; smooth folding (legacy default, clamping, blending, Fractal Reset, pipeline gating, bit-identity at 0, tiny-smoothness Normals closeness, GPU `smoothFold()` C² fillet verification, visible GPU rounding, and finite pixels across the full range); geode cutouts (Slice and Sphere decoding defaults, clamping, Flip / Face Camera / Scoop Front with Placement rotation, Mutation band/step bounds across all strengths, pop-free Swap-symmetric Mixer/Timeline blending, pipeline gating, Off bit-identity, exact cut geometry/normals, and emissive-only interior light exposure); 4D slices (decoding defaults, clamping, 0°/360° identity uniforms, Reset isolation, Mutation band/step bounds across all strengths, straight-angle and 3D↔4D Swap-symmetric blending, pipeline gating, Off bit-identity, bit-identical 0°→360° Unfold GPU loop closure, 30° Unfold solidity across the default scene and all 20 built-in presets, 3D vs 4D-at-all-zeros Normals match and 3D-end continuity on the default scene, and 4D + Smoothness + Cutout combined ablation, solidity, emission, and finite pixels); Menger fold, interleaved mid-fold transforms, and Hybrid Schedule (canonical Menger sponge tunnel carving, zero-offset continuity, split-plane mid-fold rotation reshaping, hybrid schedule identity match and detail override, legacy decoding/clamping, continuous Swap-symmetric schedule and detail-sphere blending, CPU `estimatedBoundingRadius` parity with GPU `boundingRadius()`, and 3D/4D shaded Creases rendering); space warps & infinite spatial mirroring (defaults, missing-field decoding/clamping, inactive-axes guard, Swap-symmetric blending, `InspectorStatus`, GPU visual reshaping, singularity-free empty hole-ball probing near `inversionCenter`, bounded sphere-inversion and 40-trial randomized CPU/GPU `boundingRadius()` + `isUnbounded()` parity, bounded `Frame Shape` / `Get Out` on infinite landscapes, and 4D + Menger + Cutout composition); each iteration adds detail close up; the shape (and every morph, the box and sphere folds, per-plane offsets, smooth folding, cutouts never shrinking and actively carving shell distances, 4D slices, Menger/mid-fold/hybrid schedules, and bounded space warps) stays inside its bounding ball; plane offsets, smooth folding, cutouts, 4D slices, Menger/mid-fold/hybrid schedules (across full model ranges, 3D and 4D), and space warps (sphere inversion, Twist & Bend, seamless Mirror repeat) never overshoot, and with the sphere fold the distance estimate overshoots not at all on the everyday shapes and by less than half on random ones; a warped point has the colors and shape of the point it is carried to; a Slice blended in starts beyond a tiled shape; on a plain shape, the kernel picked for each setting changed alone gives the same distances as the one with every megastructure option |
| [Placement](features/placement.md) | `PlacementTests`, `PlacementPictureTests` | angles survive the matrix; loading, clamping and blending; dragging follows the pointer and is one undo step; the shader's world-to-fractal maths |
| [Surface](features/surface.md) | `GradientTests`, `GradientAgreementTests`, `GradientSizeTests`, `HSBColourTests`, `GlossTests`, `GlossRenderTests`, `MaterialPresetTests`, `FinishTests`, `EmissionTests`, `GeodeAndMaterialDriverTests`, `SurfaceRealismTests`, `RefractionAndSSSTests` | Oklab ramps; gradient sets; the inspector's gradient strip matches the shader's gradient for every set, color count and gradient source (Orbit, Cavity, Creases); emissive gradient stops glow in darkness and cast real multi-bounce illumination onto a matte ground, with clamping, resampling, Color vs Finish vs Cut Face reset separation, and distinct/Swap-symmetric structural sources; True Geode Cutout (`CutFace` solid/agate/emissive cross-section overrides) and decoupled `MaterialDriver` channels (Roughness, Metal, Coat, Emission + Glow color, `Min`/`Max` inversion, white-furnace energy conservation, On↔Off blending, different sources switching at 50 %, a driven glow keeping its color, and preset rules); micro-surface bump (all four patterns perturbing normals in Normals view without creating energy), velvet/mineral sheen brightening and white-furnace energy conservation, thin-edge translucency backlighting thin slabs far more than thick boxes, refractive glass / crystal transmission, Beer–Lambert depth absorption, and IOR Fresnel reflection, and backlit multi-bounce volumetric SSS transmission (plus white-furnace glass and SSS energy conservation in `FurnaceTests`); material presets (in range, a finish keeps the colors and switches finish drivers off, a metal sets a 2-stop metallic gradient, one undo step, blended by the mixer, quick-chip `matches(_:)` detection); what counts as shiny for Glitter smoothing (`FinishTests`); the gradient doesn't change with render size; the color wheel's maths; a surface with a shine keeps a white surface's light exactly, by bounces and by lights alike; the sun's highlight falls where a mirror would show it; a short render of a shiny ground has few speckles; Glitter smoothing calms a polished shape with fine detail and leaves a flat face alone; no jump just below Roughness 1; a rough grey metal is as dark as reference values say; a clear coat splits a white surface's light and adds none, darkens a grey as worked out, and puts a sharp highlight over a rough metal's wide one |
| [Lights](features/lights.md) | `SunControlTests`, `LightBallTests`, `LightingMoodTests`, `ExtraLightTests`, `LightHandlingTests`, `LightingTests`, `LightColoursTests`, `LightingUniformsLayoutTests` | the light and material uniforms' layout and limits; Follows camera; the light ball places and reads lights, shades active front/rim lights and sky tint live (`LightBall.Shading`), switches Front ↔ Rim via `setLightSide` (including side-on nudging), and `LightAnglesDisclosure` expansion rules (auto-opens when either angle is animated, collapses when filtered with static angles); camera-relative `LightingMood` presets (in range, preserve Fog and Bounces, `matches(_:)`, one undo step); extra lights saved, blended, rendered (two colored lights, free-standing local bulbs around `placement.position`, `Place at Camera`, zoom-independent inverse-square fall-off and occlusion, a headlight's fall-off and beam against their formulas, and one carried ahead of the camera); the headlight's switch; Solo; screen-space view-relative light dragging (including at steep camera pitch); undo; the light shown while only animated settings show, and a light added between keys counted as animated |
| [Sky and fog](features/sky-and-fog.md) | `FogModelTests`, `FogRenderTests`, `FogClearanceTests`, `FogUndoTests`, `DecoupledBackdropTests` | fog density, blending, clamping; the fog's thickness along a ray matches the integral at any height and `sampleFogDistance()` inverts optical depth accurately; fog hides the horizon; the furnace with fog; halo settings; volumetric light shafts (backlit sunbeams, shadow bands behind solid geometry, Henyey–Greenstein forward-scatter anisotropy, and local/headlight scattering in mist); decoupled backdrop vs. sky illumination (one-sided Swap-symmetric blending, Mood/Solo behavior, GPU camera-ray vs. bounce-ray separation, fog blending into the decoupled backdrop, and linear Emissive Multiplier scaling and muting at 0) |
| [Ground](features/ground.md) | `GroundTests`, `GroundModelTests`, `GroundUndoTests`, `GroundRenderTests` | the ground's color, shadows and light from below; disc edge; invisible from below; lowest point; the furnace with a white ground, matte and shiny; dissolving; a mirror ground shows the sky and the shape where a mirror would, lit as the shape is; a rough one blurs them; the sun's highlight on it; ripples: flat at 0, moving the reflection without adding light, blurring it when too small to see, shading a matte ground, wind direction and water drift across all three patterns, in the Normals view, in the furnace |
| [Camera](features/camera.md) | `OrbitCameraTests`, `CameraMoveTests`, `CameraFramingTests`, `CameraProbeTests`, `SurfaceProbeTests`, `CameraUniformsLayoutTests` | the orbit maths; zooming towards a point, surface-aware front-edge dolly scaling, and gentle zoom-out recentering; trackpad vs. mouse scroll routing and navigation preference persistence; moves written once they end; orbit pivot reticle callback; Camera Memory Slots `[1–4]` save, recall, overwrite, clear, undo, and empty-slot notice; Frame Shape, Get Out (including miss HUD notices), and camera-inside probes (including sliced and scooped cutout cavities); the 5 × 5 lacy-gap surface probe and aspect-matched forward-clearance probe |
| [Lens and post](features/lens-and-post.md) | `LensTests`, `PostTests` | lens rays meet on the focus plane and polygonal bokeh blades/rotation/clamping; exposure, tone curves (AgX, ACES, Filmic, Uchimura), optical bloom and threshold, spectral and depth-coupled chromatic aberration, barrel/pincushion lens distortion, grade, 5-point monotone cubic tone curve spline, grain, vignette, HDR; post never restarts the samples |
| [Rendering](features/rendering.md) | `FurnaceTests`, `BeamPrepassTests`, `SamplingTests`, `PipelineCacheTests`, `KernelListTests`, `PipelineKeyTests`, `ViewportRendererTests`, `DenoiserTests`, `GuideImageTests`, `PreviewSizeTests`, `OrbitBenchmarkTests`, `SampleSettingsTests`, `SharedTypesTests`, `SettingReachesGPUTests` | energy is kept (furnace); coarse 8 × 8 beam prepass never overshoots primary hits and skips unsafe/small renders (debug views, small sizes, DOF, sphere fold); Owen-scrambled Sobol-Burley `(0, 2)`-net stratification and concentric disc bounds across pixels, dimensions, and `65536`-aligned video offsets, Russian Roulette dark multi-bounce boundedness, and 4-light indirect transport linearity; `MTLBinaryArchive` pipeline cache round-trip, incremental appends, key-change invalidation, corruption recovery, a full archive started afresh, and test isolation; background jobs never compile while encoding; the learned list of kernels a full test run warms reads back slowest first, skips damaged and out-of-range lines, and drops a kernel only the warm-up still compiles; with each function constant's setting changed alone, the picked kernel gives the same distances as with any one more option forced on (not the 4D slice: its kernel runs the 4D loop for any shape, so nothing checks that `Fractal.usesSlice4D` misses no setting; while the slice is off its settings do nothing); in the window a failed frame is drawn again and not reported as drawn, a picture that always fails is given up, and the Motion view goes gray once the camera stops; the denoiser beats raw; guide images and Albedo/Motion debug view agreement with first-hit guides; the adaptive preview size, `Full` and fixed preview resolution presets (`720p`–`180p`) with 3× MetalFX output cap, and adaptive Target fps floor budgets (`30` / `60` / `120 fps`); `OrbitBenchmarkRequest` env overrides, `OrbitBenchmark` warm-up/scale-settle gating, slow frames macOS gives no shown-time for counted and fast ones dropped, split GPU formatting, the app writing the result line and quitting when the launch asked, and a benchmark launch's preference isolation; sample defaults, menu caps, and viewport sample-target persistence; the frame, present, and adaptive-export uniforms' layout; every saved setting changes what the GPU is sent (cycling the extra lights across directional, local, and headlight kinds across three runs so every kind-specific setting reaches the GPU) |
| [Inspector](features/inspector.md) | `SliderTravelTests`, `EditDragTests`, `InspectorTabTests`, `InspectorStatusTests`, `InspectorCheckboxTests`, `InspectorHelpTests`, `MenuObservationTests`, `WorkspaceModeTests` | the slider bar's arithmetic: place and value on linear, logarithmic, curved and stepped bars; where the fill starts; the slow-down by distance and by Option; a number tile's scrub (from the value, the same for any tile width, ten times finer with Option) and its arrow-key nudge (whole steps on a stepped value, along the bar otherwise); modified-dot float tolerance; the remembered tab; collapsed section status summaries (`InspectorStatus`, silent on defaults, concise when active/modified), `InspectorDisclosure` expansion rules, and `Camera` coordinate summary formatting; a scene edit doesn't make the menus rebuild; every checkbox, and every button that changes the scene, sends a half-typed number first (and so does every timeline cursor move: Timeline row); every row has a tooltip (the row functions require one; the test finds rows built without them); workspace mode presets (`Explore`, `Edit`, `Animate`), Clean Canvas save/restore/persistence and panel-open auto-exit, Preview resolution & Target fps preference persistence, Darkroom appearance preference, decoupled Mixer/Timeline persistence, upgrade migration without `workspaceMode`, compact-window side-panel mutual exclusion (`< 1050 pt`, keeping the most recently opened side panel), Viewport Quality pill summary formatting, Studio Drawer width clamping, persistence, `Vary` auto-widening, and preserving narrower remembered widths on `Vary` divider drags, and right Inspector width clamping, persistence, and leading-edge drag arithmetic; one value drag opens and closes exactly one undo step, also when a number is being typed, the gesture is cancelled or the row goes away |
| [Final render](features/final-render.md) | `FinalRenderTests`, `GrainSizeTests`, `FinalRenderSettingsTests`, `RenderFileNameTests`, `ExportEstimateTests` | tiles don't change the picture, adaptive or not; a kept unsaved render is dropped only when confirmed; adaptive sampling skips converged blocks while matching uniform renders, stops cleanly mid-render, and falls back to uniform at or below 16 samples; every format writes; stopping and cancelling; grain size; dated file names; the time estimate's arithmetic and trial (also for videos) |
| [Visual hunting studio](features/studio.md) | `ThumbnailRendererTests`, `MutationTests`, `StudioTests` | background Retina thumbnail rendering (progressive 4 → 16 samples), fidelity against high-resolution references on fine/emissive fixtures, draft-first priority preemption, LRU caching and draft eviction, debounced image retention while live-scene thumbnails refresh, shared-pipeline reuse across iteration counts after thumbnail pre-cache, serialization, yielding and cancellation; deterministic Shape / Surface / Light mutations (Surface moving active drivers) keeping framing, clamping, and out-of-band values intact without snapping inward, plus GPU Retina-detail camera-inside and shaded-brightness probing across all scopes (`safeMutation`, `safeVariations`, `safeShapeVariations`, `safeShapeMutation`, viewport-aspect probe grids, mixed `shownScene` probing and mid-probe mixer-change cancellation, Custom Camera probing/fallback/staleness, scaled hit floor for small/distant shapes, cardinal and diagonal DoF lens-disc overlap, chained Wild mutations staying lit at Retina detail, dark-sky Light brightness floor enforcement, nil-probe rejection, empty `nil` slots on failed variations, `getOut` / `frameShape` fallback camera Undo/Redo on plain scenes and timelines, and system beep on unresolved Mutate); Pin Snapshot reload, Mixer A/B, single-pin and batch `To Timeline` handoffs, active preset matching (ignoring camera), Forms drag-base freezing, docked `Vary` tab open/close state and compact-window Inspector restoration, Mutate/Vary honoring Auto-Key OFF between keys, Shuffle B, and slider-touch auto-pause while playing (each one undo step) |
| [Mixer](features/mixer.md) | `MixerTests`, `MixerWeightTests`, `EverySettingTests` | every blend rule (including nearest-normal plane matching, plane offsets, wedge-safe scaling centers, detail center included, and the sphere radii shared by main and detail); morphs; Swap; weights per track (a track at 0 stays A, a weight scales the amount, Swap with weights keeps the picture and B's own parts); saving and clamping; GPU renders showing that a repeated plane and Fold twice with no shift change nothing and that cross-symmetry morphs stay solid at 50 %; no setting stays stuck at A through a blend |
| [Timeline and video](features/timeline-and-video.md) | `TimelineTests`, `TimelineActionsTests`, `CurveEditorTests`, `TrackTests`, `FullTurnsTests`, `LaneTests`, `RulerZoomTests`, `KeyChangesTests`, `SettingMarksTests`, `InspectorMarkTests`, `SectionKeysTests`, `TimelineUndoTests`, `SceneDocumentTests`, `InspectorCheckboxTests`, `TypingHandoffTests`, `VideoRenderTests`, `VideoRenderPlanTests`, `MovieTests` | keys, easing, coupled log-distance zoom paths (straight and smooth) and the smooth camera path; 1-click Quick Loops (Turntable 360°, 4D Unfold 0°→360°, Color Flow 0→1, A↔B Ping-Pong), Close Loop, Duplicate Key, Stretch Keys to Length, Go to End, Auto-Key OFF preview/commit/discard, and Custom Camera playback override without pausing or mutating Camera keys; Spline Curve Editor cubic Bézier timing solver, legacy easing bit-identity, optional handle JSON omission/round-trip/clamping, `Smooth Tangents` C¹ continuity and peak flattening, `Init Keys [0,1]`, `CurveParameter` catalog/unrolling (including reverse coverage of every numeric `SettingName` and `available(in:live:)` per-stop emissions), `AppState` 2D drag/handle/Camera/undo behavior, and `--control` curve commands; every setting in one track, tracks playing apart; every track in one lane, active-only lane filtering vs Show Empty Lanes, moving, easing, deleting, adding and clearing one lane's keys, keys that change nothing, which lanes open and the rows shown; the ruler's zoom limits and the offset that keeps a time in place; full turns between keys (playback, the smooth path, keys added or deleted inside a spin, saving); what a key's tooltip lists, and a name for every saved value; what the inspector marks, and a tagged row for every saved value; a section heading's track, its ◀ ◆ ▶ and the only-animated switch; where an edit goes and which tracks it keys, with and without the undo manager, and the selected lane's or track's key; a cursor near a key shows and edits that key, each track its own; moving the cursor writes a dragged light or placement where it was moved, and every cursor move, Play and ruler key edit sends a half-typed number first; a key added inside a smooth spin keeps the motion; a fold plane missing from a key plots dimmed and held; an edit while playing, from the inspector, the light commands or a typed camera value, starts from the frame shown; Follows camera under Custom Camera; Focus at follows the Custom Camera; shortening Length past the cursor drops an unkeyed tweak; copied keys in a file get ids of their own; frames, noise per frame, resume, stop and cancel, Replace then Stop leaving only new frames, saves alongside rendering; which answer (resume, render again, replace, render on a nearly full disk) each thing already at a video's destination needs, and which paths suit which format; movie files |
| [Files and presets](features/files-and-presets.md) | `SceneFileTests`, `DamagedFileTests`, `BuiltInPresetTests`, `PresetLibraryTests`, `SceneModelTests`, `EverySettingTests`, `EveryDocumentPartTests`, `UndoTests`, `UnsavedChangesTests`, `AutosaveTests`, `QuitTypingTests` | round trips (including optional `cameraSlots`), missing-field defaults, clamping, newer versions refused, a damaged timeline key, mixer or camera slots left out and reported (the file then opens Untitled), an unknown ground choice taking its default; presets (including case-insensitive duplicate overwrite refusal unless `replace: true`, isolated temp-folder Trash in tests, and `PresetFolderWatcher` debounce, half-written retry, and user-only reload); undo steps and `UndoHistory` synchronization / multi-step jumping (`jumpToUndoHistory`, per-group coalescing); the unsaved dot and New Scene keeping session pins; the crash backup (an unreadable one moved aside, a second running copy kept off the first's, one rewritten when its folder is gone); a key with no room at the end reported; a material driver missing values takes its channel's; an undo during a picture drag stays undone; a closing popover ends only its own drag; Quit ends typing in a window that isn't the key one, and a box that won't let go doesn't hold it up; no setting is lost by a save and load, clamping, undo or Swap, nor a document part by the window, a save and open, or undo; each fractal, material and lighting setting is put back by exactly one Shape, Surface or Light tab section's Reset (whether the fog shows, by none; the fractal's center, by Fractal's Reset only under a named symmetry's mirrors, and by none under mirrors edited by hand, since step 68b) |
| [Control channel](features/control-channel.md) | `ControlChannelSocketTests`, `ControlCommandTests`, `ControlDispatchTests`, `ControlTimelineTests`, `ControlKeyEditTests`, `VideoRequestTests`, `ControlVideoTests`, `ViewportRendererControlTests`, `ScenePatchTests`, `CameraProbeTests`, `InspectorControlTests`, `ControlRegisterTests`, `ControlRegisterCommandTests`, `ControlRegisterViewTests`, `ControlMenuBarTests`, `ControlAlertAndNoticeTests` | POSIX UNIX-socket round-trip, `0600` permissions, stale-socket replacement, active-listener and non-socket file refusal, inode-checked close, clean deallocation after `close()`, concurrent fast command while another client stalls, concurrent-connection cap and recovery, post-reply `quit` callback, 4 KB line cap, unfinished-line and trickling-byte deadlines, `--control` argument parsing, full command grammar parsing/rejection (including picker-matched `samples` and `render` dimension/sample bounds), real `ViewportRenderer` tests (`waitForSamples` met immediately and asynchronously, timed out, and ignoring stale frames when the scene changes mid-wait; `captureViewport` PNG dimensions, embedded `SceneModel` round-trip, and stale-frame rejection), `--control` launch `UserDefaults` and Open Recent isolation, and `AppState` command dispatch with stubbed viewport hooks (workspace modes, appearance, panels, Viewport Quality popover, viewing controls, presets, mixer, timeline, `shuffle-b`, timeline keys/Quick Loops/Auto-Key/Custom Camera/empty-lanes/time, async `mutate shape` and playback-safe `mutate` failure reporting, `wait-samples`/`capture` and `.png`/`.foldscape` extension validation, exact-size `render` path/busy/cancellation/save-failure guards and bit-exact GPU pixel parity + PNG reopen against `FinalRender` (adaptive and uniform, freezing mixed `shownScene` and ignoring Solo), `open` extension/directory guards, active text-edit commit before mutating commands, undo/redo, camera/framing, save/open, `window-id`/`window-size` compact-width detection, clean `quit`, `patch` as one undo step that leaves the camera, and `probe-center`'s replies); `ScenePatch` itself (a patch changes only what it names, is clamped like a loaded value, and is refused when it isn't an object, names the camera or an unknown key, holds a null or an out-of-range number, or has a value of the wrong type); the real `probe-center` ray on the GPU is `CameraProbeTests`'; the inspector's controls and its three popovers (`Palettes…`, `Tune…`, color swatch editors): finding one by name or `Section/Name`, section cleanup on popover dismiss, the list in screen order, what `press`, `set` and `choose` accept and refuse (a disabled control, the wrong kind, an unknown menu item), and on the real inspector, `PaletteBrowserPopover`, `GradientTunePopover`, and `ColourSwatch` hosted in unshown windows, Add Light, the Kind picker, a number set as one undo step, curated palette/Tune/swatch actions, and, with every setting changed and keys on a track, every control on each tab having a full name of its own; menu-bar listing (with enabled/checked states), ellipsis matching, invocation, and refusal of disabled items and submenus on a real `NSMenu` (`ControlMenuBarTests`); and `alert`, `answer`, `notice` (showing/last/clear), `window-id alert`, sheet dialog readback/answering, the `ControlAlert.run(_:)` source guard, and live modal `NSAlert` read/text-fill/answer from a detached task without deadlocking `DispatchQueue.main` (`ControlAlertAndNoticeTests`); and the timeline's read and direct commands on an `AppState`, their grammar included (`ControlTimelineTests`: keys told apart by track, a key's own settings, `eval` against the played scene, a missing key or path refused, `preview commit` as one undo step, the cursor, transport, selection, lanes and length); and the edits to keys at an exact time (`ControlKeyEditTests`: a partial edit changes only what it names; `set`, `add`, `copy` and `delete` are undone back to the document before; a refusal changes neither the document, the cursor nor playback; a Camera key's values are set without an undo step; and the reply's notes); and rendering a video to a path (`VideoRequestTests`: a path with spaces kept apart from its options, and bad options refused; `ControlVideoTests`, with a real renderer making tiny frames: a movie stopped by command, refused until told to resume, resumed and reported from the file, every other format to its own kind of path, another video's frames refused until `replace`, a failed save reported and resumed, a newer `video wait` taking over from an older one and timing out, and what can't start saying why). Not covered: a real video's size and length (run on the built app, as the feature page says), `video stop now`, the time estimate (`estimate=on` needs the window's renderer), undoing `move`, `clear`, `ease`, `turns` and `handle` (only the undo step's name is read), `key handle` on a row of several tracks, `zoom` through a real timeline strip (only its arithmetic, `RulerZoomTests`, and the refusal without a strip; checked on screen, as the feature page says), and that a registered control is drawn where a pointer reaches it |

## The furnace test

A white object under a uniform white sky must disappear: every bounce returns all the light it
gets, so the object comes out exactly the sky's color. A path tracer that loses or adds energy
shows the object darker or brighter. `FurnaceTests` checks a white box, a grey box (half the light),
a grey gradient and a white fractal (nearly gone: some paths stay trapped in its crevices past the
8-bounce limit, so it may come out slightly darker, never brighter), and a white box and a white
fractal with a shine, and a white box under a clear coat (the box may have a few darker edge pixels, never a brighter one; Roughness below 1 or Metal above 0 changes where a white surface sends light,
never how much); `GlossTests` checks the same on single samples, without a picture; `FogRenderTests.furnaceWithFog`
repeats it with fog, and `GroundRenderTests` with a white ground, matte, with a shine and with ripples (nearly gone close under the shape,
exact when the ground is far below). The sun is off in all of them.

## Reference and gallery pictures

- **`ReferenceImageTests`** renders one fixed scene (the reference shader's fractal, camera, sun and sky, sandstone colors and ACES post: the values written in the test's scene; everything it doesn't write, such as the halo, fold passes, roughness, metal and the lens, is today's default) in the Normals view and shaded at 256 samples, 400 × 300, and
  compares each with `FoldscapeTests/ReferenceImages/kifs-normals.png` and `kifs-shaded.png`.
- **`GalleryTests`** renders every built-in preset (20) and the eight scene files in
  `FoldscapeTests/Gallery/` (a clip between keys, a halfway mix, Gradient coloring, a wide
  aperture, Cutout and 4D slice, Hybrid and box fold, Rippled water and grade, and Space warp and
  drivers) at 160 × 100, 64 samples, against `ReferenceImages/gallery-<name>.png`. It writes
  `gallery-contact-sheet.png` every run; on a failure, `gallery-changes.png` shows old / new /
  difference for each changed picture. It also fails on a stored picture with no scene (a renamed
  or removed preset) and on two scenes with the same name. The "Mix halfway" file moves the camera
  in to distance 13: Megastructure is about 10 times the other presets' size, so from its own
  camera the halfway mix was a tiny blob. When the gallery was built it was tried against a planted
  change: a +0.05 gradient offset in the shader failed only "Gradient coloring" (mean difference
  0.74, 0.7 % of pixels), while `ReferenceImageTests` passed (step 17a).
- **On a failure** each changed picture is saved as `<name>-actual.png`; `ReferenceImageTests` puts
  an 8× amplified `<name>-difference.png` beside it, `GalleryTests` shows the difference in its
  changes sheet. `scripts/test.sh` prints the folder.
- **Tolerance** (both): the mean difference must be at most 0.25 of 255, and at most 0.1 % of pixels
  may differ by more than 8 of 255 (about the smallest step the eye sees in a mid-tone). Rounding and
  compiler changes move a few pixels slightly; a real change moves many or moves them a lot.
  How the numbers were set: a repeat render on the same Mac is identical, and the smallest real
  change tried, one iteration fewer (11 → 10), gave a mean difference of 0.6–0.8 and 0.3–1 % of
  pixels over 8, so it fails clearly on both counts. Don't loosen the tolerance past those figures
  (step 2).
- **A failure means "look at it"**, not "it's broken": after a macOS or Xcode update small
  differences are expected. The changed pictures are shown to the owner and approved with
  `scripts/approve-references.sh` straight after the failing run (it copies the last run's
  `-actual.png` files over the stored ones; after any later `scripts/test.sh` run, `docs-pictures.sh`
  included, they count as old and are skipped); then the tests run again and the PNGs are committed. Recipe: [howto.md](howto.md#reference-images).
- Output goes to `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeReferenceImages`: tests never write into
  the project folder, which macOS guards.

## Opt-in sheets and pictures

Not pass/fail tests: they render pictures to look at. Each is off unless its environment variable
is set (with the `TEST_RUNNER_` prefix, so it reaches the test host), and writes to the temporary
folder; the one exception, `writePresetsOut`, writes the repository's preset files.

| Suite | Variable | Makes |
|---|---|---|
| `DocsPictures` (3 tests) | `TEST_RUNNER_DOCS_PICTURES=1` | the README's and `docs/`'s pictures; run through `scripts/docs-pictures.sh`, which copies them into `docs/images/` as JPEG. With picture names after it, the script makes only those (`DocsPictureNamesTests` holds the matching) |
| `SampleSheets` (4) | `TEST_RUNNER_SAMPLE_SHEETS=1` | raw / window / denoised sheets at 4–1024 samples against a 4096-sample render, and short clips at 8–32 samples (step 15); the same sheets for shiny surfaces and grounds beside their matte twins, and the speckles on a half-shiny ground at 64–4096 samples against 16384 (step 31a) |
| `GroundSheets` (3) | `TEST_RUNNER_GROUND_SHEETS=1` | kinds of ground, colors and heights (step 24a); the ground's shine: Roughness across, Metal and color down, on the default scene and the Megastructure fixture (step 30b); ripples: the three patterns down, steepness or size across, on a mirror and on dark water (step 30c) |
| `RangeSheets` | `TEST_RUNNER_RANGE_SHEETS=1` | for each inspector number listed in it, seven renders at places evenly spaced along its bar, on the default scene and the Megastructure fixture; `TEST_RUNNER_RANGE_ROWS=Halo,Fog` renders only the numbers whose name contains one of those; `TEST_RUNNER_RANGE_TILE=640` renders bigger tiles (step 28b) |
| `MorphSheets` | `TEST_RUNNER_MORPH_SHEETS=1` | 0 %, 25 %, 50 %, 75 % and 100 % crossfade strips across built-in symmetries, presets and plane offsets (`FoldscapeMorphs/symmetry-morphs.png`; step 49) |
| `HeadlightSheets` | `TEST_RUNNER_HEADLIGHT_SHEETS=1` | one sheet per headlight setting (new against old, fall-off, brightness, beam width, distance, size, soft edge), each across five views from inside hollows of sunlit presets and the Megastructure fixture (steps 29, 29b) |
| `MaterialSheets` (4) | `TEST_RUNNER_MATERIAL_SHEETS=1` | one sheet per scene (the default, the default in gold, the Megastructure fixture, the fixture in steel, a hollow by headlight): Roughness across, Metal down (step 30a); `coat.png` and `coat-roughness.png`: six surfaces (matte, satin, rough metal) down, Coat or Coat roughness across (step 32); `presets.png`: every Material preset across, a sphere, a rounded cube and the default seen close down (step 33a) |
| `BuiltInPresetTests/writePresetsOut` | `TEST_RUNNER_WRITE_PRESETS=1` | the built-in presets in `Foldscape/Presets/`, written out again with every setting after a new setting is added (the suite's other test is off meanwhile) |
| `StructuralColorSheets` (3) | `TEST_RUNNER_STRUCTURAL_SHEETS=1` | `gradient-sources.png` (Orbit vs Cavity vs Creases across 4 shapes), `expanded-drivers.png` (all 8 structural/spatial drivers and Wrap vs Clamp windowing), and `showcase-looks.png` (Obsidian Geode, Kintsugi Basalt, Bioluminescent Cavern and a smooth Cavity → Creases morph strip; step 50) |
| `PresetStudioSheets` (4) | `TEST_RUNNER_PRESET_STUDIO_SHEETS=1` | curated preset hunting contact sheets (`01-new-specimens.png`, `02-new-environments.png`, `03-salvaged-restaged.png`, `04-refined-anchors.png`) and 0–100 % crossfade strips across the 6 centered museum-specimen presets (`05-specimen-morphs.png`; step 51b) |

Speed is measured outside the tests: `OrbitBenchmark` is built into the app and run with environment
variables or `scripts/benchmark.sh` ([howto.md](howto.md#timing-a-shader-change)).

## Metal validation

Apple's API validation and shader validation are not part of a normal run. They are run on the
whole suite at the end of each batch ([howto.md](howto.md#metal-validation-run)). First run,
2026-12-02 (macOS 27, Xcode 27.2, at commit `d43c076`): all 383 tests ran under each; API validation
reported no errors (15 s), shader validation no faults (55 s). They cover only what the tests
render: the window's own drawing path (the `MTKView` and its drawable) is not exercised.

## On screen

Changes that show on screen are also checked in the running app with screenshots (background
computer use, [howto.md](howto.md#checking-it-works)). Background control can't open
pop-up menus, press ⌘-shortcuts, drive a Save panel or see HDR brightness; those are left to the
owner.

## Not tested

Gathered from the feature pages; each page has the details.

- **The window itself:** no test clicks the interface. Pop-up menus (Shape, Symmetry, Tone map, the
  mixer's B, the video dialog's), raw AppKit `NSEvent` mouse pan / Option-scroll / pinch delivery (trackpad scroll routing is unit-tested via `ViewportView.scrollAction`), Space and ⇧⌘R, right-click
  menus and the Quit questions during a video are checked by hand or not at all. The checks waiting
  for a person are listed in [hand-checks.md](hand-checks.md).
- **The denoiser's look:** no stored picture, because MetalFX is Apple's code and may change with
  macOS; the tests only check that it beats raw.
- **How HDR looks** on screen and in HEIC files: a screenshot can't show it; checked by eye on an HDR
  screen. (The maths and the HEIC's gain map are tested.)
- **Speed:** no test fails when the app gets slower; frame rate is measured by hand with
  `OrbitBenchmark`. Nor when the tests do: the warm-up of the tests' kernels is timed by hand
  (`KernelListTests` covers its list, not the compiling).
- **How close the render dialogs' estimates come:** the time estimate's arithmetic and trial are
  tested, but not against a real render's time; the size estimates not at all.
- **How older files look:** only the two old files in the gallery, not every version in between
  (that each part of an older file loads with its defaults is tested).
- **Extreme hand-edited scale or offset mismatches in mixes,** which can still thin out part-way
  (built-in symmetry crossfades are covered by `MixerTests.morphBetweenSymmetriesStaysSolidAtHalf`
  and `MorphSheets`; known limit on the Mixer page).
- **The formula boundary** (only `DistanceEstimate.h` knows the formula): untestable until a second
  formula exists.
- **Bounces:** no test of what a given value looks like beyond the gallery pictures and a few measured renders.

## Renamed

- `startFinalRenderClearsStaleUnsavedRenderAndRetryGuardsOverlap` -> `startFinalRenderDropsAnUnsavedRenderOnlyWhenConfirmedAndRetryGuardsOverlap`: in `FinalRenderTests`; it now expects an unsaved render to be dropped only when confirmed (owner, 2026-12-21).
- `fileWithoutPostHasTheOldLook` -> `badPostIsClampedOnLoad`: in `SceneFileTests`; replaced legacy `Post.forOlderFiles` check with default-post and clamping check after pruning legacy save fallbacks (owner, 2026-12-22).

## Removed with the owner's OK

Tests removed, and files given a new skip or expected-failure marker, with the owner's agreement.
`scripts/check-tests.py` lets exactly these through. One line each, e.g.
"- `oldExportTest`: replaced by `exportRoundTrip` (owner, 2026-12-10)".

- `aConvertedClipPlaysAsBefore`: pre-step-37a whole-scene timeline conversion removed (owner, 2026-12-22)
- `aDamagedOldKeyLeavesTheOthers`: pre-step-37a whole-scene timeline conversion removed (owner, 2026-12-22)
- `aMetalColourShinesOnlyOnItsOwnPart`: `finishPerColour` removed in favor of decoupled `MaterialDriver` (owner, 2026-12-22)
- `aPresetEndsADriverFade`: `finishPerColour` / `MaterialDriver.amount` fade removed (owner, 2026-12-22)
- `adaptiveSamplingCountsTheGlow`: `Post.glow` removed (owner, 2026-12-22)
- `anOldVideoFolderStillResumes`: pre-step-37a whole-scene timeline conversion removed (owner, 2026-12-22)
- `badValuesAreClampedOnLoad`: glow clamping test removed with `Post.glow` (`SceneFileTests.badValuesAreClampedOnLoad` remains) (owner, 2026-12-22)
- `blendedPlanesKeepTheirColoursAtBothEnds`: Planes coloring mode and `FoldPlane.colourSlot` removed (owner, 2026-12-22)
- `blends`: glow blending test removed with `Post.glow` (owner, 2026-12-22)
- `coloringSheet`: opt-in Planes vs Gradient sheet removed with Planes mode (owner, 2026-12-22)
- `cutOnOneEndGrows`: `BaseShape.cutRadius` and `cutAxis` removed (owner, 2026-12-22)
- `debugViewsGatherNoGlow`: `Post.glow` removed (owner, 2026-12-22)
- `differentCutAxesMorph`: `BaseShape.cutRadius` and `cutAxis` removed (owner, 2026-12-22)
- `driversFadeOverPerColourFinishes`: `finishPerColour` removed in favor of decoupled `MaterialDriver` (owner, 2026-12-22)
- `eachEditIsOneUndoStep`: glow undo test removed with `Post.glow` (owner, 2026-12-22)
- `fileFromBeforeBaseShapesIsAPlainBox`: legacy `Fractal.LegacyKeys.shapeSize` fallback removed (owner, 2026-12-22)
- `fileWithoutGradientUsesPlaneColours`: Planes coloring mode and `Material.forOlderFiles` removed (owner, 2026-12-22)
- `fileWithoutPostHasTheOldLook`: `Post.forOlderFiles` removed; replaced by `badPostIsClampedOnLoad` (owner, 2026-12-22)
- `fromPlanesUsesThePlanesInUse`: Planes coloring mode and `From planes` removed (owner, 2026-12-22)
- `glowIsGatheredBesideTheLight`: `Post.glow` removed (owner, 2026-12-22)
- `glowJitterOffsetAlignsJitteredGlow`: `Post.glow` removed (owner, 2026-12-22)
- `grazingRaysDoNotStallOnCellWalls`: `SpaceWarp.RepeatMode.tile` removed (owner, 2026-12-22)
- `keepMixLeavesThePlaneColourListsAlone`: Planes coloring mode and `FoldPlane.colourSlot` removed (owner, 2026-12-22)
- `longRaysOverDenseTilesReachTheSky`: `SpaceWarp.RepeatMode.tile` removed (owner, 2026-12-22)
- `longRaysOverDenseTilesStillHitFarCopies`: `SpaceWarp.RepeatMode.tile` removed (owner, 2026-12-22)
- `mirrorAndTileProduceDistinctImagesOnAsymmetricFractals`: `SpaceWarp.RepeatMode.tile` removed (owner, 2026-12-22)
- `noGlowThroughTheGround`: `Post.glow` removed (owner, 2026-12-22)
- `nothingLiesInTheSpaceSkippedBesideTheCopies`: `SpaceWarp.RepeatMode.tile` removed (owner, 2026-12-22)
- `olderFilesHaveNoGlow`: `Post.glow` removed (owner, 2026-12-22)
- `oneFinishOnEveryColourIsTheWholeSurfaces`: `finishPerColour` removed (owner, 2026-12-22)
- `onlyTheSizeReachesTheSamples`: `Post.glow` removed (owner, 2026-12-22)
- `planeColourCountMatchesSharedTypes`: Planes coloring mode and `MaxPaletteColours` removed (owner, 2026-12-22)
- `planeColourSlotsAreSavedOnlyWhenSetAndClamped`: Planes coloring mode and `FoldPlane.colourSlot` removed (owner, 2026-12-22)
- `planeCoverage`: opt-in plane-coverage sheet removed with `finishPerColour` and Planes mode (owner, 2026-12-22)
- `presentAddsTheGlowsColour`: `Post.glow` removed (owner, 2026-12-22)
- `presentUniforms`: glow uniforms test removed with `Post.glow` (owner, 2026-12-22)
- `savedAndLoaded`: glow serialization test removed with `Post.glow` (owner, 2026-12-22)
- `settingAPlaneColourTopsUpAShortList`: Planes coloring mode removed (owner, 2026-12-22)
- `sizeReachesFurther`: `Post.glow` removed (owner, 2026-12-22)
- `sizeSheet`: opt-in glow size sheet removed with `Post.glow` (owner, 2026-12-22)
- `softPlaneBlendComparison`: Planes coloring mode and `foldBlend` removed (owner, 2026-12-22)
- `theFlyAroundClipConvertsAndPlaysAsBefore`: pre-step-37a whole-scene timeline conversion removed (owner, 2026-12-22)
- `thePlaneThatMirroredThePointGetsItsColour`: Planes coloring mode and reflection weights removed (owner, 2026-12-22)
- `theTopColourHasItsOwnFinish`: `finishPerColour` removed (owner, 2026-12-22)
- `theWindowGathersTheGlowAsAFinalRenderDoes`: `Post.glow` removed (owner, 2026-12-22)
- `tiledAsymmetricFractalsNeverSkipAcrossCellSeams`: `SpaceWarp.RepeatMode.tile` removed (owner, 2026-12-22)
- `trial`: opt-in per-color finish trial sheet removed with `finishPerColour` (owner, 2026-12-22)
- `turningOnStartsEveryColourAtTheSurfacesFinish`: `finishPerColour` removed (owner, 2026-12-22)
- `twoMixedColoringsTellApart`: Planes coloring mode and `gradientAmount` crossfade removed (owner, 2026-12-22)
