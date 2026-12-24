// Dissolve: windows spread from their middle and leave the same way, with a thin edge in the accent.
// open: 260 linear
// close: 280 linear

// A window spreads from its middle and leaves the same way, along a soft uneven front with a thin edge in
// the accent colour.
float dux_hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float dux_noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(dux_hash(i), dux_hash(i + vec2(1.0, 0.0)), u.x),
               mix(dux_hash(i + vec2(0.0, 1.0)), dux_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// gone: 0 is the whole window, 1 is nothing left of it.
vec4 dux_dissolve(vec3 coords_geo, vec3 size_geo, float gone) {
    // Settles from, and leaves with, a touch of size.
    vec2 at = (coords_geo.xy - 0.5) / (1.0 - 0.03 * gone) + 0.5;
    vec4 color = texture2D(niri_tex, (niri_geo_to_tex * vec3(at, 1.0)).st);

    vec2 px = (at - 0.5) * size_geo.xy;
    vec2 p = px / 260.0 + niri_random_seed * 97.0;
    float uneven = 0.75 * dux_noise(p) + 0.25 * dux_noise(p * 2.7 + 11.0) - 0.5;
    // 1 in the middle, 0 in the corners. Follows the window's own proportions about half way.
    float round_ = length(px) / (0.5 * length(size_geo.xy));
    float shaped = length(at - 0.5) / 0.7071;
    float n = 1.0 - mix(round_, shaped, 0.5) + uneven * 0.34;

    const float soft = 0.2;
    float line = mix(-0.17 - soft, 1.17 + soft, gone);
    float shown = smoothstep(line - soft, line + soft, n);
    float edge = smoothstep(0.035, 0.0, abs(n - line)) * smoothstep(0.0, 0.2, gone) * smoothstep(1.0, 0.75, gone);
    vec4 accent = vec4(ACCENT, 1.0);
    return color * shown + accent * edge * 0.4 * (1.0 - shown) * color.a;
}

vec4 open_color(vec3 coords_geo, vec3 size_geo) {
    return dux_dissolve(coords_geo, size_geo, 1.0 - niri_clamped_progress);
}

vec4 close_color(vec3 coords_geo, vec3 size_geo) {
    return dux_dissolve(coords_geo, size_geo, niri_clamped_progress);
}
