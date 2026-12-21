// The marcher: finds where a ray first meets the surface, using only the distance estimate.
// Shared by camera rays, bounce rays and shadow rays, and by the debug views.

#ifndef Marcher_h
#define Marcher_h

#include <metal_stdlib>
#include "SharedTypes.h"
#include "DistanceEstimate.h"
#include "Placement.h"
using namespace metal;

struct Ray {
    float3 origin;
    float3 direction;  // unit length
};

// Where a ray is inside the bounding ball (centred on the placed fractal's middle): false if it
// misses, else the distances along the ray where it enters and leaves (entry clamped to 0 when
// the camera is inside). Solved via the ray's closest approach to the centre rather than the textbook quadratic,
// which loses all precision in float when the camera is far away (b² − c cancels).
static bool intersectBounds(Ray ray, constant FractalUniforms& fractal, thread float& tEnter, thread float& tExit)
{
    if (hasSpaceWarp && isUnbounded(fractal)) {
        tEnter = 0.0;
        tExit = placedMaxMarchDistance(fractal);
        return tExit > 0.0;
    }
    float radius = placedBoundingRadius(fractal);
    float3 origin = ray.origin - fractal.placement.position;
    float tClosest = -dot(origin, ray.direction);
    float3 closest = origin + tClosest * ray.direction;
    float halfChordSquared = radius * radius - dot(closest, closest);
    if (halfChordSquared < 0.0) return false;
    float halfChord = sqrt(halfChordSquared);
    tEnter = max(tClosest - halfChord, 0.0);
    tExit = tClosest + halfChord;
    return tExit > 0.0;
}

// How close counts as "on the surface" at distance t along a ray. Camera rays use about one
// pixel's width there (coneAngle = the pixel's angle, from docs/math.md), so near detail
// stays sharp and far detail doesn't waste steps. Bounce and shadow rays have no pixel; they
// use a fixed width taken from the camera ray's hit (minTolerance, as in the reference path
// tracer), so they see the surface at the same level of detail the camera did.
// The floor stops it shrinking below what float can resolve near p: floats carry about 7
// significant digits (one step of a coordinate between 1 and 2 is 1.2e-7), so the floor grows
// with |p|; at |p| ≈ 1.4 it is 2.4e-7, two such steps. It was 10× higher until a bug fix
// after step 22c, and that hid every iteration past 12 at scale 2.75 (iteration 13's detail
// is about 2e-6 across): IterationDetailTests, docs/features/shape.md.
static float surfaceTolerance(float t, float3 p, float coneAngle, float minTolerance)
{
    return max(max(coneAngle * t, minTolerance), 1e-7 * (1.0 + length(p)));
}

// Size of the tetrahedron used for the normal: one pixel, like the hit tolerance, but with
// a floor 10× higher. The normal is a difference of nearly equal distances, so it needs
// more headroom above float rounding than the hit test does.
static float normalOffset(float t, float3 p, float pixelAngle)
{
    return max(pixelAngle * t, 1e-6 * (1.0 + length(p)));
}

enum class MarchEnd {
    hitSurface,
    leftBounds,      // a miss: the ray passed the shape (or never reached the bounding ball)
    ranOutOfSteps,   // counted as a hit, so crevices don't show pinholes
    startedInside,   // the very first distance was negative: the camera is inside the shape
};

struct March {
    float t;        // distance along the ray where marching stopped
    uint steps;     // distance estimates taken (shown by the steps debug view)
    MarchEnd end;
    float glow;     // how much the ray passed close to the shape (glowAlong); 0 unless asked for
};

// Glow (step 25b): an artistic layer, not light. Every stretch of the ray that passes within
// about `size` of the shape adds up: the integral of exp(−(d/size)²) dt ÷ size along the ray,
// where d is the distance to the shape. Sphere tracing's steps are the integral's stretches (each
// step is d long). A ray grazing an edge or running into a crevice stays close for long and glows
// most; one meeting a face head-on crosses the glow in about one size and barely does. The sum
// counts in sizes, so it is the same for a shape twice as big with a glow twice as big.
// A Gaussian falloff, not exp(−d/size): with the slower falloff the ray's start inside the
// bounding ball (where nothing is counted before it) showed as a circle round the shape
// (step 25b's option sheet). The step that reaches the surface adds nothing.
// Source: the glow of distance-estimated fractal renderers (Mikael Hvidtfeldt Christensen,
// "Distance Estimated 3D Fractals", part II, 2011), here as a fixed-size integral.
static float glowAlong(float d, float size)
{
    float x = d / size;
    return x * exp(-x * x);
}

// Enough for fractal crevices, where rays crawl along close to the surface.
// A sphere needs 10–30. Bounce and shadow rays get fewer (the reference's 160): they start
// on the surface, matter less individually, and are many.
constant uint maxSteps = 256;
constant uint maxBounceSteps = 160;

// Sphere tracing (John C. Hart, 1996): the distance estimate says no surface is closer
// than d, so stepping d along the ray can never overshoot. Repeat until close enough.
// `glowSize` above 0 (camera rays only) also adds up the glow (glowAlong) while t < `glowEnd`
// (where the ground hides the rest).
static March march(Ray ray, constant FractalUniforms& fractal, float coneAngle, float minTolerance, uint stepLimit,
                   float glowSize = 0.0, float glowEnd = 0.0)
{
    March result = { 0.0, 0, MarchEnd::leftBounds, 0.0 };
    float tEnter, tExit;
    if (!intersectBounds(ray, fractal, tEnter, tExit)) return result;

    float t = tEnter;
    for (uint step = 1; step <= stepLimit; step++) {
        float3 p = ray.origin + t * ray.direction;
        float d = placedDistance(p, fractal);
        result.steps = step;
        // Inside on the first sample: there is no surface in front to find. (If the camera is
        // outside the bounding ball this would mean the ball doesn't hold the whole shape;
        // for a bounce ray, that its start point is in a crack thinner than its offset.)
        if (step == 1 && d < 0.0) {
            result.end = MarchEnd::startedInside;
            return result;
        }
        if (d < surfaceTolerance(t, p, coneAngle, minTolerance)) {
            result.t = t;
            result.end = MarchEnd::hitSurface;
            return result;
        }
        if (glowSize > 0.0 && t < glowEnd) result.glow += glowAlong(d, glowSize);
        t += d;
        if (t > tExit) {
            result.t = t;
            return result;  // leftBounds
        }
    }
    result.t = t;
    result.end = MarchEnd::ranOutOfSteps;
    return result;
}

// The surface normal is the direction in which the distance grows fastest (its gradient).
// The "tetrahedron" finite difference samples the distance at four corners of a tiny
// tetrahedron instead of six axis points: same accuracy, two fewer evaluations.
// Source: Inigo Quilez, "Normals for an SDF" (iquilezles.org/articles/normalsSDF).
static float3 surfaceNormal(float3 p, constant FractalUniforms& fractal, float offset)
{
    const float2 k = float2(1.0, -1.0);
    float3 gradient = k.xyy * placedDistance(p + k.xyy * offset, fractal) +
                      k.yyx * placedDistance(p + k.yyx * offset, fractal) +
                      k.yxy * placedDistance(p + k.yxy * offset, fractal) +
                      k.xxx * placedDistance(p + k.xxx * offset, fractal);
    // On flat ties/plateaus all four samples agree and `gradient` is zero; avoid normalize(0) -> NaN.
    bool zero = max(abs(gradient.x), max(abs(gradient.y), abs(gradient.z))) < 1e-18;
    return normalize(select(gradient, float3(0.0, 1.0, 0.0), zero));
}

// How much the surface bends within the normal's tetrahedron (one pixel wide at a camera
// ray's hit): 0 on a flat face, growing where the four readings disagree. On a flat face they
// agree on one direction and their sum is 4 · offset long (the distance grows by 1 per unit:
// the folds only mirror and scale). Across a crease, or over detail smaller than the
// tetrahedron, they pull different ways and the sum comes out shorter. With L that length as
// a share of the flat one, bend = (1 − L) / L. That is Toksvig's measure of how widely normals
// are spread, which he takes from the length of an averaged normal ("Mipmapping Normal Maps",
// 2005), here from a gradient the finite difference has already averaged. Glitter smoothing
// uses it (PathTracer.h).
// It takes its own four readings, the same as surfaceNormal()'s. Having surfaceNormal() report
// it, or choosing between two versions of surfaceNormal(), changed a few pixels' last bits in
// one matte picture (a placed shape; most likely the compiler's fast maths grouped the sums
// differently), and matte pictures keep every bit. So it is read only when the slider is up.
static float surfaceBend(float3 p, constant FractalUniforms& fractal, float offset)
{
    const float2 k = float2(1.0, -1.0);
    float3 gradient = k.xyy * placedDistance(p + k.xyy * offset, fractal) +
                      k.yyx * placedDistance(p + k.yyx * offset, fractal) +
                      k.yxy * placedDistance(p + k.yxy * offset, fractal) +
                      k.xxx * placedDistance(p + k.xxx * offset, fractal);
    float agreement = min(length(gradient) / (4.0 * offset), 1.0);
    // Less what rounding alone can make of a flat face, so that reads exactly 0. A reading is
    // good to about 1e-7 of the point's size (surfaceTolerance(), above), which is a tenth of
    // the tetrahedron in the deepest zoom, where the offset sits on its floor, and nothing to
    // speak of in an ordinary view (measured on a flat box face there: about 1e-6).
    // The floor on the divisor: no division by nothing.
    float rounding = 0.001 + 2e-7 * (1.0 + length(p)) / offset;
    return max((1.0 - agreement) / max(agreement, 0.05) - rounding, 0.0);
}

// The hit point moved onto the surface itself. A march stops up to a pixel's width short of
// the surface, and the formula magnifies that gap by the scale every iteration (12 iterations
// at scale 2.75: about 190 000 times), so in the last iterations the point is far outside the
// shape by an amount set by the pixel size. Anything read from those iterations (the gradient's
// orbit) then changes with the render size. Stepping against the normal by the distance
// estimate closes the gap: the estimate is close to the true distance near the surface, and
// three steps leave the colour the same at 240 and 960 pixels wide (GradientSizeTests;
// one or two steps weren't enough, five were no better). Each step is at most the distance
// left, so after a normal hit the point stays within about a pixel of where the ray stopped
// (after a march that ran out of steps, within a few times its last distance).
static float3 onSurface(float3 p, float3 normal, constant FractalUniforms& fractal)
{
    for (uint step = 0; step < 3; step++) p -= placedDistance(p, fractal) * normal;
    return p;
}

// Shown wherever the camera is inside the shape, in every view, instead of the picture, so it can't be mistaken
// for a rendering bug. Linear light.
constant float3 insideColour = float3(0.25, 0.0, 0.0);

#endif
