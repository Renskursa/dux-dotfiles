#version 440
#extension GL_GOOGLE_include_directive : enable
#include "common.glsl"

// A flurry blows through, over a drift of powder on the gap.
float flakes(vec2 p, float scale, float depth, float soft) {
    p.y += along(depth) - time * 0.22 * depth;
    p.x += time * 0.3 * depth + 0.025 * sin(p.y * 8.0 + time * 2.0 + depth * 5.0);
    vec2 cell = floor(p * scale), any = hash2(cell + seed * 47.0 + depth * 13.0);
    float r = 0.07 + 0.13 * any.x * any.x;
    return step(0.3, any.y) * smoothstep(r, r * soft, length(fract(p * scale) - 0.25 - 0.5 * any)) * (0.6 + 0.4 * any.x);
}

void main() {
    if (away()) { fragColor = vec4(0.0); return; }
    vec2 p = place();
    float b = behind(), d = gap();
    float where = smoothstep(-0.5, -0.05, b / grown(0.2)) * smoothstep(1.0, 0.15, b / grown(0.2)) * open;
    float all = 0.0, drift = 0.0;
    p.y = 0.0;
    if (where > 0.0)
        all = (0.55 * flakes(p + 1.3, 30.0, 0.7, 0.2) + 0.8 * flakes(p, 19.0, 0.95, 0.35) + flakes(p + 4.1, 11.0, 1.25, 0.3) + 0.55 * flakes(p + 7.7, 5.0, 1.7, 0.0)) * where;
    if (abs(b) < 0.3) {
        // Heaped on what is below, blown off above
        float heap = 0.035 * fbm(vec2(p.x * 3.0 + seed * 20.0, 1.0)) + 0.02;
        heap *= grown(0.0);
        float blown = fbm(vec2(p.x * 4.0 + time * 1.6, d * 9.0 + seed * 9.0));
        float up = 0.05 - d;
        drift = smoothstep(-0.014, 0.01, up) * (smoothstep(heap + 0.012, heap - 0.012, up) + 0.9 * smoothstep(0.3, 0.75, blown) * smoothstep(0.24, 0.03, up / grown(0.2)));
        drift = clamp(drift, 0.0, 1.0) * begun();
    }
    vec3 white = mix(vec3(0.97, 0.985, 1.0), accent.rgb, 0.06);
    float shade = 0.9 + 0.1 * noise(vec2(p.x, d) * 20.0);
    draw(white * shade, 1.0 - (1.0 - clamp(all, 0.0, 1.0)) * (1.0 - 0.93 * drift), vec3(0.0));
}
