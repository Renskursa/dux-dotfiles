// Petals: windows bloom open from the middle as a turning flower, and fold up again.
// open: 550 ease-out-cubic
// close: 450 linear

vec4 petals(vec3 coords_geo, vec3 size_geo, float gone) {
    vec2 uv = coords_geo.xy;
    vec2 px = (uv - 0.5) * size_geo.xy;
    float turn = atan(px.y, px.x) + gone * 2.2 + niri_random_seed * 6.2831;
    float petal = 0.68 + 0.32 * sqrt(abs(cos(turn * 3.0)));
    float full = length(size_geo.xy) * 0.5 / 0.68 + 6.0;
    float reach = full * (1.0 - gone) * petal;
    float inside = 1.0 - smoothstep(reach - 2.0, reach + 2.0, length(px));
    float rim = (1.0 - smoothstep(0.0, 46.0, reach - length(px))) * inside * smoothstep(0.0, 0.15, gone);
    vec2 at = (uv - 0.5) / (1.0 - 0.08 * gone) + 0.5;
    vec4 color = texture2D(niri_tex, (niri_geo_to_tex * vec3(at, 1.0)).st);
    color.rgb = mix(color.rgb, mix(vec3(ACCENT), vec3(1.0, 0.92, 0.95), 0.45) * color.a, rim * 0.85);
    return color * inside * (1.0 - smoothstep(0.85, 1.0, gone));
}

vec4 open_color(vec3 coords_geo, vec3 size_geo) {
    return petals(coords_geo, size_geo, 1.0 - niri_clamped_progress);
}

vec4 close_color(vec3 coords_geo, vec3 size_geo) {
    return petals(coords_geo, size_geo, niri_clamped_progress);
}
