// Rise: windows come up a little while they fade in, and sink again.
// open: 220 ease-out-cubic
// close: 180 linear

// here: 1 is the whole window, 0 is nothing of it. ACCENT is the theme's colour, for example vec4(ACCENT, 1.0).
vec4 rise(vec3 coords_geo, vec3 size_geo, float here) {
    vec2 at = coords_geo.xy - vec2(0.0, (1.0 - here) * 40.0 / size_geo.y);
    return texture2D(niri_tex, (niri_geo_to_tex * vec3(at, 1.0)).st) * here;
}
vec4 open_color(vec3 coords_geo, vec3 size_geo) {
    return rise(coords_geo, size_geo, niri_clamped_progress);
}
vec4 close_color(vec3 coords_geo, vec3 size_geo) {
    return rise(coords_geo, size_geo, 1.0 - niri_clamped_progress);
}
