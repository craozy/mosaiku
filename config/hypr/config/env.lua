hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("NIXOS_OZONE_WL", "1")
hl.env("PATH", os.getenv("HOME") .. "/.local/bin:" .. (os.getenv("PATH") or "/usr/bin"))
-- Zen en primer plano bloquea a quien abre el navegador esperando que salga (gh, xdg-open): el lanzador lo suelta al instante
local _browser = os.getenv("HOME") .. "/.local/bin/mosaiku-browser"
if io.open(_browser) then
    hl.env("BROWSER", _browser)
    hl.env("GH_BROWSER", _browser)
end
