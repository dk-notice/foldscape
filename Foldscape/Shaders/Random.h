// Low-discrepancy and pseudo-random numbers for the GPU: each pixel of each sample gets its own
// deterministic stream.
//
// Everything depends only on the pixel and the sample number (never the clock), so the same scene
// with the same sample count always gives the same image. Offscreen renders (reference images,
// final renders, tiled exports, video frames) are therefore repeatable.

#ifndef Random_h
#define Random_h

#include <metal_stdlib>
#include "SharedTypes.h"
using namespace metal;

// The "PCG hash": one step of a permuted congruential generator, a fast integer hash with
// good statistical quality. Mark Jarzynski and Marc Olano, "Hash Functions for GPU
// Rendering" (JCGT 2020). Also used for static film grain (Present.metal) and ripple value noise
// (Ground.h).
static inline uint pcgHash(uint value)
{
    uint state = value * 747796405u + 2891336453u;
    uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return (word >> 22u) ^ word;
}

// Laine & Karras (2011) hash-based Owen permutation with Brent Burley's (2020, JCGT,
// "Practical Hash-Based Owen Scrambling") bias-reduced 4-round multipliers. Because every
// multiplier is even and addition carries strictly upward, bit j depends only on bits <= j;
// sandwiching with reverse_bits() yields an exact nested uniform (Owen) scramble on radix-2 prefixes.
static inline uint laineKarrasPermutation(uint x, uint seed)
{
    x += seed;
    x ^= x * 0x6c50b47cu;
    x ^= x * 0xb82f1e52u;
    x ^= x * 0xc7afe638u;
    x ^= x * 0x8d22f6e6u;
    return x;
}

static inline uint owenScramble(uint x, uint seed)
{
    return reverse_bits(laineKarrasPermutation(reverse_bits(x), seed));
}

// Sobol dimension 1 (primitive polynomial x + 1, Pascal's triangle mod 2) in 5 branchless
// parallel-prefix ops on bit-reversed index: zero loops, zero lookup tables.
static inline uint sobolDim1(uint index)
{
    uint y = reverse_bits(index);
    y ^= (y << 1) & 0xAAAAAAAAu;
    y ^= (y << 2) & 0xCCCCCCCCu;
    y ^= (y << 4) & 0xF0F0F0F0u;
    y ^= (y << 8) & 0xFF00FF00u;
    y ^= (y << 16) & 0xFFFF0000u;
    return y;
}

// Fixed Owen-scrambled Sobol dimension slots so skipped branches (matte vs. glossy, no coat,
// back-facing lights) never shift the dimensions of subsequent integrals.
constant uint DimSubpixel = 0u;
constant uint DimLens = 1u;
constant uint DimBounceBase = 2u;
constant uint DimCoatFacet = 0u;     // 2D: clear-coat GGX visible normal
constant uint DimGlossFacet = 1u;    // 2D: base-layer GGX visible normal
constant uint DimLightPick = 2u;     // 1D: stochastic light selection
constant uint DimLightSample0 = 3u;  // 2D: slots 3 ..< 3 + 1 + MaxExtraLights direct lights
constant uint DimDiffuseDir = DimLightSample0 + 1u + uint(MaxExtraLights);  // 2D: cosine-weighted hemisphere bounce
constant uint DimLobeChoice = DimDiffuseDir + 1u;  // 1D: coat / gloss mirror-vs-matte branch
constant uint DimRoulette = DimLobeChoice + 1u;    // 1D: Russian Roulette survival
constant uint DimPerBounce = DimRoulette + 1u;
// Volumetric fog scattering dimensions (step 67a): placed after the worst-case bounce slots
// (including mirror-ground bounces up to 2 * MaxBounces) so existing bounce dimensions never shift.
constant uint DimFogDistance = DimBounceBase + 2u * uint(MaxBounces) * DimPerBounce;  // 1D: scatter distance
constant uint DimFogLight0 = DimFogDistance + 1u;  // 2D: slots for sun + MaxExtraLights in volumetric fog
// Whether the camera's ray meets a ground that is only partly there (step 86): after the fog's slots.
constant uint DimGroundThere = DimFogLight0 + 1u + uint(MaxExtraLights);  // 1D

// Concentric mapping from [0, 1)^2 to the unit disc (Shirley & Chiu, 1997; PBRT).
// Area-preserving like polar mapping, but keeps 2D Sobol strata contiguous without pinching at r = 0.
static inline float2 concentricDisc(float2 u)
{
    float2 offset = 2.0 * u - 1.0;
    if (offset.x == 0.0 && offset.y == 0.0) return float2(0.0);
    float r, theta;
    if (abs(offset.x) > abs(offset.y)) {
        r = offset.x;
        theta = (M_PI_F * 0.25) * (offset.y / offset.x);
    } else {
        r = offset.y;
        theta = (M_PI_F * 0.5) - (M_PI_F * 0.25) * (offset.x / offset.y);
    }
    return r * float2(cos(theta), sin(theta));
}

struct RandomStream {
    uint pixelSeed;
    uint sampleIndex;
    uint state;  // PCG stream for sequential / rare draws (dissolving ground, GlossCheck)

    // Nesting the hash mixes the inputs fully, so neighbouring pixels and successive samples
    // get independent scrambles.
    RandomStream(uint2 pixel, uint sampleIndex)
        : pixelSeed(pcgHash(pixel.x + pcgHash(pixel.y))),
          sampleIndex(sampleIndex),
          state(pcgHash(pixel.x + pcgHash(pixel.y + pcgHash(sampleIndex)))) {}

    // 1D shuffled Owen-scrambled Van der Corput sample in [0, 1) for dimension `dim`.
    // Preserves (0, 1)-net stratification over every power-of-2 prefix (and 65536-aligned video offsets)
    // while decorrelating distinct dimensions.
    float sample1D(uint dim) const
    {
        uint base = pcgHash(pixelSeed + pcgHash(dim));
        uint idx = owenScramble(sampleIndex, base);
        uint x = reverse_bits(laineKarrasPermutation(idx, pcgHash(base + 1u)));
        return float(x >> 8) * (1.0 / 16777216.0);
    }

    // 2D shuffled Owen-scrambled Sobol sample in [0, 1)^2 for dimension pair `dim` (Burley 2020).
    // Preserves exact (0, 2)-net stratification over every power-of-2 prefix.
    float2 sample2D(uint dim) const
    {
        uint base = pcgHash(pixelSeed + pcgHash(dim));
        uint idx = owenScramble(sampleIndex, base);
        uint x = reverse_bits(laineKarrasPermutation(idx, pcgHash(base + 1u)));
        uint y = owenScramble(sobolDim1(idx), pcgHash(base + 2u));
        return float2(float(x >> 8) * (1.0 / 16777216.0),
                      float(y >> 8) * (1.0 / 16777216.0));
    }

    // Uniform PCG fallback in [0, 1). The top 24 bits fill a float's mantissa exactly, so 1.0 can't occur.
    float next()
    {
        state = pcgHash(state);
        return float(state >> 8) * (1.0 / 16777216.0);
    }

    float2 next2() { return float2(next(), next()); }
};

#endif
