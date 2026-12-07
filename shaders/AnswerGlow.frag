#version 440
// The light the answer's beam pours into its frame: a pool under the edge, and a wave opening from where it strikes.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 box;
    float at;        // the strike, px from the left
    float land;
    float flash;
    float time;
    vec4 color;
};

void main() {
    vec2 p = qt_TexCoord0 * box - vec2(at, 0.0);
    float wide = max(at, box.x - at);
    vec2 q = vec2(p.x / wide, p.y / box.y);
    float pool = exp(-q.x * q.x * 7.0) * exp(-q.y * 4.2) * land * (0.36 + 0.06 * sin(time * 7.0));
    float d = length(vec2(q.x, q.y * 0.55)) - (1.0 - flash) * 0.9;
    float wave = exp(-d * d * 160.0) * flash * 0.55;
    // Nothing reaches the sides or the bottom.
    float edge = (1.0 - smoothstep(0.75, 1.0, q.y)) * (1.0 - smoothstep(0.8, 1.0, abs(q.x)));
    float a = clamp((pool + wave) * edge, 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(color.rgb * a, a);
}
