# Mosaiku

Un escritorio para Hyprland con el lenguaje de Material 3 Expressive: figuras que cambian, muelles de verdad y colores sacados de tu fondo.
Mosaiku (モザイク) es «mosaico» en japonés.

Barra con 18 módulos y cuatro formas (una de ellas, notch), dock, lanzador, panel de control, notificaciones, ajustes, widgets, vista general, capturas con editor, bloqueo y pantalla de acceso propia.

## Instalar

Arch y derivados (CachyOS, EndeavourOS…), con Hyprland 0.57 o posterior.

```bash
git clone https://github.com/craozy/mosaiku.git
cd mosaiku
./install.sh
```

Guarda esa carpeta: `mosaiku update` toma de ahí las versiones nuevas (`git pull` y `mosaiku update`).

Se abre un instalador que enseña lo que va a hacer y no cambia nada hasta que pulsas Instalar. Guarda lo tuyo, pide la contraseña para los paquetes y traslada tus monitores, teclado y apps.

Solo mirar, sin tocar nada:

```bash
./install.sh --dry-run
```

Los fondos pueden ser imágenes, GIF o vídeos: Super+Mayús+W. Mosaiku también los crea: paisajes animados que se sortean o, con la IA que elijas, se describen con una frase.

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
| Super+Tab | Vista general |
| Super+L | Bloquear |
| Super+Esc | Menú de apagado |
| Super+, | Ajustes |
| Super+K | Todos los atajos |

Todos los atajos están en Ajustes → Atajos y se pueden cambiar.

## Órdenes

`mosaiku` a secas las enseña todas. Las más útiles: `mosaiku status`, `mosaiku start`, `mosaiku stop`, `mosaiku update`, `mosaiku theme IMAGEN`, `mosaiku lock`, `mosaiku greeter preview`.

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
```

`docs/diseno.md` explica qué es y por qué; `docs/interfaz.md`, cómo está hecha la interfaz.

## Créditos

- [Quickshell](https://quickshell.org), [matugen](https://github.com/InioX/matugen), [Hyprland](https://hypr.land).
- Google Sans Flex (OFL) y Material Symbols (Apache 2.0), de Google.
- Los punteros se descargan al elegirlos y son de sus autores: Bibata, macOS y Google Dot (ful1e5), Phinger, Catppuccin, Nordzy, Rosé Pine y Graphite.
- Las letras grandes del instalador salen de [Cozette](https://github.com/the-moonwitch/Cozette) (MIT).
- Los cuadros y fotos clásicos son de dominio público, de Wikimedia Commons.
- Los nombres de los emoji vienen de Unicode CLDR.

Mosaiku tiene licencia MIT. Las de terceros están en `LICENSES` y junto a la fuente, en `assets/fonts`.
