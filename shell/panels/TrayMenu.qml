import QtQuick
import Quickshell
import qs.core
import qs.ui
import qs.services

// la bandeja: sin icono elegido, la lista; con uno (Ui.arg), su menú con submenús, casillas y separadores
Layer {
    name: "tray"
    place: "at"
    color: Col.mid
    pad: 6
    corner: 28
    content: Component {
        PopBody {
            id: b
            property var item: Ui.arg
            readonly property bool alone: !Ui.arg && !!item      // se llegó desde la lista: se puede volver
            property var path: []                                // submenús abiertos
            readonly property var rows: (item ? [m0, m1, m2, m3, m4][path.length].children?.values : null) ?? []
            wide: 260
            gap: 3
            onItemChanged: { path = []; Qt.callLater(b.forceActiveFocus); }
            onPathChanged: Qt.callLater(b.forceActiveFocus)
            // si la app se va, se vuelve a la lista
            Connections { target: Tray; function onItemsChanged() { if (b.item && !Tray.items.includes(b.item)) { if (b.alone) b.item = null; else Ui.close(); } } }

            // un abridor por nivel: al soltar el de arriba, los de dentro dejan de existir
            QsMenuOpener { id: m0; menu: b.item?.menu ?? null }
            QsMenuOpener { id: m1; menu: b.path[0] ?? null }
            QsMenuOpener { id: m2; menu: b.path[1] ?? null }
            QsMenuOpener { id: m3; menu: b.path[2] ?? null }
            QsMenuOpener { id: m4; menu: b.path[3] ?? null }

            component Face: Item {
                id: f
                property var of
                implicitWidth: 24; implicitHeight: 24
                Image { id: im; anchors.centerIn: parent; width: 22; height: 22; source: f.of ? Tray.icon(f.of) : ""; sourceSize: Qt.size(44, 44); asynchronous: true }
                Ic { anchors.centerIn: parent; visible: im.status !== Image.Ready; name: "widgets" }
            }
            function label(i) { return i.title || i.tooltipTitle || i.id || Tr.t("Sin nombre"); }

            LGroup {
                visible: !b.item
                width: parent.width
                LItem { visible: Tray.items.length === 0; icon: "inbox"; title: Tr.t("Ninguna app en la bandeja") }
                Repeater {
                    model: b.item ? [] : Tray.items
                    LItem {
                        id: r
                        required property var modelData
                        press: true
                        lines: 1
                        lead: Component { Face { of: r.modelData } }
                        title: b.label(modelData)
                        sub: modelData.tooltipTitle !== title ? modelData.tooltipTitle : modelData.tooltipDescription
                        onClicked: m => { if (modelData.hasMenu && (modelData.onlyMenu || m?.button === Qt.RightButton)) b.item = modelData; else { modelData.activate(); Ui.close(); } }
                        IcBtn { visible: r.modelData.hasMenu && !r.modelData.onlyMenu; size: 34; icon: "chevron_right"; tip: Tr.t("Menú de %1", r.title); onClicked: b.item = r.modelData }
                        Ic { visible: r.modelData.onlyMenu; name: "chevron_right"; color: Col.soft; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
            LGroup {
                visible: !!b.item
                width: parent.width
                LItem {
                    readonly property bool back: b.path.length > 0 || b.alone
                    on: true
                    press: back
                    lines: 1
                    lead: back ? arrow : own
                    title: b.path.length ? b.path[b.path.length - 1].text : b.item ? b.label(b.item) : ""
                    sub: b.item && !b.path.length && b.item.tooltipTitle !== title ? b.item.tooltipTitle : ""
                    onClicked: if (b.path.length) b.path = b.path.slice(0, -1); else b.item = null
                    Component { id: own; Face { of: b.item } }
                    Component { id: arrow; Ic { name: "arrow_back"; size: 24; color: Col.inkSc } }
                }
                LItem { visible: !b.path.length && !!b.item && !b.item.onlyMenu; press: true; icon: "open_in_new"; title: Tr.t("Abrir"); onClicked: { b.item.activate(); Ui.close(); } }
            }
            // cada tramo entre separadores es un grupo
            Repeater {
                model: { const o = [[]]; for (const e of b.rows) if (e.isSeparator) o.push([]); else o[o.length - 1].push(e); return o.filter(g => g.length); }
                LGroup {
                    id: g
                    required property var modelData
                    width: parent.width
                    topPadding: 5
                    Repeater {
                        model: g.modelData
                        LItem {
                            id: e
                            required property var modelData
                            readonly property int kind: modelData?.buttonType ?? 0
                            readonly property bool ticked: modelData?.checkState === Qt.Checked
                            implicitHeight: 46
                            enabled: modelData?.enabled ?? false
                            press: enabled
                            opacity: enabled ? 1 : 0.45
                            title: modelData?.text ?? ""
                            icon: kind === QsMenuButtonType.CheckBox ? (ticked ? "check_box" : "check_box_outline_blank") : kind === QsMenuButtonType.RadioButton ? (ticked ? "radio_button_checked" : "radio_button_unchecked") : ""
                            lead: !icon && modelData?.icon ? pic : null
                            Component { id: pic; Item { implicitWidth: 24; implicitHeight: 24; Image { anchors.centerIn: parent; width: 20; height: 20; source: e.modelData?.icon ?? ""; sourceSize: Qt.size(40, 40); asynchronous: true } } }
                            onClicked: if (modelData.hasChildren) b.path = [...b.path, modelData]; else { modelData.triggered(); Ui.close(); }
                            Ic { visible: e.modelData?.hasChildren ?? false; name: "chevron_right"; color: Col.soft; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }
                }
            }
        }
    }
}
