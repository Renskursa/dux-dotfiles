// CRT: windows switch on and off like an old television.
// open: 350 ease-out-cubic
// close: 400 linear

vec4 crt(vec3 coords_geo, vec3 size_geo, float gone) {
    vec2 uv = coords_geo.xy;
    // First the picture closes to a line, then the line to a dot.
    float tall = max(1.0 - smoothstep(0.0, 0.6, gone), 2.5 / size_geo.y);
    float wide = max(1.0 - smoothstep(0.55, 0.95, gone), 0.001);
    vec2 at = (uv - 0.5) / vec2(wide, tall) + 0.5;
    if (at.x < 0.0 || at.x > 1.0 || at.y < 0.0 || at.y > 1.0) return vec4(0.0);
    vec4 color = texture2D(niri_tex, (niri_geo_to_tex * vec3(at, 1.0)).st);
    float glow = smoothstep(0.15, 0.6, gone);
    color.rgb = mix(color.rgb, mix(vec3(ACCENT), vec3(1.0), 0.75) * color.a, glow);
    float lines = 1.0 - 0.18 * step(0.5, fract(uv.y * size_geo.y / 4.0)) * sin(3.14159265 * gone);
    color.rgb *= lines;
    return color * (1.0 - smoothstep(0.88, 1.0, gone));
}

vec4 open_color(vec3 coords_geo, vec3 size_geo) {
    return crt(coords_geo, size_geo, 1.0 - niri_clamped_progress);
}

vec4 close_color(vec3 coords_geo, vec3 size_geo) {
    return crt(coords_geo, size_geo, niri_clamped_progress);
}
