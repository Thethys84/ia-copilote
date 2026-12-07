#version 440
#extension GL_GOOGLE_include_directive : enable
// Mercury: a drop of black liquid metal. Each web search pulls an arm of it to the widget's side.
#include "SceneCommon.frag"

float join(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}
float map(vec3 p) {
    float calm = mix(1.0, 0.35 + 0.65 * smoothstep(0.2, 0.9, length(p.xy)), hollow);
    float amp = (0.018 + 0.032 * e + 0.05 * (1.0 - hit)) * calm;
    float d = length(p) - 0.94 - amp * (sin(p.x * 4.0 + t * 2.1) + sin(p.y * 4.6 - t * 1.7) + sin(p.z * 4.2 + t * 1.9 + p.x * 2.0));
    // Drops that leave it and melt back in.
    for (int i = 0; i < 3; i++) {
        float f = float(i), a = t * (0.5 + 0.13 * f) + f * 2.1;
        vec3 q = vec3(cos(a), sin(a) * 0.8, sin(a * 1.3) * 0.4) * (0.95 + 0.42 * e * (0.5 + 0.5 * sin(t * 0.9 + f * 2.0)));
        d = join(d, length(p - q) - 0.13 - 0.03 * f, 0.3);
    }
    for (int i = 0; i < 6; i++) {
        float r = reach(i);
        if (r < 0.02) continue;
        vec3 q = vec3(end(i) * r, 0.0);
        float h = clamp(dot(p, q) / dot(q, q), 0.0, 1.0);
        float w = 0.05 + 0.018 * sin(h * 22.0 - t * 9.0) + 0.05 * smoothstep(0.8, 1.0, h);
        d = join(d, length(p - q * h) - w, 0.32);
    }
    return d * 0.75;
}
// A dark studio with a few lamps; what faces the reader stays black, for the words.
vec3 studio(vec3 r) {
    float v = smoothstep(0.1, 0.9, -r.y) * 0.5
        + pow(max(0.0, dot(r, normalize(vec3(-0.6, -0.7, -0.2)))), 14.0) * 1.7
        + pow(max(0.0, dot(r, normalize(vec3(0.85, 0.3, 0.25)))), 10.0) * 0.9
        + 0.25 * smoothstep(0.1, 0.0, abs(r.x + 0.75));
    v *= 1.0 - 0.85 * smoothstep(0.45, 0.95, -r.z);
    return col * v + vec3(0.9) * pow(v * 0.62, 3.0);
}
void main() {
    vec2 p = here();
    float busy = dot(reachA, vec4(1.0)) + dot(reachB, vec4(1.0));
    if (length(p) > 2.0 && busy < 0.02) { fragColor = vec4(0.0); return; }
    vec3 q = vec3(p, -1.7);
    float near = 9.0;
    bool met = false;
    for (int i = 0; i < 70; i++) {
        float d = map(q);
        near = min(near, d);
        if (d < 0.003) { met = true; break; }
        q.z += d;
        if (q.z > 1.6) break;
    }
    if (!met) {
        float g = exp(-max(near, 0.0) * 9.0) * (0.10 + 0.25 * e);
        put(col * g, g);
        return;
    }
    vec2 o = vec2(0.004, 0.0);
    vec3 n = normalize(vec3(map(q + o.xyy) - map(q - o.xyy), map(q + o.yxy) - map(q - o.yxy), map(q + o.yyx) - map(q - o.yyx)));
    float rim = pow(1.0 - max(0.0, -n.z), 3.0);
    put(vec3(0.015, 0.025, 0.035) + studio(reflect(vec3(0, 0, 1), n)) * (0.6 + 0.6 * rim) + col * rim * 0.55, 1.0);
}
