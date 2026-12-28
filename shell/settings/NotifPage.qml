import QtQuick
import Quickshell
import qs.core
import qs.ui

Page {
    id: pg
    readonly property bool notch: Cfg.d.bar.shape === "notch" && Cfg.d.bar.notch_notifs
    function test() { Quickshell.execDetached(["notify-send", "-a", "Mosaiku", "-i", "dialog-information", Tr.t("Aviso de prueba"), Tr.t("Las notificaciones salen aquí")]); }
    SpotCard {
        title: Tr.t("Dónde aparecen")
        rows: ["t", "b"]
        value: Cfg.d.notifs.pos
        off: pg.notch
        forced: pg.notch ? Tr.t("Desde el notch") : ""
        note: pg.notch ? Tr.t("Se cambia en Barra, Posición y forma.") : Tr.t("Al tocar un punto sale allí un aviso de prueba.")
        onPick: v => { Cfg.set("notifs.pos", v); pg.test(); }
    }
    LGroup {
        width: parent.width
        OptSw { key: "notifs.dnd"; title: Tr.t("No molestar"); sub: Tr.t("Llegan en silencio y quedan en el historial; las urgentes sí se ven") }
        OptSw { key: "notifs.game_wait"; title: Tr.t("Esperar mientras juegas"); sub: Tr.t("Al terminar te dice cuántas llegaron") }
        OptSeg { key: "notifs.timeout"; title: Tr.t("Cuánto se quedan"); options: [{ v: 4, t: "4 s" }, { v: 6, t: "6 s" }, { v: 10, t: "10 s" }, { v: 20, t: "20 s" }] }
        Opt { title: Tr.t("Probar"); Btn { text: Tr.t("Enviar una"); icon: "send"; onClicked: pg.test() } }
    }
}
