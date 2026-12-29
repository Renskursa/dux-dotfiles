#version 440
#extension GL_GOOGLE_include_directive : enable
#include "common.glsl"

// The picture rolls, as on an old television that lost its hold.
void main() {
    if (away()) { fragColor = vec4(0.0); return; }
    vec2 p = place();
    float d = gap(), a = abs(d), here = begun(), high_ = grown(0.0);
    float row = floor((gap() * size.y) / 3.0), tick = floor(time * 60.0);
    float bar = smoothstep(0.062 * high_, 0.05 * high_, a);
    float fuzz = hash(vec2(floor(p.x * 260.0), row) + tick * 1.7), dash = step(0.8, noise(vec2(p.x * 7.0 + tick * 5.0, row * 0.6)));
    vec3 color = vec3(0.03) + vec3(0.45) * fuzz * fuzz + vec3(0.85) * dash * step(a, 0.034 * high_);
    // The colours come apart at its edges
    vec3 light = vec3(0.95, 0.12, 0.2) * exp(-abs(d + 0.066 * high_) * 130.0) + vec3(0.1, 0.8, 0.95) * exp(-abs(d - 0.066 * high_) * 130.0);
    light += accent.rgb * 0.16 * open * exp(-a * 7.0);
    float lines = step(0.5, fract((gap() * size.y) / 3.0)) * 0.24 * open * exp(-a * 2.6 / grown(0.2));
    float snow = 0.10 * step(0.93, fuzz) * open * exp(-a * 3.0 / grown(0.2));
    draw(color * bar / max(bar + lines, 0.001), (bar * 0.96 + lines * (1.0 - bar)) * here, (light + snow) * here);
}
