#!/usr/bin/env python3
"""The phone in the menu bar: a phone plugged in by USB, through KDE's MTP service (kmtpd, org.kde.kmtpd5).

  yukishell-phone.py watch            one JSON line {"devices": [{"path", "name"}]} now and after every plug / unplug
  yukishell-phone.py import <device>  copies the phone's DCIM folder (camera, screenshots) to ~/Pictures/<phone name>/,
                                      printing {"total"}, {"done", "copied", "skipped"} and at the end {"result": {...}}
  yukishell-phone.py selftest         checks the type and date fixes

The import copies only pictures it doesn't have yet (same name, or same name with its real extension, and the same size), names
a file by what it really is (phones save WebP pictures as .jpg) and dates it from the phone, or from its name when the phone's
date is impossible (some copies come out dated 2446).
"""
import json, os, re, sys, time

BUS, ROOT = "org.kde.kmtpd5", "/modules/kmtpd"
DAEMON, DEVICE, STORAGE = "org.kde.kmtp.Daemon", "org.kde.kmtp.Device", "org.kde.kmtp.Storage"
FOLDER = "inode/directory"

# real type from the first bytes → the extensions that are right for it (the first is the one to use)
EXTS = {"jpeg": ["jpg", "jpeg"], "png": ["png"], "gif": ["gif"], "webp": ["webp"], "heic": ["heic", "heif"]}


def kind(head):
    if head[:3] == b"\xff\xd8\xff": return "jpeg"
    if head[:8] == b"\x89PNG\r\n\x1a\n": return "png"
    if head[:4] == b"GIF8": return "gif"
    if head[:4] == b"RIFF" and head[8:12] == b"WEBP": return "webp"
    if head[4:8] == b"ftyp" and head[8:12] in (b"heic", b"heix", b"mif1", b"msf1", b"heis"): return "heic"
    return None   # videos and anything else keep their name


def fixed_name(name, head):
    k = kind(head)
    stem, dot, ext = name.rpartition(".")
    if not k or not dot or ext.lower() in EXTS[k]: return name
    return stem + "." + EXTS[k][0]


LOW = time.mktime((1990, 1, 1, 0, 0, 0, 0, 0, -1))


def from_name(name):
    """The time a phone wrote into a file's name (IMG_20241203_142233, Screenshot_2024-12-03-14-22-33, 1777783437796_100)."""
    m = re.search(r"(?<!\d)(\d{4})-?(\d{2})-?(\d{2})[_-](\d{2})-?(\d{2})-?(\d{2})(?!\d)", name)
    if m:
        try: return time.mktime(tuple(int(g) for g in m.groups()) + (0, 0, -1))
        except (OverflowError, ValueError): return None
    m = re.match(r"(\d{13})(?!\d)", name)   # milliseconds since 1970
    return int(m.group(1)) / 1000 if m else None


def good_time(name, phone_time, now):
    def ok(t): return t is not None and LOW <= t <= now + 86400
    if ok(phone_time): return phone_time
    t = from_name(name)
    return t if ok(t) else now


def selftest():
    now = time.mktime((2026, 12, 24, 12, 0, 0, 0, 0, -1))
    jpg, webp = b"\xff\xd8\xff\xe0" + b"\0" * 8, b"RIFF\0\0\0\0WEBPVP8 "
    assert fixed_name("IMG_1.jpg", webp) == "IMG_1.webp"
    assert fixed_name("IMG_1.JPEG", jpg) == "IMG_1.JPEG"
    assert fixed_name("a.png", jpg) == "a.jpg"
    assert fixed_name("clip.mp4", b"\0\0\0\x18ftypmp42") == "clip.mp4"
    assert fixed_name("noext", webp) == "noext"
    good = time.mktime((2024, 12, 3, 14, 22, 33, 0, 0, -1))
    assert good_time("IMG_20241203_142233.jpg", good, now) == good
    y2446 = time.mktime((2446, 1, 1, 0, 0, 0, 0, 0, -1))
    assert good_time("IMG_20241203_142233.jpg", y2446, now) == good
    assert good_time("Screenshot_2024-12-03-14-22-33-123_com.app.jpg", 0, now) == good
    assert good_time("1733210553000_100.png", y2446, now) == 1733210553
    assert good_time("photo.jpg", y2446, now) == now
    assert good_time("IMG_29991203_142233.jpg", -5, now) == now   # a name from the future is no better
    print("ok")


def bus():
    from gi.repository import Gio
    return Gio.bus_get_sync(Gio.BusType.SESSION)


def call(con, obj, iface, method, args=None, sig=None, fds=None):
    from gi.repository import GLib
    params = GLib.Variant(sig, args) if sig else None
    if fds is None:
        return con.call_sync(BUS, obj, iface, method, params, None, 0, 120000, None).unpack()
    res = con.call_with_unix_fd_list_sync(BUS, obj, iface, method, params, None, 0, 120000, fds, None)
    return res[0].unpack()


def prop(con, obj, iface, name):
    return call(con, obj, "org.freedesktop.DBus.Properties", "Get", (iface, name), "(ss)")[0]


def devices(con):
    try: paths = call(con, ROOT, DAEMON, "listDevices")[0]
    except Exception: return []   # KDE's MTP service isn't there (yet)
    out = []
    for p in paths:
        try: out.append({"path": p, "name": prop(con, p, DEVICE, "friendlyName") or "Phone"})
        except Exception: pass
    return out


def emit(o):
    try: print(json.dumps(o, ensure_ascii=False), flush=True)
    except BrokenPipeError: os._exit(0)   # the shell that reads us is gone


def watch():
    from gi.repository import GLib
    con = bus()
    last = [None]
    def show(*_):
        d = devices(con)
        if d != last[0]: last[0] = d; emit({"devices": d})
    con.signal_subscribe(BUS, DAEMON, "devicesChanged", ROOT, None, 0, lambda *a: GLib.timeout_add(400, lambda: show() and False))
    # the service starting or going away (KDE starts it on demand)
    con.signal_subscribe("org.freedesktop.DBus", "org.freedesktop.DBus", "NameOwnerChanged", "/org/freedesktop/DBus", BUS, 0,
                         lambda *a: GLib.timeout_add(400, lambda: show() and False))
    show()
    loop, parent = GLib.MainLoop(), os.getppid()
    # a shell that quits or crashes leaves us running otherwise (nothing to write to until the next plug)
    GLib.timeout_add_seconds(5, lambda: os.getppid() == parent or loop.quit())
    loop.run()


def files(con, storage, folder):
    """(path on the phone, path under DCIM, size, phone time) of every file below folder, depth first."""
    items, err = call(con, storage, STORAGE, "getFilesAndFolders", (folder,), "(s)")
    if err: return
    for (_id, _parent, _sid, name, size, mtime, mime) in items:
        p = folder.rstrip("/") + "/" + name
        if mime == FOLDER:
            if not name.startswith("."): yield from files(con, storage, p)   # .thumbnails, .trashed-*
        else:
            yield p, size, mtime


def fetch(con, storage, src, out):
    from gi.repository import Gio, GLib
    done = []
    sub = con.signal_subscribe(BUS, STORAGE, "copyFinished", storage, None, 0, lambda *a: done.append(a[5].unpack()[0]))
    fd = os.open(out, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o644)
    try:
        fl = Gio.UnixFDList.new(); idx = fl.append(fd)
        (err,) = call(con, storage, STORAGE, "getFileToFileDescriptor", (idx, src), "(hs)", fl)
    finally:
        os.close(fd)
    if err: con.signal_unsubscribe(sub); return False
    ctx, end = GLib.MainContext.default(), time.time() + 600
    while not done and time.time() < end: ctx.iteration(True)
    con.signal_unsubscribe(sub)
    return bool(done) and done[0] == 0


def have(folder, name, size):
    """Already imported: the same file, or the same one under its fixed name."""
    stem = name.rpartition(".")[0] or name
    try: names = os.listdir(folder)
    except FileNotFoundError: return False
    for n in names:
        if (n == name or (n.rpartition(".")[0] or n) == stem) and os.path.getsize(os.path.join(folder, n)) == size: return True
    return False


def import_photos(dev):
    con = bus()
    name = prop(con, dev, DEVICE, "friendlyName") or "Phone"
    dest = os.path.join(os.path.expanduser("~/Pictures"), name.replace("/", "-"))
    todo = []
    for st in call(con, dev, DEVICE, "listStorages")[0]:
        todo += [(st,) + f for f in files(con, st, "/DCIM")]
    emit({"total": len(todo)})
    r = {"copied": 0, "skipped": 0, "fixedDates": 0, "fixedTypes": 0, "failed": 0, "dir": dest}
    now = time.time()
    for i, (st, src, size, mtime) in enumerate(todo):
        rel = src[len("/DCIM/"):]
        folder = os.path.join(dest, os.path.dirname(rel)); base = os.path.basename(rel)
        if have(folder, base, size):
            r["skipped"] += 1
        else:
            os.makedirs(folder, exist_ok=True)
            part = os.path.join(folder, "." + base + ".part")
            if fetch(con, st, src, part) and os.path.getsize(part) == size:
                with open(part, "rb") as f: head = f.read(16)
                final = fixed_name(base, head)
                t = good_time(base, mtime, now)
                os.utime(part, (t, t))
                os.replace(part, os.path.join(folder, final))
                r["copied"] += 1
                r["fixedTypes"] += final != base
                r["fixedDates"] += t != mtime
            else:
                if os.path.exists(part): os.remove(part)
                r["failed"] += 1
        emit({"done": i + 1, "copied": r["copied"], "skipped": r["skipped"]})
    emit({"result": r})


if __name__ == "__main__":
    a = sys.argv[1:]
    if a == ["selftest"]: selftest()
    elif a == ["watch"]: watch()
    elif len(a) == 2 and a[0] == "import": import_photos(a[1])
    else: sys.exit(__doc__)
