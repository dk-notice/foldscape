// The main kernel: one GPU thread per pixel, one sample per pass, reading top to bottom
// like the algorithm: generate ray → march → shade (or sky, if the ray missed) → accumulate.
// The debug views replace the shade stage with a picture of what the marcher did.
//
// Each pass adds one sample to a running sum per pixel (the accumulation image);
// Present.metal divides by the count and puts the average on screen. Colours here are
// linear light (proportional to physical brightness), which is what lighting maths and
// averaging need.

#include <metal_stdlib>
#include "SharedTypes.h"
#include "DistanceEstimate.h"
#include "Random.h"
using namespace metal;

// The light: a low sun and the sky, as in reference/shadertoy/kifs_preview.glsl, so the
// Shaded view can be compared with the reference. One sun direction is shared by the sky's
// glow and the lighting, so the visible sun and the light agree. Values are linear light.
static float3 sunDirection() { return normalize(float3(0.75, 0.32, -0.55)); }
constant float3 sunLight = float3(1.0, 0.82, 0.62) * 3.0;  // warm, and bright enough to need tone mapping
constant float3 skyLight = float3(0.32, 0.42, 0.58);        // cool fill from the whole sky
constant float3 bounceLight = float3(0.55, 0.38, 0.26);     // warm light reflected up from the ground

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
// the camera through a point inside that pixel on the rectangle. `subpixel` is that point,
// 0…1 across the pixel (0.5, 0.5 is its centre).
static Ray generateRay(uint2 pixel, float2 subpixel, uint2 resolution, constant CameraUniforms& camera)
{
    // ndc runs −1…1 across the image.
    float2 ndc = (float2(pixel) + subpixel) / float2(resolution) * 2.0 - 1.0;
    ndc.y = -ndc.y;  // texture rows count downwards; the camera's up is upwards
    float aspect = float(resolution.x) / float(resolution.y);
    float2 offset = ndc * camera.tanHalfFieldOfView * float2(aspect, 1.0);

    Ray ray;
    ray.origin = camera.position;
    ray.direction = normalize(camera.forward + offset.x * camera.right + offset.y * camera.up);
    return ray;
}

// A soft sky: warm haze at the horizon to cool blue overhead, with a glow around the sun.
// From the reference shader. Only the ray's direction matters: the sky is infinitely far away.
static float3 sky(float3 direction)
{
    float3 colour = mix(float3(0.78, 0.70, 0.62), float3(0.36, 0.46, 0.62),
                        saturate(direction.y * 0.6 + 0.5)) * 0.55;
    return colour + sunLight * 0.08 * pow(max(dot(direction, sunDirection()), 0.0), 24.0);
}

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
static March march(Ray ray, constant FractalUniforms& fractal, float pixelAngle)
{
    March result = { 0.0, 0, MarchEnd::leftBounds };
    float tEnter, tExit;
    if (!intersectBounds(ray, fractal, tEnter, tExit)) return result;

    float t = tEnter;
    for (uint step = 1; step <= maxSteps; step++) {
        float3 p = ray.origin + t * ray.direction;
        float d = distanceEstimate(p, fractal);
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
static float3 surfaceNormal(float3 p, constant FractalUniforms& fractal, float offset)
{
    const float2 k = float2(1.0, -1.0);
    return normalize(k.xyy * distanceEstimate(p + k.xyy * offset, fractal) +
                     k.yyx * distanceEstimate(p + k.yyx * offset, fractal) +
                     k.yxy * distanceEstimate(p + k.yxy * offset, fractal) +
                     k.xxx * distanceEstimate(p + k.xxx * offset, fractal));
}

// How much of the sun reaches point p, from 0 (fully shadowed) to 1, with soft edges.
// March towards the sun like the main marcher; a near miss at distance h after travelling t
// means the surface blocks roughly the fraction of the sun's disc that h/t is short of.
// k sets the sun's apparent size: bigger k, harder shadows. Source: Inigo Quilez, "soft
// shadows in raymarched SDFs" (iquilezles.org/articles/rmshadows).
// `start` is about a pixel's width at p, so the first step clears the surface's own
// tolerance band, and shadows stay sharp however close the camera is.
constant uint maxShadowSteps = 128;
static float sunVisibility(float3 p, constant FractalUniforms& fractal, float start)
{
    Ray toSun = { p, sunDirection() };
    // Usually p is inside the ball and this just finds the exit. From far away the start
    // offset (a pixel's width) can put p outside it; a ray that then misses the ball sees open sky.
    float tEnter, tExit;
    if (!intersectBounds(toSun, fractal, tEnter, tExit)) return 1.0;
    const float k = 10.0;
    float visible = 1.0;
    float t = start;
    for (uint step = 0; step < maxShadowSteps && t < tExit; step++) {
        float h = distanceEstimate(p + t * toSun.direction, fractal);
        visible = min(visible, k * h / t);
        if (visible < 0.001) break;
        // At least `start`, so the march can't stall on the surface; at most a fifteenth of
        // the bounding ball, so a thin blocker can't be stepped past between samples.
        t += clamp(h, start, boundingRadius(fractal) / 15.0);
    }
    return saturate(visible);
}

// Ambient occlusion: how much nearby surface hides the sky from p, from 0 (fully hidden)
// to 1 (open). Samples the distance at a few points out along the normal; where the
// distance is less than how far out the sample is, other surface is crowding in.
// From the reference shader, but with the sample spacing proportional to the distance from
// the camera (the reference's spacing at its default distance of 2.3), so crevices darken
// the same way at any zoom, matching the fractal's self-similarity.
static float ambientOcclusion(float3 p, float3 normal, constant FractalUniforms& fractal, float distanceFromCamera)
{
    float reach = 0.0235 * distanceFromCamera;  // outermost sample
    float occlusion = 0.0;
    float weight = 1.0;
    for (uint i = 0; i < 5; i++) {
        float h = reach * (0.074 + 0.926 * float(i) / 4.0);
        occlusion += (h - distanceEstimate(p + h * normal, fractal)) / reach * weight;
        weight *= 0.75;
    }
    return saturate(1.0 - 0.19 * occlusion);
}

// Matte lighting from the reference shader: direct sun (Lambert's cosine law) with soft
// shadows, a sky fill strongest on upward-facing surfaces, and warm ground bounce on
// downward-facing ones, both dimmed by ambient occlusion. The sandstone colour runs from
// dark to light with the orbit trap. Values are linear light.
static float3 shade(float3 p, float3 normal, constant FractalUniforms& fractal, float offset, float distanceFromCamera)
{
    float3 albedo = mix(float3(0.55, 0.36, 0.26), float3(0.86, 0.75, 0.61), orbitTrap(p, fractal));
    float sunFacing = max(dot(normal, sunDirection()), 0.0);
    if (sunFacing > 0.0) sunFacing *= sunVisibility(p + 2.0 * offset * normal, fractal, 2.0 * offset);
    float open = ambientOcclusion(p, normal, fractal, distanceFromCamera);
    float skyFacing = 0.5 + 0.5 * normal.y;
    float groundFacing = saturate(-normal.y);
    return albedo * (sunLight * sunFacing
                     + skyLight * skyFacing * open * 0.9
                     + bounceLight * groundFacing * open * 0.35);
}

// Shown wherever the camera is inside the shape, in every view, so it can't be mistaken
// for a rendering bug. Linear light.
constant float3 insideColour = float3(0.25, 0.0, 0.0);

// The normal at the point where the march stopped.
static float3 normalAtEnd(Ray ray, March marched, constant FractalUniforms& fractal, float pixelAngle)
{
    float3 p = ray.origin + marched.t * ray.direction;
    return surfaceNormal(p, fractal, normalOffset(marched.t, p, pixelAngle));
}

// The ordinary image, in linear light: sky for a miss, lighting for a hit. Tone mapping
// happens in presentImage, after averaging: the average of tone-mapped samples would not
// be the tone-mapped average.
static float3 shadeOrSky(Ray ray, March marched, constant FractalUniforms& fractal, float pixelAngle)
{
    switch (marched.end) {
        case MarchEnd::leftBounds:    return sky(ray.direction);
        case MarchEnd::startedInside: return insideColour;
        case MarchEnd::hitSurface:
        case MarchEnd::ranOutOfSteps: {
            float3 p = ray.origin + marched.t * ray.direction;
            float offset = normalOffset(marched.t, p, pixelAngle);
            return shade(p, surfaceNormal(p, fractal, offset), fractal, offset, marched.t);
        }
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
static float3 normalsView(Ray ray, March marched, constant FractalUniforms& fractal, float pixelAngle)
{
    if (marched.end == MarchEnd::leftBounds) return debugBackground;
    if (marched.end == MarchEnd::startedInside) return insideColour;
    return linearFromSRGB(normalAtEnd(ray, marched, fractal, pixelAngle) * 0.5 + 0.5);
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
static float3 distanceView(Ray ray, constant CameraUniforms& camera, constant FractalUniforms& fractal, float pixelAngle)
{
    float t = camera.targetDistance / dot(ray.direction, camera.forward);
    float d = distanceEstimate(ray.origin + t * ray.direction, fractal);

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

// Adds this sample to the pixel's running sum. The first sample after a reset overwrites
// whatever an earlier scene left there. A sum (not a running average) in 32-bit float keeps
// full precision for millions of samples; the alpha channel is unused.
static void accumulate(texture2d<float, access::read_write> accumulation, uint2 pixel,
                       float3 colour, uint sampleIndex)
{
    float3 sum = sampleIndex == 0 ? colour : accumulation.read(pixel).rgb + colour;
    accumulation.write(float4(sum, 1.0), pixel);
}

// Where inside the pixel this sample's ray goes. The first sample after a reset aims at the
// centre, so a one-sample image (every debug view, the Normals reference image) is exactly
// the unjittered one. Later samples spread uniformly over the pixel, so the average
// smooths edges: each pixel ends up as the mean of what it covers (anti-aliasing).
static float2 subpixelOffset(uint2 pixel, uint sampleIndex)
{
    if (sampleIndex == 0) return float2(0.5);
    RandomStream random(pixel, sampleIndex);
    return random.next2();
}

kernel void renderSample(texture2d<float, access::read_write> accumulation [[texture(0)]],
                         constant FrameUniforms& frame [[buffer(0)]],
                         constant CameraUniforms& camera [[buffer(1)]],
                         constant FractalUniforms& fractal [[buffer(2)]],
                         uint2 pixel [[thread_position_in_grid]])
{
    // dispatchThreads never runs threads past the image's edge, so no bounds check.
    Ray ray = generateRay(pixel, subpixelOffset(pixel, frame.sampleIndex), frame.resolution, camera);
    float pixelAngle = 2.0 * camera.tanHalfFieldOfView / float(frame.resolution.y);

    float3 colour;
    if (frame.debugView == DebugViewDistance) {
        colour = distanceView(ray, camera, fractal, pixelAngle);
    } else {
        March marched = march(ray, fractal, pixelAngle);
        switch (frame.debugView) {
            case DebugViewNormals: colour = normalsView(ray, marched, fractal, pixelAngle); break;
            case DebugViewSteps:   colour = stepsView(marched); break;
            case DebugViewDepth:   colour = depthView(marched, camera); break;
            default:               colour = shadeOrSky(ray, marched, fractal, pixelAngle); break;
        }
    }
    accumulate(accumulation, pixel, colour, frame.sampleIndex);
}
