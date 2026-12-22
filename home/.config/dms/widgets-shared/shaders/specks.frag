#version 440
layout(location = 0) in vec2 uv;
layout(location = 1) in float strength;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D sheet;

void main() {
    fragColor = texture(sheet, uv) * strength;
}
