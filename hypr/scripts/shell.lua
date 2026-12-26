hl.on("hyprland.start", function()
    hl.exec_cmd("awww-daemon")
    hl.exec_cmd("/usr/lib/polkit-kde-authentication-agent-1")
    hl.exec_cmd("sh ~/.config/quickshell/YukiLock/enable-sleep-lock.sh")
    hl.exec_cmd("env YUKILOCK_DAEMON=1 qs -c YukiLock")
    hl.exec_cmd("sh ~/.local/bin/yuki-start")
    hl.exec_cmd("python3 ~/.config/hypr-yukishell/scripts/yukishell-autostart.py run")   -- Settings -> Applications -> Open at Login
end)

local qs = "qs -c YukiShell ipc call "
local keys = require("scripts.keys")
local bind, section = keys.bind, keys.section

section("YukiShell")
bind("SUPER + Z",       hl.dsp.exec_cmd(qs .. "settings toggle"), "System Settings")
bind("SUPER + V",       hl.dsp.exec_cmd(qs .. "spotlight clipboard"), "Clipboard History")
bind("SUPER + period",  hl.dsp.exec_cmd(qs .. "spotlight emoji"), "Emoji Picker")
bind("SUPER + Space",   hl.dsp.exec_cmd(qs .. "spotlight toggle"), "Spotlight")
-- The switcher commits when Alt goes up. A fast Alt+Tab lets go of Alt before the switcher holds the keyboard, so Hyprland reports
-- the release too (non_consuming: apps still get it); the numbers pair each release with its press however the qs calls are ordered
local swSeq, swHeld = os.time(), false
bind("ALT + TAB",       function() swSeq = swSeq + 1; swHeld = true; hl.exec_cmd(qs .. "switcher press " .. swSeq) end, "Switch Windows", { fixed = true })
local function swRelease()
    if not swHeld then return end
    swHeld = false
    hl.exec_cmd(qs .. "switcher release " .. swSeq)
end
hl.bind("ALT_L", swRelease, { release = true, non_consuming = true, ignore_mods = true })
hl.bind("ALT_R", swRelease, { release = true, non_consuming = true, ignore_mods = true })
bind("CTRL + ALT + W",  hl.dsp.exec_cmd(qs .. "wallpapers toggle"), "Wallpapers")
bind("SUPER + G",       hl.dsp.exec_cmd(qs .. "gaming toggle"), "Game Mode")
bind("SUPER + comma",   hl.dsp.exec_cmd(qs .. "notifications open"), "Notifications")
bind("SUPER + A",       hl.dsp.exec_cmd(qs .. "controlcenter toggle"), "Control Center")
bind("SUPER + SHIFT + N", hl.dsp.exec_cmd(qs .. "quicknote toggle"), "Quick Note")   -- Super+N moves focus down (binds.lua)
bind("SUPER + ALT + Escape", hl.dsp.exec_cmd(qs .. "forcequit toggle"), "Force Quit Applications")
bind("SUPER + D",       hl.dsp.exec_cmd(qs .. "windows desktop"), "Show Desktop")
bind("SUPER + ALT + up",   hl.dsp.exec_cmd(qs .. "missioncontrol toggle"), "Mission Control")
bind("SUPER + ALT + down", hl.dsp.exec_cmd(qs .. "missioncontrol appActive"), "App Exposé")
bind("SUPER + CTRL + F", hl.dsp.exec_cmd(qs .. "tile to fill"), "Fill")
bind("SUPER + CTRL + C", hl.dsp.exec_cmd(qs .. "tile to center"), "Center")
bind("SUPER + CTRL + ALT + left",  hl.dsp.exec_cmd(qs .. "tile to left"), "Tile Left Half")
bind("SUPER + CTRL + ALT + right", hl.dsp.exec_cmd(qs .. "tile to right"), "Tile Right Half")
bind("SUPER + CTRL + ALT + up",    hl.dsp.exec_cmd(qs .. "tile to top"), "Tile Top Half")
bind("SUPER + CTRL + ALT + down",  hl.dsp.exec_cmd(qs .. "tile to bottom"), "Tile Bottom Half")
bind("SUPER + CTRL + R", hl.dsp.exec_cmd(qs .. "tile to restore"), "Return to Previous Size")
-- `start`: as soon as Hyprland recognises the swipe, not when the fingers lift; a global shortcut of the shell, so no process starts
hl.gesture({ fingers = 3, direction = "up", action = { start = function() hl.dispatch(hl.dsp.global("yukishell:missionControl")) end } })
hl.gesture({ fingers = 3, direction = "down", action = { start = function() hl.dispatch(hl.dsp.global("yukishell:appExpose")) end } })

bind("SUPER + slash",   hl.dsp.exec_cmd(qs .. "settings pane keyboard"), "Keyboard Shortcuts")

section("Screenshots and Recording")
bind("PRINT",           hl.dsp.exec_cmd(qs .. "screenshot region"), "Screenshot a Region")
bind("SHIFT + PRINT",   hl.dsp.exec_cmd(qs .. "screenshot screen"), "Screenshot the Screen")
if not keys.overridden("Screenshot a Region") then bind("SUPER + SHIFT + S", hl.dsp.exec_cmd(qs .. "screenshot region"), "Screenshot a Region", { fixed = true }) end   -- keyboards without Print
bind("CTRL + PRINT",    hl.dsp.exec_cmd(qs .. "screenshot window"), "Screenshot a Window")
bind("SUPER + ALT + R", hl.dsp.exec_cmd(qs .. "actions recording"), "Start or Stop Screen Recording")
bind("SUPER + ALT + C", hl.dsp.exec_cmd(qs .. "actions pickColor"), "Pick Color")
bind("SUPER + SHIFT + T", hl.dsp.exec_cmd(qs .. "actions liveText"), "Copy Text from Screen")

local function hw(action, fallback)
    return "sh -c '" .. qs .. "hardware " .. action .. " >/dev/null 2>&1 || " .. fallback .. "'"
end
section("Media and Hardware")
local hwkeys = {
    { "XF86AudioRaiseVolume",  hw("volumeUp",       "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),   true,  desc = "Change Volume" },
    { "XF86AudioLowerVolume",  hw("volumeDown",     "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),        true,  desc = "Change Volume" },
    { "XF86AudioMute",         hw("mute",           "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),       false, desc = "Mute Sound" },
    { "XF86AudioMicMute",      hw("micMute",        "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),     false, desc = "Mute Microphone" },
    { "XF86MonBrightnessUp",   hw("brightnessUp",   "yuki-brightness step +5"),                         true,  desc = "Screen Brightness" },
    { "XF86MonBrightnessDown", hw("brightnessDown", "yuki-brightness step -5"),                     true,  desc = "Screen Brightness" },
    { "XF86KbdBrightnessUp",   "brightnessctl -q -d '*kbd_backlight*' set 10%+",                         true,  desc = "Keyboard Brightness" },
    { "XF86KbdBrightnessDown", "brightnessctl -q -d '*kbd_backlight*' set 10%-",                         true,  desc = "Keyboard Brightness" },
    { "XF86AudioPlay",         "playerctl play-pause",                                                   false, desc = "Play or Pause" },
    { "XF86AudioPause",        "playerctl pause",                                                        false, desc = "Play or Pause" },
    { "XF86AudioNext",         "playerctl next",                                                         false, desc = "Next or Previous Track" },
    { "XF86AudioPrev",         "playerctl previous",                                                     false, desc = "Next or Previous Track" },
}
for _, k in ipairs(hwkeys) do
    pcall(hl.unbind, k[1])
    bind(k[1], hl.dsp.exec_cmd(k[2]), k.desc, { locked = true, repeating = k[3], fixed = true })
end

-- Caps Lock shows its state; the key keeps working as it does. On release: by then the keyboard has the new state
hl.bind("Caps_Lock", hl.dsp.exec_cmd(qs .. "hardware capsLock"), { release = true, non_consuming = true, ignore_mods = true })

section("System")

-- locked: works while the session is locked too, so a crashed lock screen can be brought back (allow_session_lock_restore)
bind("SUPER + L",       hl.dsp.exec_cmd("sh ~/.config/quickshell/YukiLock/lock-via-ipc.sh"), "Lock Screen", { locked = true })

keys.flush()
