#version 440
// A living network on a sphere: neurons (a body and its branching dendrites) and the axons between them, each ending in
// a small bulb just short of the next cell. Impulses run along the axons. A web search grows an axon to the widget's
// side. The mesh is one long ribbon cut into strands of SEG cells; the fragment shader throws away the cells between
// two strands.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 uv;        // along and across a strand; across both ways for a cell body
layout(location = 1) out float column;
layout(location = 2) out vec4 tint;
layout(location = 3) out vec2 kind;      // x: 1 for a cell body, y: the half width in px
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

const float PI = 3.14159265, SEG = 14.0;
float hash(float n) { return fract(sin(n * 12.9898 + 4.1414) * 43758.5453); }

// A cell's place on the sphere (golden spiral, a little loose), before it turns.
vec3 cell(float i) {
    float y = 1.0 - 2.0 * (i + 0.5) / cells, r = sqrt(1.0 - y * y), a = i * 2.399963 + 0.35 * (hash(i) - 0.5);
    return vec3(cos(a) * r, y, sin(a) * r) * (0.90 + 0.14 * hash(i + 31.0));
}
vec3 aside(vec3 n, float a) {
    vec3 u = normalize(cross(n, abs(n.y) < 0.9 ? vec3(0, 1, 0) : vec3(1, 0, 0)));
    return u * cos(a) + cross(n, u) * sin(a);
}
// Two main dendrites in three leave the body; every third one branches off the one before.
vec3 stem(float i, float d, float u) {
    vec3 a = cell(i), n = normalize(a);
    float h = hash(i * 7.0 + d), way = d * 2.2 + 6.28 * hash(i + 3.0);
    vec3 dir = normalize(aside(n, way) + n * (0.5 * h - 0.15)), bend = aside(n, way + 1.57);
    return a + dir * u * (0.13 + 0.15 * h) + bend * 0.035 * sin(u * 4.0 + h * 6.0) * u;
}
vec3 dendrite(float i, float d, float u) {
    if (mod(d, 3.0) < 1.5) return stem(i, d, u);
    vec3 a = stem(i, d - 1.0, 0.5), b = stem(i, d - 1.0, 1.0), n = normalize(cell(i));
    vec3 dir = normalize(b - a);
    return a + (dir * 0.8 + cross(n, dir) * (hash(i + d) < 0.5 ? 0.6 : -0.6)) * u * 0.10;
}
vec3 turned(vec3 p) {
    float c = cos(spin), s = sin(spin), ct = cos(0.35), st = sin(0.35);
    p = vec3(p.x * c + p.z * s, p.y, -p.x * s + p.z * c);
    return vec3(p.x, p.y * ct - p.z * st, p.y * st + p.z * ct);
}
float shockAt(vec3 p) {
    float sum = 0.0;
    for (int i = 0; i < 4; i++) {
        if (hitAge[i] >= 1.0) continue;
        float d = (acos(clamp(dot(normalize(p), vec3(cos(hitAngle[i]), sin(hitAngle[i]), 0.0)), -1.0, 1.0)) - hitAge[i] * 3.6) * 4.0;
        sum += exp(-d * d) * (1.0 - hitAge[i]);
    }
    return sum;
}
vec2 flatten_(vec3 p) { return p.xy * side * 0.385 * (1.0 + 0.10 * p.z) * (0.04 + 0.96 * assemble); }

// An axon: from one cell to a neighbour, bowed outwards, stopping short of it.
vec3 axon(float from, float to, float h, float u) {
    vec3 a = cell(from), b = cell(to), m = (a + b) * 0.5, n = normalize(m);
    vec3 over = m * 1.10 + normalize(cross(n, b - a)) * (h - 0.5) * 0.34;
    u *= 0.90;
    vec3 p = mix(mix(a, over, u), mix(over, b, u), u);
    return p + n * 0.012 * sin(u * 16.0 + h * 9.0 + flow * 0.8);
}

void main() {
    float perStrand = SEG + 1.0;
    float col = floor(qt_MultiTexCoord0.x * (strands * perStrand - 1.0) + 0.5);
    float s = floor(col / perStrand), j = col - s * perStrand, u = j / SEG, across = qt_MultiTexCoord0.y * 2.0 - 1.0;
    float du = 0.04, light = 0.0, width = 0.0, spark = 0.0;
    vec2 pos = vec2(0.0), ahead = vec2(1.0, 0.0);
    vec3 p = vec3(0.0, 0.0, 1.0);
    bool loose = false;         // a search's strand: not on the sphere
    kind = vec2(0.0, 1.0);
    uv = vec2(u, across);

    if (s < cells) {
        // The body: one square, the rest of the strand folded away.
        p = turned(cell(s));
        float h = hash(s + 11.0), depth = 0.5 + 0.5 * p.z, shock = shockAt(p);
        float fire = pow(0.5 + 0.5 * sin(flow * (1.1 + h) + h * 40.0), 14.0) * (0.15 + energy) + shock;
        pos = flatten_(p) * (1.0 + 0.05 * shock);
        light = mix(0.30, 0.95, depth) + fire;
        width = mix(1.5, 2.9, depth) * (0.75 + 0.6 * h) + min(fire, 1.0) * 0.6;
        if (halo > 0.0) {
            float a = atan(p.y, p.x), ring = mod(s, rings), step_ = 2.0 * PI / max(1.0, floor(cells / rings));
            float at = mix(a, floor(s / rings) * step_ + 0.5 * ring * step_, smoothstep(0.0, 1.0, dock)) + turn * (1.0 - 0.15 * ring);
            float out_ = mix((0.35 + 0.10 * h) * side, max(side * 0.075, 18.0 * k) + ring * 7.0 * k, dock);
            pos = mix(pos, vec2(cos(at), sin(at)) * out_ * (0.04 + 0.96 * assemble), halo);
            light = mix(light, 0.85, halo);
            width = mix(width, mix(1.2 + 1.2 * h, 1.5, dock), halo);
        }
        spark = clamp(fire, 0.0, 1.0);
        width *= k;
        kind = vec2(1.0, width);
        uv = vec2(min(j, 1.0) * 2.0 - 1.0, across);
        // Four times the body: room for its glow.
        pos += uv * width * 4.0;
    } else if (s < strands - 30.0) {
        float id = s - cells;
        vec3 q;
        if (id < cells * 3.0) {
            float from = mod(id, cells), lane = floor(id / cells), to = from + (lane < 0.5 ? 5.0 : lane < 1.5 ? 8.0 : 13.0), h = hash(id + 77.0);
            if (to < cells && distance(cell(from), cell(to)) < 0.98) {
                p = turned(axon(from, to, h, u));
                q = turned(axon(from, to, h, u + du));
                light = 0.34 + 0.12 * energy;
                width = 0.60 + 0.5 * pow(1.0 - u, 3.0) + 1.2 * exp(-pow((u - 0.93) * 16.0, 2.0)) - 0.35 * step(0.99, u);
                // The impulse: some axons fire at each beat, more with the work.
                float beat = flow * (0.45 + 0.35 * h) + h * 13.0, n = floor(beat);
                if (hash(n * 3.7 + id) < 0.06 + 0.50 * energy) {
                    float d = u - fract(beat) * 1.4 + 0.1;
                    spark = d > 0.0 ? exp(-d * d * 500.0) : exp(-d * d * 40.0);
                }
            }
        } else {
            id -= cells * 3.0;
            float from = mod(id, cells), d = floor(id / cells);
            p = turned(dendrite(from, d, u));
            q = turned(dendrite(from, d, u + du));
            light = 0.50 * (1.0 - 0.55 * u);
            width = mod(d, 3.0) < 1.5 ? mix(1.35, 0.35, sqrt(u)) : mix(0.7, 0.3, u);
        }
        if (width > 0.0) {
            float depth = 0.5 + 0.5 * p.z, shock = shockAt(p);
            spark = clamp(spark + 0.35 * shock, 0.0, 1.0);
            pos = flatten_(p);
            ahead = flatten_(q) - pos;
            light = (light * mix(0.30, 1.05, depth) + spark) * (1.0 - smoothstep(0.0, 0.7, halo));
            width *= mix(0.6, 1.15, depth) * k * (1.0 + 0.5 * spark);
        }
    } else {
        // A web search: one long axon for each, and its four endings.
        loose = true;
        float id = s - (strands - 30.0);
        int ray = int(floor(id / 5.0));
        float part = mod(id, 5.0), r = ray < 4 ? reachA[ray] : reachB[ray - 4];
        if (r > 0.01) {
            bool right = ray == 0 || ray == 2 || ray == 4;
            float lift = ray < 2 ? -1.0 : ray < 4 ? 1.0 : 0.0, slope = lift * PI / 6.0, a = right ? slope : PI - slope;
            vec2 from = vec2(cos(a), sin(a)) * side * 0.37, to = vec2(right ? ends.y - 4.5 * k : 4.5 * k - ends.x, lift * (right ? ends.w : ends.z));
            vec2 way = to - from, n = normalize(vec2(-way.y, way.x));
            float fork = 0.72, w0 = u, w1 = u + du;
            vec2 off0 = vec2(0.0), off1 = vec2(0.0);
            if (part < 0.5) { w0 *= fork; w1 *= fork; } else {
                w0 = fork + (1.0 - fork) * u;
                w1 = fork + (1.0 - fork) * (u + du);
                // They open along the frame, so none reaches past it.
                off0 = vec2(0.0, 1.0) * (part - 2.5) * side * 0.055 * u * u * (2.0 - u);
                off1 = vec2(0.0, 1.0) * (part - 2.5) * side * 0.055 * (u + du) * (u + du) * (2.0 - u - du);
            }
            #define SWAY(w) (n * side * 0.018 * sin((w) * 11.0 + float(ray) * 2.0) * sin(min((w) / fork, 1.0) * PI))
            pos = from + way * w0 + SWAY(w0) + off0;
            ahead = from + way * w1 + SWAY(w1) + off1 - pos;
            float grown = 1.0 - smoothstep(r - 0.02, r + 0.02, w0);
            float d = fract(w0 * 1.2 - clock * 0.75 + float(ray) * 0.3);
            spark = pow(d, 9.0);
            light = (0.65 + spark) * grown;
            width = (part < 0.5 ? mix(1.9, 1.1, u) : mix(1.0, 0.5, u) + 1.5 * smoothstep(0.92, 1.0, u)) * k * (1.0 + 0.6 * spark);
        }
    }

    if (kind.x < 0.5) {
        kind.y = max(width, 0.001);
        vec2 n = length(ahead) > 0.0001 ? normalize(vec2(-ahead.y, ahead.x)) : vec2(0.0);
        // Wider than the strand: room for a soft edge and its glow.
        pos += n * across * (width > 0.0 ? width + 4.0 * k : 0.0);
        if (loose) pos.x = clamp(pos.x, -ends.x, ends.y);
    }
    float near = loose ? 1.0 : mix(smoothstep(-0.06, 0.06, p.z), 1.0, smoothstep(0.0, 0.4, halo));
    light *= half_ > 0.0 ? near : 1.0 - near;
    // Over the words the strands thin out; the bodies and the impulses still pass in front.
    float over = loose ? 0.0 : hollow * (1.0 - halo) * (1.0 - smoothstep(0.17, 0.28, length(pos) / side));
    light *= mix(1.0, p.z < 0.0 ? 0.35 : kind.x > 0.5 ? 0.9 : 0.16 + 0.4 * spark, over);
    light *= smoothstep(0.0, 0.2, assemble);

    column = col;
    vec3 c = mix(colorA.rgb, colorB.rgb, loose ? 0.0 : smoothstep(-0.8, 0.8, p.y));
    tint = vec4(mix(c, ink.rgb, clamp(spark, 0.0, 1.0)), clamp(light, 0.0, 1.0));
    gl_Position = qt_Matrix * vec4(vec2(side * 0.5) + pos, 0.0, 1.0);
}
