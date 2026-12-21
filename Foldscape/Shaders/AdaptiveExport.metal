// Adaptive export sampling helpers (step 62):
// - `clearAdaptiveBlocks`: zeroes the per-8×8-block converged-sample texture before sample 0.
// - `evaluateAdaptiveBlocks`: checks online Welford RGB variance per 8×8 block (block-RMS with a
//   2.5× single-pixel spike guard), freezes converged blocks at `sampleCount`, and tallies
//   remaining active blocks per tile so `FinalRender` skips fully converged tiles.
// - `normalizeAdaptiveAccumulation`: divides each pixel's accumulated sum by its block's actual
//   sample count once rendering finishes (or stops early), so `Present.metal` stays untouched.

#include <metal_stdlib>
#include "SharedTypes.h"
using namespace metal;

kernel void clearAdaptiveBlocks(texture2d<uint, access::write> blockCounts [[texture(0)]],
                                uint2 block [[thread_position_in_grid]])
{
    blockCounts.write(uint4(0u), block);
}

kernel void evaluateAdaptiveBlocks(texture2d<float, access::read> accumulation [[texture(0)]],
                                   texture2d<float, access::read> adaptiveVariance [[texture(1)]],
                                   texture2d<uint, access::read_write> blockCounts [[texture(2)]],
                                   device atomic_uint* tileActiveCounts [[buffer(0)]],
                                   constant AdaptiveEvaluateUniforms& params [[buffer(1)]],
                                   uint2 block [[thread_position_in_grid]])
{
    // Blocks frozen in an earlier check stay frozen and never count as active again.
    if (blockCounts.read(block).x != 0u) return;

    const uint bs = params.blockSize;
    const uint2 blockMin = block * bs;
    const uint2 blockMax = min(blockMin + bs, params.resolution);

    const float invN = 1.0 / float(max(params.sampleCount, 1u));
    const float invNN1 = 1.0 / (float(max(params.sampleCount, 2u)) * float(max(params.sampleCount - 1u, 1u)));
    const float threshold = params.noiseThreshold;
    const float spikeLimit = threshold * 2.5;
    const float exposure = params.exposureScale;

    // Evaluate perceptual relative standard error over the 8×8 block:
    // - RMS across the block avoids false failures from single-pixel variance-of-variance noise
    //   and accounts for Owen-scrambled Sobol converging faster than naive MC sqrt(s²/n).
    // - A 2.5× single-pixel spike guard keeps sharp edges, crevices, and specular glints active.
    float errSqSum = 0.0;
    float maxErr = 0.0;
    uint count = 0u;
    for (uint y = blockMin.y; y < blockMax.y; y++) {
        for (uint x = blockMin.x; x < blockMax.x; x++) {
            const uint2 p = uint2(x, y);
            const float4 meanVal = accumulation.read(p) * invN;
            const float m2 = adaptiveVariance.read(p).x;
            const float stdErr = sqrt(max(m2 * invNN1, 0.0));
            const float exposedErr = stdErr * exposure;
            const float exposedMean = max(meanVal.r, max(meanVal.g, meanVal.b)) * exposure
                + max(meanVal.a, 0.0) * params.glowLightScale;
            const float denom = max(0.05, sqrt(max(exposedMean, 0.0)) + 0.5 * max(exposedMean, 0.0));
            const float relErr = exposedErr / denom;
            errSqSum += relErr * relErr;
            maxErr = max(maxErr, relErr);
            count += 1u;
        }
    }
    const float rmsErr = sqrt(errSqSum / float(max(count, 1u)));
    const bool converged = (rmsErr <= threshold) && (maxErr <= spikeLimit);

    if (converged) {
        blockCounts.write(uint4(params.sampleCount, 0u, 0u, 0u), block);
    } else {
        const uint tileX0 = blockMin.x / params.tileSide;
        const uint tileX1 = (blockMax.x - 1u) / params.tileSide;
        const uint tileY0 = blockMin.y / params.tileSide;
        const uint tileY1 = (blockMax.y - 1u) / params.tileSide;
        for (uint ty = tileY0; ty <= tileY1; ty++) {
            for (uint tx = tileX0; tx <= tileX1; tx++) {
                atomic_fetch_add_explicit(&tileActiveCounts[ty * params.tilesWide + tx], 1u, memory_order_relaxed);
            }
        }
        atomic_fetch_add_explicit(&tileActiveCounts[params.totalTiles], 1u, memory_order_relaxed);
    }
}

kernel void normalizeAdaptiveAccumulation(texture2d<float, access::read_write> accumulation [[texture(0)]],
                                          texture2d<uint, access::read> blockCounts [[texture(1)]],
                                          constant AdaptiveNormalizeUniforms& params [[buffer(0)]],
                                          uint2 pixel [[thread_position_in_grid]])
{
    const uint count = blockCounts.read(pixel / params.blockSize).x;
    const uint samples = max(count > 0u ? count : params.fallbackSamples, 1u);
    const float4 sum = accumulation.read(pixel);
    accumulation.write(sum / float(samples), pixel);
}
