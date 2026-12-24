#version 440
#extension GL_GOOGLE_include_directive : enable
#include "common.glsl"

// A bank of fog rolls over and thins out.
void main() {
    if (away()) { fragColor = vec4(0.0); return; }
    vec2 p = place();
    float b = behind();
    float thin = 1.32 * pow(1.0 - open, 1.6);
    float reach = (b > 0.0 ? 0.55 : 0.34) * grown(0.25);
    float bank = 1.0 - smoothstep(0.0, reach, abs(b));
    if (bank <= 0.0) { fragColor = vec4(0.0); return; }
    vec2 q = vec2(p.x * 1.5 + time * 0.16 + seed * 30.0, along(0.8) * 2.7);
    float bend = noise(q * 1.3 + time * 0.3);
    float mist = fbm(q + vec2(bend * 1.1, bend * 0.6 - time * 0.12));
    float cover = smoothstep(0.0, 0.62, bank * 1.25 - 0.62 * (1.0 - mist) - thin * 0.95);
    vec3 color = mix(accent.rgb, vec3(0.93, 0.95, 0.97), 0.78) * (0.8 + 0.32 * mist);
    draw(color, 0.94 * cover, vec3(0.0));
}
