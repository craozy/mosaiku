import QtQuick
import Quickshell
import qs.core
import qs.services

// qué suena cuando pasa algo que no es un botón: capas, ventanas, espacios y corriente
Scope {
    id: n
    Binding { target: Snd; property: "hush"; value: Game.on }
    Connections {
        target: Ui
        property string was
        function onOpenChanged() {
            // la guía y las novedades salen solas
            if (![Ui.open, was].some(n => n === "guide" || n === "news")) Snd.play(Ui.open ? "abre" : "cierra");
            was = Ui.open;
        }
    }
    Connections {
        target: Hypr
        function onEvent(name, data) { if (name === "openwindow") Snd.play("ventana"); else if (name === "closewindow") Snd.play("quita"); else if (name === "workspacev2") Snd.play("espacio"); }
    }
    // solo la batería del portátil
    readonly property bool power: !!Batt.first?.laptop && Batt.charging
    readonly property bool low: !!Batt.first?.laptop && !Batt.charging && Batt.value > 0 && Batt.value <= 0.15
    property bool ready: false
    Timer { interval: 5000; running: true; onTriggered: n.ready = true }       // al arrancar llegan los datos, no un cambio
    onPowerChanged: if (ready && power) Snd.play("cargador")
    onLowChanged: if (ready && low) Snd.play("bateria")
}
