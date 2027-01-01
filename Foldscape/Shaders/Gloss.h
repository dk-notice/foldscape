// A surface with a shine (step 30a): how it reflects when Roughness is below 1 or Metal above 0.
// The matte surface (Roughness 1, Metal 0) without a coat never comes here: PathTracer.h keeps
// its older code.
//
// The model is the usual "metal / roughness" one (Disney's principled BRDF, 2012; glTF; Blender):
//   - The surface is made of mirror facets too small to see, tilted at random. Roughness says
//     how much they tilt: their spread is the GGX distribution (Walter et al., "Microfacet
//     Models for Refraction through Rough Surfaces", 2007) with α = roughness².
//   - A facet reflects the share of light Fresnel's law gives (Schlick's approximation, 1994):
//     4 % head on for a non-metal, the surface colour for a metal, and everything at a grazing
//     angle for both.
//   - What a non-metal's facet doesn't reflect goes into the material and comes back out as the
//     matte colour. A metal absorbs it.
//
//   - On a rough surface some mirrored light can't get out: another facet is in the way. The
//     plain model drops it, which darkens rough surfaces (a white metal at Roughness 1 would
//     reflect a third of the light, seen head on). Here it goes on bouncing between facets,
//     each one mirroring it or taking it into the matte layer, until it gets out (`caught()`),
//     and is sent out evenly in all directions, as such light roughly is. (The per-sample
//     split is our own. The published fixes, Kulla and Conty 2017 and Turquin 2019, need a
//     table of the lost share and scale the highlight up by it, so single samples carry more
//     light than they received. Compared in docs/research/rough-metal-energy.md.)
//
// Each sample picks one facet the camera side can see (`glossAt`), and that one facet decides
// the bounce, how much is left for the matte layer and how much is caught between facets. So
// a path never carries more light on than it received, and a white surface carries on exactly
// what it received, whatever the sliders say (GlossTests and FurnaceTests hold this).
//
// Like the marcher, this knows nothing about the formula: it gets a normal and a colour.

#ifndef Gloss_h
#define Gloss_h

#include <metal_stdlib>
#include "SharedTypes.h"
#include "Random.h"
using namespace metal;

// A non-metal's mirror reflection seen head on: 4 %, as for glass, water and most plastics and
// stone (an index of refraction of 1.5).
constant float nonMetalReflectance = 0.04;

// A non-metal's shine fades out between this Roughness and 1, where the surface is chalk: no
// shine at all, exactly the matte surface. Without the fade the picture jumped as the slider
// left 1: a full shine there reflects about a tenth more light off a mid-coloured surface than
// chalk does (measured: the reference scene 8 % brighter at Roughness 0.99).
constant float shineFadeStart = 0.7;

// The smallest α a bounce uses: a mirror to the eye, and the maths stays finite.
constant float smallestAlpha = 0.001;

// The smallest α a light's highlight uses. A light is found by aiming at it (next event
// estimation), which works only while the highlight is wider than the light looks: a sharper one
// would be a few blinding pixels that never settle. So a polished surface mirrors the sky and
// the shape sharply, and shows the sun as a small soft highlight. (The usual way for point
// lights in real-time renderers; a bounce ray can't find the sun instead, because the sky it
// sees has no sun in it: PathTracer.h, sky().)
constant float smallestLightAlpha = 0.03;

// How wide a light's highlight is at least, once the path has left a matte surface: α of this
// much (Roughness √ of it), scaled by how blurred the path already is (PathTracer.h, `blur`).
// A matte bounce lands anywhere, so only by chance in the narrow spot from which a shiny
// surface mirrors the sun to it, and then with all that spot's brightness in one sample: bright
// speckles that take thousands of samples to average out (step 31a measured it). Widening the
// highlight there spreads the same light over many samples. What it costs: the patch of
// sunlight a shiny surface throws onto a matte one is blurred. What the camera sees directly,
// and in a mirror, keeps its own sharpness. (Blender's "Filter Glossy"; Jendersie and Grosch,
// "Microfacet Model Regularization for Robust Light Transport", 2019.)
constant float highlightAlphaAfterMatte = 0.4;

static inline bool hasGloss(constant MaterialUniforms& material)
{
    return material.roughness < 1.0 || material.metal > 0.0;
}

// The shine at one surface point, for one sample.
struct Gloss {
    float3 normal;
    float3 view;      // towards where the ray came from; kept just above the surface
    float alpha;      // the facets' spread, for bounces
    float lightAlpha; // the same for lights' highlights, never below smallestLightAlpha
    float metal;
    float shine;      // how much of a non-metal's mirror reflection is left, 0…1 (shineFadeStart)
    float3 colour;    // the surface colour
    float3 mirrorDirection;  // where this sample's facet mirrors the view to
    float3 mirrored;  // the share of light that leaves that way, per channel
    float3 matte;     // the share that leaves evenly in all directions: out of the matte layer,
                      // or after being caught between facets
};

// Schlick's Fresnel: `headOn` at cos 1, rising to 1 at a grazing angle.
static float3 fresnel(float3 headOn, float cosine)
{
    float f = 1.0 - saturate(cosine);
    float f2 = f * f;
    return headOn + (1.0 - headOn) * (f2 * f2 * f);
}

// The mirror share for a facet seen at `cosine`, and (out) what a non-metal sends on to its
// matte layer. Metal blends the two materials, not their numbers: a half-metal reflects as the
// average of a metal and a non-metal, so white stays white at every Metal value.
static float3 mirrorShare(float3 colour, float metal, float shine, float cosine, thread float3& matte)
{
    float nonMetal = shine * fresnel(nonMetalReflectance, cosine).x;
    matte = (1.0 - metal) * (1.0 - nonMetal) * colour;
    return mix(float3(nonMetal), fresnel(colour, cosine), metal);
}

// The share of the light caught between facets that gets out in the end, per channel, after
// its first reflection. At each further facet it is mirrored (`mirrorAverage` of it, the mirror
// share averaged over all angles) or taken into the matte layer (`matteAverage`, which then
// leaves as the matte colour); mirrored light gets out with chance `escape` or meets another
// facet. Summing that series:
//     (matte + mirror · escape) / (1 − mirror · (1 − escape))
// For a metal (no matte) this is the colour term in the appendix of Kulla and Conty's 2017
// course notes (credited to Stephen Hill), less the first reflection, which glossAt() applies
// with the sampled facet's own share. For white (mirror + matte = 1) it is exactly 1.
// `escape` is their fit of GGX's average single-bounce albedo E_avg, with r = √α = Roughness
// (within 0.0011 of computed values: docs/research/rough-metal-energy.md). An error in it can
// only shift the tint of coloured rough surfaces.
static float3 caught(float3 colour, float metal, float shine, float alpha)
{
    // Schlick's Fresnel averaged over all directions: F₀ + (1 − F₀) / 21.
    float nonMetal = shine * (nonMetalReflectance + (1.0 - nonMetalReflectance) / 21.0);
    float3 mirrorAverage = mix(float3(nonMetal), colour + (1.0 - colour) / 21.0, metal);
    float3 matteAverage = (1.0 - metal) * (1.0 - nonMetal) * colour;
    float r = sqrt(alpha);
    float escape = 1.0 - 0.592665 * r * r * r / (1.0 - 1.47034 * r + 1.47196 * r * r);
    return (matteAverage + mirrorAverage * escape) / max(1.0 - mirrorAverage * (1.0 - escape), 1e-4);
}

// Two unit vectors perpendicular to w and each other (Duff et al., as in towardsLight()).
static void perpendiculars(float3 w, thread float3& u, thread float3& v)
{
    float sign = w.z >= 0.0 ? 1.0 : -1.0;
    float a = -1.0 / (sign + w.z);
    float b = w.x * w.y * a;
    u = float3(1.0 + sign * w.x * w.x * a, sign * b, -sign * w.x);
    v = float3(b, sign + w.y * w.y * a, -w.y);
}

// Smith's shadowing term Λ for GGX: how much of the facets a direction at `cosine` to the normal
// has hidden from it by other facets (Heitz, "Understanding the Masking-Shadowing Function", 2014).
static float hidden(float cosine, float alpha)
{
    float c2 = cosine * cosine;
    return 0.5 * (sqrt(1.0 + alpha * alpha * (1.0 - c2) / max(c2, 1e-8)) - 1.0);
}

// The start of a Gloss: the normal, the viewer and the facets' spread for this Roughness.
static Gloss facetsAt(float3 normal, float3 view, float roughness)
{
    Gloss gloss;
    gloss.normal = normal;
    // The normal is measured, so at a silhouette the ray can seem to come from just behind the
    // surface. Lift it to just in front: the facet maths needs a viewer above the surface.
    float above = dot(normal, view);
    if (above < 0.001) view = normalize(view + (0.001 - above) * normal);
    gloss.view = view;
    float alpha = roughness * roughness;
    gloss.alpha = max(alpha, smallestAlpha);
    gloss.lightAlpha = max(alpha, smallestLightAlpha);
    return gloss;
}

// Picks this sample's facet among those the viewer can see, each as likely as it is visible
// (Dupuy and Benyoub, "Sampling Visible GGX Normals with Spherical Caps", 2023). Sets where it
// mirrors the view to, and returns the cosine between the view and the facet; `leaves` is the
// share of the mirrored light that gets out past the other facets.
static float pickFacet(thread Gloss& gloss, float2 r, thread float& leaves)
{
    float3 normal = gloss.normal, view = gloss.view;
    float3 u, v;
    perpendiculars(normal, u, v);
    float3 local = float3(dot(view, u), dot(view, v), dot(view, normal));
    // Stretch so the facets become a hemisphere, pick a point on the cap the viewer sees, and
    // squash back.
    float3 stretched = normalize(float3(local.xy * gloss.alpha, local.z));
    float angle = 2.0 * M_PI_F * r.x;
    float z = (1.0 - r.y) * (1.0 + stretched.z) - stretched.z;
    float s = sqrt(saturate(1.0 - z * z));
    float3 onCap = float3(s * cos(angle), s * sin(angle), z) + stretched;
    float3 facet = normalize(float3(onCap.xy * gloss.alpha, max(onCap.z, 1e-6)));
    float3 facetNormal = facet.x * u + facet.y * v + facet.z * normal;

    // The facet was picked among those the viewer sees. The mirrored ray leaves by only some of
    // those (Smith's G2 / G1); none, if it points into the surface.
    gloss.mirrorDirection = reflect(-view, facetNormal);
    float out = dot(normal, gloss.mirrorDirection);
    float hiddenFromView = hidden(dot(normal, view), gloss.alpha);
    leaves = out > 0.0 ? (1.0 + hiddenFromView) / (1.0 + hiddenFromView + hidden(out, gloss.alpha)) : 0.0;
    return dot(view, facetNormal);
}

// Prepares the shine at a hit: picks this sample's facet and splits the light between mirror
// and matte for it.
static Gloss glossAt(float3 normal, float3 view, float3 colour, float roughness, float metal,
                     float2 sample)
{
    Gloss gloss = facetsAt(normal, view, roughness);
    gloss.metal = metal;
    gloss.shine = 1.0 - smoothstep(shineFadeStart, 1.0, roughness);
    gloss.colour = colour;
    float leaves;
    float cosine = pickFacet(gloss, sample, leaves);

    float3 intoMatte;
    float3 share = mirrorShare(colour, gloss.metal, gloss.shine, cosine, intoMatte);
    gloss.mirrored = leaves * share;
    // The rest is caught between facets and leaves evenly, tinted by its further bounces.
    gloss.matte = intoMatte + (1.0 - leaves) * share * caught(colour, gloss.metal, gloss.shine, gloss.alpha);
    return gloss;
}

static inline Gloss glossAt(float3 normal, float3 view, float3 colour, float roughness, float metal,
                            thread RandomStream& random)
{
    return glossAt(normal, view, colour, roughness, metal, random.next2());
}

// How much of the light this sample's facet didn't mirror away belongs to the non-metal,
// 0…1: the share of it Subsurface may take under the surface. Metal blends two materials
// (mirrorShare()): the non-metal's part is (1 − Metal) of everything but its own mirror
// reflection, whatever the surface's colour. The rest is the metal's, what it absorbed and
// what was caught between its facets, and stays on the surface. Measured against
// 1 − max3(mirrored), the chance PathTracer.h gives a bounce that isn't a mirror one, so
// the light going under is Subsurface × the non-metal's part for any colour: a white
// surface's as a black one's. 1 at Metal 0, 0 at Metal 1.
// Multiplying Subsurface by (1 − Metal) instead counted Metal twice on a bright surface,
// whose unmirrored light is already that much smaller: a white half-metal scattered a
// quarter of its light where half should (outside review of 2026-12-30, T2 #1).
// Worked out again from the Gloss, not stored in it, so only a surface with Subsurface pays.
static float nonMetalPartOfUnmirrored(Gloss gloss)
{
    float cosine = dot(gloss.view, normalize(gloss.view + gloss.mirrorDirection));
    // As in pickFacet(): the share of the mirrored light that gets out past the other facets.
    float out = dot(gloss.normal, gloss.mirrorDirection);
    float hiddenFromView = hidden(dot(gloss.normal, gloss.view), gloss.alpha);
    float leaves = out > 0.0 ? (1.0 + hiddenFromView) / (1.0 + hiddenFromView + hidden(out, gloss.alpha)) : 0.0;
    float nonMetal = (1.0 - gloss.metal) * (1.0 - leaves * gloss.shine * fresnel(nonMetalReflectance, cosine).x);
    float unmirrored = 1.0 - saturate(max3(gloss.mirrored.x, gloss.mirrored.y, gloss.mirrored.z));
    return min(nonMetal / max(unmirrored, 1e-6), 1.0);
}

// A clear coat (step 32): a colourless glossy layer over the surface, like lacquer, glaze or a
// film of water. It is the same kind of shine as a non-metal's, with its own Roughness, lying
// over whatever is below (matte, satin, metal). Each sample picks one facet of the coat. That
// facet mirrors `strength` × Fresnel of the light (4 % head on, everything at a grazing angle);
// all the rest goes through to the surface below, which then reflects as it would bare. So the
// light is split, not added to: a white surface under any coat still carries on exactly what
// it received. (Mirrored light that can't get out past the coat's other facets goes to the
// surface below as well.)
// The result is a Gloss with no colour and no matte share, so reflected() gives the coat's
// highlight alone. `mirrored.x` is the share this sample's facet mirrors; PathTracer.h gives
// the surface below the rest.
static Gloss coatAt(float3 normal, float3 view, float strength, float roughness, float2 sample)
{
    Gloss coat = facetsAt(normal, view, roughness);
    coat.metal = 0.0;
    coat.shine = strength;  // no fade towards Roughness 1: a dull coat is still a coat
    coat.colour = 0.0;
    float leaves;
    float cosine = pickFacet(coat, sample, leaves);
    coat.mirrored = leaves * strength * fresnel(nonMetalReflectance, cosine).x;
    coat.matte = 0.0;
    return coat;
}

static inline Gloss coatAt(float3 normal, float3 view, float strength, float roughness, thread RandomStream& random)
{
    return coatAt(normal, view, strength, roughness, random.next2());
}

// The colour of a surface seen through a coat: darker and richer, as a wet stone is. Light
// leaving the surface inside the coat meets the coat's top from within, and much of it is
// mirrored back down (all of it beyond 42° for glass or lacquer); it meets the surface again
// and is tinted again, and so on. With `inside` the share sent back each time, a colour c
// comes out as c (1 − inside) / (1 − c · inside): white stays white, mid colours darken most.
// `inside` is 0.6 for light leaving a matte or rough surface every way (1 − (1 − 0.09) / 1.5²:
// 0.09 is the coat's reflection averaged over all angles, 1.5 its index of refraction), and
// about that 0.09 for a polished metal, whose light leaves in one direction and mostly gets out.
// (The "coat darkening" of OpenPBR Surface, 2024, with its formula.)
static float3 underCoat(float3 colour, float roughness, float metal, float amount)
{
    float inside = mix(0.6, mix(0.09, 0.6, roughness), metal);
    return colour * mix(float3(1.0), (1.0 - inside) / (1.0 - colour * inside), amount);
}

// What the surface sends towards the viewer of a light arriving from `towards`, as a matte
// surface's colour would be: the highlight (the facets that mirror that light to the viewer) plus
// this sample's matte share. Multiply by the light and the cosine, as for a matte colour.
static float3 reflected(Gloss gloss, float3 towards)
{
    float a2 = gloss.lightAlpha * gloss.lightAlpha;
    float nl = max(dot(gloss.normal, towards), 1e-4);
    float nv = dot(gloss.normal, gloss.view);
    float3 halfway = normalize(gloss.view + towards);
    // How many facets face `halfway`: GGX, times π. 1 − (n·h)² is taken from the cross product,
    // which keeps its digits where the subtraction loses them (a tip from Filament's notes).
    float3 across = cross(gloss.normal, halfway);
    float nh = dot(gloss.normal, halfway);
    float spread = dot(across, across) + a2 * nh * nh;
    float facets = a2 / max(spread * spread, 1e-12);
    // How many of those neither direction has hidden: Smith's height-correlated term, with the
    // 1 / (4 · n·l · n·v) of a mirror facet folded in.
    float seen = 0.5 / max(nl * sqrt(nv * nv * (1.0 - a2) + a2) + nv * sqrt(nl * nl * (1.0 - a2) + a2), 1e-8);
    float3 unused;
    float3 share = mirrorShare(gloss.colour, gloss.metal, gloss.shine, dot(gloss.view, halfway), unused);
    return facets * seen * share + gloss.matte;
}

// The next ray's direction: this sample's mirror direction or `evenDirection` (one picked as a
// matte surface scatters), chosen by how much light each carries. `weight` is what the path's
// light is multiplied by; zero ends the path (a black surface: nothing is reflected at all).
// `offMirror` reports which was chosen (the ground's mirror bounces are not counted: PathTracer.h).
static float3 glossBounce(Gloss gloss, float3 evenDirection, float choice, thread float3& weight,
                          thread bool& offMirror)
{
    // Each share is measured by its strongest channel, not its brightness to the eye: brightness
    // counts blue at 7 %, so a blue matte layer under a bright reflection was chosen rarely and
    // then weighted up to 14 times, which shows as blue speckles. This way no weight passes 2.
    float mirror = max3(gloss.mirrored.x, gloss.mirrored.y, gloss.mirrored.z);
    float matte = max3(gloss.matte.x, gloss.matte.y, gloss.matte.z);
    weight = 0.0;
    offMirror = false;
    float both = mirror + matte;
    if (both < 1e-6) return gloss.normal;
    // Each weight is its share over its chance (mirror / both, matte / both). Not 1 − chance
    // for the second: next to 1 that loses digits, and a white surface came out 1.0005.
    // (`matte > 0` so that no rounding can ever divide by a share of nothing.)
    if (matte > 0.0 && choice * both >= mirror) {
        weight = gloss.matte * (both / matte);
        return evenDirection;
    }
    weight = gloss.mirrored * (both / mirror);
    offMirror = true;
    return gloss.mirrorDirection;
}

static inline float3 glossBounce(Gloss gloss, float3 evenDirection, thread RandomStream& random, thread float3& weight,
                                 thread bool& offMirror)
{
    return glossBounce(gloss, evenDirection, random.next(), weight, offMirror);
}

// MARK: Velvet / Mineral Sheen (step 66b)
//
// An energy-conserving grazing-angle micro-fiber / powdery mineral sheen layer (Estevez & Kulla,
// "Production Friendly Microfacet Sheen BRDF", 2017). Like `coatAt()`, it splits the light
// arriving from above rather than adding on top: `sheenShare()` is the fraction scattered by the
// sheen layer (peaking at grazing silhouettes), and `1 - sheenShare()` passes through to the
// surface below, so a white surface still carries on exactly 1.0 on every sample (`FurnaceTests`).
static float sheenShare(float3 normal, float3 view, float strength, float roughness)
{
    float nv = saturate(dot(normal, view));
    float rim = pow(1.0 - nv, mix(3.5, 1.4, roughness));
    float headOn = mix(0.02, 0.14, roughness);
    return saturate(strength * (headOn + (1.0 - headOn) * rim));
}

// Direct-light Charlie sheen lobe, scaled by π to match `reflected()`'s convention (Lambertian
// matte returns `albedo`). Uses the Charlie inverted-Gaussian NDF with Ashikhmin visibility.
static float3 sheenReflected(float3 normal, float3 view, float3 towards, float strength,
                             float roughness, float3 colour)
{
    float alpha = mix(0.08, 1.0, roughness * roughness);
    float invAlpha = 1.0 / alpha;
    float nv = max(dot(normal, view), 1e-3);
    float nl = max(dot(normal, towards), 1e-3);
    float3 hSum = view + towards;
    float hLen2 = dot(hSum, hSum);
    if (hLen2 < 1e-12) return 0.0;
    float3 halfway = hSum * rsqrt(hLen2);
    float nh = saturate(dot(normal, halfway));
    float sin2h = max(1.0 - nh * nh, 1e-4);
    float dCharlie = (2.0 + invAlpha) * pow(sin2h, 0.5 * invAlpha) * 0.5;
    float vis = 1.0 / max(4.0 * (nv + nl - nv * nl), 0.15);
    return colour * (strength * min(dCharlie * vis, 4.0));
}

// MARK: Dielectric Refraction & Subsurface Helpers (step 67b)

// Exact unpolarized dielectric Fresnel reflectance for incident cosine `cosI >= 0` and relative
// index of refraction `eta = n_from / n_to` (1 / ior entering, ior exiting). Returns 1 on total
// internal reflection.
static float dielectricFresnel(float cosI, float eta)
{
    cosI = saturate(cosI);
    float sin2T = eta * eta * max(1.0 - cosI * cosI, 0.0);
    if (sin2T >= 1.0) return 1.0;
    float cosT = sqrt(max(1.0 - sin2T, 0.0));
    float rPerp = (eta * cosI - cosT) / max(eta * cosI + cosT, 1e-6);
    float rPar  = (cosI - eta * cosT) / max(cosI + eta * cosT, 1e-6);
    return saturate(0.5 * (rPerp * rPerp + rPar * rPar));
}

// Visible GGX microfacet normal sampling (Dupuy & Benyoub, 2023) for dielectric refraction.
// Kept separate from `pickFacet()` so opaque glossy renders stay bit-identical.
static float3 sampleGGXFacet(float3 normal, float3 view, float alpha, float2 r)
{
    float above = dot(normal, view);
    if (above < 0.001) view = normalize(view + (0.001 - above) * normal);
    float3 u, v;
    perpendiculars(normal, u, v);
    float3 local = float3(dot(view, u), dot(view, v), dot(view, normal));
    float3 stretched = normalize(float3(local.xy * alpha, local.z));
    float angle = 2.0 * M_PI_F * r.x;
    float z = (1.0 - r.y) * (1.0 + stretched.z) - stretched.z;
    float s = sqrt(saturate(1.0 - z * z));
    float3 onCap = float3(s * cos(angle), s * sin(angle), z) + stretched;
    float3 facet = normalize(float3(onCap.xy * alpha, max(onCap.z, 1e-6)));
    return facet.x * u + facet.y * v + facet.z * normal;
}

// Direct-light specular highlight for a dielectric glass interface with index of refraction `ior`.
static float3 dielectricReflected(float3 normal, float3 view, float3 towards, float lightAlpha, float ior)
{
    float a2 = lightAlpha * lightAlpha;
    float nl = max(dot(normal, towards), 1e-4);
    float nv = max(dot(normal, view), 1e-4);
    float3 hSum = view + towards;
    float hLen2 = dot(hSum, hSum);
    if (hLen2 < 1e-12) return 0.0;
    float3 halfway = hSum * rsqrt(hLen2);
    float3 across = cross(normal, halfway);
    float nh = dot(normal, halfway);
    float spread = dot(across, across) + a2 * nh * nh;
    float facets = a2 / max(spread * spread, 1e-12);
    float seen = 0.5 / max(nl * sqrt(nv * nv * (1.0 - a2) + a2) + nv * sqrt(nl * nl * (1.0 - a2) + a2), 1e-8);
    float f = dielectricFresnel(dot(view, halfway), 1.0 / max(ior, 1.0));
    return float3(facets * seen * f);
}

// Chiang et al. (2016, Disney Hyperion) mapping from desired multi-scatter diffuse reflectance
// `colour` in [0, 1] to single-scatter volume albedo in [0, 1], so random-walk SSS matches the
// requested tint without turning dark or creating energy (white maps to <= 1).
static float3 sssSingleScatterAlbedo(float3 colour)
{
    float3 c = saturate(colour);
    return 1.0 - exp(-5.09406 * c + 2.61188 * c * c - 4.31805 * c * c * c);
}

#endif
