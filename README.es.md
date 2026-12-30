<h1><img src="docs/img/logo.svg" alt="Mosaiku" width="486"></h1>

[English](README.md) · **Español**

Un escritorio para Hyprland con el lenguaje de Material 3 Expressive: figuras que cambian, muelles de verdad y colores sacados de tu fondo.
Mosaiku (モザイク) es «mosaico» en japonés.

![El escritorio de Mosaiku: barra, widgets y dock sobre una aurora](docs/img/desktop.jpg)

Barra con 18 módulos y cuatro formas, dock, lanzador, panel de control, notificaciones, ajustes, widgets, vista general, capturas con editor, bloqueo y pantalla de acceso propia. En español y en inglés.

| | |
|---|---|
| ![Panel de control](docs/img/panel.jpg) | ![Ajustes, con las páginas en grupos](docs/img/settings.jpg) |
| ![Modo claro, con el lanzador haciendo una cuenta](docs/img/light.jpg) | ![Crear un fondo](docs/img/create.jpg) |

## Fondos que se arman solos

![Un fondo armándose en el escritorio](docs/img/intro.gif)

Sirven imágenes, GIF y vídeos, y el selector (Super+Mayús+W) también busca en la web. Mosaiku además hace los suyos, en la pestaña **Crear**: patrones y paisajes animados con la paleta que quieras, y una composición nueva en cada clic. Se dibujan en el momento, a la resolución de tu pantalla, y se arman solos al entrar.

También puedes describir uno con una frase. Esa parte es opcional y usa el programa de IA que elijas en Ajustes; sin él, todo lo demás funciona igual.

## Instalar

Arch y derivados (CachyOS, EndeavourOS…), con Hyprland 0.57 o posterior.

```bash
curl -fsSL https://install.craozy.dev/mosaiku | bash
```

Descarga Mosaiku en `~/.local/share/mosaiku-src` y abre su instalador. Guarda esa carpeta: por ella llegan las versiones nuevas. Mosaiku avisa cuando hay una, y `mosaiku upgrade` la trae y la instala.

Se abre un instalador que enseña lo que va a hacer y no cambia nada hasta que pulsas Instalar. Guarda lo tuyo, pide la contraseña para los paquetes y traslada tus monitores, teclado y apps.

Solo mirar, sin tocar nada:

```bash
curl -fsSL https://install.craozy.dev/mosaiku | bash -s -- --dry-run
```

Para tenerlo en otra carpeta, clona ahí el repositorio y ejecuta `./install.sh`, que admite las mismas opciones.

### Las apps

En el paso «Apps» se eligen las de cada día. Vienen marcadas y se puede quitar cualquiera:

| | |
|---|---|
| [Strata](https://github.com/lgse/strata) | Administrador de archivos (`strata-bin`, de AUR) |
| [Zen Browser](https://zen-browser.app) | Navegador (`zen-browser-bin`, de AUR) |
| Neovim | Editor, con una configuración de partida si no tienes la tuya |
| kitty | Terminal |
| zsh | Sugerencias mientras escribes, órdenes en color y cinco prompts para elegir en Ajustes |
| tmux | Paneles y pestañas en la terminal, casi todo con Alt. Super+Intro abre kitty con tu sesión, Super+Alt+Intro una suelta y Super+Alt+K enseña sus atajos |

Lo de AUR se instala siempre con paru; si falta, se trae `paru-bin`. Sin preguntas: `./install.sh --yes --apps strata,zsh`.

## Plano, relieve o brutal

Ajustes → Estilo y fuentes → Material. En relieve todo son piezas con grosor: los paneles son losas, los botones son teclas que se hunden al pulsarlas y las listas, surcos. Las ventanas llevan el mismo canto, y kitty, Zen, tmux y las demás apps toman los mismos tonos. Vienen seis fondos hechos para él, cada uno con su versión de noche.

Brutal va por el otro lado: contorno negro, sombras duras, letra ancha y un color plano para cada panel. El reloj tiene cara, el dock dice el nombre de la app en uso y seis fondos traen personajes: una tesela, un mate, un disco, un sol, un planeta y una pared de ojos.

Cada material tiene sus fondos y el selector solo enseña esos; tus fotos y los de la web van con los tres. Al cambiar de material vuelve el último fondo que usaste con él. *Crear* dibuja con el estilo de tu material, y *Adaptar al tema* convierte una foto tuya en papel recortado o en tintas planas.

| De día | De noche |
|---|---|
| ![Mosaiku en relieve, claro](docs/img/relief.jpg) | ![Mosaiku en relieve, oscuro](docs/img/relief-dark.jpg) |
| ![Mosaiku brutal, claro](docs/img/brutal.jpg) | ![Mosaiku brutal, oscuro](docs/img/brutal-dark.jpg) |

## Apps web

Convierte cualquier página en una app con su ventana, su icono en el lanzador y su sitio en el dock: desde Ajustes → Apps web, escribiendo su dirección en el lanzador o con `mosaiku webapp add ejemplo.com`. Se abren en el mismo perfil de Zen que ya usas, en su ventana simple, así que están tus sesiones y complementos y tus pestañas no se tocan.

## Perfiles y ajustes compartidos

- Los **perfiles** (Ajustes → Perfiles) guardan juntos un fondo, sus colores, los sonidos y los avisos, y los vuelven a poner con un clic, con `mosaiku profile NOMBRE` o todos los días a la hora que elijas.
- **Llévate tus ajustes** (Ajustes → Acerca de): expórtalos a un archivo `.mosaiku` e impórtalo en otro equipo, o dáselo a alguien. No lleva datos personales, un archivo importado no puede ejecutar nada y se puede deshacer.

## Volver atrás

```bash
mosaiku restore
```

Devuelve cada archivo como estaba y quita lo que Mosaiku puso. Lo que hayas editado después no se pisa: se queda al lado y te lo dice.

## Para empezar

| Atajo | Qué hace |
|---|---|
| Super+Espacio | Lanzador |
| Super+Intro | Terminal, con tu sesión de tmux si está instalado |
| Super+Q | Cerrar la ventana |
| Super+D | Panel de control |
| Super+V | Portapapeles |
| Super+Mayús+S | Capturar una zona |
| Super+Mayús+W | Fondo y colores |
| Super+Tab | Vista general |
| Super+L | Bloquear |
| Super+Esc | Menú de apagado |
| Super+, | Ajustes |
| Super+K | Todos los atajos |

Todos los atajos están en Ajustes → Atajos y se pueden cambiar.

## Órdenes

`mosaiku` a secas las enseña todas. Las más útiles: `mosaiku status`, `mosaiku start`, `mosaiku stop`, `mosaiku upgrade`, `mosaiku theme IMAGEN`, `mosaiku lock`, `mosaiku greeter preview`.

## Dónde está cada cosa

| | |
|---|---|
| Tus ajustes | `~/.config/mosaiku/settings.json` |
| Tu Hyprland, encima del de Mosaiku | `~/.config/hypr/config/user.lua` |
| La interfaz | `~/.local/share/mosaiku/app` |
| Las copias de seguridad | `~/.local/share/mosaiku/installs` |

## Desarrollo

```bash
./run-tests.sh
python3 tests/shaders.py          # necesita qt6-shadertools
python3 tests/smoke.py capturas   # abre cada panel sin pantalla; necesita sway y grim
```

Las mismas pruebas corren en GitHub con cada cambio. `docs/diseno.md` explica qué es Mosaiku y por qué; `docs/interfaz.md`, cómo está hecha la interfaz.

## Créditos

- [Quickshell](https://quickshell.org), [matugen](https://github.com/InioX/matugen), [Hyprland](https://hypr.land).
- Google Sans Flex (OFL) y Material Symbols (Apache 2.0), de Google. Rubik, Plus Jakarta Sans y Krona One (OFL), de sus autores.
- Los punteros se descargan al elegirlos y son de sus autores: Bibata, macOS y Google Dot (ful1e5), Phinger, Catppuccin, Nordzy, Rosé Pine y Graphite.
- Las letras grandes del instalador salen de [Cozette](https://github.com/the-moonwitch/Cozette) (MIT).
- Los cuadros y fotos clásicos son de dominio público, de Wikimedia Commons.
- Los nombres de los emoji vienen de Unicode CLDR.

Mosaiku tiene licencia MIT. Las de terceros están en `LICENSES` y junto a la fuente, en `assets/fonts`.
