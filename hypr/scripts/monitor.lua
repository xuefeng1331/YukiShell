local home = os.getenv("HOME") or ""
local picked = {}
local confdir = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
local f = io.open(confdir .. "/hypr-yukishell/yukishell/monitor-modes.tsv", "r") or io.open(confdir .. "/yukishell/monitor-modes.tsv", "r")
if f then
    for line in f:lines() do
        -- name, mode, then scale and rotation (transform) since Settings got them; older lines have only the first two
        local out, mode, rest = line:gsub("\r$", ""):match("^([^\t]+)\t(%d+x%d+@[%d.]+)(.*)$")
        if out then
            local scale, transform = rest:match("^\t([%d.]+)\t(%d)$")
            picked[out] = { mode = mode, scale = tonumber(scale) or 1, transform = tonumber(transform) or 0 }
        end
    end
    f:close()
end

-- no rule means Hyprland uses each monitor's preferred mode; Settings -> Displays saves a chosen one here
for out, p in pairs(picked) do
    hl.monitor({ output = out, mode = p.mode, position = "auto", scale = p.scale, transform = p.transform })
end
