#version 440
#extension GL_GOOGLE_include_directive : enable
#include "common.glsl"

// A sheet of water pours down over the gap and splashes on it.
float streaks(vec2 p, float wide, float fast, float tall) {
    float column = floor(p.x * wide), any = hash(vec2(column, seed * 77.0 + wide));
    float y = p.y * tall - time * fast * (0.8 + 0.5 * any) + any * 19.0;
    float drop = fract(y), on = step(0.55, hash(vec2(column, floor(y) + wide)));
    float thin = 1.0 - abs(fract(p.x * wide) - 0.5) * 2.0;
    return on * smoothstep(0.25, 0.97, drop) * smoothstep(1.0, 0.985, drop) * smoothstep(0.2, 0.9, thin);
}

void main() {
    if (away()) { fragColor = vec4(0.0); return; }
    vec2 p = place();
    float d = gap(), b = behind(), here = open, high_ = grown(0.2);
    p.y = along(1.0);
    p.x += p.y * 0.05;
    float near = exp(-b * b * 9.0 / (high_ * high_));
    float fall = streaks(p, 150.0, 7.0, 1.6) * 0.8 + streaks(p + 5.3, 85.0, 5.5, 1.1);
    vec3 neon = mix(accent.rgb, vec3(0.75, 0.88, 1.0), 0.35 + 0.65 * hash(vec2(floor(p.x * 6.0), seed)));
    vec3 light = neon * fall * near * here * 0.75;

    // The sheet, thickest just above the gap's lower edge
    float ripple = fbm(vec2(p.x * 26.0, d * 5.0 - time * 5.0));
    float lip = d - 0.035 - 0.014 * noise(vec2(p.x * 12.0, time * 6.0));
    float sheet = smoothstep(-0.2 * high_, -0.01 * high_, lip) * smoothstep(0.012, 0.0, lip);
    float cover = sheet * (0.25 + 0.6 * ripple) * here;
    vec3 color = mix(accent.rgb * 0.45, vec3(0.8, 0.91, 1.0), smoothstep(0.35, 0.8, ripple));
    light += vec3(0.85, 0.95, 1.0) * smoothstep(0.007, 0.0, abs(lip)) * here * (0.15 + 0.85 * smoothstep(0.35, 0.7, noise(vec2(p.x * 9.0 - time * 3.0, time * 4.0))));

    // Drops that jump up from it
    float column = floor(p.x * 34.0), any = hash(vec2(column, floor(time * 7.0 + hash(vec2(column)) * 5.0)));
    float t = fract(time * 7.0 + hash(vec2(column)) * 5.0);
    vec2 jump = vec2((fract(p.x * 34.0) - 0.5 - (any - 0.5) * 0.5 * t) / 34.0, lip + (0.02 + 0.09 * any) * high_ * 4.0 * t * (1.0 - t));
    light += vec3(0.85, 0.95, 1.0) * smoothstep(0.0042, 0.0018, length(jump)) * here;
    draw(color, cover, light);
}
