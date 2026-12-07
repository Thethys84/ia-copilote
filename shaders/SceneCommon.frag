// Shared by the scene shaders (Mercury, Singularity, Aurora, Crystal, NiHiL): the uniforms, some noise, and where each web
// search lands. `p` is always counted from the orb's centre, in radii, y down.
#define PI 3.14159265
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;    // the orb's radius, px
    float t;
    float e;         // energy, 0 at rest to 1
    float hit;       // age of the last impact, 0 to 1 (1: over)
    float hollow;    // 1: words in the middle
    vec2 res;        // the item, px
    vec2 c;          // the orb's centre in it, px
    vec4 reachA;     // how far each of the six searches has gone
    vec4 reachB;
    vec4 ends;       // px: to the left side, to the right side, and how high the beams land on each
    vec4 tint;
    float hitAt;     // where the last impact struck, radians
    float rest;      // 1: the orb is small
    float remain;    // the time left before it goes small, 1 to 0
};
#define col tint.rgb
#define R radius

float hash(vec3 p) {
    p = fract(p * 0.3183 + 0.1);
    p *= 17.0;
    return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float noise(vec3 x) {
    vec3 i = floor(x), f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
               mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1)), f.x), f.y), f.z);
}
mat2 rot(float a) {
    float s = sin(a), k = cos(a);
    return mat2(k, -s, s, k);
}
float reach(int i) { return i < 4 ? reachA[i] : reachB[i - 4]; }
// Even: the right side. Pairs: above, below, level.
vec2 end(int i) {
    bool right = i == 0 || i == 2 || i == 4;
    float lift = i < 2 ? -1.0 : i < 4 ? 1.0 : 0.0;
    return vec2(right ? ends.y : -ends.x, lift * (right ? ends.w : ends.z)) / R;
}
// Along the direction d, and across it.
vec2 along(vec2 p, vec2 d) {
    vec2 n = normalize(d);
    return vec2(dot(p, n), n.x * p.y - n.y * p.x);
}
vec2 here() { return (qt_TexCoord0 * res - c) / R; }
// Light adds up, so it counts as its own opacity.
void put(vec3 light, float a) {
    float o = clamp(max(a, max(light.r, max(light.g, light.b))), 0.0, 1.0);
    fragColor = vec4(min(light, vec3(o)), o) * qt_Opacity;
}
