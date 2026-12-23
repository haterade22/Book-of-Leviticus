--[[mudlet
type: script
name: Window Layouts
hierarchy:
- Levi_Ataxia
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    WINDOW PLACES FOR EACH SCREEN SIZE (v4.7.824, `levi layout`). User, 2026-12-22, to a chat about one layout for a small and one for a big
    screen (getMainWindowSize, sysWindowResizeEvent): "implement for us to".

    Mudlet's Adjustable.Container keeps ONE place for each window, whatever the size of Mudlet. Here each size of the main window has its own
    set of places. It learns by itself: the places are stored when Mudlet closes and when the size changes, for a size that stood for SETTLED s
    (a window that is dragged through ten sizes leaves nothing behind). A size within NEAR of a stored one is that one: a toolbar that is
    switched on is not another screen. A size that we do not know keeps the places as they are; they are in percent, so they scale.
    A WINDOW THAT IS BUILT LATE (the chat and the game map come after the login, the Room window after them) stands where Mudlet put it: at the
    place of the last exit, maybe of the other screen. So each window is laid out once for each size, when it is there (L.late), and until
    then its stored place is not overwritten. "It" is the window itself, not its name: a relog and a reinstall build the chat and the map anew.
    A window that the player moves is stored at once.

    ONLY x, y, width and height. Shown or hidden, locked and attached belong to the windows themselves; a minimised or attached window is left alone.
    File: <profile>/levi_layouts.lua = { sizes = { ["2560x1253"] = { w, h, at, windows = { [name] = { x, y, width, height } } } } }.
]]--

ataxiaLayouts = ataxiaLayouts or {}
local L = ataxiaLayouts
ataxiaTemp = ataxiaTemp or {}

local NEAR = 0.04     -- of the width and of the height
local WAIT = 1.5      -- s without another resize event
local SETTLED = 30    -- s that a new size must stand before it is stored
local LEAST = 400     -- pixels: a smaller window is being minimised

local function now() return (getEpoch and getEpoch()) or 0 end
local function say(s) if leviEcho then leviEcho("setup", s) end end
local function file() return getMudletHomeDir() .. "/levi_layouts.lua" end
function L.on() return not (ataxia and ataxia.settings and ataxia.settings.windowLayouts == false) end

function L.data()
  if type(ataxiaTemp.layouts) == "table" then return ataxiaTemp.layouts end
  local t = {}
  if io.exists and io.exists(file()) then
    local ok = pcall(table.load, file(), t)
    if not ok then t = {} end
  end
  if type(t.sizes) ~= "table" then t.sizes = {} end
  for key, s in pairs(t.sizes) do -- a damaged entry must not fail in every timer
    if type(s) ~= "table" or type(s.windows) ~= "table" or (tonumber(s.w) or 0) < LEAST or (tonumber(s.h) or 0) < LEAST then t.sizes[key] = nil end
  end
  ataxiaTemp.layouts = t
  return t
end

-- The stored size that `w` x `h` is, or nil. The nearest one when two fit.
function L.match(w, h)
  local best, off
  for key, s in pairs(L.data().sizes) do
    local dw, dh = math.abs(s.w - w) / s.w, math.abs(s.h - h) / s.h
    if dw <= NEAR and dh <= NEAR and (not off or dw + dh < off) then best, off = key, dw + dh end
  end
  return best
end

-- Our own windows and every other Adjustable.Container of the main window.
local function windows()
  local out = {}
  for name, c in pairs((Adjustable and Adjustable.Container and Adjustable.Container.all) or {}) do
    if type(c) == "table" and c.move and c.resize and not c.minimized and not c.attached and (c.windowname or "main") == "main" then out[name] = c end
  end
  return out
end

-- The windows that were laid out for the size that we have now: { [container] = true }. Weak, so a window that was built anew is free.
local function none() return setmetatable({}, { __mode = "k" }) end
L.placed = L.placed or none()

-- `asSeen`: the player asked (`levi layout save`), so every window is stored where it stands.
function L.store(w, h, asSeen)
  local data, key = L.data(), L.match(w, h)
  local old, places, n = key and data.sizes[key].windows or {}, {}, 0
  for name, p in pairs(old) do places[name] = p end -- a window that is minimised or away now keeps the place that it had
  for name, c in pairs(windows()) do
    -- One that was never laid out for this size stands at another size's place: its stored place stays.
    if asSeen or L.placed[c] or not old[name] then
      places[name] = { x = c.x, y = c.y, width = c.width, height = c.height }
      L.placed[c] = true
    end
    n = n + 1
  end
  if n == 0 then return false, "no windows" end
  if key then data.sizes[key] = nil end
  key = w .. "x" .. h
  data.sizes[key] = { w = w, h = h, at = os.time(), windows = places }
  local ok, err = pcall(table.save, file(), data)
  if not ok then return false, tostring(err) end
  return true, key, n
end

function L.apply(key, lateOnly)
  local s = L.data().sizes[key]
  if not s then return 0 end
  local n = 0
  for name, c in pairs(windows()) do
    local p = type(s.windows[name]) == "table" and not (lateOnly and L.placed[c]) and s.windows[name]
    L.placed[c] = true
    if p and (c.x ~= p.x or c.y ~= p.y or c.width ~= p.width or c.height ~= p.height)
      and pcall(function() c:move(p.x, p.y); c:resize(p.width, p.height) end) then n = n + 1 end
  end
  return n
end

-- THE ROOM OF A WINDOW THAT WENT (v4.7.830): the Bash Log stood on top of the Limb Counter. Where the panel starts at the foot of it (same
-- left edge), the panel takes that room, in each stored size and on the screen now. The places of the window that went are deleted, so this
-- happens once; a player who had them apart sees no change.
local GONE, HEIR = "zgui.bwindow.window", "tarc.window"
local function part(v, whole) -- "12.5%" or pixels -> a share of the main window
  local pct = tostring(v):match("^(-?[%d%.]+)%%$")
  if pct then return tonumber(pct) / 100 end
  return tonumber(v) and whole > 0 and tonumber(v) / whole or nil
end
-- A place from the right or the bottom edge is negative (Geyser): the panel's shipped place is y = -50%.
local function place(v, whole) local p = part(v, whole); return p and p < 0 and p + 1 or p end
-- The heir's new { y, height }, or nil when it does not start at the foot of the other.
local function grown(g, c, w, h)
  if type(g) ~= "table" or type(c) ~= "table" then return nil end
  local gx, gy, gh = place(g.x, w), place(g.y, h), part(g.height, h)
  local cx, cy, ch = place(c.x, w), place(c.y, h), part(c.height, h)
  if not (gx and gy and gh and cx and cy and ch) or gh <= 0 or ch <= 0 then return nil end
  if math.abs(gx - cx) > 0.03 or math.abs(gy + gh - cy) > 0.03 then return nil end
  return string.format("%.5f%%", gy * 100), string.format("%.5f%%", (cy + ch - gy) * 100)
end
function L.takeRoom()
  local hit = false
  for _, s in pairs(L.data().sizes) do
    if s.windows[GONE] then
      local y, high = grown(s.windows[GONE], s.windows[HEIR], s.w, s.h)
      if y then s.windows[HEIR].y, s.windows[HEIR].height = y, high end
      s.windows[GONE], hit = nil, true
    end
  end
  if hit then pcall(table.save, file(), L.data()) end
  local all = Adjustable and Adjustable.Container and Adjustable.Container.all
  if zgui and zgui.bwindow then -- a reinstall in a running Mudlet: the old window still stands
    pcall(function() zgui.bwindow.window:hide() end)
    zgui.bwindow = nil
  end
  if zgui and zgui.buildBashWindow then -- and its builder: `zshow all` built it again
    zgui.buildBashWindow = nil
    for i = #(zgui.modules or {}), 1, -1 do if zgui.modules[i] == "buildBashWindow" then table.remove(zgui.modules, i) end end
  end
  if type(all) == "table" then all[GONE] = nil end
  local file2, g, moved = getMudletHomeDir() .. "/AdjustableContainer/" .. GONE .. ".lua", {}, false
  if io.exists and io.exists(file2) and pcall(table.load, file2, g) then
    if g[1] then g = g[1] end
    local w, h = getMainWindowSize()
    local c = windows()[HEIR]
    local y, high = nil, nil
    if c then y, high = grown(g, c, tonumber(w) or 0, tonumber(h) or 0) end
    if y then moved = pcall(function() c:move(c.x, y); c:resize(c.width, high); if c.save then c:save() end end) end
    if c or not (type(all) == "table" and all[HEIR]) then os.remove(file2) end -- a minimised panel takes the room at a later start
  end
  return moved
end

local function size()
  local w, h = getMainWindowSize()
  w, h = tonumber(w) or 0, tonumber(h) or 0
  if w < LEAST or h < LEAST then return nil end
  return w, h
end

-- A window that was built after the size was laid out gets its stored place now.
function L.late()
  local cur = ataxiaTemp.layoutNow
  local key = L.on() and cur and L.match(cur.w, cur.h)
  return key and L.apply(key, true) or 0
end

-- Do the places on the screen belong to this size? After SETTLED s, and not when the player just dropped this size (`forget`).
local function settled(cur) return not cur.forgot and now() - cur.at >= SETTLED end

-- The size settled. `start`: Mudlet just opened, so the places on the screen belong to the size at the last exit.
function L.changed(start)
  local w, h = size()
  if not w or not L.on() then return false end
  local cur = ataxiaTemp.layoutNow
  if cur and not start then
    if math.abs(cur.w - w) / cur.w <= NEAR and math.abs(cur.h - h) / cur.h <= NEAR then cur.w, cur.h = w, h; L.late(); return false end
    if settled(cur) then L.store(cur.w, cur.h) end
  end
  ataxiaTemp.layoutNow, L.placed = { w = w, h = h, at = now() }, none()
  local key = L.match(w, h)
  if not key then return false end
  local n = L.apply(key)
  if n > 0 then say("window places of " .. key .. " loaded (" .. n .. " moved)") end
  return true, n
end

function L.onResize()
  if ataxiaTemp.layoutTimer then killTimer(ataxiaTemp.layoutTimer) end
  ataxiaTemp.layoutTimer = tempTimer(WAIT, function() ataxiaTemp.layoutTimer = nil; ataxiaLayouts.changed() end)
end

function L.onExit()
  local cur = ataxiaTemp.layoutNow
  if L.on() and cur and settled(cur) then L.store(cur.w, cur.h) end
end

-- The player let go of a window (Mudlet's own event): the set is stored now. It comes after a plain click too, so only a window that the mouse
-- dragged counts (L.dragged, from the event of each step). Where the player put it is its place, also when it was not laid out yet.
function L.onMoved(name)
  local dragged = L.dragged
  L.dragged = nil
  local cur, c = ataxiaTemp.layoutNow, windows()[name]
  if dragged ~= name or not (L.on() and cur and c) then return false end
  L.placed[c] = true
  L.late()
  cur.forgot = nil
  return L.store(cur.w, cur.h)
end

-- A window went back to its default place by command (`levibars reset`): the stored places of it go, for each size.
function L.forgetWindow(name)
  local hit = false
  for _, s in pairs(L.data().sizes) do if s.windows[name] then s.windows[name], hit = nil, true end end
  if hit then pcall(table.save, file(), L.data()) end
  return hit
end

function L.command(word, arg)
  word = (word or ""):lower()
  local w, h = size()
  if word == "save" then
    if not w then return say("the window is too small: nothing saved") end
    local ok, key, n = L.store(w, h, true)
    if ok and ataxiaTemp.layoutNow then ataxiaTemp.layoutNow.forgot = nil end
    say(ok and ("window places saved for " .. key .. " (" .. n .. " windows)") or ("window places <indian_red>FAILED<reset>: " .. tostring(key)))
  elseif word == "on" or word == "off" then
    ataxia.settings.windowLayouts = word == "on"
    if ataxia_saveSettings then ataxia_saveSettings(false) end
    say("window places for each screen size: " .. (word == "on" and "<green>ON<reset>" or "<grey>OFF<reset>"))
  elseif word == "forget" and arg and L.data().sizes[arg] then
    -- The size that we have now stays forgotten at the exit, unless a window is moved or `save` is typed.
    if w and L.match(w, h) == arg and ataxiaTemp.layoutNow then ataxiaTemp.layoutNow.forgot = true end
    L.data().sizes[arg] = nil
    pcall(table.save, file(), L.data())
    say("window places of " .. arg .. " forgotten")
  else
    local keys = {}
    for key in pairs(L.data().sizes) do keys[#keys + 1] = key end
    table.sort(keys)
    say("window places for each screen size: " .. (L.on() and "<green>ON<reset>" or "<grey>OFF<reset>") .. ". Now " .. (w and (w .. "x" .. h) or "too small")
      .. (w and (L.match(w, h) and ", which is " .. L.match(w, h) or ", not stored yet") or ""))
    say("stored: " .. (#keys > 0 and table.concat(keys, ", ") or "none") .. ". <cyan>levi layout save<reset> stores this size now, <cyan>levi layout forget <size><reset> drops one.")
  end
end

for _, k in ipairs({ "layoutLoadH", "layoutResizeH", "layoutExitH", "layoutLoginH", "layoutMovedH", "layoutDragH" }) do if ataxiaTemp[k] then killAnonymousEventHandler(ataxiaTemp[k]) end end
-- After the windows are built (the Room window comes 3 s after the load).
ataxiaTemp.layoutLoadH = registerAnonymousEventHandler("sysLoadEvent", function() tempTimer(5, function() ataxiaLayouts.takeRoom(); ataxiaLayouts.changed(true) end) end)
ataxiaTemp.layoutResizeH = registerAnonymousEventHandler("sysWindowResizeEvent", function() ataxiaLayouts.onResize() end)
ataxiaTemp.layoutExitH = registerAnonymousEventHandler("sysExitEvent", function() ataxiaLayouts.onExit() end)
-- The chat and the game map are built at the login (levi_scripts/039), the Room window after them: twice, for a slow start.
ataxiaTemp.layoutLoginH = registerAnonymousEventHandler("gmcp.Char.Name", function()
  for _, s in ipairs({ 3, 12 }) do tempTimer(s, function() ataxiaLayouts.late() end) end
end)
ataxiaTemp.layoutMovedH = registerAnonymousEventHandler("AdjustableContainerRepositionFinish", function(_, name) ataxiaLayouts.onMoved(name) end)
ataxiaTemp.layoutDragH = registerAnonymousEventHandler("AdjustableContainerReposition", function(_, name, _, _, _, _, byMouse)
  if byMouse then ataxiaLayouts.dragged = name end
end)
-- A reinstall in a running Mudlet builds windows anew: they get their places. At the first load ever there is only the size to note.
if ataxiaTemp.layoutNow then
  tempTimer(1, function() ataxiaLayouts.takeRoom(); ataxiaLayouts.late() end)
else
  local w, h
  if getMainWindowSize then w, h = size() end
  if w then ataxiaTemp.layoutNow = { w = w, h = h, at = now() } end
  if zgui and zgui.bwindow then tempTimer(1, function() ataxiaLayouts.takeRoom() end) end -- an import over a version without this script
end
