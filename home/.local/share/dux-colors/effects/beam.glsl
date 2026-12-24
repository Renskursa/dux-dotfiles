// Beam: a lighthouse beam sweeps across and leaves the window lit, or takes it away.
// open: 550 ease-out-quad
// close: 550 linear

// swept: how far round the beam is, 0 to 1. Returns the light of it and how far past it a spot is.
vec2 beam_at(vec2 uv, vec2 size, float swept) {
    vec2 from = vec2((uv.x - 0.5) * size.x, (1.04 - uv.y) * size.y);
    float angle = 1.0 - atan(from.y, from.x) / 3.14159265;
    float past = mix(-0.08, 1.08, swept) - angle;
    float light = exp(-abs(past) * 40.0) * smoothstep(0.0, 0.1, swept) * (1.0 - smoothstep(0.9, 1.0, swept));
    return vec2(light, smoothstep(-0.015, 0.015, past));
}

vec4 beam(vec3 coords_geo, vec3 size_geo, float swept, bool taking) {
    vec2 uv = coords_geo.xy;
    vec4 color = texture2D(niri_tex, (niri_geo_to_tex * vec3(uv, 1.0)).st);
    vec2 b = beam_at(uv, size_geo.xy, swept);
    float shown = taking ? 1.0 - b.y : b.y;
    vec3 lamp = mix(vec3(ACCENT), vec3(1.0, 0.96, 0.82), 0.65);
    return color * shown + vec4(lamp, 1.0) * b.x * 0.6 * color.a;
}

vec4 open_color(vec3 coords_geo, vec3 size_geo) {
    return beam(coords_geo, size_geo, niri_clamped_progress, false);
}

vec4 close_color(vec3 coords_geo, vec3 size_geo) {
    return beam(coords_geo, size_geo, niri_clamped_progress, true);
}
