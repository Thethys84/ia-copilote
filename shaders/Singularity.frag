#version 440
#extension GL_GOOGLE_include_directive : enable
// Singularity: a black hole and its disc, each ray of light bent by the hole. The words stand in its shadow. Each web
// search draws a stream of matter in from the widget's side.
#include "SceneCommon.frag"

const float INNER = 2.5, OUTER = 5.5, ZOOM = 3.4;

// What the disc gives where a ray crosses it: fine streaks that turn faster inside, brighter on the side coming to us.
float disc(vec3 x, vec3 v, out float heat) {
    float q = length(x.xz), w = atan(x.z, x.x) + t * 7.0 / pow(q, 1.5);
    vec2 cs = vec2(cos(w), sin(w));
    float l = log(q) * 9.0;
    float streak = noise(vec3(cs * 2.0, l * 1.1)) * 0.50 + noise(vec3(cs * 4.0 + 3.0, l * 2.7 + 9.0)) * 0.32 + noise(vec3(cs * 8.0, l * 6.0)) * 0.18;
    streak = smoothstep(0.18, 0.85, streak);
    float inside = smoothstep(INNER, INNER + 0.4, q), u = (q - INNER) / (OUTER - INNER);
    float toward = 1.0 + 0.34 * dot(normalize(vec3(-x.z, 0.0, x.x)), -normalize(v));
    heat = exp(-u * 2.6) * toward;
    float wave = exp(-pow((q - INNER - 0.2 - hit * 3.2) * 2.6, 2.0)) * (1.0 - hit) * inside;
    return inside * exp(-u * 2.2) * (1.0 - smoothstep(0.65, 1.0, u)) * (0.30 + 1.5 * streak) * toward * toward * (0.9 + 0.6 * e) + wave * 0.9;
}
vec4 hole(vec2 p) {
    float tilt = -0.36, ct = cos(tilt), st = sin(tilt);
    mat3 m = mat3(1, 0, 0, 0, ct, st, 0, -st, ct);
    vec3 pos = m * vec3(rot(0.16) * p * ZOOM, -11.0), v = m * vec3(0, 0, 1);
    vec3 l = cross(pos, v);
    float h2 = dot(l, l), a = 0.0;
    vec3 light = vec3(0.0);
    bool fell = true;
    float seen = 1.0;       // the first sight of the disc, then its fainter echoes
    for (int i = 0; i < 120; i++) {
        float r = length(pos);
        if (r < 1.02) break;
        if (r > 11.6 && dot(pos, v) > 0.0) { fell = false; break; }
        float s = clamp((r - 0.75) * 0.12, 0.03, 0.9);
        v -= 1.5 * h2 * pos / (r * r * r * r * r) * s;
        vec3 next = pos + v * s;
        if (pos.y * next.y < 0.0) {
            vec3 x = mix(pos, next, pos.y / (pos.y - next.y));
            float q = length(x.xz);
            if (q > INNER && q < OUTER && seen > 0.1) {
                float heat;
                float u = disc(x, v, heat) * seen;
                seen *= 0.3;
                vec3 hue = mix(col * vec3(0.50, 0.52, 0.62), col, smoothstep(0.1, 0.6, heat));
                hue = mix(hue, vec3(1.0), smoothstep(0.6, 1.2, heat) * 0.8);
                light += (1.0 - a) * hue * (1.0 - exp(-u * 1.5));
                a += (1.0 - a) * (1.0 - exp(-u * 1.7));
            }
        }
        pos = next;
    }
    return vec4(light, fell ? 1.0 : a);
}
void main() {
    vec2 p = here();
    float r = length(p);
    vec4 k = vec4(0.0);
    if (r < 1.85) {
        // Four rays for each pixel: a clean edge.
        float px = 0.25 / R;
        k = 0.25 * (hole(p + px * vec2(1.5, 0.5)) + hole(p + px * vec2(-0.5, 1.5)) + hole(p + px * vec2(-1.5, -0.5)) + hole(p + px * vec2(0.5, -1.5)));
    }
    // The dark around the hole, then a faint glow.
    float dark = 0.60 * (1.0 - smoothstep(0.75, 1.45, r));
    k.a += (1.0 - k.a) * dark;
    k.rgb += col * exp(-pow(max(0.0, r - 0.8) * 2.1, 1.2) * 2.0) * 0.13 * (0.6 + 0.7 * e) * (1.0 - k.a);
    for (int i = 0; i < 6; i++) {
        if (reach(i) < 0.01) continue;
        vec2 g = end(i), q = along(p, g);
        float l = length(g), x = clamp((q.x - 0.95) / (l - 0.95), 0.0, 1.0), b = 1.0 - reach(i);
        float on = smoothstep(b - 0.01, b + 0.08, x) * step(q.x, l) * smoothstep(0.9, 1.25, q.x);
        for (int j = 0; j < 3; j++) {
            float f = float(j), y = q.y - 0.16 * sin((1.0 - x) * PI) - (f - 1.0) * (0.012 + 0.05 * x * (1.0 - x)) * (1.0 + 0.5 * sin(q.x * 3.0 + t * 1.5 + f * 2.0));
            float grain = 0.4 + pow(noise(vec3(q.x * 5.0 + t * 6.0, f * 7.0, float(i) * 3.0)), 2.0);
            k.rgb += col * (exp(-y * y * R * R * 1.1) * 0.85 + exp(-abs(y) * 28.0) * 0.07) * grain * on;
        }
    }
    put(k.rgb, k.a);
}
