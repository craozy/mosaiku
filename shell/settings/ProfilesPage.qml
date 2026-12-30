import QtQuick
import qs.core
import qs.services
import qs.ui
import qs.desk

// perfiles: varias cosas que cambian juntas, a mano o a una hora
Page {
    id: pg
    property string open: ""            // el desplegado
    Tx { width: parent.width; text: Tr.t("Un perfil guarda cómo tienes puesto el fondo, los colores, los sonidos y los avisos, y lo vuelve a poner con un clic o a su hora."); color: Col.soft; wrapMode: Text.WordWrap; maximumLineCount: 3 }
    LGroup {
        width: parent.width
        Opt {
            id: mk
            title: Tr.t("Perfil nuevo")
            sub: Tr.t("Con lo que tienes puesto ahora")
            Field {
                id: name
                implicitHeight: 44
                width: mk.roomy ? 300 : mk.inner
                hint: Tr.t("Nombre, por ejemplo «Trabajo»")
                input.maximumLength: 40
                onAccepted: { const n = text.replace(/["'`$\\<>\/]/g, "").trim(); if (!n) return; Profiles.add(n); text = ""; pg.open = Profiles.list[Profiles.list.length - 1].id; }
                IcBtn { size: 34; icon: "add"; on: true; visible: name.text.trim() !== ""; tip: Tr.t("Crear"); onClicked: name.accepted() }
            }
        }
    }
    Column {
        width: parent.width
        visible: Profiles.list.length === 0
        spacing: 10
        topPadding: 24
        MShape { anchors.horizontalCenter: parent.horizontalCenter; width: 96; height: 96; shape: "c9"; color: Mat.on ? Col.p : Col.sc; thick: 5; Ic { anchors.centerIn: parent; name: "tune"; size: 40; color: Mat.on ? Col.inkP : Col.inkSc } }
        Tx { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.t("Todavía no hay perfiles"); color: Col.soft }
    }
    Repeater {
        model: Profiles.list.map(p => p.id)
        LGroup {
            id: g
            required property string modelData
            readonly property var p: Profiles.list.find(x => x.id === modelData) ?? { id: "", name: "", icon: "tune", at: "", set: {} }
            readonly property bool on: Profiles.on(p)
            readonly property bool wide: pg.open === modelData
            width: parent.width
            Opt {
                icon: g.p.icon
                title: g.p.name
                sub: [Profiles.parts.filter(x => Profiles.has(g.p, x.v)).map(x => x.t).join(", "), g.p.at ? Tr.t("a las %1", g.p.at) : ""].filter(x => x).join(" · ")
                IcBtn { anchors.verticalCenter: parent.verticalCenter; icon: "expand_more"; rotation: g.wide ? 180 : 0; tip: g.wide ? Tr.t("Cerrar") : Tr.t("Editar"); onClicked: pg.open = g.wide ? "" : g.modelData; Behavior on rotation { AMed {} } }
                Btn { anchors.verticalCenter: parent.verticalCenter; kind: "filled"; enabled: !g.on && !Walls.busy; text: g.on ? Tr.t("Puesto") : Tr.t("Poner"); onClicked: Profiles.apply(g.p) }
            }
            Opt {
                id: what
                visible: g.wide
                title: Tr.t("Qué cambia")
                sub: Tr.t("Al marcar una parte se guarda como está ahora")
                Flow {
                    width: what.roomy ? Math.min(330, what.inner * 0.6) : what.inner
                    spacing: 6
                    Repeater { model: Profiles.parts; Chip { required property var modelData; icon: modelData.i; text: modelData.t; on: Profiles.has(g.p, modelData.v); onClicked: Profiles.part(g.p, modelData.v, !on) } }
                }
            }
            Opt {
                id: hour
                visible: g.wide
                title: Tr.t("A su hora")
                sub: bad ? Tr.t("Escríbela como 20:30") : Tr.t("Se pone solo todos los días. Lo que cambies después se respeta")
                property bool bad: false
                Field {
                    id: at
                    implicitHeight: 44; width: 170
                    icon: "schedule"
                    hint: Tr.t("Sin hora")
                    text: g.p.at
                    input.maximumLength: 5
                    function save() {
                        const m = text.trim().match(/^(\d{1,2})(?:[:.h](\d\d))?$/), ok = m && +m[1] < 24 && +(m[2] ?? 0) < 60;
                        hour.bad = text.trim() !== "" && !ok;
                        if (hour.bad) return;
                        const v = ok ? m[1].padStart(2, "0") + ":" + (m[2] ?? "00") : "";
                        if (v !== g.p.at) Profiles.change(g.p.id, { at: v });
                        text = v;
                    }
                    onAccepted: save()
                    input.onActiveFocusChanged: if (!input.activeFocus) save()
                    IcBtn { size: 34; visible: at.text !== ""; icon: at.text !== g.p.at ? "check" : "close"; on: icon === "check"; tip: on ? Tr.t("Guardar") : Tr.t("Quitar"); onClicked: { if (!on) at.text = ""; at.save(); } }
                }
            }
            Opt {
                id: pic
                visible: g.wide
                title: Tr.t("Icono")
                Flow {
                    width: pic.roomy ? 312 : pic.inner
                    spacing: 4
                    Repeater { model: Profiles.icons; IcBtn { required property string modelData; size: 48; glyph: 22; icon: modelData; on: g.p.icon === modelData; onClicked: Profiles.change(g.p.id, { icon: modelData }) } }
                }
            }
            Opt {
                visible: g.wide
                title: Tr.t("Guardar lo de ahora")
                sub: Tr.t("El perfil pasa a ser como está el escritorio en este momento")
                Btn { kind: "text"; icon: "delete"; text: Tr.t("Borrar"); onClicked: Profiles.drop(g.p.id) }
                Btn { text: Tr.t("Guardar"); enabled: !g.on; onClicked: Profiles.renew(g.p) }
            }
        }
    }
}
