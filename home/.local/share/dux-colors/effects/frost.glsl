// Frost: windows glaze over into ice and break off, the edges first.
// open: 500 linear
// close: 600 linear

vec2 frost_hash(vec2 p) {
    p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
    return fract(sin(p) * 43758.5453);
}

vec4 frost(vec3 coords_geo, vec3 size_geo, float gone) {
    vec2 uv = coords_geo.xy;
    vec2 p = uv * size_geo.xy / 34.0 + niri_random_seed * 40.0;
    vec2 cell = floor(p), id = cell, to = vec2(0.0);
    float near = 9.0, next = 9.0;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 c = cell + vec2(float(x), float(y));
            vec2 d = c + frost_hash(c) - p;
            float l = length(d);
            if (l < near) { next = near; near = l; id = c; to = d; }
            else if (l < next) next = l;
        }
    }
    float inward = 1.0 - clamp(length(uv - 0.5) / 0.7, 0.0, 1.0);
    float when = (0.75 * inward + 0.25 * frost_hash(id + 7.0).x) * 0.65;
    float iced = smoothstep(when, when + 0.15, gone);
    float off = smoothstep(when + 0.2, when + 0.35, gone);
    vec4 color = texture2D(niri_tex, (niri_geo_to_tex * vec3(uv + to * 0.012 * iced, 1.0)).st);
    vec3 ice = mix(vec3(0.82, 0.91, 1.0), vec3(ACCENT), 0.18) * (0.88 + 0.24 * frost_hash(id).y);
    float crack = 1.0 - smoothstep(0.0, 0.09, next - near);
    color.rgb = mix(color.rgb, ice * color.a, iced * 0.7);
    color.rgb = mix(color.rgb, vec3(color.a), crack * iced * 0.4);
    return color * (1.0 - off);
}

vec4 open_color(vec3 coords_geo, vec3 size_geo) {
    return frost(coords_geo, size_geo, 1.0 - niri_clamped_progress);
}

vec4 close_color(vec3 coords_geo, vec3 size_geo) {
    return frost(coords_geo, size_geo, niri_clamped_progress);
}
