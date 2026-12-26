// files dropped on a Dock app: Launch.files gives one command line per launch, null when the app takes no files
const fs = require("fs"), path = require("path"), assert = require("assert");
const src = fs.readFileSync(path.join(__dirname, "../shell/YukiShell/Launch.js"), "utf8").replace(/^\.pragma.*/m, "");
const L = new Function(src + "; return { argv, files, takesFiles };")();
const app = (execString, command, more) => Object.assign({ id: "x", execString, command }, more);
const line = (a) => /\[==\[(.*)\]==\]/s.exec(a[2])[1];
const urls = ["file:///home/me/a%20b.txt", "file:///home/me/it's.png"];

const many = L.files(app("edit %F", ["edit"]), urls, "kitty");
assert.deepStrictEqual(many.map(line), ["'edit' '/home/me/a b.txt' '/home/me/it'\\''s.png'"]);
const each = L.files(app("view %f", ["view"]), urls, "kitty");
assert.deepStrictEqual(each.map(line), ["'view' '/home/me/a b.txt'", "'view' '/home/me/it'\\''s.png'"]);
assert.deepStrictEqual(L.files(app("web %U", ["web"]), urls.slice(0, 1), "kitty").map(line), ["'web' 'file:///home/me/a%20b.txt'"]);
assert.deepStrictEqual(L.files(app("flatpak run --file-forwarding org.x @@u %U @@", ["flatpak", "run", "--file-forwarding", "org.x", "@@u", "@@"]), urls.slice(0, 1), "k").map(line),
    ["'flatpak' 'run' '--file-forwarding' 'org.x' '@@u' 'file:///home/me/a%20b.txt' '@@'"]);
assert.deepStrictEqual(L.files(app("vim %F", ["vim"], { runInTerminal: true }), urls.slice(0, 1), "kitty").map(line), ["kitty -e 'vim' '/home/me/a b.txt'"]);
// Qt hands addresses over half decoded: "a b%231.txt" is the file "a b#1.txt"
assert.deepStrictEqual(L.files(app("web %u", ["web"]), ["file:///home/me/a b%231 50%25.txt"], "k").map(line), ["'web' 'file:///home/me/a%20b%231%2050%25.txt'"]);
assert.deepStrictEqual(L.files(app("web %u", ["web"]), ["https://x.org/a%20b"], "k").map(line), ["'web' 'https://x.org/a%20b'"]);
// %% is a percent sign, no field code; a ]==] in a file name can't end the Lua string early
assert.strictEqual(L.takesFiles(app("calc --at 50%%F", ["calc"])), false);
assert.strictEqual(L.files(app("spotify", ["spotify"]), urls, "kitty"), null);
assert.strictEqual(L.takesFiles(null), false);
const evil = L.files(app("edit %F", ["edit"]), ["file:///tmp/a%5D==%5D,%20os.exit()"], "kitty")[0][2];
assert.ok(evil.startsWith("hl.dsp.exec_cmd([===[") && evil.split("]===]").length === 2, evil);
// starting an app without files stays as it was
assert.strictEqual(L.argv(app("spotify", ["spotify"]), false, "kitty")[2], "hl.dsp.exec_cmd([==['spotify']==], { tile = true })");
