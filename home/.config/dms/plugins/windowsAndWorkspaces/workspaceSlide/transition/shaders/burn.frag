#version 440
#extension GL_GOOGLE_include_directive : enable
#include "common.glsl"

// A line of fire, with embers that rise from where it has been.
float embers(vec2 p, float scale, float rise) {
    p.y += time * rise;
    p.x += 0.02 * sin(p.y * 9.0 + time * 3.0);
    vec2 cell = floor(p * scale), any = hash2(cell + seed * 91.0);
    float d = length(fract(p * scale) - 0.25 - 0.5 * any);
    float glow = step(0.72, hash(cell + 7.0)) * (0.6 + 0.4 * sin(time * 20.0 + any.x * 30.0));
    return glow * (smoothstep(0.09, 0.0, d) + 0.35 * smoothstep(0.24, 0.0, d));
}

void main() {
    if (away()) { fragColor = vec4(0.0); return; }
    vec2 p = place();
    float b = behind(), here = begun(), high_ = grown(0.08);
    vec3 light = vec3(0.0), color = vec3(0.0);
    float cover = 0.0;
    if (abs(b) < 0.4) {
        float up = -gap() + (0.03 + 0.07 *  (noise(vec2(p.x * 5.0, time * 2.0) + seed * 40.0) - 0.5)) * high_;
        float tall = high_ * (0.05 + 0.2 * pow(noise(vec2(p.x * 6.0 + seed * 60.0, time * 3.5)), 1.5) + 0.12 * noise(vec2(p.x * 21.0, time * 6.0 + 9.0)));
        float lick = fbm(vec2(p.x * 17.0 + 1.5 * noise(vec2(p.x, gap()) * 9.0), (gap() + time * 1.5) * 8.0));
        float heat = up > 0.0 ? 1.0 - up / tall : 1.0 + up * 22.0;
        heat = clamp(heat, 0.0, 1.0) * (0.2 + 1.35 * lick);
        cover = smoothstep(0.16, 0.42, heat) * here;
        color = mix(accent.rgb * vec3(0.85, 0.42, 0.3), mix(accent.rgb, vec3(1.0, 0.55, 0.15), 0.5), smoothstep(0.15, 0.5, heat));
        color = mix(color, vec3(1.0, 0.93, 0.68), smoothstep(0.5, 0.95, heat));
        light = accent.rgb * vec3(1.0, 0.7, 0.5) * 0.32 * exp(-abs(b) * 11.0) * open * (1.0 - cover);
    }
    float where = smoothstep(-0.06, 0.12, b) * smoothstep(0.95 * open, 0.15 * open, b) * open;
    p.y = along(1.0);
    float dust = where > 0.0 ? embers(p, 11.0, 0.35) + embers(p + 3.7, 19.0, 0.22) : 0.0;
    light += mix(accent.rgb, vec3(1.0, 0.8, 0.45), 0.5) * dust * where * 1.4;
    draw(color, cover, light);
}
