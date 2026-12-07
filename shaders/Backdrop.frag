#version 440
// What moves behind the conversation while the model works. kind 1: a tide of light from the prompt, 2: the contour
// lines of a map, 3: a grid of dots, 4: streams of light, 5: light along the frame, 6: the network, in depth.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 res;        // in pixels at scale 1
    float kind;
    float time;
    float shown;
    float e;         // thinking
    float s;         // searching the web
    float a;         // writing
    float hit;       // 0 to 1: a wave runs out from the centre
    float sweep;     // 0 to 1.3, again and again while writing
    float fill;      // 0 to 1, once per answer
    float corner;
    vec4 color;
    vec4 ink;
};

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}
float cloud(vec2 p) { return 0.6 * noise(p) + 0.28 * noise(p * 2.1 + 7.0) + 0.12 * noise(p * 4.3 + 3.0); }
float ring(vec2 p, float wide) { return (1.0 - hit) * exp(-abs(length(p - res * 0.5) - hit * length(res) * 0.55) / wide); }
// Inside the rounded frame: how far its edge is.
float inside(vec2 p) { vec2 q = abs(p - res * 0.5) - res * 0.5 + corner; return corner - length(max(q, 0.0)) - min(max(q.x, q.y), 0.0); }

// Each returns its light; w is how much of it turns from the accent to the ink.
float tide(vec2 p, out float w) {
    float I = 0.0, y = res.y - p.y, side = min(p.x, res.x - p.x);
    w = 0.0;
    for (int i = 0; i < 4; i++) {
        float f = float(i);
        float top = res.y * (0.14 + 0.13 * e + 0.26 * a) * (1.0 - 0.17 * f)
            + clamp(res.y / 200.0, 0.25, 1.0) * (7.0 + 13.0 * e + 16.0 * (1.0 - hit)) * (sin(p.x * 0.013 + time * (0.9 + 0.2 * f) + f * 1.7) + 0.5 * sin(p.x * 0.027 - time * 1.3 + f * 2.3));
        top += s * min(res.y * 0.53, 330.0) * (1.0 - 0.16 * f) * exp(-side / (34.0 + 10.0 * f)) * (0.85 + 0.15 * sin(time * 3.0 + f));
        float d = top - y;
        float crest = exp(-abs(d) / 1.1) * (0.55 - 0.1 * f) + exp(-abs(d) / 9.0) * 0.10;
        I += smoothstep(0.0, 90.0, d) * 0.075 + crest;
        if (i == 0) w = crest * 0.35;
    }
    return I;
}
float relief(vec2 p, out float w) {
    vec2 q = p * 0.0062, l = p - vec2(0.0, res.y * 0.45), r = p - vec2(res.x, res.y * 0.45);
    float f = cloud(q + vec2(time * 0.05, time * 0.035)) * 1.25 + 0.12 * sin(q.x * 1.4 + time * 0.3) * e;
    f += s * 0.75 * (exp(-dot(l, l) / 9000.0) + exp(-dot(r, r) / 9000.0)) + (1.0 - hit) * 0.12 * sin(hit * 18.0 - length(p - res * 0.5) * 0.04);
    float v = f * 13.0, m = v / 5.0;
    float line = 1.0 - smoothstep(0.0, 1.2, (0.5 - abs(fract(v) - 0.5)) / max(fwidth(v), 1e-4));
    float major = 1.0 - smoothstep(0.0, 1.5, (0.5 - abs(fract(m) - 0.5)) / max(fwidth(m), 1e-4));
    float lit = a * exp(-abs(p.y - sweep * res.y) / 38.0);
    w = lit * line * 0.5;
    return line * (0.20 + 0.12 * e) + major * 0.28 + smoothstep(0.45, 1.2, f) * 0.12 + line * lit * 0.6;
}
float dots(vec2 p, out float w) {
    vec2 i = floor(p / 13.0), q = (i + 0.5) * 13.0;
    float v = smoothstep(0.42, 0.85, cloud(q * 0.011 + vec2(time * 0.22, -time * 0.3))) * (0.5 + 0.5 * e);
    float x = abs(q.x - res.x * 0.5) / (res.x * 0.5);
    float run = s * (exp(-abs(x - fract(time * 0.55)) * 14.0) + 0.8 * smoothstep(0.86, 1.0, x));
    float row = a * (exp(-abs(q.y - sweep * res.y) / 20.0) + 0.25 * step(q.y, fill * res.y) * hash(i + floor(time * 3.0)));
    v = clamp(v * (1.0 - 0.5 * s) + run + row + ring(q, 22.0), 0.0, 1.0);
    w = v * v * 0.3;
    float r = 0.7 + 2.9 * v;
    return (1.0 - smoothstep(r - 0.5, r + 0.7, length(p - q))) * (0.16 + 0.62 * v);
}
float streams(vec2 p, out float w) {
    float I = 0.0, x = p.x / res.x, along = mix(x, abs(x - 0.5) * 1.4, step(0.5, s));
    w = 0.0;
    // One thread every 33 px, so they keep their place as a bar grows; a low bar holds them closer.
    float room = clamp(res.y / 200.0, 0.25, 1.0);
    for (int i = 0; i < 36; i++) {
        float f = float(i);
        if (f * 33.0 > res.y) break;
        float y = 33.0 * (f + 0.5) + 74.0 * room * (noise(vec2(x * 2.1 + f * 0.13 - time * 0.12, f * 0.21 + time * 0.07)) - 0.5) * (0.7 + 0.5 * e);
        y += s * (y - res.y * 0.5) * 0.55 * sin(x * 3.1416) + (1.0 - hit) * 14.0 * room * sin(x * 20.0 - hit * 18.0);
        float d = abs(p.y - y);
        // a only lights the threads: in the speed it would make the sparks jump as it changes
        float u = fract(along * 0.8 - time * (0.18 + 0.05 * hash(vec2(f, 2.0))) + hash(vec2(f, 9.0)));
        float spark = pow(u, 9.0) * (1.0 - smoothstep(0.93, 1.0, u)) * 1.3;
        I += exp(-d / 0.9) * (0.17 + 0.10 * a) + exp(-d / 7.0) * 0.035 + spark * (exp(-d / 1.3) * 0.75 + exp(-d / 8.0) * 0.22);
        w += spark * exp(-d / 1.2) * 0.6;
    }
    return I;
}
float edge(vec2 p, out float w) {
    float d = max(0.0, inside(p)), L = 0.0;
    vec2 c = (p - res * 0.5) / res;
    float turn = atan(c.y, c.x) / 6.28318;
    for (int i = 0; i < 2; i++) {
        float u = fract(turn - time * 0.13 + float(i) * 0.5);
        L += pow(u, 5.0) * (1.0 - smoothstep(0.82, 1.0, u)) * 1.7;
    }
    L *= 1.0 - 0.8 * s;
    L += s * smoothstep(0.22, 0.5, abs(c.x)) * (0.75 + 0.25 * sin(time * 5.0 + p.y * 0.03));
    L += a * smoothstep(-0.08, 0.08, fill * 1.15 - (1.0 - p.y / res.y)) * 0.75 + (1.0 - hit) * 0.9;
    // A low bar has no room for the wide glow. The noise goes round without a seam.
    float room = clamp(res.y / 220.0, 0.3, 1.0), n = 0.75 + 0.5 * noise(normalize(c + 1e-4) * 4.0 + time * 0.5);
    w = exp(-d / 1.6) * L * 0.6;
    return exp(-d / 1.5) * (0.16 + 0.8 * L) + room * (exp(-d / ((13.0 + 9.0 * e) * room)) * 0.42 * L * n + exp(-d / (46.0 * room)) * 0.16 * L);
}
vec2 node(vec2 i, float f) { float k = hash(i + f * 17.0) * 6.283; return i + 0.5 + 0.34 * vec2(sin(time * 0.5 + k), cos(time * 0.43 + k * 1.7)); }
float synapse(vec2 q, vec2 u, vec2 v, float z, float dim, float f, inout float w) {
    float len = length(u - v);
    if (len > 1.25) return 0.0;
    vec2 d = v - u;
    float k = clamp(dot(q - u, d) / dot(d, d), 0.0, 1.0), off = length(q - u - d * k) * z;
    if (u.x + u.y * 0.3 > v.x + v.y * 0.3) k = 1.0 - k;
    float id = hash(floor(u) + floor(v) + f * 5.0), beat = time * 0.6 + id;
    float pulse = exp(-abs(k - fract(beat)) * len * z / 5.0) * exp(-off / 1.4) * step(0.62 - 0.25 * e - 0.2 * a, hash(vec2(id * 91.0, floor(beat)))) * dim;
    w += pulse * 0.5;
    return exp(-off / 0.75) * (1.25 - len) * dim * 0.62 + pulse * 0.9;
}
float network(vec2 p, out float w) {
    float I = 0.0;
    w = 0.0;
    for (int l = 0; l < 3; l++) {
        float f = float(l);
        float z = l == 0 ? 118.0 : l == 1 ? 78.0 : 50.0, dim = l == 0 ? 1.0 : l == 1 ? 0.5 : 0.24, r = l == 0 ? 2.6 : l == 1 ? 1.9 : 1.3;
        vec2 q = (p + vec2(time * (7.0 - 2.0 * f), -time * (3.0 - f)) + f * 41.0) / z;
        q.x += s * 0.35 * sin((p.x / res.x - 0.5) * 3.1416);
        vec2 at = floor(q), mid = node(at, f);
        for (int j = 0; j < 9; j++) {
            vec2 cell = vec2(mod(float(j), 3.0) - 1.0, floor(float(j) / 3.0) - 1.0), v = node(at + cell, f);
            float d = length(q - v) * z, beat = 0.6 + 0.4 * sin(time * 2.0 + hash(at + cell + f) * 40.0);
            I += dim * ((1.0 - smoothstep(r - 0.6, r + 1.0, d)) * 0.8 + exp(-d / (r * 3.0)) * 0.28 * beat);
            w += dim * (1.0 - smoothstep(r - 1.2, r, d)) * 0.3 * beat;
            if (j != 4) I += synapse(q, mid, v, z, dim, f, w);
        }
        // The four that cross this cell without starting from it.
        vec2 n = node(at + vec2(0.0, -1.0), f), b = node(at + vec2(0.0, 1.0), f), west = node(at + vec2(-1.0, 0.0), f), east = node(at + vec2(1.0, 0.0), f);
        I += synapse(q, n, west, z, dim, f, w) + synapse(q, west, b, z, dim, f, w) + synapse(q, east, n, z, dim, f, w) + synapse(q, b, east, z, dim, f, w);
    }
    return (I + 0.4 * ring(p, 14.0)) * 0.85;
}

void main() {
    vec2 p = qt_TexCoord0 * res;
    float w = 0.0, I;
    if (kind < 1.5) I = tide(p, w);
    else if (kind < 2.5) I = relief(p, w);
    else if (kind < 3.5) I = dots(p, w);
    else if (kind < 4.5) I = streams(p, w);
    else if (kind < 5.5) I = edge(p, w);
    else I = network(p, w);
    // Quieter under the words as they come; the tide and the frame leave them room already.
    float most = kind > 4.5 && kind < 5.5 ? 1.0 : kind < 1.5 ? 0.78 : 0.78 - 0.36 * a;
    I = (1.0 - exp(-I * 1.25)) * shown * most * smoothstep(-0.5, 0.5, inside(p)) * qt_Opacity;
    fragColor = vec4(mix(color.rgb, ink.rgb, clamp(w, 0.0, 0.7)) * I, I);
}
