pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// los roles de color de Material 3, tal como los deja «mosaiku theme»; cambian fundiéndose
Singleton {
    id: col
    property var j: ({})
    property int rev: 0
    readonly property bool light: j.light === true

    // la primera vez no se funde: desde los de fábrica se vería un destello
    component Fade: Behavior { enabled: col.rev > 0; ColorAnimation { duration: Mo.off ? 0 : 420; easing.type: Easing.OutCubic } }
    property color p: j.primary ?? "#b9c3ff";                       Fade on p {}
    readonly property bool brutal: j.material === "brutal"         // aquí los colores son fondo, y se escribe siempre con tinta
    property color pi: brutal ? on : j.primary_ink ?? p                          // el acento para escribir con él sobre el fondo
    property color inkP: j.on_primary ?? "#0a1c70";                  Fade on inkP {}
    property color pc: j.primary_container ?? "#2b3a86";            Fade on pc {}
    property color inkPc: j.on_primary_container ?? "#dde1ff";       Fade on inkPc {}
    property color s: j.secondary ?? "#c3c5dd";                     Fade on s {}
    property color inkSec: j.on_secondary ?? "#2c2f42";              Fade on inkSec {}
    property color sc: j.secondary_container ?? "#434659";          Fade on sc {}
    property color inkSc: j.on_secondary_container ?? "#dfe1f9";     Fade on inkSc {}
    property color t: j.tertiary ?? "#ffb68e";                      Fade on t {}
    property color ti: brutal ? on : j.tertiary_ink ?? t
    property color inkT: j.on_tertiary ?? "#532200";                 Fade on inkT {}
    property color tc: j.tertiary_container ?? "#763300";           Fade on tc {}
    property color inkTc: j.on_tertiary_container ?? "#ffdbca";      Fade on inkTc {}
    property color e: j.error ?? "#ffb4ab";                         Fade on e {}
    property color inkE: j.on_error ?? "#690005";                    Fade on inkE {}
    property color ec: j.error_container ?? "#93000a";              Fade on ec {}
    property color inkEc: j.on_error_container ?? "#ffdad6";         Fade on inkEc {}
    property color bg: j.surface ?? "#12131a";                      Fade on bg {}
    property color low: j.surface_container_low ?? "#1a1b23";       Fade on low {}
    property color mid: j.surface_container ?? "#1e1f27";           Fade on mid {}
    property color high: j.surface_container_high ?? "#292932";     Fade on high {}
    property color top: j.surface_container_highest ?? "#33343d";   Fade on top {}
    property color on: j.on_surface ?? "#e3e1ec";                   Fade on on {}
    property color soft: j.on_surface_variant ?? "#c6c5d0";         Fade on soft {}
    property color line: j.outline ?? "#90909a";                    Fade on line {}
    property color thin: j.outline_variant ?? "#46464f";            Fade on thin {}

    function a(c, v) { return Qt.rgba(c.r, c.g, c.b, v); }

    function take() { try { const n = JSON.parse(file.text()); if (n.primary) { j = n; rev++; } } catch (e) {} }
    Component.onCompleted: take()
    FileView {
        id: file
        path: Env.isGreeter ? Env.greeter + "/theme/colors.json" : Env.state + "/colors.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: col.take()
    }
}
