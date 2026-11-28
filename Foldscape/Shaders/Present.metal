// The last pass of each frame: the accumulated sum → the average → the post stack → the screen.
// The accumulation may be smaller than the screen (the quick preview while moving).
//
// Reads top to bottom like the post stack (docs/math.md, "Post"):
//   average (+ denoised blend) → exposure → tone curve → write
// Everything up to the tone curve is linear light. The output is the window's drawable or an
// offscreen sRGB texture; the GPU converts linear light to the texture's encoding on write.

#include <metal_stdlib>
#include "SharedTypes.h"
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

// MARK: The pass

kernel void presentImage(texture2d<float, access::sample> accumulation [[texture(0)]],
                         texture2d<float, access::write> output [[texture(1)]],
                         texture2d<float, access::read> denoised [[texture(2)]],
                         constant PresentUniforms& present [[buffer(0)]],
                         uint2 pixel [[thread_position_in_grid]])
{
    // The quick preview accumulates at a lower resolution than the screen; stretch it with
    // bilinear filtering. At the same size, read the pixel exactly.
    float3 sum;
    if (accumulation.get_width() == output.get_width() && accumulation.get_height() == output.get_height()) {
        sum = accumulation.read(pixel).rgb;
    } else {
        constexpr sampler stretch(coord::normalized, filter::linear, address::clamp_to_edge);
        float2 position = (float2(pixel) + 0.5) / float2(output.get_width(), output.get_height());
        sum = accumulation.sample(stretch, position).rgb;
    }
    float3 average = sum / float(present.sampleCount);
    // The denoiser's picture, alone (while moving) or fading into the raw average as samples
    // build up (Renderer/ViewportRenderer.swift), at the output's size. It comes out scaled
    // like its input (MetalFX's preExposure only keeps its memory consistent between frames;
    // measured, step 6 note), so a denoised sum is divided here too.
    // The blend comes first: post works on the finished light, however it was made.
    if (present.denoisedWeight > 0.0) {
        float3 denoisedAverage = denoised.read(pixel).rgb / float(present.denoisedSampleCount);
        average = mix(average, denoisedAverage, present.denoisedWeight);
    }
    // Debug colours are already what should be seen; post would shift them.
    if (present.debugView != DebugViewShaded) {
        output.write(float4(average, 1.0), pixel);
        return;
    }
    float3 colour = toneCurve(average * present.exposureScale, present.toneCurve);
    output.write(float4(colour, 1.0), pixel);
}
