-- separación, borde y los tres muelles de Material 3 Expressive (rigidez y amortiguación = 2 * z * raíz(k))
hl.config({
  general = { layout = "dwindle", border_size = 3, gaps_in = 6, gaps_out = 12, float_gaps = 12, resize_on_border = true, extend_border_grab_area = 12 },
  decoration = { rounding = 24, rounding_power = 2, shadow = { enabled = false }, blur = { enabled = true, size = 8, passes = 3 } },
  dwindle = { preserve_split = true },
  input = { follow_mouse = 1, accel_profile = "flat", touchpad = { natural_scroll = true, tap_to_click = true, clickfinger_behavior = true } },
  misc = { disable_hyprland_logo = true, disable_splash_rendering = true, focus_on_activate = true, allow_session_lock_restore = true },
  ecosystem = { no_update_news = true, no_donation_nag = true },
  cursor = { no_warps = true },
  xwayland = { force_zero_scaling = true },
})
hl.curve("rapido", { type = "spring", mass = 1, stiffness = 800, dampening = 33.9 })
hl.curve("normal", { type = "spring", mass = 1, stiffness = 380, dampening = 31.2 })
hl.curve("lento", { type = "spring", mass = 1, stiffness = 200, dampening = 22.6 })
hl.curve("color", { type = "spring", mass = 1, stiffness = 1600, dampening = 80 })
hl.animation({ leaf = "windows", enabled = true, speed = 4, spring = "normal", style = "popin 85%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, spring = "color", style = "popin 90%" })
hl.animation({ leaf = "border", enabled = true, speed = 3, spring = "color" })
hl.animation({ leaf = "fade", enabled = true, speed = 3, spring = "color" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4, spring = "normal", style = "slide" })
hl.animation({ leaf = "layers", enabled = false })
