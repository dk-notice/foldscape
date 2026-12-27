// The debug views: pictures of what the marcher did, instead of the lit image.

#ifndef DebugViews_h
#define DebugViews_h

#include <metal_stdlib>
#include "SharedTypes.h"
#include "DistanceEstimate.h"
#include "Marcher.h"
#include "SRGB.h"
#include "Ground.h"
using namespace metal;


// The ground's distance along the ray where it comes before the marched surface (step 24b),
// else noGround. Debug views and the surface probe take one look, so a ground still dissolving
// in counts once at least half there (groundSeen).
static float groundBeforeShape(Ray ray, March marched, constant GroundUniforms& ground)
{
    if (marched.end == MarchEnd::startedInside) return noGround;
    float tGround = groundSeen(ray.origin, ray.direction, ground);
    float tShape = marched.end == MarchEnd::leftBounds ? noGround : marched.t;
    return tGround < tShape ? tGround : noGround;
}

// They show what the marcher did, using only what march() returns and the normal, so they
// work for any formula. Shared conventions: a miss is a flat dark background, inside the
// shape is insideColour.

constant float3 debugBackground = float3(0.02, 0.02, 0.03);

// Matplotlib's "inferno" colour map (black → purple → orange → pale yellow), which reads as
// "more" from dark to bright and survives colour blindness. A polynomial fit by Matt Zucker
// (shadertoy.com/view/WlfXRN, CC0). Output is sRGB-encoded, x in 0…1.
static float3 inferno(float x)
{
    const float3 c0 = float3(0.0002189403691192265, 0.001651004631001012, -0.01948089843709184);
    const float3 c1 = float3(0.1065134194856116, 0.5639564367884091, 3.932712388889277);
    const float3 c2 = float3(11.60249308247187, -3.972853965665698, -15.9423941062914);
    const float3 c3 = float3(-41.70399613139459, 17.43639888205313, 44.35414519872813);
    const float3 c4 = float3(77.162935699427, -33.40235894210092, -81.80730925738993);
    const float3 c5 = float3(-71.31942824499214, 32.62606426397723, 73.20951985803202);
    const float3 c6 = float3(25.13112622477341, -12.24266895238567, -23.07032500287172);
    x = saturate(x);
    return saturate(c0 + x * (c1 + x * (c2 + x * (c3 + x * (c4 + x * (c5 + x * c6))))));
}

// Normals as colour: each axis −1…1 becomes 0…1, so right-facing is red, up-facing green,
// +z-facing blue. The usual convention, picked as screen values.
static float3 normalsView(Ray ray, March marched, constant FractalUniforms& fractal, constant GroundUniforms& ground,
                          constant MaterialUniforms& material, float pixelAngle)
{
    float tGround = groundBeforeShape(ray, marched, ground);
    if (tGround < noGround) {
        float3 normal = groundNormal;
        if (hasRipples(ground)) {
            float unused;
            normal = rippledNormal(ray.origin + tGround * ray.direction, ray.direction, pixelAngle * tGround, ground, unused);
        }
        return decodeSRGB(normal * 0.5 + 0.5);
    }
    if (marched.end == MarchEnd::leftBounds) return debugBackground;
    if (marched.end == MarchEnd::startedInside) return insideColour;
    float3 p = ray.origin + marched.t * ray.direction;
    float tolerance = normalOffset(marched.t, p, pixelAngle);
    float3 normal = surfaceNormal(p, fractal, tolerance);
    if (material.bump > 0.0) {
        float3 pBump = onSurface(p, normal, fractal);
        normal = microBumpNormal(pBump, normal, -ray.direction, tolerance, fractal, material);
    }
    return decodeSRGB(normal * 0.5 + 0.5);
}

// Steps on a log scale, so 4, 16, 64, 256 are evenly spaced: a linear scale would leave
// a sphere's 10–30 steps all black. The ramp starts at 0.1, dark purple, so even one step
// stands apart from the background. Misses that marched show their steps too (grazing rays
// are expensive); a ray that never reached the bounding ball took none and stays background.
static float3 stepsView(March marched)
{
    if (marched.end == MarchEnd::startedInside) return insideColour;
    if (marched.end == MarchEnd::ranOutOfSteps) return float3(0.0, 1.0, 0.25);
    if (marched.steps == 0) return debugBackground;
    float x = log2(float(marched.steps)) / log2(float(maxSteps));
    return decodeSRGB(inferno(mix(0.1, 1.0, x)));
}

// Depth relative to the camera's target distance, on a log scale: white at 0.7× the target
// distance, black at 1.4× (half an octave either side). A surface usually sits within that
// range of the target; a wider range left a sphere one flat grey. Following the target
// means the view still has contrast when the camera is a millionth of a unit away.
static float3 depthView(Ray ray, March marched, constant CameraUniforms& camera, constant GroundUniforms& ground)
{
    float tGround = groundBeforeShape(ray, marched, ground);
    float t = tGround < noGround ? tGround : marched.t;
    if (tGround == noGround && marched.end == MarchEnd::leftBounds) return debugBackground;
    if (marched.end == MarchEnd::startedInside) return insideColour;
    float relative = log2(t / camera.targetDistance);  // −½ … ½ is 0.7× … 1.4×
    float brightness = saturate(0.5 - relative);
    return float3(brightness * brightness);  // squared ≈ sRGB → linear, so grey steps look even
}

// The distance estimate itself, on a plane through the camera's target facing the camera:
// orange outside, blue inside, a white line on the surface (d = 0) and contour lines at a
// round spacing (1, 0.1, 0.01, …) chosen so 10–100 lines cross the screen. Evenly spaced
// lines mean the estimate grows at the right rate; bunched or missing lines mean it's off.
// Doesn't march: every pixel just evaluates the formula once on the plane.
static float3 distanceView(Ray ray, constant CameraUniforms& camera, constant FractalUniforms& fractal, float pixelAngle)
{
    float t = camera.targetDistance / dot(ray.direction, camera.forward);
    float d = placedDistance(ray.origin + t * ray.direction, fractal);

    float visibleHeight = 2.0 * camera.tanHalfFieldOfView * camera.targetDistance;
    float spacing = pow(10.0, floor(log10(visibleHeight))) / 10.0;
    float pixelSize = pixelAngle * t;  // world units per pixel on the plane

    float3 colour = decodeSRGB(d < 0.0 ? float3(0.30, 0.50, 0.85) : float3(0.85, 0.55, 0.30));
    float toContour = abs(d - spacing * round(d / spacing));
    float contour = 1.0 - smoothstep(0.0, pixelSize, toContour);
    float surface = 1.0 - smoothstep(pixelSize, 2.5 * pixelSize, abs(d));
    colour = mix(colour, colour * 0.35, contour);
    return mix(colour, float3(1.0), surface);
}

// The Material Mask (Show Mask, step 70e-1): the base finish black, the accent white, the
// feather gray in even steps on screen. What isn't the fractal (sky, ground, camera inside) is
// a dark blue, so the black base still shows its outline.
constant float3 maskViewBackground = float3(0.004, 0.012, 0.045);

static float3 maskView(FirstHit hit)
{
    if (!hit.hitSurface || hit.mask < 0.0) return maskViewBackground;
    return decodeSRGB(float3(saturate(hit.mask)));
}

// The motion guide as colour: red right, green down, full strength at 16 pixels, on grey
// for no motion. Shows whether motion vectors follow the shape while orbiting.
static float3 motionView(float2 shift, uint2 resolution)
{
    float2 pixels = -shift * float2(resolution) / 16.0;  // this frame minus last
    return decodeSRGB(saturate(float3(0.5 + 0.5 * pixels.x, 0.5 + 0.5 * pixels.y, 0.5)));
}

#endif
