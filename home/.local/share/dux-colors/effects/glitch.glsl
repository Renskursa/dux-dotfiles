// Glitch: windows tear into slipping bands and split colours.
// open: 300 linear
// close: 350 linear

float glitch_hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec4 glitch_at(vec2 uv) {
    return texture2D(niri_tex, (niri_geo_to_tex * vec3(uv, 1.0)).st);
}

vec4 glitch(vec3 coords_geo, vec3 size_geo, float gone) {
    vec2 uv = coords_geo.xy;
    float beat = floor(gone * 9.0) + niri_random_seed * 31.0;
    float band = floor(uv.y * size_geo.y / 24.0);
    float torn = step(1.0 - gone * 0.9, glitch_hash(vec2(band, beat)));
    float slip = (glitch_hash(vec2(beat, band)) - 0.5) * 0.35 * torn * gone;
    float split = gone * 14.0 / size_geo.x;
    vec2 at = vec2(uv.x + slip, uv.y);
    vec4 middle = glitch_at(at), left = glitch_at(at + vec2(split, 0.0)), right = glitch_at(at - vec2(split, 0.0));
    vec4 color = vec4(left.r, middle.g, right.b, max(middle.a, max(left.a, right.a) * 0.8));
    vec2 block = floor(uv * size_geo.xy / vec2(70.0, 24.0));
    float lit = step(0.985 - gone * 0.03, glitch_hash(block + beat)) * sin(3.14159265 * gone);
    color.rgb = mix(color.rgb, vec3(ACCENT) * color.a, lit);
    float kept = step(gone * 1.15 - 0.15, glitch_hash(block * 1.7 + 3.0));
    return color * kept * (1.0 - step(0.999, gone));
}

vec4 open_color(vec3 coords_geo, vec3 size_geo) {
    return glitch(coords_geo, size_geo, 1.0 - niri_clamped_progress);
}

vec4 close_color(vec3 coords_geo, vec3 size_geo) {
    return glitch(coords_geo, size_geo, niri_clamped_progress);
}
