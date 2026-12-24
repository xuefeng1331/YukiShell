// node tools/test-mission-layout.js : checks MissionLayout.grid and .arrange (run by tools/check)
const fs = require("fs"), assert = require("assert");
const src = fs.readFileSync(__dirname + "/../shell/YukiShell/MissionLayout.js", "utf8").replace(/^\.pragma.*$/m, "");
const { grid, arrange } = new Function(src + "; return { grid, arrange };")();

const overlap = (a, b) => a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
for (const n of [1, 2, 3, 5, 8, 13]) {
    const sizes = Array.from({ length: n }, (_, i) => ({ w: 800 + 97 * i, h: 500 + 61 * (i % 3) }));
    const out = grid(sizes, 1800, 860, 40, 0.85);
    assert.strictEqual(out.length, n);
    out.forEach((r, i) => {
        assert.ok(r.x >= -0.01 && r.y >= -0.01 && r.x + r.w <= 1800.01 && r.y + r.h <= 860.01, `n=${n} #${i} outside`);
        assert.ok(Math.abs(r.w / r.h - sizes[i].w / sizes[i].h) < 1e-6, `n=${n} #${i} aspect changed`);
        assert.ok(r.w <= sizes[i].w * 0.85 + 1e-6, `n=${n} #${i} too big`);
        out.forEach((o, j) => { if (j > i) assert.ok(!overlap(r, o), `n=${n} #${i} overlaps #${j}`); });
    });
}
assert.deepStrictEqual(grid([], 100, 100, 10, 1), []);

// arrange (natural layout, grid when that would be much smaller): inside the area, one gap apart, shapes kept, left stays left
const cases = {
    "side by side": [{ x: 0, y: 0, w: 900, h: 1000 }, { x: 960, y: 0, w: 900, h: 1000 }],
    "same place": [0, 1, 2].map(() => ({ x: 500, y: 300, w: 800, h: 500 })),
    "piled up": Array.from({ length: 14 }, (_, i) => ({ x: 600 + i * 5, y: 300 + i * 5, w: 800, h: 600 })),
    "tiny and huge": [{ x: 0, y: 0, w: 1900, h: 1040 }, { x: 900, y: 500, w: 120, h: 80 }],
};
for (const [name, rects] of Object.entries(cases)) {
    const out = arrange(rects, 1780, 800, 36, 0.85);
    assert.strictEqual(out.length, rects.length, name);
    out.forEach((r, i) => {
        assert.ok(r.x >= -0.5 && r.y >= -0.5 && r.x + r.w <= 1780.5 && r.y + r.h <= 800.5, `${name} #${i} outside`);
        assert.ok(Math.abs(r.w / r.h - rects[i].w / rects[i].h) < 1e-6, `${name} #${i} aspect changed`);
        out.forEach((o, j) => { if (j > i) assert.ok(!overlap(r, o), `${name} #${i} overlaps #${j}`); });
    });
}
const sb = arrange(cases["side by side"], 1780, 800, 36, 0.85);
assert.ok(sb[0].x < sb[1].x, "side by side: left stays left");
assert.deepStrictEqual(arrange([], 100, 100, 10, 1), []);
console.log("mission layout ok");
