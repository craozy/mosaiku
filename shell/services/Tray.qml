pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

Singleton {
    // una app puede anunciar un icono que no existe: sin este paso saldría un cuadro de colores
    function icon(i) { const s = i.icon ?? "", m = s.match(/^image:\/\/icon\/([^?]+)$/); return m && !m[1].startsWith("/") ? Quickshell.iconPath(m[1], true) : s; }
    readonly property var items: SystemTray.items.values.filter(i => i.status !== Status.Passive || i.icon)
}
