// Test-only kernel: evaluates the distance estimate at given points, so ExtendedStackTests can
// compare the kernel the renderer picks for a shape with the one compiled with every
// megastructure option (the extendedStack function constant).
// Compiled into the test bundle's own library, not the app's.

#include "../Foldscape/Shaders/DistanceEstimate.h"

// One thread per point; each point is given as a multiple of the shape's bounding radius, so
// the same points fill the ball whatever the shape's size.
kernel void extendedStackCheck(constant FractalUniforms& fractal [[buffer(0)]],
                               constant float4* points [[buffer(1)]],
                               device float* estimates [[buffer(2)]],
                               uint index [[thread_position_in_grid]])
{
    estimates[index] = distanceEstimate(points[index].xyz * boundingRadius(fractal), fractal);
}
