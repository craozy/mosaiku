-- Mosaiku: Hyprland mínimo para la pantalla de acceso. Sin atajos: solo la interfaz, y al cerrarse, fuera
local state = os.getenv("MOSAIKU_GREETER") or "/var/lib/mosaiku-greeter"
local function read(path)
  local f = io.open(path, "r")
  if not f then return "" end
  local t = f:read("a") or ""
  f:close()
  return t
end
-- instalado, la interfaz está en greeter/; en el repositorio, al lado
local here = (debug.getinfo(1, "S").source or ""):match("^@(.*)/[^/]*$") or "/usr/local/share/mosaiku-greeter"
local qml = read(here .. "/greeter/shell.qml") ~= "" and here .. "/greeter" or here

-- teclado: el que la persona eligió en Mosaiku; si no, el del sistema. Siempre con «us» detrás, por si acaso
local theme, x11, vc = read(state .. "/theme/colors.json"), read("/etc/X11/xorg.conf.d/00-keyboard.conf"), "\n" .. read("/etc/vconsole.conf")
local function kb(name, xname)
  local v = theme:match('"kb_' .. name .. '"%s*:%s*"([%w_,:%-%(%) ]*)"')
    or x11:match('\n%s*Option%s+"Xkb' .. xname .. '"%s+"([^"\n]*)"')
    or vc:match("\nXKB" .. name:upper() .. '="?([^"\n]*)')
  return v ~= "" and v or nil
end
local console = { uk = "gb", ["la-latin1"] = "latam", ["sv-latin1"] = "se", ["dk-latin1"] = "dk", slovene = "si", croat = "hr", trq = "tr", trf = "tr", jp106 = "jp" }
local map = vc:match('\nKEYMAP="?([%w_%-]+)') or ""
local layout = kb("layout", "Layout") or console[map] or map:match("^(%l%l)$") or map:match("^(%l%l)[%-_]") or "us"
local variant = kb("variant", "Variant") or ""
if not ("," .. layout .. ","):find(",us,", 1, true) then
  local _, n = layout:gsub(",", "")
  local _, m = variant:gsub(",", "")
  layout = layout .. ",us"
  variant = variant .. string.rep(",", n - m + 1)
end

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
-- la misma señal que el escritorio, para que el monitor no la busque de nuevo al entrar
for name, mode, pos, scale, turn, vrr, bits in read(state .. "/theme/monitors"):gmatch("([%w%-_]+) ([%w%.@]+) ([%w%-]+) ([%d%.]+) (%d) (%d) (%d+)\n") do
  hl.monitor({ output = name, mode = mode, position = pos, scale = scale, transform = tonumber(turn), vrr = tonumber(vrr), bitdepth = tonumber(bits) })
end
hl.config({
  input = { kb_layout = layout, kb_variant = variant, kb_options = kb("options", "Options") or "", follow_mouse = 1, touchpad = { tap_to_click = true } },
  animations = { enabled = false },
  misc = { background_color = "rgb(" .. (theme:match('"surface"%s*:%s*"#(%x%x%x%x%x%x)"') or "000000") .. ")", disable_hyprland_logo = true, disable_splash_rendering = true, disable_watchdog_warning = true, key_press_enables_dpms = true, mouse_move_enables_dpms = true },
  ecosystem = { no_update_news = true, no_donation_nag = true },
})
hl.env("QT_QPA_PLATFORM", "wayland")
hl.env("XDG_CACHE_HOME", state .. "/run/cache")

-- si la interfaz se cae, se intenta tres veces; a la tercera se deja dicho (run/bad) y el guion arranca la pantalla anterior
hl.on("hyprland.start", function()
  hl.exec_cmd([[n=0; while :; do quickshell -p ']] .. qml .. [[' && break; n=$((n + 1)); [ $n -ge 3 ] && { : > ']] .. state .. [[/run/bad'; break; }; sleep .5; done; hyprctl dispatch 'hl.dsp.exit()']])
end)
