// what the bar and the Dock take from their settings files
const fs = require("fs"), path = require("path"), assert = require("assert");
const src = fs.readFileSync(path.join(__dirname, "../shell/YukiShell/SettingsFile.js"), "utf8").replace(/^\.pragma.*$/m, "");
const fits = new Function(src + "; return fits;")(), colour = { r: 1, hslHue: 0.5 };
for (const [was, v] of [[true, false], [1, 2.5], ["a", ""], [[], ["x"]], [["x"], []], [{}, { a: "4x1" }], [colour, "#ff0000"]]) assert(fits(was, v), JSON.stringify([was, v]));
for (const [was, v] of [[true, "false"], [true, null], [1, "1"], [1, NaN], [1, Infinity], ["a", 1], ["a", "x".repeat(5000)], [[], "x"], [[], {}], [[], [1]], [[], [null]], [[], ["x".repeat(5000)]],
    [[], Array(1001).fill("x")], [{}, []], [{}, null], [{}, "x"], [colour, 5], [colour, {}], [colour, "x".repeat(100)]]) assert(!fits(was, v), JSON.stringify([was, v]).slice(0, 80));
