hl.window_rule({ name = "mosaiku-ventanas", match = { title = "^Mosaiku · .*$" }, float = true, center = true })
hl.window_rule({ name = "sin-maximizar", match = { class = ".*" }, suppress_event = "maximize" })
hl.window_rule({ name = "arrastre-xwayland", match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false }, no_focus = true })
hl.layer_rule({ name = "mosaiku-sin-animar", match = { namespace = "^mosaiku.*" }, no_anim = true })
