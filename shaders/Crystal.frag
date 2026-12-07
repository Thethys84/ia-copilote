#version 440
#extension GL_GOOGLE_include_directive : enable
// Crystal: a dodecahedron of cut glass, light bouncing inside it, a little apart for red, green and blue. Each web
// search sends a ray that opens into a rainbow before the widget's side.
#include "SceneCommon.frag"

const float SIZE = 0.86;        // from the centre to a face
mat3 turn;

// The six axes of its faces.
vec3 axis(int i) {
    float g = 1.618034;
    vec3 v = i == 0 ? vec3(0, 1, g) : i == 1 ? vec3(0, 1, -g) : i == 2 ? vec3(1, g, 0) : i == 3 ? vec3(1, -g, 0) : i == 4 ? vec3(g, 0, 1) : vec3(-g, 0, 1);
    return v / 1.902113;
}
// From inside: the face met, and how far.
vec4 wall(vec3 o, vec3 d) {
    vec4 best = vec4(0.0, 0.0, 0.0, 99.0);
    for (int i = 0; i < 6; i++) {
        vec3 k = axis(i);
        float u = dot(k, d), s = u > 0.0 ? 1.0 : -1.0, x = (SIZE - s * dot(k, o)) / max(abs(u), 0.0001);
        if (x < best.w) best = vec4(k * s, x);
    }
    return best;
}
// How far a point of the surface is from the nearest edge.
float edge(vec3 q) {
    float a = -9.0, b = -9.0;
    for (int i = 0; i < 6; i++) {
        float x = abs(dot(axis(i), q));
        if (x > a) { b = a; a = x; } else if (x > b) b = x;
    }
    return a - b;
}
float lamps(vec3 d) {
    d = d * turn;
    return 0.10 + 0.5 * smoothstep(0.2, 1.0, -d.y)
        + 2.2 * pow(max(0.0, dot(d, normalize(vec3(-0.5, -0.7, -0.5)))), 22.0)
        + 1.5 * pow(max(0.0, dot(d, normalize(vec3(0.8, -0.1, 0.6)))), 16.0)
        + 0.9 * pow(max(0.0, dot(d, normalize(vec3(-0.6, 0.7, 0.4)))), 12.0)
        + 0.35 * smoothstep(0.05, 0.0, abs(d.x + 0.3 * d.y - 0.2));
}
float inside(vec3 q, vec3 d, vec3 n, float ior) {
    vec3 v = refract(d, n, 1.0 / ior), o = q;
    float w = 1.0, sum = 0.0;
    for (int j = 0; j < 5; j++) {
        vec4 h = wall(o, v);
        o += v * h.w;
        sum += w * 0.35 * exp(-edge(o) * 38.0);
        vec3 leave = refract(v, -h.xyz, ior);
        if (dot(leave, leave) > 0.01) { sum += w * lamps(leave) * 0.55; w *= 0.35; } else w *= 0.82;
        v = reflect(v, -h.xyz);
        o -= h.xyz * 0.001;
    }
    return sum;
}
void main() {
    vec2 p = here();
    float r = length(p), a = 0.0, ca = cos(t * 0.35), sa = sin(t * 0.35), lean = 0.5 + 0.15 * sin(t * 0.3), cb = cos(lean), sb = sin(lean);
    turn = mat3(ca, 0, -sa, 0, 1, 0, sa, 0, ca) * mat3(1, 0, 0, 0, cb, sb, 0, -sb, cb);
    vec3 light = col * exp(-max(0.0, r - 0.95) * 6.0) * 0.14 * (0.4 + e + 1.5 * (1.0 - hit));
    if (r < 1.15) {
        vec3 o = turn * vec3(p, -4.0), d = turn * vec3(0, 0, 1), n = vec3(0.0);
        float from = -99.0, to = 99.0;
        for (int i = 0; i < 6; i++) {
            vec3 k = axis(i);
            float u = dot(k, d), s = u > 0.0 ? 1.0 : -1.0, w = s * max(abs(u), 0.0001), q = dot(k, o);
            float x = (-SIZE * s - q) / w;
            if (x > from) { from = x; n = -k * s; }
            to = min(to, (SIZE * s - q) / w);
        }
        if (from < to) {
            vec3 q = o + d * from;
            vec3 c3 = vec3(inside(q, d, n, 1.42), inside(q, d, n, 1.46), inside(q, d, n, 1.50));
            float grey = dot(c3, vec3(0.333)), mirror = 0.05 + 0.95 * pow(1.0 - max(0.0, dot(-d, n)), 4.0);
            float quiet = mix(1.0, mix(0.06, 1.0, smoothstep(0.34, 0.85, r)), hollow);
            vec3 glass = vec3(0.01, 0.02, 0.03) + max(vec3(0.0), vec3(grey) + (c3 - grey) * 1.7) * mix(col, vec3(1.0), 0.18) * (0.36 + 0.42 * e) * quiet
                + col * lamps(reflect(d, n)) * mirror * 0.9
                + mix(col, vec3(1.0), 0.5) * exp(-edge(q) * 70.0) * (0.55 + 0.5 * e + 1.2 * (1.0 - hit)) * quiet;
            a = clamp((to - from) * R * 0.10, 0.0, 1.0);
            light = mix(light, min(glass, vec3(1.0)), a);
        }
    }
    for (int i = 0; i < 6; i++) {
        if (reach(i) < 0.01) continue;
        vec2 g = end(i), q = along(p, g);
        float l = length(g), x = q.x / l, far = clamp((q.x - 0.97) / max(0.01, l - 0.97), 0.0, 1.0);
        float on = (1.0 - a) * step(q.x, l) * step(0.0, q.x) * smoothstep(reach(i) + 0.01, reach(i) - 0.04, x);
        float y = q.y / (0.012 + 0.20 * far * far);
        vec3 rainbow = clamp(abs(fract(vec3(0.0, 0.667, 0.333) + (y * 0.5 + 0.5) * 0.78) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
        light += mix(mix(col, vec3(1.0), 0.5), rainbow, smoothstep(0.12, 0.5, far)) * smoothstep(1.15, 0.75, abs(y)) * on * (1.0 - 0.5 * far) * (0.85 + 0.15 * sin(q.x * 16.0 - t * 9.0));
    }
    put(light, a);
}
