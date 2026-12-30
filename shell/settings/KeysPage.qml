import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.services
import qs.ui

// atajos: buscar, cambiar pulsando la combinación, quitar y restaurar
Page {
    id: pg
    property var host                   // la ventana, para que Hyprland deje pasar las teclas mientras se graba
    property string editing: ""
    property string heard: ""           // la combinación recién pulsada, a falta de resolver un choque
    property string why: ""
    property var clash: null
    FileView { id: file; path: Quickshell.shellPath("keys.json"); blockLoading: true }
    readonly property var base: JSON.parse(file.text())
    // los números de los espacios y el ratón van fijos: no están en la lista, pero ocupan su combinación
    readonly property var fixed: [].concat(...Array.from({ length: 10 }, (_, i) => [["SUPER + code:" + (i + 10), Tr.t("Ir al espacio %1", i + 1)], ["SUPER + SHIFT + code:" + (i + 10), Tr.t("Mandar la ventana al espacio %1", i + 1)]]))
    readonly property var rows: base.map(k => { const o = Cfg.d.keys[k.id]; return { id: k.id, name: Tr.lang === "en" ? k.en : k.es, group: k.group, own: k.keys, keys: o === undefined ? k.keys : o, changed: o !== undefined && o !== k.keys }; })
    readonly property var groups: [["apps", Tr.t("Apps")], ["shell", Tr.t("Escritorio")], ["windows", Tr.t("Ventanas")], ["spaces", Tr.t("Espacios")], ["capture", Tr.t("Capturas")], ["system", Tr.t("Sistema")], ["media", Tr.t("Sonido y brillo")]]
    readonly property string q: Apps.fold(fd.text.trim())
    readonly property var shown: q ? rows.filter(r => Apps.fold(r.name + " " + r.keys + " " + parts(r.keys).join(" ") + " " + parts(r.keys).join("+")).includes(q)) : rows
    readonly property bool any: rows.some(r => r.changed)

    readonly property var names: ({
        SUPER: "Super", CTRL: "Ctrl", ALT: "Alt", SHIFT: Tr.t("Mayús"), Left: "←", Right: "→", Up: "↑", Down: "↓", comma: ",", period: ".", minus: "-", plus: "+", slash: "/", backslash: "\\", semicolon: ";", apostrophe: "'", grave: "`", equal: "=",
        bracketleft: "[", bracketright: "]", less: "<", ntilde: "Ñ", ccedilla: "Ç", space: Tr.t("Espacio"), Tab: "Tab", Return: Tr.t("Intro"), Escape: "Esc", BackSpace: Tr.t("Retroceso"), Delete: Tr.t("Supr"), Insert: "Ins", Home: Tr.t("Inicio"), End: Tr.t("Fin"),
        Page_Up: Tr.t("Re Pág"), Page_Down: Tr.t("Av Pág"), Print: Tr.t("Impr Pant"), Menu: Tr.t("Menú"), Pause: Tr.t("Pausa"),
        XF86AudioRaiseVolume: Tr.t("Subir volumen"), XF86AudioLowerVolume: Tr.t("Bajar volumen"), XF86AudioMute: Tr.t("Silencio"), XF86AudioMicMute: Tr.t("Micrófono"), XF86AudioPlay: Tr.t("Reproducir"), XF86AudioNext: Tr.t("Siguiente"), XF86AudioPrev: Tr.t("Anterior"),
        XF86MonBrightnessUp: Tr.t("Más brillo"), XF86MonBrightnessDown: Tr.t("Menos brillo")
    })
    function digit(n) { return n >= 10 && n <= 19 ? String((n - 9) % 10) : Tr.t("Tecla %1", n); }
    function parts(c) { return c ? c.split(" + ").map(p => names[p] ?? (p.startsWith("code:") ? digit(+p.slice(5)) : p.replace(/^XF86/, ""))) : []; }

    // de una pulsación de Qt al nombre que entiende Hyprland
    readonly property var qt: ({
        [Qt.Key_Left]: "Left", [Qt.Key_Right]: "Right", [Qt.Key_Up]: "Up", [Qt.Key_Down]: "Down", [Qt.Key_Tab]: "Tab", [Qt.Key_Backtab]: "Tab", [Qt.Key_Return]: "Return", [Qt.Key_Enter]: "KP_Enter", [Qt.Key_Space]: "space", [Qt.Key_Escape]: "Escape",
        [Qt.Key_Backspace]: "BackSpace", [Qt.Key_Delete]: "Delete", [Qt.Key_Insert]: "Insert", [Qt.Key_Home]: "Home", [Qt.Key_End]: "End", [Qt.Key_PageUp]: "Page_Up", [Qt.Key_PageDown]: "Page_Down", [Qt.Key_Print]: "Print", [Qt.Key_Menu]: "Menu", [Qt.Key_Pause]: "Pause",
        [Qt.Key_VolumeUp]: "XF86AudioRaiseVolume", [Qt.Key_VolumeDown]: "XF86AudioLowerVolume", [Qt.Key_VolumeMute]: "XF86AudioMute", [Qt.Key_MicMute]: "XF86AudioMicMute", [Qt.Key_MediaPlay]: "XF86AudioPlay", [Qt.Key_MediaTogglePlayPause]: "XF86AudioPlay",
        [Qt.Key_MediaNext]: "XF86AudioNext", [Qt.Key_MediaPrevious]: "XF86AudioPrev", [Qt.Key_MonBrightnessUp]: "XF86MonBrightnessUp", [Qt.Key_MonBrightnessDown]: "XF86MonBrightnessDown", [Qt.Key_Calculator]: "XF86Calculator", [Qt.Key_LaunchMail]: "XF86Mail", [Qt.Key_HomePage]: "XF86HomePage"
    })
    readonly property var plain: ({
        [Qt.Key_Comma]: "comma", [Qt.Key_Period]: "period", [Qt.Key_Minus]: "minus", [Qt.Key_Plus]: "plus", [Qt.Key_Slash]: "slash", [Qt.Key_Backslash]: "backslash", [Qt.Key_Semicolon]: "semicolon", [Qt.Key_Apostrophe]: "apostrophe", [Qt.Key_QuoteLeft]: "grave",
        [Qt.Key_Equal]: "equal", [Qt.Key_BracketLeft]: "bracketleft", [Qt.Key_BracketRight]: "bracketright", [Qt.Key_Less]: "less", [Qt.Key_Ntilde]: "ntilde", [Qt.Key_Ccedilla]: "ccedilla"
    })
    readonly property var mods: [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_CapsLock, Qt.Key_NumLock, Qt.Key_unknown]
    function combo(e) {
        const m = [];
        if (e.modifiers & Qt.MetaModifier) m.push("SUPER");
        if (e.modifiers & Qt.ControlModifier) m.push("CTRL");
        if (e.modifiers & Qt.AltModifier) m.push("ALT");
        if (e.modifiers & Qt.ShiftModifier) m.push("SHIFT");
        const k = e.key, code = e.nativeScanCode;
        // lo que no es letra ni tecla con nombre va por código (los números también): con Mayús o en otro idioma da otro signo
        const key = k >= Qt.Key_A && k <= Qt.Key_Z ? String.fromCharCode(k) : k >= Qt.Key_F1 && k <= Qt.Key_F24 ? "F" + (k - Qt.Key_F1 + 1) : qt[k] ?? (e.modifiers & Qt.ShiftModifier ? undefined : plain[k]) ?? (code > 8 ? "code:" + code : "");
        return key ? [...m, key].join(" + ") : "";
    }
    function start(id) { editing = id; heard = ""; why = ""; clash = null; }
    function stop() { editing = ""; heard = ""; why = ""; clash = null; }
    function take(e) {
        e.accepted = true;
        if (mods.includes(e.key) || e.isAutoRepeat) return;
        const bare = !(e.modifiers & (Qt.MetaModifier | Qt.ControlModifier | Qt.AltModifier));
        if (bare && e.key === Qt.Key_Escape) return stop();
        if (bare && e.key === Qt.Key_Backspace) return save("");
        const c = combo(e);
        if (!c) { why = Tr.t("Esa tecla no se puede usar"); return; }
        // sin Super, Ctrl ni Alt solo valen las teclas que no escriben nada
        if (bare && !/^(SHIFT \+ )?(F\d+|Print|Pause|Menu|XF86\w+)$/.test(c)) { why = Tr.t("Añade Super, Ctrl o Alt: esa tecla sola la usan las apps"); clash = null; return; }
        heard = c;
        why = "";
        const other = rows.find(r => r.id !== editing && r.keys === c), fix = fixed.find(f => f[0] === c);
        if (fix) { heard = ""; why = Tr.t("%1 está reservado: %2", parts(c).join(" + "), fix[1]); clash = null; return; }
        clash = other ?? null;
        if (!clash) save(c);
    }
    function save(c) {
        const next = Object.assign({}, Cfg.d.keys), own = base.find(k => k.id === editing).keys;
        if (clash) next[clash.id] = "";
        if (c === own) delete next[editing]; else next[editing] = c;
        Cfg.set("keys", next);
        Act.hypr();
        stop();
    }
    // al devolver uno a su tecla, el que la tenga ahora la suelta
    function reset(r) {
        const next = Object.assign({}, Cfg.d.keys), other = rows.find(o => o.id !== r.id && o.keys === r.own);
        delete next[r.id];
        if (other) next[other.id] = "";
        Cfg.set("keys", next);
        Act.hypr();
    }
    ShortcutInhibitor { window: pg.host; enabled: pg.editing !== "" }

    Note { visible: !Act.ours; text: Tr.t("Hyprland usa tu propia configuración: esto se guarda, pero no se aplica hasta que uses la de Mosaiku.") }
    Row {
        width: parent.width; spacing: 8
        Field { id: fd; width: parent.width - (pg.any ? all.width + 8 : 0); implicitHeight: 46; icon: "search"; hint: Tr.t("Busca una acción o una tecla") }
        Btn { id: all; visible: pg.any; implicitHeight: 46; icon: "restart_alt"; text: pg.tight ? "" : Tr.t("Restaurar todos"); onClicked: { pg.stop(); Cfg.reset("keys"); Act.hypr(); } }
    }
    Tx { visible: !pg.shown.length; text: Tr.t("Ningún atajo coincide"); color: Col.soft; leftPadding: 4 }
    Repeater {
        model: pg.groups
        Column {
            id: g
            required property var modelData
            readonly property var mine: pg.shown.filter(r => r.group === modelData[0])
            visible: mine.length > 0
            width: parent.width
            spacing: 8
            Head { text: g.modelData[1] }
            LGroup {
                width: parent.width
                Repeater {
                    model: g.mine.map(r => r.id)
                    Opt {
                        id: r
                        required property string modelData
                        readonly property var k: pg.rows.find(o => o.id === modelData)
                        readonly property bool ed: pg.editing === modelData
                        title: k.name
                        min: 130
                        sub: !ed ? (k.changed ? Tr.t("Cambiado. De fábrica: %1", pg.parts(k.own).join(" + ")) : "") : pg.why ? pg.why : pg.clash ? Tr.t("%1 ya es «%2», que se quedaría sin atajo", pg.parts(pg.heard).join(" + "), pg.clash.name) : Tr.t("Pulsa la combinación. Retroceso la quita, Escape cancela")
                        color: ed && !Mat.on ? Col.sc : Col.high
                        Row {
                            visible: !r.ed
                            spacing: 4
                            anchors.verticalCenter: parent.verticalCenter
                            Repeater { model: pg.parts(r.k.keys); KeyCap { required property string modelData; text: modelData } }
                            Tx { visible: !r.k.keys; text: Tr.t("Sin atajo"); color: Col.soft; size: 14 }
                        }
                        IcBtn { visible: !r.ed && r.k.changed; size: 36; icon: "restart_alt"; tip: Tr.t("Volver al de fábrica"); onClicked: pg.reset(r.k) }
                        IcBtn { visible: !r.ed; size: 36; icon: "edit"; tip: Tr.t("Cambiar «%1»", r.k.name); onClicked: pg.start(r.modelData) }
                        Rectangle {
                            visible: r.ed
                            width: Math.max(120, ht.implicitWidth + 32); height: 40; radius: 14
                            color: Mat.on ? Col.top : Col.low
                            Dent { line: 2; ring: pg.why ? Col.e : Col.p }
                            border.width: 2; border.color: pg.why ? Col.e : Col.p
                            focus: r.ed
                            onVisibleChanged: if (visible) forceActiveFocus()
                            onActiveFocusChanged: if (!activeFocus && r.ed && !pg.clash) pg.stop()
                            Keys.onShortcutOverride: e => e.accepted = true
                            Keys.onPressed: e => pg.take(e)
                            Tx { id: ht; anchors.centerIn: parent; text: pg.heard ? pg.parts(pg.heard).join(" + ") : Tr.t("Escuchando…"); w: 600; size: 14 }
                        }
                        Btn { visible: r.ed && !!pg.clash; kind: "filled"; text: Tr.t("Usarlo aquí"); onClicked: pg.save(pg.heard) }
                        IcBtn { visible: r.ed; icon: "close"; tip: Tr.t("Cancelar"); onClicked: pg.stop() }
                    }
                }
            }
        }
    }
}
