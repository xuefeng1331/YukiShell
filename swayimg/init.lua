-- swayimg: YukiShell's image viewer (linked to ~/.config/swayimg/init.lua by install.sh)
-- Only what differs from swayimg's defaults (/usr/share/swayimg/example.lua lists them all, with every key).
-- Just the picture: no title bar (Hyprland's border and the window rule frame it), the info text hidden until you press T.
--
--   ← / →  or  PgUp / PgDn   previous / next in Dolphin's order           scroll / + / -   zoom
--   drag                     move a zoomed picture                        Backspace        fit to window again
--   Enter                    thumbnails of the whole folder               F                full screen
--   [ / ]                    rotate                                       T                file info
--   S                        slide show                                   Esc / Q          close

local base, surface, text, pink = 0xf01e1e2e, 0xff313244, 0xffcdd6f4, 0xffeeacbe   -- Catppuccin Mocha, the YukiShell pink

swayimg.decoration = false
swayimg.imagelist.adjacent = true          -- opening one picture lists the rest of its folder too

-- only pictures: a folder with videos, music or documents in it would otherwise put those in the list too (swayimg turns a video
-- into a sheet of frames, slowly, through ffmpeg). Anything that isn't a picture by its extension is taken out of the list, and
-- the video and font decoders are off so nothing slips through.
swayimg.format_conf = { video = { enable = false }, ttf = { enable = false } }

local picture = {}
for ext in ("jpg jpeg jpe jfif png apng gif webp avif heic heif jxl bmp dib ico cur tif tiff svg svgz tga exr hdr qoi dds "
         .. "pbm pgm ppm pnm pam pcx xpm xbm psd dng cr2 cr3 nef nrw arw srf sr2 orf rw2 raf pef srw x3f erf kdc 3fr mrw"):gmatch("%S+") do
  picture[ext] = true
end
local function is_picture(path)
  local ext = path:match("%.([^./]+)$")
  return ext ~= nil and picture[ext:lower()] == true
end

-- Dolphin's order: the list follows the sort Dolphin shows the picture's folder in (name, size, date or type, either way round).
-- swayimg leaves the list unsorted and it's sorted here. Names: swayimg's own "numeric" skips spaces and symbols
-- (hiyuki-b < Hiyuki c), Dolphin (Qt's QCollator: natural, case-insensitive) doesn't: blanks and symbols in Qt's order, then
-- numbers by value, then letters.
-- shortcut: accented and non-Latin letters sort by code point (é after z, Dolphin puts it by e), fine unless names use them.
swayimg.imagelist.order = "none"
local symbol = {}
for i, c in ([=[ _-,;:!?.'"()[]{}@*/\&#%`^+<=>|~$]=]):gmatch("()(.)") do symbol[c] = i end
local function weight(c)
  if symbol[c] then return symbol[c] end
  local b = c:byte()
  return (c:match("%d") and 100 or b < 128 and 200 or 400) + b
end
local function dolphin_before(a, b)
  local x, y, i, j = a:lower(), b:lower(), 1, 1
  while i <= #x and j <= #y do
    local dx, dy = x:match("^%d+", i), y:match("^%d+", j)
    if dx and dy then
      local nx, ny = dx:match("^0*(.*)"), dy:match("^0*(.*)")
      if nx ~= ny then return #nx < #ny or (#nx == #ny and nx < ny) end
      i, j = i + #dx, j + #dy
    else
      local cx, cy = x:sub(i, i), y:sub(j, j)
      if cx ~= cy then return weight(cx) < weight(cy) end
      i, j = i + 1, j + 1
    end
  end
  if (i > #x) ~= (j > #y) then return i > #x end   -- one name is the start of the other: the shorter goes first
  return a < b
end

local function slurp(path)
  local f = io.open(path)
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end
local function quote(s) return "'" .. (s:gsub("'", "'\\''")) .. "'" end

-- the folder's sort, read the way Dolphin 26.08 does (src/views/viewproperties.cpp). A folder's settings: its .directory file
-- if that has a [Dolphin] or [Settings] section, else an attribute on the folder; kept under view_properties/local for folders
-- outside home or not writable. No settings: the default every folder starts with, set by "Apply to all folders" and kept on
-- view_properties/global the same way. The Downloads folder starts newest first instead, and goes back to that when "Apply to
-- all folders" is newer than its own settings. "Use common display style" makes the default the one for every folder.
local function settings_of(folder)
  local file = slurp(folder .. "/.directory")
  if file and (file:match("%[Dolphin%]") or file:match("%[Settings%]")) then return file end
  local p = io.popen("getfattr --only-values -n 'user.kde.fm.viewproperties#1' -- " .. quote(folder) .. " 2>/dev/null")
  local attr = p and p:read("*a") or ""
  if p then p:close() end
  return attr ~= "" and attr or nil
end
local function stamp(s)   -- Dolphin's "2026,9,1,21,35,15.171" as one comparable number
  local y, mo, d, h, mi, sec = (s or ""):match("(%d+),(%d+),(%d+),(%d+),(%d+),([%d.]+)")
  return y and ((((y * 100 + mo) * 100 + d) * 100 + h) * 100 + mi) * 100 + sec or 0
end
local function dolphin_sort(dir)
  local home = os.getenv("HOME") or ""
  local config = os.getenv("XDG_CONFIG_HOME") or home .. "/.config"
  local share = (os.getenv("XDG_DATA_HOME") or home .. "/.local/share") .. "/dolphin/view_properties/"
  local rc = slurp(config .. "/dolphinrc") or ""
  local props
  if not rc:match("GlobalViewProps=true") then
    local own = (dir == home or dir:sub(1, #home + 1) == home .. "/") and dir or share .. "local" .. dir
    props = settings_of(own) or (own == dir and settings_of(share .. "local" .. dir)) or nil
    local downloads = ((slurp(config .. "/user-dirs.dirs") or ""):match('XDG_DOWNLOAD_DIR="([^"]*)"') or "$HOME/Downloads")
    if dir == downloads:gsub("%$HOME", home)
       and (not props or stamp(props:match("Timestamp=([%d,.]+)")) < stamp(rc:match("ViewPropsTimestamp=([%d,.]+)"))) then
      return "modificationtime", true
    end
  end
  props = props or settings_of(share .. "global") or ""
  return props:match("SortRole=(%w+)") or "text", props:match("SortOrder=1") ~= nil
end

-- Dolphin sorts by type with the type's name (JPEG image, PNG image…): the format behind the extension is close enough
local alias = { jpg = "jpeg", jpe = "jpeg", jfif = "jpeg", tif = "tiff", svgz = "svg", heic = "heif", dib = "bmp" }
local function kind(path)
  local ext = (path:match("%.([^./]+)$") or ""):lower()
  return alias[ext] or ext
end

-- shortcut: rating, tags, image size and the other sorts Dolphin gets from Baloo fall back to names, and mtime is whole seconds
-- (pictures saved within one second go by name). Upgrade if a folder sorted that way comes up.
local function dolphin_order(dir, entries)
  local role, descending = dolphin_sort(dir)
  local key
  if role == "size" then key = function(e) return e.size end
  elseif role == "modificationtime" then key = function(e) return e.mtime end
  elseif role == "type" then key = function(e) return kind(e.path) end
  elseif role == "creationtime" or role == "accesstime" then
    local when, args = {}, {}
    for i, e in ipairs(entries) do args[i] = quote(e.path) end
    local p = io.popen("stat --printf '%W %X %n\\n' -- " .. table.concat(args, " ") .. " 2>/dev/null")
    if p then
      for line in p:lines() do
        local born, used, path = line:match("^(%d+) (%d+) (.*)$")
        if path then when[path] = tonumber(role == "creationtime" and born or used) end
      end
      p:close()
    end
    key = function(e) return when[e.path] or 0 end
  end
  -- equal sizes, dates or types go by name, and a descending sort turns that round too (as Dolphin does)
  local function before(a, b)
    if key then
      local x, y = key(a), key(b)
      if x ~= y then return x < y end
    end
    return dolphin_before(a.path, b.path)
  end
  if descending then return function(a, b) return before(b, a) end end
  return before
end

local listed = -1
local function tidy_list()
  if swayimg.imagelist.size == listed then return end
  local others, keep = {}, {}
  for _, e in ipairs(swayimg.imagelist.get()) do
    if is_picture(e.path) then keep[#keep + 1] = e else others[#others + 1] = e end
  end
  if #keep == 0 then keep = others end   -- never empty the list (a picture with an odd name)
  local current = swayimg.viewer.get_image()
  local here = current and current.path or (keep[1] and keep[1].path)
  if here then table.sort(keep, dolphin_order(here:match("^(.*)/") or ".", keep)) end
  local paths = {}
  for i, e in ipairs(keep) do paths[i] = e.path end
  listed = #paths   -- set first: reopening the picture below fires on_image_change again
  swayimg.imagelist.clear()
  swayimg.imagelist.adjacent = false   -- or each path added brings its whole folder back in, unsorted
  swayimg.imagelist.add(paths)
  swayimg.imagelist.adjacent = true
  if current then swayimg.viewer.open_path(current.path) end
end
swayimg.on_initialized(tidy_list)
-- files added to the folder while it's open (fsmon) are checked again the next time the picture changes
swayimg.viewer.on_image_change(tidy_list)
swayimg.slideshow.on_image_change(tidy_list)
swayimg.gallery.on_image_change(tidy_list)

swayimg.text.visible = false
swayimg.text.font = "JetBrainsMono Nerd Font"
swayimg.text.size = 16
swayimg.text.color = text
swayimg.text.shadow = 0xa0000000

swayimg.viewer.default_scale = "optimal"   -- fit big pictures to the window, small ones at their real size
swayimg.viewer.set_window_background(base)
swayimg.viewer.set_image_chessboard(16, 0xff313244, 0xff45475a)
swayimg.slideshow.set_window_background(0xff11111b)

swayimg.gallery.thumb_size = 180
swayimg.gallery.border_size = 3
swayimg.gallery.border_color = pink
swayimg.gallery.selected_color = surface
swayimg.gallery.unselected_color = 0xff181825
swayimg.gallery.window_color = base

-- arrows go through the folder instead of moving the picture; Q closes, like most viewers
swayimg.viewer.on_key("Left", function() swayimg.viewer.open("prev") end)
swayimg.viewer.on_key("Right", function() swayimg.viewer.open("next") end)
swayimg.viewer.on_key("q", function() swayimg.exit() end)
swayimg.gallery.on_key("q", function() swayimg.exit() end)

-- scroll zooms around the pointer (swayimg's default only does that with Ctrl held)
swayimg.viewer.on_scroll(function(kmods, horizontal, vertical)
  if vertical and vertical ~= 0 then
    local mouse = swayimg.get_mouse_pos()
    local scale = swayimg.viewer.scale
    swayimg.viewer.set_abs_scale(scale - scale * vertical / 10.0, mouse.x, mouse.y)
  end
end)
