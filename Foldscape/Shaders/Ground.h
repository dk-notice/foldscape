// The ground (step 24): a level plane under the fractal, y = height.
//
// Not a second shape for the marcher: where a ray meets a plane is one division, exact and
// cheap, so every ray (camera, bounce, shadow) tests the plane directly and keeps whichever is
// nearer, the plane or the fractal's march. The fractal's bounding ball is untouched, and an
// endless ground costs no more than a disc.
//
// Seen from above only: rays travelling downwards meet it, rays going up pass through. So a
// camera under the ground sees the shape as if there were none, and a part of the shape below
// the ground (hidden from above) is never shadowed by it.

#ifndef Ground_h
#define Ground_h

#include <metal_stdlib>
#include "SharedTypes.h"
#include "Random.h"
using namespace metal;

// "No ground on this ray": a huge finite distance, not INFINITY, which fast maths may not compare.
constant float noGround = 1e30;

// How far along the ray it meets the whole ground, or noGround.
static float groundHit(float3 origin, float3 direction, constant GroundUniforms& ground)
{
    if (ground.mode == GroundModeOff) return noGround;
    float above = origin.y - ground.height;
    if (above <= 0.0 || direction.y >= 0.0) return noGround;
    float t = above / -direction.y;
    if (ground.radius > 0.0) {
        float2 offset = origin.xz + t * direction.xz - ground.centre;
        if (dot(offset, offset) > ground.radius * ground.radius) return noGround;
    }
    return t;
}

// The ground as the path tracer meets it. While it dissolves in during a blend (amount below 1)
// each ray passes through with probability 1 − amount, so the average over samples shows it
// that much there, shadows and bounced light included. The random number is drawn only then:
// a whole ground draws none, so every other picture keeps its random numbers.
static float groundDistance(float3 origin, float3 direction, constant GroundUniforms& ground,
                            thread RandomStream& random)
{
    float t = groundHit(origin, direction, ground);
    if (t < noGround && ground.amount < 1.0 && random.next() >= ground.amount) return noGround;
    return t;
}

// Shadow rays: does the ground block the way within `distance` (noGround for a far light)?
static bool groundBlocks(float3 origin, float3 direction, float distance, constant GroundUniforms& ground,
                         thread RandomStream& random)
{
    return groundDistance(origin, direction, ground, random) < distance;
}

// The ground for pictures that take one look (debug views, the surface probe): there once it is
// at least half dissolved in.
static float groundSeen(float3 origin, float3 direction, constant GroundUniforms& ground)
{
    return ground.amount >= 0.5 ? groundHit(origin, direction, ground) : noGround;
}

constant float3 groundNormal = float3(0.0, 1.0, 0.0);

#endif
