// node tools/test-otp.js : checks Otp.code, the one-time code a notification's "Fill Code" button types (run by tools/check)
const fs = require("fs"), assert = require("assert");
const src = fs.readFileSync(__dirname + "/../shell/YukiShell/Otp.js", "utf8").replace(/^\.pragma.*$/m, "");
const O = new Function(src + "; return { code };")();

const yes = {
    "Your verification code is 123456": "123456",
    "G-482913 is your Google verification code.": "482913",
    "Your Discord code: 739 104": "739104",
    "Use 5821 to sign in. Don't share this one-time code.": "5821",
    "Ma OTP cua Quy khach la 82736451. Khong chia se ma nay.": "82736451",
    "Mã xác thực của bạn là 902114": "902114",
    "您的验证码是 663201，5分钟内有效": "663201",
    "Ваш код подтверждения: 4471": "4471",
};
for (const [text, want] of Object.entries(yes)) assert.strictEqual(O.code(text), want, text);

const no = [
    "Meeting moved to 2026 — see you in room 1204",                  // a year, no code word
    "Your order #483920 has shipped",                                // no code word, and an order number
    "Payment of $1250 received",
    "Call me back at 0912 345 678",
    "Lunch at 12:30, 4 people",
    "Open https://example.com/reset?token=938271 to verify",         // inside a link
    "Your PIN expires on 2026-12-31",
    "Your PIN was changed. Call 1800 5555 if this wasn't you",       // the end of a phone number
    "Use code SAVE20 to get 20% off your order 88123456",            // an order number without #
    "2FA was turned on for the account ending 4821",
    "",
];
for (const text of no) assert.strictEqual(O.code(text), "", text);
// a 4-digit number near "code" is taken (PR numbers look exactly like codes); the year is skipped
assert.strictEqual(O.code("Your code review on PR 1234 was approved in 2025"), "1234");
assert.strictEqual(O.code("x".repeat(2000) + " code 123456"), "", "long texts are cut at 800 characters");
console.log("otp ok");
