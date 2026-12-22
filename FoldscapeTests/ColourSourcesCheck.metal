// Test-only kernel: evaluates colourSources() at given points, so ColourSourcesTests can
// check which palette colour the fold history picks. Compiled into the test bundle's library.

#include "../Foldscape/Shaders/DistanceEstimate.h"

// One thread per point: writes its MaxPaletteColours weights, then trap, cavity, crease and the
// distance estimate there.
kernel void colourSourcesCheck(constant FractalUniforms& fractal [[buffer(0)]],
                               constant float4* points [[buffer(1)]],
                               constant float& falloff [[buffer(2)]],
                               constant float& foldBlend [[buffer(3)]],
                               device float* output [[buffer(4)]],
                               uint index [[thread_position_in_grid]])
{
    ColourSources sources = colourSources(points[index].xyz, fractal, falloff, foldBlend, true);
    device float* out = output + index * (MaxPaletteColours + 4);
    for (uint j = 0; j < MaxPaletteColours; j++) out[j] = sources.weights[j];
    out[MaxPaletteColours] = sources.trap;
    out[MaxPaletteColours + 1] = sources.cavity;
    out[MaxPaletteColours + 2] = sources.crease;
    out[MaxPaletteColours + 3] = distanceEstimate(points[index].xyz, fractal);
}
