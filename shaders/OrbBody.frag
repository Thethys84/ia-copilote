#version 440
// The orb's bubble: a ball of glass with slow plasma inside, quiet in the middle where the words are, bright at the
// rim, and its glow around. Small (`dock`), it turns into a point of light.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float extent;    // half the item, in radii of the ball
    float time;
    float energy;
    float hollow;
    float dock;
    float dark;      // 1: light ink on a dark ground
    vec4 hitAngle;
    vec4 hitAge;
    vec4 colorA;
    vec4 colorB;
    vec4 ink;
};

float hash(vec3 p) {
    p = fract(p * 0.3183099 + 0.1);
    p *= 17.0;
    return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float noise(vec3 x) {
    vec3 i = floor(x), f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
               mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { return 0.55 * noise(p) + 0.29 * noise(p * 2.03 + 7.1) + 0.16 * noise(p * 4.1 + 3.7); }

void main() {
    vec2 p = (qt_TexCoord0 * 2.0 - 1.0) * extent;
    float r = length(p);
    float aa = max(fwidth(r), 0.001);
    float inside = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
    float z = sqrt(max(0.0, 1.0 - r * r));
    vec3 n = vec3(p, z);

    float flash = 0.0;
    for (int i = 0; i < 4; i++) {
        if (hitAge[i] >= 1.0) continue;
        float facing = 0.5 + 0.5 * dot(p / max(r, 0.001), vec2(cos(hitAngle[i]), sin(hitAngle[i])));
        flash += pow(facing, 6.0) * (1.0 - hitAge[i]) * (1.0 - hitAge[i]);
    }

    // Plasma: noise bent by noise, drawn as fine bright folds over a soft cloud.
    vec3 q = n * 1.35 + vec3(0.0, time * 0.10, time * 0.16);
    vec3 bend = vec3(fbm(q), fbm(q + 5.2), fbm(q + 9.7));
    float cloud = fbm(q + 2.2 * bend);
    float folds = pow(1.0 - abs(2.0 * cloud - 1.0), 9.0);
    float rim = pow(1.0 - z, 2.4);
    float calm = mix(1.0, 0.16 + 0.84 * smoothstep(0.45, 0.95, r), hollow);
    float plasma = (folds * 0.55 + smoothstep(0.42, 0.8, cloud) * 0.35) * (0.40 + 0.60 * energy) * calm * (0.45 + 0.55 * smoothstep(0.1, 0.9, r));

    // Glass: a lit rim, brighter at the top left, and one soft reflection.
    float lit = 0.5 + 0.5 * dot(normalize(vec3(-0.55, -0.75, 0.35)), n);
    float edge = rim * (0.25 + 0.75 * lit * lit) * (0.65 + 0.35 * energy);
    vec2 s = (p - vec2(-0.34, -0.60)) * mat2(0.87, -0.5, 0.5, 0.87);
    float shine = exp(-(s.x * s.x * 14.0 + s.y * s.y * 90.0)) * 0.30;

    vec3 hue = mix(colorA.rgb, colorB.rgb, smoothstep(0.25, 0.75, 0.5 * bend.x + 0.25 + 0.25 * sin(atan(p.y, p.x) + time * 0.25)));
    float light = clamp(plasma + edge + flash * rim * 1.5, 0.0, 1.0);
    vec3 glass = dark > 0.5 ? vec3(0.0) : vec3(1.0);
    float body = 0.26 * (1.0 - 0.5 * rim);
    vec4 c = vec4(glass * body, body);
    c = vec4(hue * light, light) + c * (1.0 - light);
    float white = clamp(shine + folds * plasma * 0.5 + edge * edge * 0.5, 0.0, 1.0);
    c = vec4(ink.rgb * white, white) + c * (1.0 - white);

    // Small: a point of light.
    float star = mix(0.75, 1.0, z);
    c = mix(c, vec4(mix(hue, ink.rgb, 0.35 + 0.5 * z) * star, star), smoothstep(0.55, 1.0, dock));
    c *= inside;

    float out_ = max(0.0, r - 1.0);
    float fade = 1.0 - smoothstep(0.6, 1.0, (r - 1.0) / max(0.001, extent - 1.0));
    float glow = (1.0 - inside) * fade * (exp(-out_ * 7.0) * (0.16 + 0.20 * energy + 0.4 * flash) + exp(-out_ * 2.2) * (0.05 + 0.10 * energy));
    glow = mix(glow, (1.0 - inside) * fade * exp(-out_ * 3.0) * 0.5, dock);
    c += vec4(hue * glow, glow);
    fragColor = c * qt_Opacity;
}
