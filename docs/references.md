# Where to look when stuck

| Problem | Look at | Notes |
|---|---|---|
| Path tracing noise, slow convergence, lighting math | Syntopia, *Path Tracing 3D Fractals* — https://blog.hvidtfeldts.net/index.php/2015/01/path-tracing-3d-fractals/ | Next event estimation, Lambertian sampling. Read before step 5. |
| Checking a path tracer conserves energy | The "white furnace test": a white object in a uniform white environment must vanish. Described in many renderer write-ups (e.g. Mitsuba and pbrt test suites). | `FoldscapeTests/FurnaceTests.swift`. |
| Ray marching basics: soft shadows, normals, distance functions | Íñigo Quílez articles — https://iquilezles.org/articles/ | Soft shadows: https://iquilezles.org/www/articles/rmshadows/rmshadows.htm |
| Fold-stack design, parameters, UI layout | Kaleo2 docs — https://blood2oo1.github.io/fractals/help/index.html | Closed source; public docs only. |
| Visual target | Kaleo gallery — https://blood2oo1.github.io/fractals/gallery/index.html | |
| Formula ideas | Mandelbulber v2 — https://github.com/buddhi1980/mandelbulber2 | |
| Shader code to borrow | fractalview — https://github.com/adamsol/fractalview | |
| Script-based KIFS and path tracing | FragM — https://github.com/3Dickulus/FragM | |
| Custom fractal steps + path tracer (three.js) | fractos — https://github.com/Martinusius/fractos | |
| Interaction feel and polish | Frax (App Store, Apple Silicon Macs) | Closed. Study the interaction. |
| A working Metal SDF path tracer | ShaderMania Pro (Mac App Store) | Closed. Compare behaviour. |
| MetalFX denoiser inputs and advice | WWDC25 "Go further with Metal 4 games" — https://developer.apple.com/videos/play/wwdc2025/211/ ; WWDC26 session 359 — https://developer.apple.com/videos/play/wwdc2026/359/ | Albedo is the strongest signal; signed normals; noisy one-sample input. Headers: `MetalFX.framework/Headers/MTLFXTemporalDenoisedScaler.h`. What we measured is in the step 6 note. |
| Our own working shaders | `reference/shadertoy/` | Known-good `map()` and lighting. |
