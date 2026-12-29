#version 440
#extension GL_GOOGLE_include_directive : enable
#include "common.glsl"

// A soft edge of light in the accent, that comes apart into specks.
void main() {
    if (away()) { fragColor = vec4(0.0); return; }
    vec2 p = place();
    float b = behind(), here = open;
    float line = exp(-abs(b) * 120.0) + 0.38 * exp(-abs(b) * 17.0);
    vec2 q = vec2(p.x, gap()) * 105.0, cell = floor(q);
    float any = hash(cell + seed * 33.0), dot_ = smoothstep(0.42, 0.2, length(fract(q) - 0.5));
    float specks = step(0.35 + 0.65 * any, exp(-max(b, -b * 2.5) * 9.0 / grown(0.2))) * dot_ * hash(cell + 9.0);
    vec3 light = accent.rgb * line + mix(accent.rgb, vec3(1.0), 0.35) * specks * 0.8;
    draw(accent.rgb, 0.12 * exp(-abs(b) * 17.0) * here, light * here);
}
