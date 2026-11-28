// KIFS path tracer — IMAGE  (set iChannel0 = Buffer A)
//
// Post-processing on the accumulated average: slight chromatic aberration,
// ACES tone map, gamma, warm grade, vignette, film grain.

const float EXPOSURE = 1.1;
const float CA       = 0.0015;   // chromatic aberration strength (0 = off)

vec3 aces(vec3 x) {
    return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 q = fragCoord / iResolution.xy;
    vec2 d = q - 0.5;

    // Red and blue sampled slightly further / nearer from centre than green.
    vec3 col;
    col.r = texture(iChannel0, 0.5 + d * (1.0 + CA)).r;
    col.g = texture(iChannel0, q).g;
    col.b = texture(iChannel0, 0.5 + d * (1.0 - CA)).b;

    col = aces(col * EXPOSURE);
    col = pow(col, vec3(1.0 / 2.2));
    col *= vec3(1.03, 1.0, 0.95);
    col *= 0.45 + 0.55 * pow(16.0 * q.x * q.y * (1.0 - q.x) * (1.0 - q.y), 0.2);
    col += (hash(fragCoord + fract(iTime) * 100.0) - 0.5) * 0.02;

    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
