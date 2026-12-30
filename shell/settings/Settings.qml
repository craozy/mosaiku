import QtQuick
import Quickshell
import qs.core
import qs.services
import qs.ui

// la ventana de ajustes: existe solo mientras Ui.settings
Scope {
    LazyLoader {
        active: Ui.settings
        FloatingWindow {
            id: win
            title: "Mosaiku · " + Tr.t("Ajustes")
            implicitWidth: Math.min(1000, (screen?.width ?? 1200) - 40)
            implicitHeight: Math.min(760, (screen?.height ?? 900) - 192)      // centrada, sin tocar la barra ni el dock
            minimumSize: Qt.size(480, 340)
            color: Mat.paint("set", Col.mid)
            onClosed: Ui.settings = false
            // ya estaba abierta: se va a ella, esté en el espacio que esté
            Connections { target: Ui; function onSettingsAsked() { const w = Hypr.windows.find(w => w.title === win.title && /quickshell/i.test(w.class)); if (w) Hypr.focusWin(w.address); } }

            // las páginas por grupos: { id, icono, nombre, páginas: [id, icono, nombre, componente] }. Sin nombre de grupo van sueltas
            readonly property var groups: [
                { id: "aspecto", i: "palette", t: Tr.t("Aspecto"), p: [["look", "wallpaper", Tr.t("Fondo y colores"), look], ["style", "style", Tr.t("Estilo y fuentes"), style], ["sounds", "music_note", Tr.t("Sonidos"), sounds], ["profiles", "tune", Tr.t("Perfiles"), profiles]] },
                { id: "escritorio", i: "space_dashboard", t: Tr.t("Escritorio"), p: [["bar", "toolbar", Tr.t("Barra"), bar], ["dock", "dock_to_bottom", Tr.t("Dock"), dock], ["desktop", "widgets", Tr.t("Widgets"), desktop], ["launcher", "search", Tr.t("Lanzador"), launcher], ["notifs", "notifications", Tr.t("Notificaciones"), notifs]] },
                { id: "equipo", i: "devices", t: Tr.t("Dispositivos"), p: [["monitors", "desktop_windows", Tr.t("Monitores"), monitors], ["mouse", "mouse", Tr.t("Ratón y puntero"), mouse], ["input", "keyboard", Tr.t("Teclado y panel táctil"), input]] },
                { id: "apps", i: "apps", t: Tr.t("Apps y sesión"), p: [["system", "deployed_code", Tr.t("Apps y juegos"), system], ["webapps", "web_asset", Tr.t("Apps web"), webapps], ["terminal", "terminal", Tr.t("Terminal"), term], ["keys", "keyboard_command_key", Tr.t("Atajos"), keys], ["lock", "lock", Tr.t("Bloqueo y reposo"), lock]] },
                { id: "", p: [["about", "info", Tr.t("Acerca de"), about]] }
            ]
            readonly property var pages: [].concat(...groups.map(g => g.p))
            // los grupos abiertos se recuerdan; el de la página que se ve se abre solo, venga de donde venga
            property var open: Cfg.d.settings_open
            readonly property string here: groups.find(g => g.p.some(p => p[0] === page[0])).id
            onHereChanged: reveal()
            Component.onCompleted: reveal()
            function reveal() { if (here && !open.includes(here)) open = [...open, here]; }
            function fold(id) { open = open.includes(id) ? open.filter(g => g !== id) : [...open, id]; Cfg.set("settings_open", open); }
            readonly property var page: pages.find(p => p[0] === Ui.page) ?? pages[0]
            Component { id: look; LookPage {} }
            Component { id: style; StylePage {} }
            Component { id: bar; BarPage {} }
            Component { id: dock; DockPage {} }
            Component { id: desktop; DeskPage {} }
            Component { id: launcher; LauncherPage {} }
            Component { id: lock; LockPage {} }
            Component { id: notifs; NotifPage {} }
            Component { id: sounds; SoundsPage {} }
            Component { id: profiles; ProfilesPage {} }
            Component { id: webapps; WebAppsPage {} }
            Component { id: monitors; MonitorsPage {} }
            Component { id: input; InputPage {} }
            Component { id: mouse; MousePage {} }
            Component { id: term; TerminalPage {} }
            Component { id: keys; KeysPage { host: win } }
            Component { id: system; SystemPage {} }
            Component { id: about; AboutPage {} }
            Ask { args: ["ours"]; onGot: j => Act.ours = j }

            // lo que encuentra el buscador: página, fila (con su título exacto), otras palabras y pestaña de la barra
            readonly property var index: [
                ["look", Tr.t("Fondo de pantalla"), "wallpaper imagen"], ["look", Tr.t("Modo claro"), "oscuro dark light tema"], ["look", Tr.t("Estilo de color"), "expresiva suave esquema"], ["look", Tr.t("Imagen"), "dos tonos original"], ["look", Tr.t("Transición"), "mosaico fundido"], ["look", Tr.t("Colorear también las apps"), "kitty gtk qt terminal paleta"],
                ["style", Tr.t("Material"), "relieve relief plano brutal neobrutalismo 3d losa arcilla contorno"], ["style", Tr.t("Idioma"), "language español english"], ["style", Tr.t("Animaciones"), "movimiento motion"], ["style", Tr.t("Esquinas de las ventanas"), "redondeo radio"], ["style", Tr.t("Separación entre ventanas"), "hueco gap margen"], ["style", Tr.t("Fuente"), "letra tipografía font"], ["style", Tr.t("Iconos"), "llenos línea"],
                ["bar", Tr.t("Orden de los módulos"), "arrastrar grupos izquierda centro derecha", "order"], ["bar", Tr.t("Diseño de los módulos"), "animado estático", "mods"], ["bar", Tr.t("Forma de la barra"), "grupos zonas entera notch", "shape"], ["bar", Tr.t("Posición de la barra"), "arriba abajo", "shape"], ["bar", Tr.t("Segundos"), "reloj hora", "shape"],
                ["dock", Tr.t("Mostrar el dock"), ""], ["dock", Tr.t("Posición del dock"), "izquierda abajo derecha"], ["dock", Tr.t("Tamaño"), "dock iconos"], ["dock", Tr.t("Esconderse"), "ocultar dock"], ["dock", Tr.t("Ampliar al pasar"), "dock"], ["dock", Tr.t("Vista previa de ventanas"), "dock miniatura"], ["dock", Tr.t("Avisos sobre los iconos"), "dock insignia"],
                ["desktop", Tr.t("Widgets en el escritorio"), ""], ["desktop", Tr.t("Editar widgets"), ""], ["desktop", Tr.t("Ajustar a la cuadrícula"), ""], ["desktop", Tr.t("Ciudad"), "tiempo clima weather"],
                ["launcher", Tr.t("Dónde se abre el lanzador"), "posición"], ["launcher", Tr.t("Iconos de las apps"), "lanzador"], ["launcher", Tr.t("Primero lo que más usas"), "lanzador recientes"], ["launcher", Tr.t("Paquetes"), "lanzador apartados instalar pacman"], ["launcher", Tr.t("Incluir AUR"), "paquetes paru"], ["launcher", Tr.t("Portapapeles"), "lanzador apartados"], ["launcher", Tr.t("Emoji"), "lanzador apartados"],
                ["lock", Tr.t("Bloquear tras"), "reposo inactividad"], ["lock", Tr.t("Apagar las pantallas tras"), "reposo energía"], ["lock", Tr.t("Música en el bloqueo"), ""], ["lock", Tr.t("Ver la pantalla de bloqueo"), ""], ["lock", Tr.t("Sesión lista al encender"), "arranque login acceso contraseña negro"],
                ["notifs", Tr.t("Dónde aparecen los avisos"), "notificaciones posición"], ["notifs", Tr.t("Avisos desde el notch"), "notificaciones posición barra"], ["notifs", Tr.t("No molestar"), "silencio"], ["notifs", Tr.t("Esperar mientras juegas"), ""], ["notifs", Tr.t("Cuánto se quedan"), "duración segundos"],
                ["sounds", Tr.t("Sonidos de la interfaz"), "asmr silencio apagar cerámica madera papel agua material"], ["sounds", Tr.t("Volumen de los sonidos"), "asmr"], ["sounds", Tr.t("Avisos"), "sonido notificaciones"], ["sounds", Tr.t("Botones y teclas"), "sonido clic"], ["sounds", Tr.t("Entrar y bloquear"), "sonido inicio"],
                ["monitors", Tr.t("Resolución"), "pantalla monitor"], ["monitors", Tr.t("Frecuencia"), "hz hercios"], ["monitors", Tr.t("Escala"), "tamaño dpi"], ["monitors", Tr.t("Girar"), "rotar vertical"], ["monitors", Tr.t("HDR"), "color brillo"], ["monitors", Tr.t("Refresco variable (VRR)"), "freesync gsync"],
                ["input", Tr.t("Distribución del teclado"), "idioma layout español"], ["input", Tr.t("La tecla Bloq Mayús"), "caps escape"], ["input", Tr.t("Espera antes de repetir"), "teclado"], ["input", Tr.t("Velocidad al repetir"), "teclado"], ["mouse", Tr.t("Tamaño del puntero"), "cursor flecha estilo tema bibata"], ["mouse", Tr.t("Velocidad del puntero"), "ratón sensibilidad"], ["mouse", Tr.t("Aceleración"), "ratón"], ["mouse", Tr.t("Activar la ventana al pasar por encima"), "foco focus"], ["mouse", Tr.t("Velocidad de la rueda"), "scroll ratón"], ["mouse", Tr.t("Desplazamiento natural"), "rueda scroll"], ["mouse", Tr.t("Para zurdos"), "ratón"], ["mouse", Tr.t("Pegar con el botón central"), "ratón"], ["mouse", Tr.t("Mientras escribes"), "esconder puntero cursor"], ["input", Tr.t("Tocar para hacer clic"), "panel táctil touchpad"],
                ["terminal", Tr.t("Fuente de la terminal"), "letra tipografía kitty font prompt zsh"], ["terminal", Tr.t("Tamaño de la letra"), "terminal kitty"], ["terminal", Tr.t("Conseguir más fuentes"), "terminal"], ["terminal", Tr.t("Margen"), "terminal kitty"], ["terminal", Tr.t("Opacidad"), "terminal kitty transparencia"], ["terminal", Tr.t("Cursor"), "terminal kitty bloque barra"], ["terminal", Tr.t("Estela del cursor"), "terminal kitty"],
                ["keys", Tr.t("Cambiar un atajo"), "teclas combinación"],
                ["system", Tr.t("Navegador"), "app predeterminada"], ["system", Tr.t("Terminal"), "app predeterminada"], ["system", Tr.t("Archivos"), "app predeterminada"], ["system", Tr.t("Modo juego automático"), "game"], ["system", Tr.t("Modo juego ahora"), "game"], ["system", Tr.t("Limpiar mi voz"), "ruido micrófono"], ["system", Tr.t("Efectos de cámara"), "desenfocar webcam obs"],
                ["webapps", Tr.t("Dirección"), "web app aplicación página zen navegador pwa crear"], ["webapps", Tr.t("Tus apps web"), "quitar whatsapp gmail youtube"],
                ["profiles", Tr.t("Perfil nuevo"), "perfiles trabajo noche horario hora automático"],
                ["about", Tr.t("Versión"), "novedades actualizar"], ["about", Tr.t("Avisar de versiones nuevas"), "actualizar update"], ["about", Tr.t("Exportar tus ajustes"), "compartir copia guardar otro equipo"], ["about", Tr.t("Importar"), "compartir ajustes otro equipo"], ["about", Tr.t("Guía de inicio"), ""], ["about", Tr.t("Volver a la configuración anterior"), "restaurar desinstalar"]
            ]
            readonly property string q: Apps.fold(find.text.trim())
            readonly property var hits: q ? index.filter(i => q.split(/\s+/).every(w => Apps.fold(i[1] + " " + i[2] + " " + title_(i[0])).includes(w))) : []
            function title_(p) { return pages.find(o => o[0] === p)[2]; }
            function go(p) { Ui.page = p; wide = false; }
            function visit(h) { if (h[3]) Ui.barTab = h[3]; go(h[0]); find.text = ""; Act.seek = h[1]; }

            readonly property bool slim: width < 700        // el riel, solo iconos
            property bool wide: false                       // riel abierto por encima en estrecho
            readonly property bool full: !slim || wide

            FocusScope {
                id: root
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: { if (find.text) find.text = ""; else if (win.wide) win.wide = false; else Ui.settings = false; }
                Keys.onPressed: e => { if (e.key === Qt.Key_F && e.modifiers & Qt.ControlModifier) { win.wide = win.slim; find.grab(); e.accepted = true; } }

                // ---- página
                Item {
                    anchors { fill: parent; leftMargin: win.slim ? 68 : 236 }
                    Row {
                        id: hd
                        x: win.width - parent.anchors.leftMargin < 560 ? 14 : 24; y: 18; height: 48
                        Tx { height: parent.height; width: pn.width - hd.x * 2 - 40; text: win.page[2]; size: 30; w: 700; font.letterSpacing: -0.3 }
                        IcBtn { anchors.verticalCenter: parent.verticalCenter; icon: "close"; tip: Tr.t("Cerrar"); onClicked: Ui.settings = false }
                    }
                    Item {
                        id: pn
                        anchors { fill: parent; topMargin: 72 }
                        Note { id: bad; visible: Cfg.broken; x: hd.x; width: parent.width - 2 * x; bad: true; icon: "error"; text: Tr.t("settings.json está mal escrito: se usan los últimos valores buenos, y el próximo cambio lo reescribe.") }
                        Loader {
                            id: ld
                            anchors { fill: parent; topMargin: bad.visible ? bad.height + 10 : 0 }
                            sourceComponent: win.page[3]
                            onLoaded: { up.y = 26; up.restart_(); }
                            transform: Translate { id: up; function restart_() { if (Mo.off) y = 0; else rise.restart(); } }
                            AMed { id: rise; target: up; property: "y"; to: 0 }
                        }
                    }
                }
                MouseArea { anchors.fill: parent; visible: win.slim && win.wide; onPressed: win.wide = false; Rectangle { anchors.fill: parent; color: "black"; opacity: 0.4 } }

                // ---- riel
                Rectangle {
                    width: win.full ? 236 : 68
                    height: parent.height
                    color: Mat.raw ? Mat.paint("side", Col.high) : Mat.on ? Col.high : Col.low
                    Rectangle { visible: Mat.on; anchors.right: parent.right; z: 1; width: Mat.raw ? 3 : 1.5; height: parent.height; color: Mat.raw ? Mat.rim : Mat.shade(Col.high) }
                    Behavior on width { AMed {} }
                    clip: true
                    IcBtn { visible: !win.full; x: 14; y: 18; icon: "search"; tip: Tr.t("Buscar"); onClicked: { win.wide = true; find.grab(); } }
                    Field {
                        id: find
                        visible: win.full
                        x: 12; y: 16; width: 212; implicitHeight: 44
                        icon: "search"; hint: Tr.t("Buscar")
                        onAccepted: if (win.hits.length) win.visit(win.hits[0])
                        input.font.pixelSize: 15
                        Keys.onDownPressed: nextItemInFocusChain(true).nextItemInFocusChain(true)?.forceActiveFocus()
                    }
                    Flickable {
                        id: fl
                        anchors { fill: parent; topMargin: 70 }
                        contentHeight: col.height + 16
                        // la página abierta, a la vista; espera a que su grupo acabe de desplegarse
                        property Item goal: null
                        function aim(item) { goal = item; settle.restart(); }
                        Timer {
                            id: settle
                            interval: Mo.off ? 30 : 450
                            onTriggered: {
                                if (!fl.goal) return;
                                const y = fl.goal.mapToItem(col, 0, 0).y, top = Math.max(0, fl.contentHeight - fl.height);
                                const to = y < fl.contentY ? y - 8 : y + fl.goal.height > fl.contentY + fl.height ? y + fl.goal.height + 12 - fl.height : fl.contentY;
                                slideTo.to = Math.max(0, Math.min(top, to));
                                slideTo.restart();
                            }
                        }
                        NumberAnimation { id: slideTo; target: fl; property: "contentY"; duration: Mo.off ? 0 : 260; easing.type: Easing.OutCubic }
                        boundsBehavior: Flickable.StopAtBounds
                        clip: true
                        Column {
                            id: col
                            x: win.full ? 12 : 10; width: win.full ? 212 : 48
                            spacing: 2
                            Repeater {
                                model: win.q ? [] : win.groups
                                Column {
                                    id: gr
                                    required property var modelData
                                    required property int index
                                    readonly property bool open: !modelData.id || !win.full || win.open.includes(modelData.id)
                                    readonly property bool mine: modelData.p.some(p => p[0] === win.page[0])
                                    width: parent.width
                                    // solo iconos: sin títulos, una raya entre grupos
                                    Item { visible: !win.full && gr.index > 0; width: parent.width; height: 13; Rectangle { anchors.centerIn: parent; width: 24; height: 2; radius: 1; color: Col.thin } }
                                    Nav {
                                        visible: win.full && !!gr.modelData.id
                                        icon: gr.modelData.i ?? ""; text: gr.modelData.t ?? ""
                                        sub: gr.mine && !gr.open ? win.page[2] : ""
                                        lit: gr.mine && !gr.open
                                        fold: true; unfolded: gr.open
                                        onClicked: win.fold(gr.modelData.id)
                                    }
                                    Item {
                                        id: box
                                        width: parent.width
                                        height: gr.open ? kids.height : 0
                                        visible: height > 0
                                        clip: true
                                        property bool born: false
                                        Component.onCompleted: born = true
                                        Behavior on height { enabled: box.born && win.full; AMed {} }
                                        Column {
                                            id: kids
                                            readonly property real inset: win.full && gr.modelData.id ? 14 : 0
                                            x: inset; width: parent.width - inset
                                            topPadding: 2; bottomPadding: gr.modelData.id && win.full ? 6 : 0
                                            spacing: 2
                                            Repeater { model: gr.modelData.p; Nav { required property var modelData; icon: modelData[1]; text: modelData[2]; on: win.page[0] === modelData[0]; onClicked: win.go(modelData[0]) } }
                                        }
                                    }
                                }
                            }
                            Repeater { model: win.hits; Nav { required property var modelData; icon: win.pages.find(p => p[0] === modelData[0])[1]; text: modelData[1]; sub: win.title_(modelData[0]); onClicked: win.visit(modelData) } }
                            Tx { visible: win.q !== "" && !win.hits.length; width: parent.width; wrapMode: Text.WordWrap; x: 8; color: Col.soft; text: Tr.t("Nada con ese nombre") }
                        }
                    }
                }
                component Nav: Rectangle {
                    id: n
                    property string icon
                    property string text
                    property string sub
                    property bool on: false
                    property bool fold: false           // el título de un grupo: abre y cierra
                    property bool unfolded: false
                    property bool lit: false            // cerrado, pero con la página que se ve dentro
                    signal clicked()
                    onOnChanged: if (on) fl.aim(n)
                    Component.onCompleted: if (on) fl.aim(n)
                    Component.onDestruction: if (fl.goal === n) fl.goal = null
                    width: parent?.width ?? 0; height: sub ? 54 : 44
                    readonly property color ink: Mat.raw ? Mat.paper : Mat.on ? Col.inkP : Col.inkSc
                    radius: Mat.raw ? 22 : Mat.on ? 13 : on ? 22 : 16
                    Relief { on: n.on && !Mat.raw }
                    color: on ? (Mat.raw ? Mat.ink : Mat.on ? Col.p : Col.sc) : lit ? Col.high : "transparent"
                    Behavior on color { ATint {} }
                    Behavior on radius { AFast {} }
                    activeFocusOnTab: true
                    Accessible.role: fold ? Accessible.Button : Accessible.PageTab
                    Accessible.name: text
                    Accessible.checked: fold ? unfolded : on
                    Keys.onRightPressed: e => { if (fold && !unfolded) clicked(); else e.accepted = false; }
                    Keys.onLeftPressed: e => { if (fold && unfolded) clicked(); else e.accepted = false; }
                    Keys.onReturnPressed: clicked()
                    Keys.onSpacePressed: clicked()
                    Keys.onDownPressed: nextItemInFocusChain(true)?.forceActiveFocus()
                    Keys.onUpPressed: nextItemInFocusChain(false)?.forceActiveFocus()
                    Rectangle { anchors.fill: parent; radius: parent.radius; color: Col.on; opacity: na.containsMouse && !n.on ? 0.07 : 0 }
                    Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 3; border.color: Col.t; visible: n.activeFocus }
                    Ic { visible: n.fold; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } name: "expand_more"; size: 20; color: Col.soft; rotation: n.unfolded ? 180 : 0; Behavior on rotation { AMed {} } }
                    Ic { x: 13; name: n.icon; color: n.on ? n.ink : n.fold ? Col.pi : Col.soft; anchors.verticalCenter: parent.verticalCenter }
                    Column {
                        visible: win.full
                        x: 47; width: parent.width - 55 - (n.fold ? 24 : 0)
                        anchors.verticalCenter: parent.verticalCenter
                        Tx { width: parent.width; text: n.text; w: n.fold ? 700 : 600; size: n.sub ? 14 : 15; color: n.on ? n.ink : Col.on }
                        Tx { visible: n.sub !== ""; width: parent.width; text: n.sub; size: 12; color: Col.soft }
                    }
                    MouseArea { id: na; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: n.clicked() }
                }
                // las listas desplegables, por encima de todo
                Loader { anchors.fill: parent; active: Act.menu !== null; focus: active; sourceComponent: PickList {} }
            }
            Component.onDestruction: Act.menu = null
        }
    }
}
