// Snow: a flurry goes over the window and it melts away underneath.
// open: 650 linear
// close: 750 linear

float snow_hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float snow_noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(snow_hash(i), snow_hash(i + vec2(1.0, 0.0)), f.x),
               mix(snow_hash(i + vec2(0.0, 1.0)), snow_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// One layer of flakes, one to a square at most.
float snow_flakes(vec2 px, float size, float fall) {
    vec2 p = px / size;
    p.y -= fall;
    p.x += sin(p.y * 1.7) * 0.25;
    vec2 cell = floor(p);
    vec2 middle = vec2(0.3) + 0.4 * vec2(snow_hash(cell), snow_hash(cell + 3.7));
    float wide = 0.08 + 0.12 * snow_hash(cell + 9.1);
    return (1.0 - smoothstep(wide * 0.3, wide, length(fract(p) - middle))) * step(0.3, snow_hash(cell + 5.3));
}

vec4 snow(vec3 coords_geo, vec3 size_geo, float gone) {
    vec2 uv = coords_geo.xy;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec4(0.0);
    vec2 px = uv * size_geo.xy + niri_random_seed * 500.0;
    vec4 color = texture2D(niri_tex, (niri_geo_to_tex * vec3(uv, 1.0)).st);
    float melt = 0.55 * snow_noise(px / 70.0) + 0.45 * (1.0 - uv.y);
    float line = mix(-0.15, 1.15, smoothstep(0.1, 0.95, gone));
    float shown = smoothstep(line - 0.12, line + 0.12, melt);
    float drift = (1.0 - smoothstep(0.0, 0.18, abs(melt - line))) * smoothstep(0.05, 0.25, gone);
    color.rgb = mix(color.rgb, vec3(0.95, 0.97, 1.0) * color.a, drift * 0.8);
    float storm = sin(3.14159265 * gone);
    float flakes = max(snow_flakes(px, 46.0, gone * 5.0), snow_flakes(px + 19.0, 28.0, gone * 7.0) * 0.8);
    flakes = clamp(flakes * storm * 1.4, 0.0, 1.0) * color.a;
    return mix(color * shown, vec4(1.0), flakes);
}

vec4 open_color(vec3 coords_geo, vec3 size_geo) {
    return snow(coords_geo, size_geo, 1.0 - niri_clamped_progress);
}

vec4 close_color(vec3 coords_geo, vec3 size_geo) {
    return snow(coords_geo, size_geo, niri_clamped_progress);
}
