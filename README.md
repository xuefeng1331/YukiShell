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

<p align="center"><img src="docs/screenshots/dashboard.png" alt="The dashboard (Super+Alt+D): fastfetch, a clock and the cava visualizer, tiled over Liquid Glass kitty"></p>

<table>
<tr>
<td width="38%" align="center">
<img src="docs/screenshots/now-playing.png" alt="The music widget"><br><sub>Music widget with the audio visualizer</sub><br><br>
<img src="docs/screenshots/weather.png" alt="The weather widget"><br><sub>Weather widget</sub>
</td>
<td width="22%" align="center">
<img src="docs/screenshots/control-center.png" alt="The Control Center"><br><sub>Control Center</sub>
</td>
<td width="40%" align="center">
<img src="docs/screenshots/settings.png" alt="System Settings"><br><sub>System Settings, in seven languages</sub>
</td>
</tr>
</table>

<p align="center"><img src="docs/screenshots/dock.png" alt="The Dock: pinned apps, running apps and minimized windows as live previews"><br><sub>Dock, with minimized windows as live previews</sub></p>

This is the setup I use every day. It started as a fork of [MacShell](https://github.com/0-ss/MacShell) by
[Rickky](https://github.com/0-ss) and [vSuol](https://github.com/vsoultann), and over time it turned into its own thing: a different
name, its own config folders, its own installer and Settings app. It doesn't talk to MacShell at all anymore, so you can't break one
by updating the other.

What you get:

- **YukiShell**: the menu bar, Dock, Spotlight, Control Center, desktop widgets, notifications and a Settings app, all in Liquid Glass
- **YukiLock**: the lock screen, and the login screen that looks like it (greetd)
- Matching configs for Hyprland (Lua), kitty, fish, fastfetch, btop, cava, GTK 3/4 and Qt/KDE apps

Mauve and pink accents, a lot of glass, and an animated wallpaper if you want one.

The current version is **v2.8**: Stage Manager, hot corners and a Quick Note, your phone in the menu bar with its photos one
click away, window buttons on every window, a wallpaper per monitor, the login screen shows your nickname and updates itself,
and right-clicking the screen's top-left corner no longer crashes the shell.
See [what's new](https://github.com/xuefeng1331/YukiShell/releases/tag/v2.8).

## Contents

This README covers the essentials. The **[YukiShell Wiki](https://github.com/xuefeng1331/YukiShell/wiki)** goes further, with a page
for every part of the desktop, every Settings pane, every command, and troubleshooting.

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

I built and test this on **CachyOS** with **Hyprland 0.57**, **Quickshell 0.3.2** (Qt 6) and an **NVIDIA** card. Other Arch-based
distros should be fine. Package names below are the Arch ones, and **the installer installs all of them for you**. They're listed so you
know what each one is for.

**You need these, nothing works without them:**

| Package | Why |
| --- | --- |
| `hyprland` | 0.56 or newer, using the **Lua config** (`~/.config/hypr/hyprland.lua`). The old `hyprland.conf` format is not supported. |
| `quickshell` | runs YukiShell and YukiLock |
| `kitty`, `fish` | the terminal and the shell the configs are written for |

**Strongly recommended** (the rice looks wrong without them):
`adw-gtk-theme papirus-icon-theme qt6ct breeze ttf-jetbrains-mono-nerd` and the **Bibata-Modern-Classic** cursor.

**Optional.** Each one turns on a feature, and if it's missing that feature just switches itself off:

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
| `python-gobject` | the input method icon on the menu bar follows `Ctrl+Space` right away |
| `dolphin`, `chromium` | the default file manager and browser (`Super+E`, `Super+W`) |
| `swayimg` | the image viewer: pictures open with just the picture, floating and centred |
| `python-numpy` | only used once, to generate the UI sound effects |

Don't feel like reading the table? Run `tools/doctor`. It checks your machine and tells you exactly what's missing and what that turns off.

## Installing

Two steps, on any Arch-based system:

```sh
curl -LO https://github.com/xuefeng1331/YukiShell/raw/main/install.sh
bash install.sh
```

Say yes, pick how you want to log in, type your password once, and wait a few minutes. When it's done it offers to restart,
and after the restart YukiShell is ready. Along the way it:

1. **Downloads YukiShell** to `~/hypr-yukishell`.
2. **Updates the system and installs every package** in the tables above, from the official repositories and, for what's only in the
   AUR, through `paru` or `yay` (it builds `yay` if you have neither). A package that can't be installed (say, it conflicts with
   something you have) is skipped and listed at the end.
3. **Symlinks** the configs into `~/.config` (and the `yuki-*` commands into `~/.local/bin`). If you already have a file there, it gets
   moved to `<name>.pre-rice`, so nothing of yours is deleted.
4. Creates `~/.config/hypr/hyprland.lua`, or adds **one `require` block** to yours (a backup goes to `hyprland.lua.pre-rice`).
5. Sets the GTK, Qt and btop themes, generates the UI sounds and builds the small **YukiVideo** plugin (`tools/build-plugins`), so the
   animated wallpaper inside all the glass runs on one video decoder instead of one per window.
6. Turns on Bluetooth and the power-mode service if it just installed them, and sets fish as your shell on a first install if you
   were still on bash.
7. If you have no login screen, asks how you want to get in: **YukiShell's login screen** (the lock screen, to sign in; installs
   greetd), **SDDM**, or **Hyprland starting by itself** when you log in on the first text console, or none of them. With a login screen you already have, pick Hyprland in its session menu once.
   YukiShell's login screen lists every account and desktop session when there is more than one, has Sleep, Restart and
   Shut Down, and types in each account's own keyboard layout. *Settings → Lock Screen → Login screen* syncs it and updates it
   after you pull changes.
8. Runs `tools/doctor` and offers to restart. If you're in Hyprland already, the shell starts straight away.

It's safe to run again whenever you pull new changes, and it only asks for your password when something is missing.
`./install.sh --yes` asks nothing (no login screen changes, no restart). Only want to see what's missing without touching anything? `./install.sh --doctor`.

To undo it, run `./install.sh --uninstall`: it removes the links and the text-console autostart and puts your `*.pre-rice` files back
(packages and settings stay). `./install.sh --remove-login-screen` takes YukiShell's login screen away and puts greetd's own
settings back.

### Updating

Run `yukishell update`, or press *Update* in *Settings → About*. It downloads the latest version, installs anything new and restarts the shell.

After a Qt update, run `tools/build-plugins` again.

Coming from v1.5 or older? Run `./install.sh` once: the Lua folder moved from `hypr/rice` to `hypr/scripts`, and the installer
updates the `require` line in your `hyprland.lua` and the old link for you.

## After you log in

Pick Hyprland at your login screen (or type `start-hyprland` on a text console). The shell starts by itself: `yuki-start` keeps it
running and restarts it if it crashes.

Your monitor runs at its preferred mode. To change it, go to *Settings → Displays*.

## Keybinds

`Super` is the main key. Every shortcut can be changed in **System Settings → Keyboard → Keyboard Shortcuts**, and the menus in the
menu bar show each item's shortcut next to it.

**Apps and windows**

| Keys | What it does |
| --- | --- |
| `Super+Enter` | terminal |
| `Super+Shift+Enter` | floating terminal |
| `Super+W` / `Super+E` | Chromium / Dolphin (Dolphin opens tiled: full screen on an empty workspace, beside your other windows otherwise) |
| `Super+Shift+W` / `Super+Shift+E` | floating Chromium / Dolphin, centred |
| `Super+Q` | close window |
| `Super+Shift+Q` | force quit (kills an app that stopped responding) |
| `Super+F` | fullscreen (press again to go back) |
| `Super+Shift+F` | maximize, keeping the bar and gaps |
| `Super+Alt+Space` | toggle floating (new windows open floating, centred; *Settings → Desktop & Dock → Open windows floating*) |
| `Super+C` | centre a floating window |
| `Super+Ctrl+Alt+Arrows` | tile the window into the left / right / top / bottom half (quarters: hover the green window button, *Settings → Desktop & Dock → Window buttons*, or the **Window** menu) |
| `Super+Ctrl+F` / `Super+Ctrl+C` / `Super+Ctrl+R` | fill the screen / centre / return to the size it had before |
| `Super+Shift+P` | pin a floating window to every workspace |
| `Super+M` / `Super+Shift+M` | minimize / bring minimized windows back |
| `Super+Alt+S` | hide the focused window (again: the next one); with nothing focused, bring them all back |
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

There's no key to quit Hyprland, reboot or shut down. I've hit those by accident before. They're in the menus and need a second click.

## What's in it

**Liquid Glass everywhere.** The menus, Dock, widgets and Settings (its pop-up menus too) are glass that bends and blurs whatever is
behind them, always in one dark style with white text, whatever the wallpaper or window behind it. If your
wallpaper is a video, it plays *inside* the glass too, in sync with the desktop. Windows behind the Dock show through at 60 fps, and
see-through terminals stay see-through in the glass instead of turning into a dark block.

**Animated wallpapers.** Any video works (mpvpaper, hardware decoding). It plays at the clip's own frame rate, up to 60 fps, and is
smoothed up to your monitor's refresh rate so it doesn't stutter on a 100 or 144 Hz screen. The picture-frame button in the menu bar
pauses it. Game Mode stops it on its own, and *Settings → Wallpaper → Pause behind windows* saves power on a laptop.

**A Dock that gets out of the way.** In *Settings → Desktop & Dock* you pick how it hides:

- **Smart**: hides while a tiled window needs the space
- **Windows**: hides whenever there's any window on the workspace, floating ones too
- **Always**: hidden until you touch the bottom edge
- **Never**: always there, and windows leave room for it

You can pin your own apps, or make a custom one with your own name, command and icon.

**Widgets in any size you like.** Weather, Calendar, Clock, Now Playing and pictures sit on the desktop. In edit mode
(*Settings → Widgets → Edit on Desktop*) drag them around, and drag a corner to resize them in grid cells, from 1×1 up to 4×4. Every
shape gets its own design, not just a bigger copy: a tall card, a 4×1 strip and a wide 4×2 card each show the information their own way.
For example, the clock becomes flip tiles, a sweeping seconds bar or an analog face, and the weather an hourly list, the week with
range bars or a big "now" panel.

**A music widget that looks the part.** The album art lights the card in its own colours, the cover crossfades between songs, and the
title slides over when the track changes. With *Living artwork* the cover settles back when you pause and springs forward when the music
starts. The audio visualizer (needs `cava`) has up to 128 columns. It glows along the bottom of the card or sits behind the
controls, and it stays frozen while a song is paused. All of it is in *Settings → Widgets*.

**Your accent colour, everywhere.** Turn on *Settings → Appearance → Tint the interface* and the panels, Control Center, Settings and
widgets take your accent colour with white text. The icons, sliders and the widgets' Liquid Glass follow it too. One *Blur* slider sets
how frosted all the glass is.

**Your own cursor.** *Settings → Cursor* shows a preview of every installed cursor theme. You can add one you downloaded, change the size,
and choose whether it hides while you type or when idle. There are also focus-follows-mouse, jump-to-window and magnifier switches. GTK,
Qt/KDE and X apps follow along.

**A Control Center you can rearrange.** Hit *Edit Controls*, drag things wherever you like on the grid and drag the corner to resize them,
then *Save* (or *Cancel* to put it back the way it was). Besides the usual switches there are Lock Screen, Screenshot, Color Picker,
Wallpapers, System Settings, a Microphone slider and Power Mode.

**Small things I care about:**

- Links you click in the shell (About, Help, Spotlight) take you to the browser window they opened in, even when it's on another workspace.
- Any accent colour you want: presets, a palette, or type a hex / RGB code.
- Workspace numbers your way: Han (一 二 三), Japanese (イチ ニ サン), Korean (일 이 삼), Roman (I II III), plain 1 2 3, or matching the interface language (*Settings → Menu Bar*).
- Mouse settings including **acceleration on/off**.
- Hardware you don't have isn't offered. No Wi-Fi card means no Wi-Fi tile, and the Control Center won't let you add one.
- Wallpapers from as many folders as you like, and new files show up by themselves.
- Its own picture chooser with big thumbnails, so you don't need zenity or kdialog.
- `Super+Alt+S` hides the focused window; press it again to hide the next one too. With no window focused (everything hidden, an empty workspace, or the pointer resting on the empty desktop), it brings all hidden windows back exactly how they were: their workspace, floating or tiled, size and position, full screen.

**Seven languages.** *Settings → General → Language* switches everything live: English, 简体中文, 繁體中文, 日本語, 한국어, Tiếng Việt and
Русский. Dates follow the language too, including on the lock screen.

**Typing in other languages.** fcitx5 starts with the session. `Ctrl+Space` turns Vietnamese (Telex, `chaof` → `chào`) or Pinyin on and off,
and the icon on the menu bar shows which one is on (a keyboard, **VI** or **拼**).

## Configuring it

Most things are in **System Settings** (`Super+Z`). Here are the bits that live in files instead.

### Your monitor

*Settings → Displays* picks the resolution and refresh rate and saves them in `~/.config/hypr-yukishell/yukishell/monitor-modes.tsv`, one line per
monitor (`HDMI-A-1`, a tab, `1920x1080@100`). For anything more, add your own rule to `hypr/scripts/monitor.lua`:

```lua
hl.monitor({
    output   = "DP-1",            -- from `hyprctl monitors`
    mode     = "2560x1440@144",
    position = "0x0",
    scale    = 1,
})
```

### Environment variables

Copy `shell/env.example` to `~/.config/hypr-yukishell/env` and uncomment what you need. `yuki-start` reads it before starting the shell:

```sh
# icons for the Dock and Spotlight
export QS_ICON_THEME=Papirus-Dark

# old or weak GPU and the shell feels slow? try these one at a time
export QSG_RHI_BACKEND=opengl
#export QT_QUICK_BACKEND=software   # last resort, turns off Liquid Glass
```

Run `yuki-restart` afterwards.

### Your own keybinds

Settings is the easy way. If you'd rather write them, add them to `hypr/scripts/binds.lua` with the `bind` helper so they show up in Settings
too:

```lua
local bind = require("scripts.keys").bind

bind("SUPER + B", hl.dsp.exec_cmd("firefox"), "Open Firefox")
bind("SUPER + SHIFT + B", hl.dsp.exec_cmd("firefox --private-window"), "Private Firefox")
```

Changes you make in Settings are saved in `~/.config/hypr-yukishell/yukishell/keybinds.tsv`, one line per shortcut, with the name and the keys
separated by a tab. Leave the keys empty to turn a shortcut off:

```
Open Browser	SUPER + O
Dashboard	
```

### Settings files

Everything in System Settings is saved as JSON, so you can also edit it by hand, copy it to another PC or keep it in your own
dotfiles. After editing a file, run `yuki-restart` right away: the shell rewrites the file whenever you change a setting, which
would undo your edit.

All of it is in one folder, `~/.config/hypr-yukishell/` (*Settings → About → Shell settings* opens it). Older versions kept these
folders straight in `~/.config/`: the shell moves them in by itself and leaves a link at the old place.

| File | What's in it |
| --- | --- |
| `~/.config/hypr-yukishell/yukibar/settings.json` | menu bar, Spotlight, Control Center, notifications, Focus, sound, input, cursor, lock screen look, glass, language |
| `~/.config/hypr-yukishell/yukidock/settings.json` | the Dock: size, magnification, auto-hide, style |
| `~/.config/hypr-yukishell/yukidock/pinned.json` | the apps kept in the Dock (desktop file ids) |
| `~/.config/hypr-yukishell/yukiwidgets/settings.json` | the desktop widgets and the weather location |

A few keys you might want, in `~/.config/hypr-yukishell/yukibar/settings.json` (leave out what you don't change):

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

- `launcher` empty means Spotlight; or put in `fuzzel`, `rofi -show drun` and so on.
- `wsNumerals`: `han`, `katakana`, `hangul`, `roman`, `numbers`, or `auto` to follow the language.
- `language`: `auto`, `en`, `zh_CN`, `zh_TW`, `ja`, `ko`, `vi` or `ru`.
- `visColor` (the audio visualizer): `white`, `art` (the album cover's colour) or `accent`.

And in `~/.config/hypr-yukishell/yukidock/settings.json`:

```json
{
  "iconSize": 48,
  "magnification": 1.5,
  "hideMode": "windows",
  "dockStyle": "liquid"
}
```

`hideMode` is `smart`, `windows`, `always` or `never`; `dockStyle` is `liquid` or `blur`. The
[Configuration Files](https://github.com/xuefeng1331/YukiShell/wiki/Configuration-Files) wiki page lists more.

To start over, move a file away (for example `mv ~/.config/hypr-yukishell/yukibar/settings.json{,.old}`) and run `yuki-restart`: the shell comes
back with its defaults.

### How see-through the terminal is

`kitty/kitty.conf`:

```
background_opacity 0.55
dynamic_background_opacity yes
```

The glass setting of `Super+Shift+Tab` uses this number too.

### Widgets from a script

The desktop widgets answer to `qs -c YukiShell ipc call widgets …`:

```sh
qs -c YukiShell ipc call widgets edit true             # start / stop editing
qs -c YukiShell ipc call widgets span 0 4 2            # make widget 0 (the first one placed) cover 4 x 2 cells
qs -c YukiShell ipc call widgets move 0 40 60          # move it to the free spot nearest x 40, y 60
qs -c YukiShell ipc call widgets add clock liquid small
qs -c YukiShell ipc call widgets remove 2
```

### Colours

The whole palette is in `hypr/scripts/theme.lua`. The accent colour of the shell itself is in *Settings → Appearance*.

## Things that conflict with it

YukiShell does the jobs that a lot of separate tools usually do, so don't run those alongside it:

| Don't run alongside it | Why |
| --- | --- |
| **waybar**, eww, ags, another Quickshell config | YukiShell is already the bar, and two of them fight over the space and the tray |
| **mako**, dunst, swaync, fnott | YukiShell is the notification server. Only one program can be, so whichever starts first wins. |
| **MacShell** | same idea as YukiShell, with its own bar, Dock and notifications. Pick one. |
| hyprpaper, swww | wallpapers go through `awww` and `mpvpaper` |
| hyprlock | use YukiLock (`Super+L`). hypridle can stay: the rice points its sleep hook at YukiLock when Hyprland starts. |
| an old `hyprland.conf` | the rice is written for the Lua config only |

If something's autostarting one of these (an old `exec-once`, a systemd user service), turn it off.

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

Where things end up on your system:

| Path | What |
| --- | --- |
| `~/.config/quickshell/YukiShell`, `YukiLock` | symlinks to `shell/` |
| `~/.config/hypr-yukishell/yukibar`, `yukidock`, `yukishell`, `yukilock`, `yukiwidgets` | your settings |
| `~/.config/hypr-yukishell/env` | your environment variables |
| `~/.config/hypr-yukishell/yukishell/cursor` | the cursor theme and size from *Settings → Cursor*, read by `hypr/scripts/look.lua` at login |
| `~/.local/share/icons` | cursor themes you added in *Settings → Cursor* |
| `~/.local/state/hypr-yukishell/YukiShell.log` | the shell's log |

## Q&A

**The bar and Dock didn't show up after logging in.**
Run `yuki-start` in a terminal and read `~/.local/state/hypr-yukishell/YukiShell.log`. Usually it's a missing `quickshell`, or Hyprland
isn't using the Lua config. `tools/doctor` checks both.

**I got a "keeps crashing" notification.**
`yuki-start` gives up after a few crashes in a row so it doesn't loop forever. Check the log, fix what it complains about, then `yuki-restart`.

**How do I restart the shell?**
`Super+Shift+R`, or `yuki-restart` in a terminal. Please don't use `qs kill`. Quickshell can crash on the way out, and then you end up with two shells.

**Dolphin's terminal.** *Open Terminal* (`Shift+F4`, or right-click a folder) opens kitty in that folder. The terminal panel inside
Dolphin (`F4`) can only be Konsole: Dolphin embeds Konsole's terminal component there, and no other terminal can be embedded. Install
`konsole` if you want that panel.

**Pictures open in a browser or an image editor.** Install `swayimg` and run `./install.sh` again: pictures then open in swayimg,
floating and centred, with nothing but the picture. `←` / `→` go through the pictures in the folder (videos and other files are
skipped), scroll zooms, `Enter` shows thumbnails, `F` is
full screen, `T` shows file info, `Esc` closes. Its settings are in `swayimg/init.lua`.

**Dolphin's *Open With* has no apps to choose from.** KDE apps get their list of installed apps from an app menu file that Plasma
ships and Hyprland doesn't. `install.sh` links one to `~/.config/menus/applications.menu` (installed before this fix? run it once more). If an app
you just installed is missing, run `kbuildsycoca6 --noincremental`.

**How much does YukiShell use?**
`yukishell stats` lists every YukiShell process (the shell, the waiting lock screen, the wallpaper player) and the helpers it
started, with CPU, RAM, GPU load and video memory each, the shell's CPU split into rendering / QML / video decoding, the programs
it launches in the background, cache sizes and any helpers an earlier session left behind. `-i 5` samples for 5 seconds,
`-w` keeps refreshing, `--json` is for scripts.

**My disk is filling up with snapshots.**
On a system with snapper (CachyOS sets it up with btrfs), every update leaves a before / after snapshot. `yukishell sc` lists them
and deletes them all after you confirm (it asks for your password through sudo). Only the snapshot you booted after a rollback
stays, because snapper can't delete it. `yukishell sc -n` only shows what it would delete, `-k 2` keeps the newest two,
`--keep-id 387` keeps a particular one, and `--limit 10` makes snapper itself keep fewer from then on. With grub-btrfs, the GRUB snapshot menu is rebuilt afterwards.

**It's using a lot of CPU / it's slow on my GPU.**
Try Game Mode (`Super+G`) to see whether the effects are the cause. If it's an older GPU, see the environment variables above.
The animated wallpaper costs the most, so try a still wallpaper too.

**The wallpaper inside the glass is a little behind the desktop.**
It catches up within a couple of seconds after it starts, because it syncs to the desktop player's clock. If it stays behind, `yuki-restart`.

**My notifications from mako/dunst stopped working.**
That's on purpose: YukiShell is the notification server now. See [Things that conflict with it](#things-that-conflict-with-it).

**Terminals opened from the shell use the wrong shell.**
They use your login shell (`chsh -s /usr/bin/fish` to change it). `yuki-start` reads it from your account, so restart the shell after changing it.

**Can I use this without NVIDIA?**
Yes. Nothing depends on NVIDIA. AMD and Intel should be fine, and there are fallbacks in `env.example` for older chips.

**Does it work on multiple monitors?**
The bar, Dock and wallpaper run per monitor. I only have one screen though, so tell me if something's off.

**How do I add a language?**
Copy `shell/YukiShell/lang/vi.js`, translate the right-hand side, register it in `shell/YukiShell/I18n.js` and add a small block to
`shell/YukiLock/I18n.js`. `tools/i18n-check.py` lists anything you missed.

**Will updating MacShell break this?**
No. YukiShell doesn't read MacShell's folders and never runs its installer or updater.

## Working on it

QML changes reload as soon as you save. The language files are cached, so restart the shell after editing those.

The shaders (`*.frag`) ship ready-built as `*.frag.qsb`, so you don't need anything extra to get Liquid Glass. If you edit one, rebuild
it with `qsb` from `qt6-shadertools` and commit both files:

```sh
/usr/lib/qt6/bin/qsb --qt6 -o shell/YukiShell/liquidglass.frag.qsb shell/YukiShell/liquidglass.frag
```

Before committing, run:

```sh
tools/check
```

It syntax-checks the Lua, fish, shell, Python, JSON, JS and QML, and lists any interface text that a language is missing. It takes about ten seconds.

If you're wondering what the shell is spending CPU on: `yukishell stats`.

Issues and pull requests are welcome.

## Credits and license

MIT, see [LICENSE](LICENSE).

- **[雪風 (@xuefeng1331)](https://github.com/xuefeng1331)**: YukiShell, YukiLock and the rice
- **[Rickky (@0-ss)](https://github.com/0-ss)**: original author of [MacShell](https://github.com/0-ss/MacShell), where the menu bar, Dock, Liquid Glass and widgets come from
- **[vSuol (@vsoultann)](https://github.com/vsoultann)**: MacShell contributor, the Settings app

Their copyright notice is kept in the license. The bundled Open Runde fonts, GitHub's gemoji data and the icons keep their own licenses.
