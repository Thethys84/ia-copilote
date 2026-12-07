#version 440
// One point of the orb: a crisp dot in a faint glow.
layout(location = 0) in vec2 corner;
layout(location = 1) in float column;
layout(location = 2) in vec4 tint;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float count;     // points
    float side;      // the orb's side, px
    float k;         // the widget's scale
    float spin;
    float turn;      // how far the halo has turned
    float flow;      // the clock of the points (stops while they are anchored)
    float energy;    // 0 at rest, 1 in full activity
    float assemble;  // 0: gathered in one place, 1: the sphere
    float halo;      // 1: the points circle the bubble
    float dock;      // 1: tidy rings around the small core
    float rings;     // how many of those
    float hollow;    // 1: words inside
    float half_;     // -1: the far half, 1: the near half
    vec4 hitAngle;   // the last four impacts: where on the rim
    vec4 hitAge;     // and how old, 0 to 1 (1: over)
    vec4 colorA;
    vec4 colorB;
    vec4 ink;
};

void main() {
    // Odd cells only join two points.
    if (mod(floor(column), 2.0) > 0.5 || tint.a < 0.004) discard;
    float d = length(corner);
    float aa = max(fwidth(d), 0.001);
    float dot_ = 1.0 - smoothstep(0.36 - aa, 0.36 + aa, d);
    float glow = 0.22 * pow(max(0.0, 1.0 - d), 2.0);
    float a = tint.a * max(dot_, glow) * qt_Opacity;
    fragColor = vec4(tint.rgb * a, a);
}
