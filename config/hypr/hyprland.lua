-- Mosaiku en Hyprland 0.57+
-- Lo que se cambia en Ajustes vive en ~/.local/state/mosaiku/hypr.lua y se carga al final: manda sobre esto.
-- Para lo tuyo está config/user.lua: las actualizaciones no lo tocan.
local home = os.getenv("HOME")
local function try(path)
  local f = io.open(path, "r")
  if not f then return false end
  f:close()
  local ok, err = pcall(dofile, path)
  if not ok then hl.exec_cmd("notify-send -u critical 'Mosaiku' 'Error en " .. path:gsub("'", "") .. "'") end
  return ok
end

require("config/env")
require("config/look")
require("config/rules")
try(home .. "/.config/hypr/config/carried.lua")
if not try(home .. "/.local/state/mosaiku/hypr.lua") then
  -- sin el archivo generado: lo mínimo para no quedarse sin manos
  hl.bind("SUPER + Return", hl.dsp.exec_cmd("kitty || foot || alacritty"))
  hl.bind("SUPER + Q", hl.dsp.window.close())
  hl.bind("SUPER + SHIFT + E", hl.dsp.exit())
end
try(home .. "/.config/hypr/config/user.lua")

hl.on("hyprland.start", function()
  local env = "dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE PATH"
  if io.open(home .. "/.local/bin/mosaiku-browser") then env = env .. " BROWSER GH_BROWSER" end
  hl.exec_cmd(env)
  hl.exec_cmd(home .. "/.local/bin/mosaiku session")
end)
