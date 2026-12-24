// Burn: windows burn in from their edges and burn away, with embers in the accent.
// open: 600 linear
// close: 900 linear
// Adapted from https://github.com/Xansidev/nirimation, MIT, see LICENSE.MIT.

float burn_hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float burn_noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(burn_hash(i), burn_hash(i + vec2(1.0, 0.0)), f.x),
               mix(burn_hash(i + vec2(0.0, 1.0)), burn_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How late the fire gets to a spot: from 0 at the edges to 0.8 at most.
float burn_at(vec2 uv) {
    return min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)) + burn_noise(uv * 8.0 + niri_random_seed * 100.0) * 0.3;
}

// heat: 0 where the ember meets the darker side, 1 where it is brightest.
vec4 burn_ember(vec4 color, float heat) {
    vec3 ember = mix(vec3(ACCENT), vec3(1.0, 0.95, 0.7), 0.6 * heat);
    return vec4(mix(ember * color.a, color.rgb, 0.3), color.a);
}

vec4 open_color(vec3 coords_geo, vec3 size_geo) {
    vec2 uv = coords_geo.xy;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec4(0.0);
    vec4 color = texture2D(niri_tex, (niri_geo_to_tex * vec3(uv, 1.0)).st);
    float line = burn_at(uv), front = niri_clamped_progress * 0.9;
    if (line < front - 0.08) return color;
    if (line < front) return burn_ember(color, (line - front + 0.08) / 0.08);
    return vec4(0.0);
}

vec4 close_color(vec3 coords_geo, vec3 size_geo) {
    vec2 uv = coords_geo.xy;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec4(0.0);
    vec4 color = texture2D(niri_tex, (niri_geo_to_tex * vec3(uv, 1.0)).st);
    float line = burn_at(uv), front = niri_clamped_progress * 0.8;
    if (line > front + 0.08) return color;
    if (line > front) return burn_ember(color, 1.0 - (line - front) / 0.08);
    return vec4(0.0);
}
