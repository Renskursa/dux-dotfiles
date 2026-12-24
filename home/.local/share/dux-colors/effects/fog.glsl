// Fog: windows come out of drifting mist and sink back into it.
// open: 600 linear
// close: 700 linear

float fog_hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float fog_noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(fog_hash(i), fog_hash(i + vec2(1.0, 0.0)), f.x),
               mix(fog_hash(i + vec2(0.0, 1.0)), fog_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec4 fog(vec3 coords_geo, vec3 size_geo, float gone) {
    vec2 uv = coords_geo.xy;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec4(0.0);
    vec2 p = uv * size_geo.xy / 190.0 + niri_random_seed * 60.0;
    p.x += gone * 1.6;
    float cloud = 0.6 * fog_noise(p) + 0.3 * fog_noise(p * 2.3 + 5.0) + 0.1 * fog_noise(p * 5.1);
    float blur = gone * 14.0;
    vec4 color = vec4(0.0);
    for (int i = 0; i < 8; i++) {
        float a = float(i) * 0.785398;
        vec2 off = vec2(cos(a), sin(a)) * blur / size_geo.xy;
        color += texture2D(niri_tex, (niri_geo_to_tex * vec3(uv + off, 1.0)).st) / 8.0;
    }
    vec3 mist = mix(vec3(0.82, 0.84, 0.87), vec3(ACCENT), 0.2);
    color.rgb = mix(color.rgb, mist * color.a, smoothstep(0.0, 0.55, gone) * 0.85);
    float thin = smoothstep(cloud - 0.25, cloud + 0.25, mix(-0.25, 1.25, gone) - 0.15 * uv.y);
    return color * (1.0 - thin);
}

vec4 open_color(vec3 coords_geo, vec3 size_geo) {
    return fog(coords_geo, size_geo, 1.0 - niri_clamped_progress);
}

vec4 close_color(vec3 coords_geo, vec3 size_geo) {
    return fog(coords_geo, size_geo, niri_clamped_progress);
}
