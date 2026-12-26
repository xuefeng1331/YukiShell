# YukiLock, the lock screen

YukiLock runs as its own Quickshell config, so if the shell crashes, your lock screen doesn't.

`lock-via-ipc.sh` is what the lock key runs. It starts YukiLock if it isn't running, waits until it's ready, then locks. After you
unlock, that YukiLock closes and a fresh one starts for next time. (Wayland doesn't like it when you reuse an old lock.)

## Install

Copy this `YukiLock` folder to `~/.config/quickshell/YukiLock/`, so that `shell.qml` is at `~/.config/quickshell/YukiLock/shell.qml`.

To lock before the PC goes to sleep (closing the laptop lid too), run:

```sh
sh ~/.config/quickshell/YukiLock/enable-sleep-lock.sh
```

If you use YukiShell, this already runs when Hyprland starts. It adds YukiLock to Hypridle's `before_sleep_cmd`, keeps your other
Hypridle settings and your own sleep command, makes a backup of the file once, and restarts Hypridle. If closing the lid does nothing
on your laptop, that's a system power setting (logind). Change it there.

Then add a key to your Hyprland Lua config:

```lua
hl.bind("SUPER + L", hl.dsp.exec_cmd("sh ~/.config/quickshell/YukiLock/lock-via-ipc.sh"))
```

If `SUPER + L` is already taken, pick another one. If you put YukiLock somewhere else, change the path too.

Spotify songs can play their looping Canvas video behind the big artwork, if the player gives a Spotify track link. Other songs just
use the album cover.

## Locking without the helper

If YukiLock is already running and waiting, you can also lock with:

```sh
qs -c YukiLock ipc call lockscreen lock
```

The helper starts that waiting YukiLock with `YUKILOCK_DAEMON=1`. If you run plain `qs -c YukiLock`, it locks right away and closes
after you unlock, same as always.

Only want to look at it? `YUKILOCK_PREVIEW=1 qs -c YukiLock` opens it in a window and locks nothing.
