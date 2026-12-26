hl.env("XMODIFIERS", "@im=fcitx")
hl.env("QT_IM_MODULE", "fcitx")
hl.env("SDL_IM_MODULE", "fcitx")
hl.env("GLFW_IM_MODULE", "ibus")

hl.on("hyprland.start", function()
    -- with Fcitx 5 in Settings -> Applications -> Open at Login, its switch there decides
    local f = io.open((os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") or "") .. "/.config") .. "/autostart/org.fcitx.Fcitx5.desktop")
    if f then f:close() else hl.exec_cmd("fcitx5 -d --replace") end
end)
