// Test-only kernel: measures Gloss.h's two halves on a white surface, so GlossTests can check
// that they describe the same surface and that neither reflects more than arrives.
// Compiled into the test bundle's library.

#include "../Foldscape/Shaders/Gloss.h"

// One thread per case (x: roughness, y: metal, z: cos of the view's angle to the normal,
// w: the surface's colour, a grey level; 0 means white).
// Writes three numbers per case. The first two are each the share of a uniform white sky's
// light the surface sends to the viewer; the third is the largest weight any sample got:
//   [0] by bouncing: the average of what glossBounce() multiplies the path's light by;
//   [1] by lights: the average of reflected() over directions picked as a matte surface
//       scatters (cos θ / π), which is that integral for a sky of 1.
kernel void glossCheck(constant float4* cases [[buffer(0)]],
                       constant uint& samples [[buffer(1)]],
                       device float* output [[buffer(2)]],
                       uint index [[thread_position_in_grid]])
{
    const float roughness = cases[index].x, metal = cases[index].y;
    const float cosine = cases[index].z;
    const float3 colour = cases[index].w > 0.0 ? float3(cases[index].w) : float3(1.0);
    const float3 normal = float3(0.0, 0.0, 1.0);
    const float3 view = float3(sqrt(1.0 - cosine * cosine), 0.0, cosine);
    RandomStream random(uint2(index, 7u), 0u);

    float byBouncing = 0.0, byLights = 0.0, largest = 0.0;
    for (uint i = 0; i < samples; i++) {
        // A direction as a matte surface scatters: uniform on the disc, lifted to the hemisphere.
        float2 r = random.next2();
        float radius = sqrt(r.x), angle = 2.0 * M_PI_F * r.y;
        float3 scattered = float3(radius * cos(angle), radius * sin(angle), sqrt(max(1.0 - r.x, 0.0)));

        Gloss gloss = glossAt(normal, view, colour, roughness, metal, random);
        byLights += reflected(gloss, scattered).x;
        float3 weight;
        bool offMirror;
        glossBounce(gloss, scattered, random, weight, offMirror);
        byBouncing += weight.x;
        largest = max(largest, max(weight.x, max(weight.y, weight.z)));
    }
    output[3 * index] = byBouncing / float(samples);
    output[3 * index + 1] = byLights / float(samples);
    output[3 * index + 2] = largest;
}

// The same for a surface under a clear coat (step 32), put together as radiance() in
// PathTracer.h does: the coat's facet takes its share and the surface below gets the rest.
// Two float4 per case: (roughness, metal, cos of the view's angle, grey level or 0 for white)
// and (coat, coat roughness, -, -). Output as glossCheck's.
kernel void coatCheck(constant float4* cases [[buffer(0)]],
                      constant uint& samples [[buffer(1)]],
                      device float* output [[buffer(2)]],
                      uint index [[thread_position_in_grid]])
{
    const float roughness = cases[2 * index].x, metal = cases[2 * index].y;
    const float cosine = cases[2 * index].z;
    const float strength = cases[2 * index + 1].x, coatRoughness = cases[2 * index + 1].y;
    const float3 bare = cases[2 * index].w > 0.0 ? float3(cases[2 * index].w) : float3(1.0);
    const float3 colour = underCoat(bare, roughness, metal, strength);
    const float3 normal = float3(0.0, 0.0, 1.0);
    const float3 view = float3(sqrt(1.0 - cosine * cosine), 0.0, cosine);
    RandomStream random(uint2(index, 11u), 0u);

    // Summed in batches of 1024: one float sum of millions of samples loses the small ones.
    float byBouncing = 0.0, byLights = 0.0, largest = 0.0, bouncing = 0.0, lights = 0.0;
    for (uint i = 0; i < samples; i++) {
        if (i % 1024u == 0u) { byBouncing += bouncing; byLights += lights; bouncing = 0.0; lights = 0.0; }
        float2 r = random.next2();
        float radius = sqrt(r.x), angle = 2.0 * M_PI_F * r.y;
        float3 scattered = float3(radius * cos(angle), radius * sin(angle), sqrt(max(1.0 - r.x, 0.0)));

        Gloss coat = coatAt(normal, view, strength, coatRoughness, random);
        Gloss gloss = glossAt(normal, view, colour, roughness, metal, random);
        float through = 1.0 - coat.mirrored.x;
        lights += reflected(coat, scattered).x + through * reflected(gloss, scattered).x;
        float3 weight = 1.0;
        if (random.next() >= coat.mirrored.x) {
            bool offMirror;
            glossBounce(gloss, scattered, random, weight, offMirror);
        }
        bouncing += weight.x;
        largest = max(largest, max(weight.x, max(weight.y, weight.z)));
    }
    output[3 * index] = (byBouncing + bouncing) / float(samples);
    output[3 * index + 1] = (byLights + lights) / float(samples);
    output[3 * index + 2] = largest;
}
