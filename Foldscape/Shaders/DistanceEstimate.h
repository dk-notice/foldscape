// The formula: the only shader code that knows which shape is being drawn.
//
// Everything else (marcher, normals, shading) only asks "how far is the nearest surface
// from this point?", "how big a ball around the origin holds the whole shape?" and, for
// colour, "what should colour this point?" (colourSources(): trap banding and palette weights).

#ifndef DistanceEstimate_h
#define DistanceEstimate_h

#include <metal_stdlib>
#include "SharedTypes.h"
using namespace metal;

// How many times the iteration is applied: each one adds a level of detail. And how many
// fold planes each iteration uses. Function constants, so both loops below have fixed
// lengths the compiler can unroll; the renderer keeps one pipeline per combination.
constant uint iterations [[function_constant(FunctionConstantIterations)]];
constant uint foldPlaneCount [[function_constant(FunctionConstantFoldPlaneCount)]];
// Whether the folds may repeat (FractalUniforms.foldPasses above 1). A function constant
// because even an unused repeat loop made 1-pass shapes 6–19% slower (step 11a note); with
// it off the code is exactly the single pass. Unset counts as off (the test kernels).
constant bool foldsRepeatValue [[function_constant(FunctionConstantFoldsRepeat)]];
constant bool foldsRepeat = is_function_constant_defined(foldsRepeatValue) && foldsRepeatValue;

// Radius of a ball centred on the origin that contains the whole shape. Rays that miss
// it are sky without marching; rays that hit it are only marched while inside it.
//
// Why the shape fits. Folds and rotations keep a point's distance from the origin; each shift
// t moves it by at most |t|; scaling by s about c gives |s·q − (s − 1)c| ≥ s|q| − (s − 1)|c|.
// So with T = |t_pre| + |t_post|, one iteration takes radius r to at least
//     s(r − T) − (s − 1)|c|,
// which is more than r whenever r > R = |c| + T·s/(s − 1). A point outside both R and the
// final box's corner radius √3·size therefore moves outward every iteration, and ends outside
// the box: it isn't part of the shape. The margin (1.8 for √3 ≈ 1.73, 3% on R) keeps the
// estimate on the ball clearly positive.
// At the default settings (no shifts, |c| ≈ 1.746, size 1) this is exactly 1.8, the radius
// measured in step 2.
static inline float boundingRadius(constant FractalUniforms& fractal)
{
    const float s = fractal.scale;
    const float shift = length(fractal.preTransform.translation) + length(fractal.postTransform.translation);
    const float spread = length(fractal.centre) + shift * s / max(s - 1.0, 1e-3);
    return max(1.8 * fractal.shapeSize, 1.03 * spread);
}

// Exact distance to an axis-aligned box with half-size b (Inigo Quilez, "distance functions").
static inline float boxDistance(float3 p, float3 b)
{
    float3 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0);
}

// Mirror p to the side the plane's unit normal n faces (plane through the origin).
// docs/math.md, "A fold". With n = (1, 0, 0) this is exactly p.x = abs(p.x).
static inline float3 fold(float3 p, float3 n)
{
    return p - 2.0 * min(0.0, dot(p, n)) * n;
}

static inline float3 transform(float3 p, constant FractalTransformUniforms& t)
{
    return t.rotation * p + t.translation;
}

// What the formula records about a point while iterating, for colour.
//   trap         the smallest |p|² the point reached (the orbit trap)
//   reflections  per fold plane: the weighted count of iterations in which that plane
//                actually mirrored the point (it was on the plane's back side). Iteration i
//                counts falloff^i, so falloff < 1 favours the first, biggest folds.
struct FoldHistory {
    float trap;
    float reflections[MaxFoldPlanes];
};

// One pass through the planes, in order. True if any plane mirrored p.
static inline bool foldOnce(thread float3& p, constant FractalUniforms& fractal, float weight,
                            thread FoldHistory& history)
{
    bool mirrored = false;
    for (uint j = 0; j < foldPlaneCount; j++) {
        if (dot(p, fractal.planes[j]) < 0.0) {
            history.reflections[j] += weight;
            mirrored = true;
        }
        p = fold(p, fractal.planes[j]);
    }
    return mirrored;
}

// One iteration's folds: through the planes, then again, up to foldPasses times, until a
// pass mirrors nothing (a further pass couldn't change anything then). With symmetric
// planes this sorts p into one wedge of the symmetry (docs/math.md, "Symmetry"): one pass
// does it for the octahedral and tetrahedral lists, icosahedral needs up to 5.
// Stopping early made 5 icosahedral passes about 20% faster than always running 5.
static inline void foldThroughPlanes(thread float3& p, constant FractalUniforms& fractal, float weight,
                                     thread FoldHistory& history)
{
    const bool mirrored = foldOnce(p, fractal, weight, history);
    if (!foldsRepeat || !mirrored) return;
    for (uint pass = 1; pass < MaxFoldPasses; pass++) {
        if (pass >= fractal.foldPasses || !foldOnce(p, fractal, weight, history)) break;
    }
}

// A KIFS with an editable fold stack: the map() in reference/shadertoy/kifs_preview.glsl,
// minus its slow drift over time, with its fixed folds and twist made settings. Each
// iteration: pre-transform, fold through each plane in turn (by default the reference's
// three axis and three diagonal folds, one wedge of the cube's symmetry), post-transform
// (by default the reference's small twist), then scale about an off-centre point. The small
// rotations and the uneven centre are what turn a plain box pattern into the organic,
// terraced look of the target.
// Folds and rotations don't change distances, and shifts move every point alike; only the
// scaling stretches distances, by exactly the scale s per iteration, so dividing the box
// distance by sⁿ gives a safe distance estimate.
//
// Also fills in the fold history. distanceEstimate() ignores it, and the compiler drops
// that arithmetic there.
static inline float iterate(float3 p, constant FractalUniforms& fractal, float falloff,
                            thread FoldHistory& history)
{
    const float scale = fractal.scale;

    float stretch = 1.0;
    float weight = 1.0;
    history.trap = 1e9;
    for (uint j = 0; j < MaxFoldPlanes; j++) history.reflections[j] = 0.0;
    for (uint i = 0; i < iterations; i++) {
        p = transform(p, fractal.preTransform);
        foldThroughPlanes(p, fractal, weight, history);
        p = transform(p, fractal.postTransform);
        p = scale * p - (scale - 1.0) * fractal.centre;
        stretch *= scale;
        weight *= falloff;
        history.trap = min(history.trap, dot(p, p));
    }
    return boxDistance(p, float3(fractal.shapeSize)) / stretch;
}

// How far the nearest surface is from p (never more than the true distance).
static inline float distanceEstimate(float3 p, constant FractalUniforms& fractal)
{
    FoldHistory unused;
    return iterate(p, fractal, 1.0, unused);
}

// What the shading needs to colour a point, in a form that doesn't depend on the formula:
// a 0…1 value for the trap banding, and how much of each palette colour to use (summing
// to 1, or all 0 for none). The path tracer mixes the material's colours with these and
// never learns what a fold plane is. For this KIFS, palette colour j is fold plane j.
struct ColourSources {
    float trap;
    float weights[MaxPaletteColours];
};

static_assert(MaxFoldPlanes <= MaxPaletteColours, "one palette colour per fold plane");

// The palette weight goes all to the plane that mirrored the point most (by weighted count),
// so each surface patch takes one plane's colour and the patches have crisp edges. Tried in
// step 7a against the average of the planes (muddy: every point is mirrored by most planes)
// and the last plane to mirror it (nearly this with late folds weighted most).
// `falloff`: how much each iteration's folds count relative to the one before; small values
// let the first folds decide (big patches), large ones the last (fine veins). A tie goes to
// the first plane in the list. Ties are rare except at falloff 1 (Fold detail ½), where the
// counts are whole numbers; any other tie rule would only favour a different plane.
static inline ColourSources colourSources(float3 p, constant FractalUniforms& fractal, float falloff)
{
    FoldHistory history;
    iterate(p, fractal, falloff, history);

    ColourSources sources;
    sources.trap = saturate(log(1.0 + history.trap) * 0.11);  // the reference's log scale
    for (uint j = 0; j < MaxPaletteColours; j++) sources.weights[j] = 0.0;

    int strongest = -1;  // stays −1 for a point no plane ever mirrored: no palette colour
    float most = 0.0;
    for (uint j = 0; j < foldPlaneCount; j++) {
        if (history.reflections[j] > most) { most = history.reflections[j]; strongest = int(j); }
    }
    if (strongest >= 0) sources.weights[strongest] = 1.0;
    return sources;
}

#endif
