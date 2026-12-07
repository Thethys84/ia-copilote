#version 440
#extension GL_GOOGLE_include_directive : enable
// Aurora: veils of light folding inside a glass sphere. Each web search unrolls a ribbon to the widget's side.
#include "SceneCommon.frag"

vec3 hue(float x) { return mix(col, col.gbr * 0.6 + col * 0.4, x); }

void main() {
    vec2 p = here();
    float r = length(p), a = 0.0;
    vec3 light = vec3(0.0);
    if (r < 1.0) {
        float z = sqrt(1.0 - r * r);
        float quiet = mix(1.0, mix(0.10, 1.0, smoothstep(0.30, 0.92, r)), hollow);
        for (int i = 0; i < 36; i++) {
            vec3 q = vec3(p, mix(-z, z, float(i) / 35.0));
            q.xz = q.xz * rot(t * 0.22);
            q.xy = q.xy * rot(0.5 + 0.2 * sin(t * 0.2));
            float w = 0.30 * sin(q.x * 3.1 + t * 0.9) + 0.20 * sin(q.z * 4.3 - t * 0.7 + q.x * 2.0) + 0.10 * sin(q.x * 8.0 + q.z * 6.0 + t * 1.6) * (0.3 + e);
            float d = q.y - w * (1.0 + 0.5 * (1.0 - hit));
            float veil = exp(-abs(d) * (42.0 - 14.0 * e)) + 0.35 * exp(-max(0.0, -d) * 5.0) * step(d, 0.0) * (0.6 + 0.4 * sin(q.x * 38.0 + q.z * 24.0 + t * 2.0));
            veil += 0.7 * exp(-abs(q.y * 0.8 + q.x * 0.5 + 0.28 * sin(q.z * 3.7 + t * 0.8)) * 38.0);
            light += hue(clamp(0.5 + 0.56 * q.x + 0.4 * q.z, 0.0, 1.0)) * veil * 0.062 * (0.65 + 0.8 * e) * quiet;
        }
        // The glass.
        light += mix(col, vec3(1.0), 0.4) * pow(1.0 - z, 2.6) * (0.35 + 0.5 * smoothstep(0.3, -1.0, p.x * 0.5 + p.y));
        vec2 s = rot(-0.55) * (p - vec2(-0.36, -0.62));
        light += 0.30 * exp(-(s.x * s.x * 16.0 + s.y * s.y * 110.0));
        float edge = smoothstep(1.0, 1.0 - 1.5 / R, r);
        light = mix(col * 0.31 * (0.5 + e), light, edge);
        a = 0.42 * edge;
    } else {
        light = col * (exp(-(r - 1.0) * 8.0) * 0.22 + exp(-(r - 1.0) * 2.6) * 0.09 * smoothstep(2.2, 1.2, r)) * (0.5 + e + 1.5 * (1.0 - hit));
    }
    for (int i = 0; i < 6; i++) {
        if (reach(i) < 0.01) continue;
        vec2 g = end(i), q = along(p, g);
        float l = length(g), on = smoothstep(0.96, 1.04, q.x) * smoothstep(reach(i) + 0.01, reach(i) - 0.05, q.x / l);
        float swing = 0.10 * sin(clamp((q.x - 1.0) / max(0.01, l - 1.0), 0.0, 1.0) * PI);
        for (int j = 0; j < 4; j++) {
            float f = float(j), y = q.y - swing * sin(q.x * 7.0 - t * 4.0 + f * 0.45) * (1.0 - 0.22 * f);
            light += hue(f / 3.0) * (exp(-abs(y) * 110.0) * 0.75 + exp(-abs(y) * 18.0) * 0.07) * on;
        }
    }
    put(light, a);
}
