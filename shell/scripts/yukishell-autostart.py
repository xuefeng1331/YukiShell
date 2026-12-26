#!/usr/bin/env python3
"""Apps that open at login: the .desktop files in ~/.config/autostart, the folder apps use for their own "start at login" switch.

  yukishell-autostart.py list              a JSON list of {"file", "name", "icon", "on", "ok"}; ok is false when the app is gone
  yukishell-autostart.py add <app id>      copies an installed app's launcher there (or switches it back on)
  yukishell-autostart.py on|off <file>
  yukishell-autostart.py remove <file>     to the trash
  yukishell-autostart.py run               starts them; hypr/scripts/shell.lua calls this once at login

Only your own folder counts: /etc/xdg/autostart holds parts of other desktops that YukiShell already replaces.
"""
import json, os, subprocess, sys, time
from gi.repository import Gio, GLib
try: from gi.repository.GioUnix import DesktopAppInfo
except ImportError: DesktopAppInfo = Gio.DesktopAppInfo   # older PyGObject

DIR = os.path.join(GLib.get_user_config_dir(), "autostart")
GROUP = "Desktop Entry"


def load(file):
    k = GLib.KeyFile()
    k.load_from_file(os.path.join(DIR, file), GLib.KeyFileFlags.KEEP_COMMENTS | GLib.KeyFileFlags.KEEP_TRANSLATIONS)
    k.get_string(GROUP, "Name")   # raises when it isn't a launcher
    return k


def flag(k, key, default):
    try: return k.get_boolean(GROUP, key)
    except GLib.Error: return default


def entries():
    here = os.environ.get("XDG_CURRENT_DESKTOP", "Hyprland").split(":")
    for file in sorted(os.listdir(DIR)) if os.path.isdir(DIR) else []:
        if not file.endswith(".desktop") or not os.path.isfile(os.path.join(DIR, file)): continue   # reading a pipe would wait forever
        try: k = load(file)
        except GLib.Error: continue
        def names(key):
            try: return k.get_string_list(GROUP, key)
            except GLib.Error: return []
        only = names("OnlyShowIn")
        if (only and not set(only) & set(here)) or set(names("NotShowIn")) & set(here): continue
        try: app = DesktopAppInfo.new_from_filename(os.path.join(DIR, file))   # None (or an error) when its program is missing
        except TypeError: app = None
        try: icon = k.get_string(GROUP, "Icon")
        except GLib.Error: icon = ""
        yield {"file": file, "name": k.get_locale_string(GROUP, "Name", None), "icon": icon,
               "on": not flag(k, "Hidden", False) and flag(k, "X-GNOME-Autostart-enabled", True), "ok": app is not None}, app


def own(file):
    if os.path.basename(file) != file or not file.endswith(".desktop") or not os.path.lexists(os.path.join(DIR, file)):
        sys.exit(f"no such login item: {file}")
    return file


def switch(file, on):
    k = load(file)
    k.set_boolean(GROUP, "Hidden", not on)
    if on and not flag(k, "X-GNOME-Autostart-enabled", True): k.set_boolean(GROUP, "X-GNOME-Autostart-enabled", True)
    k.save_to_file(os.path.join(DIR, file))   # a link is replaced by a file of its own; the app's launcher stays as it is


def add(app_id):
    file = app_id.removesuffix(".desktop") + ".desktop"
    if os.path.lexists(os.path.join(DIR, file)): return switch(own(file), True)
    try: src = DesktopAppInfo.new(file).get_filename()
    except TypeError: sys.exit(f"no such app: {app_id}")
    os.makedirs(DIR, exist_ok=True)
    Gio.File.new_for_path(src).copy(Gio.File.new_for_path(os.path.join(DIR, file)), Gio.FileCopyFlags.TARGET_DEFAULT_PERMS, None, None, None)


def remove(file):
    path = os.path.join(DIR, file)
    try: Gio.File.new_for_path(path).trash(None)
    except GLib.Error: os.replace(path, path + "~")   # no trash on this disk: kept, under a name nothing starts


def bus(*a):
    return subprocess.run(["busctl", "--user", *a], capture_output=True).returncode == 0


def run():
    if not os.environ.get("YUKI_AUTOSTART_NOWAIT"):
        for _ in range(75):   # until the menu bar can show tray icons; an app that starts before it may never get one
            if bus("status", "org.kde.StatusNotifierWatcher"): break
            time.sleep(0.2)
        # a session manager (uwsm) starts the same folder itself
        if subprocess.run(["systemctl", "--user", "-q", "is-active", "xdg-desktop-autostart.target"]).returncode == 0: return
    for e, app in entries():
        if not e["on"] or app is None: continue
        try: app.launch([], None)
        except GLib.Error as err: print(f"{e['file']}: {err.message}", file=sys.stderr)


if __name__ == "__main__":
    cmd, arg = (sys.argv[1:] + ["", ""])[:2]
    if cmd == "list": print(json.dumps([e for e, _ in entries()]))   # plain ASCII: a file name may not be UTF-8
    elif cmd == "run": run()
    elif cmd == "add": add(arg)
    elif cmd in ("on", "off"): switch(own(arg), cmd == "on")
    elif cmd == "remove": remove(own(arg))
    else: sys.exit(__doc__)
