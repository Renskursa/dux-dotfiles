#version 440
#extension GL_GOOGLE_include_directive : enable
#include "common.glsl"

// Stars draw out into lines as the ship jumps.
vec3 stars(vec2 p, float many, float depth) {
    float mid = 0.5 * size.x / size.y;
    p.x = mid + (p.x - mid) * (1.0 - 0.10 * (depth - 1.0) * sin(clamp(p.y, 0.0, 1.0) * 3.14159));
    float column = floor(p.x * many), any = hash(vec2(column, seed * 83.0 + many));
    float tall = 1.3, long_ = clamp(abs(speed) * 0.055 * depth, 0.004, 0.55);
    float y = along(depth) / tall + any * 7.0;
    float at = (fract(y) - 0.5) * tall, on = step(0.7, hash(vec2(column, floor(y) + 3.0)));
    // The bright end goes first
    float tail = at * -way;
    float line = smoothstep(-long_, long_, -tail) * smoothstep(long_, long_ * 0.94, abs(at));
    float thin = smoothstep(0.5, 0.12, abs(fract(p.x * many) - 0.5) * (1.4 + any));
    vec3 color = mix(accent.rgb, vec3(0.86, 0.93, 1.0), 0.3 + 0.7 * hash(vec2(column, 5.0)));
    return color * line * thin * on;
}

void main() {
    if (away()) { fragColor = vec4(0.0); return; }
    vec2 p = place();
    float b = behind(), go = smoothstep(0.15, 2.0, abs(speed));
    float here = open * mix(0.25, 1.0, go) * smoothstep(1.15, 0.2, abs(b) / grown(0.15));
    vec3 light = (stars(p, 210.0, 1.1) * 0.7 + stars(p, 120.0, 1.9) + stars(p, 60.0, 3.1)) * here * 0.75;
    // What the jump goes through: a bright line, bent by its own light
    float x = p.x / (size.x / size.y) * 2.0 - 1.0;
    float bent = b + 0.05 * x * x * go;
    float glow = exp(-abs(bent) * 26.0) * 0.5 + exp(-abs(bent) * 170.0);
    light += mix(accent.rgb, vec3(0.9, 0.96, 1.0), 0.45) * glow * (1.0 - 0.75 * x * x) * open;
    draw(vec3(0.02, 0.03, 0.07), 0.34 * go * here * exp(-b * b * 7.0), light);
}
