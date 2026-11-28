// The main kernel: one GPU thread per pixel, reading top to bottom like the algorithm.
// Step 1a: generate ray → colour the sky it sees. Step 1b adds march → shade in between.

#include <metal_stdlib>
#include "SharedTypes.h"
using namespace metal;

struct Ray {
    float3 origin;
    float3 direction;  // unit length
};

// A pinhole camera. The image is a rectangle one unit in front of the camera, spanning
// ±tan(fov/2) vertically and ±aspect·tan(fov/2) horizontally; each pixel's ray goes from
// the camera through that pixel's centre on the rectangle.
static Ray generateRay(uint2 pixel, uint2 resolution, constant CameraUniforms& camera)
{
    // +0.5 aims at the pixel's centre rather than its corner. ndc runs −1…1 across the image.
    float2 ndc = (float2(pixel) + 0.5) / float2(resolution) * 2.0 - 1.0;
    ndc.y = -ndc.y;  // texture rows count downwards; the camera's up is upwards
    float aspect = float(resolution.x) / float(resolution.y);
    float2 offset = ndc * camera.tanHalfFieldOfView * float2(aspect, 1.0);

    Ray ray;
    ray.origin = camera.position;
    ray.direction = normalize(camera.forward + offset.x * camera.right + offset.y * camera.up);
    return ray;
}

// A debug sky that makes the camera's orientation visible: blue above the horizon, brown
// below, a sun in a fixed direction, and a grid of lines every 15° of elevation and 30°
// of azimuth (compass direction). Moving the camera's position changes nothing here,
// because the sky is infinitely far away; only the ray's direction matters.
// `pixelAngle` is roughly how many radians one pixel covers, so lines stay 1–2 px wide.
static float3 sky(float3 direction, float pixelAngle)
{
    float elevation = asin(clamp(direction.y, -1.0, 1.0));  // −π/2 … π/2
    float azimuth = atan2(direction.x, direction.z);         // −π … π, 0 towards +z

    float3 colour;
    if (elevation >= 0.0) {
        colour = mix(float3(0.75, 0.85, 0.95), float3(0.20, 0.40, 0.80), sqrt(elevation / M_PI_2_F));
    } else {
        colour = mix(float3(0.45, 0.35, 0.25), float3(0.15, 0.10, 0.07), sqrt(-elevation / M_PI_2_F));
    }

    // Distance in radians to the nearest grid line. Azimuth lines crowd together towards
    // the poles, so their angular distance shrinks by cos(elevation).
    float elevationStep = M_PI_F / 12.0;  // 15°
    float azimuthStep = M_PI_F / 6.0;     // 30°
    float toElevationLine = abs(elevation - elevationStep * round(elevation / elevationStep));
    float toAzimuthLine = abs(azimuth - azimuthStep * round(azimuth / azimuthStep)) * cos(elevation);
    float width = 1.5 * pixelAngle;
    float line = max(1.0 - smoothstep(0.0, width, toElevationLine),
                     1.0 - smoothstep(0.0, width, toAzimuthLine));
    // The horizon is drawn bolder so "level" is easy to judge.
    float horizon = 1.0 - smoothstep(0.0, 2.0 * width, abs(elevation));
    colour = mix(colour, float3(1.0), 0.35 * line);
    colour = mix(colour, float3(1.0, 0.95, 0.6), horizon);

    float3 sunDirection = normalize(float3(0.6, 0.45, -0.65));
    float sunGlow = smoothstep(0.995, 0.9995, dot(direction, sunDirection));
    colour = mix(colour, float3(1.0, 0.95, 0.8), sunGlow);

    return colour;
}

kernel void renderFrame(texture2d<float, access::write> output [[texture(0)]],
                        constant FrameUniforms& frame [[buffer(0)]],
                        constant CameraUniforms& camera [[buffer(1)]],
                        uint2 pixel [[thread_position_in_grid]])
{
    Ray ray = generateRay(pixel, frame.resolution, camera);
    float pixelAngle = 2.0 * camera.tanHalfFieldOfView / float(frame.resolution.y);
    output.write(float4(sky(ray.direction, pixelAngle), 1.0), pixel);
}
