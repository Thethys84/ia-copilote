#version 440
// A strand (crisp, in a faint glow) or a cell body (a lit membrane around its nucleus).
layout(location = 0) in vec2 uv;
layout(location = 1) in float column;
layout(location = 2) in vec4 tint;
layout(location = 3) in vec2 kind;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float cells;
    float strands;
    float side;
    float k;
    float spin;
    float turn;
    float flow;
    float clock;
    float energy;
    float assemble;
    float halo;
    float dock;
    float rings;
    float hollow;
    float half_;     // -1: the far half, 1: the near half
    vec4 hitAngle;
    vec4 hitAge;
    vec4 reachA;
    vec4 reachB;
    vec4 ends;
    vec4 colorA;
    vec4 colorB;
    vec4 ink;
};

void main() {
    // The last cell of each strand only leads to the next one; a body is its first cell alone.
    float cell = mod(floor(column), 15.0);
    if (cell > 13.5 || tint.a < 0.004 || (kind.x > 0.5 && cell > 0.5)) discard;
    float a;
    vec3 c = tint.rgb;
    if (kind.x > 0.5) {
        float px = length(uv) * kind.y * 4.0, r = kind.y;
        float body = 1.0 - smoothstep(r - 0.6, r + 0.6, px);
        float glow = 0.34 * pow(max(0.0, 1.0 - length(uv)), 2.2);
        a = max(body * mix(0.72, 1.0, smoothstep(r * 0.45, r * 0.95, px) + 1.0 - smoothstep(0.0, r * 0.55, px)), glow);
        c = mix(c, ink.rgb, 0.6 * (1.0 - smoothstep(0.0, r * 0.6, px)));
    } else {
        float px = abs(uv.y) * (kind.y + 4.0 * k), r = kind.y;
        a = (1.0 - smoothstep(max(0.0, r - 0.5), r + 0.5, px)) * min(1.0, r + 0.25);
        a = max(a, 0.13 * pow(max(0.0, 1.0 - abs(uv.y)), 2.0));
    }
    a *= tint.a * qt_Opacity;
    fragColor = vec4(c * a, a);
}
