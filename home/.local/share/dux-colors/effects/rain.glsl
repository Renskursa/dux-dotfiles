// Rain: windows pour down into place and run off again in streaks.
// open: 450 linear
// close: 550 linear

float rain_hash(float n) {
    return fract(sin(n * 91.3458) * 47453.5453);
}

// way: 1 runs off downwards, -1 comes down from above.
vec4 rain(vec3 coords_geo, vec3 size_geo, float gone, float way) {
    vec2 uv = coords_geo.xy;
    float column = floor(uv.x * size_geo.x / 12.0);
    float late = rain_hash(column + niri_random_seed * 100.0);
    float fallen = clamp(gone * 1.7 - late * 0.7, 0.0, 1.0);
    vec2 at = vec2(uv.x, uv.y - way * fallen * fallen * 0.9);
    vec4 color = vec4(0.0);
    for (int i = 0; i < 6; i++) {
        float tail = float(i) / 5.0 * fallen * 0.18;
        color += texture2D(niri_tex, (niri_geo_to_tex * vec3(at.x, at.y - way * tail, 1.0)).st) / 6.0;
    }
    float drop = (1.0 - smoothstep(0.0, 0.08, abs(fract(uv.y * 2.0 - way * gone * 2.0 + late) - 0.5)))
        * fallen * step(0.55, rain_hash(column * 3.1));
    color.rgb += mix(vec3(ACCENT), vec3(1.0), 0.4) * drop * color.a * 0.7;
    return color * (1.0 - smoothstep(0.55, 1.0, fallen));
}

vec4 open_color(vec3 coords_geo, vec3 size_geo) {
    return rain(coords_geo, size_geo, 1.0 - niri_clamped_progress, -1.0);
}

vec4 close_color(vec3 coords_geo, vec3 size_geo) {
    return rain(coords_geo, size_geo, niri_clamped_progress, 1.0);
}
