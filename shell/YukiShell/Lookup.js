.pragma library
// What Spotlight can look up online: money ("100 usd to vnd") and English words ("define serendipity")

var signs = { "$": "USD", "€": "EUR", "£": "GBP", "¥": "JPY", "₫": "VND", "đ": "VND", "₩": "KRW", "₹": "INR", "₽": "RUB", "฿": "THB" };
var names = { dollar: "USD", buck: "USD", euro: "EUR", pound: "GBP", yen: "JPY", dong: "VND", won: "KRW", yuan: "CNY", rmb: "CNY", rupee: "INR", ruble: "RUB", baht: "THB", franc: "CHF" };
var common = " USD EUR GBP JPY VND KRW CNY INR RUB THB CHF CAD AUD NZD SGD HKD TWD MYR IDR PHP SEK NOK DKK PLN CZK HUF TRY BRL MXN ZAR AED SAR ILS UAH ";
var noCents = " VND JPY KRW IDR ";

function currency(x) {
    x = String(x || "").toLowerCase();
    return signs[x] || names[x] || names[x.replace(/s$/, "")] || (/^[a-z]{3}$/.test(x) ? x.toUpperCase() : "");
}
function money(q) {
    var m = /^([$€£¥₫₩₹₽฿])?\s*(\d{1,3}(?:,\d{3})+(?:\.\d+)?|\d+(?:\.\d+)?)?\s*(?:([kmb])\b)?\s*([$€£¥₫đ₩₹₽฿]|[a-z]+)?\s*\b(?:to|in)\s+([$€£¥₫đ₩₹₽฿]|[a-z]+)$/i.exec(String(q || "").trim());
    if (!m || (m[1] && m[4]) || (m[3] && !m[2])) return null;
    var from = currency(m[1] || m[4]), to = currency(m[5]);
    if (from === "" || to === "" || from === to) return null;
    // "how to fix" has two three-letter words as well: without an amount both must be well-known currencies
    if (!m[2] && (common.indexOf(" " + from + " ") < 0 || common.indexOf(" " + to + " ") < 0)) return null;
    var mul = { k: 1e3, m: 1e6, b: 1e9 }[(m[3] || "").toLowerCase()] || 1;
    return { amount: m[2] ? Number(m[2].replace(/,/g, "")) * mul : 1, from: from, to: to };
}
function convert(m, rates) {
    return rates[m.from] > 0 && rates[m.to] > 0 ? m.amount / rates[m.from] * rates[m.to] : null;
}
function amountText(v, code) {
    if (v > 0 && v < 0.01) return v.toFixed(20).replace(/^(0\.0*\d{1,3}).*$/, "$1").replace(/0+$/, "");
    var t = v.toFixed(noCents.indexOf(" " + code + " ") >= 0 && v >= 1 ? 0 : 2).split(".");
    return t[0].replace(/\B(?=(\d{3})+$)/g, ",") + (t[1] ? "." + t[1] : "");
}

function word(q) {
    var m = /^(?:define|def)\s+([a-z][a-z' -]{0,40})$/i.exec(String(q || "").trim());
    return m ? m[1].trim().toLowerCase() : "";
}
function definitions(text) {   // at most two for each kind of word (noun, verb…)
    var out = { phonetic: "", list: [] }, d;
    try {   // an answer in another shape counts as no answer
        d = JSON.parse(text);
        out.phonetic = String(d[0].phonetic || "");
        d[0].meanings.forEach(function (m) {
            m.definitions.slice(0, 2).forEach(function (x) { if (typeof x.definition === "string" && x.definition) out.list.push([String(m.partOfSpeech || ""), x.definition]); });
        });
    } catch (e) {}
    out.list = out.list.slice(0, 7);
    return out;
}
