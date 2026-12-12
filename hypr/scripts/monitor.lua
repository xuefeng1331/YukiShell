local home = os.getenv("HOME") or ""
local confdir = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")

local function readPicked()
    local picked = {}
    local f = io.open(confdir .. "/hypr-yukishell/yukishell/monitor-modes.tsv", "r") or io.open(confdir .. "/yukishell/monitor-modes.tsv", "r")
    if not f then return picked end
    for line in f:lines() do
        -- name, mode, then scale and rotation (transform) since Settings got them; older lines have only the first two
        local out, mode, rest = line:gsub("\r$", ""):match("^([^\t]+)\t(%d+x%d+@[%d.]+)(.*)$")
        if out then
            local scale, transform = rest:match("^\t([%d.]+)\t(%d)$")
            picked[out] = { mode = mode, scale = tonumber(scale) or 1, transform = tonumber(transform) or 0 }
        end
    end
    f:close()
    return picked
end

-- YukiShell's menu bar asks (YUKI_BAR_RESERVE) for its height to be reserved in the monitor rule: unlike the bar's own exclusive
-- zone that outlives a shell restart, which resized every window twice (YouTube Shorts jumped a video). The file, per Hyprland
-- instance, tells the bar which screens got it ("<height>\t<names>") and keeps the height over a config reload.
local sig = os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or ""
local rtFile = sig ~= "" and ((os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr/" .. sig .. "/yukishell-bar") or nil

-- no rule means Hyprland uses each monitor's preferred mode; Settings -> Displays saves a chosen one here. Only those screens
-- have a rule to carry the reservation (re-applying the same mode does not set it again: no flicker, as on a config reload)
local function apply(top)
    local names = {}
    for out, p in pairs(readPicked()) do
        hl.monitor({ output = out, mode = p.mode, position = "auto", scale = p.scale, transform = p.transform, reserved = { top = top } })
        names[#names + 1] = out
    end
    if rtFile then
        local w = io.open(rtFile, "w")
        if w then w:write(top .. "\t" .. table.concat(names, "\t") .. "\n"); w:close() end
    end
end

local top = 0
local r = rtFile and io.open(rtFile, "r")
if r then top = tonumber((r:read("l") or ""):match("^(%d+)")) or 0; r:close() end
apply(top)

function YUKI_BAR_RESERVE(px) apply(math.max(0, math.floor(tonumber(px) or 0))) end
