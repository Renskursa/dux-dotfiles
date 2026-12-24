#version 440
#extension GL_GOOGLE_include_directive : enable
#include "common.glsl"

// The light of a lighthouse sweeps by, on the gap.
void main() {
    if (away()) { fragColor = vec4(0.0); return; }
    vec2 p = place();
    float d = gap(), here = open, wide = size.x / size.y;
    vec2 lamp = vec2(-0.12, 0.5);
    float to = p.y - d;                               // where the gap is
    vec2 way_ = normalize(vec2(wide * 0.62, to - lamp.y)), q = p - lamp;
    float along = dot(q, way_), off = abs(q.y * way_.x - q.x * way_.y);
    float spread = (0.012 + along * 0.115) * grown(0.15);
    float body = exp(-pow(off / spread, 2.0)), core = exp(-pow(off / (spread * 0.32), 2.0));
    float dust = 0.72 + 0.5 * fbm(vec2(along * 3.0 - time * 0.6, off * 9.0 + p.y * 3.0));
    float far = 1.0 / (1.0 + along * 0.45);
    vec3 warm = mix(vec3(1.0, 0.94, 0.78), accent.rgb, 0.28);
    vec3 light = warm * (body * 0.5 * dust + core * 0.5) * far;
    light += warm * 0.2 * exp(-abs(d) * 40.0);
    light += vec3(1.0, 0.97, 0.88) * 0.9 * exp(-length(q) * 5.0);
    float cover = 0.18 * body * far;
    draw(warm, cover * here, light * here);
}
