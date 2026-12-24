.pragma library
// Mission Control: places windows (sizes [{w, h}], in reading order) in a W x H area, macOS style: an even grid whose row count
// gives the windows the biggest total size, short last row centred, never larger than maxScale. Returns [{x, y, w, h}].
function grid(sizes, W, H, gap, maxScale) {
    var n = sizes.length, best = null, i, r, c;
    if (n === 0 || W <= 0 || H <= 0) return [];
    for (var rows = 1; rows <= n; rows++) {
        var cols = Math.ceil(n / rows);
        var cw = (W - gap * (cols - 1)) / cols, ch = (H - gap * (rows - 1)) / rows;
        if (cw <= 0 || ch <= 0) continue;
        var tot = 0;
        for (i = 0; i < n; i++) tot += Math.min(maxScale, cw / sizes[i].w, ch / sizes[i].h);
        if (!best || tot > best.tot + 1e-6) best = { rows: Math.ceil(n / cols), cols: cols, cw: cw, ch: ch, tot: tot };
    }
    if (!best) return [];
    var out = [], gridH = best.rows * best.ch + (best.rows - 1) * gap;
    for (i = 0; i < n; i++) {
        r = Math.floor(i / best.cols); c = i % best.cols;
        var inRow = Math.min(best.cols, n - r * best.cols);
        var x0 = (W - (inRow * best.cw + (inRow - 1) * gap)) / 2 + c * (best.cw + gap);
        var y0 = (H - gridH) / 2 + r * (best.ch + gap);
        var s = Math.min(maxScale, best.cw / sizes[i].w, best.ch / sizes[i].h);
        out.push({ x: x0 + (best.cw - sizes[i].w * s) / 2, y: y0 + (best.ch - sizes[i].h * s) / 2, w: sizes[i].w * s, h: sizes[i].h * s });
    }
    return out;
}

// The "natural" layout macOS uses (ported from MacShell): every window starts at its real place and size (rects [{x, y, w, h}] in
// screen coordinates, any order), overlapping ones are pushed apart, then the whole group is scaled by one factor and centred in the
// W x H area, so sizes stay in proportion and what is on the left stays on the left. Returns { s: the scale, rects: [{x, y, w, h}] }
// in the same order. Four ways of pushing are tried (along the line between centres, or mostly along x or y) and the one that
// leaves the windows largest wins. The gap must be `gap` pixels on screen after shrinking, so each try separates again with the
// margin its scale needs (up to three passes).
function natural(rects, W, H, gap, maxS) {
    if (rects.length === 0 || W <= 0 || H <= 0) return { s: 1, rects: [] };
    var biases = [0, 1.15, 0.6, 2.5], best = null;
    for (var k = 0; k < biases.length; k++) {
        var margin = gap, r = rects, s = maxS;
        for (var pass = 0; pass < 3; pass++) {
            r = separate(rects, margin, biases[k]);
            s = scaleFor(r, W, H, maxS);
            var need = gap / Math.max(0.05, s);
            if (need <= margin * 1.1) break;
            margin = need;
        }
        if (best === null || s > best.s * 1.04) best = { s: s, r: r };
    }
    return { s: best.s, rects: fit(best.r, W, H, best.s) };
}
// no two rectangles closer than `margin`: bias 0 pushes a pair apart along the line between their centres (spreads a pile in every
// direction), bias > 0 along one axis (x when the x overlap is under bias times the y overlap). Windows at the very same place
// (centred floating windows of one size) split along a fixed spiral of angles, so the result is the same every time.
function separate(items, margin, bias) {
    var r = [], i, j;
    for (i = 0; i < items.length; i++) r.push({ x: items[i].x, y: items[i].y, w: items[i].w, h: items[i].h });
    for (var iter = 0; iter < 800; iter++) {
        var moved = false;
        for (i = 0; i < r.length; i++) {
            for (j = i + 1; j < r.length; j++) {
                var a = r[i], b = r[j];
                var dx = (b.x + b.w / 2) - (a.x + a.w / 2), dy = (b.y + b.h / 2) - (a.y + a.h / 2);
                var ox = (a.w + b.w) / 2 + margin - Math.abs(dx), oy = (a.h + b.h) / 2 + margin - Math.abs(dy);
                if (ox <= 0.5 || oy <= 0.5) continue;
                if (Math.abs(dx) < 1 && Math.abs(dy) < 1) { var ang = (i * 7 + j * 3) * 2.399963; dx = Math.cos(ang); dy = Math.sin(ang); }
                if (bias <= 0) {
                    var len = Math.sqrt(dx * dx + dy * dy), ux = Math.abs(dx / len), uy = Math.abs(dy / len);
                    var t = Math.min(ux > 0.001 ? ox / ux : 1e9, uy > 0.001 ? oy / uy : 1e9) / 2 + 0.5;
                    a.x -= dx / len * t; a.y -= dy / len * t; b.x += dx / len * t; b.y += dy / len * t;
                } else if (ox <= oy * bias) {
                    var sx = (dx >= 0 ? 1 : -1) * (ox / 2 + 0.5); a.x -= sx; b.x += sx;
                } else {
                    var sy = (dy >= 0 ? 1 : -1) * (oy / 2 + 0.5); a.y -= sy; b.y += sy;
                }
                moved = true;
            }
        }
        if (!moved) break;
    }
    return r;
}
function bounds(r) {
    var b = { x0: 1e9, y0: 1e9, x1: -1e9, y1: -1e9 };
    for (var i = 0; i < r.length; i++) {
        b.x0 = Math.min(b.x0, r[i].x); b.y0 = Math.min(b.y0, r[i].y);
        b.x1 = Math.max(b.x1, r[i].x + r[i].w); b.y1 = Math.max(b.y1, r[i].y + r[i].h);
    }
    return b;
}
function scaleFor(r, W, H, maxS) { var b = bounds(r); return Math.min(maxS, W / Math.max(1, b.x1 - b.x0), H / Math.max(1, b.y1 - b.y0)); }
function fit(r, W, H, s) {
    var b = bounds(r), ox = (W - (b.x1 - b.x0) * s) / 2, oy = (H - (b.y1 - b.y0) * s) / 2, out = [];
    for (var i = 0; i < r.length; i++) out.push({ x: ox + (r[i].x - b.x0) * s, y: oy + (r[i].y - b.y0) * s, w: r[i].w * s, h: r[i].h * s });
    return out;
}
// natural, unless pushing the windows apart leaves them much smaller than the grid would (many windows piled up): then the grid
function arrange(rects, W, H, gap, maxS) {
    if (rects.length === 0) return [];
    var g = grid(rects, W, H, gap, maxS), gs = 0;
    for (var i = 0; i < g.length; i++) gs = Math.max(gs, g[i].w / rects[i].w);
    var nat = natural(rects, W, H, gap, maxS);
    return nat.s >= gs * 0.85 ? nat.rects : g;
}
