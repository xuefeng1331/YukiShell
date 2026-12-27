<p align="center"><img src="shell/YukiShell/assets/yukishell-logo.png" width="128" alt="YukiShell"></p>

<h1 align="center">YukiShell</h1>

<p align="center">
  A Catppuccin Mocha rice for Hyprland, with its own desktop shell built on Quickshell.<br>
  Forked and maintained by <a href="https://github.com/xuefeng1331">雪風 (@xuefeng1331)</a>
</p>

<p align="center">
  <a href="https://github.com/xuefeng1331/YukiShell/wiki"><b>📖 Wiki</b></a> ·
  <a href="https://github.com/xuefeng1331/YukiShell/releases">Releases</a> ·
  <a href="https://github.com/xuefeng1331/YukiShell/issues">Issues</a>
</p>

---

<p align="center"><a href="https://github.com/xuefeng1331/YukiShell/releases/download/v3.0.2/yukishell-a-day-in-glass.mp4"><img src="docs/screenshots/day.jpg" alt="The same desktop at dawn, noon, dusk and night. The glass takes its colours from the wallpaper"></a></p>

<p align="center">
  🎬 <a href="https://github.com/xuefeng1331/YukiShell/releases/download/v3.0.2/yukishell-a-day-in-glass.mp4"><b>A day in glass</b></a> (45 s, 32 MB) ·
  <a href="https://github.com/xuefeng1331/YukiShell/releases/download/v3.0.2/yukishell-showcase.mp4"><b>Quick tour</b></a> (32 s, 27 MB)<br>
  <sub>Too lazy to watch? Fair. The pictures are right here.</sub>
</p>

<table>
<tr>
<td width="50%" align="center"><img src="docs/screenshots/spotlight-files.jpg" alt="Spotlight finding a picture and showing a preview of it"><br><sub>Spotlight finds your files</sub></td>
<td width="50%" align="center"><img src="docs/screenshots/spotlight-define.jpg" alt="Spotlight explaining the word serendipity"><br><sub>It knows English words too</sub></td>
</tr>
<tr>
<td width="50%" align="center"><img src="docs/screenshots/control-center.jpg" alt="The Control Center open over the desktop"><br><sub>Control Center</sub></td>
<td width="50%" align="center"><img src="docs/screenshots/reply.jpg" alt="Typing a reply inside a notification"><br><sub>Reply right in the notification</sub></td>
</tr>
<tr>
<td width="50%" align="center"><img src="docs/screenshots/widget-gallery.jpg" alt="The Widget Gallery with three sizes of the weather widget"><br><sub>Widget Gallery: pick one, pick a size</sub></td>
<td width="50%" align="center"><img src="docs/screenshots/settings.jpg" alt="The Appearance page in System Settings"><br><sub>System Settings, in seven languages</sub></td>
</tr>
<tr>
<td width="50%" align="center"><img src="docs/screenshots/mission-control.jpg" alt="Mission Control showing three open windows"><br><sub>Mission Control</sub></td>
<td width="50%" align="center"><img src="docs/screenshots/lock.jpg" alt="The lock screen with a glass clock and the music player"><br><sub>Lock screen</sub></td>
</tr>
<tr>
<td width="50%" align="center"><img src="docs/screenshots/dock.jpg" alt="The Dock with minimized windows as small live previews"><br><sub>Dock, with minimized windows as live previews</sub></td>
<td width="50%" align="center"><img src="docs/screenshots/desktop-night.jpg" alt="The desktop with widgets at night"><br><sub>The desktop at night</sub></td>
</tr>
</table>

<p align="center"><img src="docs/screenshots/dashboard.png" alt="The dashboard (Super+Alt+D): fastfetch, a clock and the cava visualizer, tiled over Liquid Glass kitty"></p>

This is the desktop I use every day. It started as a fork of [MacShell](https://github.com/0-ss/MacShell) by
[Rickky](https://github.com/0-ss) and [vSuol](https://github.com/vsoultann). Then I kept changing things, and now it has its own name,
its own config folders, its own installer and its own Settings app. The two don't touch each other anymore, so updating one can't break
the other.

What you get:

- **YukiShell**: the menu bar, Dock, Spotlight, Control Center, desktop widgets, notifications and a Settings app. All of it is glass.
- **YukiLock**: the lock screen, plus a login screen that looks the same (it uses greetd)
- Configs that match, for Hyprland (Lua), kitty, fish, fastfetch, btop, cava, GTK 3/4 and Qt/KDE apps

The colours are mauve and pink. There is a lot of glass. You can also have a moving wallpaper, because why not.

The newest version is **v3.0.2**. It fixes closed apps that wouldn't leave the Force Quit window, and v3.0 was the big one: a Widget Gallery with six new widgets,
replies right in the notification, money and English words in Spotlight, and a Storage page that cleans up your disk. There's a security
fix in there too, so please update. See what's new in [v3.0.2](https://github.com/xuefeng1331/YukiShell/releases/tag/v3.0.2) and
[v3.0](https://github.com/xuefeng1331/YukiShell/releases/tag/v3.0).

## Contents

This page has the basics. The **[wiki](https://github.com/xuefeng1331/YukiShell/wiki)** has the rest: every part of the desktop, every
Settings page, every command, and what to do when something breaks.

- [Requirements](#requirements)
- [Installing](#installing)
- [After you log in](#after-you-log-in)
- [Keybinds](#keybinds)
- [What's in it](#whats-in-it)
- [Configuring it](#configuring-it)
- [Things that conflict with it](#things-that-conflict-with-it)
- [Files](#files)
- [Q&A](#qa)
- [Working on it](#working-on-it)
- [Credits and license](#credits-and-license)

## Requirements

My PC runs **CachyOS** with **Hyprland 0.57**, **Quickshell 0.3.2** (Qt 6) and an **NVIDIA** card, so that's what I test on. Other
distros based on Arch should work too. The package names here are the Arch ones. **The installer gets all of them for you**, the
tables are only here so you know what you're installing.

**You need these.** Without them you get a black screen and regret:

| Package | Why |
| --- | --- |
| `hyprland` | 0.56 or newer, using the **Lua config** (`~/.config/hypr/hyprland.lua`). The old `hyprland.conf` format is not supported. |
| `quickshell` | runs YukiShell and YukiLock |
| `kitty`, `fish` | the terminal and the shell the configs are written for |

**You really want these too**, or it will look wrong:
`adw-gtk-theme papirus-icon-theme qt6ct breeze ttf-jetbrains-mono-nerd` and the **Bibata-Modern-Classic** cursor.

**These are optional.** Each one turns on a feature. If you don't have it, that feature stays off and everything else still works:

| Package | What it's for |
| --- | --- |
| `grim`, `slurp` | screenshots |
| `tesseract`, `tesseract-data-eng` | Live Text: copy the text in a part of the screen (`Super+Shift+T`; add `tesseract-data-vie`, `-jpn` ... for your language) |
| `imagemagick` | cropping your profile picture, a picture as the menu bar logo, light/dark wallpaper blends |
| `awww`, `mpvpaper`, `ffmpeg`, `jq` | still and animated wallpapers |
| `wl-clipboard`, `cliphist` | copying, clipboard history (`Super+V`) |
| `playerctl`, `cava` | Now Playing widget, media keys, the audio visualizer |
| `mpv-mpris` | mpv in the Now Playing widget and on the media keys (mpv has no MPRIS support of its own) |
| `networkmanager`, `bluez-utils` | Wi-Fi and Bluetooth menus |
| [LibrePods](https://github.com/librepods-org/librepods) | the AirPods menu: battery, Noise Control, Conversation Awareness (needs a LibrePods with its `librepods.sock` socket, [librepods#934](https://github.com/librepods-org/librepods/pull/934)) |
| `wireplumber`, `pipewire` | volume, UI sounds |
| `brightnessctl`, `ddcutil` | brightness for laptops / for external monitors over DDC/CI |
| `hyprsunset` | Night Shift |
| `power-profiles-daemon` | power mode |
| `inotify-tools` | wallpaper folders refresh by themselves |
| `wtype` | typing emoji from Spotlight |
| `fcitx5`, `fcitx5-bamboo`, `fcitx5-chinese-addons` | Vietnamese and Chinese typing |
| `python-gobject` | apps that open at login, and the input method icon on the menu bar follows `Ctrl+Space` right away |
| `pacman-contrib` | clearing old package versions in *Settings → Storage* |
| `dolphin`, `chromium` | the default file manager and browser (`Super+E`, `Super+W`) |
| `swayimg` | the image viewer: pictures open with just the picture, floating and centred |
| `python-numpy` | only used once, to generate the UI sound effects |

Too long, didn't read? Same. Run `tools/doctor` and it tells you what's missing on your PC and what won't work without it.

## Installing

Two lines, on anything based on Arch:

```sh
curl -LO https://github.com/xuefeng1331/YukiShell/raw/main/install.sh
bash install.sh
```

Say yes, choose how you want to log in, type your password once, then go make a coffee. When it's done it asks to restart, and after
that YukiShell is ready.

This is what it does while you're away:

1. **Downloads YukiShell** to `~/hypr-yukishell`.
2. **Updates your system and installs the packages** from the tables above. Things that are only in the AUR go through `paru` or `yay`
   (if you have neither, it builds `yay`). If a package can't be installed, for example because it conflicts with one you have, it skips
   it and tells you at the end.
3. **Links the configs** into `~/.config` and the `yuki-*` commands into `~/.local/bin`. If you already have a file there, it's renamed
   to `<name>.pre-rice`. Your files are not deleted.
4. Makes `~/.config/hypr/hyprland.lua`, or adds **one `require` block** to the one you have (the backup is `hyprland.lua.pre-rice`).
5. Sets the GTK, Qt and btop themes, makes the UI sounds and builds a small plugin called **YukiVideo** (`tools/build-plugins`). With
   the plugin, a moving wallpaper is decoded once for all the glass. Without it, every window decodes its own copy.
6. Turns on Bluetooth and the power mode service if it just installed them. If this is your first install and you were on bash, it also
   makes fish your shell.
7. If you have no login screen, it asks what you want: **YukiShell's login screen** (looks like the lock screen, installs greetd),
   **SDDM**, **Hyprland starting by itself** when you log in on the first text console, or nothing. If you already have a login screen,
   choose Hyprland in its session menu once.
   YukiShell's login screen lists your accounts and desktop sessions if there is more than one. It also has Sleep, Restart and Shut Down,
   and uses each account's own keyboard layout. You can sync and update it in *Settings → Lock Screen → Login screen*.
8. Runs `tools/doctor` and asks to restart. If you're already in Hyprland, the shell just starts.

You can run it again any time, like after pulling new changes. It only asks for your password if something is missing.
`./install.sh --yes` asks you nothing (it won't touch your login screen or restart). `./install.sh --doctor` only checks and changes
nothing.

Changed your mind? `./install.sh --uninstall` removes the links and the text console autostart, and puts your `*.pre-rice` files back.
Your packages and settings stay. `./install.sh --remove-login-screen` removes YukiShell's login screen and gives greetd its old
settings back.

### Updating

Run `yukishell update`, or press *Update* in *Settings → About*. It downloads the new version, installs what's new and restarts the
shell.

After a Qt update, run `tools/build-plugins` again.

Still on v1.5 or older? Wow, hi. Run `./install.sh` once. The Lua folder moved from `hypr/rice` to `hypr/scripts`, and the installer
fixes the `require` line in your `hyprland.lua` and the old link.

## After you log in

Choose Hyprland on your login screen, or type `start-hyprland` on a text console. The shell starts by itself. `yuki-start` keeps an eye
on it and starts it again if it crashes.

Your monitor uses its preferred mode. You can change that in *Settings → Displays*.

## Keybinds

`Super` is the main key (the one with the Windows logo, we don't talk about it). You can change every shortcut in **System Settings →
Keyboard → Keyboard Shortcuts**. The menus in the menu bar also show the shortcut next to each item.

**Apps and windows**

| Keys | What it does |
| --- | --- |
| `Super+Enter` | terminal |
| `Super+Shift+Enter` | floating terminal |
| `Super+W` / `Super+E` | Chromium / Dolphin (Dolphin opens tiled: full screen on an empty workspace, beside your other windows otherwise) |
| `Super+Shift+W` / `Super+Shift+E` | floating Chromium / Dolphin, centred |
| `Super+Q` | close window |
| `Super+Shift+Q` | force quit (kills an app that stopped responding) |
| `Super+Alt+Esc` | pick an app to force quit from a list |
| `Super+F` | fullscreen (press again to go back) |
| `Super+Shift+F` | maximize, keeping the bar and gaps |
| `Super+Alt+Space` | toggle floating (new windows open floating, centred; *Settings → Desktop & Dock → Open windows floating*) |
| `Super+C` | centre a floating window |
| `Super+Ctrl+Alt+Arrows` | tile the window into the left / right / top / bottom half (quarters: hover the green window button, *Settings → Desktop & Dock → Window buttons*, or the **Window** menu) |
| `Super+Ctrl+F` / `Super+Ctrl+C` / `Super+Ctrl+R` | fill the screen / centre / return to the size it had before |
| `Super+Shift+P` | pin a floating window to every workspace |
| `Super+M` / `Super+Shift+M` | minimize / bring minimized windows back |
| `Super+Alt+S` | hide the focused window (again: the next one); with nothing focused, bring them all back |
| `Super+D` | show the desktop (again: go back) |
| `Super+Shift+Tab` | terminal see-through: solid → glass → clear (terminals only) |
| `Super+Alt+D` | dashboard (fastfetch, clock, cava) |

**Moving around**

| Keys | What it does |
| --- | --- |
| `Super+1…0` | go to workspace 1–10 |
| `Super+Shift+1…0` | move the window there and follow it |
| `Super+Alt+1…0` | send the window there and stay where you are |
| `Super+Shift+PgDn` / `PgUp` | move the window to the next / previous workspace |
| `Super+Shift+O` | move the window to the next monitor |
| `Super+Scroll` | next / previous workspace |
| `Super+Tab` | back to the previous workspace |
| `Super+Alt+Up` / `Super+Alt+Down` (or three fingers up / down) | Mission Control / every window of the current app |
| `Super+Arrows` (or `H` `K` `N`) | move focus |
| `Super+Shift+Arrows` | swap with the neighbouring window |
| `Super+Ctrl+Arrows` | resize from the keyboard (hold it) |
| `Super+Left / Right mouse` | drag / resize a window |

**Shell**

| Keys | What it does |
| --- | --- |
| `Super+Space` | Spotlight (type `!help` in it to see everything it understands) |
| `Super+V` / `Super+.` | clipboard history / emoji |
| `Super+A` | Control Center |
| `Super+,` | notifications |
| `Super+Z` | System Settings |
| `Super+/` | every keyboard shortcut (Settings → Keyboard) |
| `Alt+Tab` | window switcher |
| `Ctrl+Alt+W` | wallpaper picker |
| `Print` (or `Super+Shift+S`) / `Shift+Print` / `Ctrl+Print` | screenshot a region / the screen / a window |
| `Super+Alt+R` | start / stop screen recording |
| `Super+Shift+T` | Live Text: copy the text in a part of the screen |
| `Super+Alt+C` | colour picker |
| `Super+G` | Game Mode (the shell drops its effects while you play) |
| `Super+L` | lock |
| `Super+Shift+R` | restart the shell |
| `Super+Shift+C` | reload the Hyprland config |

There is no key to quit Hyprland, restart or shut down. I've hit those by accident before. They're in the menus and you have to click
twice.

## What's in it

**Glass on everything.** The menus, the Dock, the widgets and Settings bend and blur what's behind them. It's always the dark look with
white text. If your wallpaper is a video, the video plays *inside* the glass too, in sync with the desktop. You can see your windows
through the Dock at 60 fps, and a see-through terminal is still see-through in there.

**Moving wallpapers.** Any video works. It plays at its own frame rate, up to 60 fps, and gets smoothed to match your monitor, so it
doesn't stutter at 100 or 144 Hz. The picture frame button in the menu bar pauses it. Game Mode stops it for you. On a laptop, turn on
*Settings → Wallpaper → Pause behind windows* and your battery will thank you.

**A Dock that knows when to leave.** In *Settings → Desktop & Dock* you choose when it hides:

- **Smart**: when a tiled window needs the space
- **Windows**: when there is any window on the workspace, floating ones too
- **Always**: it stays hidden until you touch the bottom edge
- **Never**: it's always there, and windows leave room for it

You can pin your own apps, or make a custom one with your own name, command and icon. Folders can live in the Dock too, and if you drop a
file on an app, the app opens it.

**Widgets in many sizes.** Weather, Calendar, Clock, Now Playing, Notes, Reminders, Alarms, Batteries, Stocks and your own pictures can sit
on the desktop. Right-click the desktop and choose *Edit Widgets…*. The Widget Gallery opens and shows you a live preview of each one. Then
drag them around, and drag a corner to resize them, from 1×1 to 4×4. They don't just get bigger, the layout changes with the shape. The
clock can be flip tiles, a moving seconds bar or an analog face. The weather can be a list of hours, the whole week, or one big "now" panel.

**A music widget that shows off a bit.** The album art lights up the card in its own colours, covers fade into each other, and the
title slides over when the song changes. With *Living artwork*, the cover sinks back when you pause and jumps forward when you play. The
visualizer (needs `cava`) can have up to 128 columns. It glows at the bottom of the card or sits behind the buttons, and it freezes when
the song is paused. All of this is in *Settings → Widgets*.

**A Spotlight that knows things.** `100 usd in vnd` gives you today's rate, `define serendipity` tells you what the word means, and the name
of a Settings page takes you there. For money it only downloads the list of rates, so nobody sees your amount. The online dictionary does
see your word.

**Your accent colour on everything.** Turn on *Settings → Appearance → Tint the interface* and the panels, Control Center, Settings and
widgets all use your colour. Icons and sliders follow it too. One *Blur* slider changes how frosted all the glass is.

**Your own cursor.** *Settings → Cursor* shows a preview of every cursor theme you have. You can add one you downloaded, change its size,
and hide it while you type or when you don't move it. There are switches for focus-follows-mouse, jump-to-window and a magnifier. GTK,
Qt/KDE and X apps use the same cursor.

**A Control Center you can move around.** Click *Edit Controls*, drag things where you want them, and drag a corner to resize them. Then
click *Save*, or *Cancel* if you made a mess. Next to the usual switches there is Lock Screen, Screenshot, Color Picker, Wallpapers,
System Settings, a Microphone slider and Power Mode.

**Small things I care about:**

- If you click a link in the shell (About, Help, Spotlight), you go to the browser window it opened in, even on another workspace.
- Any accent colour you want. Use a preset, the palette, or type a hex / RGB code.
- Workspace numbers can be Han (一 二 三), Japanese (イチ ニ サン), Korean (일 이 삼), Roman (I II III) or just 1 2 3. They can also
  follow your language (*Settings → Menu Bar*).
- You can turn **mouse acceleration off**. Yes, really off.
- If you don't have the hardware, you don't see it. No Wi-Fi card means no Wi-Fi tile.
- You can reply to a message right in its notification, if the app lets you.
- *Settings → Storage* shows what fills your disk and clears the junk. Yes, it's mostly old AUR builds. It always is.
- *Settings → General* puts all your settings in one file, so you can take them to your next PC.
- Wallpapers can come from as many folders as you like. New files show up by themselves.
- It has its own picture chooser with big thumbnails, so you don't need zenity or kdialog.
- `Super+Alt+S` hides the window you're using. Press it again to hide the next one. When no window is focused, it brings all of them back
  just like they were: same workspace, same size, same place. Good for when someone walks into your room.

**Seven languages.** *Settings → General → Language* changes everything right away: English, 简体中文, 繁體中文, 日本語, 한국어,
Tiếng Việt and Русский. Dates change too, also on the lock screen.

**Typing in other languages.** fcitx5 starts by itself. `Ctrl+Space` turns Vietnamese (Telex, `chaof` → `chào`) or Pinyin on and off. The
icon in the menu bar shows which one is on: a keyboard, **VI** or **拼**.

## Configuring it

Most things are in **System Settings** (`Super+Z`). This part is for the few things that live in files.

### Your monitor

*Settings → Displays* sets the resolution and refresh rate. It saves them in `~/.config/hypr-yukishell/yukishell/monitor-modes.tsv`, one
line per monitor (`HDMI-A-1`, a tab, `1920x1080@100`). If you need more than that, add your own rule to `hypr/scripts/monitor.lua`:

```lua
hl.monitor({
    output   = "DP-1",            -- from `hyprctl monitors`
    mode     = "2560x1440@144",
    position = "0x0",
    scale    = 1,
})
```

### Environment variables

Copy `shell/env.example` to `~/.config/hypr-yukishell/env` and uncomment what you need. `yuki-start` reads it before it starts the shell:

```sh
# icons for the Dock and Spotlight
export QS_ICON_THEME=Papirus-Dark

# old or weak GPU and the shell feels slow? try these one at a time
export QSG_RHI_BACKEND=opengl
#export QT_QUICK_BACKEND=software   # last resort, turns off Liquid Glass
```

Run `yuki-restart` after.

### Your own keybinds

Settings is the easy way. If you like doing things the hard way, add them to `hypr/scripts/binds.lua` with the `bind` helper, and they
show up in Settings too:

```lua
local bind = require("scripts.keys").bind

bind("SUPER + B", hl.dsp.exec_cmd("firefox"), "Open Firefox")
bind("SUPER + SHIFT + B", hl.dsp.exec_cmd("firefox --private-window"), "Private Firefox")
```

Changes you make in Settings go to `~/.config/hypr-yukishell/yukishell/keybinds.tsv`. It has one shortcut per line: the name, a tab, then
the keys. Leave the keys empty to turn a shortcut off:

```
Open Browser	SUPER + O
Dashboard	
```

### Settings files

The easy way: *Settings → General → Export…* puts everything in one file, and *Import…* brings it back.

System Settings saves everything as JSON. You can edit it by hand, copy it to another PC or keep it in your own dotfiles. If you edit a
file, run `yuki-restart` right after. The shell writes the file again every time you change a setting, so your edit would be lost.

It's all in one folder, `~/.config/hypr-yukishell/` (*Settings → About → Shell settings* opens it). Older versions put these folders
straight in `~/.config/`. The shell moves them for you and leaves a link in the old place.

| File | What's in it |
| --- | --- |
| `~/.config/hypr-yukishell/yukibar/settings.json` | menu bar, Spotlight, Control Center, notifications, Focus, sound, input, cursor, lock screen look, glass, language |
| `~/.config/hypr-yukishell/yukidock/settings.json` | the Dock: size, magnification, auto-hide, style |
| `~/.config/hypr-yukishell/yukidock/pinned.json` | the apps kept in the Dock (desktop file ids) |
| `~/.config/hypr-yukishell/yukiwidgets/settings.json` | the desktop widgets and the weather location |

Some keys you may want, in `~/.config/hypr-yukishell/yukibar/settings.json` (only add the ones you want to change):

```json
{
  "terminal": "kitty",
  "launcher": "",
  "filesCmd": "xdg-open \"$HOME\"",
  "accent": "#eeacbe",
  "wsNumerals": "han",
  "language": "auto",
  "showSeconds": true,
  "use24h": true,
  "floatNewWindows": true,
  "visColor": "white",
  "screenshotDir": "/home/you/Screenshots"
}
```

- `launcher`: empty means Spotlight. You can put `fuzzel`, `rofi -show drun` and so on.
- `wsNumerals`: `han`, `katakana`, `hangul`, `roman`, `numbers`, or `auto` to follow the language.
- `language`: `auto`, `en`, `zh_CN`, `zh_TW`, `ja`, `ko`, `vi` or `ru`.
- `visColor` (the audio visualizer): `white`, `art` (the colour of the album cover) or `accent`.

And in `~/.config/hypr-yukishell/yukidock/settings.json`:

```json
{
  "iconSize": 48,
  "magnification": 1.5,
  "hideMode": "windows",
  "dockStyle": "liquid"
}
```

`hideMode` can be `smart`, `windows`, `always` or `never`. `dockStyle` can be `liquid` or `blur`. There are more keys on the
[Configuration Files](https://github.com/xuefeng1331/YukiShell/wiki/Configuration-Files) wiki page.

Broke something? Move the file away (like `mv ~/.config/hypr-yukishell/yukibar/settings.json{,.old}`), run `yuki-restart`, and the shell
comes back with its defaults. We never speak of it again.

### How see-through the terminal is

`kitty/kitty.conf`:

```
background_opacity 0.55
dynamic_background_opacity yes
```

The glass step of `Super+Shift+Tab` uses this number too.

### Widgets from a script

You can control the desktop widgets with `qs -c YukiShell ipc call widgets …`:

```sh
qs -c YukiShell ipc call widgets edit true             # start / stop editing
qs -c YukiShell ipc call widgets span 0 4 2            # make widget 0 (the first one placed) cover 4 x 2 cells
qs -c YukiShell ipc call widgets move 0 40 60          # move it to the free spot nearest x 40, y 60
qs -c YukiShell ipc call widgets add clock liquid small
qs -c YukiShell ipc call widgets remove 2
```

### Colours

All the colours are in `hypr/scripts/theme.lua`. The shell's accent colour is in *Settings → Appearance*.

## Things that conflict with it

YukiShell already does the job of many small tools. If you run both, they fight, and nobody wins:

| Don't run alongside it | Why |
| --- | --- |
| **waybar**, eww, ags, another Quickshell config | YukiShell is already the bar, and two of them fight over the space and the tray |
| **mako**, dunst, swaync, fnott | YukiShell is the notification server. Only one program can be, so whichever starts first wins. |
| **MacShell** | same idea as YukiShell, with its own bar, Dock and notifications. Pick one. |
| hyprpaper, swww | wallpapers go through `awww` and `mpvpaper` |
| hyprlock | use YukiLock (`Super+L`). hypridle can stay: the rice points its sleep hook at YukiLock when Hyprland starts. |
| an old `hyprland.conf` | the rice is written for the Lua config only |

If something starts one of these for you (an old `exec-once`, a systemd user service), turn it off.

## Files

```
hypr-yukishell/
├── install.sh                 installs the packages, symlinks everything into place
├── hypr/
│   ├── scripts/               Hyprland, in Lua
│   │   ├── theme.lua          palette
│   │   ├── monitor.lua        applies the modes chosen in Settings
│   │   ├── look.lua           gaps, borders, blur, animations
│   │   ├── input.lua          keyboard, mouse, touchpad
│   │   ├── ime.lua            fcitx5
│   │   ├── keys.lua           the bind() helper behind Settings → Keyboard Shortcuts
│   │   ├── binds.lua          window and workspace keys
│   │   ├── rules.lua          window rules
│   │   └── shell.lua          starts YukiShell, its keys, the lock key
│   └── bin/                   dashboard, toggle-opacity, float-chromium, hide-window
├── shell/
│   ├── YukiShell/             the shell (Quickshell / QML)
│   │   ├── shell.qml          entry point
│   │   ├── YukiBar.qml        menu bar, menus, Spotlight, Control Center
│   │   ├── YukiDock.qml       Dock and the Settings app
│   │   ├── YukiWidgets.qml    desktop widgets
│   │   ├── lang/              translations
│   │   └── assets/            logo, credit pictures, small helpers
│   ├── YukiLock/              the lock screen (and greeter.qml / greeter.lua, the login screen)
│   ├── bin/                   yuki-start, yuki-restart, yuki-brightness, yukishell (yukishell stats)
│   ├── scripts/               wallpaper, Game Mode and sound helpers
│   └── env.example
├── kitty/  fish/  fastfetch/  btop/  cava/
├── gtk-3.0/  gtk-4.0/  qt/  chromium/
└── tools/                     doctor, check, i18n-check.py, make-logo.py
```

Where things go on your PC:

| Path | What |
| --- | --- |
| `~/.config/quickshell/YukiShell`, `YukiLock` | symlinks to `shell/` |
| `~/.config/hypr-yukishell/yukibar`, `yukidock`, `yukishell`, `yukilock`, `yukiwidgets` | your settings |
| `~/.config/hypr-yukishell/env` | your environment variables |
| `~/.config/hypr-yukishell/yukishell/cursor` | the cursor theme and size from *Settings → Cursor*, read by `hypr/scripts/look.lua` at login |
| `~/.local/share/icons` | cursor themes you added in *Settings → Cursor* |
| `~/.local/state/hypr-yukishell/YukiShell.log` | the shell's log |

## Q&A

**The bar and Dock didn't show up after I logged in.**
Run `yuki-start` in a terminal and read `~/.local/state/hypr-yukishell/YukiShell.log`. Most of the time `quickshell` is missing, or
Hyprland isn't using the Lua config. `tools/doctor` checks both.

**I got a "keeps crashing" notification.**
After a few crashes in a row, `yuki-start` gives up so it doesn't try forever. Read the log, fix what it says, then run `yuki-restart`.

**How do I restart the shell?**
`Super+Shift+R`, or `yuki-restart` in a terminal. Please don't use `qs kill`. Quickshell can crash while closing, and then you have two
shells. One is enough.

**How do I open a terminal from Dolphin?**
*Open Terminal* (`Shift+F4`, or right-click a folder) opens kitty in that folder. The terminal panel inside Dolphin (`F4`) only works
with Konsole, that's how Dolphin is made. If you want that panel, install `konsole`.

**My pictures open in a browser or an image editor.**
Install `swayimg` and run `./install.sh` again. Then pictures open in swayimg, floating in the middle, with only the picture. `←` / `→`
go to the next picture in the folder (it skips videos and other files), scroll zooms, `Enter` shows thumbnails, `F` is full screen, `T`
shows file info and `Esc` closes it. Its settings are in `swayimg/init.lua`.

**Dolphin's *Open With* is empty.**
KDE apps read the list of apps from a menu file. Plasma has that file, Hyprland doesn't. `install.sh` links one to
`~/.config/menus/applications.menu`, so if you installed before this fix, run it once more. If only a new app is missing, run
`kbuildsycoca6 --noincremental`.

**How much does YukiShell use?**
`yukishell stats` shows CPU, RAM, GPU and video memory for the shell, the waiting lock screen, the wallpaper player and the helpers. It
also shows what the shell spends its CPU on (rendering, QML or video), the programs it runs in the background, the cache sizes, and
helpers left over from an old session. `-i 5` measures for 5 seconds, `-w` keeps refreshing, `--json` is for scripts.

**Snapshots are eating my disk.**
If you have snapper (CachyOS sets it up with btrfs), every update makes a snapshot before and after. `yukishell sc` lists them, asks
you, then deletes all of them (it needs your password for sudo). If you booted a snapshot after a rollback, that one stays, because
snapper can't delete it. `-n` only shows what it would delete, `-k 2` keeps the newest two, `--keep-id 387` keeps that one, and
`--limit 10` tells snapper to keep fewer from now on. If you use grub-btrfs, it also rebuilds the GRUB snapshot menu.

**It's slow, or it uses a lot of CPU.**
Turn on Game Mode (`Super+G`). If it's fast now, the effects are the problem. The moving wallpaper costs the most, so try a normal
picture. For an old GPU, look at the environment variables above.

**The wallpaper inside the glass is a bit behind the desktop.**
Give it a few seconds after it starts, it has to catch up with the real one. If it stays behind, run `yuki-restart`.

**My notifications from mako/dunst stopped working.**
That's on purpose. YukiShell shows the notifications now. See [Things that conflict with it](#things-that-conflict-with-it).

**Terminals I open from the shell use the wrong shell.**
They use your login shell. Change it with `chsh -s /usr/bin/fish`, then restart YukiShell.

**Can I use this without NVIDIA?**
Yes. Nothing here needs NVIDIA. AMD and Intel should be fine, and `env.example` has some options for older chips.

**Does it work with more than one monitor?**
Yes, the bar, Dock and wallpaper run on each monitor. But I only own one screen, so if something looks wrong on yours, please tell me.

**How do I add a language?**
Copy `shell/YukiShell/lang/vi.js`, translate the right side, add it to `shell/YukiShell/I18n.js`, and add a small block to
`shell/YukiLock/I18n.js`. `tools/i18n-check.py` shows you what you missed.

**Will updating MacShell break this?**
No. YukiShell doesn't read MacShell's folders and never runs its installer or updater.

## Working on it

QML files reload when you save them. Language files are cached, so restart the shell after you edit those.

The shaders (`*.frag`) come already built (`*.frag.qsb`), so the glass works without extra packages. If you edit one, build it again with
`qsb` from `qt6-shadertools` and commit both files:

```sh
/usr/lib/qt6/bin/qsb --qt6 -o shell/YukiShell/liquidglass.frag.qsb shell/YukiShell/liquidglass.frag
```

Before you commit, run:

```sh
tools/check
```

It checks the syntax of the Lua, fish, shell, Python, JSON, JS and QML files, and tells you if a language is missing some text. It takes
about ten seconds.

Want to know what the shell is burning CPU on? `yukishell stats`.

Issues and pull requests are welcome.

## Credits and license

MIT, see [LICENSE](LICENSE).

- **[雪風 (@xuefeng1331)](https://github.com/xuefeng1331)**: YukiShell, YukiLock and the rice
- **[Rickky (@0-ss)](https://github.com/0-ss)**: made [MacShell](https://github.com/0-ss/MacShell), where the menu bar, Dock, Liquid Glass and widgets come from
- **[vSuol (@vsoultann)](https://github.com/vsoultann)**: worked on MacShell, made the Settings app
- **[Mohammad Amara (@MasterKPG)](https://github.com/MasterKPG)**: made [rust-glass](https://github.com/MasterKPG/rust-glass), which gave me the ideas for the faster, more colourful glass
- **[4saken (@4sakenme)](https://github.com/4sakenme)**: the widget gallery idea, from [their MacShell fork](https://github.com/4sakenme/MacOsSHell-New)
- **[@MythosOfs](https://github.com/MythosOfs)**: a whole pile of ideas, from [their MacShell fork](https://github.com/MythosOfs/MacShell): replies in notifications, money and words in Spotlight, folders in the Dock, plus the system monitor in the bar, Force Quit, Show Desktop, and the Accessibility and Storage pages
- **[zSnow! (@zSnowww)](https://github.com/zSnowww)**: forgetting a Wi-Fi network, from [their MacShell fork](https://github.com/zSnowww/MacShell)

Their copyright notice is still in the license. The Open Runde fonts, GitHub's gemoji data and the icons have their own licenses.

Music in the films, both [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) and cut to fit:

- "Designed" by [KV](https://www.youtube.com/c/KVmusicprod), from [Free Stock Music](https://www.free-stock-music.com) (quick tour)
- "Bring Me The Sky" by [Scott Buckley](https://soundcloud.com/scottbuckley), from [Free Stock Music](https://www.free-stock-music.com) (A day in glass)
