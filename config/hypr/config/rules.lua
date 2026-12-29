hl.window_rule({ name = "mosaiku-ventanas", match = { title = "^Mosaiku · .*$" }, float = true, center = true })
-- las terminales se abren pequeñas, flotando en el centro; Neovim desde el lanzador también, porque corre en una
hl.window_rule({
  name = "terminal-flotante",
  match = { class = "^(kitty|[Aa]lacritty|foot|footclient|com\\.mitchellh\\.ghostty|org\\.wezfurlong\\.wezterm|org\\.gnome\\.(Console|Ptyxis|Terminal)|org\\.kde\\.konsole|[Xx][Tt]erm)$" },
  float = true, center = true, size = { "monitor_w*0.35", "monitor_h*0.4" },
})
-- el vídeo en ventana aparte (picture-in-picture): flota en la esquina, encima de todo, y te sigue al cambiar de espacio.
-- Se reconoce por el título, que cada navegador y cada idioma pone a su manera
hl.window_rule({
  name = "video-flotante",
  match = { title = "(?i)^(picture[- ]in[- ]picture|imagen (en|sobre) imagen|imagen incrustada|vídeo en ventana flotante|pantalla en pantalla)$" },
  float = true, pin = true, keep_aspect_ratio = true, no_initial_focus = true,
  size = { "monitor_w*0.25", "monitor_w*0.140625" },
  move = { "monitor_w*0.75-24", "monitor_h-monitor_w*0.140625-84" },
})
hl.window_rule({ name = "sin-maximizar", match = { class = ".*" }, suppress_event = "maximize" })
hl.window_rule({ name = "arrastre-xwayland", match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false }, no_focus = true })
hl.layer_rule({ name = "mosaiku-sin-animar", match = { namespace = "^mosaiku.*" }, no_anim = true })
-- elegir una zona o un color: sin fundidos, que además salían en la captura
hl.layer_rule({ name = "captura-sin-animar", match = { namespace = "^(selection|hyprpicker)$" }, no_anim = true })
