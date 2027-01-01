// Test-only kernel: the shader's gradient (gradientColour() in PathTracer.h) at given points of
// the ramp, so GradientAgreementTests can compare it with the inspector's strip (GradientRamp).
// Compiled into the test bundle's own library, not the app's.

#include "../Foldscape/Shaders/PathTracer.h"

// One thread per point u of the ramp. The test sends a material with repeat 1 and offset 0 (in
// Wrap mode) or custom min/max (in Clamp mode), so the driver value is points[index] itself.
kernel void gradientCheck(constant MaterialUniforms& material [[buffer(0)]],
                          constant float* points [[buffer(1)]],
                          device float4* colours [[buffer(2)]],
                          uint index [[thread_position_in_grid]])
{
    float3 emission = 0.0;
    const float driver = points[index];
    colours[index] = float4(gradientBlend(driver, driver, material, emission), 0.0);
}

// One thread per pair of driver values: the crossfade between two gradient sources
// (gradientBlend() in PathTracer.h), which a Mixer or Timeline blend between two sources runs.
// Writes the colour, then the light the stops give off (their Emission).
kernel void gradientBlendCheck(constant MaterialUniforms& material [[buffer(0)]],
                               constant float2* drivers [[buffer(1)]],
                               device float4* colourThenEmission [[buffer(2)]],
                               uint index [[thread_position_in_grid]])
{
    float3 emission = 0.0;
    const float3 colour = gradientBlend(drivers[index].x, drivers[index].y, material, emission);
    colourThenEmission[2 * index] = float4(colour, 0.0);
    colourThenEmission[2 * index + 1] = float4(emission, 0.0);
}
