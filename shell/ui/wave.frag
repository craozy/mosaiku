#version 440
// la onda de Wave.qml: antes se volvía a trazar la curva entera en cada fotograma. Se compila con:
// /usr/lib/qt6/bin/qsb --qt6 -o wave.frag.qsb wave.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float edge;     // hasta dónde llega el valor
    float amp;
    float phase;
    float dpr;
    vec2 size;
    vec4 ink;
    vec4 rest;
    vec4 edgeInk;   // en brutal, el contorno de la onda
    float rim;      // y su grueso
};
float at(float x, float end) { return size.y * 0.5 + amp * sin((x / 22.0 - phase) * 6.2831853) * min(1.0, min((x - 2.0) / 8.0, (end - x) / 8.0 + 0.15)); }
float seg(vec2 p, vec2 a, vec2 b) { vec2 q = p - a, d = b - a; return length(q - d * clamp(dot(q, d) / max(dot(d, d), 1e-6), 0.0, 1.0)); }
void main() {
    vec2 p = qt_TexCoord0 * size;
    float end = max(2.1, edge - 2.0), d = 1e3;
    vec2 a = vec2(clamp(p.x - 5.0, 2.0, end), 0.0);
    a.y = at(a.x, end);
    for (int i = 1; i <= 8; i++) {
        vec2 b = vec2(clamp(p.x - 5.0 + 1.25 * float(i), 2.0, end), 0.0);
        b.y = at(b.x, end);
        d = min(d, seg(p, a, b));
        a = b;
    }
    vec4 o = ink * clamp((2.0 - d) * dpr + 0.5, 0.0, 1.0);
    if (rim > 0.0) o += edgeInk * clamp((2.0 + rim - d) * dpr + 0.5, 0.0, 1.0) * (1.0 - o.a);
    if (edge < size.x - 10.0) {
        float r = seg(p, vec2(min(size.x - 2.0, edge + 7.0), size.y * 0.5), vec2(size.x - 2.0, size.y * 0.5));
        o += rest * clamp((2.0 - r) * dpr + 0.5, 0.0, 1.0) * (1.0 - o.a);
    }
    fragColor = o * qt_Opacity;
}
