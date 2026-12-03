# Energy lost on rough shiny surfaces (GGX multiple scattering)

Research, 2026-12-02. Written for Foldscape after step 30a, which sends the light caught between
the facets of a rough surface on evenly instead of using a published correction
([Surface](../features/surface.md), Decisions). The question was whether that shortcut is sound,
what the published corrections are, and what other renderers do. "The shortcut" and "the
developer" below mean step 30a's rule in `Foldscape/Shaders/Gloss.h` and its author. Nothing here
has been checked against Foldscape's code or rendered in it; the numbers marked [COMPUTED] are the
researchers' own, from throwaway scripts that were not kept. Section 8's recommendation was
built afterwards, in the variant that keeps the sampled facet's own Fresnel on the first
reflection; the values it gives are on the Surface page (Decisions).

## Bottom line

The per-sample shortcut is not too dark: for a direction-independent Fresnel F its total albedo is F·E + F²·(1 − E), which is algebraically the same total as Turquin's published F0 formula, and F² on the lost energy is an upper bound on the true colour, so it can only be too bright and too unsaturated. At the worst case (constant F = 0.4, alpha = 1, head-on) it gives 0.234 where the researchers' own random-walk reference gives 0.191 and the corrected Kulla-Conty colour term gives 0.182; by alpha = 0.5 every scheme is within 3% of the reference. A grey F = 0.4 metal at alpha = 1 really is about half as bright as a smooth one, so most of the darkness the developer sees is physical. The four measured single-scatter figures (0.31, 0.56, 0.82, 0.97) are confirmed to their printed digits, and alpha = 1 has an exact closed form, E(mu) = 1 − mu·ln(1 + 1/mu), that makes a clean unit test. The shortcut's structure (sample a facet, keep the mirror direction with share G2/G1, send the rest to a second lobe) is the only arrangement found in the notes that keeps the white per-sample weight at exactly 1; Turquin's scale reaches 1/E = 3.26 per sample at alpha = 1 head-on, and Kulla-Conty with VNDF-only sampling is unbounded. The true multiple-scattering lobe is specular-shaped, not Lambertian, but every source that compared the two calls the visible difference minor. The recommendation (an inference, section 8) is to keep the split and the cosine lobe and replace the second Fresnel multiply with the corrected Kulla-Conty series, which needs only a one-dimensional E_avg(alpha) and cannot disturb the white furnace.

**How to read the labels.** [SOURCE] = read from the cited publication or source file by the researchers. [COMPUTED] = the researchers' own numerical result (numpy scripts; VNDF quadrature, Monte Carlo, and their own implementation of the Heitz 2016 walk). [DERIVED] = the researchers' own algebra. [INFERRED] = a conclusion not stated by any source. [UNVERIFIED] = not confirmed from a primary source. [REPORT CHECK] = arithmetic done while writing this report. Notation: mu = cosine to the normal (mu_o fixed/view, mu_i sampled/light); alpha = GGX width = roughness²; E(mu) = single-scatter directional albedo with F = 1; E_avg = 2 · ∫0..1 E(mu) mu dmu; F_avg = 2 · ∫0..1 F(mu) mu dmu; w = G2/G1.

## 1. Three published families: an added lobe, a scale factor, and a random walk

### Kulla and Conty 2017: the added lobe, and the squared-versus-unsquared colour term

Kulla and Conty ("Revisiting Physically Based Shading at Imageworks", SIGGRAPH 2017 course, slides v2) define E(mu_o) = ∫0..2pi ∫0..1 f(mu_o, mu_i, phi) mu_i dmu_i dphi and add the lobe **f_ms(mu_o, mu_i) = (1 − E(mu_o)) (1 − E(mu_i)) / (pi (1 − E_avg))**, with E_avg = 2 ∫0..1 E(mu) mu dmu, attributed to Kelemen and Szirmay-Kalos 2001. Its directional albedo is exactly 1 − E(mu_o), it is reciprocal, and it assumes nothing about the BRDF. E is tabulated with F = 1 as a 32×32 table of 1 − E(mu, rough) plus a 32-entry E_avg table [SOURCE] ([Kulla & Conty 2017 slides v2](https://blog.selfshadow.com/publications/s2017-shading-course/imageworks/s2017_pbs_imageworks_slides_v2.pdf)).

The colour term is where sources disagree, and the answer to the stated question is **"partly"**. The body slide (slide 15) reads F_avg E_avg · Σ(k = 0..∞) F_avg^k (1 − E_avg)^k = **F_avg E_avg / (1 − F_avg (1 − E_avg))**, with F_avg to the first power. The appendix added after the talk (PDF page 138, credited to Stephen Hill) starts the sum at k = 1 and divides by 1 − E_avg, giving **F_avg² E_avg / (1 − F_avg (1 − E_avg))**. So the squared formula is a genuine Kulla-Conty formula, but it is the appendix version, not the one presented. The authors say the original "is too bright" against Heitz's reference and that the squared form "gives a much closer match"; they also say it makes conductors "slightly darker at high roughness than at low roughness". Either form is a plain multiplier on f_ms, and both equal 1 when F_avg = 1 [SOURCE, both slides read from rendered images] ([Kulla & Conty 2017 slides v2](https://blog.selfshadow.com/publications/s2017-shading-course/imageworks/s2017_pbs_imageworks_slides_v2.pdf)). Hill's own account matches: the original is lighter and less saturated than Heitz on copper, the corrected one slightly darker and more saturated [SOURCE, read through a summarising fetch] ([Hill, "A Multi-Faceted Exploration (Part 2)", 2018](https://blog.selfshadow.com/2018/06/04/multi-faceted-part-2/)). Secondary sources split on which is "the" Kulla-Conty term: Turquin's Eq. 7 quotes the unsquared form ([Turquin, "Practical multiple scattering compensation for microfacet models"](https://blog.selfshadow.com/publications/turquin/ms_comp_final.pdf)), while Filament and Dassault's Enterprise PBR quote the squared form ([Filament design doc](https://google.github.io/filament/Filament.md.html); [Enterprise PBR spec 2022x](https://dassaultsystemes-technology.github.io/EnterprisePBRShadingModel/spec-2022x.md.html)).

For ordinary Schlick (exponent 5, F90 = 1) the slides do not print F_avg; Fdez-Aguera's Eq. 11 gives **F_avg = F0 + (1 − F0)/21**, and Filament writes the same thing as (1 + 20 f0)/21 [SOURCE] ([Fdez-Aguera 2019, JCGT 8(1)](https://jcgt.org/published/0008/01/03/paper.pdf); [Filament design doc](https://google.github.io/filament/Filament.md.html)). The slides give no sampling routine or pdf for f_ms; they say only that importance sampling it matters "particularly at low to medium roughness values where the response is concentrated on the grazing angles" [SOURCE] ([Kulla & Conty 2017 slides v2](https://blog.selfshadow.com/publications/s2017-shading-course/imageworks/s2017_pbs_imageworks_slides_v2.pdf)).

### Turquin: a gain on the existing lobe

Turquin keeps the single-scatter lobe's shape and scales it: rho = rho_ss + F_ms · k_ms(w_o) · rho_ss with k_ms(w_o) = (1 − E_ss(w_o)) / E_ss(w_o), so with F = 1 the albedo is E_ss/E_ss = 1 by construction. His Fresnel options, in decreasing complexity, are Eq. 12: F_ms = E_avg / (1 − F_ss (1 − E_avg)); Eq. 13: F_ms = F_ss^(alpha·sqrt(alpha)); Eq. 14: F_ms = F_ss; Eq. 15: F_ms = F0, where F_ss is what Kulla-Conty call F_avg. The final formula (Eq. 16) is **rho(w_o, w_i) = (1 + F0 (1 − E_ss(w_o)) / E_ss(w_o)) · rho_ss(w_o, w_i)**. Only w_o enters, sampling and pdf are unchanged, and the method is not reciprocal. The report states no numeric error ("Comparisons in this report have been largely of a qualitative nature") and notes the Heitz reference looks "slightly more saturated at high roughnesses" [SOURCE] ([Turquin](https://blog.selfshadow.com/publications/turquin/ms_comp_final.pdf)). The PDF carries no date; "2019" is the commonly cited year and was not verified in the document [UNVERIFIED].

### Heitz, Hanika, d'Eon and Dachsbacher 2016: the random walk

The reference model treats the Smith microsurface as a volume with a sharp interface. A ray enters, samples a next height, scatters off a visible normal (VNDF sample, then mirror reflection weighted by Fresnel for a conductor), and repeats until it escapes; the sample weight is the product of Fresnel factors, so for a white conductor "the importance sampling technique is perfect". There is no closed-form evaluation: each evaluation runs another walk, and because the pdf cannot be estimated either, MIS uses the single-scatter pdf plus "a small diffuse contribution". The paper reports +19% render time in one scene and up to almost double in others, about 20% more image variance, and says the model "is unsuitable for real-time rendering" [SOURCE] ([Heitz et al. 2016, "Multiple-Scattering Microfacet BSDFs with the Smith Model"](https://jo.dreggn.org/home/2016_microfacets.pdf)). Turquin measured 7× (conductor) and 15× (dielectric transmission) slowdowns with the original Mitsuba implementation, and an average walk depth that rises from 1 to almost 2 as alpha goes from 0 to 1, fitted by 1 + alpha·sqrt(alpha) [SOURCE] ([Turquin](https://blog.selfshadow.com/publications/turquin/ms_comp_final.pdf)). The two cost figures are not contradictory; cost is scene-dependent [INFERRED].

GPU practicality: **no GPU port was found** (one search; absence of evidence only). The only related evidence is Wang et al. 2022 saying, as summarised from the arXiv text, that the Heitz method could not be implemented in their Unreal Engine 4 real-time test because of its complexity [UNVERIFIED beyond a tool summary] ([Wang, Jin, Fan, Yang, Holzschuch, Yan 2022](https://ar5iv.labs.arxiv.org/html/2109.14398)). For a GPU path tracer with next event estimation the awkward part is evaluation: every light sample needs its own data-dependent loop and extra random numbers [INFERRED]. One reconstructed formula should be re-read before coding: the next-height step was rebuilt from scrambled text as h' = C1⁻¹( C1(h) / (1 − U)^(1/Lambda) ) [UNVERIFIED transcription].

### Newer and real-time work

Fdez-Aguera 2019 (image-based lighting only) derives F_ms·E_ms = F_ss·E_ss · (1 − E_ss) F_avg / (1 − (1 − E_ss) F_avg), using the view-dependent E_ss in place of E_avg, and warns the diffused-energy assumption is poor "for narrow lights" [SOURCE] ([Fdez-Aguera 2019](https://jcgt.org/published/0008/01/03/paper.pdf)). Substituting averages into it reproduces the squared Kulla-Conty factor times (1 − E_avg), so Fdez-Aguera, Hill and the appendix agree and the unsquared slide form is the outlier [DERIVED]. Filament quotes the squared Kulla-Conty lobe and then ships f_r = f_ss · (1 + f0 (1/r − 1)), r being the F = 1 albedo in its DFG table, crediting Turquin via Lagarde and Golubev 2018; this is Turquin's Eq. 16 exactly [SOURCE] ([Filament design doc](https://google.github.io/filament/Filament.md.html)). Lagarde and Golubev's course notes themselves were not read [UNVERIFIED]. Hill's part 3 replaces the constant colour term with a view-dependent albedo precomputed from the Heitz model, f_ms = E_Fms(mu_o) (1 − E(mu_i)) / (pi (1 − E_avg)), with E_Fms(mu_o) = Σ w_i F0^i for Schlick; it is "barely distinguishable" from Heitz except at roughness 1, and not reciprocal [SOURCE via summarising fetch] ([Hill part 3, 2018](https://blog.selfshadow.com/2018/08/05/multi-faceted-part-3/)).

The 2022–2023 research papers are lower-variance successors to the random walk and remain stochastic. Bitterli and d'Eon 2022 give a position-free path integral that integrates heights out analytically ([arXiv 2205.00587](https://arxiv.org/abs/2205.00587)); Wang et al. 2022 report near noise-free results at 2–4 samples per pixel and a two-bounce real-time variant ([arXiv 2109.14398](https://ar5iv.labs.arxiv.org/html/2109.14398)); Cui et al. 2023 add a better-fitting MIS pdf ([arXiv 2302.03408](https://arxiv.org/abs/2302.03408)). Xie and Hanrahan 2018 and Lee et al. 2018 are analytic but use V-grooves, not Smith ([Xie & Hanrahan 2018](https://history.siggraph.org/?p=198056); [Lee et al. 2018](https://graphics.unizar.es/papers/Lee2018practical.pdf)). **All five were read at abstract or summary level only; no formulas, costs or errors from them are verified.**

## 2. Shipping renderers scale the lobe from a small table; none found adds the Kulla-Conty lobe

Among the renderers whose source or specification could be read, the Turquin-style gain on the single-scatter lobe is the dominant choice, and no verified current renderer in this set evaluates a separate Kulla-Conty lobe for direct lighting [INFERRED from the survey].

| Renderer / spec | What it does today | E from | Status |
|---|---|---|---|
| Blender Cycles | Since 4.0: gain 1 + Fms·(1 − E)/E on single-scatter GGX, Fms = Fss·E_avg / (1 − Fss (1 − E_avg)) | Tables: 1024-entry E (inferred 32×32, sqrt(alpha) × sqrt(mu)), 32-entry E_avg; built by Monte Carlo, 2^23 and 2^26 samples per entry | Read from source |
| pbrt-v4 | Nothing in the microfacet BxDFs; book says rough objects "may appear too dark" | — | Read from book and source |
| Mitsuba 3 | No compensation found in roughconductor, roughplastic, principled | — | Keyword search of source |
| Arnold | Not verified; a forum summary says "a tabulated energy compensation term" | Not found | [UNVERIFIED] page returned 403 |
| RenderMan | Not found in documentation reached | Not found | Not found |
| Filament | Gain 1 + f0·(1/dfg.y − 1) | DFG lookup texture, 128×128 desktop, 64×64 mobile, height-correlated Smith | Read from source |
| Unreal Engine | Energy-conservation switch exists; 32-resolution table; formula unread | Table (resolution 32) | Partly verified; formula [UNVERIFIED] |
| OpenPBR | "Should ideally" compensate; names Heitz, Kulla-Conty, Turquin; mandates none | Implementation's choice | Read from spec |
| MaterialX (GLSL) | Gain 1 + Fss·(1 − Ess)/Ess, Fss = average Fresnel | Analytic rational fit by default; table or 64-sample Monte Carlo selectable | Read from source |
| glTF Sample Renderer | Fdez-Aguera closed form on image-based lighting | DFG lookup | Read from source (IBL path only) |
| Falcor | No compensation found | — | Keyword search of source |
| Dassault Enterprise PBR | Kulla-Conty form with F_avg² E_avg / (1 − F_avg (1 − E_avg)) | Lookup tables | Read from spec |

**Cycles did change in 4.0.** The release notes state "The Multiscattering GGX implementation was replaced by an approximation based on 'Practical multiple scattering compensation for microfacet models' by Emmanuel Turquin", removing "the performance and noise disadvantage", while "the directional distribution is no longer theoretically ideal" ([Blender 4.0 Cycles release notes](https://developer.blender.org/docs/release_notes/4.0/cycles/)). The commit deleted the two multi-scatter files (759 and 250 lines) and argued that "having the exact correct directional distribution is not that important as long as the overall albedo is correct" ([commit 888bdc1419](https://github.com/blender/blender/commit/888bdc1419)). That the pre-4.0 code was specifically the Heitz 2016 walk is very likely but was not verified from the deleted file [UNVERIFIED]. The current code and its comment ("based on the appendix ... with one Fss cancelled out") are in [bsdf_microfacet.h](https://github.com/blender/cycles/blob/main/src/kernel/closure/bsdf_microfacet.h); table sizes are in [shader.tables](https://github.com/blender/cycles/blob/main/src/scene/shader.tables) and generation in [cycles_precompute.cpp](https://github.com/blender/cycles/blob/main/src/app/cycles_precompute.cpp).

**A disagreement inside the notes about Cycles.** One note file labels a column "Kulla-Conty original = Cycles = Turquin Eq. 12". The quoted Cycles code does not support the "= Cycles" part: total albedo is F·E + F·Fms·(1 − E) with Fms = F·E_avg/(1 − F (1 − E_avg)), which is the **squared (appendix)** form; for F = 0.4, alpha = 1, head-on it gives 0.182, not 0.271 [REPORT CHECK]. Turquin's Eq. 12, which lacks the extra F, does equal the unsquared form.

pbrt-v4's position is explicit: the conductor BxDF "only simulates a single interaction", and the further reading names Kulla-Conty and Turquin as the approximate fixes ([PBR 4ed, Roughness Using Microfacet Theory](https://pbr-book.org/4ed/Reflection_Models/Roughness_Using_Microfacet_Theory); [Further Reading](https://pbr-book.org/4ed/Reflection_Models/Further_Reading)). Filament's shader line and table build are in [surface_shading_lit.fs](https://github.com/google/filament/blob/main/shaders/src/surface_shading_lit.fs) and [CubemapIBL.cpp](https://github.com/google/filament/blob/main/libs/ibl/src/CubemapIBL.cpp). OpenPBR's wording is in the [OpenPBR specification](https://academysoftwarefoundation.github.io/OpenPBR/index.html); MaterialX's formula and its "Equations 14 and 16" comment are in [mx_microfacet_specular.glsl](https://github.com/AcademySoftwareFoundation/MaterialX/blob/main/libraries/pbrlib/genglsl/lib/mx_microfacet_specular.glsl) and the [MaterialX PBR spec](https://github.com/AcademySoftwareFoundation/MaterialX/blob/main/documents/Specification/MaterialX.PBRSpec.md).

**MaterialX and the 2026 change.** The notes record, from the repository's commit messages, a change dated 2026-06-02, "Improve Fresnel weighting in GGX energy compensation (#2958) ... tinting the recovered energy by the average Fresnel reflectance over the hemisphere rather than a single-direction Fresnel value" ([MaterialX PR 2958](https://github.com/AcademySoftwareFoundation/MaterialX/pull/2958)). The source read on 2026-12-02 does use the average Fresnel, which is consistent, but the date and wording of that pull request were not independently re-checked for this report [UNVERIFIED beyond the notes].

Unreal: Epic's settings page says the option reduces "the loss of energy (light) in the specular lobe of metals and glass materials" and "is only implemented with the Path Tracer" ([Epic rendering settings](https://dev.epicgames.com/documentation/en-us/unreal-engine/rendering-settings-in-the-unreal-engine-project-settings)), while a third-party cvar mirror for 5.4 describes a renderer-wide define and a table resolution of 32 ([cvar mirror](https://indxzero.github.io/ue544cvarwiki/articles/r.material.energyconservation)); these two disagree in scope and the shader file could not be fetched. RenderMan: Turquin's report says his method was implemented in "Isotropix Clarisse, Pixar RenderMan's RIS and the Mitsuba path tracer" ([Turquin](https://blog.selfshadow.com/publications/turquin/ms_comp_final.pdf)), but no RenderMan documentation confirming a method or parameter was reached, and the Mitsuba 3 plugins searched contain none ([roughconductor.cpp](https://github.com/mitsuba-renderer/mitsuba3/blob/master/src/bsdfs/roughconductor.cpp)).

## 3. Only two published fits target height-correlated Smith, and both cost a few percent

### The two usable fits

**Kulla-Conty slide 139** [SOURCE, read from the rendered slide] ([Kulla & Conty 2017 slides v2](https://blog.selfshadow.com/publications/s2017-shading-course/imageworks/s2017_pbs_imageworks_slides_v2.pdf)):

```
s(mu, r) = Sa*sqrt(mu) + Sb*r + Sc*r^2 + Sd*r^3 + Se*r^4
t(mu, r) = Ta*mu       + Tb*r + Tc*r^2 + Td*r^3 + Te*r^4
1 - E(mu, r) = s^6 * mu^(3/4) / (t^6 + mu^2)
1 - E_avg(r) = Aa*r^3 / (1 + Ab*r + Ac*r^2)

S = (-0.170718, 4.07985, -11.5295, 18.4961, -9.23618)
T = ( 0.0632331, 3.1434,  -7.47567, 13.0482, -7.0401)
A = ( 0.592665, -1.47034,  1.47196)
```

The slides state no error, only "You may observe slight energy gain and loss near grazing angles", and the authors "still favor the tabular representation". The slide does not define r. One note file left this open; the other settled it numerically: the fit matches the height-correlated values only with **r = sqrt(alpha)** (max error 0.015), and is off by up to 0.23 with r = alpha [COMPUTED].

**MaterialX `mx_ggx_dir_albedo_analytic`** [SOURCE] ([mx_microfacet_specular.glsl](https://github.com/AcademySoftwareFoundation/MaterialX/blob/main/libraries/pbrlib/genglsl/lib/mx_microfacet_specular.glsl)), with x = NdotV and y = **alpha** (not roughness):

```
r = (0.1003, 0.9345, 1.0, 1.0)
  + (-0.6303, -2.323, -1.765, 0.2281) * x
  + (9.748, 2.229, 8.263, 15.94) * y
  + (-2.038, -3.748, 11.53, -55.83) * x*y
  + (29.34, 1.424, 28.96, 13.08) * x^2
  + (-8.245, -0.7684, -7.507, 41.26) * y^2
  + (-26.44, 1.436, -36.11, 54.9) * x^2*y
  + (19.99, 0.2913, 15.86, 300.2) * x*y^2
  + (-5.448, 0.6286, 33.37, -285.1) * x^2*y^2
AB = clamp(r.xy / r.zw, 0, 1)
albedo = F0 * AB.x + F90 * AB.y        (F = 1 albedo: E = AB.x + AB.y)
```

It is a rational fit to MaterialX's own VNDF Monte Carlo data with height-correlated G2. Its stated error is "average ... 0.0011" with no domain or metric given ([commit d49d70ed3](https://github.com/AcademySoftwareFoundation/MaterialX/commit/d49d70ed3)); the researchers measured a mean of 0.0035 to 0.0060 depending on the grid, so **stated and measured error disagree** and the reason is unknown. The sum A + B is not clamped and reaches 1.0022 at alpha = 0.04, mu = 1 [COMPUTED]. MaterialX has no E_avg fit.

### Fits made for a different masking function

Karis's mobile fit ("Physically Based Shading on Mobile", 2014) approximates Unreal's own lookup table; for a white metal it collapses to 1 − 0.55·Roughness with no angular dependence at all [DERIVED from the code] ([archived post](https://web.archive.org/web/2020/https://www.unrealengine.com/en-US/blog/physically-based-shading-on-mobile)). That Unreal's table used Schlick-Smith with k = alpha/2 is the researchers' recollection, not re-read [UNVERIFIED]. Lazarov 2013 is a Blinn-Phong gloss fit, not GGX ([notes PDF](https://blog.selfshadow.com/publications/s2013-shading-course/lazarov/s2013_pbs_black_ops_2_notes.pdf)). Narkowicz 2014 fits GGX with a non-height-correlated Smith and a non-standard roughness remap; its code was obtained through a summariser, so the error figure below is indicative only ([post](https://knarkowicz.wordpress.com/2014/12/27/analytical-dfg-term-for-ibl/)). three.js used Karis's fit up to at least r150 and now reads a lookup texture ([r150 source](https://github.com/mrdoob/three.js/blob/r150/src/renderers/shaders/ShaderChunk/lights_physical_pars_fragment.glsl.js); [dev source](https://github.com/mrdoob/three.js/blob/dev/src/renderers/shaders/ShaderChunk/lights_physical_pars_fragment.glsl.js)).

Sforza and Pellacini (STAG 2022) publish a 19-coefficient degree-3 rational in r = sqrt(alpha) and mu for conductors, but their code uses **separable** Smith ([paper](https://diglib.eg.org/bitstream/handle/10.2312/stag20221258/081-088.pdf); [ggx.py](https://github.com/dsforza96/energy-preservation/blob/main/scripts/ggx.py)):

```
E(r, mu) = (a0 + a1 r + a2 mu + a3 r^2 + a4 r mu + a5 mu^2 + a6 r^3 + a7 r^2 mu + a8 r mu^2 + a9 mu^3)
         / (1 + a10 r + a11 mu + a12 r^2 + a13 r mu + a14 mu^2 + a15 r^3 + a16 r^2 mu + a17 r mu^2 + a18 mu^3)
a0..a18 = 1.0247217, -10.984229, 10.918318, 46.93353, -54.779343, 21.742077, -30.368898, 31.919222, -8.013965, -6.2407165,
          -10.218104, 10.955399, 44.08196, -55.33452, 21.437538, -23.744568, 33.265057, -7.9268975, -5.930959
```

The note files disagree on its stated error: one says the mean absolute error is reported only as a plot (Figure 3); the other quotes 3.868e-3 for the 19-coefficient fit and 1.178e-2 for an 11-coefficient degree-2 fit. Treat the quoted figures as needing a re-read of the paper.

### Measured error against the height-correlated values

[COMPUTED] Absolute error in E (F = 1):

| Fit (parameterisation used) | Masking it was made for | 7×8 grid of section 4: max / mean | Dense 50×50 (mu, alpha in 0.02..1): max / mean | Dense, mu ≥ 0.2: max / mean |
|---|---|---|---|---|
| Kulla-Conty slide 139 (r = sqrt(alpha)) | height-correlated | 0.0154 / 0.0038 | 0.0267 / 0.0029 | 0.0154 / 0.0026 |
| MaterialX rational (mu, alpha) | height-correlated | 0.0395 / 0.0060 | 0.0646 / 0.0047 | 0.0248 / 0.0035 |
| Kulla-Conty misread with r = alpha | — | 0.2323 / 0.0775 | 0.2366 / 0.0891 | 0.2366 / 0.1017 |
| Sforza-Pellacini conductors | separable | 0.2776 / 0.0391 | 0.3370 / 0.0319 | 0.1292 / 0.0156 |
| Exact separable E used instead of correlated | separable | 0.2633 / 0.0369 | 0.3197 / 0.0312 | 0.1201 / 0.0148 |
| Narkowicz polynomial (assuming alpha = (1 − gloss)^4) | non-correlated Smith | 0.2689 / 0.0432 | 0.3273 / 0.0344 | 0.1243 / 0.0179 |
| Karis mobile / three.js DFGApprox | Unreal lookup table | 0.3978 / 0.1407 | 0.4714 / 0.1226 | 0.1938 / 0.0976 |

Kulla-Conty's worst grid point is alpha = 1, mu = 1 (fit 0.3222 against 0.3069). MaterialX is within 0.008 head-on at every alpha and worst at grazing (+0.040 at alpha = 0.04, mu = 0.05; −0.024 at alpha = 1, mu = 0.05). Because the compensated brightness scales as 1/E, an error dE changes a white-furnace result by roughly dE/E: about 5% at Kulla-Conty's worst point [INFERRED]. The MaterialX fit evaluated at the section-4 grid (rows alpha = 0.04, 0.16, 0.25, 0.36, 0.5, 0.64, 0.81, 1.0; columns mu = 1, 0.9, 0.7, 0.5, 0.3, 0.1, 0.05) [COMPUTED]:

| alpha \ mu | 1.0 | 0.9 | 0.7 | 0.5 | 0.3 | 0.1 | 0.05 |
|---|---|---|---|---|---|---|---|
| 0.04 | 1.0022 | 1.0000 | 0.9968 | 0.9854 | 0.9853 | 0.9367 | 0.9304 |
| 0.16 | 0.9760 | 0.9654 | 0.9430 | 0.9210 | 0.9001 | 0.8982 | 0.9185 |
| 0.25 | 0.9187 | 0.9073 | 0.8838 | 0.8608 | 0.8453 | 0.8849 | 0.9198 |
| 0.36 | 0.8262 | 0.8166 | 0.7990 | 0.7865 | 0.7934 | 0.8752 | 0.9214 |
| 0.50 | 0.6908 | 0.6875 | 0.6864 | 0.6974 | 0.7380 | 0.8620 | 0.9190 |
| 0.64 | 0.5578 | 0.5630 | 0.5819 | 0.6176 | 0.6876 | 0.8431 | 0.9096 |
| 0.81 | 0.4206 | 0.4353 | 0.4753 | 0.5346 | 0.6290 | 0.8085 | 0.8849 |
| 1.00 | 0.3067 | 0.3287 | 0.3840 | 0.4587 | 0.5654 | 0.7456 | 0.8241 |

[COMPUTED] E_avg from each fit:

| | 0.04 | 0.16 | 0.25 | 0.36 | 0.50 | 0.64 | 0.81 | 1.00 |
|---|---|---|---|---|---|---|---|---|
| True, height-correlated | 0.9939 | 0.9404 | 0.8823 | 0.8029 | 0.7002 | 0.6042 | 0.5024 | 0.4091 |
| Kulla-Conty E_avg fit, r = sqrt(alpha) | 0.9938 | 0.9414 | 0.8829 | 0.8024 | 0.6991 | 0.6037 | 0.5028 | 0.4083 |
| MaterialX fit integrated over mu | 0.9926 | 0.9403 | 0.8834 | 0.8051 | 0.7015 | 0.6039 | 0.5024 | 0.4127 |
| True, separable | 0.9934 | 0.9392 | 0.8795 | 0.7971 | 0.6894 | 0.5873 | 0.4778 | 0.3766 |
| Sforza-Pellacini fit integrated | 0.9927 | 0.9414 | 0.8795 | 0.7936 | 0.6867 | 0.5901 | 0.4836 | 0.3684 |
| Karis fit integrated | 0.8900 | 0.7800 | 0.7250 | 0.6700 | 0.6111 | 0.5600 | 0.5050 | 0.4500 |

**The Kulla-Conty E_avg fit is within 0.0011 at all eight alphas.** The researchers also produced an unpublished polynomial of their own, 1 − E_avg ≈ −0.25839 r² + 2.08556 r³ − 1.23802 r⁴ with r = sqrt(alpha), max error 0.0017 [COMPUTED, unpublished]; it is no better than the Kulla-Conty fit. They did not produce an E(mu, alpha) fit that beats the published ones.

### A small table beats every fit

[COMPUTED] Bilinear table error (nodes uniform in the stated axis variable including both ends; tested at 45×45 points, mu and alpha in [0.01, 1]):

| Table | mu axis | alpha axis | max / mean, all points | max / mean, mu ≥ 0.1 |
|---|---|---|---|---|
| 16×16 | mu | alpha | 0.105 / 0.0018 | 0.0127 / 0.0009 |
| 16×16 | mu | sqrt(alpha) | 0.102 / 0.0016 | 0.0055 / 0.0007 |
| 16×16 | sqrt(mu) | alpha | 0.103 / 0.0010 | 0.0124 / 0.0008 |
| 16×16 | sqrt(mu) | sqrt(alpha) | **0.033 / 0.0007** | **0.0038 / 0.0006** |
| 32×32 | mu | alpha | 0.097 / 0.0005 | 0.0088 / 0.0002 |
| 32×32 | mu | sqrt(alpha) | 0.091 / 0.0004 | 0.0014 / 0.0002 |
| 32×32 | sqrt(mu) | alpha | 0.090 / 0.0003 | 0.0087 / 0.0002 |
| 32×32 | sqrt(mu) | sqrt(alpha) | **0.0036 / 0.0002** | **0.0011 / 0.0002** |

The large maxima sit in one corner (mu around 0.01–0.03, alpha below about 0.05). The sqrt(mu) × sqrt(alpha) layout that minimises error is the one Cycles uses ([bsdf_microfacet.h](https://github.com/blender/blender/blob/main/intern/cycles/kernel/closure/bsdf_microfacet.h)). A one-dimensional E_avg table with linear interpolation has max error 0.0031 (16 entries, axis alpha), **0.0013 (16 entries, axis sqrt(alpha))**, or 0.0005 (32 entries, axis sqrt(alpha)) [COMPUTED]. Texture quantisation was not modelled.

## 4. Test targets: an exact closed form at alpha = 1 and a full reference grid

### The developer's four figures are confirmed

Head-on, E = **0.3069, 0.5552, 0.8245, 0.9677** at alpha = 1, 0.64, 0.36, 0.16, against the measured 0.31, 0.56, 0.82, 0.97 [COMPUTED]. Three independent estimators (VNDF-warp quadrature at 1024², plain-NDF half-vector quadrature at 1536², 4-million-sample VNDF Monte Carlo) agree to about 3e-4, and the one-bounce exit fraction of the random walk matches E to 0.0006 in all 12 cases tried. No published numeric table for height-correlated GGX was found; the only published table is Sforza-Pellacini's separable one, which the researchers' separable values match to 0.00072 ([conductors.csv](https://github.com/dsforza96/energy-preservation/blob/main/resources/tables/conductors.csv)). Published statements agree in magnitude: "Close to 60% energy missing for rough = 1" ([Kulla & Conty 2017 slides v2](https://blog.selfshadow.com/publications/s2017-shading-course/imageworks/s2017_pbs_imageworks_slides_v2.pdf)) and "E_avg ≃ 0.4" at alpha ≃ 1 ([Turquin](https://blog.selfshadow.com/publications/turquin/ms_comp_final.pdf)).

A head-on test cannot tell the two masking functions apart, because they agree exactly at mu = 1. The decisive check is grazing: **E(0.1, alpha = 1) = 0.7602 height-correlated against 0.5579 separable** [COMPUTED].

### Closed forms at alpha = 1

[DERIVED by the researchers, confirmed numerically to 5 digits] With D = 1/pi and Lambda(mu) = (1/mu − 1)/2, G2 = 2 mu_o mu_i / (mu_o + mu_i), and:

- Height-correlated: **E(mu, 1) = 1 − mu · ln(1 + 1/mu)**. E(1) = 1 − ln 2 = 0.306853; E(0.5) = 0.450694; E(0.1) = 0.760210. **E_avg(1) = (4/3)(1 − ln 2) = 0.409137.**
- Separable: E(mu, 1) = 2 (1 − ln 2) / (1 + mu). E(1) = 0.306853; E(0.5) = 0.409137; E(0.1) = 0.557914.

### Reference tables

[COMPUTED] E(mu, alpha), **height-correlated** Smith, F = 1 (uncertainty about ±0.0003):

| alpha \ mu | 1.0 | 0.9 | 0.7 | 0.5 | 0.3 | 0.1 | 0.05 | E_avg |
|---|---|---|---|---|---|---|---|---|
| 0.04 | 0.9980 | 0.9979 | 0.9972 | 0.9953 | 0.9883 | 0.9289 | 0.8909 | 0.9939 |
| 0.16 | 0.9677 | 0.9636 | 0.9506 | 0.9264 | 0.8861 | 0.8883 | 0.9279 | 0.9404 |
| 0.25 | 0.9158 | 0.9074 | 0.8853 | 0.8573 | 0.8379 | 0.8916 | 0.9331 | 0.8823 |
| 0.36 | 0.8245 | 0.8146 | 0.7948 | 0.7821 | 0.7963 | 0.8824 | 0.9272 | 0.8029 |
| 0.50 | 0.6879 | 0.6840 | 0.6830 | 0.6983 | 0.7453 | 0.8601 | 0.9126 | 0.7002 |
| 0.64 | 0.5552 | 0.5612 | 0.5821 | 0.6212 | 0.6922 | 0.8331 | 0.8950 | 0.6042 |
| 0.81 | 0.4200 | 0.4356 | 0.4762 | 0.5353 | 0.6278 | 0.7985 | 0.8727 | 0.5024 |
| 1.00 | 0.3069 | 0.3275 | 0.3789 | 0.4507 | 0.5601 | 0.7602 | 0.8478 | 0.4091 |

At alpha = 0.04 the quadrature is slightly coarse; Monte Carlo gives 0.9983 at mu = 1 and 0.8911 at mu = 0.05. E is not monotonic in mu at mid roughness (alpha = 0.25 has its minimum near mu = 0.3).

[COMPUTED] E(mu, alpha), **separable** Smith G1·G1, for comparison:

| alpha \ mu | 1.0 | 0.9 | 0.7 | 0.5 | 0.3 | 0.1 | 0.05 | E_avg |
|---|---|---|---|---|---|---|---|---|
| 0.04 | 0.9980 | 0.9979 | 0.9972 | 0.9953 | 0.9883 | 0.9276 | 0.8838 | 0.9934 |
| 0.16 | 0.9677 | 0.9636 | 0.9505 | 0.9259 | 0.8832 | 0.8669 | 0.8882 | 0.9392 |
| 0.25 | 0.9158 | 0.9073 | 0.8848 | 0.8551 | 0.8298 | 0.8543 | 0.8746 | 0.8795 |
| 0.36 | 0.8245 | 0.8142 | 0.7930 | 0.7764 | 0.7793 | 0.8243 | 0.8436 | 0.7971 |
| 0.50 | 0.6879 | 0.6830 | 0.6785 | 0.6860 | 0.7142 | 0.7723 | 0.7923 | 0.6894 |
| 0.64 | 0.5552 | 0.5592 | 0.5740 | 0.6009 | 0.6448 | 0.7129 | 0.7347 | 0.5873 |
| 0.81 | 0.4200 | 0.4324 | 0.4633 | 0.5044 | 0.5603 | 0.6383 | 0.6626 | 0.4778 |
| 1.00 | 0.3069 | 0.3230 | 0.3610 | 0.4091 | 0.4721 | 0.5579 | 0.5845 | 0.3766 |

[COMPUTED] E_avg(alpha), height-correlated, alpha = 0.00 to 1.00 in steps of 0.02:

```
alpha 0.00-0.18: 1.0000 0.9986 0.9939 0.9881 0.9808 0.9721 0.9622 0.9519 0.9404 0.9284
alpha 0.20-0.38: 0.9158 0.9027 0.8892 0.8754 0.8612 0.8469 0.8323 0.8177 0.8029 0.7881
alpha 0.40-0.58: 0.7733 0.7586 0.7438 0.7292 0.7147 0.7002 0.6860 0.6719 0.6579 0.6442
alpha 0.60-0.78: 0.6306 0.6173 0.6042 0.5913 0.5787 0.5663 0.5541 0.5422 0.5305 0.5191
alpha 0.80-1.00: 0.5079 0.4969 0.4862 0.4758 0.4655 0.4556 0.4458 0.4363 0.4270 0.4180 0.4091
```

**Where the two note files differ.** A second, coarser set (400k-sample Monte Carlo, about 3 digits) gives E(1, alpha = 1) = 0.308 where the quadrature and the closed form give 0.3069, and E(0.1, alpha = 1) = 0.761 against 0.7602. The closed form settles it: 0.306853 and 0.760210. The coarser set is the only one with mu = 0.02:

| alpha | E_avg | E(1) | E(0.7) | E(0.5) | E(0.3) | E(0.1) | E(0.02) |
|---|---|---|---|---|---|---|---|
| 1.0 | 0.409 | 0.308 | 0.379 | 0.451 | 0.560 | 0.761 | 0.921 |
| 0.5 | 0.700 | 0.688 | 0.683 | 0.698 | 0.746 | 0.860 | 0.956 |
| 0.25 | 0.882 | 0.916 | 0.885 | 0.858 | 0.838 | 0.891 | 0.968 |

### Expected total albedo for a grey metal

Formulas: Kulla-Conty total = E_F(mu) + (1 − E(mu)) · F_ms, with E_F the Fresnel-weighted single-scatter albedo [DERIVED]; Turquin total = E_F(mu) · (1 + F_ms (1 − E)/E). Schlick F_avg = F0 + (1 − F0)/21 = 0.428571 for F0 = 0.4.

[COMPUTED] Total directional albedo, **constant F = 0.4** (any correct result is at most 0.4; walk error about ±0.0003):

| alpha | mu | E | Single scatter (F·E) | Random walk (reference) | Kulla-Conty corrected (F²) | Kulla-Conty original (no square) | Turquin F_ms = F0 = the shortcut |
|---|---|---|---|---|---|---|---|
| 1.0 | 1.0 | 0.3069 | 0.1227 | **0.1910** | 0.1822 | 0.2713 | 0.2336 |
| 1.0 | 0.5 | 0.4507 | 0.1803 | **0.2442** | 0.2274 | 0.2980 | 0.2682 |
| 1.0 | 0.1 | 0.7602 | 0.3041 | **0.3386** | 0.3246 | 0.3555 | 0.3425 |
| 0.64 | 1.0 | 0.5552 | 0.2221 | **0.2773** | 0.2732 | 0.3498 | 0.2932 |
| 0.64 | 0.1 | 0.8331 | 0.3332 | **0.3582** | 0.3524 | 0.3812 | 0.3599 |
| 0.5 | 1.0 | 0.6879 | 0.2751 | **0.3168** | 0.3149 | 0.3745 | 0.3251 |
| 0.5 | 0.5 | 0.6983 | 0.2793 | **0.3213** | 0.3177 | 0.3753 | 0.3276 |
| 0.5 | 0.1 | 0.8601 | 0.3440 | **0.3653** | 0.3619 | 0.3886 | 0.3664 |
| 0.25 | 1.0 | 0.9158 | 0.3663 | **0.3786** | 0.3788 | 0.3975 | 0.3798 |

[COMPUTED] Total directional albedo, **Schlick, F0 = 0.4, F90 = 1** (F_avg = 0.42857):

| alpha | mu | Single scatter | Random walk (reference) | Kulla-Conty (F_avg²) | Turquin, F_ms = F0 | Turquin, F_ms = F_avg (MaterialX's current form) |
|---|---|---|---|---|---|---|
| 1.0 | 1.0 | 0.1228 | **0.2028** | 0.1925 | 0.2337 | 0.2416 |
| 1.0 | 0.5 | 0.1821 | **0.2573** | 0.2373 | 0.2708 | 0.2772 |
| 1.0 | 0.1 | 0.3184 | **0.3606** | 0.3425 | 0.3586 | 0.3614 |
| 0.5 | 1.0 | 0.2752 | **0.3245** | 0.3212 | 0.3251 | 0.3287 |
| 0.5 | 0.5 | 0.2854 | **0.3405** | 0.3299 | 0.3347 | 0.3382 |
| 0.5 | 0.1 | 0.3809 | **0.4121** | 0.4015 | 0.4057 | 0.4074 |

The shortcut itself was computed only for constant F. Under Schlick it multiplies by the per-facet F twice, which is not the same as Turquin's F0 column; that case was **not computed**.

**Status of the reference column.** The random walk is the researchers' own numpy implementation of the Heitz 2016 algorithm, written from memory of the published method, 3 million rays per case. It is not a value quoted from the paper and was not checked against the authors' code or Mitsuba's plugin. Its validation: with F = 1 all energy leaves (1.00000), and the one-bounce exit fraction equals E within 0.0006. Exit fractions by bounce at alpha = 1, mu = 1 are 0.307, 0.322, 0.212, 0.103, 0.039, 0.013; at alpha = 0.5, mu = 1 they are 0.688, 0.233, 0.064, 0.013, 0.002 [COMPUTED]. The ordering it produces (corrected Kulla-Conty slightly dark, Turquin slightly bright) matches both published qualitative statements, which is supporting evidence, not proof. No numeric multiple-scattering albedo from the Heitz paper itself was found.

A second note file, which did not run a walk, tabulated the same schemes for more colours at alpha = 1 head-on [COMPUTED, using E = 0.308, E_avg = 0.409]. Its last column is labelled as in the notes; see section 2 for why "Cycles" does not belong there.

| F | Single scatter | Shortcut = Turquin F0 | Kulla-Conty corrected | Kulla-Conty original = Turquin Eq. 12 (notes add "= Cycles") |
|---|---|---|---|---|
| 0.4 | 0.123 | 0.234 | 0.182 | 0.271 |
| 0.8 | 0.246 | 0.689 | 0.590 | 0.676 |
| 0.95 | 0.292 | 0.917 | 0.875 | 0.906 |
| gold-like (1.0, 0.78, 0.34) | (0.31, 0.24, 0.11) | (1.00, 0.66, 0.19) | (1.00, 0.56, 0.15) | (1.00, 0.65, 0.23) |
| saturated (0.9, 0.2, 0.1) | (0.28, 0.06, 0.03) | (0.84, 0.089, 0.038) | (0.77, 0.074, 0.034) | (0.82, 0.126, 0.061) |

## 5. The shortcut is Kelemen's lobe estimated per sample, and it errs bright

### Whether it is a known technique

The deterministic version is the mainstream idea. Kelemen and Szirmay-Kalos 2001 split reflection into "a specular component representing single reflections and a matte component accounting for multiple reflections", with a proportion that "varies with the viewing angle" ([Eurographics DL record](https://diglib.eg.org/handle/10.2312/egs20011003)); Kulla-Conty distil it into f_ms. Averaged over samples, the shortcut's specular share is E(mu_o) and its cosine lobe carries 1 − E(mu_o), so its BSDF is **f_ss + C · (1 − E(mu_o)) / pi**: Kulla-Conty's lobe with the factor (1 − E(mu_i)) / (1 − E_avg) replaced by 1, and with 1 − E(mu_o) estimated per sample instead of read from a table [DERIVED]. It is also a Heitz random walk cut off after one bounce, which explains both the exact white weight and the two approximations (exit direction, number of Fresnel multiplies) [DERIVED]. **No publication of the per-sample stochastic split was found**; Kelemen's full text was not obtained, so his own sampling scheme is unverified.

### The "too dark" suspicion is wrong

**The shortcut is not too dark. In total albedo it equals Turquin's F0 form, and against the random-walk reference it is, if anything, too bright.** Three independent arguments support this.

First, for constant F, Turquin's Eq. 16 gives F·E·(1 + F (1 − E)/E) = F·E + F²·(1 − E), exactly the shortcut's albedo; only the lobe shape differs [DERIVED]. Second, every multiple-scattering path has at least two reflections, so the true colour Σ(k ≥ 2) e_k F^k is at most F²·(1 − E): the shortcut assumes all lost energy leaves after exactly two reflections and so sits on the upper bound [DERIVED]. Third, the numbers: at constant F = 0.4, alpha = 1, head-on, the shortcut gives **0.2336 against a reference of 0.1910, about 22% too bright**; corrected Kulla-Conty gives 0.1822, about 5% too dark; the original unsquared Kulla-Conty gives 0.2713, about 42% too bright [COMPUTED; percentages REPORT CHECK]. The walk shows why: at alpha = 1 head-on, 54% of the multiply-scattered energy took three or more bounces. At alpha = 0.5 head-on the shortcut is 0.3251 against 0.3168, under 3% high.

The developer's "about 0.23" is therefore the formula working as designed, and the darkness is mostly physical: a grey F = 0.4 metal at alpha = 1 reflects about 0.19–0.20 head-on against 0.4 when smooth. Published statements agree in direction: Turquin says the reference looks "slightly more saturated at high roughnesses, even with us using F_ms of Eq. 15" ([Turquin](https://blog.selfshadow.com/publications/turquin/ms_comp_final.pdf)), and Heitz says multiple scattering "saturates the color of the reflected radiance" ([Heitz et al. 2016](https://jo.dreggn.org/home/2016_microfacets.pdf)). One note file, lacking a walk, could only bracket the truth between 0.18 and 0.23; the other file's walk places it at 0.191, inside that bracket.

### Drawbacks

The shortcut is not reciprocal, like Turquin's method and Hill's tabulated variant; the sources treat that as a concern only for bidirectional transport ([Turquin](https://blog.selfshadow.com/publications/turquin/ms_comp_final.pdf); [OpenPBR specification](https://academysoftwarefoundation.github.io/OpenPBR/index.html)). Its colour is too bright and too unsaturated at high roughness, as above. Its lobe has the wrong shape. Its next-event term is unbiased but noisier, and its MIS weights need care (section 8).

### Lambertian or specular-shaped

Sources agree the true Smith lobe is specular-shaped. Turquin: secondary lobes "do not look diffuse but rather like scaled-down versions of the primary one"; Heitz: the azimuthally invariant lobe is one "which our ground-truth simulation shows to be inaccurate"; Lee et al.: Smith multiple scattering "results into a blurred version of the single scattering lobe" ([Turquin](https://blog.selfshadow.com/publications/turquin/ms_comp_final.pdf); [Heitz et al. 2016](https://jo.dreggn.org/home/2016_microfacets.pdf); [Lee et al. 2018](https://graphics.unizar.es/papers/Lee2018practical.pdf)). Kulla-Conty chose a diffuse-like lobe for reciprocity, not accuracy. The practical verdicts are mild: Hill sees "only a minor visual difference" at roughness 1, and Turquin found the difference from Heitz "minimal" ([Hill part 2](https://blog.selfshadow.com/2018/06/04/multi-faceted-part-2/)). Fdez-Aguera names where the diffuse assumption fails: "narrow lights where most energy comes from a single direction" ([Fdez-Aguera 2019](http://jcgt.org/published/0008/01/03/)).

The error is largest where the specular lobe is narrow (mid roughness, grazing view, small lights), but the energy at stake there is small: 1 − E is at most about 0.16 at alpha = 0.25 and about 0.3 at alpha = 0.5, against 0.69 at alpha = 1 head-on, where the specular lobe is itself very broad [INFERRED from COMPUTED values]. **No source gives a numeric lobe-shape error**, and the Heitz figure usually cited for shape is a grazing, strongly anisotropic Beckmann case; its per-order energies were read from garbled text, the two note files extracted different numbers, and they are not used here.

## 6. Scaled lobes pass the white furnace only on average; weights reach 3.26

With Turquin's gain and VNDF sampling the bounce weight is F · (G2/G1) · (1 + F0 (1 − E)/E). For white this is (G2/G1) / E(mu_o). Height-correlated G2/G1 = (1 + Lambda_o) / (1 + Lambda_o + Lambda_i) reaches 1 when the sampled direction lies along the normal, so the maximum is exactly **1/E(mu_o)** at any view angle [DERIVED]. At alpha = 1 head-on that is 1/(1 − ln 2) = 3.26 from the closed form [REPORT CHECK]; the notes print 3.25 from the coarser E = 0.308. The weight is bounded, so it adds variance, not fireflies.

[COMPUTED] White, Turquin gain with VNDF sampling (mean weight is 1 in every row):

| alpha | mu_o | Max weight 1/E | Samples > 1 | Samples > 2 | Below surface (weight 0) | Variance of weight |
|---|---|---|---|---|---|---|
| 1.0 | 1.0 | 3.25 | 41% | 28% | 50% | 1.41 |
| 1.0 | 0.5 | 2.22 | 52% | 16% | 33% | 0.73 |
| 1.0 | 0.1 | 1.31 | 71% | 0 | 9% | 0.16 |
| 1.0 | 0.02 | 1.09 | 80% | 0 | 2% | 0.04 |
| 0.5 | 1.0 | 1.45 | 69% | 0 | 20% | 0.32 |
| 0.25 | 1.0 | 1.09 | 88% | 0 | 6% | 0.07 |
| 0.25 | 0.3 | 1.19 | 77% | 0 | 7% | 0.11 |

The excess is worst head-on at alpha = 1 and fades toward grazing. For a coloured metal with F = F0 = 0.4 at alpha = 1 head-on the maximum is 0.4 · (1 + 0.4 · 2.25) = 0.76, below 1. Cycles applies the scale to the sampled weight without clamping ([bsdf_microfacet.h](https://projects.blender.org/blender/blender/src/branch/main/intern/cycles/kernel/closure/bsdf_microfacet.h)).

With Kulla-Conty and VNDF-only sampling the weight is G2/G1 + f_ms · cos / pdf_vndf; f_ms is non-zero over the whole hemisphere while pdf_vndf falls toward zero away from the specular lobe at low roughness, so the weight is **unbounded**: a real firefly risk [DERIVED]. With a lobe chosen up front (specular with probability E(mu_o), compensation lobe otherwise) the specular weight is again (G2/G1)/E(mu_o), up to 3.26, and a cosine-sampled Kulla-Conty lobe has weight (1 − E(mu_i)) / (1 − E_avg): 1.17 at alpha = 1 (mu_i = 1), 1.06 maximum at alpha = 0.5, 1.38 maximum at alpha = 0.25 [DERIVED and COMPUTED]. One-sample MIS over the two lobes blends between (G2/G1)/E(mu_o) and 1 and still exceeds 1 inside the specular lobe [DERIVED]. **No published discussion of weights above 1 from energy compensation was found.**

How renderers test: validation in the literature is almost entirely visual, a white furnace image in which the object should vanish. Heitz: "the object disappears if the albedo is one"; Kulla-Conty and Lee et al. show furnace images; Sforza-Pellacini validate "via the furnace test"; the Cycles commit says all tested cases "pass the white furnace test" ([Heitz et al. 2016](https://jo.dreggn.org/home/2016_microfacets.pdf); [Sforza & Pellacini 2022](https://diglib.eg.org/bitstream/handle/10.2312/stag20221258/081-088.pdf); [commit 888bdc1419](https://github.com/blender/blender/commit/888bdc1419)). **No source states a pass tolerance or sample count**, and Turquin gives no residual percentage; his exactness is algebraic. A strict "every sample weighs exactly 1" test is stronger than anything these sources report [INFERRED].

Ways to keep the weight at or below 1: a selection probability fixed before the direction is known cannot follow G2/G1 across the lobe, so no up-front lobe choice achieves it. The shortcut's own order does: sample the facet by VNDF, keep the mirror direction with probability G2/G1, otherwise draw from the compensation lobe. The density of kept directions is pdf_vndf · G2/G1 = f_ss · cos exactly and the remainder has mass 1 − E(mu_o) exactly, so for white the sampling density equals f · cos and the weight is exactly 1. This holds for a cosine lobe and equally for Kulla-Conty's lobe if the second draw uses the exact pdf (1 − E(mu_i)) mu_i / (pi (1 − E_avg)), which needs a table or rejection sampling. The second-draw weight can be any colour factor at most 1 without disturbing white [all DERIVED; no publication found].

## 7. Diffuse bases get one minus the specular albedo, and nothing fades specular into Lambert

The accepted weighting in the film-style models is "albedo scaling": weight the base by one minus the coat's directional albedo at the view direction, (1 − E_spec(mu_o)), not by (1 − F(mu)). OpenPBR writes f_layer(w_i, w_o) = f_coat(w_i, w_o) + (1 − E_coat(w_o)) · f_sub(w_i, w_o), labels it non-reciprocal, and for the glossy-diffuse base gives f ≈ f_dielectric + (1 − E_dielectric(w_o)) · f_diffuse; the reciprocal alternative it names is f_dielectric + N · (1 − E_dielectric(w_i)) (1 − E_dielectric(w_o)) · f_diffuse with a tabulated normalisation N ([OpenPBR specification](https://academysoftwarefoundation.github.io/OpenPBR/index.html)). MaterialX's dielectric sets throughput = 1 − dirAlbedo · weight with dirAlbedo = E_F(NdotV) · comp, so the base weight uses the **compensated** specular albedo, depends on the view direction only, and omits the tint ([mx_dielectric_bsdf.glsl](https://github.com/AcademySoftwareFoundation/MaterialX/blob/main/libraries/pbrlib/genglsl/mx_dielectric_bsdf.glsl)). Autodesk Standard Surface weights by 1 − reflectance(brdf) and says the combination "is *not*" reciprocal ([Standard Surface spec](https://github.com/Autodesk/standard-surface/blob/master/index.html)). Cycles' Principled BSDF uses clamp(weight − layer_albedo, 0, weight), with the albedo from a 32³ table (inferred from the array length) over roughness, sqrt(mu) and index of refraction ([closure.h](https://github.com/blender/cycles/blob/main/src/kernel/svm/closure.h); [bsdf_util.h](https://github.com/blender/cycles/blob/main/src/kernel/closure/bsdf_util.h)). Mitsuba 3's roughplastic is the reciprocal form in practice: t_i · t_o / (1 − internal_reflectance) with tabulated transmittance ([roughplastic.cpp](https://github.com/mitsuba-renderer/mitsuba3/blob/master/src/bsdfs/roughplastic.cpp)). Filament adds diffuse and specular with no such weighting and flags it as an open item ([Filament design doc](https://google.github.io/filament/Filament.md.html)).

Kulla-Conty themselves tabulate the albedo of the whole specular (f + f_ms, Fresnel included) over (mu, roughness, index of refraction) in a 16³ table and "modulate diffuse by the energy compensation curves"; the exact diffuse formula is not on the slide. For coats over an arbitrary base they use min{(1 − E(mu_o)), (1 − E(mu_i))} · f_s, "still reciprocal and less darkening" ([Kulla & Conty 2017 slides v2](https://blog.selfshadow.com/publications/s2017-shading-course/imageworks/s2017_pbs_imageworks_slides_v2.pdf)). One note file reports these slides as read; the other says it could not read them. The statements here come from the file that did.

**No model was found that fades the specular out at roughness 1** so that a fully rough dielectric equals plain Lambert: not OpenPBR, MaterialX, Standard Surface, or Cycles, whose Principled code allocates the specular lobe with no roughness-dependent weight ([closure.h](https://github.com/blender/cycles/blob/main/src/kernel/svm/closure.h)). OpenPBR instead defines the base colour C by E_diffuse = (1 − E_spec) · C, so that "a white C passes the furnace test" ([OpenPBR specification](https://academysoftwarefoundation.github.io/OpenPBR/index.html)). The total is E_spec + (1 − E_spec) · C: exactly 1 for white, and above plain Lambert's C by E_spec · (1 − C) for a coloured base, a few percent for a 4% dielectric [INFERRED]. No specification says in words that this difference is accepted; the conclusion rests on the formulas and the absence of a fade. Disney's 2012/2015 notes were not opened.

For the developer's dielectric, the per-sample diffuse share is 1 − F·w, whose mean is 1 − E_F(mu_o). That is the one-sided albedo-scaling form with the uncompensated specular albedo, and it gives E_F + (1 − E_F) · C, the OpenPBR total with white still exact [INFERRED while writing this report from the developer's description; not computed in the notes].

## 8. Recommendation: keep the per-sample split and the cosine lobe, replace the colour

**Everything in this section is a recommendation or inference from the findings above, not a sourced fact.** No source describes this combination, and it was not tested numerically by the researchers.

### The choice

Keep the shortcut's structure and change only the colour of the second lobe, from a second multiply by F to the corrected Kulla-Conty series. The reasoning runs through the stated priorities. A strict per-sample white furnace rules out Turquin's gain (weights up to 3.26) and Kulla-Conty with conventional sampling (up to 3.26, or unbounded with VNDF only); only the facet-first split gives exactly 1. The split leaves the second-lobe colour free provided it is at most 1 and equals 1 for white, and the corrected series F_ms = F_avg² · E_avg / (1 − F_avg (1 − E_avg)) meets both. In expectation it reproduces the "Kulla-Conty corrected" columns of section 4 exactly, because the mean of the lost share is 1 − E(mu_o): about 5% dark at the worst case, against the current 22% bright for constant F = 0.4 (15% for Turquin's F0 form under Schlick, the nearest computed proxy). It needs only E_avg(alpha), a one-dimensional function, so no two-dimensional table of E is required at all. And an error in E_avg changes only the tint, never the white furnace, because F_ms = E_avg/E_avg = 1 at F_avg = 1 whatever E_avg is.

The cosine lobe stays. Changing its shape to Kulla-Conty's would need E(mu_i) and either cosine sampling with weights up to 1.38 or an exact-sampling table; changing it to the specular shape is Turquin's method and its weights. The sources that compared shapes call the difference minor, so the shape error is the accepted cost of the exact furnace.

Known residuals: the result is slightly too dark and too saturated at alpha near 1 (0.182 against 0.191 for constant F = 0.4; 0.1925 against 0.2028 with Schlick), and under Schlick at grazing every closed-form scheme sits a little below the reference (alpha = 0.5, mu = 0.1: 0.4015 against 0.4121). Closing that gap needs Hill's Heitz-derived table, which means building a random walk to bake it.

### Inputs

```
F_avg = F0 + (1 - F0) / 21                        (Schlick, exponent 5, F90 = 1; per colour channel)

E_avg(alpha), either
  fit:    r = sqrt(alpha)
          E_avg = 1 - 0.592665 r^3 / (1 - 1.47034 r + 1.47196 r^2)        (within 0.0011)
  table:  16 floats, uniform in sqrt(alpha), linear interpolation          (within 0.0013)
          baked by the renderer's own estimator:
            E(mu, alpha) = mean over VNDF samples of G2/G1 (0 if the reflected ray is below the surface)
            E_avg(alpha) = 2 * integral_0^1 E(mu, alpha) mu dmu
          check: E_avg(1) = (4/3)(1 - ln 2) = 0.409137; E(mu, 1) = 1 - mu ln(1 + 1/mu)

F_ms = F_avg^2 * E_avg / (1 - F_avg * (1 - E_avg))       (per channel; equals 1 when F0 = 1)
```

### Bounce

```
h      = VNDF sample (spherical caps) for view direction wo
wr     = reflect(-wo, h)
w      = (wr below surface) ? 0 : G2(wo, wr) / G1(wo)
F      = Schlick(F0, dot(wo, h))

metal:
  with probability w:      direction = wr,                weight = F,     pdf_for_MIS = pdf_vndf(wr)
  otherwise:               direction = cosine-weighted,   weight = F_ms,  pdf_for_MIS = cos / pi
  (white: both weights are 1)

dielectric over diffuse:
  specular with probability F_lum * w (or split by throughput): direction = wr, weight F / F_lum
  everything else (1 - F*w in expectation) enters the diffuse base as today
```

Splitting the throughput deterministically into w and 1 − w has the same expectation as the random choice. A variant that keeps one per-facet Fresnel on the lost share, weight = F · F_avg · E_avg / (1 − F_avg (1 − E_avg)), also keeps white at 1 but its expected albedo was not computed.

### Next event estimation

```
for light direction wl with cosine cl:
  specular part = F(wo, wl) * D * G2 / (4 * cos_o * cos_l) * cl          (ordinary single-scatter evaluation)
  lost-share part = X * F_ms * cl / pi                                    X = 1 - w from this hit's VNDF sample
  radiance += Le * ( specular part * mis(p_light, pdf_vndf(wl))
                   + lost-share part * mis(p_light, cl / pi) )
```

X is an unbiased estimate of 1 − E(mu_o) as long as it does not depend on the light sample; reusing the bounce's own VNDF sample is fine because the two terms are added, not multiplied. The cost is variance in this term of at most E·(1 − E), about 0.21 at alpha = 1 head-on, vanishing as alpha falls.

### The MIS caution

The true density of the combined bounce sampling is pdf_vndf · G2/G1 + (1 − E(mu_o)) · cos/pi, which contains E(mu_o). MIS stays unbiased with any positive stand-in as long as the light-sample weight and the bounce-hits-light weight for the same direction come from the same function and sum to 1. **Never put the per-sample X inside the balance or power heuristic**: the heuristic is non-linear in the pdf, so a random pdf estimate biases the result. The pseudo-code above avoids this by treating the two parts as separate techniques, VNDF pdf for the specular branch and cosine pdf for the lost-share branch, matched on both the light-sample and the emitter-hit sides. This reasoning was not tested numerically.

### If the exact per-sample furnace is ever relaxed

The mainstream alternative is Turquin's gain on both the bounce weight and the light evaluation, gain = 1 + F_s · (1 − E(mu_o)) / E(mu_o), with pdfs and MIS untouched. It gives the specular-shaped lobe, needs E(mu_o) from a 16×16 table indexed by sqrt(mu) and sqrt(alpha) (max error 0.0038 for mu ≥ 0.1, up to 0.033 in the extreme grazing near-mirror corner), passes the white furnace only on average, and with F_s = F0 is exactly as bright as today's shortcut.

## Facts most likely to change a design decision

1. **The shortcut is too bright, not too dark.** Its total albedo is Turquin's F0 form, F² is an upper bound on the lost energy's colour, and at constant F = 0.4, alpha = 1, head-on it gives 0.234 against a random-walk reference of 0.191 (researchers' own computation). The physically correct rough grey metal is about half as bright as the smooth one.
2. **Only the facet-first split keeps white at exactly 1 per sample.** Turquin's gain reaches 1/E = 3.26 at alpha = 1 head-on (variance 1.41), and Kulla-Conty with VNDF-only sampling is unbounded. Adopting either published method as normally sampled gives up the strict per-pixel furnace test.
3. **The colour can be fixed with one 1-D function and no risk to the furnace.** The corrected (appendix, squared) Kulla-Conty series needs only E_avg(alpha), available as a published fit within 0.0011 or a 16-entry table within 0.0013, and it equals 1 for white whatever E_avg is. The squared form is the appendix version; the slide as presented is unsquared and about 42% too bright at the worst case.
4. **Test at grazing angles and against the closed form.** E(mu, 1) = 1 − mu·ln(1 + 1/mu) is exact for height-correlated Smith, and separable and height-correlated masking agree at mu = 1 but differ by 0.20 at mu = 0.1 (0.7602 against 0.5579). Any borrowed fit made for another masking function (Karis, Narkowicz, Sforza-Pellacini) is wrong by 0.1 to 0.47 at grazing.
