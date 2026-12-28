#version 440
// piezas de la imagen nueva que crecen y giran hasta encajar. Se compila con:
// /usr/lib/qt6/bin/qsb --qt6 -o mosaic.frag.qsb mosaic.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;        // ms desde que empezó
    vec2 size;
    vec2 grid;      // columnas y filas
    vec2 from;      // de qué pieza sale la ola
};
layout(binding = 1) uniform sampler2D src;

// el muelle de las piezas: amortiguación 0,8 y rigidez 380, estirado a 550 ms
float spring(float x) {
    float zw = 15.595, d = 11.696, s = x * 0.4425;
    return 1.0 - exp(-zw * s) * (cos(d * s) + zw / d * sin(d * s));
}
void main() {
    vec2 px = qt_TexCoord0 * size, cell = size / grid, h = cell * 0.5;
    vec2 at = floor(px / cell);
    vec4 o = vec4(0.0);
    for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
        vec2 id = at + vec2(i, j);
        if (id.x < 0.0 || id.y < 0.0 || id.x >= grid.x || id.y >= grid.y) continue;
        float x = (t - length((id + 0.5 - from) * vec2(1.0, 1.2)) * 55.0) / 550.0;
        if (x <= 0.0) continue;
        float p = x >= 1.0 ? 1.0 : max(spring(x), 0.001);
        float a = (1.0 - p) * 0.785398, r = clamp(1.0 - p, 0.0, 1.0) * min(h.x, h.y);
        vec2 c = (id + 0.5) * cell, v = px - c;
        vec2 q = vec2(cos(a) * v.x + sin(a) * v.y, cos(a) * v.y - sin(a) * v.x) / p;
        vec2 k = abs(q) - h + r;
        float sd = (length(max(k, 0.0)) + min(max(k.x, k.y), 0.0) - r) * p;
        float al = clamp(1.0 - sd, 0.0, 1.0);
        o = vec4(texture(src, clamp((c + q) / size, 0.0, 1.0)).rgb, 1.0) * al + o * (1.0 - al);
    }
    fragColor = o * qt_Opacity;
}
