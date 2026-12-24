// Warp: windows spiral in from a point among the stars, and are drawn back into it.
// open: 500 ease-out-cubic
// close: 550 linear

float warp_hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec4 warp(vec3 coords_geo, vec3 size_geo, float gone) {
    vec2 px = (coords_geo.xy - 0.5) * size_geo.xy;
    float half_ = 0.5 * length(size_geo.xy);
    float r = length(px) / half_;
    float twist = gone * gone * 6.0 * (1.0 - clamp(r, 0.0, 1.0));
    float c = cos(twist), s = sin(twist);
    vec2 at = mat2(c, s, -s, c) * px / max(1.0 - gone * gone, 0.001) / size_geo.xy + 0.5;
    vec4 color = texture2D(niri_tex, (niri_geo_to_tex * vec3(at, 1.0)).st);
    color *= 1.0 - smoothstep(0.75, 1.0, gone);
    vec2 ray = vec2(floor((atan(px.y, px.x) + twist) * 22.0), floor(r * 9.0 + gone * 9.0));
    float star = step(0.93, warp_hash(ray + niri_random_seed * 50.0)) * sin(3.14159265 * gone)
        * (1.0 - smoothstep(0.2, 1.0, r));
    return color + vec4(mix(vec3(ACCENT), vec3(1.0), 0.5), 1.0) * star * 0.8 * (1.0 - color.a * 0.5);
}

vec4 open_color(vec3 coords_geo, vec3 size_geo) {
    return warp(coords_geo, size_geo, 1.0 - niri_clamped_progress);
}

vec4 close_color(vec3 coords_geo, vec3 size_geo) {
    return warp(coords_geo, size_geo, niri_clamped_progress);
}
