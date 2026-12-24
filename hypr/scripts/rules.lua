hl.window_rule({ name = "suppress-maximize", match = { class = ".*" }, suppress_event = "maximize" })

-- float = false: Hyprland already floats dialogs (a parent window, modal, fixed size, X11 dialog types) before rules run; they keep their own size
FLOAT_NEW_RULE = hl.window_rule({ name = "float-new-windows", match = { class = ".*", float = false }, float = true, center = true, size = "900 560" })

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})

hl.window_rule({ name = "float-pavucontrol", match = { class = "^(org.pulseaudio.pavucontrol|pavucontrol)$" }, float = true })
-- size = "": these open small windows that don't say they're dialogs (the polkit prompt has no parent; GTK3 drops a hidden main
-- window as parent, like Proton VPN's Quit from the tray), so they keep their own size instead of the 900x560 above
hl.window_rule({ name = "float-polkit",      match = { class = "^(org.kde.polkit-kde-authentication-agent-1)$" }, float = true, size = "" })
hl.window_rule({ name = "float-utilities",   match = { class = "^(protonvpn-app|nm-connection-editor|blueman-manager|org\\.gnome\\.Calculator|org\\.kde\\.kcalc|qalculate-gtk|io\\.github\\.Qalculate\\.qalculate-gtk|org\\.kde\\.kdeconnect.*|org\\.gnome\\.Characters)$" }, float = true, center = true, size = "" })
hl.window_rule({ name = "pip-float",         match = { title = "^(Picture-in-Picture)$" }, float = true, pin = true })

hl.window_rule({
    name  = "float-video-players",
    match = { class = "^(mpv|vlc|org\\.videolan\\.VLC)$" },
    float = true,
    center = true,
    size = "900 560",
})

hl.window_rule({
    name  = "float-image-viewer",
    match = { class = "^(swayimg)$" },
    float = true,
    center = true,
    size = "900 560",
})

hl.window_rule({
    name  = "float-file-pickers",
    match = { class = "^(xdg-desktop-portal-gtk|xdg-desktop-portal-kde|org\\.freedesktop\\.impl\\.portal\\.desktop\\.(gtk|kde)|zenity|org\\.gnome\\.Zenity|kdialog|yad)$" },
    float = true,
    center = true,
    size = "1000 680",
})
hl.window_rule({
    name  = "float-file-dialogs",
    match = { title = "^(Open Files?|Open Folder|Save Files?|Save As|Select (a )?([Ff]iles?|[Ff]olders?)|File Upload|Choose Files?|Choose a [Ff]ile)$" },
    float = true,
    center = true,
    size = "1000 680",
})

hl.window_rule({
    name  = "yukishell-picker",
    match = { class = "^org\\.quickshell$", title = "^YukiShell Picker$" },
    float = true,
    center = true,
    size = "1120 740",
})

hl.window_rule({
    name  = "glass-kitty",
    match = { class = "^(kitty|dash-.*)$" },
    opacity  = "1.0 override 1.0 override",
    xray     = false,
    rounding = 20,
})

for i = 1, 10 do
    hl.workspace_rule({ workspace = tostring(i), persistent = true })
end

hl.window_rule({
    name  = "yukishell-settings",
    match = { class = "^org\\.quickshell$", title = "^YukiShell Settings$" },
    float = true,
    center = true,
    size = "800 880",
    min_size = "640 480",
})

-- Chromium windows tile even with "Open windows floating" on (Super+W, tabs dragged out); the one-shot rule below wins for links
hl.window_rule({
    name  = "tile-chromium",
    match = { class = "^[Cc]hromium$" },
    tile = true,
})
-- ...except the windows a page opens (window.open: sign-in popups such as Google's account chooser). Chromium shows those before
-- their page loads, titled "Untitled", while its own windows open as "New Tab" or with their page's title. They float at the
-- size of a sign-in page (Hyprland sizes the window for its tile before the title is known, so its own size is lost).
-- shortcut: matches Chromium's English UI only; add the word for its language if that ever changes
hl.window_rule({ name = "float-chromium-popups", match = { class = "^[Cc]hromium$", initial_title = "^Untitled - Chromium$" }, float = true, center = true, size = "500 640" })

hl.layer_rule({ name = "yukibarbg", match = { namespace = "^yukibarbg$" }, blur = true, ignore_alpha = 0.05, no_anim = true })
hl.layer_rule({ name = "yukicursor", match = { namespace = "^yukicursor$" }, no_anim = true })   -- shake to find: the big cursor
hl.layer_rule({ name = "yukishell-clock-alert", match = { namespace = "^yukishell-clock-alert$" }, blur = true, ignore_alpha = 0.45 })
hl.layer_rule({ name = "yukipolkit", match = { namespace = "^yukipolkit$" }, blur = true, ignore_alpha = 0.6, no_anim = true })   -- the password sheet
hl.layer_rule({ name = "yukinote", match = { namespace = "^yukinote$" }, blur = true, ignore_alpha = 0.6 })   -- Quick Note

-- Games keep out of the 900x560 floating size (a game can set itself up at the size it first gets and break): they open as
-- Hyprland would open them. Steam starts every game, native or Proton, with SteamAppId / SteamGameId in its environment; Proton
-- windows are also steam_app_<id>. A rule can't see that, and a tag dispatched now lands after the rules ran, so the float rule is
-- switched off from the moment the game's window gets its class until the rules have run for it.
local gameHeld = {}   -- game windows on their way to the screen
local function isSteamGame(w)
    if w.class:match("^steam_app_%d+$") or w.class == "gamescope" then return true end
    local f = w.pid and w.pid > 0 and io.open("/proc/" .. w.pid .. "/environ", "rb")
    if not f then return false end
    local env = "\0" .. (f:read("a") or "")
    f:close()
    return env:find("\0SteamAppId=", 1, true) ~= nil or env:find("\0SteamGameId=", 1, true) ~= nil
end
-- games outside Steam with their own window class: Roblox through Sober, Minecraft, osu!, Wine games
local gameClasses = { "^org%.vinegarhq%.sober$", "^sober$", "^robloxplayer", "^minecraft", "^com%.mojang", "^osu!?$", "%.exe$" }
local function isGame(w)
    local cls = (w.class or ""):lower()
    for _, p in ipairs(gameClasses) do if cls:match(p) then return true end end
    return isSteamGame(w)
end
local function releaseGame(addr)
    if not gameHeld[addr] then return end
    gameHeld[addr] = nil
    if next(gameHeld) == nil then FLOAT_NEW_RULE:set_enabled(true) end
end
hl.on("window.class", function(w)
    if w.mapped or gameHeld[w.address] then return end
    if next(gameHeld) == nil and not FLOAT_NEW_RULE:is_enabled() then return end   -- "Open windows floating" is off
    if not isGame(w) then return end
    gameHeld[w.address] = true
    FLOAT_NEW_RULE:set_enabled(false)
    hl.timer(function() releaseGame(w.address) end, { timeout = 1000, type = "oneshot" })   -- a window that never shows (Wine makes hidden ones)
end)
hl.on("window.open_early", function(w) releaseGame(w.address) end)
hl.on("window.destroy", function(w) if w then releaseGame(w.address) end end)

FLOAT_CHROMIUM_RULE = hl.window_rule({
    name  = "float-chromium-once",
    enabled = false,
    match = { class = "^[Cc]hromium$" },
    float = true,
    center = true,
    size = "900 560",
})
