// Test-only kernel: evaluates the distance estimate on shells around the bounding ball, so
// BoundingBallTests can check that no part of the shape lies outside it.
// Compiled into the test bundle's own library, not the app's.

#include "../Foldscape/Shaders/DistanceEstimate.h"

// The shells' radii, as multiples of the bounding radius.
constant float shellFactors[] = { 1.0, 1.1, 1.5, 3.0 };

// One thread per sample: `pointsPerShell` directions spread evenly over the sphere
// (a Fibonacci spiral) on each shell. Writes the estimate there; every one must be positive.
kernel void boundingBallCheck(constant FractalUniforms& fractal [[buffer(0)]],
                              constant uint& pointsPerShell [[buffer(1)]],
                              device float* estimates [[buffer(2)]],
                              uint index [[thread_position_in_grid]])
{
    const uint shell = index / pointsPerShell;
    const uint k = index % pointsPerShell;
    const float z = 1.0 - 2.0 * (float(k) + 0.5) / float(pointsPerShell);
    const float ring = sqrt(max(0.0, 1.0 - z * z));
    const float angle = float(k) * 2.39996323;  // the golden angle
    const float3 direction = float3(ring * cos(angle), ring * sin(angle), z);
    const float radius = boundingRadius(fractal) * shellFactors[shell];
    estimates[index] = distanceEstimate(direction * radius, fractal);
}

// Writes `boundingRadius(fractal)` so tests can check CPU `Fractal.estimatedBoundingRadius` parity.
kernel void boundingRadiusCheck(constant FractalUniforms& fractal [[buffer(0)]],
                                device float* outRadius [[buffer(1)]])
{
    outRadius[0] = boundingRadius(fractal);
}

// Writes `(boundingRadius(fractal), isUnbounded(fractal) ? 1 : 0)` for randomized CPU↔GPU parity checks.
kernel void boundingInfoCheck(constant FractalUniforms& fractal [[buffer(0)]],
                              device float2* outInfo [[buffer(1)]])
{
    outInfo[0] = float2(boundingRadius(fractal), isUnbounded(fractal) ? 1.0 : 0.0);
}
