// Pixelate: windows sharpen out of big blocks, and break back up into them.
// open: 500 ease-out-cubic
// close: 500 ease-out-cubic
// Adapted from https://github.com/liixini/shaders, MIT, see LICENSE.MIT.

vec4 pixels(vec2 uv, float block) {
    vec2 at = floor(uv / block) * block + block * 0.5;
    return texture2D(niri_tex, (niri_geo_to_tex * vec3(at, 1.0)).st);
}

vec4 open_color(vec3 coords_geo, vec3 size_geo) {
    float p = niri_clamped_progress;
    float block = mix(0.06 + niri_random_seed * 0.04, 0.0005, p * p);
    return pixels(coords_geo.xy, block) * smoothstep(0.0, 0.3, p);
}

vec4 close_color(vec3 coords_geo, vec3 size_geo) {
    float p = niri_clamped_progress;
    float block = mix(0.0005, 0.10 + niri_random_seed * 0.04, p * p);
    return pixels(coords_geo.xy, block) * (1.0 - smoothstep(0.5, 1.0, p));
}
