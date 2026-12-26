.pragma library
// Numbers for the menu bar's system monitor, read from the text of /proc files. Pure functions: tools/test-sysstats.js runs them.

// /proc/stat, first line: how busy the processor was since the last reading ({ idle, total }, or null the first time)
function cpu(text, prev) {
    var f = String(text).split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number);   // guest time is already in user time
    if (f.length < 4 || f.some(isNaN)) return { now: prev, pct: 0 };
    var now = { idle: f[3] + (f[4] || 0), total: f.reduce(function (a, b) { return a + b; }, 0) };
    var d = prev ? now.total - prev.total : 0;
    return { now: now, pct: d > 0 ? Math.max(0, Math.min(100, Math.round(100 * (1 - (now.idle - prev.idle) / d)))) : 0 };
}

// /proc/meminfo: memory that programs can't have, in percent
function memory(text) {
    var t = /MemTotal:\s+(\d+)/.exec(text), a = /MemAvailable:\s+(\d+)/.exec(text);
    return t && a && Number(t[1]) > 0 ? Math.round(100 * (1 - a[1] / t[1])) : 0;
}

// /proc/net/dev: bytes in and out over the real adapters. Bridges, containers and VPNs carry the same bytes a second time
function net(text) {
    var o = { rx: 0, tx: 0 };
    String(text).split("\n").forEach(function (l) {
        var m = /^\s*([^:\s]+):\s*(.*)$/.exec(l);
        if (!m || /^(lo$|veth|docker|br-|virbr|vnet|tun|tap|wg|tailscale|podman|CloudflareWARP|proton)/.test(m[1])) return;
        var f = m[2].trim().split(/\s+/);
        o.rx += Number(f[0]) || 0; o.tx += Number(f[8]) || 0;
    });
    return o;
}

// bytes a second, always at most 4 characters and a unit, so the bar keeps still
function rate(bytes) {
    var v = Math.max(0, bytes) / 1000, u = ["KB/s", "MB/s", "GB/s"], i = 0;
    while (v >= 999.5 && i < 2) { v /= 1000; i++; }
    return (i > 0 && v < 9.95 ? v.toFixed(1) : String(Math.round(v))) + " " + u[i];
}
