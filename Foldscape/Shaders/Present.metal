// The last pass of each frame: the accumulated sum → the average → the post stack → the screen.
// The accumulation may be smaller than the screen (the quick preview while moving).
//
// Reads top to bottom like the post stack (docs/math.md, "Post"):
//   lens distortion + spectral/depth CA → exposure → optical bloom → vignette → tone curve
//   → grade → 5-point spline curve → grain → band highlight (the window only) → HDR highlights
//   → write
// Everything up to the tone curve is linear light; the grade, spline curve, and grain work on
// screen values (sRGB-encoded), where equal steps look equal, as in photo and video editors.
// The output is the window's drawable or an offscreen texture (PresentUniforms.output): usually
// linear light, which the GPU converts to the texture's encoding on write; sRGB-encoded values
// for a 16-bit PNG; or, for OpenEXR, the light before the tone curve.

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

// Hajime Uchimura's Gran Turismo curve (CEDEC 2017): preserves midtone linearity while
// rolling off highlights smoothly with a gentle toe.
static float3 uchimuraCurve(float3 x)
{
    const float P = 1.0;    // max display brightness
    const float a = 1.0;    // contrast
    const float m = 0.22;   // linear section start
    const float l = 0.4;    // linear section length
    const float c = 1.33;   // black tightness
    const float b = 0.0;    // pedestal
    const float l0 = ((P - m) * l) / a;
    const float S0 = m + l0;
    const float S1 = m + a * l0;
    const float C2 = (a * P) / (P - S1);
    const float CP = -C2 / P;

    float3 clamped = max(x, 0.0);
    float3 w0 = 1.0 - smoothstep(0.0, m, clamped);
    float3 w2 = step(m + l0, clamped);
    float3 w1 = 1.0 - w0 - w2;

    float3 T = m * pow(clamped / m, c) + b;
    float3 L = m + a * (clamped - m);
    float3 S = P - (P - S1) * exp(clamp(CP * (clamped - S0), -60.0, 0.0));
    return saturate(T * w0 + L * w1 + S * w2);
}

static float3 toneCurve(float3 x, ToneCurve curve)
{
    switch (curve) {
        case ToneCurveACES: return acesCurve(x);
        case ToneCurveAgX: return agxCurve(x);
        case ToneCurveFilmic: return filmicCurve(x);
        case ToneCurveUchimura: return uchimuraCurve(x);
    }
}

// MARK: 5-point monotone cubic spline (Fritsch–Carlson)
// Matches `ToneCurveSpline.Channel.evaluate(_:)` in Model/ToneCurveSpline.swift.

static float evaluateSpline(float x, constant float* y)
{
    float clamped = saturate(x);
    if (clamped <= 0.0) return saturate(y[0]);
    if (clamped >= 1.0) return saturate(y[4]);

    float d[4];
    d[0] = (y[1] - y[0]) * 4.0;
    d[1] = (y[2] - y[1]) * 4.0;
    d[2] = (y[3] - y[2]) * 4.0;
    d[3] = (y[4] - y[3]) * 4.0;

    float m[5];
    m[0] = d[0];
    m[4] = d[3];
    for (int i = 1; i < 4; i++) {
        m[i] = (d[i - 1] * d[i] <= 0.0) ? 0.0 : 0.5 * (d[i - 1] + d[i]);
    }
    for (int i = 0; i < 4; i++) {
        if (abs(d[i]) < 1e-6) {
            m[i] = 0.0;
            m[i + 1] = 0.0;
        } else {
            float a = m[i] / d[i];
            float b = m[i + 1] / d[i];
            float s2 = a * a + b * b;
            if (s2 > 9.0) {
                float tau = 3.0 * rsqrt(s2);
                m[i] = tau * a * d[i];
                m[i + 1] = tau * b * d[i];
            }
        }
    }

    float scaled = clamped * 4.0;
    int seg = min(int(scaled), 3);
    float t = scaled - float(seg);
    float t2 = t * t;
    float t3 = t2 * t;
    float h00 = 2.0 * t3 - 3.0 * t2 + 1.0;
    float h10 = t3 - 2.0 * t2 + t;
    float h01 = -2.0 * t3 + 3.0 * t2;
    float h11 = t3 - t2;
    float result = h00 * y[seg] + h10 * 0.25 * m[seg] + h01 * y[seg + 1] + h11 * 0.25 * m[seg + 1];
    return saturate(result);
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

// Film grain at `pixel`, `size` pixels per grain (at least 1).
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
// denoiser, OpenEXR, bloom mips) and tone-curve divisions never produce +INF or NaN.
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

// MARK: Optical Bloom (5-level Karis downsample + tent upsample pyramid; Jimenez 2014)

static inline float3 softThreshold(float3 colour, float threshold, float knee)
{
    float brightness = max(colour.r, max(colour.g, colour.b));
    if (brightness <= 1e-6) return float3(0.0);
    float soft = clamp(brightness - threshold + knee, 0.0, 2.0 * knee);
    soft = (soft * soft) / max(4.0 * knee, 1e-6);
    float contribution = max(soft, brightness - threshold) / brightness;
    return colour * max(contribution, 0.0);
}

static inline float karisWeight(float3 c)
{
    float luma = dot(c, float3(0.2126, 0.7152, 0.0722));
    return 1.0 / (1.0 + max(luma, 0.0));
}

static float3 bloomSourceLight(texture2d<float, access::sample> accumulation,
                               texture2d<float, access::sample> denoised,
                               constant BloomUniforms& bloom, float2 uv)
{
    constexpr sampler smooth(coord::normalized, filter::linear, address::clamp_to_edge);
    float3 c;
    if (bloom.denoisedWeight >= 1.0) {
        c = denoised.sample(smooth, uv).rgb / float(bloom.denoisedSampleCount);
    } else {
        c = accumulation.sample(smooth, uv).rgb / float(bloom.sampleCount);
        if (bloom.denoisedWeight > 0.0) {
            float3 d = denoised.sample(smooth, uv).rgb / float(bloom.denoisedSampleCount);
            c = mix(clamp(c, 0.0, halfFloatCap), d, bloom.denoisedWeight);
        }
    }
    c = clamp(c * bloom.exposureScale, 0.0, halfFloatCap);
    return softThreshold(c, bloom.threshold, bloom.knee);
}

// Prefilter + first half-resolution Karis-weighted downsample (suppresses single-pixel glints).
kernel void bloomPrefilter(texture2d<float, access::sample> accumulation [[texture(0)]],
                           texture2d<float, access::sample> denoised [[texture(1)]],
                           texture2d<float, access::write> output [[texture(2)]],
                           constant BloomUniforms& bloom [[buffer(0)]],
                           uint2 pixel [[thread_position_in_grid]])
{
    float2 outSize = float2(output.get_width(), output.get_height());
    float2 uv = (float2(pixel) + 0.5) / outSize;
    float2 texel = 0.5 / outSize;

    float3 c0 = bloomSourceLight(accumulation, denoised, bloom, uv + float2(-texel.x, -texel.y));
    float3 c1 = bloomSourceLight(accumulation, denoised, bloom, uv + float2( texel.x, -texel.y));
    float3 c2 = bloomSourceLight(accumulation, denoised, bloom, uv + float2(-texel.x,  texel.y));
    float3 c3 = bloomSourceLight(accumulation, denoised, bloom, uv + float2( texel.x,  texel.y));

    float w0 = karisWeight(c0), w1 = karisWeight(c1), w2 = karisWeight(c2), w3 = karisWeight(c3);
    float3 sum = (c0 * w0 + c1 * w1 + c2 * w2 + c3 * w3) / max(w0 + w1 + w2 + w3, 1e-6);
    output.write(float4(clamp(sum, 0.0, halfFloatCap), 1.0), pixel);
}

// Jimenez 13-tap downsample filter for mip levels 1…4.
kernel void bloomDownsample(texture2d<float, access::sample> source [[texture(0)]],
                            texture2d<float, access::write> output [[texture(1)]],
                            uint2 pixel [[thread_position_in_grid]])
{
    constexpr sampler smooth(coord::normalized, filter::linear, address::clamp_to_edge);
    float2 outSize = float2(output.get_width(), output.get_height());
    float2 srcTexel = 1.0 / float2(source.get_width(), source.get_height());
    float2 uv = (float2(pixel) + 0.5) / outSize;

    float3 a = source.sample(smooth, uv + float2(-2.0, -2.0) * srcTexel).rgb;
    float3 b = source.sample(smooth, uv + float2( 0.0, -2.0) * srcTexel).rgb;
    float3 c = source.sample(smooth, uv + float2( 2.0, -2.0) * srcTexel).rgb;
    float3 d = source.sample(smooth, uv + float2(-2.0,  0.0) * srcTexel).rgb;
    float3 e = source.sample(smooth, uv).rgb;
    float3 f = source.sample(smooth, uv + float2( 2.0,  0.0) * srcTexel).rgb;
    float3 g = source.sample(smooth, uv + float2(-2.0,  2.0) * srcTexel).rgb;
    float3 h = source.sample(smooth, uv + float2( 0.0,  2.0) * srcTexel).rgb;
    float3 i = source.sample(smooth, uv + float2( 2.0,  2.0) * srcTexel).rgb;

    float3 j = source.sample(smooth, uv + float2(-1.0, -1.0) * srcTexel).rgb;
    float3 k = source.sample(smooth, uv + float2( 1.0, -1.0) * srcTexel).rgb;
    float3 l = source.sample(smooth, uv + float2(-1.0,  1.0) * srcTexel).rgb;
    float3 m = source.sample(smooth, uv + float2( 1.0,  1.0) * srcTexel).rgb;

    float3 result = e * 0.125
        + (a + c + g + i) * 0.03125
        + (b + d + f + h) * 0.0625
        + (j + k + l + m) * 0.125;
    output.write(float4(clamp(result, 0.0, halfFloatCap), 1.0), pixel);
}

// 9-tap tent filter upsample, blended into the target mip weighted by bloom radius.
kernel void bloomUpsample(texture2d<float, access::sample> smaller [[texture(0)]],
                          texture2d<float, access::read_write> target [[texture(1)]],
                          constant BloomUniforms& bloom [[buffer(0)]],
                          uint2 pixel [[thread_position_in_grid]])
{
    constexpr sampler smooth(coord::normalized, filter::linear, address::clamp_to_edge);
    float2 outSize = float2(target.get_width(), target.get_height());
    float2 uv = (float2(pixel) + 0.5) / outSize;
    float2 d = (0.5 + bloom.radius) / float2(smaller.get_width(), smaller.get_height());

    float3 tent = smaller.sample(smooth, uv + float2(-d.x, -d.y)).rgb * 1.0
                + smaller.sample(smooth, uv + float2( 0.0, -d.y)).rgb * 2.0
                + smaller.sample(smooth, uv + float2( d.x, -d.y)).rgb * 1.0
                + smaller.sample(smooth, uv + float2(-d.x,  0.0)).rgb * 2.0
                + smaller.sample(smooth, uv).rgb * 4.0
                + smaller.sample(smooth, uv + float2( d.x,  0.0)).rgb * 2.0
                + smaller.sample(smooth, uv + float2(-d.x,  d.y)).rgb * 1.0
                + smaller.sample(smooth, uv + float2( 0.0,  d.y)).rgb * 2.0
                + smaller.sample(smooth, uv + float2( d.x,  d.y)).rgb * 1.0;
    tent *= (1.0 / 16.0);

    float3 existing = target.read(pixel).rgb;
    float spread = 0.25 + 0.75 * bloom.radius;
    target.write(float4(clamp(existing + tent * spread, 0.0, halfFloatCap), 1.0), pixel);
}

// MARK: The pass

// Outside a highlighted band the picture keeps this much of its light and of its colourfulness
// (step 70b-2): dark enough for the band to stand out, light enough to still see where it lies.
constant float bandSurroundLight = 0.4;
constant float bandSurroundChroma = 0.3;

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

// Radial barrel (>0) or pincushion (<0) lens distortion with automatic edge-fit scaling so
// corners never clip black or fold back at any aspect ratio. Identity when k == 0.
static inline float2 distortUV(float2 position, float aspect, float k)
{
    if (abs(k) < 1e-6) return position;
    float2 fromCentre = position - 0.5;
    float2 d = fromCentre * float2(aspect, 1.0);
    float rMax2 = max(0.25 * (aspect * aspect + 1.0), 1e-6);
    float rNorm2 = dot(d, d) / rMax2;
    float radial = (k > 0.0)
        ? (1.0 + k * rNorm2) / (1.0 + k)
        : 1.0 / (1.0 - k * rNorm2);
    return clamp(0.5 + fromCentre * radial, 0.0, 1.0);
}

// The band highlight (step 70b-2): how much of this pixel's colour is the hovered gradient
// stop's, 0…1. The driver image holds the driver's raw value and the gradient's share of the
// colour; the value goes through the gradient's Wrap or Clamp mapping, as gradientSample() in
// PathTracer.h maps it, to a place along the table of the stop's weights. Read at the nearest
// pixel: blending a surface's value with the sky's beside it would invent values at every edge.
static float bandWeight(texture2d<float, access::sample> driverImage,
                        texture2d<float, access::sample> weights,
                        constant PresentUniforms& present, float2 uv)
{
    constexpr sampler nearest(coord::normalized, filter::nearest, address::clamp_to_edge);
    constexpr sampler along(coord::normalized, filter::linear, address::clamp_to_edge);
    constexpr sampler around(coord::normalized, filter::linear, s_address::repeat, t_address::clamp_to_edge);
    float2 driver = driverImage.sample(nearest, uv).rg;
    if (present.gradientClamp != 0u) {
        float span = present.gradientMax - present.gradientMin;
        float w = abs(span) < 1e-4
            ? (driver.x >= present.gradientMin ? 1.0 : 0.0)
            : saturate((driver.x - present.gradientMin) / span);
        return weights.sample(along, float2(w, 0.5)).r * driver.y;
    }
    float u = fract(driver.x * present.gradientRepeat + present.gradientOffset);
    return weights.sample(around, float2(u, 0.5)).r * driver.y;
}

kernel void presentImage(texture2d<float, access::sample> accumulation [[texture(0)]],
                         texture2d<float, access::write> output [[texture(1)]],
                         texture2d<float, access::sample> denoised [[texture(2)]],
                         texture2d<float, access::sample> bloomTex [[texture(3)]],
                         texture2d<float, access::sample> driverImage [[texture(4)]],
                         texture2d<float, access::sample> bandWeights [[texture(5)]],
                         constant PresentUniforms& present [[buffer(0)]],
                         uint2 pixel [[thread_position_in_grid]])
{
    constexpr sampler smooth(coord::normalized, filter::linear, address::clamp_to_edge);
    float2 size = float2(output.get_width(), output.get_height());
    float2 position = (float2(pixel) + 0.5) / size;
    float aspect = size.x / max(size.y, 1.0);
    bool sameSize = accumulation.get_width() == output.get_width() && accumulation.get_height() == output.get_height();
    bool hasDistortion = present.debugView == DebugViewShaded && abs(present.lensDistortion) > 1e-6;
    float2 uv = hasDistortion ? distortUV(position, aspect, present.lensDistortion) : position;

    bool hasCA = present.debugView == DebugViewShaded
        && (present.chromaticAberration > 0.0 || present.depthAberration > 0.0);
    float3 colour;
    if (hasCA) {
        // Multi-tap spectral chromatic aberration anchored on green (550 nm), optionally coupled
        // to out-of-focus depth carried in accumulation.a.
        float disp = present.chromaticAberration;
        if (present.depthAberration > 0.0) {
            float avgDepth = accumulation.sample(smooth, uv).a / float(present.sampleCount);
            float defocus = saturate(abs(avgDepth - present.focusRatio) / max(present.focusRatio, 1e-3));
            disp += present.depthAberration * defocus;
        }
        float2 fromCentre = uv - 0.5;
        float r0 = finishedLight(accumulation, denoised, present, 0.5 + fromCentre * (1.0 + 0.35 * disp)).r;
        float r1 = finishedLight(accumulation, denoised, present, 0.5 + fromCentre * (1.0 + 0.85 * disp)).r;
        float r2 = finishedLight(accumulation, denoised, present, 0.5 + fromCentre * (1.0 + 1.35 * disp)).r;
        float g  = finishedLight(accumulation, denoised, present, uv).g;
        float b0 = finishedLight(accumulation, denoised, present, 0.5 + fromCentre * (1.0 - 0.35 * disp)).b;
        float b1 = finishedLight(accumulation, denoised, present, 0.5 + fromCentre * (1.0 - 0.85 * disp)).b;
        float b2 = finishedLight(accumulation, denoised, present, 0.5 + fromCentre * (1.0 - 1.35 * disp)).b;
        colour = float3(0.25 * r0 + 0.50 * r1 + 0.25 * r2,
                        g,
                        0.25 * b0 + 0.50 * b1 + 0.25 * b2);
    } else if (sameSize && !hasDistortion) {
        colour = finishedLight(accumulation, denoised, present, pixel);
    } else {
        colour = finishedLight(accumulation, denoised, present, uv);
    }
    // Debug colours are already what should be seen; post would shift them.
    if (present.debugView != DebugViewShaded) {
        output.write(float4(colour, 1.0), pixel);
        return;
    }

    colour *= present.exposureScale;
    if (present.bloom > 0.0) {
        colour += bloomTex.sample(smooth, uv).rgb * present.bloom;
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
    // Optional 5-point monotone cubic spline curve (Luma, then per-channel R, G, B).
    if (present.hasCurve != 0u) {
        screen.r = evaluateSpline(evaluateSpline(screen.r, present.curveAll), present.curveRed);
        screen.g = evaluateSpline(evaluateSpline(screen.g, present.curveAll), present.curveGreen);
        screen.b = evaluateSpline(evaluateSpline(screen.b, present.curveAll), present.curveBlue);
    }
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

    // The band highlight: the part one gradient stop colours keeps its colour and brightness, so
    // it can still be judged; everything else goes dim and nearly gray. A viewing aid in the
    // window only, after the whole post stack, so it looks the same under any grade.
    if (present.bandHighlight != 0u) {
        float inBand = bandWeight(driverImage, bandWeights, present, uv);
        float luma = dot(colour, float3(0.2126, 0.7152, 0.0722));
        float3 dimmed = mix(float3(luma), colour, bandSurroundChroma) * bandSurroundLight;
        colour = mix(dimmed, colour, inBand);
    }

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
