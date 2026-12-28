# Deep-zoom precision for ray-marched KIFS fractals

Research, 2026-12-01. Written for Foldscape after the float limit in `docs/features/shape.md` (Known limits); not yet checked against code except where the last section says so.

## Bottom line

Foldscape's renderer isn't broken. It hits the standard FP32 wall, which Syntopia measured at about 10^5 magnification for single precision ([Syntopia 2012](https://blog.hvidtfeldts.net/index.php/2012/07/double-precision-in-opengl-and-webgl/)). Camera-relative coordinates alone won't help, because the folds need absolute fractal-space coordinates.

The established fix is double-float (df64) arithmetic for the position and the early iterations. That gets you to about 1e-12 or 1e-13. Syntopia measured emulated doubles at about 1/9 of FP32 speed on an Nvidia card; nobody has published Apple numbers.

Going deeper means perturbation: a high-precision reference point on the CPU and FP32 offsets on the GPU. Nobody has published a 3D version. **Own derivation:** KIFS suits it better than the Mandelbrot set does, because every step is a similarity and a fold where pixel and reference disagree has an exact, cheap formula. Build the df64 hybrid first, then use it as ground truth while you build perturbation.

Labels used below: **Established** = documented practice with a source; **Own derivation** = worked out here from the maths, not tested in code; **Speculation** = plausible idea with no implementation found.

## Why it breaks

At |p| ≈ 1 the FP32 spacing is about 1.2e-7. Each KIFS iteration multiplies the existing position error by s. **Own derivation:** 2.75^14 ≈ 1.4e6, so by iteration 14 the starting rounding error (half a spacing, \~6e-8) has grown to about 8% of a fractal cell. That matches where Foldscape's detail stops (step 22d). Adding iterations doesn't help, because the error is in the ray's position, not the loop count.

The blockiness has a related cause. **Own derivation:** at a 1e-5 camera distance a pixel covers about 1e-8, roughly ten times finer than the float grid. Groups of neighbouring pixels snap to the same hit position and shade as flat tiles.

Floating-origin rendering puts the camera at the origin so precision is highest where you look ([Wikipedia: Floating origin](https://en.wikipedia.org/wiki/Floating_origin); [Godot](https://godotengine.org/article/emulating-double-precision-gpu-render-large-worlds)). **Own derivation:** for KIFS the first fold still needs `cam + p_local` in absolute coordinates, and computing that sum in FP32 throws the precision away again. The fix has to live inside the fractal map.

## Double-float (df64) arithmetic

**Established.** A df64 number is an unevaluated sum of two floats (hi + lo), maintained with error-free transforms: TwoSum (Møller, Knuth) and Dekker's FastTwoSum and TwoProd ([luma.gl guide](https://luma.gl/docs/api-guide/shaders/gpu-floating-point-precision); [Dekker 1971](https://eudml.org/doc/132105)). Thall covers it on GPUs ([Thall PDF](https://core.ac.uk/download/52296087.pdf)). Joldes, Muller and Popescu give rigorous error bounds for double-word add and multiply ([HAL](https://hal.archives-ouvertes.fr/hal-01351529v3)).

You get about 46–48 significand bits but only FP32's exponent range ([NVIDIA fpmp spec](https://nvidia.github.io/cccl/unstable/libcudacxx/extended_api/fp/fpmp_spec.html)). Exponent range isn't the constraint: 2.75^20 ≈ 6e8.

**Implementations.** I found no maintained Metal-native df64 library. Philip Turner's Metal work moved to integer-based FP64 emulation instead ([Apple forum 718737](https://developer.apple.com/forums/thread/718737)). luma.gl ships a WGSL version and switches to an integer-controlled path on Apple adapters because classic TwoSum isn't trustworthy there ([luma.gl](https://luma.gl/docs/api-guide/shaders/gpu-floating-point-precision)). The Rust crate [jesedv/df64](https://github.com/jesedv/df64) claims Metal support through WGSL (unverified). NVIDIA's CUDA-only `fp32mp2` is the best-documented reference. In practice you'll hand-port about six small MSL functions.

**Cost.** I found no published df64-vs-FP32 measurement on any M-series GPU. NVIDIA's counts for `fp32mp2` are 11–20 FP32 ops for add, 13–28 for multiply-add, about 18 for sqrt and 46 for division ([fpmp spec](https://nvidia.github.io/cccl/unstable/libcudacxx/extended_api/fp/fpmp_spec.html)). Apple GPUs issue FP32 add, mul and FMA at the same rate ([metal-benchmarks](https://github.com/philipturner/metal-benchmarks)), so those counts are a fair proxy. **Own derivation:** expect the df64 part of the loop to run 10–20x slower than FP32, with double the register pressure.

**Fast math will break it.** Metal compiles with fast math by default, and fast mode explicitly allows reassociation and fast contraction ([MSL spec](https://developer.apple.com/metal/Metal-Shading-Language-Specification.pdf); [MTLMathMode](https://developer.apple.com/documentation/metal/mtlmathmode)). TwoSum's error term is zero in real arithmetic, so a reassociating compiler can delete it. Syntopia hit the same problem on Nvidia and needed fast-math-off pragmas ([Syntopia 2012](https://blog.hvidtfeldts.net/index.php/2012/07/double-precision-in-opengl-and-webgl/)).

**Established fix:** put the df64 code under `#pragma METAL fp math_mode(safe)` **and** `#pragma METAL fp contract(off)`. Safe mode alone still leaves contraction on ([Apple DTS reply, forum 844598](https://developer.apple.com/forums/thread/844598)). Google's Dawn emits the math\_mode pragma on macOS 15+ ([Dawn commit](https://dawn.googlesource.com/dawn/+/58c1c685a8dab745a8c22d231b7b1cd68bfc977a%5E%21)). Write TwoProd as `p = a*b; e = fma(a, b, -p);`. The MSL spec lists `fma` as correctly rounded even under fast math.

**Remaining hazards.** The MSL spec allows round-toward-zero as well as round-to-nearest, and allows denormal flushing; Apple provides no API to query or select either ([forum 844598](https://developer.apple.com/forums/thread/844598)). TwoSum's proofs assume round-to-nearest. Test on device against Swift `Double`, check the low word is non-zero, include cancellation cases, and re-run after every Xcode update.

**Depth gained (own derivation).** Each extra bit buys ln 2 / ln s iterations. About 22 extra bits gives about 15 more iterations at s = 2.75, or about 6.6 more decades of zoom. Store rotation cos/sin and plane normals as df64 pairs computed in Swift `Double`; a float-rounded matrix injects 2^-24 error every step.

**Hybrid (own derivation).** After k iterations, the features you care about are order 1 in level-k units, so the rest of the loop can drop to FP32. Switch at k ≈ log\_s(1/zoom): about 11 iterations at 1e-5, 23 at 1e-10. That bounds the df64 cost.

## Perturbation theory

**Established (2D).** Iterate one reference orbit at high precision. For each pixel, iterate only its small difference from the reference in low precision, using a rearranged formula with no large terms ([mathr 2021](https://mathr.co.uk/blog/2021-05-14_deep_zoom_theory_and_practice.html); [Fractalshades](https://gbillotey.github.io/Fractalshades-doc/math.html)). Ultra Fractal states the rule: if every term reduces to delta size, it works ([Ultra Fractal](https://www.ultrafractal.com/help/writing/formulas/perturbationequations.html)). The 2D toolkit has four main pieces:

- **Glitch detection.** Pauldelbrot's heuristic flags pixels with |Z+z| < τ|Z|, τ between 1e-2 and 1e-8; the threshold is unproven ([mathr 2021](https://mathr.co.uk/blog/2021-05-14_deep_zoom_theory_and_practice.html)).
- **Rebasing.** Zhuoran's 2021 method avoids glitches rather than detecting them: when the full orbit gets smaller than the delta, replace the delta with the full value and restart the reference at index 0 ([fractalforums.org](https://fractalforums.org/fractal-mathematics-and-new-theories/28/another-solution-to-perturbation-glitches/4360); [mathr 2022](https://mathr.co.uk/blog/2022-02-21_deep_zoom_theory_and_practice_again.html)).
- **Series and bilinear approximation (BLA).** Skip many iterations with a precomputed polynomial or linear map, valid inside a radius ([mathr 2022](https://mathr.co.uk/blog/2022-02-21_deep_zoom_theory_and_practice_again.html); [mrob: BLA](https://mrob.com/pub/muency/bivariatelinearapproximati.html)).
- **diffabs.** The exact delta of |x| for the Burning Ship, by case analysis on the signs of reference and pixel; naive subtraction gives 0 through cancellation ([mathr 2021](https://mathr.co.uk/blog/2021-05-14_deep_zoom_theory_and_practice.html)). This is the closest 2D analogue of KIFS folds.

**3D status.** I found no published perturbation renderer for any 3D fractal. One browser project uses perturbation for a 2D Mandelbrot height field but plain distance estimation for its Mandelbulb ([MatthiasSCG/Mandelbrot-3D](https://github.com/MatthiasSCG/Mandelbrot-3D)). Heiland-Allen's write-ups are 2D only, though they name "absolute folding" as a non-linearity that limits BLA. Several fractalforums.com threads were offline, so this negative result isn't conclusive.

**Own derivation: delta rules for Foldscape's KIFS.** Let P be the reference point (high precision, CPU) and d the pixel's offset from it (FP32, GPU).

- **Rotation:** d' = R·d.
- **Shift:** d unchanged; the shift cancels.
- **Scale about a centre:** d' = s·d; the centre cancels.
- **Fold with normal n** (reflect when p·n < 0): let a = P·n and b = a + d·n.
  - Both unfolded (a ≥ 0, b ≥ 0): d' = d.
  - Both folded (a < 0, b < 0): d' = d − 2(d·n)n.
  - Only the pixel folds (a ≥ 0, b < 0): d' = d − 2b·n.
  - Only the reference folds (a < 0, b ≥ 0): d' = d + 2a·n.

That's diffabs along n, and it answers the opposite-sides question (`docs/ideas.md`). The two crossing cases only occur when |a| < |d·n|, so a is tiny there and FP32 stores it with plenty of relative precision. Repeated icosahedral passes are just more folds: the CPU stores a for every plane of every pass at every iteration.

**Own derivation: the 3D version of rebasing.** Unlike the Mandelbrot set, KIFS expands everywhere, so |d| grows by s each step and the reference becomes irrelevant once |d| is order 1. At that point compute Q = P\_k + d\_k in FP32 and continue the normal absolute loop. Precision is fine, because at that level a pixel spans many float spacings. No restart at index 0 is needed, since there is no shared critical point.

**Own derivation: the BLA analogue.** Between fold crossings, the composed map over m iterations is an exact similarity (s^m times an orthogonal matrix). It stays valid while |d| is smaller than the reference's distance to every fold plane at each level. That gives an exact skip, unlike Mandelbrot BLA, which approximates.

**Own derivation: depth and risks.** Depth is set by the reference's precision: CPU `Double` gives about 1e-15, double-double about 1e-30. The reference must sit on the surface you're zooming, for example the CPU hit point of the centre ray. Near-tangent crossings can take the wrong branch, but folds are continuous, so the error stays at FP32 size relative to d.

## What existing programs do

No mainstream 3D renderer goes past FP64. The deep-zoom machinery (perturbation, floatexp, BLA) exists only in 2D tools, which routinely reach about 10^1000 ([mrob: Deepest](https://mrob.com/pub/muency/deepest.html)).

| Program | Precision used | Practical depth | Notes |
| --- | --- | --- | --- |
| [Mandelbulber2](https://github.com/buddhi1980/mandelbulber2) | CPU `double`; OpenCL single by default, double optional ([opencl\_typedefs.h](https://github.com/buddhi1980/mandelbulber2/blob/master/mandelbulber2/opencl/opencl_typedefs.h)) | \~1e-13 to 1e-15 (own derivation; no verified user report) | No extended or arbitrary precision in source. Hit threshold defaults to pixel footprint ÷ "detail level" ([render\_worker.cpp](https://github.com/buddhi1980/mandelbulber2/blob/master/mandelbulber2/src/render_worker.cpp)) |
| [Mandelbulb3D](https://github.com/thargor6/mb3d/blob/master/TypeDefinitions.pas) | 64-bit `Double` iteration state; IFS stop distance stored as `Single` | \~1e-13 to 1e-15 (own derivation) | The `Single` threshold may limit KIFS-type formulas earlier (untested) |
| Fragmentarium | GLSL float; doubles need GLSL 4 `dvec`; camera uniforms were single in 2012 | Single \~1e5, native double \~1e14, emulated float-float \~1e13 magnification ([Syntopia 2012](https://blog.hvidtfeldts.net/index.php/2012/07/double-precision-in-opengl-and-webgl/)) | Emulation ran at \~1/9 FP32 speed and broke until fast math was disabled |
| Magnet | Not identified as a 3D renderer | — | The known Magnet is a 2D formula, zoomed to 3×10^74 by HPDZ with high-precision arithmetic ([hpdz.net](https://hpdz.net/Animations/MagnetDeep1.htm)) |
| Kalles Fraktaler and successors (2D) | Perturbation + series approximation, floatexp | \~10^1000 common ([mrob](https://mrob.com/pub/muency/deepest.html)) | Reference for the techniques in the perturbation section |

A "10^100 zoom of Mandelbox" thread from 2013 exists but was offline, so how it was made is unverified ([fractalforums.com](<https://www.fractalforums.com/movies-showcase-(rate-my-movie)/10100-zoom-of-mandelbox>)). At that depth it must have used high or arbitrary precision. I found no sourced 3D deep-zoom records beyond the FP64 range.

**Added 2026-12-27: a working 3D example.** [Fractal Lab](https://fractalab.paradizerender.com/) (PARADIZE Render Studio, a WebGL 2 app in the browser; no source link or licence, so ideas only) ships 3D presets far past FP64: "Box Craters ×10²⁰" (Mandelbox), "Pleated Fan ×10²⁰" and "Bulb Ridges ×10¹⁶" (Mandelbulb). So the statements above and under "Bottom line" that nobody has a 3D version are out of date as far as a working program goes; it is still not a published method. What follows was read from the page's minified script, not from documentation, and the app was not run:

- It picks a precision mode per scene: plain `float`, a 3D perturbation mode (`pt3d` in the script) and a `lattice` mode. The 2D sets use perturbation with a reference orbit computed in a background worker.
- A deep-zoom preset stores the camera as a high-precision origin (decimal strings of about 50 digits) plus a small `float` offset from it. That is the reference-plus-offset split described under "Perturbation theory".
- The `lattice` mode applies only to its Menger sponge at scale 3, offset 1 and no rotation. The camera carries a "cell" address, a string with one letter per level, and lengths are scaled by 3 to the minus that string's length. **Guess:** it tracks which sub-cube the camera is in exactly, level by level, in place of extra precision. That is the same self-similarity the "Endless zoom" idea in `docs/ideas.md` leans on.
- Its "KIFS" formula (octahedral folds with a rotation each iteration) is not in either deep mode as far as the script shows: the three deep-zoom presets are Mandelbox and Mandelbulb. The Mandelbox is a fold-and-scale formula like ours, so the case is close, but a rotated fold stack at these depths is not shown there.

Worth doing before any deep-zoom step: run those presets and watch for where they break (seams, flat patches, slow starts), and read the script's `pt3d` shader text for how it handles a fold where the pixel and the reference land on different sides.

## Ray-marching at extreme zoom

**Hit tolerance.** Established practice ties epsilon to the pixel footprint, about 0.5–1.5 pixels at distance t ([fractalforums: DE accuracy for IFS](https://www.fractalforums.com/programming/de-accuracy-for-ifs-fractals)); Mandelbulber does the same through its detail level. **Own derivation:** clamp it at max(pixelAngle·t, \~3·ulp(|p|)) in whatever coordinates you march in. In level-k or delta coordinates the ulp floor stops binding.

**Normals.** The standard is a tetrahedral 4-tap finite difference with step h around one pixel footprint ([iq: normals for an SDF](https://iquilezles.org/articles/normalsSDF/)). At depth the float spacing forces h up and normals quantize. Syntopia tracked derivatives with dual numbers through Mandelbox folds, though he found finite differences looked better in practice ([Syntopia VII](https://blog.hvidtfeldts.net/index.php/2011/12/distance-estimated-3d-fractals-vii-dual-numbers/)).

**Own derivation: analytic KIFS normals.** Rotations and folds are orthogonal and the scale is uniform, so the Jacobian is s^N times an orthogonal matrix Q. The normal is Qᵀ·∇box(z\_N), where Q is the product of the rotations and reflections actually taken, accumulated as a 3×3 matrix in the loop. No step size, no extra DE calls, and no dependence on float spacing near the hit.

**Iteration count.** Detail finer than a pixel is wasted ([fractalforums](https://www.fractalforums.com/programming/de-accuracy-for-ifs-fractals)). **Own derivation:** use N ≈ log\_s(cell size / pixel footprint) + 2, computed per ray. Foldscape's N ≤ 20 cap has to go; at 1e-10 you need about 23 more levels than at the top. Use the same N for the normal, shadow and bounce rays at a hit, matching Syntopia's warning about consistent iteration counts ([Syntopia V](https://blog.hvidtfeldts.net/index.php/2011/09/distance-estimated-3d-fractals-v-the-mandelbulb-different-de-approximations/)).

**Path tracing.** Keinert et al. cover over-relaxation and self-intersection handling ([Enhanced Sphere Tracing](https://diglib.eg.org/items/8ea5fa60-fe2f-4fef-8fd0-3783cb3200f0/full)). **Own derivation:** offset bounce origins by max(2·eps, 4·ulp) along the normal. A step-size fudge factor below 1 reduces overstepping noise ([Syntopia V](https://blog.hvidtfeldts.net/index.php/2011/09/distance-estimated-3d-fractals-v-the-mandelbulb-different-de-approximations/)) but won't fix precision tiles. **Speculation:** shadow and bounce rays can leave the region where a level-k or perturbation frame is valid, so they need a fallback to the absolute path.

## Comparison of approaches

Perturbation is the only route past FP64-level depth at near-FP32 speed, but it is unpublished for 3D; the df64 hybrid is the safe, established step. Depths are relative to scene size ≈ 1. Costs and depths not marked established are own derivation.

| Approach | Achievable depth | GPU cost vs FP32 | Difficulty | Failure modes | Status |
| --- | --- | --- | --- | --- | --- |
| FP32 baseline | \~1e-5 | 1x | None | Blocky tiles; detail ends \~14 iterations | **Established** ([Syntopia](https://blog.hvidtfeldts.net/index.php/2012/07/double-precision-in-opengl-and-webgl/)) |
| Camera-relative FP32 | \~1e-5 (no gain for KIFS) | \~1x | Low | First fold needs absolute coordinates | Technique **established**; KIFS conclusion own derivation |
| df64 throughout | \~1e-12 to 1e-13 | \~10–20x on the loop (Syntopia saw \~9x on Nvidia) | Medium | Fast math deletes the low word; rounding mode and denormals undocumented | **Established** depth; Apple cost unmeasured |
| df64 early iterations, FP32 after (hybrid) | \~1e-12 to 1e-13 | \~2–5x | Medium | As df64, plus choosing the switch level | Own derivation |
| CPU pre-iteration to level k (exact similarity) | \~1e-15 with `Double`, deeper with double-double | \~1x | Medium | Pixels whose rays cross a fold plane within k levels tear; secondary rays leave the valid region | **Speculation**; no implementation found |
| Perturbation with fold case analysis + 3D rebasing | \~1e-15 to 1e-30, set by reference precision | \~1.2–2x | High | Wrong branch near tangent; reference must sit on the surface; needs growing N | Own derivation; 2D basis **established** ([mathr](https://mathr.co.uk/blog/2021-05-14_deep_zoom_theory_and_practice.html)) |
| CPU arbitrary precision | Unlimited | CPU only; orders of magnitude slower | Medium | Render time | **Established** in 2D ([hpdz](https://hpdz.net/Animations/MagnetDeep1.htm)); 3D depth unverified |

## Recommended path

Do these in order; each step is useful on its own and validates the next.

1. **Fix the ray-march basics.** Pixel-footprint epsilon with an ulp floor, per-ray N with the 20 cap removed, analytic Qᵀ∇box normals, ulp-safe spawn offsets. No extra depth yet, but every later step relies on them.
2. **Write and test df64 primitives.** Port two\_sum, two\_prod (FMA-based), add, mul and div to MSL under `#pragma METAL fp math_mode(safe)` and `#pragma METAL fp contract(off)`. Run an on-device test kernel against Swift `Double`, including rounding-mode and denormal probes.
3. **Ship the df64 hybrid.** Pass the camera as hi/lo pairs and the rotation and fold-normal constants as df64. Run the first k ≈ log\_s(1/zoom) iterations in df64, the rest in FP32. Benchmark it; expect about 1e-12.
4. **Keep a CPU `Double` reference DE.** Use it to check single pixels and to supply the centre-ray hit point.
5. **If you need deeper than 1e-12, prototype perturbation.** Compute the reference orbit on the CPU and upload a = P·n per fold plane, per pass, per iteration. Apply the four fold cases on the GPU and switch to absolute FP32 once |d| ≈ 1. Compare against step 3 between 1e-8 and 1e-12 before trusting anything deeper.
6. **Then extend the reference precision.** Move the reference to double-double or arbitrary precision. Add the exact similarity skips only once the basic version matches.

## Fit with Foldscape's code (checked 2026-12-01)

What the code says about the advice above, as of step 26 (`v1.2`).

- **Every step of `iterate()` is a similarity** (`Shaders/DistanceEstimate.h`): pre-rotation and shift,
  folds, shift between folds, post-transform, scale about the centre. So the fold delta rules and the
  exact-similarity skip apply as written. A future warp (twist or bend, `docs/ideas.md`) or sphere fold
  would break that exactness, and so would the sphere fold or Mandelbulb planned as candidates
  (`docs/plan.md`, Batch 6).
- **Fractal placement** (step 23c, `Shaders/Placement.h`) turns, shifts and sizes the whole fractal
  before `distanceEstimate()`: `toFractal` (a float matrix) and `position` (float). A similarity, so
  perturbation is unaffected, but both need float pairs for double-float, like the camera.
- **Fold passes stop early** (`foldThroughPlanes`: stop when a pass mirrors nothing). Under
  perturbation the reference and a pixel can need different numbers of passes, so the GPU must keep
  folding until both have stopped, and the CPU must store `a` for the passes the reference skipped.
- **Ray-march basics are half done.** The hit test is already pixel footprint with a float floor,
  `max(coneAngle·t, 1e-7·(1 + |p|))`, and the normal offset `max(pixelAngle·t, 1e-6·(1 + |p|))`
  (`Shaders/Marcher.h`, step 22d). Still to do from recommended step 1: per-ray iteration count,
  analytic normals, spawn offsets.
- **Iterations are a function constant, max 20** (`MaxIterations` in `SharedTypes.h`, also the size of
  `preRotations[]`). A per-ray N needs a uniform loop, which `AGENTS.md` allows only after measuring the
  speed cost; it joins the parked "Detail that grows as you zoom" idea.
- **Rotations are float matrices** (`preRotations`, `postTransform.rotation`). For df64 they need
  hi/lo pairs made from `Double` on the CPU, as the research says.
- **Analytic normals need every base shape's gradient**, not only the box: rounded and bevelled box,
  cylinder, ring, the cut, and the morph's blend of two shapes.
- **Colour reads the absolute point**: trap (smallest |p|²), orbit (average |p|) and per-plane
  reflection counts. Under perturbation these come from P + d; the reflection counts need each
  pixel's own fold branches.
- **The camera** is `Double` on the CPU but `simd_float3 position` in `CameraUniforms`; the surface
  probe reads back a float point. Both become hi/lo pairs in a df64 step.
- **Cost of the hybrid** (own arithmetic): the 2–5× figure holds near 10⁻⁵. Near 10⁻¹⁰ about 23 of
  ~37 iterations run in df64, so at 10–20× per df64 iteration the distance estimate is nearer 8–13×
  slower. Measure before trusting either number.
- **Scale matters**: deep zoom only adds detail when scale > 1 (the megastructure at scale 1 has none
  to find), and lower scales reach more iterations in plain float (step 22d measured only 2.75).

## Sources

Several fractalforums.com threads were offline during research; claims that depended on them are marked unverified above.

- [Syntopia: Double precision in OpenGL and WebGL](https://blog.hvidtfeldts.net/index.php/2012/07/double-precision-in-opengl-and-webgl/)
- [Syntopia: Distance estimated 3D fractals V](https://blog.hvidtfeldts.net/index.php/2011/09/distance-estimated-3d-fractals-v-the-mandelbulb-different-de-approximations/)
- [Syntopia: Distance estimated 3D fractals VII, dual numbers](https://blog.hvidtfeldts.net/index.php/2011/12/distance-estimated-3d-fractals-vii-dual-numbers/)
- [luma.gl: GPU floating-point precision](https://luma.gl/docs/api-guide/shaders/gpu-floating-point-precision)
- [NVIDIA cccl fpmp spec](https://nvidia.github.io/cccl/unstable/libcudacxx/extended_api/fp/fpmp_spec.html)
- [Dekker 1971](https://eudml.org/doc/132105)
- [Thall: Extended-precision floating-point numbers for GPU computation](https://core.ac.uk/download/52296087.pdf)
- [Joldes, Muller, Popescu 2017](https://hal.archives-ouvertes.fr/hal-01351529v3)
- [jesedv/df64](https://github.com/jesedv/df64)
- [philipturner/metal-benchmarks](https://github.com/philipturner/metal-benchmarks)
- [Apple Developer Forums 718737](https://developer.apple.com/forums/thread/718737)
- [Apple Developer Forums 844598](https://developer.apple.com/forums/thread/844598)
- [Metal Shading Language Specification](https://developer.apple.com/metal/Metal-Shading-Language-Specification.pdf)
- [Apple: MTLMathMode](https://developer.apple.com/documentation/metal/mtlmathmode)
- [Dawn commit: Metal math\_mode pragma](https://dawn.googlesource.com/dawn/+/58c1c685a8dab745a8c22d231b7b1cd68bfc977a%5E%21)
- [mathr: Deep zoom theory and practice (2021)](https://mathr.co.uk/blog/2021-05-14_deep_zoom_theory_and_practice.html)
- [mathr: Deep zoom theory and practice again (2022)](https://mathr.co.uk/blog/2022-02-21_deep_zoom_theory_and_practice_again.html)
- [mrob: Bivariate linear approximation](https://mrob.com/pub/muency/bivariatelinearapproximati.html)
- [mrob: Deepest](https://mrob.com/pub/muency/deepest.html)
- [Fractalshades: mathematical background](https://gbillotey.github.io/Fractalshades-doc/math.html)
- [Zhuoran: Another solution to perturbation glitches](https://fractalforums.org/fractal-mathematics-and-new-theories/28/another-solution-to-perturbation-glitches/4360)
- [Ultra Fractal: Perturbation equations](https://www.ultrafractal.com/help/writing/formulas/perturbationequations.html)
- [MatthiasSCG/Mandelbrot-3D](https://github.com/MatthiasSCG/Mandelbrot-3D)
- [Mandelbulber2 source](https://github.com/buddhi1980/mandelbulber2)
- [Mandelbulb3D TypeDefinitions.pas](https://github.com/thargor6/mb3d/blob/master/TypeDefinitions.pas)
- [HPDZ: Magnet Deep 1](https://hpdz.net/Animations/MagnetDeep1.htm)
- [fractalforums: 10^100 zoom of Mandelbox (offline)](<https://www.fractalforums.com/movies-showcase-(rate-my-movie)/10100-zoom-of-mandelbox>)
- [fractalforums: DE accuracy for IFS fractals](https://www.fractalforums.com/programming/de-accuracy-for-ifs-fractals)
- [iq: Normals for an SDF](https://iquilezles.org/articles/normalsSDF/)
- [Keinert et al.: Enhanced Sphere Tracing](https://diglib.eg.org/items/8ea5fa60-fe2f-4fef-8fd0-3783cb3200f0/full)
- [Wikipedia: Floating origin](https://en.wikipedia.org/wiki/Floating_origin)
- [Godot: Emulating double precision on the GPU](https://godotengine.org/article/emulating-double-precision-gpu-render-large-worlds)
