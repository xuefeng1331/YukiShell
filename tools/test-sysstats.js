// Checks the menu bar's system monitor numbers (SysStats.js): node tools/test-sysstats.js
const fs = require("fs"), path = require("path"), vm = require("vm"), assert = require("assert");
const S = {};
vm.runInNewContext(fs.readFileSync(path.join(__dirname, "../shell/YukiShell/SysStats.js"), "utf8").replace(/^\.pragma.*$/m, ""), S);

const a = S.cpu("cpu  100 0 100 800 0 0 0 0 50 0\ncpu0 1 2 3", null);
assert.strictEqual(a.pct, 0);                                                    // nothing to compare with yet
assert.strictEqual(S.cpu("cpu  150 0 150 900 0 0 0 0 99 0", a.now).pct, 50);     // 100 busy of 200 ticks; guest time not counted twice
assert.strictEqual(S.cpu("cpu  100 0 100 800 0 0 0 0 0 0", a.now).pct, 0);       // no time passed
assert.deepStrictEqual(S.cpu("", a.now).now, a.now);                             // an unreadable file keeps the last reading
assert.strictEqual(S.memory("MemTotal:       1000 kB\nMemFree: 1 kB\nMemAvailable:    250 kB\n"), 75);
assert.strictEqual(S.memory(""), 0);
const dev = "Inter-|   Receive  |  Transmit\n face |bytes packets|bytes\n    lo: 9 0 0 0 0 0 0 0 9 0\nenp3s0: 1000 1 0 0 0 0 0 0 200 1\nwlan0:50 1 0 0 0 0 0 0 5 1\n  wg0: 700 1 0 0 0 0 0 0 70 1\nveth12: 7 1 0 0 0 0 0 0 7 1\n";
assert.strictEqual(JSON.stringify(S.net(dev)), '{"rx":1050,"tx":205}');
assert.deepStrictEqual([0, 999, 12345, 999400, 999600, 1234567, 45e6, 2.5e9, -5].map(S.rate),
    ["0 KB/s", "1 KB/s", "12 KB/s", "999 KB/s", "1.0 MB/s", "1.2 MB/s", "45 MB/s", "2.5 GB/s", "0 KB/s"]);
console.log("sysstats: ok");
