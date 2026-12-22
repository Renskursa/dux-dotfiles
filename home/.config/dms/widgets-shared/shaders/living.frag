#version 440
// Bends a picture of somebody: Living.qml says when, the map says where and how much.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase; // of the wind, 0 to 2 pi
    float turn;  // of the head, in radians
    float lid;   // 0 is open, 1 is closed
    float light; // 1 for the light on them
    vec2 size;   // of the picture
    vec2 pivot;  // of the head, in pixels of the picture
    vec2 lift;   // breath: body, head
    vec4 eyes;   // where they are, in parts of the picture
    vec2 rims;   // half a pixel of the map and of the closed eyes, in parts of them
    float steps; // how many steps there are from open to closed
    vec3 windLow; vec3 windHigh; // sideways, down (pixels), how much later (radians)
    vec3 bodyLow; vec3 bodyHigh; // breath sideways, down (pixels), whether it is the head
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D map; // above: wind, below: body
layout(binding = 3) uniform sampler2D closed;

void main() {
    vec2 at = vec2(qt_TexCoord0.x, clamp(qt_TexCoord0.y * 0.5, rims.x, 0.5 - rims.x));
    vec3 wind = mix(windLow, windHigh, texture(map, at).rgb);
    vec3 body = mix(bodyLow, bodyHigh, texture(map, at + vec2(0.0, 0.5)).rgb);
    // One wind that reaches each place later, so that waves run along hair and cloth.
    float t = phase - wind.z / 4.0;
    float loose = min(1.0, length(wind.xy) / 58.0);
    float gust = (0.72 * sin(4.0 * t) + 0.36 * sin(7.0 * t + 1.3) + 0.13 * loose * sin(12.0 * t + 0.4)) * (0.85 + 0.22 * sin(t + 0.5) + 0.12 * sin(2.0 * t + 2.0));
    vec2 arm = (qt_TexCoord0 * size - pivot) * turn * body.z;
    vec2 uv = qt_TexCoord0 - (wind.xy * gust + body.xy * mix(lift.x, lift.y, body.z) + vec2(-arm.y, arm.x)) / size;
    vec4 color = texture(source, uv);
    vec2 eye = (uv - eyes.xy) / eyes.zw;
    if (lid > 0.0 && eye == clamp(eye, 0.0, 1.0)) {
        float from = floor(min(lid, 0.999) * steps);
        eye.y = clamp(eye.y, rims.y * steps, 1.0 - rims.y * steps);
        vec4 less = from > 0.0 ? texture(closed, vec2(eye.x, (eye.y + from - 1.0) / steps)) : color;
        color = light > 0.5 ? color * (1.0 - lid) : mix(less, texture(closed, vec2(eye.x, (eye.y + from) / steps)), lid * steps - from);
    }
    fragColor = color * qt_Opacity;
}
