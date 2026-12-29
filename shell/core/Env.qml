pragma Singleton
import QtQuick
import Quickshell

// de dónde salen los datos: la interfaz lee los de la persona; la pantalla de acceso, los que se le dejaron en su carpeta
Singleton {
    readonly property string greeter: Quickshell.env("MOSAIKU_GREETER") ?? ""
    readonly property bool isGreeter: greeter !== ""
    readonly property bool preview: Quickshell.env("MOSAIKU_PREVIEW") === "1"
    readonly property bool boot: Quickshell.env("MOSAIKU_BOOT") === "1"        // el bloqueo con el que nace la sesión al encender
    readonly property bool intro: Quickshell.env("MOSAIKU_INTRO") === "1"      // recién entrado: el escritorio se descubre
    readonly property bool fresh: (Quickshell.env("MOSAIKU_INTRO") ?? "") !== ""   // la sesión acaba de empezar, quizá aún detrás del bloqueo
    readonly property string home: Quickshell.env("HOME")
    readonly property string conf: home + "/.config/mosaiku"
    readonly property string state: home + "/.local/state/mosaiku"
    readonly property string cache: home + "/.cache/mosaiku"
    readonly property string data: home + "/.local/share/mosaiku"
    readonly property string bin: home + "/.local/bin/mosaiku"
    readonly property string user: Quickshell.env("USER") || "?"

    // una orden de mosaiku, suelta
    function run(...args) { Quickshell.execDetached([bin, ...args.map(String)]); }
    // una orden cualquiera de la persona (apps): por mosaiku, que limpia el entorno
    function launch(cmd) { Quickshell.execDetached([bin, "launch", cmd]); }
}
