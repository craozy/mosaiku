<h1><img src="docs/img/logo.svg" alt="Mosaiku" width="486"></h1>

**English** · [Español](README.es.md)

A desktop for Hyprland that speaks Material 3 Expressive: shapes that morph, real springs and colors taken from your wallpaper.
Mosaiku (モザイク) means “mosaic” in Japanese.

![The Mosaiku desktop: bar, widgets and dock over an aurora wallpaper](docs/img/desktop.jpg)

A bar with 18 modules and four shapes, dock, launcher, control panel, notifications, settings, widgets, overview, screenshots with an editor, lock screen and its own sign-in screen. In English and Spanish.

| | |
|---|---|
| ![Control panel](docs/img/panel.jpg) | ![Settings, with the pages in groups](docs/img/settings.jpg) |
| ![Light mode, with the launcher doing math](docs/img/light.jpg) | ![Creating a wallpaper](docs/img/create.jpg) |

## Wallpapers that build themselves

![A wallpaper building itself on the desktop](docs/img/intro.gif)

Images, GIFs and videos all work, and the picker (Super+Shift+W) can also search the web. Mosaiku makes its own too, in the **Create** tab: patterns and animated landscapes in the palette you like, with a new composition on every click. They are drawn on the spot, at the resolution of your screen, and build themselves when you sign in.

You can also describe one in a sentence. That part is optional and uses the AI program you choose in Settings; without one, everything else works the same.

## Install

Arch and derivatives (CachyOS, EndeavourOS…), with Hyprland 0.57 or later.

```bash
curl -fsSL https://install.craozy.dev/mosaiku | bash
```

It downloads Mosaiku to `~/.local/share/mosaiku-src` and opens its installer. Keep that folder: new versions come through it. Mosaiku tells you when there is one, and `mosaiku upgrade` brings it and installs it.

The installer shows what it is going to do and changes nothing until you press Install. It backs up what is yours, asks for the password to install packages, and carries over your monitors, keyboard and apps.

To look without touching anything:

```bash
curl -fsSL https://install.craozy.dev/mosaiku | bash -s -- --dry-run
```

To keep it in another folder, clone the repository there and run `./install.sh`, which takes the same options.

### Apps

The *Apps* step offers one for each everyday job. They come selected and you can remove any of them:

| | |
|---|---|
| [Strata](https://github.com/lgse/strata) | File manager (`strata-bin`, from the AUR) |
| [Zen Browser](https://zen-browser.app) | Browser (`zen-browser-bin`, from the AUR) |
| Neovim | Editor, with a starting configuration if you don't have your own |
| kitty | Terminal |
| zsh | Suggestions as you type, colored commands and five prompts to choose from in Settings |
| tmux | Panes and tabs in the terminal, almost all with Alt. Super+Enter opens kitty with your session, Super+Alt+Enter a separate one, and Super+Alt+K shows its shortcuts |

AUR packages are always installed with paru; if it is missing, `paru-bin` is installed first. Without questions: `./install.sh --yes --apps strata,zsh`.

## Flat, relief or brutal

Settings → Style and fonts → Material. In relief, everything is made of thick pieces: panels are slabs, buttons are keys that sink when you press them, and lists are grooves. Windows get the same edge, and kitty, Zen, tmux and the rest of your apps take the same tones. Six wallpapers come made for it, each with its night version.

Brutal goes the other way: black outlines, hard shadows, wide lettering and a flat color for each panel. The clock has a face, the dock names the app in use, and six wallpapers bring characters: a tile, a mate gourd, a record, a sun, a planet and a wall of eyes.

Each material has its own wallpapers, and the picker only shows those; your photos and the ones from the web go with all three. Switching materials brings back the last wallpaper you used with it. *Create* draws in the style of your material, and *Match the theme* turns a photo of yours into cut paper or flat inks.

| By day | By night |
|---|---|
| ![Mosaiku in relief, light](docs/img/relief.jpg) | ![Mosaiku in relief, dark](docs/img/relief-dark.jpg) |
| ![Mosaiku brutal, light](docs/img/brutal.jpg) | ![Mosaiku brutal, dark](docs/img/brutal-dark.jpg) |

## Web apps

Turn any page into an app with its own window, its icon in the launcher and its place in the dock, from Settings → Web apps, by typing its address in the launcher, or with `mosaiku webapp add example.com`. They open in the same Zen profile you already use, in its simple window, so your sessions and extensions are there and your tabs are left alone.

## Profiles and sharing

- **Profiles** (Settings → Profiles) keep a wallpaper, colors, sounds and notifications together, and bring them back with a click, with `mosaiku profile NAME` or every day at a time you choose.
- **Take your settings with you** (Settings → About): export them to a `.mosaiku` file and import it on another computer, or give it to someone. It carries no personal data, an imported file can't run anything, and importing can be undone.

## Go back

```bash
mosaiku restore
```

Puts every file back as it was and removes what Mosaiku added. Anything you edited afterwards is not lost: it is kept alongside, and you are told where.

## Getting started

| Shortcut | What it does |
|---|---|
| Super+Space | Launcher |
| Super+Enter | Terminal, with your tmux session if it is installed |
| Super+Q | Close the window |
| Super+D | Control panel |
| Super+V | Clipboard |
| Super+Shift+S | Capture an area |
| Super+Shift+W | Wallpaper and colors |
| Super+Tab | Overview |
| Super+L | Lock |
| Super+Esc | Power menu |
| Super+, | Settings |
| Super+K | All the shortcuts |

They are all in Settings → Shortcuts, and can be changed.

## Commands

`mosaiku` on its own lists them all. The most useful: `mosaiku status`, `mosaiku start`, `mosaiku stop`, `mosaiku upgrade`, `mosaiku theme IMAGE`, `mosaiku lock`, `mosaiku greeter preview`.

## Where things are

| | |
|---|---|
| Your settings | `~/.config/mosaiku/settings.json` |
| Your Hyprland, on top of Mosaiku's | `~/.config/hypr/config/user.lua` |
| The interface | `~/.local/share/mosaiku/app` |
| The backups | `~/.local/share/mosaiku/installs` |

## Development

```bash
./run-tests.sh
python3 tests/shaders.py          # needs qt6-shadertools
python3 tests/smoke.py shots      # opens every panel without a screen; needs sway and grim
```

The same checks run on GitHub for every change. The design notes are in Spanish: `docs/diseno.md` explains what Mosaiku is and why, and `docs/interfaz.md` how the interface is made.

## Credits

- [Quickshell](https://quickshell.org), [matugen](https://github.com/InioX/matugen), [Hyprland](https://hypr.land).
- Google Sans Flex (OFL) and Material Symbols (Apache 2.0), by Google. Rubik, Plus Jakarta Sans and Krona One (OFL), by their authors.
- Pointers are downloaded when you choose them and belong to their authors: Bibata, macOS and Google Dot (ful1e5), Phinger, Catppuccin, Nordzy, Rosé Pine and Graphite.
- The big letters in the installer come from [Cozette](https://github.com/the-moonwitch/Cozette) (MIT).
- The classic paintings and photographs are in the public domain, from Wikimedia Commons.
- Emoji names come from Unicode CLDR.

Mosaiku is MIT licensed. Third-party licenses are in `LICENSES` and next to the font, in `assets/fonts`.
