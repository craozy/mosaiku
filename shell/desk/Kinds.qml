pragma Singleton
import QtQuick
import Quickshell
import qs.core

// los 22 widgets: k tipo, n nombre, i icono, w ancho, bare sin tarjeta, opts lo que se escribe en el modo edición.
// opts: { f: clave en el widget, cfg: o ajuste general, hint, seg: opciones }
Singleton {
    readonly property var all: [
        { k: "clock", n: Tr.t("Reloj"), i: "schedule", w: 330, bare: true },
        { k: "blobclock", n: Tr.t("Reloj de figura"), i: "nest_clock_farsight_analog", w: 190, bare: true },
        { k: "calendar", n: Tr.t("Calendario"), i: "calendar_month", w: 320 },
        { k: "weather", n: Tr.t("Tiempo"), i: "partly_cloudy_day", w: 330, opts: [{ cfg: "weather.city", hint: Tr.t("Ciudad") }] },
        { k: "media", n: Tr.t("Reproductor"), i: "music_note", w: 330 },
        { k: "stats", n: Tr.t("Sistema"), i: "memory", w: 320 },
        { k: "cava", n: Tr.t("Visualizador"), i: "graphic_eq", w: 330 },
        { k: "batteries", n: Tr.t("Baterías"), i: "battery_5_bar", w: 260 },
        { k: "note", n: Tr.t("Notas"), i: "sticky_note_2", w: 280, opts: [{ f: "m", seg: [{ v: "tasks", t: Tr.t("Tareas") }, { v: "text", t: Tr.t("Texto") }] }] },
        { k: "lyrics", n: Tr.t("Letras"), i: "lyrics", w: 330 },
        { k: "disc", n: Tr.t("Vinilo"), i: "album", w: 190 },
        { k: "photo", n: Tr.t("Foto"), i: "photo_library", w: 300, bare: true, opts: [{ f: "file", hint: Tr.t("Imagen o carpeta") }] },
        { k: "discord", n: Tr.t("Mensajes"), i: "chat", w: 280 },
        { k: "countdown", n: Tr.t("Cuenta atrás"), i: "hourglass_bottom", w: 290, opts: [{ f: "day", hint: "2027-06-21" }, { f: "t", hint: Tr.t("Para qué") }] },
        { k: "quote", n: Tr.t("Cita"), i: "format_quote", w: 300, opts: [{ f: "t", hint: Tr.t("Frase") }, { f: "who", hint: Tr.t("De quién") }] },
        { k: "text", n: Tr.t("Texto"), i: "title", w: 0, bare: true, opts: [{ f: "t", hint: Tr.t("Tu texto") }] },
        { k: "guestbook", n: Tr.t("Libro de visitas"), i: "draw", w: 300 },
        { k: "activity", n: Tr.t("Actividad"), i: "view_module", w: 520 },
        { k: "pass", n: Tr.t("Contraseña"), i: "password", w: 0, bare: true },
        { k: "avatar", n: Tr.t("Avatar"), i: "account_circle", w: 170 },
        { k: "date", n: Tr.t("Fecha"), i: "today", w: 0, bare: true },
        { k: "hint", n: Tr.t("Aviso"), i: "keyboard", w: 0, bare: true, opts: [{ f: "t", hint: Tr.t("Tu texto") }] }
    ]
    readonly property var by: { const o = {}; for (const x of all) o[x.k] = x; return o; }
}
