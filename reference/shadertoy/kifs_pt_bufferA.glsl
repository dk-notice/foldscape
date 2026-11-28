// KIFS path tracer — BUFFER A  (set iChannel0 = Buffer A, i.e. itself)
//
// Progressive Monte Carlo path tracer. Each frame adds one sample per pixel
// to a running average stored in this buffer; the Image pass tone-maps it.
// Drag the mouse to orbit: dragging resets the average (noisy preview),
// releasing lets it refine.
//
// Features: KIFS distance estimate, pixel-cone hit threshold, Lambertian
// surfaces, next event estimation toward a soft (cone) sun, sky light,
// cosine-weighted bounces, thin-lens depth of field with centre autofocus,
// sub-pixel jitter for anti-aliasing.

#define ITER      11     // fractal iterations
#define STEPS     256    // primary ray-march steps
#define STEPS2    160    // bounce / shadow ray steps
#define BOUNCES   3      // path depth (1 = direct light only)
#define SCALE     2.0
const vec3  OFFSET   = vec3(1.0, 1.08, 0.94);
const float ANGLE1   = 0.20;   // post-rotation angles: these change the shape most
const float ANGLE2   = 0.12;

const float FOCAL    = 2.6;    // lens: bigger = narrower field of view
const float APERTURE = 0.025;  // lens radius: 0 = everything sharp
const float CAM_DIST = 2.3;

const vec3  SUN_DIR  = normalize(vec3(0.75, 0.32, -0.55));
const vec3  SUN_COL  = vec3(1.0, 0.82, 0.62) * 2.6;  // irradiance / pi
const float SUN_CONE = 0.04;   // angular radius in radians: soft shadow width
const vec3  SKY_COL  = vec3(0.32, 0.42, 0.58) * 0.85;

// ---------------------------------------------------------------- random
uint seed;
float rnd() {                      // PCG hash
    seed = seed * 747796405u + 2891336453u;
    uint w = ((seed >> ((seed >> 28u) + 4u)) ^ seed) * 277803737u;
    w = (w >> 22u) ^ w;
    return float(w) / 4294967295.0;
}

// ---------------------------------------------------------------- fractal
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }

// Mirror p to the side the plane normal faces (plane through origin).
void fold(inout vec3 p, vec3 n) { p -= 2.0 * min(0.0, dot(p, n)) * n; }

float sdBox(vec3 p, vec3 b) {
    vec3 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0);
}

// x = distance estimate, y = orbit trap (colour variation)
vec2 map(vec3 p) {
    const vec3 n1 = vec3(0.70710678, -0.70710678, 0.0);
    const vec3 n2 = vec3(0.70710678, 0.0, -0.70710678);
    const vec3 n3 = vec3(0.0, 0.70710678, -0.70710678);
    mat2 r1 = rot(ANGLE1), r2 = rot(ANGLE2);
    float s = 1.0, trap = 1e9;
    for (int i = 0; i < ITER; i++) {
        p = abs(p);
        fold(p, n1); fold(p, n2); fold(p, n3);
        p.xy *= r1;
        p.yz *= r2;
        p = p * SCALE - OFFSET * (SCALE - 1.0);
        s *= SCALE;
        trap = min(trap, dot(p, p));
    }
    return vec2(sdBox(p, vec3(1.0)) / s, trap);
}

vec3 calcNormal(vec3 p, float e) {
    const vec2 k = vec2(1.0, -1.0);
    return normalize(k.xyy * map(p + k.xyy * e).x +
                     k.yyx * map(p + k.yyx * e).x +
                     k.yxy * map(p + k.yxy * e).x +
                     k.xxx * map(p + k.xxx * e).x);
}

// ---------------------------------------------------------------- tracing
// Hit threshold = max(px * t, eMin): px > 0 gives the pixel-cone threshold
// for camera rays; bounce rays use a fixed eMin from the primary hit.
bool march(vec3 ro, vec3 rd, float px, float eMin, int maxSteps,
           out float t, out float trap) {
    t = 0.0; trap = 0.0;
    float b = dot(ro, rd);
    float c = dot(ro, ro) - 3.6 * 3.6;           // bounding sphere
    float disc = b * b - c;
    if (disc < 0.0) return false;
    float tmax = -b + sqrt(disc);
    t = max(0.0, -b - sqrt(disc));
    for (int i = 0; i < STEPS; i++) {
        if (i >= maxSteps) break;
        vec2 r = map(ro + rd * t);
        trap = r.y;
        if (r.x < max(px * t, eMin)) return true;
        t += r.x * 0.9;
        if (t > tmax) return false;
    }
    return true;   // out of steps deep in a crevice: count as a hit
}

float visible(vec3 ro, vec3 rd, float e) {   // hard shadow ray
    float t = 0.0;
    for (int i = 0; i < STEPS2; i++) {
        float h = map(ro + rd * t).x;
        if (h < e) return 0.0;
        t += h;
        if (t > 6.0) return 1.0;
    }
    return 0.0;
}

vec3 cosineDir(vec3 n) {           // cosine-weighted hemisphere sample
    float a = 6.2831853 * rnd();
    float u = 2.0 * rnd() - 1.0;
    return normalize(n + vec3(sqrt(1.0 - u * u) * vec2(cos(a), sin(a)), u));
}

vec3 sunSample() {                 // random direction inside the sun's cone
    vec3 w = SUN_DIR;
    vec3 u = normalize(cross(abs(w.y) < 0.99 ? vec3(0, 1, 0) : vec3(1, 0, 0), w));
    vec3 v = cross(w, u);
    float r = SUN_CONE * sqrt(rnd()), a = 6.2831853 * rnd();
    return normalize(w + r * (cos(a) * u + sin(a) * v));
}

vec3 sky(vec3 rd, bool withSun) {
    vec3 col = mix(vec3(0.78, 0.70, 0.62), vec3(0.36, 0.46, 0.62),
                   clamp(rd.y * 0.6 + 0.5, 0.0, 1.0)) * 0.55;
    if (withSun) col += SUN_COL * 0.08 * pow(max(dot(rd, SUN_DIR), 0.0), 24.0);
    return col;
}

vec3 albedo(float trap, vec3 n) {
    float tc = clamp(log(1.0 + trap) * 0.11, 0.0, 1.0);
    vec3 a = mix(vec3(0.55, 0.36, 0.26), vec3(0.86, 0.75, 0.61), tc);
    return mix(a, vec3(0.92, 0.89, 0.83), 0.45 * smoothstep(0.5, 0.95, n.y));
}

vec3 radiance(vec3 ro, vec3 rd, float px) {
    vec3 acc = vec3(0.0), thr = vec3(1.0);
    float e = 1e-4;
    for (int b = 0; b < BOUNCES; b++) {
        float t, trap;
        bool hit = (b == 0) ? march(ro, rd, px, 0.0, STEPS, t, trap)
                            : march(ro, rd, 0.0, e, STEPS2, t, trap);
        if (!hit) {
            // The sun is handled by next event estimation, so bounce rays
            // see the sky without it (otherwise it would be counted twice).
            acc += thr * sky(rd, b == 0);
            break;
        }
        vec3 p = ro + rd * t;
        if (b == 0) e = max(px * t, 1e-5);
        vec3 n = calcNormal(p, e);
        vec3 alb = albedo(trap, n);
        vec3 org = p + n * e * 4.0;

        // Next event estimation: aim a shadow ray straight at the sun.
        vec3 l = sunSample();
        float ndl = dot(n, l);
        if (ndl > 0.0) acc += thr * alb * SUN_COL * ndl * visible(org, l, e);

        // Continue the path in a cosine-weighted random direction.
        // (Lambert BRDF and cosine pdf cancel, leaving just the albedo.)
        thr *= alb;
        ro = org;
        rd = cosineDir(n);
    }
    return acc;
}

// ---------------------------------------------------------------- main
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    seed = uint(fragCoord.x) * 1973u + uint(fragCoord.y) * 9277u
         + uint(iFrame) * 26699u + 1u;

    // camera
    vec2 m = iMouse.x > 0.0 ? iMouse.xy / iResolution.xy : vec2(0.60, 0.45);
    float yaw = 6.2831853 * m.x, pitch = mix(-0.3, 1.3, m.y);
    vec3 ro = CAM_DIST * vec3(cos(pitch) * cos(yaw), sin(pitch), cos(pitch) * sin(yaw));
    vec3 cw = normalize(-ro);
    vec3 cu = normalize(cross(cw, vec3(0.0, 1.0, 0.0)));
    vec3 cv = cross(cu, cw);
    float px = 1.2 / (iResolution.y * FOCAL);

    // autofocus on whatever is under the screen centre
    float tf, trapf;
    float focus = march(ro, cw, px, 0.0, STEPS, tf, trapf) ? tf : 1.5;

    // jittered pixel + thin lens
    vec2 uv = (2.0 * (fragCoord + vec2(rnd(), rnd()) - 0.5) - iResolution.xy) / iResolution.y;
    vec3 rd = normalize(uv.x * cu + uv.y * cv + FOCAL * cw);
    vec3 fp = ro + rd * (focus / dot(rd, cw));          // point on focal plane
    float lr = APERTURE * sqrt(rnd()), la = 6.2831853 * rnd();
    vec3 lo = ro + lr * (cos(la) * cu + sin(la) * cv);
    vec3 col = radiance(lo, normalize(fp - lo), px);

    // running average; restart on first frame or while dragging
    vec4 prev = texelFetch(iChannel0, ivec2(fragCoord), 0);
    bool reset = iFrame == 0 || iMouse.z > 0.0;
    float n = reset ? 1.0 : prev.a + 1.0;
    vec3 avg = reset ? col : mix(prev.rgb, col, 1.0 / n);
    fragColor = vec4(avg, n);
}
