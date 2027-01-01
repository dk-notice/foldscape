// Test-only kernel: checks how far the distance estimate can be trusted, so SafeDistanceTests
// can catch a fold that overshoots (step 47a).
// Compiled into the test bundle's own library, not the app's.

#include "../Foldscape/Shaders/DistanceEstimate.h"
#include "../Foldscape/Shaders/Marcher.h"

// The points tried around each start: `directions` evenly over the sphere (a Fibonacci spiral)
// at each of these distances, as shares of the estimate, nearest first.
constant uint directions = 64;
constant float radiusShares[] = { 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.85, 0.9, 0.95, 0.999 };
constant uint radiusCount = 12;

// One thread per start point, given as a multiple of the shape's bounding radius. If the
// estimate there is d > 0, the marcher may step d in any direction, so no point closer than d
// should be inside the shape. Writes the nearest distance, as a share of d, at which a point
// inside the shape was found: 1 if none (or the start grazes the surface, where float rounding
// alone gives neighbours a hair below 0, on plain shapes too).
// A start inside the shape (d < 0) is the same question the other way round: rays that travel
// inside the solid (glass, subsurface) step |d|, so no point closer than |d| should be outside.
// Its answer is written negative, so the two kinds of start can be told apart: -1 if none.
kernel void safeDistanceCheck(constant FractalUniforms& fractal [[buffer(0)]],
                              constant float4* points [[buffer(1)]],
                              device float* nearestAcross [[buffer(2)]],
                              uint index [[thread_position_in_grid]])
{
    const float3 p = points[index].xyz * boundingRadius(fractal);
    const float signedD = distanceEstimate(p, fractal);
    const float side = signedD < 0.0 ? -1.0 : 1.0;
    const float d = abs(signedD);
    float nearest = 1.0;
    if (d > 1e-4 * boundingRadius(fractal)) {
        for (uint k = 0; k < directions; k++) {
            const float z = 1.0 - 2.0 * (float(k) + 0.5) / float(directions);
            const float ring = sqrt(max(0.0, 1.0 - z * z));
            const float angle = float(k) * 2.39996323;  // the golden angle
            const float3 direction = float3(ring * cos(angle), ring * sin(angle), z);
            for (uint r = 0; r < radiusCount && radiusShares[r] < nearest; r++) {
                if (side * distanceEstimate(p + direction * (d * radiusShares[r]), fractal) < 0.0) {
                    nearest = radiusShares[r];
                    break;
                }
            }
        }
    }
    nearestAcross[index] = side * nearest;
}
