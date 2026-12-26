// Spotlight's money and dictionary lookups
const fs = require("fs"), path = require("path"), assert = require("assert");
const src = fs.readFileSync(path.join(__dirname, "../shell/YukiShell/Lookup.js"), "utf8").replace(/^\.pragma.*/m, "");
const L = new Function(src + "; return { money, convert, amountText, word, definitions };")();
const M = (q) => { const m = L.money(q); return m && [m.amount, m.from, m.to]; };

assert.deepStrictEqual(M("100 usd to vnd"), [100, "USD", "VND"]);
assert.deepStrictEqual(M("$1,250.50 in eur"), [1250.5, "USD", "EUR"]);
assert.deepStrictEqual(M("100k vnd to usd"), [100000, "VND", "USD"]);
assert.deepStrictEqual(M("1.5m đ in dollars"), [1.5e6, "VND", "USD"]);
assert.deepStrictEqual(M("20 euros to pounds"), [20, "EUR", "GBP"]);
assert.deepStrictEqual(M("usd to vnd"), [1, "USD", "VND"]);
assert.deepStrictEqual(M("5€ to ¥"), [5, "EUR", "JPY"]);
for (const q of ["how to fix", "path to exile", "5 km in mi", "usd", "100 usd", "100 usd to usd", "1.2.3 usd to eur", "k usd to eur", "log in", ""])
    assert.strictEqual(M(q), null, q);

const rates = { USD: 1, EUR: 0.8, VND: 25000 };
assert.strictEqual(L.convert({ amount: 10, from: "EUR", to: "VND" }, rates), 312500);
assert.strictEqual(L.convert({ amount: 10, from: "EUR", to: "XYZ" }, rates), null);
assert.strictEqual(L.amountText(312500.4, "VND"), "312,500");
assert.strictEqual(L.amountText(1234.5, "EUR"), "1,234.50");
assert.strictEqual(L.amountText(0.0000391, "USD"), "0.0000391");
assert.strictEqual(L.amountText(0.00004, "VND"), "0.00004");

assert.strictEqual(L.word("define Serendipity"), "serendipity");
assert.strictEqual(L.word("def ice cream"), "ice cream");
for (const q of ["define", "define ", "definefoo", "default", "define a/b?x=1", "undefined"]) assert.strictEqual(L.word(q), "", q);

const api = JSON.stringify([{ phonetic: "/x/", meanings: [{ partOfSpeech: "noun", definitions: [{ definition: "One." }, { definition: "Two." }, { definition: "Three." }] },
                                                          { partOfSpeech: "verb", definitions: [{ definition: "Act." }] }] }]);
assert.deepStrictEqual(L.definitions(api), { phonetic: "/x/", list: [["noun", "One."], ["noun", "Two."], ["verb", "Act."]] });
for (const bad of ["", "{}", "[]", "<html>", '[{"meanings":[{}]}]', "null", "[null]", '[{"meanings":5}]', '[{"meanings":"abc"}]', '[{"meanings":[null]}]',
    '[{"meanings":[{"definitions":"abc"}]}]', '[{"meanings":[{"definitions":[{"definition":{"a":1}}]}]}]']) assert.deepStrictEqual(L.definitions(bad).list, [], bad);
