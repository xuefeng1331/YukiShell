#!/usr/bin/env python3
"""Settings > Storage: how full the disks are, what can be freed, and freeing it.
  yukishell-storage.py sizes [freed] prints "disk <used> <total> <mount>" and "<item> <bytes>" lines (tab separated) as they are known;
                                     freed: right after cleaning, btrfs only counts that in up to 30 s later unless it is synced
  yukishell-storage.py clean <item>  packages | aur | thumbnails | wallpapers
Only the places below are ever touched, nothing in them that a program has open, and nothing while packages are being installed."""
import os, re, shutil, subprocess, sys

HOME = os.path.expanduser("~")
CACHE = os.environ.get("XDG_CACHE_HOME") or HOME + "/.cache"
TRASH = (os.environ.get("XDG_DATA_HOME") or HOME + "/.local/share") + "/Trash/files"
ROOT = os.environ.get("YUKI_STORAGE_ROOT", "")      # tests only
PACCACHE = "/usr/bin/paccache"
C = dict(os.environ, LC_ALL="C")


def run(*a, **k):
    return subprocess.run(a, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, env=C, **k)


def size(path):
    """Bytes on disk below path, without following links."""
    try:
        st = os.lstat(path)
    except OSError:
        return 0
    n = st.st_blocks * 512
    if os.path.isdir(path) and not os.path.islink(path):
        for d, dirs, files in os.walk(path):
            for f in dirs + files:
                try:
                    n += os.lstat(os.path.join(d, f)).st_blocks * 512
                except OSError:
                    pass
    return n


def entries(d):
    try:
        return sorted(os.path.join(d, n) for n in os.listdir(d))
    except OSError:
        return []


def drop(path):
    if os.path.isdir(path) and not os.path.islink(path):
        shutil.rmtree(path, ignore_errors=True)
    else:
        try:
            os.unlink(path)
        except OSError:
            pass


def aur():
    """What yay and paru downloaded and built. Their git clones stay, with any PKGBUILD you changed."""
    out = []
    for clone in entries(CACHE + "/yay") + entries(CACHE + "/paru/clone"):
        if os.path.isdir(clone + "/.git") and not os.path.islink(clone):
            # its own settings may name a program to run, or another folder as its work tree
            r = run("git", "--git-dir=.git", "--work-tree=.", "-c", "core.fsmonitor=false", "ls-files", "--others", "--directory", "-z", cwd=clone)
            out += [os.path.join(clone, os.fsdecode(n).rstrip("/")) for n in r.stdout.split(b"\0") if n]
    return out


def thumbnails():
    return entries(CACHE + "/thumbnails")


def wallpapers():
    """Videos converted for the wallpaper (made again when needed), except the ones playing now."""
    used = set()
    for pid in filter(str.isdigit, os.listdir("/proc")):
        for fd in entries(f"/proc/{pid}/fd"):
            try:
                used.add(os.readlink(fd))
            except OSError:
                pass
    return [f for f in entries(CACHE + "/yukishell/anim") if f.endswith(".mp4") and os.path.realpath(f) not in used]


FILES = {"aur": aur, "thumbnails": thumbnails, "wallpapers": wallpapers}


def packages():
    """What removing all but the two newest versions of every package would free."""
    if not os.access(ROOT + PACCACHE, os.X_OK):
        return 0
    m = re.search(rb"disk space saved: ([\d.]+) ([KMGT]?)i?B", run(ROOT + PACCACHE, "-dk2").stdout)
    return int(float(m[1]) * 1024 ** b" KMGT".index(m[2] or b" ")) if m else 0


def busy():
    return os.path.exists(ROOT + "/var/lib/pacman/db.lck") or any(run("pgrep", "-u", str(os.getuid()), "-x", p).stdout for p in ("yay", "paru", "makepkg"))


def sizes():
    sys.stdout.reconfigure(errors="replace")
    def say(*a):
        print(*a, sep="\t", flush=True)
    seen = set()
    with open("/proc/self/mounts", errors="surrogateescape") as f:
        mounts = sorted((l.split() for l in f), key=lambda m: len(m[1]))       # "/" before the other places the same disk is at
    for dev, at in ((m[0], m[1]) for m in mounts):
        at = re.sub(r"\\(\d{3})", lambda o: chr(int(o[1], 8)), at)
        if not dev.startswith("/dev/") or dev.startswith("/dev/loop") or dev in seen or at.startswith("/boot"):
            continue
        seen.add(dev)
        try:
            v = os.statvfs(at)
        except OSError:
            continue
        say("disk", (v.f_blocks - v.f_bfree) * v.f_frsize, (v.f_blocks - v.f_bfree + v.f_bavail) * v.f_frsize, at)
    say("trash", sum(map(size, entries(TRASH))))
    for k, find in FILES.items():
        say(k, sum(map(size, find())))
    say("packages", packages())


def clean(item):
    if item in ("aur", "packages") and busy():
        return 3
    if item == "packages":
        return subprocess.run(["pkexec", PACCACHE, "-rk2"], stdout=subprocess.DEVNULL).returncode
    for path in FILES[item]():
        drop(path)
    return 0


if __name__ == "__main__":
    a = sys.argv[1:]
    if a in (["sizes"], ["sizes", "freed"]):
        if a[1:]:
            run("sync", "-f", HOME, "/")
        sizes()
    elif len(a) == 2 and a[0] == "clean" and (a[1] in FILES or a[1] == "packages"):
        sys.exit(clean(a[1]))
    else:
        sys.exit(__doc__)
