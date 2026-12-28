pragma Singleton
import QtQuick
import Quickshell

// figuras de Material como 96 puntos en un cuadro de 1 x 1; con los mismos puntos, una se convierte en otra
Singleton {
    readonly property int n: 96
    readonly property var all: ({
        circle: lobes(1, 0), c4: lobes(4, 0.11), c6: lobes(6, 0.07), c7: lobes(7, 0.075), c9: lobes(9, 0.06), c12: lobes(12, 0.05),
        sun: lobes(8, 0.13), clover: lobes(4, 0.2), tri: lobes(3, 0.1), burst: lobes(12, 0.12), pill: squircle(4), square: squircle(9), gem: lobes(5, 0.07)
    })
    readonly property var order: ["c6", "clover", "tri", "sun", "c4", "c9", "gem", "c12"]
    function of(name) { return all[name] ?? all.circle; }
    function lobes(k, d) {
        const o = [];
        for (let i = 0; i < n; i++) {
            const a = i / n * 2 * Math.PI, r = 0.5 * (1 - d + d * Math.cos(k * a));
            o.push([0.5 + r * Math.sin(a), 0.5 - r * Math.cos(a)]);
        }
        return o;
    }
    function squircle(p) {
        const o = [];
        for (let i = 0; i < n; i++) {
            const a = i / n * 2 * Math.PI, s = Math.sin(a), c = Math.cos(a), r = 0.5 / Math.pow(Math.pow(Math.abs(s), p) + Math.pow(Math.abs(c), p), 1 / p);
            o.push([0.5 + r * s, 0.5 - r * c]);
        }
        return o;
    }
}
