.pragma library

// One-time codes (2FA) in notifications, for the "Fill Code" button: "Your verification code is 123456", "G-123456 is your Google
// code", "123 456". A 4–8 digit number counts only within 120 characters of a code word; years, prices, times, dates, phone numbers
// and numbers inside links or order numbers (#…) are skipped. Returns the digits, or "". (Port of MacShell PR #60's otpCode.)
var words = new RegExp("\\b(?:codes?|passcode|verification|verify|otp|one[- ]time|pin|2fa|two[- ]factor|authenticat\\w*)\\b"
                       + "|m[aã] x[aá]c (?:th[uự]c|minh|nh[aậ]n)|验证码|驗證碼|認証コード|確認コード|인증|код", "gi");

function code(text) {
    var s = String(text || "");
    if (s.length > 800) s = s.substring(0, 800);
    var keys = [], k;
    words.lastIndex = 0;
    while ((k = words.exec(s)) !== null) keys.push(k.index);
    if (keys.length === 0) return "";
    var re = /(^|[^\w$€£¥#\/=.,:+-])(?:G-)?(\d{3}[ -]\d{3}|\d{4,8})(?![\w$€£¥%]|[.,:\/ -]\d)/g;
    var best = "", bestD = 1e9, m;
    while ((m = re.exec(s)) !== null) {
        var digits = m[2].replace(/[ -]/g, "");
        if (/^(19|20)\d\d$/.test(digits)) continue;                      // a year
        var pos = m.index + m[1].length, d = 1e9, before = s.substring(Math.max(0, pos - 24), pos);
        if (/\d[ .-]$/.test(before)) continue;                          // the end of a phone number: "Call 1800 5555"
        if (/\b(?:order|account|acct|card|ending(?: in)?|invoice|ticket|call|phone|tel|hotline)\s*(?:no\.?|number)?\s*[:#]?\s*$/i.test(before)) continue;   // "order 88123456", "account ending 4821"
        for (var i = 0; i < keys.length; i++) d = Math.min(d, Math.abs(keys[i] - pos));
        if (d < bestD) { bestD = d; best = digits; }
    }
    return bestD <= 120 ? best : "";
}
