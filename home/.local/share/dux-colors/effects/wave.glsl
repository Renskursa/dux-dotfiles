// Wave: a wave rolls across, leaving the window behind it or washing it away.
// open: 550 ease-out-quad
// close: 600 linear

float wave_hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec4 wave(vec3 coords_geo, vec3 size_geo, float rolled, bool washing) {
    vec2 uv = coords_geo.xy;
    float y = uv.y * size_geo.y;
    float swell = sin(y / 55.0 + rolled * 9.0 + niri_random_seed * 6.28) * 22.0 + sin(y / 19.0 - rolled * 14.0) * 7.0;
    // How far behind the crest a spot is, in pixels.
    float behind = mix(-120.0, size_geo.x + 120.0, rolled) + swell - uv.x * size_geo.x;
    float near = exp(-abs(behind) / 70.0) * smoothstep(0.0, 0.08, rolled) * (1.0 - smoothstep(0.92, 1.0, rolled));
    vec2 bend = vec2(sin(behind / 14.0), cos(y / 23.0)) * near * 12.0 / size_geo.xy;
    vec4 color = texture2D(niri_tex, (niri_geo_to_tex * vec3(uv + bend, 1.0)).st);
    float passed = smoothstep(-1.5, 1.5, behind);
    float shown = washing ? 1.0 - passed : passed;
    vec3 water = mix(vec3(ACCENT), vec3(0.07, 0.24, 0.5), 0.85);
    vec2 bubble = floor(vec2(behind + rolled * 90.0, y) / 7.0);
    float foam = max(exp(-abs(behind) / 6.0), step(0.78, wave_hash(bubble)) * near);
    vec3 surf = mix(water, vec3(0.97, 0.98, 1.0), foam);
    float body = clamp(near * 0.9 + foam, 0.0, 1.0) * color.a;
    return color * shown * (1.0 - body) + vec4(surf, 1.0) * body;
}

vec4 open_color(vec3 coords_geo, vec3 size_geo) {
    return wave(coords_geo, size_geo, niri_clamped_progress, false);
}

vec4 close_color(vec3 coords_geo, vec3 size_geo) {
    return wave(coords_geo, size_geo, niri_clamped_progress, true);
}
