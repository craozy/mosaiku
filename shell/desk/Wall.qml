pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// el fondo puesto: `source` es el archivo de la persona e `image` el que se ve (original o a dos tonos)
Singleton {
    id: w
    property string source: ""
    property string image: ""
    property string intro: ""           // el vídeo que acaba en este fondo, o la receta de uno hecho aquí; se ve una vez al entrar y al elegirlo
    readonly property bool made: /\.json$/i.test(intro)
    readonly property var recipe: { if (!made) return {}; try { return Object.assign(JSON.parse(book.text()), scenes.includes(JSON.parse(book.text()).style) ? {} : { shader: intro.replace(/json$/i, "qsb") }); } catch (e) { return {}; } }
    readonly property var scenes: ["teselas", "dunas", "cintas", "ciudad", "aurora", "mar", "bosque", "losas", "lomas", "rieles", "azulejos", "rayos", "ondas"]     // las nuestras; las demás llevan su dibujo al lado
    readonly property bool alive: made && recipe.live === true          // sigue moviéndose después de montarse
    FileView { id: book; path: w.made ? w.intro : ""; blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload() }
    property bool held: Env.fresh       // al empezar la sesión espera, en su primer fotograma, a que se vea el escritorio
    function release() { held = false; }
    property bool shown: false          // ya se ve en alguna pantalla
    readonly property string url: image ? "file://" + image.split("/").map(encodeURIComponent).join("/") : ""
    readonly property bool moving: live.test(source)
    readonly property var live: /\.(gif|mp4|webm|mkv|mov)$/i
    function take() { try { const j = JSON.parse(file.text()); if (j.image) { source = j.source ?? ""; intro = j.intro ?? ""; image = j.image; } } catch (e) {} }
    Component.onCompleted: take()
    FileView {
        id: file
        path: Env.state + "/wall.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: w.take()
    }
}
