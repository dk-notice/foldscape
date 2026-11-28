// Step 0 placeholder: fills the window with a gradient to prove the pipeline works
// end to end (Swift fills FrameUniforms → GPU reads it → pixels appear).
// Step 1 replaces this with the ray-marcher, using the same pattern.

#include <metal_stdlib>
#include "SharedTypes.h"
using namespace metal;

// A compute kernel runs once per pixel. `pixel` says which one this thread owns.
kernel void drawGradient(texture2d<float, access::write> output [[texture(0)]],
                         constant FrameUniforms& frame [[buffer(0)]],
                         uint2 pixel [[thread_position_in_grid]])
{
    // uv runs 0→1 across the image whatever its size, so the gradient always fills
    // the window exactly. +0.5 samples the pixel's centre rather than its corner.
    float2 uv = (float2(pixel) + 0.5) / float2(frame.resolution);

    // A slow blue pulse shows the render loop is redrawing every frame.
    float pulse = 0.5 + 0.5 * sin(frame.time);

    output.write(float4(uv.x, uv.y, 0.6 * pulse, 1.0), pixel);
}
