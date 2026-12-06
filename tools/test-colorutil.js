// node tools/test-colorutil.js : checks ColorUtil's OKLCH helpers, the ink on accent fills and the colour picker grid (run by tools/check)
const fs = require("fs"), assert = require("assert");
const src = fs.readFileSync(__dirname + "/../shell/YukiShell/ColorUtil.js", "utf8").replace(/^\.pragma.*$/m, "");
const U = new Function(src + "; return { oklch, fromOklch, ink, palette };")();
const col = h => ({ r: parseInt(h.substr(1, 2), 16) / 255, g: parseInt(h.substr(3, 2), 16) / 255, b: parseInt(h.substr(5, 2), 16) / 255 });

for (const h of ["#eeacbe", "#0a84ff", "#30d158", "#ff453a", "#8e8e93", "#000000", "#ffffff"]) {
    const o = U.oklch(col(h));
    assert.strictEqual(U.fromOklch(o.l, o.c, o.h), h, "round trip " + h);
}
assert(Math.abs(U.oklch(col("#ffffff")).l - 1) < 1e-3 && U.oklch(col("#000000")).l < 1e-3);
assert(Math.abs(U.oklch(col("#eeacbe")).l - 0.81) < 0.01);
// light accents get dark text, dark ones and the red of a destructive confirm keep white
assert.strictEqual(U.ink(col("#eeacbe")), "#141418");
assert.strictEqual(U.ink(col("#30d158")), "#141418");
assert.strictEqual(U.ink(col("#0a84ff")), "#ffffff");
assert.strictEqual(U.ink(col("#ff453a")), "#ffffff");
// out-of-gamut chroma is lowered, never clipped into another lightness
const vivid = U.oklch(col(U.fromOklch(0.9, 0.4, 260)));
assert(Math.abs(vivid.l - 0.9) < 0.01, "gamut mapping kept L");

const p = U.palette();
assert(p.length === 72 && p.every(h => /^#[0-9a-f]{6}$/.test(h)));
for (let r = 0; r < 5; r++) {
    const ls = p.slice(r * 12, r * 12 + 12).map(h => U.oklch(col(h)).l);
    assert(Math.max(...ls) - Math.min(...ls) < 0.01, "picker row " + r + " is one lightness");
}
console.log("colorutil ok");
