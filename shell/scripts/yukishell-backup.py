#!/usr/bin/env python3
"""YukiShell's settings as one file (Settings -> General): export it, or bring one back.

  yukishell-backup.py export <file>
  yukishell-backup.py import <file>   the settings before it are kept in ~/.local/state/hypr-yukishell/settings-before-import.json

A settings file can come from anyone, so an import takes only the files below, all of them or none, and never a setting that runs as
a command: those keep this PC's own values. The env files (run by sh), the screens' modes and the desktop icons' names stay out too.
"""
import json, os, re, sys

CONF = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"), "hypr-yukishell")
STATE = os.path.join(os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "hypr-yukishell")
BAR = "yukibar/settings.json"
FILES = {BAR: dict, "yukidock/settings.json": dict, "yukidock/pinned.json": list, "yukilock/settings.json": dict, "yukiwidgets/settings.json": dict,
         "yukishell/keybinds.tsv": r"([^\t\n]+\t[^\t\n]*(\n|$))*", "yukishell/cursor": r"[^\n\"'\\`$]+\n\d+\n?"}
COMMANDS = ("terminal", "launcher", "filesCmd", "clipboardCmd", "wallpaperCmd")


def read(name):
    try:
        with open(os.path.join(CONF, name), encoding="utf-8") as f: return f.read()
    except OSError: return None


def write(path, text):
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    with open(path + ".part", "w", encoding="utf-8") as f: f.write(text)
    os.replace(path + ".part", path)


def export(path):
    files = {n: t for n in FILES if (t := read(n)) is not None}
    if BAR in files: files[BAR] = json.dumps({k: v for k, v in json.loads(files[BAR]).items() if k not in COMMANDS}, ensure_ascii=False, indent=2)
    write(path, json.dumps({"yukishell": 1, "files": files}, ensure_ascii=False, indent=1))


def bring_in(path):
    with open(path, encoding="utf-8") as f: d = json.load(f)
    if not isinstance(d, dict) or d.get("yukishell") != 1 or not isinstance(d.get("files"), dict) or not d["files"]: raise ValueError("not a YukiShell settings file")
    new = {}
    for name, text in d["files"].items():
        want = FILES.get(name)
        if want is None or not isinstance(text, str): raise ValueError(f"unexpected part: {name}")
        if isinstance(want, str):
            if not re.fullmatch(want, text): raise ValueError(f"unreadable part: {name}")
        else:
            v = json.loads(text)
            if not isinstance(v, want): raise ValueError(f"unreadable part: {name}")
            if name == BAR:
                mine = json.loads(read(BAR) or "{}")
                v = {k: x for k, x in v.items() if k not in COMMANDS} | {k: mine[k] for k in COMMANDS if k in mine}
            text = json.dumps(v, ensure_ascii=False, indent=2, allow_nan=False)   # Python reads NaN and Infinity, the shell's JSON doesn't
        text.encode()   # half a character can't be saved: refuse it now, not after the first files are written
        new[name] = text
    export(os.path.join(STATE, "settings-before-import.json"))
    for name, text in new.items(): write(os.path.join(CONF, name), text)


if __name__ == "__main__":
    try: {"export": export, "import": bring_in}[sys.argv[1]](sys.argv[2])
    except (KeyError, IndexError): sys.exit(__doc__)
    except (ValueError, OSError) as e: sys.exit(str(e))
