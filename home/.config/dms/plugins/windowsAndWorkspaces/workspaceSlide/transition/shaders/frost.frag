#version 440
#extension GL_GOOGLE_include_directive : enable
#include "common.glsl"

// Ice grows along the gap, in shards that break off and melt.
void main() {
    if (away()) { fragColor = vec4(0.0); return; }
    vec2 p = place();
    float b = behind();
    // Moves along with the workspaces.
    vec2 q = vec2(p.x, gap()) * 13.0 + seed * 50.0;
    q.x += 0.35 * q.y * (hash(vec2(seed)) - 0.5);
    float reach = 0.13 + 0.17 * noise(vec2(p.x * 6.0, seed * 30.0)) + (b > 0.0 ? 0.12 : 0.0);
    reach *= grown(0.4);
    float ice = 1.0 - abs(b) / reach;
    if (ice <= 0.0) { fragColor = vec4(0.0); return; }

    vec2 cell = floor(q), at = fract(q), mine = vec2(0.0), other = vec2(0.0);
    float near = 9.0, next = 9.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        vec2 o = vec2(x, y), d = o + hash2(cell + o) - at;
        float l = abs(d.x) * 0.7 + length(d) * 0.6; // straighter than round cells
        if (l < near) { next = near; other = mine; near = l; mine = cell + o; } else if (l < next) { next = l; other = cell + o; }
    }
    float any = hash(mine + 3.0);
    float melt = pow(1.0 - open, 1.6);
    // Half of each shard's edge is its neighbour's, or the outline would be jagged where that one is gone.
    vec2 both = smoothstep(0.0, 0.12, ice - 0.75 * vec2(any, hash(other + 3.0)) - melt * 1.1);
    float stays = mix(0.5 * (both.x + both.y), both.x, smoothstep(0.0, 0.09, next - near));
    float edge = smoothstep(0.11, 0.0, next - near);
    float shine = pow(0.5 + 0.5 * sin(any * 40.0 + p.x * 5.0 + time * 7.0), 8.0);
    vec3 cold = mix(vec3(0.62, 0.80, 0.93), accent.rgb, 0.12);
    vec3 color = mix(cold * (0.8 + 0.3 * any), vec3(1.0), max(edge * 0.85, shine * 0.6));
    float cover = stays * mix(0.42 + 0.4 * smoothstep(0.35, 0.9, ice), 0.95, edge);
    draw(color, cover, vec3(0.0));
}
