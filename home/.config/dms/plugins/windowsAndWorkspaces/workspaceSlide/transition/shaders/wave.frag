#version 440
#extension GL_GOOGLE_include_directive : enable
#include "common.glsl"

// The Great Wave: its crest goes first with claws of foam, and the water runs off behind it.
void main() {
    if (away()) { fragColor = vec4(0.0); return; }
    vec2 p = place();
    float b = behind();
    if (b < -0.2 || b > 0.5) { fragColor = vec4(0.0); return; }
    float here = begun(), high_ = grown(0.1), x = p.x + seed * 9.0;
    // Steep on one side, as a wave that is about to break
    float swell = x * 1.7 - time * 0.5, lean = swell + 0.55 * sin(swell * 2.0);
    float crest = b + (0.055 * sin(lean * 2.0) + 0.018 * sin(x * 9.0 + time * 2.0)) * high_;
    // Foam: round blobs, big at the crest
    vec2 q = vec2(x + crest * 0.5, crest) * 17.0;
    q.y -= time * 1.5;
    vec2 cell = floor(q), at = fract(q);
    float blob = 9.0;
    for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
        vec2 o = vec2(i, j);
        blob = min(blob, length(o + 0.2 + 0.6 * hash2(cell + o) - at));
    }
    float claws = 0.016 + 0.03 * noise(vec2(x * 15.0, seed * 5.0));
    claws *= high_;
    float foam = smoothstep(0.024, 0.0, abs(crest - 0.022 * high_) - claws + blob * 0.07 - 0.022 * high_);
    foam = max(foam, smoothstep(0.36, 0.26, blob + max(0.0, -crest) * 3.4 / high_) * step(crest, 0.03));        // spray in front
    foam = max(foam, smoothstep(0.33, 0.25, blob + crest * 1.7 / high_) * step(0.0, crest));                     // flecks behind
    float drain = high_ * (0.17 + 0.13 * noise(vec2(x * 7.0, seed * 21.0)) + 0.09 * noise(vec2(x * 23.0, 4.0)));
    float water = smoothstep(-0.002, 0.004, crest) * smoothstep(drain, drain - 0.03, crest);
    // Bands of blue that follow the swell
    float band = sin(crest * 95.0 + 3.0 * sin(x * 4.0) + lean);
    vec3 deep = mix(vec3(0.07, 0.17, 0.36), accent.rgb, 0.05), pale = mix(vec3(0.50, 0.69, 0.78), accent.rgb, 0.05);
    vec3 color = mix(deep, pale, smoothstep(-0.15, 0.25, band) * 0.75);
    // Drawn with a line of ink around the foam, as in the print
    color = mix(color, deep * 0.8, smoothstep(0.02, 0.3, foam));
    color = mix(color, vec3(0.97, 0.95, 0.89), smoothstep(0.45, 0.8, foam));
    draw(color, max(water * 0.92, smoothstep(0.02, 0.3, foam)) * here, vec3(0.0));
}
