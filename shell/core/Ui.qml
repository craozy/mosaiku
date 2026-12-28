pragma Singleton
import QtQuick
import Quickshell

// qué está abierto y dónde. Una sola capa a la vez: abrir otra cierra la anterior
Singleton {
    id: ui
    property string open: ""
    property string screen: ""          // nombre de la pantalla donde se abrió
    property string tab: "quick"        // pestaña del panel
    property string page: "look"        // página de ajustes
    property string barTab: "order"
    property string query: ""           // con qué empieza el lanzador
    property point at: Qt.point(0, 0)   // dónde se pulsó (menús)
    property var arg: null
    property bool edit: false           // editar widgets
    property bool settings: false       // la ventana de ajustes va aparte de las capas
    // tamaño de la barra (1 = el de serie) y lo que le quita a la pantalla
    readonly property real barK: Math.max(0.7, Math.min(1.3, (Cfg.d.bar.size || 100) / 100))
    readonly property int barZone: Math.round((Cfg.d.bar.shape === "notch" ? 50 : 58) * barK)
    property bool notchOpen: false
    property real notchDrop: 0          // lo que baja el notch abierto, para que los avisos salgan debajo
    property string notchOn: ""         // en qué pantalla se abrió el último

    function show(name, screenName, extra) {
        if (screenName) screen = screenName;
        arg = extra ?? null;
        open = name;
    }
    function toggle(name, screenName, extra) { if (open === name && (!screenName || screen === screenName)) close(); else show(name, screenName, extra); }
    function close() { open = ""; }
    function goSettings(p) { if (p) page = p; close(); settings = true; settingsAsked(); }
    signal settingsAsked()
    signal barBorn(string name)
    readonly property bool full: ["guide", "overview"].includes(open)
}
