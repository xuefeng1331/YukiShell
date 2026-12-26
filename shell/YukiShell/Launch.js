.pragma library

// Starts a desktop entry through Hyprland so the window opens tiled or floating, whatever "Open windows floating" says.
// An app that hands the launch to a copy already running (Discord, Spotify...) opens where its own rules put it.
function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }

function argv(entry, floating, terminal, files) {
    var parts = Array.prototype.slice.call(entry && entry.command ? entry.command : []);
    if (files) {   // at the end, or between the markers flatpak uses ("@@u %U @@")
        var at = parts.findIndex(function (x) { return /^@@u?$/.test(x); });
        parts.splice.apply(parts, [at < 0 ? parts.length : at + 1, 0].concat(files));
    }
    var cmd = parts.map(q).join(" ");
    if (!cmd) return null;
    if (floating && /^chromium/.test(entry.id))  // Chromium windows always tile by rule; this helper floats one anyway
        return ["sh", "-c", 'exec "$HOME/.config/hypr/bin/float-chromium"'];
    if (entry.runInTerminal) cmd = (terminal || "kitty") + " -e " + cmd;
    if (entry.workingDirectory) cmd = "cd " + q(entry.workingDirectory) + " && exec " + cmd;
    var opts = floating ? '{ float = true, center = true, size = "900 560" }' : "{ tile = true }";
    var eq = "==";
    while (cmd.indexOf("]" + eq + "]") >= 0) eq += "=";   // a file name can hold the end of the Lua string
    return ["hyprctl", "dispatch", "hl.dsp.exec_cmd([" + eq + "[" + cmd + "]" + eq + "], " + opts + ")"];
}

// opening files with an app: its Exec line says whether it takes them (%f %u one at a time, %F %U all at once; u as addresses)
function fileCode(entry) {
    var m = /%([fFuU])/.exec(String(entry && entry.execString || "").replace(/%%/g, ""));
    return m ? m[1] : "";
}
function takesFiles(entry) { return fileCode(entry) !== ""; }
function files(entry, urls, terminal) {
    var c = fileCode(entry);
    if (c === "") return null;
    var list = Array.prototype.map.call(urls, function (u) {
        u = String(u);
        if (!/^file:\/\//.test(u)) return u;
        var path = decodeURIComponent(u.slice(7));
        return /[uU]/.test(c) ? "file://" + path.split("/").map(encodeURIComponent).join("/") : path;
    });
    return (/[FU]/.test(c) ? [list] : list.map(function (x) { return [x]; })).map(function (l) { return argv(entry, false, terminal, l); });
}
