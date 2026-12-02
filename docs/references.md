# Where to look when stuck

The wider KIFS reading list (history, maths, code, variants, colouring, link health): `docs/research/kifs-reading-list.md` (2026-11-30). Deep-zoom precision (double-float maths, perturbation, what other programs do): `docs/research/deep-zoom-precision.md` (2026-12-01). Fractal Forums only works through archive.org now; Syntopia's blog only over `http://`.

| Problem | Look at | Notes |
|---|---|---|
| Path tracing noise, slow convergence, lighting math | Syntopia, *Path Tracing 3D Fractals* — http://blog.hvidtfeldts.net/index.php/2015/01/path-tracing-3d-fractals/ | Next event estimation, Lambertian sampling. Read before step 5. |
| Checking a path tracer conserves energy | The "white furnace test": a white object in a uniform white environment must vanish. Described in many renderer write-ups (e.g. Mitsuba and pbrt test suites). | `FoldscapeTests/FurnaceTests.swift`. |
| Ray marching basics: soft shadows, normals, distance functions | Íñigo Quílez articles — https://iquilezles.org/articles/ | Soft shadows: https://iquilezles.org/www/articles/rmshadows/rmshadows.htm |
| Why the distance estimate stays safe under folds, rotations and scaling; what a warp needs | John C. Hart, *Sphere Tracing* (1996), Appendix E — https://graphics.stanford.edu/courses/cs348b-20-spring-content/uploads/hart.pdf | Mirrors, rotations, translations: no correction; uniform scale s: divide by s; twist/taper/polar warps: a Lipschitz factor from the inverse warp. Cite in `docs/math.md` when the DE changes. |
| Fold-stack design, parameters, UI layout | Kaleo2 docs — https://blood2oo1.github.io/fractals/help/index.html | Closed source; public docs only. |
| How KIFS works; symmetric (Wythoff) fold planes; Menger recipe | Jos Leys, *Un ballon de foot fractal* (2010, French) — https://web.archive.org/web/20190407074245/https://images.math.cnrs.fr/Un-ballon-de-foot-fractal.html | The original KIFS write-up (idea by knighty, Fractalforums). Reflect through 3 planes, then P → C + s(P − C) = our fold stack + scale about centre. Octahedral planes: (1,0,0), (−1/√2,1/√2,0), (0,1/√2,1/√2); C at a triangle corner picks cube/octahedron. s = 1.5 solid, s = 2 Sierpinski. Reflections must repeat to land in the wedge (icosahedral case). |
| KIFS as building façades (domain repetition, clipping to an outline) | Tim McGraw, *Interactive Procedural Building Generation Using Kaleidoscopic Iterated Function Systems* (Purdue, 2015). The owner has the PDF. | Floors by `mod`, mirrored façade bays with ids picking fractal regions, polar wrap, `min(inner, max(outer, dKIFS))`. Its KIFS is Knighty's original (with Leys's conditional z, M = 6, bailout 1.5). Parked in `docs/ideas.md`. |
| Mandelbulb: history and formula | Jos Leys, *Mandelbulb* (2010, French) — https://web.archive.org/web/20190308103414/http://images.math.cnrs.fr/Mandelbulb.html | White & Nylander, Fractalforums 2009. In spherical coordinates: multiply both angles by q, raise R to q, add c. q = 8 is the classic. Also the 1995 "Bristorbrot" triplex attempt. The distance-estimate details were in a fold-out the archive lost. |
| KIFS visual target (polyhedral families) | Jos Leys gallery — https://www.josleys.com/show_gallery.php?galid=334 | Menger, Sierpinski, icosahedral balls, organic and tree shapes, interior views. Candidates for presets. |
| Visual target | Kaleo gallery — https://blood2oo1.github.io/fractals/gallery/index.html | |
| A formula catalog with distance estimates; fractal UI ideas | ray (Rust SDF ray tracer, also built by Claude) — https://github.com/bhoult/ray ; formulas in `docs/FRACTALS.md` and `docs/fractals/*.md` | 74 formulas, each with formula, distance estimate, origin and parameters (Mandelbox, pseudo-Kleinian, Mandelbulb and more): read before adding a second formula family. GPL-3: take ideas, write our own code. What we parked from it: `docs/ideas.md` (2026-11-30). |
| Formula ideas | Mandelbulber v2 — https://github.com/buddhi1980/mandelbulber2 | |
| Shader code to borrow | fractalview — https://github.com/adamsol/fractalview | |
| Script-based KIFS and path tracing | FragM — https://github.com/3Dickulus/FragM | |
| Custom fractal steps + path tracer (three.js) | fractos — https://github.com/Martinusius/fractos | |
| Interaction feel and polish | Frax (App Store, Apple Silicon Macs) | Closed. Study the interaction. |
| A working Metal SDF path tracer | ShaderMania Pro (Mac App Store) | Closed. Compare behaviour. |
| MetalFX denoiser inputs and advice | WWDC25 "Go further with Metal 4 games" — https://developer.apple.com/videos/play/wwdc2025/211/ ; WWDC26 session 359 — https://developer.apple.com/videos/play/wwdc2026/359/ | Albedo is the strongest signal; signed normals; noisy one-sample input. Headers: `MetalFX.framework/Headers/MTLFXTemporalDenoisedScaler.h`. What we measured is in the step 6 note. |
| Our own working shaders | `reference/shadertoy/` | Known-good `map()` and lighting. |
