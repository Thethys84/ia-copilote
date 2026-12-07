#version 440
#extension GL_GOOGLE_include_directive : enable
// NiHiL: the ring of sixty ticks of the family's welcome screen. At work each tick moves between a tenth and all of its
// length. For a web search one tick runs out to the widget's side and comes back. After an answer the ring empties,
// clockwise, until the orb goes to rest.
#include "SceneCommon.frag"

const float TAU = 6.28318531, TICKS = 60.0, BASE = 0.80, FULL = 0.36;

float apart(float a, float b) { return abs(mod(a - b + PI, TAU) - PI); }
// The part of its full length a tick shows, 0.1 to 1. SceneSketch.qml has the same sum.
float size(float i, float angle) {
    float still = mod(i, 5.0) < 0.5 ? 0.50 : 0.28;
    float a = 0.5 + 0.5 * sin(t * 3.4 + i * 0.9 + 1.6 * sin(i * 1.7 + t * 1.3)), b = 0.5 + 0.5 * sin(t * 2.1 - i * 0.37);
    float l = mix(still, 0.1 + 0.9 * a * (0.35 + 0.65 * b), clamp(e * 1.8, 0.0, 1.0));
    for (int k = 0; k < 6; k++) {
        if (reach(k) < 0.01) continue;
        vec2 g = end(k);
        float d = apart(angle, atan(g.y, g.x)) / 0.17;
        l = mix(l, 1.0, min(1.0, reach(k) * 3.0) * exp(-d * d));
    }
    if (hit < 1.0) {
        float d = (apart(angle, hitAt) - hit * 3.6) * 3.0;
        l += exp(-d * d) * (1.0 - hit);
    }
    return clamp(l, 0.1, 1.0);
}
void main() {
    vec2 p = here();
    float r = length(p), px = r * R;
    // The heart, with a light caught along its top; small, a full disc.
    float heart = mix(0.70, 0.42, rest) * R;
    float a = mix(0.07 + 0.04 * e, 0.9, rest) * (1.0 - smoothstep(heart - 0.7, heart + 0.7, px));
    a += 0.35 * (1.0 - rest) * exp(-pow((px - heart) / 0.8, 2.0)) * (1.0 - smoothstep(-0.7, 0.1, p.y));

    if (r > 0.6 && r < 1.5) {
        // Clockwise from the top.
        float f = mod(atan(p.x, -p.y), TAU) / TAU * TICKS, i = mod(floor(f + 0.5), TICKS), angle = i / TICKS * TAU - 0.5 * PI;
        float l = size(i, angle), from = BASE * R, to = (BASE + FULL * mix(l, 0.6, rest)) * R;
        float across = abs(f - floor(f + 0.5)) / TICKS * TAU * px, along_ = max(from - px, px - to);
        float wide = mod(i, 5.0) < 0.5 ? 1.2 : 0.85;
        float cover = (1.0 - smoothstep(wide - 0.5, wide + 0.5, across)) * (1.0 - smoothstep(-0.5, 0.5, along_));
        float lit = i + 0.5 < remain * TICKS ? 1.0 : 0.22;
        float light = lit * mix(0.42 + 0.58 * l, 0.8, rest);
        // Small, every other tick goes: they would touch.
        light *= 1.0 - rest * mod(i, 2.0);
        float away = length(vec2(across, max(along_, 0.0)));
        a = max(a, max(cover, 0.20 * exp(-away * 0.45) * l * (1.0 - rest)) * light);
    }
    for (int k = 0; k < 6; k++) {
        if (reach(k) < 0.01) continue;
        vec2 g = end(k), q = along(p, g) * R;
        float far = length(g) * R, from = (BASE + FULL) * R, tip = mix(from, far, reach(k));
        float on = step(from - 1.0, q.x) * (1.0 - smoothstep(tip - 1.0, tip + 1.0, q.x));
        // Ticks of light run along it.
        float run = fract(q.x / 26.0 - t * 2.6), tick = smoothstep(0.62, 0.66, run) * (1.0 - smoothstep(0.96, 1.0, run));
        float head = exp(-max(0.0, tip - q.x) / 9.0);
        a = max(a, on * (1.0 - smoothstep(0.7, 1.7, abs(q.y))) * max(0.38 + 0.62 * tick, head));
        a = max(a, on * 0.16 * exp(-abs(q.y) * 0.35));
    }
    fragColor = vec4(col, 1.0) * clamp(a, 0.0, 1.0) * qt_Opacity;
}
