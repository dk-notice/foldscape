// The last pass of each frame: the accumulated sum → the average → the screen.
// The accumulation may be smaller than the screen (the quick preview while moving).
//
// The output is the window's drawable, an sRGB texture, so the GPU converts linear light
// to the screen's encoding when the pixel is written.

#include <metal_stdlib>
#include "SharedTypes.h"
using namespace metal;

// Squeezes linear light of any brightness into the screen's 0…1, keeping highlights soft
// instead of clipping. Krzysztof Narkowicz's fit to the ACES film curve, as in the reference
// shader. Fixed for now; step 9's post stack makes exposure and the curve adjustable.
static float3 toneMap(float3 x)
{
    x *= 1.1;  // the reference's exposure
    return saturate((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14));
}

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
    if (present.denoisedWeight > 0.0) {
        float3 denoisedAverage = denoised.read(pixel).rgb / float(present.denoisedSampleCount);
        average = mix(average, denoisedAverage, present.denoisedWeight);
    }
    // Debug colours are already what should be seen; tone mapping would shift them.
    float3 colour = present.debugView == DebugViewShaded ? toneMap(average) : average;
    output.write(float4(colour, 1.0), pixel);
}
