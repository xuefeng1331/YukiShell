.pragma library
// A value from a settings file is only used when it has the shape of the one it replaces. A text where a list belongs (a file
// edited by hand, or somebody else's from Import) left the Dock empty, and one very long text froze the start.
function fits(was, v) {
    if (v === null || v === undefined) return false;
    if (typeof was === "object" && was !== null && was.hslHue !== undefined) return typeof v === "string" && v.length < 64;   // a colour is saved as text
    if (typeof was !== typeof v || Array.isArray(was) !== Array.isArray(v)) return false;
    if (typeof v === "string") return v.length <= 4096;
    if (typeof v === "number") return isFinite(v);
    if (Array.isArray(v)) return v.length <= 1000 && v.every(function (x) { return typeof x === "string" && x.length <= 4096; });
    return true;
}
