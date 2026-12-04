// The sRGB curve (IEC 61966-2-1) and its inverse, for the steps that work on what the eye
// sees rather than on light, and for colours written as screen values (a colour picker's). The
// GPU applies the same curve when it writes an sRGB texture, so a decoded value written back
// comes out as the original.

#ifndef SRGB_h
#define SRGB_h

#include <metal_stdlib>

using namespace metal;

static inline float3 encodeSRGB(float3 linear)
{
    return select(1.055 * pow(linear, 1.0 / 2.4) - 0.055, 12.92 * linear, linear <= 0.0031308);
}

static inline float3 decodeSRGB(float3 encoded)
{
    return select(pow((encoded + 0.055) / 1.055, 2.4), encoded / 12.92, encoded <= 0.04045);
}

#endif
