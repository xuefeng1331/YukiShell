.pragma library

function hex2(n) {
    n = Math.max(0, Math.min(255, Math.round(n)));
    return (n < 16 ? "0" : "") + n.toString(16);
}

function fromRgb(r, g, b) { return "#" + hex2(r) + hex2(g) + hex2(b); }

function parse(text) {
    var s = String(text === undefined || text === null ? "" : text).trim().toLowerCase();
    if (s === "") return "";
    var m = /^#?([0-9a-f]{3})$/.exec(s);
    if (m) return "#" + m[1][0] + m[1][0] + m[1][1] + m[1][1] + m[1][2] + m[1][2];
    m = /^#?([0-9a-f]{6})([0-9a-f]{2})?$/.exec(s);
    if (m) return "#" + m[1];
    m = /^(?:rgba?)?\s*\(?\s*(\d{1,3})\s*[, ]\s*(\d{1,3})\s*[, ]\s*(\d{1,3})(?:\s*[,\/ ]\s*[\d.]+%?)?\s*\)?$/.exec(s);
    if (m) {
        var r = parseInt(m[1]), g = parseInt(m[2]), b = parseInt(m[3]);
        if (r > 255 || g > 255 || b > 255) return "";
        return fromRgb(r, g, b);
    }
    return "";
}

function rgbText(hex) {
    var h = parse(hex);
    if (h === "") return "";
    return parseInt(h.substr(1, 2), 16) + ", " + parseInt(h.substr(3, 2), 16) + ", " + parseInt(h.substr(5, 2), 16);
}

function fromHsl(h, s, l) {
    var c = (1 - Math.abs(2 * l - 1)) * s, hp = (((h % 360) + 360) % 360) / 60;
    var x = c * (1 - Math.abs(hp % 2 - 1)), r = 0, g = 0, b = 0;
    if (hp < 1) { r = c; g = x; } else if (hp < 2) { r = x; g = c; } else if (hp < 3) { g = c; b = x; }
    else if (hp < 4) { g = x; b = c; } else if (hp < 5) { r = x; b = c; } else { r = c; b = x; }
    var m = l - c / 2;
    return fromRgb((r + m) * 255, (g + m) * 255, (b + m) * 255);
}

// OKLCH (OKLab in polar form): L is perceived lightness 0..1, and the same L looks equally light whatever the hue. HSL's
// lightness doesn't do that: an HSL yellow looks far brighter than an HSL blue of the same L.
function lin(c) { return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); }
function gam(c) { return c <= 0.0031308 ? 12.92 * c : 1.055 * Math.pow(c, 1 / 2.4) - 0.055; }

function oklch(col) {   // col: a QML color (r, g, b in 0..1)
    var r = lin(col.r), g = lin(col.g), b = lin(col.b);
    var l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
    var m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
    var s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
    var A = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s;
    var B = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s;
    return { l: 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, c: Math.sqrt(A * A + B * B),
             h: (Math.atan2(B, A) * 180 / Math.PI + 360) % 360 };
}

function oklchLinear(L, C, h) {
    var a = C * Math.cos(h * Math.PI / 180), b = C * Math.sin(h * Math.PI / 180);
    var l = Math.pow(L + 0.3963377774 * a + 0.2158037573 * b, 3);
    var m = Math.pow(L - 0.1055613458 * a - 0.0638541728 * b, 3);
    var s = Math.pow(L - 0.0894841775 * a - 1.2914855480 * b, 3);
    return [4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
            -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
            -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s];
}

// back to "#rrggbb"; a chroma the screen can't show is lowered until it fits, so lightness and hue stay what was asked
function fromOklch(L, C, h) {
    L = Math.max(0, Math.min(1, L));
    function fits(v) { return v[0] > -1e-4 && v[0] < 1.0001 && v[1] > -1e-4 && v[1] < 1.0001 && v[2] > -1e-4 && v[2] < 1.0001; }
    var lo = 0, hi = Math.max(0, C), v = oklchLinear(L, hi, h);
    if (!fits(v)) {
        for (var i = 0; i < 20; i++) { var mid = (lo + hi) / 2; if (fits(oklchLinear(L, mid, h))) lo = mid; else hi = mid; }
        v = oklchLinear(L, lo, h);
    }
    return fromRgb(gam(Math.max(0, Math.min(1, v[0]))) * 255, gam(Math.max(0, Math.min(1, v[1]))) * 255, gam(Math.max(0, Math.min(1, v[2]))) * 255);
}

// text on a coloured fill: near-black on light fills, white on dark ones (white on a light pink accent was about 1.9:1)
function ink(col) { return oklch(col).l > 0.72 ? "#141418" : "#ffffff"; }

// the colour picker's grid: every row one perceived lightness, so its yellows no longer outshine its blues
function palette() {
    var rows = [[0.92, 0.06], [0.84, 0.11], [0.74, 0.15], [0.62, 0.16], [0.48, 0.13]], out = [];
    for (var r = 0; r < rows.length; r++)
        for (var c = 0; c < 12; c++) out.push(fromOklch(rows[r][0], rows[r][1], 25 + c * 30));
    for (var g = 0; g < 12; g++) out.push(fromOklch(g / 11, 0, 0));
    return out;
}
