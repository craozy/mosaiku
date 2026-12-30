# Mosaiku: diseño

Fecha: 2026-12-28. Estado: **aprobado y construido** (ver «Lo que cambió al construir»).

Marcas: **[D]** lo decidió la persona usuaria. **[P]** es una propuesta que se aprueba con este documento.

## 1. Intención

Mosaiku («mosaico» en japonés) es un escritorio propio para Linux. Un recorrido guiado y animado antes y después de instalar, con Material 3 Expressive.

- **[D]** Un escritorio completo, con todos sus componentes en Material 3 Expressive.
- **[D]** Preinstalación y postinstalación guiadas, con diseño propio y animadas.
- **[D]** El paso «Apariencia» muestra ventanas en una vista previa animada. Aprobado tal como está en la maqueta.
- **[D]** «Extras» incluye supresión de ruido y efectos de cámara.
- **[D]** En Ajustes se elige dónde salen las notificaciones y dónde se abre el lanzador, se activan HDR y VRR por monitor, y la barra se ordena arrastrando sus piezas.
- **[D]** Las notificaciones se cierran deslizándolas a un lado o con una cruz.
- **[D]** Cada módulo de la barra tiene cuatro diseños, unos estáticos y otros animados; los módulos se pueden juntar en grupos dentro de una misma pieza; y hay una barra de estilo notch.
- **[D]** Las decisiones abiertas las toma quien construye sin volver a preguntar. Se aprueba el diseño una sola vez.
- **[D]** Nombre: Mosaiku. La grafía con s sigue lo dicho de viva voz; la transcripción habitual sería «Mozaiku». El nombre se define en un único lugar por si cambia.

### Objetivos

1. Pasar de un CachyOS con Hyprland a Mosaiku con un comando y sin editar archivos.
2. Poder volver a la configuración anterior con otro comando, también si la instalación falla a medias.
3. Que se reconozca como Material 3 Expressive: roles de color, formas, tipografía y muelles, no solo esquinas redondas.
4. Que cada fase deje algo instalable, usable y desinstalable.

### Fuera de alcance en la primera versión [P]

- Fedora, Void, Umbriel, niri y sway.
- Bromas, filtros de pantalla y trofeos, y la descarga desde Wallpaper Engine.
- Instalador en ventana. La preinstalación es de terminal.
- Publicación en AUR.

### Lo que sería un fracaso aunque funcione

- Perder o pisar una configuración sin copia, o cambiar el shell de acceso sin pedirlo.
- Decir «listo» cuando algo esencial no arranca.
- Animaciones que retrasen a quien quiere avanzar: toda animación se puede saltar con una tecla.

## 2. Alcance técnico [P]

- **Sistemas:** Arch y derivados con `pacman`; se prueba en CachyOS.
- **Compositor:** Hyprland 0.57 o posterior, con configuración en Lua.
- **Interfaz:** Quickshell 0.3 o posterior (QML). **Instalador:** Python 3, solo biblioteca estándar, más un `install.sh` mínimo.
- **Idiomas:** español e inglés. Se retira el ruso.
- **Repositorio:** propio, con git desde el primer día. Se instala con `./install.sh` desde la carpeta.

| Qué | Dónde |
|---|---|
| Interfaz y ajustes | `~/.config/mosaiku/` |
| Copias y registro de instalación | `~/.local/share/mosaiku/` |
| Estado (fondo actual, guía vista, historial) | `~/.local/state/mosaiku/` |
| Caché | `~/.cache/mosaiku/` |
| Comando | `~/.local/bin/mosaiku` |

Comandos del instalador: `mosaiku install`, `update`, `restore`, `uninstall`, `status`. Opciones: `--yes` (sin preguntas, valores por defecto), `--dry-run` (enseña el plan y no cambia nada), `--no-animation`.

- `restore` deshace la instalación y deja las configuraciones como estaban.
- `uninstall` hace lo mismo y, además, borra copias, ajustes y estado de Mosaiku, tras confirmarlo.
- Ninguno de los dos quita paquetes: los listan para que la persona decida.

## 3. El recorrido

Doce pasos. Los seis primeros solo leen: **nada cambia en el equipo hasta pulsar «Instalar» en el resumen.** Volver atrás conserva lo elegido.

### Preinstalación (terminal)

1. **Comprobar.** Sistema, usuario sin root, red, espacio (mínimo 3 GB libres), versión de Hyprland, ayudante de AUR, paquetes presentes, versión previa de Mosaiku y otra barra activa. Cada línea sale como correcta, aviso o bloqueo. Un bloqueo explica cómo resolverlo e impide seguir.
2. **Bienvenida.** Las letras de «mosaiku» caen y encajan. Idioma. Si ya está instalado, ofrece actualizar, reparar o restaurar.
3. **Escritorio.** Vista previa de ventanas. «Usar la nueva» (por defecto) o «Conservar la mía».
   - *Usar la nueva:* `~/.config/hypr` se aparta entera y se instala la de Mosaiku. Se trasladan monitores, aplicaciones por defecto, distribución del teclado, gestos y variables de entorno de la gráfica. Diez espacios por monitor y atajos cortos (Super+Espacio lanzador, Super+Intro terminal, Super+Q cerrar, Super+D panel, Super+Tab vista de ventanas, Super+Esc apagado, Super+K todos). El resumen avisa de los atajos que cambian de función y todos se pueden editar en Ajustes. Las reglas de ventanas propias no se trasladan: se listan y quedan en la copia.
   - *Conservar la mía:* no se toca `~/.config/hypr`; la de Mosaiku se puede mirar en `~/.local/share/mosaiku/app/config/hypr`. `mosaiku start` cierra la otra barra durante la sesión y arranca Mosaiku; `mosaiku stop` hace lo contrario. El resultado enseña las líneas de arranque y atajos que se pueden añadir. Es un modo admitido y se prueba.
4. **Apariencia.** Vista previa animada con dos ventanas, barra y cursor, que responde al momento.
   - Fondo: colección (defecto), el actual o ninguno. Modo: oscuro (defecto) o claro.
   - También cambiar: Terminal (sí por defecto; solo colores, nunca la fuente ni el shell), Cursor (no) y Acceso (no).
5. **Extras.** Cada uno por separado, con su vista previa y sus paquetes; los de AUR van marcados. Ver sección 7.
6. **Resumen.** Paquetes por instalar, archivos que se crean, reemplazan o modifican (con lista completa a la vista) y pasos que pedirán contraseña. Botones: Instalar, Ver archivos, Volver.

### Instalación (terminal)

7. **Copia.** Guarda lo que el plan va a tocar y abre el registro. Si la copia falla, no se continúa.
8. **Instalar.** Progreso arriba y registro debajo. Cada paso es **esencial** (paquetes base, archivos, configuración de Hyprland, colores) u **opcional** (extras, cursor, terminal, acceso). Si falla uno esencial, se detiene y ofrece reintentar, restaurar o salir. Si falla uno opcional, se anota y se sigue.
9. **Verificar.** Hyprland acepta la configuración, la interfaz carga sin errores, existen fuentes, iconos y paleta, y cada extra elegido responde. El resultado separa lo que funciona, lo opcional que falló y lo que queda por hacer.
   - *Entrar ahora*, si ya se está en Hyprland: cierra la otra barra, recarga la configuración y arranca Mosaiku. Si no, explica cómo cerrar sesión.

### Postinstalación (escritorio)

10. **Primera sesión.** Se abre sola una vez, a pantalla completa: idioma, fondo, sonidos, barra y dock, apps por defecto y atajos. Se puede saltar y reabrir con `mosaiku welcome`. Al elegir fondo, todo se recolorea pieza a pieza desde el punto pulsado. Paleta: Expresiva (`scheme-expressive`) o Suave (`scheme-tonal-spot`).
11. **Actualizar.** `mosaiku update` repite copia, instalación y verificación, conservando ajustes. Las novedades aparecen una vez en la siguiente sesión. Si un archivo instalado fue editado a mano, no se pisa: se deja la versión nueva al lado con sufijo `.nuevo` y se avisa.
12. **Volver atrás.** `mosaiku restore`, disponible también si el escritorio no arranca, desde una consola de texto.

## 4. Copia, registro y restauración

Es la pieza más cuidada: nada se escribe sin apuntar antes cómo estaba.

- Cada instalación o actualización crea `~/.local/share/mosaiku/installs/<fecha>/` con `files/` (los originales) y `journal.jsonl`.
- Cada línea del registro describe un cambio: ruta, acción (`created`, `replaced`, `modified`, `removed`, `service`), huella antes y después, permisos, destino si es un enlace, dónde está el original y el paso que lo hizo. Se escribe **antes** de aplicar el cambio y se marca al terminar, para poder recuperarse de un corte.
- Los cambios fuera de la carpeta personal, que requieren contraseña, se registran igual.
- `restore` recorre el registro al revés, hasta el estado anterior a la **primera** instalación. Un archivo creado por Mosaiku se quita; uno reemplazado vuelve.
- Si un archivo cambió después de instalar, su versión actual se guarda en `installs/<fecha>/edited/` antes de restaurar, y se informa.
- `restore` es repetible: lanzarlo dos veces no daña nada.
- Los ajustes de Mosaiku se guardan para una posible vuelta.
- El registro es un servicio común: Ajustes, la guía y el cambio de fondo también escriben a través de él. Así `restore` deshace esos cambios y `update` distingue lo que tocó Mosaiku de lo que editó la persona.

**Convivencia con Noctalia.** En CachyOS, Noctalia se lanza desde `~/.config/hypr/config/autostart.lua` y atiende las notificaciones. Al usar la configuración nueva deja de arrancar sin desinstalarla; al restaurar vuelve. No se borran sus archivos ni sus temas. La pantalla de acceso actual (greetd con el acceso de Noctalia) no se toca salvo que se elija «Acceso».

## 5. Sistema de diseño

Referencia: documentación oficial de Material 3 Expressive y valores del código de Compose.

**Color.** matugen genera todos los roles de Material 3 (primario, secundario, terciario, error, contenedores, `on*`, superficies, contornos) y se guardan en `colors.json`. Durante la migración se mantienen alias para el código heredado: `bg`→surface, `bg_alt`→surfaceContainerHigh, `outer`→surfaceContainerLowest, `mid`→secondary, `dim`→outline, `fg`→primary, `bright`→primaryFixed, `text`→onSurface. El texto sobre un relleno usa su rol `on*`, no `surface`. Los alias se eliminan al terminar la fase 7. Ningún componente nuevo escribe colores a mano.

**Material.** Plano, el de siempre, o en relieve: losas de arcilla crema o grafito, teclas que se hunden al pulsarlas y surcos para lo que guarda algo dentro. La luz viene de arriba. El acento sale del color vivo que más ocupa en el fondo, en un tono medio con tinta oscura encima, y el terciario es coral. Las ventanas llevan el mismo canto. La letra es Rubik. O brutal: contorno negro (crema de noche), sombra dura abajo a la derecha, hojas blancas y un color plano para cada panel, siempre el mismo. Lo encendido va en el acento, y los grupos y el dock, en tinta. Títulos en Krona One y texto en Plus Jakarta Sans. Sus seis fondos llevan un personaje; en el bloqueo y el acceso se ve nítido y los controles se apartan a un lado.

**Fondos y material.** Cada fondo de Mosaiku es de un material (`mosaiku/walls.py`): se sabe por su nombre (`expresivo-`, `mosaiku-`, `relieve-`, `personaje-`), por la receta si se hizo aquí, o por `adaptado-…` si es una foto adaptada. Los clásicos son de plano. Lo de la persona y lo de la web no es de ninguno y vale siempre. El selector y la guía enseñan solo los que van; `mosaiku theme` rechaza uno de otro material. `wall_by` recuerda el último de cada uno. Los que traen `-noche` al lado cambian solos en oscuro.

**Fondo.** La imagen se tiñe a dos tonos por defecto y se puede ver original; la elección se recuerda. Se mantienen la paleta automática y las 19 con nombre. Colección: los tres paisajes de piezas incluidos y los clásicos de dominio público, que se descargan al instalar. Sin red, se instala con los que vienen incluidos.

**Apps que siguen los colores y el modo.** kitty, foot, alacritty, btop, cava, spotify-player, Vesktop, Zen Browser, GTK 3 y 4 y Qt. Solo se tocan las que estén instaladas y cada una se puede desactivar en Ajustes.

**Forma.** Esquinas 0, 4, 8, 12, 16, 20, 28, 32, 48 y completa. El estado de botones y espacios de trabajo se expresa pasando de cuadrado a redondo. Las 35 figuras de Material se usan con moderación en carátulas, avatar, reloj y carga.

**Tipografía.** Google Sans Flex (OFL), incluida en el repositorio, con 15 estilos base y 15 enfatizados. Iconos: Material Symbols (`ttf-material-symbols-variable`). La terminal conserva siempre la fuente que tenga la persona.

**Movimiento.** Esquema expresivo, en un único archivo. Amortiguación / rigidez:

| | Rápido (botones) | Normal (paneles) | Lento (pantalla completa) |
|---|---|---|---|
| Posición, tamaño, forma | 0,6 / 800 | 0,8 / 380 | 0,8 / 200 |
| Color y opacidad | 1 / 3800 | 1 / 1600 | 1 / 800 |

**Animación, con piezas de mosaico:**

| Momento | Mosaiku |
|---|---|
| Cambio de etapa | Una rejilla de piezas se abre desde el centro |
| Nombre | Cada letra es una pieza que cae, rebota y encaja; ola ocasional |
| Título | Se escribe letra a letra |
| Cambio de página | La nueva entra deslizándose en el sentido de avance |
| Contenido | Sube por turnos con el muelle expresivo |
| Fondo | Un mosaico muy tenue que respira |
| Elegir fondo | Recoloreado pieza a pieza |

Niveles: completa, suave (sin piezas flotantes ni rebotes) y ninguna. En consola de texto se usa «ninguna». La terminal dibuja con bloques: sin giros, curvas ni la tipografía de Material.

**Dos momentos protagonistas, no más:** elegir el primer fondo y desbloquear la pantalla.

**Dibujo.** Con la gráfica, dentro de estos límites **[P]**, medidos a 3840×2160 y 120 Hz con la interfaz completa: menos del 1 % de un núcleo en reposo, 350 MB de memoria residente como máximo y menos del 5 % de fotogramas perdidos al animar. Si no los cumple, se quitan primero desenfoque y sombras; si aún falla, se dibuja sin la gráfica y se renuncia a transformar figuras, manteniendo color, esquinas y tipografía.

## 6. Extras

| Extra | Paquetes | Defecto |
|---|---|---|
| Supresión de ruido | `noise-suppression-for-voice` | Sí |
| Efectos de cámara | `obs-studio`, `obs-backgroundremoval` (AUR), `cameractrls` | No |
| Capturas y texto | `satty`, `tesseract`, `tesseract-data-eng`, `tesseract-data-spa`, `zbar` | Sí |
| Grabación | `wf-recorder` | No |
| Brillo y luz nocturna | `ddcutil`, `wl-gammarelay-rs` (AUR) | No |
| Música | `cava`, `spotify-player`, `sptlrx-bin` (AUR) | No |

Lo que viene de AUR se instala con paru; si falta, el instalador trae antes `paru-bin`.

**Supresión de ruido.** Crea la entrada «Micrófono sin ruido» con el módulo filter-chain de PipeWire y su servicio de usuario, a 48 kHz y en mono. No cambia el micrófono predeterminado: se elige en cada aplicación, o como predeterminado desde el panel. El panel tiene un interruptor y una prueba que graba unos segundos y permite comparar con y sin filtro. Se avisa de que no arregla un micrófono malo y puede empeorarlo.

**Efectos de cámara.** Crea «Cámara Mosaiku» con el módulo `v4l2loopback` (incluido en el núcleo de CachyOS; en otros, `v4l2loopback-dkms`) y OBS con un perfil y una colección de escenas propios, sin tocar los existentes. Efectos: desenfocar el fondo o sustituirlo por una imagen. El interruptor del panel arranca OBS minimizado con la cámara virtual y lo cierra al apagar, solo si lo abrió Mosaiku. Si OBS ya estaba abierto, se avisa y no se interfiere. Si no hay cámara, el extra lo indica y no se activa.

## 7. Ajustes **[D]**

- **Notificaciones:** seis posiciones, arriba o abajo y a la izquierda, en el centro o a la derecha. Por defecto, arriba a la derecha. Al elegir una se muestra allí un aviso de prueba. Entran desde el borde más cercano y nunca tapan la barra ni el dock.
- **Lanzador:** nueve posiciones; por defecto, en el centro. Si se abre abajo, crece hacia arriba.
- **Cerrar notificaciones:** cruz en cada aviso y deslizamiento a izquierda o derecha, tanto en el emergente como en el centro. Se cierra al pasar un tercio del ancho o con un gesto rápido; si no llega, vuelve a su sitio. El aviso emergente no desaparece mientras el puntero está encima. Que el emergente se vaya solo no lo borra del historial; cerrarlo sí lo oculta en pantalla y queda en el historial hasta que se cierre allí.
- **Barra, orden y grupos:** 18 módulos en izquierda, centro, derecha y sin usar. Cada zona contiene grupos y cada grupo se dibuja como una sola pieza. Soltar un módulo sobre otro los agrupa; soltarlo en un hueco lo deja solo; un grupo entero se mueve por su asa, se separa o se une al siguiente con un botón. La barra real cambia al soltar. También con teclado (flechas y Supr) y con «Restablecer». Ningún movimiento puede perder ni duplicar un módulo.
- **Barra, módulos:** cuatro diseños por módulo, dos estáticos y dos animados (72 en total), con vista previa en vivo, filtro por tipo y botones para ponerlos todos estáticos o animados. Los nombres y dibujos son los de la maqueta. Un diseño animado se detiene con la pantalla apagada o bloqueada, con una app a pantalla completa, en modo juego y si la persona desactivó las animaciones. El límite de consumo de la sección 6 se mide con todos los módulos animados.
- **Espacios en la barra [D]:** Números, Teselas (dos filas de piezas, lo más compacto), Figura viajera (va girando al espacio nuevo y llega siendo otra; de fábrica) y Apps (los iconos de lo abierto en cada uno). Los números, romanos o corrientes (`bar.nums`).
- **Barra, forma:** grupos, por zonas, entera y notch. El **notch** cuelga del borde, con esquinas interiores curvas; no se despliega, y las notificaciones pueden salir de él. Funciona arriba y abajo. Son tres piezas: izquierda, centro y derecha. **[D]** Las esquinas exteriores de la izquierda y la derecha se curvan contra el borde de la pantalla siguiendo la esquina de las ventanas: misma curva, concéntrica, con radio igual al de la ventana más la separación. Salen del mismo ajuste que el redondeo de Hyprland, así que cambian juntas; con esquinas rectas, el notch también es recto. Si los módulos no caben, la barra se compacta por pasos en vez de pisarse.
- **Monitores:** por cada uno, HDR, brillo del contenido normal cuando HDR está activo, y VRR (apagado, en juegos o siempre). Se consulta a Hyprland qué admite cada monitor y lo que no admita aparece desactivado con el motivo. Por defecto HDR está apagado y VRR en juegos. Estos cambios usan el aviso de confirmación de 15 segundos: si la pantalla se queda en negro, todo vuelve solo.

## 8. Pruebas

- **Restauración, la prueba principal:** en una carpeta personal de prueba, instalar y restaurar deja archivos, permisos y enlaces idénticos. Se repite cortando la instalación tras cada paso.
- Instalador en contenedor de Arch con: equipo limpio, configuración previa, segunda ejecución, sin red, sin ayudante de AUR y archivo editado a mano.
- `--dry-run` y los pasos 1 a 6 no escriben nada.
- Barra: series largas de movimientos al azar conservan los 18 módulos, y las cuatro formas con cada diseño caben sin pisarse a 1080p y 4K.
- Pruebas unitarias del registro, del plan y del traslado de monitores.
- Interfaz: cada pantalla carga sin avisos; revisión visual en claro y oscuro, a 1080p y 4K, con las tres opciones de animación.
- En el equipo real, solo tras pasar lo anterior y con una instantánea del sistema.
- **En cada cambio, en GitHub** (`.github/workflows/checks.yml`, un Arch recién hecho): las pruebas de Python, la sintaxis de QML, los sombreadores al día (`tests/shaders.py`) y la interfaz abierta de verdad (`tests/smoke.py`): un sway sin pantalla y un hyprctl de mentira, por todos los paneles y todas las páginas de Ajustes, en oscuro y claro, español e inglés. Falla si QML se queja y guarda las capturas.

## 9. Queda a criterio de quien construya

Estructura interna del código, formato exacto de ajustes, conversión de los muelles a unidades de Qt, cómo dibujar las figuras, composición del acceso con greetd y textos menores.

## 10. Lo que cambió al construir

- **La interfaz** se escribió entera de una vez: las piezas comparten colores, muelles y controles desde el principio. Vive en `~/.local/share/mosaiku/app`.
- **Apps de cada día [D]:** Strata, Zen Browser, Neovim, kitty, zsh con sugerencias y prompt propio y tmux con atajos propios, en un paso del instalador. Lo de AUR va siempre con `paru-bin`. Quedan como apps por defecto y toman los colores del fondo; al restaurar vuelven las de antes. Con Powerlevel10k ya puesto se respeta su aspecto y solo cambia el signo a `$`.
- **Pantalla de acceso (greeter) propia**, pedida al aprobar. Corre sobre greetd. Si falla dos veces, o su interfaz se cae tres veces seguidas, arranca sola la que había antes.
- **Sesión lista al encender** (`lock.boot`, `mosaiku greeter direct on|off`; apagada de fábrica). Entre el greeter y el escritorio hay dos Hyprland, y el primero apaga la salida al cerrarse: ese negro no se puede quitar. Con esto greetd lanza la sesión una vez por arranque (`initial_session`) y Hyprland nace cerrado (`--locked-cmd`), con el escritorio cargando detrás. Si el bloqueo no arranca, la sesión termina y sale el greeter; nunca se abre. Al entrar por el greeter, este usa la misma señal que el escritorio y el mosaico enlaza los dos.
- **Terminal** en Ajustes (`mosaiku/terminal.py`). Cinco prompts de zsh, con miniaturas dibujadas con los colores de la terminal; zsh lee el elegido en cada turno, así que cambia también en lo abierto. De kitty, la letra, el margen, la opacidad y el cursor: solo se escribe lo que se toca, y lo demás se queda como lo tenga la persona.
- **Paquetes en el lanzador** (`+`, `mosaiku/pkg.py`). Repositorios oficiales y luego AUR (con paru). Instala un proceso suelto con su propia terminal, así que ni cerrar el lanzador ni reiniciar la interfaz corta a pacman; la interfaz lo escucha por un zócalo privado. La contraseña la pide `sudo -A` y pasa directa: no va en ninguna orden ni se guarda. Cancelar solo se puede antes de que empiece a tocar el sistema. Cada apartado se quita en Ajustes (`launcher.off`, `launcher.aur`).
- **Estilo del puntero** en Ajustes → Ratón y puntero (`assets/cursors.json`, `mosaiku/cursors.py`). Ocho estilos conocidos. Son GPL o CC-BY-SA, así que no van dentro de Mosaiku: se bajan de la web de cada autor, con la versión y la huella fijadas. Cada uno se puede pintar con los colores del tema (contorno, el principal; relleno, el de fondo): se repinta al cambiar de fondo, turnándose entre dos carpetas para que las apps no se queden con el viejo.
- **Entrada animada de un fondo.** Un vídeo corto que acaba justo en la imagen quieta: `intros/<mismo nombre>.mp4` junto al fondo. Se ve una vez al entrar (espera al bloqueo) y al elegirlo, y luego se cierra: en reposo no gasta nada. En el selector se pueden traer los fondos de un repositorio de GitHub, con sus entradas; solo se copian imágenes y vídeos.
- **Crear un fondo.** Pestaña «Crear» del selector: en plano, tres estilos (teselas, dunas y cintas) y cuatro escenas (ciudad, aurora, mar y bosque); en relieve, losas, lomas y rieles; en brutal, azulejos, rayos y ondas. Se sortean, con paleta, tamaño y modo claro u oscuro. Los dibuja un sombreador (`shell/desk/made.frag`, `clay.frag` o `ink.frag`). Al aplicarlo se guarda en `~/.local/share/mosaiku/wallpapers/creados` la imagen quieta, de la que salen los colores, el bloqueo y el acceso, y en `intros/<mismo nombre>.json` su receta, con la que se monta en el momento sin guardar vídeo. Puede seguir moviéndose, a 30 por segundo; descansa con un juego o un vídeo a pantalla completa.
- **Describir un fondo.** En «Crear», una frase se vuelve una escena animada. La escribe la IA que diga la persona en Ajustes (`wall_ai`: una orden que lee la petición por la entrada y contesta por la salida; sin ella, el resto funciona igual). De la respuesta solo se usa código de dibujo: se rechaza lo que no lo sea y los bucles sin límite o demasiado largos, se compila con `qsb` (qt6-shadertools) y se dibuja en un proceso aparte (`shell/probe.qml`), donde no puede salir lisa ni quieta. Si falla, se le pide que lo corrija, hasta tres veces. Se guardan en `creados/escenas`, y cada fondo lleva su copia. Las reglas que recibe la IA están en `assets/escenas.txt`, y lo que rodea a cada escena, en `shell/desk/scene.glsl`.
- **Apps web** (`mosaiku/webapps.py`, `config/zen/webapps.sys.mjs`). Se abren en la ventana simple de Zen (Little Zen), la de los enlaces que llegan de otras apps **[D]**. Un módulo del perfil, junto al de los colores, atiende `-mosaiku-app NOMBRE` y la abre en el mismo perfil, con la clase `mosaiku-NOMBRE`, que es la del .desktop: así tiene su icono. Zen no guarda esas ventanas en la sesión; está probado que las pestañas vuelven aunque se abra una app con Zen cerrado. Un Zen abierto desde antes no conoce la orden: se sabe por `webapps.pid`, y mientras tanto la página se abre en una ventana normal. El nombre y el icono salen del sitio y, si no bastan o hay que entrar en él, de los favicons que Zen ya guardó (se lee una copia y no sale del equipo). Si aun así falta, se busca otra vez al abrir la app. El formato de la imagen se mira por su contenido.
- **Perfiles** (Ajustes → Perfiles, `desk/Profiles.qml`, `mosaiku profile NOMBRE`): guardan partes de los ajustes (fondo y colores, sonidos, no molestar, luz nocturna) y las vuelven a poner a mano o a su hora. Cada hora cumplida se pone una vez: lo que se cambie después se respeta hasta la siguiente. Con un juego, esperan.
- **Exportar e importar** (`mosaiku/share.py`, archivo `.mosaiku`): solo viajan las claves de una lista, sin datos personales ni de este equipo. Lo que entra no es de fiar: tipos de fábrica, textos sin signos raros, imágenes comprobadas, y nunca órdenes. Antes de aplicar se guarda lo que había, y se puede deshacer.
- **Versión nueva**: una pregunta al día a las versiones publicadas en GitHub (`update_check`). Se avisa una vez de cada una; se ve en la barra, en Actualizaciones y en Acerca de. `mosaiku upgrade` trae los cambios y actualiza, salvo que en la carpeta haya trabajo sin guardar u otra rama.
- **Fondos de wallhaven.cc** en el selector: mismo tamaño que la pantalla o más, y su proporción. Solo `purity=100`. El elegido se guarda en Imágenes/Wallhaven.
- **Colores «expresivos»:** el esquema `expressive` de matugen cambia el matiz del fondo (la noche estrellada salía verde). Se usa `vibrant` con el terciario sacado del color opuesto.
- **Conexión propia con Hyprland:** el módulo de Hyprland de Quickshell 0.3.2 libera memoria que Qt aún usa y la interfaz se cae. Hay una prueba que impide volver a importarlo.
- **Muelles en 9 tramos:** Qt reserva sitio para 10 por curva y no comprueba si hay más. También hay prueba.
- **Gasto en reposo:** lo que se mueve sin parar va al pulso de `core/Tick.qml`, 30 por segundo y el mismo para todo (`ui/Beat.qml`); una sola `NumberAnimation` sin fin redibuja la barra al ritmo de la pantalla. Los fondos que se mueven se paran cuando las ventanas en mosaico tapan el escritorio (`Hypr.buried`). La cámara en uso se mira con un solo `find`.
- **Memoria:** el asignador de Quickshell guardaba la memoria libre; con un ajuste al arrancar baja de 490 a unos 300 MB.
- **Fondos animados** (GIF y vídeo): los colores, el bloqueo y el acceso salen de un fotograma. Se pausan a pantalla completa y en modo juego.
- **Luz nocturna y selector de color** con `hyprsunset` y `hyprpicker`, de los repositorios oficiales, en vez de herramientas de AUR.
- **Sonidos [D]:** cuatro materiales (cerámica, madera, papel y agua) con los mismos 24 sonidos y varias versiones de cada uno. Se elige en la guía y se cambia en Ajustes, Sonidos. Los crea `assets/sonidos.html`; suenan con `pw-play`, que no deja nada abierto en reposo.
- **No está, porque nada lo respaldaba o su dependencia no compensa:** cursor a juego, `sptlrx`, una disposición de widgets por fondo y actividad de GitHub. Las letras salen dentro de la interfaz.

Medido a 3840×2160 en un Hyprland anidado: 0,9 % de un núcleo en reposo, 308 MB residentes, 1,2 % de fotogramas por encima de 8 ms al abrir y cerrar paneles.
