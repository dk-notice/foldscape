// The main kernel: one GPU thread per pixel, reading top to bottom like the algorithm:
// generate ray → march → shade (or sky, if the ray missed) → write the pixel.
// The debug views replace the shade stage with a picture of what the marcher did.
//
// Colours here are linear light (proportional to physical brightness), which is what
// lighting maths needs. The drawable is an sRGB texture, so the GPU converts to the
// screen's encoding when the pixel is written.

#include <metal_stdlib>
#include "SharedTypes.h"
#include "DistanceEstimate.h"
using namespace metal;

// Where the debug sky draws its sun, and where light comes from. One definition keeps
// the visible sun and the lighting in agreement.
static float3 sunDirection() { return normalize(float3(0.6, 0.45, -0.65)); }

// sRGB-encoded value (as picked in a colour picker) → linear light. The exact sRGB curve,
// so the GPU's encode on write gives back the original value.
static float3 linearFromSRGB(float3 c)
{
    return select(pow((c + 0.055) / 1.055, 2.4), c / 12.92, c <= 0.04045);
}

struct Ray {
    float3 origin;
    float3 direction;  // unit length
};

// A pinhole camera. The image is a rectangle one unit in front of the camera, spanning
// ±tan(fov/2) vertically and ±aspect·tan(fov/2) horizontally; each pixel's ray goes from
// the camera through that pixel's centre on the rectangle.
static Ray generateRay(uint2 pixel, uint2 resolution, constant CameraUniforms& camera)
{
    // +0.5 aims at the pixel's centre rather than its corner. ndc runs −1…1 across the image.
    float2 ndc = (float2(pixel) + 0.5) / float2(resolution) * 2.0 - 1.0;
    ndc.y = -ndc.y;  // texture rows count downwards; the camera's up is upwards
    float aspect = float(resolution.x) / float(resolution.y);
    float2 offset = ndc * camera.tanHalfFieldOfView * float2(aspect, 1.0);

    Ray ray;
    ray.origin = camera.position;
    ray.direction = normalize(camera.forward + offset.x * camera.right + offset.y * camera.up);
    return ray;
}

// A debug sky that makes the camera's orientation visible: blue above the horizon, brown
// below, a sun in a fixed direction, and a grid of lines every 15° of elevation and 30°
// of azimuth (compass direction). Moving the camera's position changes nothing here,
// because the sky is infinitely far away; only the ray's direction matters.
// `pixelAngle` is roughly how many radians one pixel covers, so lines stay 1–2 px wide.
static float3 sky(float3 direction, float pixelAngle)
{
    float elevation = asin(clamp(direction.y, -1.0, 1.0));  // −π/2 … π/2
    float azimuth = atan2(direction.x, direction.z);         // −π … π, 0 towards +z

    float3 colour;
    if (elevation >= 0.0) {
        colour = mix(float3(0.75, 0.85, 0.95), float3(0.20, 0.40, 0.80), sqrt(elevation / M_PI_2_F));
    } else {
        colour = mix(float3(0.45, 0.35, 0.25), float3(0.15, 0.10, 0.07), sqrt(-elevation / M_PI_2_F));
    }

    // Distance in radians to the nearest grid line. Azimuth lines crowd together towards
    // the poles, so their angular distance shrinks by cos(elevation).
    float elevationStep = M_PI_F / 12.0;  // 15°
    float azimuthStep = M_PI_F / 6.0;     // 30°
    float toElevationLine = abs(elevation - elevationStep * round(elevation / elevationStep));
    float toAzimuthLine = abs(azimuth - azimuthStep * round(azimuth / azimuthStep)) * cos(elevation);
    float width = 1.5 * pixelAngle;
    float line = max(1.0 - smoothstep(0.0, width, toElevationLine),
                     1.0 - smoothstep(0.0, width, toAzimuthLine));
    // The horizon is drawn bolder so "level" is easy to judge.
    float horizon = 1.0 - smoothstep(0.0, 2.0 * width, abs(elevation));
    colour = mix(colour, float3(1.0), 0.35 * line);
    colour = mix(colour, float3(1.0, 0.95, 0.6), horizon);

    float sunGlow = smoothstep(0.995, 0.9995, dot(direction, sunDirection()));
    colour = mix(colour, float3(1.0, 0.95, 0.8), sunGlow);

    // The colours above were picked by eye as screen values; convert so the sky looks
    // the same as before the drawable became sRGB.
    return linearFromSRGB(colour);
}

// Where a ray is inside the bounding ball: false if it misses, else the distances along
// the ray where it enters and leaves (entry clamped to 0 when the camera is inside).
// Solved via the ray's closest approach to the origin rather than the textbook quadratic,
// which loses all precision in float when the camera is far away (b² − c cancels).
static bool intersectBounds(Ray ray, thread float& tEnter, thread float& tExit)
{
    float tClosest = -dot(ray.origin, ray.direction);
    float3 closest = ray.origin + tClosest * ray.direction;
    float halfChordSquared = boundingRadius * boundingRadius - dot(closest, closest);
    if (halfChordSquared < 0.0) return false;
    float halfChord = sqrt(halfChordSquared);
    tEnter = max(tClosest - halfChord, 0.0);
    tExit = tClosest + halfChord;
    return tExit > 0.0;
}

// How close counts as "on the surface" at distance t along a ray: about one pixel's
// width there (from docs/math.md), so near detail stays sharp and far detail doesn't
// waste steps. The floor stops it shrinking below what float can resolve near p:
// floats carry about 7 significant digits, so the floor grows with |p|.
static float surfaceTolerance(float t, float3 p, float pixelAngle)
{
    return max(pixelAngle * t, 1e-6 * (1.0 + length(p)));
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
// A sphere needs 10–30.
constant uint maxSteps = 256;

// Sphere tracing (John C. Hart, 1996): the distance estimate says no surface is closer
// than d, so stepping d along the ray can never overshoot. Repeat until close enough.
static March march(Ray ray, float pixelAngle)
{
    March result = { 0.0, 0, MarchEnd::leftBounds };
    float tEnter, tExit;
    if (!intersectBounds(ray, tEnter, tExit)) return result;

    float t = tEnter;
    for (uint step = 1; step <= maxSteps; step++) {
        float3 p = ray.origin + t * ray.direction;
        float d = distanceEstimate(p);
        result.steps = step;
        // Inside on the first sample: there is no surface in front to find. (If the camera is
        // outside the bounding ball this would mean the ball doesn't hold the whole shape.)
        if (step == 1 && d < 0.0) {
            result.end = MarchEnd::startedInside;
            return result;
        }
        if (d < surfaceTolerance(t, p, pixelAngle)) {
            result.t = t;
            result.end = MarchEnd::hitSurface;
            return result;
        }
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
static float3 surfaceNormal(float3 p, float offset)
{
    const float2 k = float2(1.0, -1.0);
    return normalize(k.xyy * distanceEstimate(p + k.xyy * offset) +
                     k.yyx * distanceEstimate(p + k.yyx * offset) +
                     k.yxy * distanceEstimate(p + k.yxy * offset) +
                     k.xxx * distanceEstimate(p + k.xxx * offset));
}

// Plain matte lighting: direct sun, by how squarely the surface faces it (Lambert's
// cosine law), plus a weak sky fill that is strongest on upward-facing surfaces, so the
// shadow side isn't black. No shadows yet. Values are linear light.
static float3 shade(float3 normal)
{
    float3 albedo = float3(0.8);  // fraction of light the surface reflects
    float3 sunLight = float3(1.0, 0.95, 0.85);
    float3 skyLight = float3(0.25, 0.32, 0.45);
    float sunFacing = max(dot(normal, sunDirection()), 0.0);
    float skyFacing = 0.5 + 0.5 * normal.y;
    return albedo * (sunLight * sunFacing + skyLight * skyFacing);
}

// Shown wherever the camera is inside the shape, in every view, so it can't be mistaken
// for a rendering bug. Linear light.
constant float3 insideColour = float3(0.25, 0.0, 0.0);

// The normal at the point where the march stopped.
static float3 normalAtEnd(Ray ray, March marched, float pixelAngle)
{
    float3 p = ray.origin + marched.t * ray.direction;
    return surfaceNormal(p, normalOffset(marched.t, p, pixelAngle));
}

// The ordinary image: sky for a miss, lighting for a hit.
static float3 shadeOrSky(Ray ray, March marched, float pixelAngle)
{
    switch (marched.end) {
        case MarchEnd::leftBounds:    return sky(ray.direction, pixelAngle);
        case MarchEnd::startedInside: return insideColour;
        case MarchEnd::hitSurface:
        case MarchEnd::ranOutOfSteps: return shade(normalAtEnd(ray, marched, pixelAngle));
    }
}

// MARK: Debug views
//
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
static float3 normalsView(Ray ray, March marched, float pixelAngle)
{
    if (marched.end == MarchEnd::leftBounds) return debugBackground;
    if (marched.end == MarchEnd::startedInside) return insideColour;
    return linearFromSRGB(normalAtEnd(ray, marched, pixelAngle) * 0.5 + 0.5);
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
    return linearFromSRGB(inferno(mix(0.1, 1.0, x)));
}

// Depth relative to the camera's target distance, on a log scale: white at 0.7× the target
// distance, black at 1.4× (half an octave either side). A surface usually sits within that
// range of the target; a wider range left a sphere one flat grey. Following the target
// means the view still has contrast when the camera is a millionth of a unit away.
static float3 depthView(March marched, constant CameraUniforms& camera)
{
    if (marched.end == MarchEnd::leftBounds) return debugBackground;
    if (marched.end == MarchEnd::startedInside) return insideColour;
    float relative = log2(marched.t / camera.targetDistance);  // −½ … ½ is 0.7× … 1.4×
    float brightness = saturate(0.5 - relative);
    return float3(brightness * brightness);  // squared ≈ sRGB → linear, so grey steps look even
}

// The distance estimate itself, on a plane through the camera's target facing the camera:
// orange outside, blue inside, a white line on the surface (d = 0) and contour lines at a
// round spacing (1, 0.1, 0.01, …) chosen so 10–100 lines cross the screen. Evenly spaced
// lines mean the estimate grows at the right rate; bunched or missing lines mean it's off.
// Doesn't march: every pixel just evaluates the formula once on the plane.
static float3 distanceView(Ray ray, constant CameraUniforms& camera, float pixelAngle)
{
    float t = camera.targetDistance / dot(ray.direction, camera.forward);
    float d = distanceEstimate(ray.origin + t * ray.direction);

    float visibleHeight = 2.0 * camera.tanHalfFieldOfView * camera.targetDistance;
    float spacing = pow(10.0, floor(log10(visibleHeight))) / 10.0;
    float pixelSize = pixelAngle * t;  // world units per pixel on the plane

    float3 colour = linearFromSRGB(d < 0.0 ? float3(0.30, 0.50, 0.85) : float3(0.85, 0.55, 0.30));
    float toContour = abs(d - spacing * round(d / spacing));
    float contour = 1.0 - smoothstep(0.0, pixelSize, toContour);
    float surface = 1.0 - smoothstep(pixelSize, 2.5 * pixelSize, abs(d));
    colour = mix(colour, colour * 0.35, contour);
    return mix(colour, float3(1.0), surface);
}

kernel void renderFrame(texture2d<float, access::write> output [[texture(0)]],
                        constant FrameUniforms& frame [[buffer(0)]],
                        constant CameraUniforms& camera [[buffer(1)]],
                        uint2 pixel [[thread_position_in_grid]])
{
    Ray ray = generateRay(pixel, frame.resolution, camera);
    float pixelAngle = 2.0 * camera.tanHalfFieldOfView / float(frame.resolution.y);

    float3 colour;
    if (frame.debugView == DebugViewDistance) {
        colour = distanceView(ray, camera, pixelAngle);
    } else {
        March marched = march(ray, pixelAngle);
        switch (frame.debugView) {
            case DebugViewNormals: colour = normalsView(ray, marched, pixelAngle); break;
            case DebugViewSteps:   colour = stepsView(marched); break;
            case DebugViewDepth:   colour = depthView(marched, camera); break;
            default:               colour = shadeOrSky(ray, marched, pixelAngle); break;
        }
    }
    output.write(float4(colour, 1.0), pixel);
}
