hl.window_rule({ name = "mosaiku-ventanas", match = { title = "^Mosaiku · .*$" }, float = true, center = true })
-- las terminales se abren pequeñas, flotando en el centro; Neovim desde el lanzador también, porque corre en una
hl.window_rule({
  name = "terminal-flotante",
  match = { class = "^(kitty|[Aa]lacritty|foot|footclient|com\\.mitchellh\\.ghostty|org\\.wezfurlong\\.wezterm|org\\.gnome\\.(Console|Ptyxis|Terminal)|org\\.kde\\.konsole|[Xx][Tt]erm)$" },
  float = true, center = true, size = { "monitor_w*0.35", "monitor_h*0.4" },
})
hl.window_rule({ name = "sin-maximizar", match = { class = ".*" }, suppress_event = "maximize" })
hl.window_rule({ name = "arrastre-xwayland", match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false }, no_focus = true })
hl.layer_rule({ name = "mosaiku-sin-animar", match = { namespace = "^mosaiku.*" }, no_anim = true })
-- elegir una zona o un color: sin fundidos, que además salían en la captura
hl.layer_rule({ name = "captura-sin-animar", match = { namespace = "^(selection|hyprpicker)$" }, no_anim = true })
