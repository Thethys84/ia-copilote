#version 440
// The orb's points, placed by the graphics card. The mesh is one strip of cells: every other cell is a point (a small
// square around it), the cells between two points are thrown away by the fragment shader.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 corner;
layout(location = 1) out float column;
layout(location = 2) out vec4 tint;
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

const float PI = 3.14159265;
float hash(float n) { return fract(sin(n * 12.9898 + 4.1414) * 43758.5453); }

void main() {
    float col = floor(qt_MultiTexCoord0.x * (2.0 * count - 1.0) + 0.5);
    float id = floor(col / 2.0);
    float h = hash(id), h2 = hash(id + 517.0);

    // Evenly along a spiral from pole to pole: neighbours in the strip are neighbours on the sphere.
    float y0 = 1.0 - 2.0 * (id + 0.5) / count;
    float lon = sqrt(count * PI) * asin(y0) + spin;
    float r0 = sqrt(1.0 - y0 * y0);
    vec3 p = vec3(cos(lon) * r0, y0, sin(lon) * r0);
    float ct = cos(0.42), st = sin(0.42);
    p = vec3(p.x, p.y * ct - p.z * st, p.y * st + p.z * ct);
    p = vec3(p.x * 0.966 - p.y * 0.259, p.x * 0.259 + p.y * 0.966, p.z);

    // A slow swell runs over the sphere, stronger with the work; an impact sends a ring across it.
    float swell = (sin(3.1 * p.x + flow * 1.3) + sin(3.7 * p.y - flow * 1.1) + sin(2.9 * p.z + flow * 0.9)) / 3.0;
    float shock = 0.0;
    for (int i = 0; i < 4; i++) {
        float age = hitAge[i];
        if (age >= 1.0) continue;
        float away = acos(clamp(dot(p, vec3(cos(hitAngle[i]), sin(hitAngle[i]), 0.0)), -1.0, 1.0));
        float d = (away - age * 3.6) * 4.5;
        shock += exp(-d * d) * (1.0 - age);
    }
    float radius = 0.385 * side * (1.0 + swell * (0.015 + 0.06 * energy) + shock * 0.055) * (0.04 + 0.96 * assemble);
    float z = p.z;
    vec2 pos = p.xy * radius * (1.0 + 0.10 * z);
    float depth = 0.5 + 0.5 * z;
    float light = mix(0.16, 0.85, depth * depth) * (0.75 + 0.5 * swell) + shock * 0.8;
    light += pow(0.5 + 0.5 * sin(flow * (1.0 + h) + h2 * 40.0), 24.0) * (0.25 + energy);
    float size = mix(0.65, 1.25, depth) * (0.75 + 0.55 * h * h * h * 2.0) + shock * 0.3;

    // Over the words, few points pass, but plain to see.
    float over = hollow * (1.0 - halo) * (1.0 - smoothstep(0.20, 0.29, length(pos) / side)) * step(0.0, z);
    light *= mix(1.0, h2 > 0.80 ? 1.5 : 0.10, over);
    size *= mix(1.0, h2 > 0.80 ? 1.5 : 0.8, over);

    // The halo: three orbits, each with its trail of light. Then the rings: a few places shared by all the points.
    if (halo > 0.0) {
        float a = atan(p.y, p.x);
        float orbit = mod(id, 3.0);
        float pace = turn * (1.0 - 0.2 * orbit);
        float wide = (0.355 + 0.042 * orbit + 0.016 * (h - 0.5)) * side;
        float step_ = 2.0 * PI / 24.0;
        float ring = mod(id, rings);
        float tidy = max(side * 0.075, 18.0 * k) + ring * 7.0 * k;
        float at = mix(a, (floor(a / step_ + 0.5) + 0.5 * mod(ring, 2.0)) * step_, dock) + pace;
        vec2 there = vec2(cos(at), sin(at)) * mix(wide, tidy, dock) * (0.04 + 0.96 * assemble);
        float trail = fract((a + orbit * 2.1) / (2.0 * PI));
        pos = mix(pos, there, halo);
        light = mix(light, mix(0.12 + 1.0 * trail * trail * trail, 0.32 / (1.0 + 0.5 * ring), dock) + shock, halo);
        size = mix(size, mix(0.6 + 0.7 * trail * (0.5 + h), 1.15, dock), halo);
    }

    float nearSide = mix(smoothstep(-0.05, 0.05, z), 1.0, smoothstep(0.0, 0.4, halo));
    light *= half_ > 0.0 ? nearSide : 1.0 - nearSide;
    light *= smoothstep(0.0, 0.15, assemble);

    corner = vec2(mod(col, 2.0) * 2.0 - 1.0, qt_MultiTexCoord0.y * 2.0 - 1.0);
    column = col;
    vec3 c = mix(colorA.rgb, colorB.rgb, smoothstep(-0.7, 0.7, p.y + 0.5 * swell));
    tint = vec4(mix(c, ink.rgb, clamp(shock + over * step(0.80, h2) + (light - 0.9), 0.0, 1.0)), clamp(light, 0.0, 1.0));
    // The square is three times the point: room for its glow.
    gl_Position = qt_Matrix * vec4(vec2(side * 0.5) + pos + corner * size * k * 3.0, 0.0, 1.0);
}
