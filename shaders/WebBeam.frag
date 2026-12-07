#version 440
// A web search's beam, and the answer's (AnswerBeam.qml): a hair of light in its glow, with packets running along it (out while it asks, back with the
// results). x: along the beam, y: across it.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float reach;     // how much of it is drawn, 0 to 1
    float back;      // 1: coming back
    float len;       // px
    float thick;     // the item's height, px
    float k;
    float gap;       // between two packets
    float tail;      // how much of it has left the orb's end, 0 to 1
    vec4 color;
    vec4 ink;
};

void main() {
    float x = qt_TexCoord0.x;
    float px = x * len;
    float y = (qt_TexCoord0.y - 0.5) * thick / k;
    float tip = reach * len;
    float on = 1.0 - smoothstep(tip - 1.0, tip + 1.0, px);
    // The packets: a sharp head and a long tail.
    float phase = fract(px / (gap * k) - time * 1.5);
    float packet = pow(phase, 7.0) * smoothstep(1.0, 0.96, phase) * (1.0 - back);
    float head = exp(-max(0.0, tip - px) / (16.0 * k)) * (back > 0.5 ? 1.0 : 1.0 - smoothstep(0.85, 1.0, reach));
    float power = 0.30 + packet + head * 1.2;
    float hair = exp(-y * y * 2.6) * min(1.0, power + 0.15);
    float glow = exp(-abs(y) * 0.55) * 0.30 * power;
    float root = smoothstep(0.0, 5.0 * k, px - tail * len);
    float edge = 1.0 - smoothstep(0.75, 1.0, abs(qt_TexCoord0.y * 2.0 - 1.0));
    float a = clamp(hair + glow, 0.0, 1.0) * on * root * edge * qt_Opacity;
    fragColor = vec4(mix(color.rgb, ink.rgb, clamp(packet + head, 0.0, 1.0) * hair) * a, a);
}
