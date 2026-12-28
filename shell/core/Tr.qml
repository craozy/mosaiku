pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// textos: el español va en el código, el inglés en en.json
Singleton {
    id: tr
    readonly property string want: (Env.isGreeter ? Col.j.lang : Cfg.d.lang) ?? "auto"
    readonly property string sys: Quickshell.env("LC_ALL") || Quickshell.env("LC_MESSAGES") || Quickshell.env("LANG") || ""
    readonly property string lang: want === "es" || want === "en" ? want : sys.startsWith("es") ? "es" : "en"
    readonly property var loc: Qt.locale(lang === "es" ? (sys.startsWith("es") ? sys.split(".")[0] : "es_ES") : (sys.startsWith("en") ? sys.split(".")[0] : "en_US"))
    readonly property var en: JSON.parse(file.text() || "{}")
    property var lost: ({})

    function t(s, ...v) {
        let o = s;
        if (lang === "en") { o = en[s] ?? s; if (en[s] === undefined && Quickshell.env("MOSAIKU_LOST")) lost[s] = 1; }
        v.forEach((x, i) => o = o.split("%" + (i + 1)).join(x));
        return o;
    }
    function date(d, f) { return loc.toString(d, f); }
    function cap(s) { return s.charAt(0).toUpperCase() + s.slice(1); }

    FileView {
        id: file
        path: Quickshell.shellPath("en.json")
        blockLoading: true
    }
}
