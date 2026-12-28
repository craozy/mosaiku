import QtQuick
import Quickshell
import qs.core
import qs.ui

// todos los controles juntos, para revisarlos: quickshell -p shell/gallery.qml
ShellRoot {
    PanelWindow {
        anchors { left: true; right: true; top: true; bottom: true }
        color: Col.bg
        Flow {
            anchors.fill: parent; anchors.margins: 30
            spacing: 24
            Column {
                spacing: 12
                Head { text: "Botones" }
                Row { spacing: 8; Btn { text: "Aplicar"; kind: "filled" } Btn { text: "Cambiar"; icon: "edit" } Btn { text: "Cancelar"; kind: "text" } Btn { text: "Borrar"; kind: "danger" } Btn { text: "Otro"; kind: "outline" } Btn { text: "No"; enabled: false } }
                Row { spacing: 8; IcBtn { icon: "settings" } IcBtn { icon: "lock"; tonal: true } IcBtn { icon: "wifi"; on: true } }
                Seg { id: sg; options: [{ v: 1, t: "Expresiva" }, { v: 2, t: "Suave" }, { v: 3, t: "Con icono", i: "palette" }]; value: 1; onPick: v => value = v }
                Seg { h: 34; options: [{ v: 1, t: "Arriba" }, { v: 2, t: "Abajo" }]; value: 2 }
                Row { spacing: 12; Sw { on: true } Sw { } Sw { enabled: false } }
                Slid { width: 420; value: .62; icon: "volume_up" }
                Slid { width: 420; value: 0; showValue: false }
                Slid { width: 420; value: 1 }
                Field { width: 420; hint: "Busca apps o haz una cuenta"; icon: "search"; IcBtn { icon: "add"; on: true } }
                Row { spacing: 6; Chip { text: "Apps"; on: true } Chip { text: "Cuenta" } Chip { text: "Vino"; dot: "#b8506a" } }
            }
            Column {
                spacing: 12
                Head { text: "Listas" }
                LGroup {
                    width: 420
                    LItem { title: "Wifi"; sub: "Conectado a Casa"; icon: "wifi"; Sw { on: true } }
                    LItem { title: "Una fila elegida"; icon: "check"; on: true; press: true }
                    Repeater { model: 2; LItem { title: "Repetida"; sub: "<b>texto con html</b> que además es larguísimo para ver que se recorta donde toca y no rompe nada de nada en absoluto, ni siquiera así"; press: true; Btn { text: "Abrir" } } }
                }
                Wave { width: 420; value: .46; live: true }
                Wave { width: 420; value: 1; live: true }
                Wave { width: 420; value: 0 }
                Row { spacing: 14; Ring { value: .32; icon: "memory" } Ring { value: .9; icon: "thermostat"; ink: Col.t } Load {} KeyCap { text: "Super" } KeyCap { text: "R" } }
            }
            Column {
                spacing: 12
                Head { text: "Figuras" }
                Grid { columns: 5; spacing: 12; Repeater { model: Object.keys(Sh.all); Column { required property string modelData; MShape { width: 84; height: 84; shape: modelData; color: Col.p } Tx { text: modelData; size: 13 } } } }
                Row { spacing: 12; ShapeImage { width: 130; height: 130; source: "file://" + Quickshell.env("PIC"); shape: "c12" } ShapeImage { width: 130; height: 130; source: ""; shape: "clover" } MShape { width: 130; height: 130; shape: "c6"; turn: 20; color: Col.t } }
                Row { Repeater { model: [Col.p, Col.pc, Col.s, Col.sc, Col.t, Col.tc, Col.e, Col.low, Col.mid, Col.high, Col.top]; Rectangle { required property color modelData; width: 38; height: 38; color: modelData } } }
            }
        }
    }
}
