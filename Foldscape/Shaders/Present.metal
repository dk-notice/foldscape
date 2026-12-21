// The last pass of each frame: the accumulated sum → the average → the post stack → the screen.
// The accumulation may be smaller than the screen (the quick preview while moving).
//
// Reads top to bottom like the post stack (docs/math.md, "Post"):
//   average (+ denoised blend, at three points for chromatic aberration) → exposure → glow → vignette
//   → tone curve → grade → grain → HDR highlights → write
// Everything up to the tone curve is linear light; the grade and grain work on screen values
// (sRGB-encoded), where equal steps look equal, as in photo and video editors. The output is the window's drawable or an
// offscreen texture (PresentUniforms.output): usually linear light, which the GPU converts to
// the texture's encoding on write; sRGB-encoded values for a 16-bit PNG; or, for OpenEXR, the
// light before the tone curve.

#include <metal_stdlib>
#include "SharedTypes.h"
#include "Random.h"
#include "SRGB.h"
using namespace metal;

// MARK: Tone curves
// Each squeezes linear light of any brightness into 0…1 (linear), keeping highlights soft
// instead of clipping.

// Krzysztof Narkowicz's fit to the ACES film curve, as in the reference shader.
static float3 acesCurve(float3 x)
{
    return saturate((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14));
}

// Troy Sobotka's AgX, in Benjamin Wrensch's compact form ("Minimal AgX implementation",
// iolite-engine.com, 2023): squeeze the colour towards grey a little (so bright saturated
// light desaturates towards white), take log₂ over a fixed 16.5-stop range, apply a fitted
// S-curve, undo the squeeze. The S-curve's output is display-encoded (power 2.2).
static float3 agxCurve(float3 x)
{
    // Columns, as in the GLSL original.
    const float3x3 inset = float3x3(float3(0.842479062253094, 0.0423282422610123, 0.0423756549057051),
                                    float3(0.0784335999999992, 0.878468636469772, 0.0784336),
                                    float3(0.0792237451477643, 0.0791661274605434, 0.879142973793104));
    const float3x3 outset = float3x3(float3(1.19687900512017, -0.0528968517574562, -0.0529716355144438),
                                     float3(-0.0980208811401368, 1.15190312990417, -0.0980434501171241),
                                     float3(-0.0990297440797205, -0.0989611768448433, 1.15107367264116));
    const float minEV = -12.47393, maxEV = 4.026069;
    float3 v = inset * max(x, 1e-10);
    v = (clamp(log2(v), minEV, maxEV) - minEV) / (maxEV - minEV);
    float3 v2 = v * v, v4 = v2 * v2;
    v = 15.5 * v4 * v2 - 40.14 * v4 * v + 31.96 * v4 - 6.868 * v2 * v + 0.4298 * v2 + 0.1191 * v - 0.00232;
    v = outset * v;
    return pow(saturate(v), 2.2);
}

// John Hable's filmic curve from Uncharted 2 ("Filmic Tonemapping Operators", filmicworlds.com,
// 2010), with his constants: white point 11.2 and ×2 exposure bias, so mid-grey lands near ACES's.
static float3 hablePartial(float3 x)
{
    const float a = 0.15, b = 0.50, c = 0.10, d = 0.20, e = 0.02, f = 0.30;
    return (x * (a * x + c * b) + d * e) / (x * (a * x + b) + d * f) - e / f;
}

static float3 filmicCurve(float3 x)
{
    return saturate(hablePartial(2.0 * x) / hablePartial(float3(11.2)));
}

static float3 toneCurve(float3 x, ToneCurve curve)
{
    switch (curve) {
        case ToneCurveACES: return acesCurve(x);
        case ToneCurveAgX: return agxCurve(x);
        case ToneCurveFilmic: return filmicCurve(x);
        case ToneCurveReinhard: return x / (1.0 + x);
        case ToneCurveNone: return saturate(x);
    }
}

// MARK: Grain

// One random value in −0.5…0.5 per point of a grid.
static float grainAt(int2 point)
{
    // Static per-pixel PCG hash (independent of path-tracing Sobol samples) so film grain stays
    // fixed while the picture refines and bit-identical across sampler changes.
    uint h = pcgHash(uint(point.x) + pcgHash(uint(point.y) + pcgHash(0x9e3779b9u)));
    return float(h) / 4294967296.0 - 0.5;
}

// Film grain at `pixel`, `size` pixels per grain (at least 1). At size 1 every pixel gets its
// own value (step 9's grain, unchanged). Larger, the values sit on a grid `size` pixels apart,
// placed so that size 1 lands exactly on the pixels, and are blended smoothly in between: a
// picture twice as tall gets grains twice as wide, so grain looks the same at any size.
// Blending four random values evens them out (their spread shrinks most midway between grid
// points), so the blend is divided by the length of its weights: the spread is the same
// everywhere and at every size, with no grid pattern in the grain's strength.
static float grain(uint2 pixel, float size)
{
    if (size <= 1.0) return grainAt(int2(pixel));
    float2 p = (float2(pixel) + 0.5) / size - 0.5;
    float2 cell = floor(p);
    float2 f = p - cell;
    f = f * f * (3.0 - 2.0 * f);  // smoothstep: no creases along the grid lines
    int2 c = int2(cell);
    float4 w = float4((1.0 - f.x) * (1.0 - f.y), f.x * (1.0 - f.y), (1.0 - f.x) * f.y, f.x * f.y);
    float4 values = float4(grainAt(c), grainAt(c + int2(1, 0)), grainAt(c + int2(0, 1)), grainAt(c + int2(1, 1)));
    return dot(w, values) / length(w);
}

// Half-float max is 65,504; clamp below it with headroom so rgba16Float outputs (MetalFX
// denoiser, OpenEXR) and tone-curve divisions never produce +INF or NaN.
constant float halfFloatCap = 65000.0;

// Turns the running sample sum into a finite, half-float-safe average for MetalFX, so bright
// specular highlights or large sample counts never overflow its rgba16Float output.
kernel void prepareDenoiserInput(texture2d<float, access::read> accumulation [[texture(0)]],
                                 texture2d<float, access::write> input [[texture(1)]],
                                 constant uint& sampleCount [[buffer(0)]],
                                 uint2 pixel [[thread_position_in_grid]])
{
    float3 average = accumulation.read(pixel).rgb / float(max(sampleCount, 1u));
    input.write(float4(clamp(average, 0.0, halfFloatCap), 1.0), pixel);
}

// MARK: The pass

// The finished light at `position` (0…1 across the output): the average of the samples,
// blended with the denoiser's picture. The blend comes before everything else: post works on
// the finished light, however it was made.
static float3 finishedLight(texture2d<float, access::sample> accumulation,
                            texture2d<float, access::sample> denoised,
                            constant PresentUniforms& present, float2 position)
{
    constexpr sampler smooth(coord::normalized, filter::linear, address::clamp_to_edge);
    if (present.denoisedWeight >= 1.0) {
        return denoised.sample(smooth, position).rgb / float(present.denoisedSampleCount);
    }
    float3 average = accumulation.sample(smooth, position).rgb / float(present.sampleCount);
    if (present.denoisedWeight > 0.0) {
        float3 denoisedAverage = denoised.sample(smooth, position).rgb / float(present.denoisedSampleCount);
        average = mix(clamp(average, 0.0, halfFloatCap), denoisedAverage, present.denoisedWeight);
    }
    return average;
}

// The same, read exactly at one pixel: the accumulation is the output's size and nothing is shifted.
static float3 finishedLight(texture2d<float, access::sample> accumulation,
                            texture2d<float, access::sample> denoised,
                            constant PresentUniforms& present, uint2 pixel)
{
    if (present.denoisedWeight >= 1.0) {
        return denoised.read(pixel).rgb / float(present.denoisedSampleCount);
    }
    float3 average = accumulation.read(pixel).rgb / float(present.sampleCount);
    if (present.denoisedWeight > 0.0) {
        float3 denoisedAverage = denoised.read(pixel).rgb / float(present.denoisedSampleCount);
        average = mix(clamp(average, 0.0, halfFloatCap), denoisedAverage, present.denoisedWeight);
    }
    return average;
}

kernel void presentImage(texture2d<float, access::sample> accumulation [[texture(0)]],
                         texture2d<float, access::write> output [[texture(1)]],
                         texture2d<float, access::sample> denoised [[texture(2)]],
                         constant PresentUniforms& present [[buffer(0)]],
                         uint2 pixel [[thread_position_in_grid]])
{
    float2 size = float2(output.get_width(), output.get_height());
    float2 position = (float2(pixel) + 0.5) / size;
    // The denoiser's picture, alone (while moving) or fading into the raw average as samples
    // build up (Renderer/ViewportRenderer.swift), is at the output's size. `prepareDenoiserInput`
    // pre-averages and clamps the input with `preExposure = 1`, so `denoisedSampleCount` is 1.
    // The quick preview accumulates at a lower resolution than the screen and is stretched
    // with bilinear filtering; at the same size each pixel is read exactly.
    bool sameSize = accumulation.get_width() == output.get_width() && accumulation.get_height() == output.get_height();
    float3 colour;
    if (present.debugView == DebugViewShaded && present.chromaticAberration > 0.0) {
        // Chromatic aberration: a lens bends red a little less than green and blue a little
        // more, so each colour's image has a slightly different size. Drawn by reading red and
        // blue from points scaled away from / towards the centre (as in the reference shader).
        float2 fromCentre = position - 0.5;
        colour.r = finishedLight(accumulation, denoised, present, 0.5 + fromCentre * (1.0 + present.chromaticAberration)).r;
        colour.g = finishedLight(accumulation, denoised, present, position).g;
        colour.b = finishedLight(accumulation, denoised, present, 0.5 + fromCentre * (1.0 - present.chromaticAberration)).b;
    } else if (sameSize) {
        colour = finishedLight(accumulation, denoised, present, pixel);
    } else {
        colour = finishedLight(accumulation, denoised, present, position);
    }
    // Debug colours are already what should be seen; post would shift them.
    if (present.debugView != DebugViewShaded) {
        output.write(float4(colour, 1.0), pixel);
        return;
    }

    colour *= present.exposureScale;
    // Glow (step 25b): the camera ray's glow, averaged like the light, in its own colour. Added
    // after exposure, so it keeps its strength whatever the exposure; before the vignette and the
    // tone curve, like light.
    if (any(present.glowLight > 0.0)) {
        constexpr sampler smooth(coord::normalized, filter::linear, address::clamp_to_edge);
        float2 glowPos = any(present.glowJitterOffset != 0.0)
            ? position + present.glowJitterOffset / float2(accumulation.get_width(), accumulation.get_height())
            : position;
        colour += present.glowLight * accumulation.sample(smooth, glowPos).a / float(present.sampleCount);
    }
    // Vignette: the reference shader's falloff, 1 in the middle to 0.45 at the corners, raised
    // to a power so 0 is off and 2 is twice as many stops. Applied to light (before the tone
    // curve) as a lens would, so bright corners still roll off softly.
    if (present.vignette > 0.0) {
        float edge = 16.0 * position.x * position.y * (1.0 - position.x) * (1.0 - position.y);
        colour *= pow(0.45 + 0.55 * pow(edge, 0.2), present.vignette);
    }
    if (present.output == PresentOutputSceneLight) {
        output.write(float4(clamp(colour, 0.0, halfFloatCap), 1.0), pixel);
        return;
    }
    colour = toneCurve(clamp(colour, 0.0, halfFloatCap), present.toneCurve);

    float3 screen = encodeSRGB(colour);
    // Lift, gamma, gain (Model/Grade): shadows, midtones, highlights, per channel.
    screen = present.gain * (screen + present.lift * (1.0 - screen));
    screen = pow(max(screen, 0.0), present.inverseGamma);
    // Grain: random brightness from the pixel's position only (no clock), so offscreen
    // renders repeat exactly and the pattern stays put while the picture refines. The same
    // for all three channels, like the silver grains of black-and-white film.
    if (present.grain > 0.0) {
        screen += grain(pixel, present.grainSize) * present.grain;
    }
    if (present.output == PresentOutputEncoded) {
        output.write(float4(saturate(screen), 1.0), pixel);
        return;
    }
    colour = decodeSRGB(saturate(screen));

    // HDR: on a screen that can show light brighter than white, stretch the top half of the
    // picture's brightness (linear 0.5…1, the brightest quarter of screen values) up to the
    // headroom. Below 0.5 nothing moves, so midtones, shadows and the grade look exactly as on
    // an ordinary screen; the stretch grows as t⁴, so it starts flat (no visible kink) and
    // only the brightest highlights reach the full headroom. It scales all three channels by
    // the same factor, judged on the brightest one, so highlights keep their hue.
    if (present.headroom > 1.0) {
        float brightest = max(colour.r, max(colour.g, colour.b));
        float t = saturate((brightest - 0.5) / 0.5);
        float stretched = brightest + (present.headroom - 1.0) * (t * t) * (t * t);
        colour *= brightest > 0.0 ? stretched / brightest : 1.0;
    }
    output.write(float4(colour, 1.0), pixel);
}
