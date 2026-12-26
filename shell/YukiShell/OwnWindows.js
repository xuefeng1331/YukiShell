.pragma library
// Hyprland up to 0.57 never makes the frame when it is asked to copy a window that is already gone; letting go of that frame then
// ends the whole Wayland connection ("invalid object", the shell crashed). One of our own windows is gone for Hyprland before it
// tells us so: no window is copied for a moment after one closes.
var quietUntil = 0;
function closed() { quietUntil = Date.now() + 150; }
