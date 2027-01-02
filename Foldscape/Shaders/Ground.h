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

// How much of the ground is there where the ray meets it, `t` along (from groundHit()), 0…1:
// its `amount` (below 1 while it dissolves in during a blend), and on a disc with an Edge fade
// (step 86) less towards the rim: whole up to 1 − edgeFade of the radius, gone at the radius,
// eased at both ends (smoothstep) so neither end of the fade shows as a line. With no Edge
// fade this is `amount` itself, so those pictures keep every bit.
static inline float groundThere(float3 origin, float3 direction, float t, constant GroundUniforms& ground)
{
    float there = ground.amount;
    if (ground.edgeFade > 0.0 && ground.radius > 0.0) {
        float2 offset = origin.xz + t * direction.xz - ground.centre;
        float fromMiddle = length(offset) / ground.radius;
        // smoothstep() by hand: its two edges are one number for a fade too small for a float
        // to take from 1, and it then divides by zero. Here the only division is by the fade.
        float through = saturate((fromMiddle - (1.0 - ground.edgeFade)) / ground.edgeFade);
        there *= 1.0 - through * through * (3.0 - 2.0 * through);
    }
    return there;
}

// The ground as the path tracer meets it. Where it is only partly there (dissolving in during
// a blend, or towards a faded rim: groundThere()) each ray passes through with probability
// 1 − that share, so the average over samples shows it that much there, shadows and bounced
// light included. The random number is drawn only then: a whole ground draws none, so every
// other picture keeps its random numbers.
//
// The camera's own ray (`fromCamera`) takes its number from the pixel's stratified samples
// instead: of a pixel's 32 samples the share that meet the ground is then the share there to
// within a sample, where independent draws would scatter it (at a half, by ±3 of 32), which
// showed as grain on a faded rim and flickered in a video.
static float groundDistance(float3 origin, float3 direction, constant GroundUniforms& ground,
                            thread RandomStream& random, bool fromCamera = false)
{
    float t = groundHit(origin, direction, ground);
    if (t < noGround) {
        float there = groundThere(origin, direction, t, ground);
        if (there < 1.0 && (fromCamera ? random.sample1D(DimGroundThere) : random.next()) >= there) return noGround;
    }
    return t;
}

// The share of a light the ground lets by on the way from `origin`: all of it, or what a ground
// partly there lets through. For light that takes no shadow march (translucency's
// backlight). The share, not a random yes or no as in groundDistance(): it draws no random
// number, so pictures without this case keep theirs.
static inline float groundLetsBy(float3 origin, float3 direction, float distance, constant GroundUniforms& ground)
{
    float t = groundHit(origin, direction, ground);
    return t < distance ? 1.0 - saturate(groundThere(origin, direction, t, ground)) : 1.0;
}

// Shadow rays: does the ground block the way within `distance` (noGround for a far light)?
static bool groundBlocks(float3 origin, float3 direction, float distance, constant GroundUniforms& ground,
                         thread RandomStream& random)
{
    return groundDistance(origin, direction, ground, random) < distance;
}

// The ground for pictures that take one look (debug views, the surface probe): there where it
// is at least half there (half dissolved in, or the inner half of a faded rim).
static inline float groundSeen(float3 origin, float3 direction, constant GroundUniforms& ground)
{
    float t = groundHit(origin, direction, ground);
    return t < noGround && groundThere(origin, direction, t, ground) >= 0.5 ? t : noGround;
}

constant float3 groundNormal = float3(0.0, 1.0, 0.0);

// MARK: Ripples (step 30c)
//
// The ground stays the flat plane: only the way it faces is tilted, by the slope of a wave
// pattern (a bump map, the usual way to draw water: the waves are far smaller than the scene,
// and a raised surface would have to be marched). So ripples change what the ground reflects and
// how the light falls on it, not where rays meet it: they cast no shadows on one another.
//
// Each pattern is a sum of waves, and returns the slope of the water's height (∂h/∂x, ∂h/∂z)
// directly. `ripples` is the slope's root mean square, whatever the pattern and the size
// (for the rings: at their middle; they flatten outwards).
//
// Far away a wave gets smaller than a pixel. Its tilts then change from sample to sample at
// random, which never settles into anything but glitter noise. So each wave fades out as the
// pixel's footprint on the ground nears its length, and what it would have done on average is
// done instead: the ground gets rougher there by the tilt that was taken away (the idea of
// Toksvig, "Mipmapping Normal Maps", 2005, and Olano and Baker's LEAN mapping, 2010: slopes too
// small to see belong to the roughness). Far water is a soft sheen, as it is to the eye.

// How big the spot is that one pixel sees on the ground: `width` across the view, and
// stretched along it (`along`, level and of length 1) when seen at a low angle.
struct GroundFootprint {
    float width;
    float2 along;
    float stretchSquared;  // (length along the view / width)², at least 1
};

static GroundFootprint groundFootprint(float3 direction, float width)
{
    float2 level = direction.xz;
    float levelLength = length(level);
    // Looking straight down there is no "along", and no stretch either.
    float2 along = levelLength > 1e-6 ? level / levelLength : float2(1.0, 0.0);
    float sine = max(abs(direction.y), 0.02);
    return GroundFootprint{width, along, 1.0 / (sine * sine)};
}

// How much of a wave of `wavelength` travelling along `heading` (length 1) the pixel still
// shows: all of it while four pixels span one wave, none once one pixel holds a whole wave.
static float rippleShown(GroundFootprint footprint, float2 heading, float wavelength)
{
    float alongView = dot(heading, footprint.along);
    float across = footprint.width * sqrt(1.0 + (footprint.stretchSquared - 1.0) * alongView * alongView);
    return 1.0 - smoothstep(0.25, 1.0, across / wavelength);
}

// The same for a pattern with no heading: between the footprint's width and its length.
static float rippleShown(GroundFootprint footprint, float wavelength)
{
    return 1.0 - smoothstep(0.25, 1.0, footprint.width * sqrt(sqrt(footprint.stretchSquared)) / wavelength);
}

// One wave train: adds its slope at `xz`, and to `lost` the share of its slope's variance that
// the footprint hides. `steepness` is its slope's amplitude.
static float2 rippleTrain(float2 xz, float2 heading, float wavelength, float steepness, float phase,
                          GroundFootprint footprint, thread float& lost)
{
    float shown = rippleShown(footprint, heading, wavelength);
    lost += 0.5 * steepness * steepness * (1.0 - shown * shown);
    return heading * (shown * steepness * cos(2.0 * M_PI_F * dot(heading, xz) / wavelength + phase));
}

// Wave trains running roughly one way (along x, within 35° of it), each shorter one a little
// less steep: wind on a lake, with long crests. The headings and lengths share no common
// measure, so the pattern doesn't visibly repeat. (Six trains spread over 130° were tried
// first: they wove a regular net.) Steepnesses are scaled so the whole has a slope of 1
// (root mean square). `drift` advances each train with deep-water dispersion (1 / √wavelength),
// leaving `drift == 0` bit-identical.
static float2 rippleWaves(float2 xz, float drift, GroundFootprint footprint, thread float& lost)
{
    const float scale = 0.6217;  // √(2 / Σ steepness²)
    const float w = -2.0 * M_PI_F * drift;
    float2 slope = 0.0;
    slope += rippleTrain(xz, float2(1.0000,  0.0000), 1.00, 1.00 * scale, 0.0 + w * 1.0000, footprint, lost);
    slope += rippleTrain(xz, float2(0.9703,  0.2419), 0.78, 0.95 * scale, 1.7 + w * 1.1323, footprint, lost);
    slope += rippleTrain(xz, float2(0.9816, -0.1908), 0.61, 0.90 * scale, 4.1 + w * 1.2804, footprint, lost);
    slope += rippleTrain(xz, float2(0.9063,  0.4226), 0.47, 0.85 * scale, 2.9 + w * 1.4586, footprint, lost);
    slope += rippleTrain(xz, float2(0.9336, -0.3584), 0.37, 0.80 * scale, 5.3 + w * 1.6440, footprint, lost);
    slope += rippleTrain(xz, float2(0.9945,  0.1045), 0.29, 0.70 * scale, 0.6 + w * 1.8570, footprint, lost);
    slope += rippleTrain(xz, float2(0.8480, -0.5299), 0.22, 0.60 * scale, 3.4 + w * 2.1320, footprint, lost);
    slope += rippleTrain(xz, float2(0.8192,  0.5736), 0.17, 0.50 * scale, 2.2 + w * 2.4254, footprint, lost);
    return slope;
}

// Circles spreading from `centre`, lower the further out, as a circular wave thins while
// it spreads (its height falls with the square root of the distance): half as steep 12
// wave lengths out as at the middle. `drift` expands rings outward by one wavelength per cycle.
static float2 rippleRings(float2 xz, float2 centre, float drift, GroundFootprint footprint, thread float& lost)
{
    float2 offset = xz - centre;
    float distance = length(offset);
    if (distance < 1e-6) return 0.0;
    float steepness = M_SQRT2_F / sqrt(1.0 + 0.25 * distance);
    return rippleTrain(offset, offset / distance, 1.0, steepness, -2.0 * M_PI_F * drift, footprint, lost);
}

// A random height at every whole-number point, blended smoothly between them ("value noise"),
// with its slope worked out alongside (Inigo Quilez, "Value noise derivatives").
static float2 noiseSlope(float2 at)
{
    float2 cell = floor(at);
    float2 f = at - cell;
    uint2 corner = uint2(int2(cell));
    float a = float(pcgHash(corner.x + pcgHash(corner.y)) >> 8) * (1.0 / 16777216.0);
    float b = float(pcgHash(corner.x + 1u + pcgHash(corner.y)) >> 8) * (1.0 / 16777216.0);
    float c = float(pcgHash(corner.x + pcgHash(corner.y + 1u)) >> 8) * (1.0 / 16777216.0);
    float d = float(pcgHash(corner.x + 1u + pcgHash(corner.y + 1u)) >> 8) * (1.0 / 16777216.0);
    float2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    float2 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
    float twist = a - b - c + d;
    return du * float2(b - a + twist * u.y, c - a + twist * u.x);
}

// Four layers of that noise, each finer and turned: an irregular, hammered surface.
// `drift` advects each octave downwind along +x (rotated by `rippleAngle`), leaving `drift == 0` bit-identical.
static float2 rippleChoppy(float2 xz, float drift, GroundFootprint footprint, thread float& lost)
{
    // 1 / the noise's own slope (about 0.61, root mean square), times 1 / √(Σ steepness²).
    const float scale = 1.64 * 0.6576;
    const float steepnesses[4] = {1.0, 0.8, 0.65, 0.5};
    float2 slope = 0.0;
    float wavelength = 1.0;
    for (uint i = 0; i < 4; i++) {
        float steepness = steepnesses[i] * scale;
        float shown = rippleShown(footprint, wavelength);
        lost += 0.61 * 0.61 * steepness * steepness * (1.0 - shown * shown);
        // The noise's cells are half a wave long. Each layer is turned by 37° and moved, so
        // their grids don't line up.
        float2 drifted = drift != 0.0 ? (xz - float2(drift * sqrt(wavelength), 0.0)) : xz;
        float2 at = drifted * (2.0 / wavelength) + float(i) * float2(17.3, 5.9);
        float2 turned = noiseSlope(float2(0.7986 * at.x - 0.6018 * at.y, 0.6018 * at.x + 0.7986 * at.y));
        slope += shown * steepness * float2(0.7986 * turned.x + 0.6018 * turned.y, -0.6018 * turned.x + 0.7986 * turned.y);
        wavelength *= 0.55;
    }
    return slope;
}

static bool hasRipples(constant GroundUniforms& ground)
{
    return ground.ripples > 0.0;
}

// The way the rippled ground faces at `p`, for a ray arriving along `direction` whose pixel is
// `width` wide there. `roughening` (out) is what to add to the squared spread of the ground's
// facets (GGX's α²) for the waves too small for the pixel to show: for GGX α² is about twice
// the variance of the slope along one axis, which is the variance of the whole slope.
static float3 rippledNormal(float3 p, float3 direction, float width, constant GroundUniforms& ground,
                            thread float& roughening)
{
    GroundFootprint footprint = groundFootprint(direction, width / ground.rippleSize);
    float2 xz = p.xz / ground.rippleSize;
    float lost = 0.0;
    float2 slope;
    const bool rotate = ground.ripplePattern != GroundRippleRings && ground.rippleAngle != 0.0;
    float ca = 1.0, sa = 0.0;
    if (rotate) {
        ca = cos(ground.rippleAngle);
        sa = sin(ground.rippleAngle);
        xz = float2(ca * xz.x + sa * xz.y, -sa * xz.x + ca * xz.y);
        footprint.along = float2(ca * footprint.along.x + sa * footprint.along.y,
                                 -sa * footprint.along.x + ca * footprint.along.y);
    }
    switch (ground.ripplePattern) {
        case GroundRippleRings:  slope = rippleRings(xz, ground.centre / ground.rippleSize, ground.ripplePhase, footprint, lost); break;
        case GroundRippleChoppy: slope = rippleChoppy(xz, ground.ripplePhase, footprint, lost); break;
        default:                 slope = rippleWaves(xz, ground.ripplePhase, footprint, lost); break;
    }
    if (rotate) {
        slope = float2(ca * slope.x - sa * slope.y, sa * slope.x + ca * slope.y);
    }
    roughening = ground.ripples * ground.ripples * lost;
    slope *= ground.ripples;
    return normalize(float3(-slope.x, 1.0, -slope.y));
}

// The ground's Roughness with `roughening` added to its α² (α = roughness²).
static float roughened(float roughness, float roughening)
{
    float alpha = roughness * roughness;
    return sqrt(sqrt(min(alpha * alpha + roughening, 1.0)));
}

#endif
