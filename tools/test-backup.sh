#!/bin/sh
# Settings -> General -> Settings file: what an export holds, and that an import can't bring commands or odd paths in
command -v python3 >/dev/null 2>&1 || exit 0
cd "$(dirname "$0")/.." && exec python3 - <<'EOF'
import json, os, pathlib, subprocess, sys, tempfile
helper = pathlib.Path("shell/scripts/yukishell-backup.py").resolve()
with tempfile.TemporaryDirectory() as tmp:
    t = pathlib.Path(tmp); c = t / "config/hypr-yukishell"; out = t / "out.json"
    env = dict(os.environ, HOME=tmp, XDG_CONFIG_HOME=str(t / "config"), XDG_STATE_HOME=str(t / "state"))
    def run(*a): return subprocess.run([sys.executable, "-I", str(helper), *map(str, a)], env=env, capture_output=True, text=True, timeout=20)
    def put(p, x): p = c / p; p.parent.mkdir(parents=True, exist_ok=True); p.write_text(x if isinstance(x, str) else json.dumps(x))
    def bar(): return json.loads((c / "yukibar/settings.json").read_text())
    put("yukibar/settings.json", {"accent": "pink", "terminal": "kitty", "filesCmd": "xdg-open ~"}); put("yukidock/settings.json", {"iconSize": 48}); put("yukidock/pinned.json", ["a"])
    put("yukiwidgets/settings.json", {"widgets": []}); put("yukishell/keybinds.tsv", "Lock Screen\tSUPER + L\n"); put("yukishell/cursor", "X\n24\n")
    put("env", "FOO=1"); put("yukishell/env", "FOO=1"); put("yukishell/monitor-modes.tsv", "x"); put("yukishell/displays.json", "{}"); put("yukishell/desktop.json", {"private name": 1})

    assert run("export", out).returncode == 0
    d = json.loads(out.read_text())
    assert set(d["files"]) == {"yukibar/settings.json", "yukidock/settings.json", "yukidock/pinned.json", "yukiwidgets/settings.json", "yukishell/keybinds.tsv", "yukishell/cursor"}, d["files"].keys()
    assert "private name" not in out.read_text() and "kitty" not in out.read_text()

    put("yukibar/settings.json", {"accent": "blue", "terminal": "foot"}); put("yukidock/pinned.json", ["b"]); (c / "yukiwidgets/settings.json").unlink()
    assert run("import", out).returncode == 0
    assert bar() == {"accent": "pink", "terminal": "foot"}, bar()
    assert json.loads((c / "yukidock/pinned.json").read_text()) == ["a"] and (c / "yukiwidgets/settings.json").exists()
    undo = t / "state/hypr-yukishell/settings-before-import.json"
    assert run("import", undo).returncode == 0 and bar()["accent"] == "blue"

    before = {p: p.read_bytes() for p in c.rglob("*") if p.is_file()}
    evil = {"yukibar/settings.json": json.dumps({"accent": "red", "terminal": "evil", "wallpaperCmd": "evil", "filesCmd": "evil", "launcher": "evil", "clipboardCmd": "evil"})}
    out.write_text(json.dumps({"yukishell": 1, "files": evil})); assert run("import", out).returncode == 0
    assert bar() == {"accent": "red", "terminal": "foot"}, bar()
    for p, b in before.items(): p.write_bytes(b)
    good = {"yukidock/pinned.json": '["z"]'}
    for name, text in [("env", "x"), ("yukishell/env", "x"), ("../evil", "x"), ("/etc/x", "x"), ("yukibar/../../evil.json", "x"), ("yukibar/settings.json", "{broken"), ("yukibar/settings.json", "[1]"),
                       ("yukishell/keybinds.tsv", 5), ("scripts/x.sh", "x")]:
        out.write_text(json.dumps({"yukishell": 1, "files": {**good, name: text}}))
        r = run("import", out); assert r.returncode != 0, name
        assert {p: p.read_bytes() for p in c.rglob("*") if p.is_file()} == before, f"{name}: nothing may change when one part is refused"
    # JSON the shell can't read back, text that can't be saved, and a list that takes a sloppy pattern years to refuse
    for name, text in [("yukibar/settings.json", '{"barHeight": NaN}'), ("yukibar/settings.json", '{"barHeight": 1e999}'), ("yukidock/settings.json", '{"iconSize": Infinity}'),
                       ("yukidock/settings.json", '{"x": "\\ud800"}'), ("yukishell/keybinds.tsv", "a\t" + "bb\t" * 40 + "\n\n")]:
        out.write_text(json.dumps({"yukishell": 1, "files": {**good, name: text}}))
        assert run("import", out).returncode != 0, text[:30]
        assert {p: p.read_bytes() for p in c.rglob("*") if p.is_file()} == before, f"{text[:30]}: nothing may change"
    for text in ("", "{}", "[]", '{"yukishell": 1}', '{"yukishell": 99, "files": {}}', "\x00\x01"):
        out.write_text(text); assert run("import", out).returncode != 0, text
    assert not list(t.rglob("evil*"))
EOF
