# Interfaz: cómo está hecha y qué falta por escribir

QML para Quickshell 0.3.2 / Qt 6.12. Carpetas: `core` (singletons), `ui` (controles), `services` (datos), `bar`, `panels`, `desk`, `settings`, `lock`.
`import qs.core` / `qs.ui` / `qs.services`. Solo Quickshell, Qt y lo que instala Mosaiku; nada de red salvo por `mosaiku …`.

## core
- `Cfg.d.<ruta>` lee, `Cfg.set("bar.pos","top")` guarda, `Cfg.reset(ruta)`. Claves y valores: `shell/defaults.json`.
- `Col`: p/inkP, pi (el acento para escribir con él: texto e iconos sobre el fondo), pc/inkPc, s/inkSec, sc/inkSc, t/inkT, tc/inkTc, e/inkE, ec/inkEc, bg, low, mid, high, top, on, soft, line, thin; `Col.a(c, alfa)`.
- `Mo`: muelles; animaciones listas `AFast`, `AMed`, `ASlow` (espacio), `AFade` (opacidad), `ATint` (color). `Mo.off` = sin movimiento.
- `Sh.of(nombre)`, `Sh.order`. `Tr.t("texto en español %1", x)`, `Tr.date(fecha, formato)`, `Tr.cap`. TODO texto visible pasa por `Tr.t`.
- `Ui`: `open` (la capa abierta: launcher, panel, notifs, calendar, timer, media, battery, activity, privacy, updates, tray, barmenu, deskmenu, wall, clip, capture, overview, guide, news…), `screen`, `at`, `arg`, `tab`, `page`, `barTab`, `query`, `edit`, `settings`; `show/toggle/close/goSettings`.
- `Snd.play("aviso")`: un sonido de la interfaz, si su grupo está encendido (`sounds` en `defaults.json`). `Sw` y `Field` ya suenan solos.
- `Env`: rutas, `Env.run("vol", …)` = `mosaiku vol …`, `Env.launch(cmd)`.

## ui
Tx, Ic, MShape, ShapeImage, Btn, IcBtn, Seg, Sw, Slid, Field, LGroup + LItem, Chip, Wave, Load, Ring, KeyCap, Head, Fillet, SoundPick.

### Relieve
`Mat.on` dice si el material es relieve (lo escribe el tema, así cambia a la vez que los colores). Tres alturas, y cada una es una pieza que va la primera dentro de un `Rectangle`:
- `Relief { h: Mat.slab | Mat.pod | Mat.key }`: losa o tecla, con canto y filo de luz. `down` la hunde; quien se pulsa baja además `h` con un `Translate`.
- `Dent {}`: surco. `line` y `ring`, en las dos, son su borde: el del `Rectangle` queda tapado.
- `Slot { first; last; on }`: el tramo de surco de una fila, con la tecla de la elegida. Lo usan `LItem`, `Opt`, `Seg` y las filas del lanzador.
- `Dial { face: true }`: el aro de grafito, con o sin reloj dentro. `MShape { thick: 4 }`: una figura con canto.

En plano no crean nada. Colores: `theme.clay` pone la arcilla y el acento; `theme.plain` da los de las apps.

### Brutal
Usa las mismas piezas: `Mat.on` también es cierto, y `Mat.raw` lo distingue. `Relief` y `Slot` dibujan contorno y sombra dura en vez de luces, y `Dent`, una hoja con contorno. Además:
- `Mat.paint(nombre, color)`: el color de ese panel o widget; en los demás materiales devuelve `color`. Los conocidos están en `Mat.seats`.
- `Mat.pick(plano, relieve, brutal)`, `Mat.rim` (el contorno), `Mat.red` (apagar, borrar, urgente), `Rim {}` (contorno para lo que no es tecla ni surco) y `MShape { rim: true }`.
- `Tx` pone solo en letra ancha lo que mide 18 o más y pesa 700 o más.

`theme.brutal` pone los colores: `paint_0` a `paint_4` son los de los paneles, sin el que más se parece al acento.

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
