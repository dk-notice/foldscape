// The last pass of each frame: the accumulated sum → the average → the screen.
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

kernel void presentImage(texture2d<float, access::read> accumulation [[texture(0)]],
                         texture2d<float, access::write> output [[texture(1)]],
                         constant PresentUniforms& present [[buffer(0)]],
                         uint2 pixel [[thread_position_in_grid]])
{
    float3 average = accumulation.read(pixel).rgb / float(present.sampleCount);
    // Debug colours are already what should be seen; tone mapping would shift them.
    float3 colour = present.debugView == DebugViewShaded ? toneMap(average) : average;
    output.write(float4(colour, 1.0), pixel);
}
