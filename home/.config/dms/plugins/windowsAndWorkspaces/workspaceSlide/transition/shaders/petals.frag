#version 440
#extension GL_GOOGLE_include_directive : enable
#include "common.glsl"

// A gust takes petals along with the workspaces.
vec4 petals(vec2 p, float scale, float depth) {
    p.y += along(depth);
    p.x -= time * (0.10 + 0.22 * depth);
    p.y += 0.03 * sin(p.x * 5.0 + time * 3.0 + depth * 9.0) - time * 0.09;
    vec2 cell = floor(p * scale), any = hash2(cell + seed * 63.0 + depth * 11.0);
    if (any.x < 0.38) return vec4(0.0);
    vec2 q = (fract(p * scale) - 0.36 - 0.28 * any) / 0.30;
    float turn = any.y * 6.28 + time * (2.0 + 3.0 * any.x) * (any.y > 0.5 ? 1.0 : -1.0);
    q = mat2(cos(turn), -sin(turn), sin(turn), cos(turn)) * q;
    float tumble = cos(time * (3.0 + 3.0 * any.y) + any.x * 20.0);
    q.x /= 0.3 + 0.7 * abs(tumble);
    // Pointed at the stem, with a notch at the other end
    float half_ = 0.52 * sqrt(clamp((q.y + 1.0) * 0.5, 0.0, 1.0)) * sqrt(clamp(1.0 - q.y, 0.0, 1.0)) * 1.1;
    float soft = 0.06 + 0.05 * abs(depth - 1.0);
    float shape = smoothstep(0.0, soft * 1.6, half_ - abs(q.x)) * smoothstep(0.0, soft * 2.0, 0.93 - q.y - 0.3 * max(0.0, 0.3 - abs(q.x)));
    vec3 color = mix(mix(accent.rgb, vec3(1.0, 0.72, 0.74), 0.5), vec3(1.0, 0.93, 0.92), smoothstep(-0.9, 0.5, q.y));
    color = mix(color, accent.rgb, 0.45 * smoothstep(0.07, 0.0, abs(q.x)) * smoothstep(0.6, -0.8, q.y));
    color *= 0.92 + 0.08 * tumble;
    return vec4(color, 1.0) * shape;
}

void main() {
    if (away()) { fragColor = vec4(0.0); return; }
    vec2 p = place();
    float b = behind();
    float where = smoothstep(-0.45, -0.08, b / grown(0.2)) * smoothstep(0.95, 0.2, b / grown(0.2)) * smoothstep(0.0, 0.8, open - 0.2 * noise(vec2(p.x, b) * 5.0));
    if (where <= 0.0) { fragColor = vec4(0.0); return; }
    p.y = 0.0;
    vec4 far = petals(p + 0.7, 9.0, 0.75), mid = petals(p, 6.3, 1.0), near = petals(p + 2.3, 4.1, 1.3);
    vec4 all = far * 0.85;
    all = mid + all * (1.0 - mid.a);
    all = near + all * (1.0 - near.a);
    // A breath of light on the gap itself
    vec3 light = mix(accent.rgb, vec3(1.0), 0.6) * 0.22 * exp(-b * b * 90.0) * open * (1.0 - all.a);
    fragColor = (all * where + vec4(light, 0.0)) * qt_Opacity * strength;
}
