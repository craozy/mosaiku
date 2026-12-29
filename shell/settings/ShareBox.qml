import QtQuick
import Quickshell.Io
import qs.core
import qs.ui
import qs.services

// llevarse los ajustes: exportar a un archivo e importar otro, viendo antes qué trae
Column {
    id: b
    property bool picking: false
    property var files: []
    property bool canUndo: false
    property var seen: null             // el archivo que se está mirando: { file, parts, wall, version }
    property string said: ""
    property bool bad: false
    property string last: ""            // el exportado
    readonly property var names: ({ look: Tr.t("aspecto"), bar: Tr.t("barra, dock y lanzador"), sounds: Tr.t("sonidos"), desk: Tr.t("widgets"), term: Tr.t("terminal"), keys: Tr.t("atajos"), lock: Tr.t("reposo"), profiles: Tr.t("perfiles") })
    function tell(t, e) { said = t; bad = !!e; }
    function run(...a) { if (!job.running) { said = ""; job.what = a[0] + (a[1]?.startsWith("--") ? a[1] : ""); job.exec([Env.bin, ...a]); } }
    spacing: 8
    Component.onCompleted: run("import", "--list")
    Process {
        id: job
        property string what
        stdout: StdioCollector {
            onStreamFinished: {
                let j = null;
                try { j = JSON.parse(text.trim().split("\n").pop()); } catch (e) { j = { error: Tr.t("No se pudo hacer") }; }
                if (j.error) return b.tell(j.error, true);
                if (j.files) { b.files = j.files; b.canUndo = j.undo; }
                else if (job.what === "export") { b.last = j.file; b.tell(Tr.t("Guardado en %1", j.file.replace(Env.home, "~")) + (j.left.length ? ". " + Tr.t("Sin estos fondos, que pesan demasiado o ya no están: %1", j.left.join(", ")) : "")); }
                else if (job.what === "import--look") b.seen = j;
                else { b.seen = null; b.picking = false; b.canUndo = !j.undone; b.tell(j.undone ? Tr.t("Todo vuelve a estar como antes de importar") : Tr.t("Listo. Si no te convence, puedes deshacerlo")); }
            }
        }
    }
    LGroup {
        width: parent.width
        Opt {
            title: Tr.t("Exportar tus ajustes")
            sub: Tr.t("Un archivo con el aspecto, la barra, los widgets, los atajos, los perfiles y sus fondos. Sin tus monitores, apps, ciudad ni notas")
            Btn { visible: b.last !== ""; kind: "text"; text: Tr.t("Ver carpeta"); onClicked: Env.launch("xdg-open '" + b.last.replace(/\/[^/]*$/, "").replace(/'/g, "'\\''") + "'") }
            Btn { text: Tr.t("Exportar"); icon: "upload"; enabled: !job.running; onClicked: b.run("export") }
        }
        Opt {
            title: Tr.t("Importar")
            sub: Tr.t("De otro equipo o de otra persona. Antes de cambiar nada verás qué trae")
            Btn { visible: b.canUndo; kind: "text"; icon: "undo"; text: Tr.t("Deshacer"); enabled: !job.running; onClicked: b.run("import", "--undo") }
            Btn { text: b.picking ? Tr.t("Cerrar") : Tr.t("Importar"); icon: b.picking ? "close" : "download"; onClicked: { b.picking = !b.picking; b.seen = null; if (b.picking) b.run("import", "--list"); } }
        }
        Opt {
            id: where
            visible: b.picking && !b.seen
            title: Tr.t("Elige el archivo")
            sub: b.files.length ? "" : Tr.t("No hay ninguno en Descargas ni en Documentos: escribe dónde está")
            Field { id: path; implicitHeight: 44; width: where.roomy ? 300 : where.inner; icon: "folder"; hint: "~/…/estilo.mosaiku"; onAccepted: if (text.trim()) b.run("import", "--look", text.trim()); IcBtn { size: 34; on: true; icon: "check"; visible: path.text.trim() !== ""; tip: Tr.t("Abrir"); onClicked: path.accepted() } }
        }
        Repeater {
            model: b.picking && !b.seen ? b.files : []
            Opt { required property string modelData; icon: "description"; title: modelData.split("/").pop(); sub: modelData.replace(/\/[^/]*$/, "").replace(Env.home, "~"); Btn { text: Tr.t("Abrir"); enabled: !job.running; onClicked: b.run("import", "--look", modelData) } }
        }
        Opt {
            visible: b.picking && !!b.seen
            icon: "description"
            title: b.seen?.file.split("/").pop() ?? ""
            sub: Tr.t("Trae: %1", [...(b.seen?.wall ? [Tr.t("fondo")] : []), ...(b.seen?.parts ?? []).map(p => b.names[p])].join(", ")) + (b.seen?.version ? ". Mosaiku " + b.seen.version : "")
            Btn { kind: "text"; text: Tr.t("Cancelar"); onClicked: b.seen = null }
            Btn { kind: "filled"; text: job.running ? Tr.t("Aplicando…") : Tr.t("Aplicar"); enabled: !job.running; onClicked: b.run("import", b.seen.file) }
        }
    }
    Note { visible: b.said !== ""; width: parent.width; bad: b.bad; icon: b.bad ? "error" : "check_circle"; text: b.said }
}
