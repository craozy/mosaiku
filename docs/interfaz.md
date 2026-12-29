# Interfaz: cómo está hecha y qué falta por escribir

QML para Quickshell 0.3.2 / Qt 6.12. Carpetas: `core` (singletons), `ui` (controles), `services` (datos), `bar`, `panels`, `desk`, `settings`, `lock`.
`import qs.core` / `qs.ui` / `qs.services`. Solo Quickshell, Qt y lo que instala Mosaiku; nada de red salvo por `mosaiku …`.

## core
- `Cfg.d.<ruta>` lee, `Cfg.set("bar.pos","top")` guarda, `Cfg.reset(ruta)`. Claves y valores: `shell/defaults.json`.
- `Col`: p/inkP, pc/inkPc, s/inkSec, sc/inkSc, t/inkT, tc/inkTc, e/inkE, ec/inkEc, bg, low, mid, high, top, on, soft, line, thin; `Col.a(c, alfa)`.
- `Mo`: muelles; animaciones listas `AFast`, `AMed`, `ASlow` (espacio), `AFade` (opacidad), `ATint` (color). `Mo.off` = sin movimiento.
- `Sh.of(nombre)`, `Sh.order`. `Tr.t("texto en español %1", x)`, `Tr.date(fecha, formato)`, `Tr.cap`. TODO texto visible pasa por `Tr.t`.
- `Ui`: `open` (la capa abierta: launcher, panel, notifs, calendar, timer, media, battery, activity, privacy, updates, tray, barmenu, deskmenu, wall, clip, capture, overview, guide, news…), `screen`, `at`, `arg`, `tab`, `page`, `barTab`, `query`, `edit`, `settings`; `show/toggle/close/goSettings`.
- `Snd.play("aviso")`: un sonido de la interfaz, si su grupo está encendido (`sounds` en `defaults.json`). `Sw` y `Field` ya suenan solos.
- `Env`: rutas, `Env.run("vol", …)` = `mosaiku vol …`, `Env.launch(cmd)`.

## ui
Tx, Ic, MShape, ShapeImage, Btn, IcBtn, Seg, Sw, Slid, Field, LGroup + LItem, Chip, Wave, Load, Ring, KeyCap, Head, Fillet, SoundPick.

## services
Audio, Net, Bt, Media, Notifs, Hypr, Game, Sys, Batt, Apps, Agenda, Extra, Tray, Osd: leer el archivo antes de usarlos.
- Hyprland SOLO por `Hypr` (mons, spaces, windows, active, screen, go, focusWin, closeWin, sendWin, wayland(w), lua(código), señal event). Prohibido `import Quickshell.Hyprland`: corrompe la memoria en 0.3.2.
- Las curvas de movimiento, siempre las de `Mo` (Qt no aguanta más de 10 tramos).

## Capas
`ui/Layer.qml`: `Layer { name: "calendar"; place: "at"; content: Component { … } }` se abre cuando `Ui.open === "calendar"`, se cierra con clic fuera o Escape y solo existe mientras se ve. `cover: true` = a pantalla completa.
Cada capa es un archivo que se basta solo; `shell.qml` (integración) las crea una vez.

## Reglas
- Nada de avisos ni errores en el registro. Datos de fuera (títulos, notificaciones, ventanas) solo en `Tx` (texto plano).
- No usar `id: x|y|z|state|data|scale`: dentro de un Repeater gana la propiedad del elemento.
- Todo se maneja con ratón y con teclado; Escape cierra. Lo animado se para si no se ve o con `Game.rest`.
- Los datos caros se leen solo si alguien los muestra (contadores `watchers`).
- Comentarios en español, escuetos, solo donde haga falta. Sin código muerto ni «por si acaso».
