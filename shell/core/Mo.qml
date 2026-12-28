pragma Singleton
import QtQuick
import Quickshell

// los muelles de Material 3 Expressive como curvas exactas: [duración, puntos]. "soft" no rebota, "none" no se mueve
Singleton {
    readonly property string level: (Env.isGreeter ? Col.j.motion : Cfg.d.motion) ?? "full"
    readonly property bool off: level === "none"
    readonly property bool full: level === "full"
    readonly property var fast: spring(full ? 0.6 : 1, 800)
    readonly property var med: spring(full ? 0.8 : 1, 380)
    readonly property var slow: spring(full ? 0.8 : 1, 200)
    readonly property var tint: spring(1, 1600)

    // nunca más de 10 tramos: Qt guarda sitio para 10 y no mira si hay más (QEasingCurve, BezierEase).
    // Masa 1, reposo al 0,1 %; tramos cúbicos que pasan por la solución del muelle con su misma velocidad
    function spring(z, k) {
        const w = Math.sqrt(k), T = z < 1 ? 6.9 / (z * w) : 9.2 / w, n = 9, c = [];
        const d = w * Math.sqrt(Math.max(1e-9, 1 - z * z));
        const f = z < 1
            ? t => [1 - Math.exp(-z * w * t) * (Math.cos(d * t) + z * w / d * Math.sin(d * t)), Math.exp(-z * w * t) * w * w / d * Math.sin(d * t)]
            : t => [1 - Math.exp(-w * t) * (1 + w * t), Math.exp(-w * t) * w * w * t];
        const h = T / n;
        for (let i = 0; i < n; i++) {
            const [y0, v0] = f(i * h), [y1, v1] = f((i + 1) * h);
            const last = i === n - 1;
            c.push((i + 1 / 3) / n, y0 + v0 * h / 3, (i + 2 / 3) / n, last ? 1 : y1 - v1 * h / 3, (i + 1) / n, last ? 1 : y1);
        }
        return { d: Math.round(T * 1000), c: c };
    }
}
