// The marcher: finds where a ray first meets the surface, using only the distance estimate.
// Shared by camera rays, bounce rays and shadow rays, and by the debug views.

#ifndef Marcher_h
#define Marcher_h

#include <metal_stdlib>
#include "SharedTypes.h"
#include "DistanceEstimate.h"
using namespace metal;

struct Ray {
    float3 origin;
    float3 direction;  // unit length
};

// Where a ray is inside the bounding ball: false if it misses, else the distances along
// the ray where it enters and leaves (entry clamped to 0 when the camera is inside).
// Solved via the ray's closest approach to the origin rather than the textbook quadratic,
// which loses all precision in float when the camera is far away (b² − c cancels).
static bool intersectBounds(Ray ray, constant FractalUniforms& fractal, thread float& tEnter, thread float& tExit)
{
    float radius = boundingRadius(fractal);
    float tClosest = -dot(ray.origin, ray.direction);
    float3 closest = ray.origin + tClosest * ray.direction;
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
// significant digits, so the floor grows with |p|.
static float surfaceTolerance(float t, float3 p, float coneAngle, float minTolerance)
{
    return max(max(coneAngle * t, minTolerance), 1e-6 * (1.0 + length(p)));
}

// Size of the tetrahedron used for the normal: one pixel, like the hit tolerance, but with
// a floor 10× higher. The normal is a difference of nearly equal distances, so it needs
// more headroom above float rounding than the hit test does.
static float normalOffset(float t, float3 p, float pixelAngle)
{
    return max(pixelAngle * t, 1e-5 * (1.0 + length(p)));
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
};

// Enough for fractal crevices, where rays crawl along close to the surface.
// A sphere needs 10–30. Bounce and shadow rays get fewer (the reference's 160): they start
// on the surface, matter less individually, and are many.
constant uint maxSteps = 256;
constant uint maxBounceSteps = 160;

// Sphere tracing (John C. Hart, 1996): the distance estimate says no surface is closer
// than d, so stepping d along the ray can never overshoot. Repeat until close enough.
//
// Over-relaxation (Keinert et al. 2014, "Enhanced Sphere Tracing"): with `relaxation` ω > 1,
// step ω·d instead. Along a flat-ish surface the safe balls of two steps in a row still
// overlap, and the ray gets there in fewer steps. When they don't overlap (|d| + |d_prev| <
// the last step), the big step may have jumped past something: go back to where a plain
// step would have landed and carry on with plain steps. With ω = 1 nothing ever fails and
// this is exactly plain sphere tracing.
static March march(Ray ray, constant FractalUniforms& fractal, float coneAngle, float minTolerance, uint stepLimit,
                   float relaxation)
{
    March result = { 0.0, 0, MarchEnd::leftBounds };
    float tEnter, tExit;
    if (!intersectBounds(ray, fractal, tEnter, tExit)) return result;

    float t = tEnter;
    float omega = relaxation;
    float stepLength = 0.0;
    float previousDistance = 0.0;
    for (uint step = 1; step <= stepLimit; step++) {
        float3 p = ray.origin + t * ray.direction;
        float d = distanceEstimate(p, fractal);
        result.steps = step;
        // Inside on the first sample: there is no surface in front to find. (If the camera is
        // outside the bounding ball this would mean the ball doesn't hold the whole shape;
        // for a bounce ray, that its start point is in a crack thinner than its offset.)
        if (step == 1 && d < 0.0) {
            result.end = MarchEnd::startedInside;
            return result;
        }
        bool overshot = omega > 1.0 && abs(d) + previousDistance < stepLength;
        if (overshot) {
            stepLength -= omega * stepLength;  // back to where a plain step would have landed
            omega = 1.0;
        } else {
            if (d < surfaceTolerance(t, p, coneAngle, minTolerance)) {
                result.t = t;
                result.end = MarchEnd::hitSurface;
                return result;
            }
            stepLength = omega * d;
        }
        previousDistance = abs(d);
        t += stepLength;
        if (t > tExit) {
            if (omega > 1.0) {
                // A relaxed step left the ball: it may have jumped a thin surface near the far
                // side. Redo it as a plain step, which the next distance estimate can trust.
                stepLength /= omega;
                t -= stepLength * (omega - 1.0);
                omega = 1.0;
                continue;
            }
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
    return normalize(k.xyy * distanceEstimate(p + k.xyy * offset, fractal) +
                     k.yyx * distanceEstimate(p + k.yyx * offset, fractal) +
                     k.yxy * distanceEstimate(p + k.yxy * offset, fractal) +
                     k.xxx * distanceEstimate(p + k.xxx * offset, fractal));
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
    for (uint step = 0; step < 3; step++) p -= distanceEstimate(p, fractal) * normal;
    return p;
}

// Shown wherever the camera is inside the shape, in every view, instead of the picture, so it can't be mistaken
// for a rendering bug. Linear light.
constant float3 insideColour = float3(0.25, 0.0, 0.0);

#endif
