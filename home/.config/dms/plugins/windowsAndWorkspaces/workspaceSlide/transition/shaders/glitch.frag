#version 440
#extension GL_GOOGLE_include_directive : enable
#include "common.glsl"

// Bands of the picture slip and lose their colours.
void main() {
    if (away()) { fragColor = vec4(0.0); return; }
    vec2 p = place();
    float d = gap(), tick = floor(time * 26.0) + seed * 90.0, here = begun();
    float row = floor(d * 46.0), wide = floor(row / (1.0 + floor(3.0 * hash(vec2(floor(row / 4.0), tick)))));
    float any = hash(vec2(wide, tick)), near = exp(-abs(d) * 7.0 / grown(0.15)) * open;
    float from = hash(vec2(wide, tick + 5.0)) * size.x / size.y, long_ = 0.08 + 0.75 * any * any;
    float on = step(1.0 - 0.8 * near, hash(vec2(wide + 31.0, tick)));
    float slip = 0.012 + 0.02 * any, x = p.x - from;
    vec3 parts = vec3(step(0.0, x) * step(x, long_), step(0.0, x - slip) * step(x - slip, long_), step(0.0, x - 2.0 * slip) * step(x - 2.0 * slip, long_)) * on;
    float all = min(parts.r, min(parts.g, parts.b)), some = max(parts.r, max(parts.g, parts.b));
    vec3 fringe = vec3(1.0, 0.1, 0.35) * parts.r * (1.0 - parts.b) + vec3(0.05, 0.9, 1.0) * parts.b * (1.0 - parts.r);
    vec3 body = any > 0.62 ? accent.rgb : mix(vec3(0.04, 0.05, 0.08), accent.rgb, 0.12);
    body *= 0.86 + 0.14 * step(0.5, fract((gap() * size.y) / 4.0));
    draw(mix(fringe, body, all), some * mix(0.75, 0.88, all) * here, accent.rgb * 0.5 * exp(-abs(d) * 90.0) * open);
}
