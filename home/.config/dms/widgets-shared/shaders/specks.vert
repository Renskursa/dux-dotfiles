#version 440
// Places every speck of dust, two of each, so that nothing but the time comes from the processor. The columns of
// the mesh are taken four at a time: a square, and two steps without any area that lead to the next one.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 uv;
layout(location = 1) out float strength;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float count;
    float tiles; // in a row of the sheet
    vec2 size;   // of the wallpaper's picture
    vec2 full;   // of this item
};
layout(binding = 1) uniform sampler2D sheet;
layout(binding = 2) uniform sampler2D places; // three pixels each: x x y, y - swirl, way

float random(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void main() {
    int column = min(int(qt_MultiTexCoord0.x * count * 8.0 + 0.5), int(count) * 8 - 1);
    int id = column / 8, corner = column % 4;
    ivec2 at = ivec2(id % 64 * 3, id / 64);
    vec3 a = texelFetch(places, at, 0).rgb * 255.0, b = texelFetch(places, at + ivec2(1, 0), 0).rgb * 255.0, c = texelFetch(places, at + ivec2(2, 0), 0).rgb * 255.0;
    vec2 home = vec2(a.r * 256.0 + a.g, a.b * 256.0 + b.r) / 8.0 - 512.0;
    vec2 way = (c.rg - 128.0) * 3.0; // pixels a second
    float n = float(id), turns = random(n + 0.2) * 6.2832;
    float life = 20.0 / (2.0 + floor(random(n + 0.5) * 3.0));
    float run = time / life + random(n + 0.8) + float(column % 8 / 4) * 0.5;
    float part = fract(run), round_ = floor(run);
    vec2 place = home + way * life * (part - 0.5) + b.b * vec2(0.5 * sin(6.2832 * part + turns), sin(9.4248 * part + turns * 2.0));
    place += (vec2(random(n + round_ * 0.37), random(n * 1.7 + round_ * 0.61)) - 0.5) * 70.0; // never twice the same
    float tile = float(textureSize(sheet, 0).x) / tiles;
    vec2 side = vec2(corner > 1 ? 1.0 : 0.0, corner == 0 || corner == 3 ? 0.5 : qt_MultiTexCoord0.y);
    gl_Position = qt_Matrix * vec4((place + (side - 0.5) * tile) / size * full, 0.0, 1.0);
    uv = (vec2(id % int(tiles), id / int(tiles)) + side) * tile / vec2(textureSize(sheet, 0));
    strength = pow(sin(3.1416 * part), 0.8) * (0.85 + 0.15 * sin(18.85 * part + turns)) * qt_Opacity;
}
