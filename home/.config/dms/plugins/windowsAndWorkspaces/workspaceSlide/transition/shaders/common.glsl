// What every transition starts from. Distances are in screen heights, down is positive.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float travel;   // how far the workspaces have moved, in workspaces: from 0, below it when going up
    float low;      // the first and the last workspace that come by
    float high;
    float way;      // 1 when going down, -1 when going up
    float speed;    // workspaces per second
    float time;     // seconds since it began
    float open;     // 0 to 1, how much there is of it: more as the gap comes in, less as it goes out. Everything has to start from
                    // nothing at 0 and grow with this, not with time, or it would suddenly be there
    float off;      // how far below the middle of this the gap is; only for a preview, when niri does not place it
    float seed;     // another one each time, 0 to 1
    float strength; // 0 to 1
    vec2 size;      // of the screen, in pixels
    vec4 accent;    // of the theme
};

const float STEP = 1.1; // niri leaves a tenth of the screen between two workspaces
const float SPAN = 2.2; // how many screens high this is; niri keeps the middle of it on the gap

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
vec2 hash2(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.xx + q.yz) * q.zy);
}
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
    return 0.55 * noise(p) + 0.3 * noise(p * 2.1 + 17.0) + 0.15 * noise(p * 4.3 + 5.0);
}

// How far below the middle of the gap between two workspaces this is.
float gap() { return (qt_TexCoord0.y - 0.5) * SPAN - off; }
// Where on the screen this is. Only about right, as only niri knows it exactly, so nothing you can see may hang on it alone.
vec2 place() {
    float middle = (clamp(floor(travel) + 1.0, low + 1.0, high) - travel) * STEP - 0.05;
    return vec2(qt_TexCoord0.x * size.x / size.y, middle + gap());
}
// How far down something is that moves with the workspaces: at depth 1 just as they do, nearer things faster.
float along(float depth) { return gap() + travel * STEP * (depth - 1.0); }
// Whether there is nothing to draw here: not yet, or well off the screen.
bool away() { return open <= 0.0 || abs(place().y - 0.5) > 0.9; }

// The same, but positive on the side of the workspace that comes in.
float behind() { return gap() * way; }
// For what grows by itself: only its first bit has to be softened.
float begun() { return smoothstep(0.0, 0.22, open); }
// From a part of its size to all of it
float grown(float from) { return mix(from, 1.0, open); }

// Colour that covers by "cover", and light that is only added.
void draw(vec3 color, float cover, vec3 light) {
    cover = clamp(cover, 0.0, 1.0);
    fragColor = vec4(min(color * cover + light, 1.0), cover) * qt_Opacity * strength;
}
