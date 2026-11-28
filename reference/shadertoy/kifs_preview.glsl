// KIFS preview — a rough stand-in for the Metal app we're building.
// Single pass (paste into the Image tab). Drag the mouse to orbit.
//
// What it has:  KIFS distance estimate (abs + plane folds, rotate, scale),
//               pixel-cone hit threshold, IQ soft shadows, cheap AO,
//               orbit-trap + slope colouring, sky fill, fog,
//               ACES tone map, warm grade, vignette, grain.
// What it lacks: real path tracing, depth of field, accumulation.
//               (Those need a Buffer A feedback loop — step 5 territory.)

#define ITER   11      // fractal iterations (detail depth)
#define STEPS  256     // max ray-march steps
#define SCALE  2.0     // iterative scale (> 1)
const vec3 OFFSET = vec3(1.0, 1.08, 0.94);   // scale centre; asymmetry = less boxy

const vec3 SUN_DIR = normalize(vec3(0.75, 0.32, -0.55));  // low sun
const vec3 SUN_COL = vec3(1.0, 0.82, 0.62) * 3.0;
const vec3 SKY_COL = vec3(0.32, 0.42, 0.58);
const float FOCAL  = 2.6;                     // bigger = narrower, more "macro" lens

mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }

// Mirror p to the side the plane normal faces (plane through origin).
void fold(inout vec3 p, vec3 n) { p -= 2.0 * min(0.0, dot(p, n)) * n; }

float sdBox(vec3 p, vec3 b) {
    vec3 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0);
}

// x = distance estimate, y = orbit trap (used for colour variation)
vec2 map(vec3 p) {
    // Slowly drifting rotations: a poor man's "mixer channel" morph.
    mat2 r1 = rot(0.20 + 0.07 * sin(iTime * 0.11));
    mat2 r2 = rot(0.12 + 0.05 * cos(iTime * 0.07));

    const vec3 n1 = vec3(0.70710678, -0.70710678, 0.0);
    const vec3 n2 = vec3(0.70710678, 0.0, -0.70710678);
    const vec3 n3 = vec3(0.0, 0.70710678, -0.70710678);

    float s = 1.0;
    float trap = 1e9;
    for (int i = 0; i < ITER; i++) {
        p = abs(p);                         // 3 axis folds
        fold(p, n1); fold(p, n2); fold(p, n3); // diagonal folds
        p.xy *= r1;                         // post transform
        p.yz *= r2;
        p = p * SCALE - OFFSET * (SCALE - 1.0);
        s *= SCALE;
        trap = min(trap, dot(p, p));
    }
    // Folds and rotations preserve distance; only scaling distorts it,
    // by exactly SCALE^ITER — so dividing by s gives a safe bound.
    return vec2(sdBox(p, vec3(1.0)) / s, trap);
}

vec3 calcNormal(vec3 p, float e) {
    const vec2 k = vec2(1.0, -1.0);
    return normalize(k.xyy * map(p + k.xyy * e).x +
                     k.yyx * map(p + k.yyx * e).x +
                     k.yxy * map(p + k.yxy * e).x +
                     k.xxx * map(p + k.xxx * e).x);
}

// IQ soft shadow: track the closest near-miss relative to distance travelled.
float softShadow(vec3 ro, vec3 rd, float k) {
    float res = 1.0;
    float t = 0.0;
    for (int i = 0; i < 80; i++) {
        float h = map(ro + rd * t).x;
        res = min(res, k * h / max(t, 1e-4));
        t += clamp(h, 0.0015, 0.12);
        if (res < 0.002 || t > 6.0) break;
    }
    return clamp(res, 0.0, 1.0);
}

// Cheap AO: sample the distance field a few times along the normal.
float calcAO(vec3 p, vec3 n) {
    float occ = 0.0, sca = 1.0;
    for (int i = 0; i < 5; i++) {
        float h = 0.004 + 0.05 * float(i) / 4.0;
        float d = map(p + n * h).x;
        occ += (h - d) * sca;
        sca *= 0.75;
    }
    return clamp(1.0 - 3.5 * occ, 0.0, 1.0);
}

vec3 sky(vec3 rd) {
    vec3 col = mix(vec3(0.78, 0.70, 0.62), vec3(0.36, 0.46, 0.62),
                   clamp(rd.y * 0.6 + 0.5, 0.0, 1.0)) * 0.55;
    col += SUN_COL * 0.08 * pow(max(dot(rd, SUN_DIR), 0.0), 24.0);
    return col;
}

vec3 aces(vec3 x) {
    return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;

    // --- camera: orbit with mouse, slow drift otherwise
    vec2 m = iMouse.x > 0.0 ? iMouse.xy / iResolution.xy
                            : vec2(0.60 + iTime * 0.006, 0.45);
    float yaw = 6.2831853 * m.x;
    float pitch = mix(-0.3, 1.3, m.y);
    vec3 ta = vec3(0.0);
    vec3 ro = ta + 2.3 * vec3(cos(pitch) * cos(yaw), sin(pitch), cos(pitch) * sin(yaw));
    vec3 cw = normalize(ta - ro);
    vec3 cu = normalize(cross(cw, vec3(0.0, 1.0, 0.0)));
    vec3 cv = cross(cu, cw);
    vec3 rd = normalize(uv.x * cu + uv.y * cv + FOCAL * cw);

    // Angular size of one pixel: the hit threshold grows with distance,
    // so detail stays pixel-sharp near and far.
    float px = 1.2 / (iResolution.y * FOCAL);

    vec3 col = sky(rd);

    // --- march, clipped to a bounding sphere
    float b = dot(ro, rd);
    float c = dot(ro, ro) - 3.6 * 3.6;
    float disc = b * b - c;
    if (disc > 0.0) {
        float t = max(0.0, -b - sqrt(disc));
        float tmax = -b + sqrt(disc);
        float trap = 0.0;
        bool hit = false;
        for (int i = 0; i < STEPS; i++) {
            vec2 r = map(ro + rd * t);
            trap = r.y;
            if (r.x < px * t) { hit = true; break; }
            t += r.x * 0.9;
            if (t > tmax) break;
        }
        if (!hit && t < tmax) hit = true;   // ran out of steps deep in a crevice

        if (hit) {
            vec3 p = ro + rd * t;
            float e = max(px * t, 1e-5);
            vec3 n = calcNormal(p, e);

            // material: sandstone, varied by fold history (trap) and slope
            float tc = clamp(log(1.0 + trap) * 0.11, 0.0, 1.0);
            vec3 alb = mix(vec3(0.55, 0.36, 0.26), vec3(0.86, 0.75, 0.61), tc);
            alb = mix(alb, vec3(0.92, 0.89, 0.83), 0.45 * smoothstep(0.5, 0.95, n.y));

            float occ = calcAO(p, n);
            float dif = max(dot(n, SUN_DIR), 0.0);
            if (dif > 0.0) dif *= softShadow(p + n * e * 4.0, SUN_DIR, 10.0);
            float skyL = 0.5 + 0.5 * n.y;
            float bounce = clamp(-n.y, 0.0, 1.0);

            vec3 lin = SUN_COL * dif
                     + SKY_COL * skyL * occ * 0.9
                     + vec3(0.55, 0.38, 0.26) * bounce * occ * 0.35;
            vec3 surf = alb * lin;

            col = mix(surf, sky(rd), 1.0 - exp(-0.012 * t * t));  // depth haze
        }
    }

    // --- post: tone map, gamma, warm grade, vignette, grain
    col = aces(col * 1.1);
    col = pow(col, vec3(1.0 / 2.2));
    col *= vec3(1.03, 1.0, 0.95);
    vec2 q = fragCoord / iResolution.xy;
    col *= 0.45 + 0.55 * pow(16.0 * q.x * q.y * (1.0 - q.x) * (1.0 - q.y), 0.2);
    col += (hash(fragCoord + fract(iTime) * 100.0) - 0.5) * 0.025;

    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
