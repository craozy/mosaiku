import QtQuick
import qs.core
import qs.ui
import qs.services

// paquetes con versión nueva
Layer {
    name: "updates"
    place: "at"
    color: Col.mid
    pad: 12
    content: Component {
        PopBody {
            id: b
            wide: 388
            title: Tr.t("Actualizaciones")
            // los que caben sin que el botón se vaya de la vista
            readonly property int most: Math.max(3, Math.min(14, Math.floor(((Window.window?.height ?? 1000) - 260) / 57)))
            tools: IcBtn { icon: "refresh"; tip: Tr.t("Buscar otra vez"); enabled: !Extra.checking; onClicked: Extra.check() }
            Component.onCompleted: Extra.updWatch++
            Component.onDestruction: Extra.updWatch--
            // con el ayudante de AUR si lo hay, en la terminal elegida o en la primera que se encuentre
            function go() {
                Apps.inTerm("u='sudo pacman -Syu'; for a in paru yay; do command -v $a >/dev/null && u=\"$a -Syu\" && break; done; $u; echo; printf '%s ' '" + Tr.t("Pulsa Intro para cerrar") + "'; read _");
                Ui.close();
            }
            LGroup {
                width: parent.width
                LItem { visible: Extra.fresh !== ""; icon: "auto_awesome"; title: "Mosaiku " + Extra.fresh; sub: Tr.t("Versión nueva"); Btn { implicitHeight: 34; pad: 14; kind: "filled"; text: Tr.t("Actualizar"); onClicked: { Env.run("term", "upgrade"); Ui.close(); } } }
                LItem { visible: Extra.updates.length === 0 && Extra.fresh === "" || Extra.checking; icon: Extra.checking ? "sync" : "check_circle"; title: Extra.checking ? Tr.t("Buscando…") : Tr.t("Todo está al día") }
                Repeater { model: Extra.updates.slice(0, b.most); LItem { required property string modelData; icon: "deployed_code"; title: modelData } }
                LItem { visible: Extra.updates.length > b.most; icon: "more_horiz"; title: Tr.t("y %1 más", Extra.updates.length - b.most) }
            }
            Btn { visible: Extra.updates.length > 0; width: parent.width; kind: "filled"; text: Tr.t("Actualizar en la terminal"); onClicked: b.go() }
        }
    }
}
