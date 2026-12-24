#version 440
#extension GL_GOOGLE_include_directive : enable
#include "common.glsl"

// Blocks of stone pile up on the gap and crumble away.
void main() {
    if (away()) { fragColor = vec4(0.0); return; }
    float many = 30.0;                                // blocks in the height of the screen
    vec2 p = vec2(place().x, gap()) * many, block = floor(p), in_ = fract(p);
    float b = abs((block.y + 0.5) / many), tick = floor(time * 16.0);
    if (b > 0.3) { fragColor = vec4(0.0); return; }
    float any = hash(block + seed * 71.0), flick = hash(block + tick * 3.1);
    float gone = pow(1.0 - open, 1.6) * 1.02;
    float on = step(0.72 * any + 0.18 * flick + gone, 1.0 - b / 0.27);
    float pixel = 1.0 / 6.0;                          // each block is six pixels wide
    vec2 small = floor(in_ / pixel);
    float light = small.x < 1.0 || small.y < 1.0 ? 1.0 : 0.0, dark = small.x > 4.0 || small.y > 4.0 ? 1.0 : 0.0;
    float grain = hash(small + block * 7.0);
    vec3 stone = vec3(0.29, 0.255, 0.205) * (0.82 + 0.3 * any + 0.16 * grain);
    vec3 color = mix(stone, accent.rgb, step(0.86, hash(block + 11.0)) * 0.75);
    color = color * (1.0 - 0.42 * dark) + 0.16 * light * (1.0 - dark);
    draw(color, on, vec3(0.0));
}
