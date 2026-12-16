// Test-only kernel: the shader's gradient (gradientColour() in PathTracer.h) at given points of
// the ramp, so GradientAgreementTests can compare it with the inspector's strip (GradientRamp).
// Compiled into the test bundle's own library, not the app's.

#include "../Foldscape/Shaders/PathTracer.h"

// One thread per point u of the ramp. The test sends a material with repeat 1 and offset 0, so
// the formula's orbit value is u itself.
kernel void gradientCheck(constant MaterialUniforms& material [[buffer(0)]],
                          constant float* points [[buffer(1)]],
                          device float4* colours [[buffer(2)]],
                          uint index [[thread_position_in_grid]])
{
    ColourSources sources = {};
    sources.orbit = points[index];
    sources.cavity = points[index];
    sources.crease = points[index];
    float2 finish = 0.0;
    float3 emission = 0.0;
    colours[index] = float4(gradientColour(sources, material, finish, emission), 0.0);
}
