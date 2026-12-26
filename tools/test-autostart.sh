#!/bin/sh
# Settings -> Applications -> Open at Login: the helper that lists, changes and starts ~/.config/autostart
python3 -c 'from gi.repository import Gio' 2>/dev/null || exit 0
cd "$(dirname "$0")/.." && exec python3 - <<'EOF'
import json, os, pathlib, subprocess, sys, tempfile, time

helper = pathlib.Path("shell/scripts/yukishell-autostart.py").resolve()
with tempfile.TemporaryDirectory() as tmp:
    t = pathlib.Path(tmp); auto = t / "config/autostart"; apps = t / "data/applications"; apps.mkdir(parents=True)
    env = dict(os.environ, HOME=tmp, XDG_CONFIG_HOME=str(t / "config"), XDG_DATA_HOME=str(t / "data"), XDG_CURRENT_DESKTOP="Hyprland", LANG="C.UTF-8", YUKI_AUTOSTART_NOWAIT="1")
    def run(*a): return subprocess.run([sys.executable, str(helper), *a], env=env, capture_output=True, text=True, timeout=6)
    def entries(): return {e["file"]: e for e in json.loads(run("list").stdout)}
    def app(where, name, extra="", mark=None):
        where.mkdir(parents=True, exist_ok=True)
        (where / f"{name}.desktop").write_text(f"[Desktop Entry]\n# mine\nType=Application\nName={name} App\nIcon=x\nExec=touch \"{t}/ran {mark or name}\"\n{extra}")
    def ran(n): return (t / f"ran {n}").exists()

    assert entries() == {}, "no folder yet"
    app(apps, "one"); app(apps, "two")
    assert run("add", "one").returncode == 0
    assert entries()["one.desktop"] == {"file": "one.desktop", "name": "one App", "icon": "x", "on": True, "ok": True}
    assert (auto / "one.desktop").read_text() == (apps / "one.desktop").read_text(), "a plain copy"
    assert run("add", "nope").returncode != 0 and len(entries()) == 1

    run("off", "one.desktop"); assert entries()["one.desktop"]["on"] is False
    assert "# mine" in (auto / "one.desktop").read_text(), "the rest of the file stays"
    run("on", "one.desktop"); assert entries()["one.desktop"]["on"] is True
    run("off", "one.desktop"); run("add", "one"); assert entries()["one.desktop"]["on"] is True, "adding again turns it on"

    app(auto, "hidden", "Hidden=true\n"); app(auto, "gnomeoff", "X-GNOME-Autostart-enabled=false\n")
    app(auto, "kdeonly", "OnlyShowIn=KDE;\n"); app(auto, "gone", "TryExec=/no/such/program\n")
    (auto / "broken.desktop").write_text("not a desktop file"); (auto / "notes.txt").write_text("x")
    app(apps, "linked"); (auto / "linked.desktop").symlink_to(apps / "linked.desktop")
    e = entries()
    assert {n for n in e if e[n]["on"]} == {"linked.desktop", "one.desktop", "gone.desktop"}, e
    assert e["gone.desktop"]["ok"] is False and "broken.desktop" not in e and "kdeonly.desktop" not in e
    run("on", "gnomeoff.desktop"); assert entries()["gnomeoff.desktop"]["on"] is True; run("off", "gnomeoff.desktop")

    r = run("run"); assert r.returncode == 0, r.stderr
    for _ in range(50):
        if ran("one") and ran("linked"): break
        time.sleep(0.1)
    time.sleep(0.3)
    assert ran("one") and ran("linked")
    assert not any(ran(n) for n in ("hidden", "gnomeoff", "kdeonly", "gone", "two"))

    # a name that isn't UTF-8 and a pipe: the other apps are still listed and still start
    odd = os.fsencode(auto) + b"/odd\xff.desktop"; open(odd, "w").write("[Desktop Entry]\nType=Application\nName=Odd\nExec=true\n"); os.mkfifo(auto / "pipe.desktop")
    assert "one.desktop" in entries()
    os.unlink(odd); os.unlink(auto / "pipe.desktop")

    run("off", "linked.desktop"); assert "Hidden" not in (apps / "linked.desktop").read_text(), "the app's own file is not touched"
    outside = t / "config/keep.desktop"; outside.write_text("x")
    for bad in ("../keep.desktop", "/etc/passwd", "", ".."): assert run("remove", bad).returncode != 0 and run("off", bad).returncode != 0, bad
    assert outside.read_text() == "x"
    run("remove", "one.desktop"); assert "one.desktop" not in entries()
    kept = list(t.rglob("one.desktop*")); assert len(kept) >= 2, f"removed files can be found again: {kept}"
EOF
