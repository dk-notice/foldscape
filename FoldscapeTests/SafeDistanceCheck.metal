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
// inside the shape was found: 1 if none (or the start grazes the surface or is inside it, where
// float rounding alone gives neighbours a hair below 0, on plain shapes too).
kernel void safeDistanceCheck(constant FractalUniforms& fractal [[buffer(0)]],
                              constant float4* points [[buffer(1)]],
                              device float* nearestInside [[buffer(2)]],
                              uint index [[thread_position_in_grid]])
{
    const float3 p = points[index].xyz * boundingRadius(fractal);
    const float d = distanceEstimate(p, fractal);
    float nearest = 1.0;
    if (d > 1e-4 * boundingRadius(fractal)) {
        for (uint k = 0; k < directions; k++) {
            const float z = 1.0 - 2.0 * (float(k) + 0.5) / float(directions);
            const float ring = sqrt(max(0.0, 1.0 - z * z));
            const float angle = float(k) * 2.39996323;  // the golden angle
            const float3 direction = float3(ring * cos(angle), ring * sin(angle), z);
            for (uint r = 0; r < radiusCount && radiusShares[r] < nearest; r++) {
                if (distanceEstimate(p + direction * (d * radiusShares[r]), fractal) < 0.0) {
                    nearest = radiusShares[r];
                    break;
                }
            }
        }
    }
    nearestInside[index] = nearest;
}

// Multi-cell ray-marching safety check for Space Warp Tile mode: marches each ray with the real
// `march()` loop and checks densely along `[0, min(marched.t, maxDistance)]` that no step jumped
// clean through a solid (`placedDistance < -0.02`) in an adjacent tile cell.
// Writes: 0 = safe, 1 = skipped through solid geometry, 2 = ran out of steps in open air (stall).
kernel void multiCellMarchCheck(constant FractalUniforms& fractal [[buffer(0)]],
                                constant float4* origins [[buffer(1)]],
                                constant float4* directions [[buffer(2)]],
                                constant float& maxDistance [[buffer(3)]],
                                device uint* skipped [[buffer(4)]],
                                uint index [[thread_position_in_grid]])
{
    Ray ray = { origins[index].xyz, normalize(directions[index].xyz) };
    // Ignore rays starting inside the fractal.
    if (placedDistance(ray.origin, fractal) <= 0.01) {
        skipped[index] = 0;
        return;
    }
    March marched = march(ray, fractal, 0.0, 1e-4, maxSteps, 0.0, 0.0, maxDistance);
    const float endT = (marched.end == MarchEnd::leftBounds) ? maxDistance : marched.t;
    const uint probeCount = 1024;
    const float limitT = max(endT - 0.03, 0.0);
    uint status = 0;
    for (uint k = 1; k <= probeCount; k++) {
        const float t = limitT * (float(k) / float(probeCount));
        if (placedDistance(ray.origin + t * ray.direction, fractal) < -0.02) {
            status = 1;
            break;
        }
    }
    if (status == 0 && marched.end == MarchEnd::ranOutOfSteps
        && placedDistance(ray.origin + marched.t * ray.direction, fractal) > 0.1) {
        status = 2;
    }
    skipped[index] = status;
}

// Marches each ray with the real `march()` loop and `stepLimit` steps, no pixel cone (as a shadow
// ray). Writes: x = 1 for a hit (running out of steps counts, as it does in the picture), 0 for a
// miss; y = distance along the ray; z = steps taken.
kernel void longTileMarchCheck(constant FractalUniforms& fractal [[buffer(0)]],
                               constant float4* origins [[buffer(1)]],
                               constant float4* directions [[buffer(2)]],
                               constant uint& stepLimit [[buffer(3)]],
                               device float4* results [[buffer(4)]],
                               uint index [[thread_position_in_grid]])
{
    Ray ray = { origins[index].xyz, normalize(directions[index].xyz) };
    March marched = march(ray, fractal, 0.0, 1e-4, stepLimit);
    results[index] = float4(marched.end == MarchEnd::leftBounds ? 0.0 : 1.0, marched.t, float(marched.steps), 0.0);
}
