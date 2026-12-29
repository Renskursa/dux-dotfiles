#version 440
#extension GL_GOOGLE_include_directive : enable
#include "common.glsl"

// Drawn over the gap between two workspaces while they pass. What there is to use is in common.glsl, in the folder of the plugin "Windows and
// workspaces". After a change: dux-theme --build NAME, and to see it: dms ipc call transition play
void main() {
    if (away()) { fragColor = vec4(0.0); return; }
    float folds = 0.75 + 0.25 * sin(place().x * 40.0 + 3.0 * noise(vec2(place().x * 4.0, time)));
    float cover = smoothstep(0.24, 0.0, abs(gap()) / grown(0.3));
    draw(accent.rgb * folds, cover * begun(), vec3(0.0));
}
