// Random numbers for the GPU: each pixel of each sample gets its own stream.
//
// The stream depends only on the pixel and the sample number, never on the clock, so the
// same scene with the same sample count always gives the same image. Offscreen renders
// (reference images, final renders, video frames) are therefore repeatable.

#ifndef Random_h
#define Random_h

#include <metal_stdlib>
using namespace metal;

// The "PCG hash": one step of a permuted congruential generator, a fast integer hash with
// good statistical quality. Mark Jarzynski and Marc Olano, "Hash Functions for GPU
// Rendering" (JCGT 2020), which found it the best speed/quality trade-off. Also the
// generator in reference/shadertoy/kifs_pt_bufferA.glsl.
static inline uint pcgHash(uint value)
{
    uint state = value * 747796405u + 2891336453u;
    uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return (word >> 22u) ^ word;
}

struct RandomStream {
    uint state;

    // Nesting the hash mixes the three inputs fully, so neighbouring pixels and successive
    // samples get unrelated streams (a plain sum like x + 1973·y would repeat patterns).
    RandomStream(uint2 pixel, uint sampleIndex)
        : state(pcgHash(pixel.x + pcgHash(pixel.y + pcgHash(sampleIndex)))) {}

    // Uniform in [0, 1). The top 24 bits fill a float's mantissa exactly, so 1.0 can't occur.
    float next()
    {
        state = pcgHash(state);
        return float(state >> 8) * (1.0 / 16777216.0);
    }

    float2 next2() { return float2(next(), next()); }
};

#endif
