-- The fake game and client of tools/check_bodies.py: Mudlet functions that give a plausible value, one login, and one run of one body.
local clock = 1000000
getEpoch = function() clock = clock + 0.05; return clock end
timers = {}
tempTimer = function(d, f) timers[#timers + 1] = f; return #timers end
permTimer, killTimer = tempTimer, function() return true end
handlers = {}
-- The rules of Mudlet: a handler given by its NAME is there once, a function is added at each call. bodies_handlers says who added each.
bodies_handlers = {}
local lastHandler = 0
registerAnonymousEventHandler = function(e, f)
  handlers[e] = handlers[e] or {}
  if type(f) == "string" then
    for id, h in pairs(bodies_handlers) do if h.event == e and h.f == f then return id end end
  end
  lastHandler = lastHandler + 1
  local from = debug and debug.getinfo and debug.getinfo(2, "Sl") or {}
  bodies_handlers[lastHandler] = { event = e, f = f, from = tostring(from.short_src) .. ":" .. tostring(from.currentline) }
  table.insert(handlers[e], f)
  return lastHandler
end
killAnonymousEventHandler = function(id)
  local h = bodies_handlers[id]
  if not h then return false end
  bodies_handlers[id] = nil
  for i, f in ipairs(handlers[h.event]) do if f == h.f then table.remove(handlers[h.event], i); break end end
  return true
end
-- As in Mudlet: an error in one handler stops neither the next handler nor the body that raised the event. It is kept for the report.
local handlerErrors = {}
function bodies_gmcp(e) -- Mudlet raises gmcp.Room and then gmcp.Room.Info for one Room.Info message
  local part = "gmcp"
  for word in e:sub(6):gmatch("[^%.]+") do part = part .. "." .. word; raiseEvent(part, e) end
end
raiseEvent = function(e, ...)
  local now = {} -- a handler can add or kill one
  for i, f in ipairs(handlers[e] or {}) do now[i] = f end
  for _, f in ipairs(now) do
    if type(f) == "string" then local g = _G; for p in f:gmatch("[^%.]+") do g = type(g) == "table" and g[p] or nil end; f = g end
    if type(f) == "function" then
      local ok, why = pcall(f, e, ...)
      if not ok then handlerErrors[#handlerErrors + 1] = "in a handler of " .. e .. ": " .. tostring(why) end
    end
  end
end
-- The temporary triggers, by id. run() fires the callbacks of those that the load and the login made; tools/replay_fights.py gives them lines.
bodies_temps = {}
local function temporary(kind) return function(p, f, left) bodies_temps[#bodies_temps + 1] = { kind = kind, pattern = p, code = f, left = left }; return #bodies_temps end end
tempRegexTrigger, tempTrigger, tempExactMatchTrigger, tempBeginOfLineTrigger = temporary("regex"), temporary("substring"), temporary("exactMatch"), temporary("startOfLine")
tempLineTrigger = temporary("line")
killTrigger = function(i) local t = bodies_temps[i]; if t then t.code = nil end; return t ~= nil end
-- The temporary aliases, keys and prompt triggers, for the count of tools/check_import.py: id -> kind and pattern.
bodies_made = {}
local lastMade = 0
local function made(kind) return function(p, q) lastMade = lastMade + 1; bodies_made[lastMade] = kind .. " " .. (type(p) == "function" and "" or tostring(p)) .. (kind == "key" and type(q) ~= "function" and " " .. tostring(q) or ""); return lastMade end end
local function unmade(id) local had = bodies_made[id] ~= nil; if had then bodies_made[id] = nil end return had end
tempAlias, tempKey, tempPromptTrigger = made("alias"), made("key"), made("prompt trigger")
killAlias, killKey = unmade, unmade
sent = {}
send = function(c) sent[#sent + 1] = tostring(c); return true end
sendAll = function(...) for _, c in ipairs({ ... }) do if type(c) == "string" then sent[#sent + 1] = c end end end
expandAlias = function(c) sent[#sent + 1] = "ALIAS " .. tostring(c) end
sendGMCP = function() end
getMudletHomeDir = function() return "Z:/none" end
getMainWindowSize, getUserWindowSize = function() return 1920, 1080 end, function() return 500, 500 end
getColumnNumber, getLineNumber, getLineCount, getLastLineNumber, getColumnCount, getRowCount = function() return 1 end, function() return 10 end, function() return 10 end, function() return 10 end, function() return 120 end, function() return 50 end
getCurrentLine = function() return line or "" end
getLines = function() return { line or "" } end
getSelection = function() return line or "", 0, #(line or "") end
selectString, selectCaptureGroup, selectCurrentLine, selectSection = function() return 1 end, function() return 1 end, function() return true end, function() return true end
calcFontSize = function() return 8, 16 end
getFont, getFontSize = function() return "Consolas" end, function() return 10 end
exists, isActive = function() return 1 end, function() return 1 end
createStopWatch, getStopWatchTime, stopStopWatch, resetStopWatch, startStopWatch = function() return 1 end, function() return 3 end, function() return 3 end, function() return true end, function() return true end
getTime = function(s, f) if s then return f and "2026-12-22 01:00:00" or os.date("*t") end return "01:00:00" end
getRoomIDbyGMCP = function() return 5 end
getRoomArea, getAreaTable, getRoomName, getRoomExits, getRoomUserData, getRooms, getAreaRooms, getSpecialExits, getSpecialExitsSwap, getAreaTableSwap = function() return 1 end, function() return { ["the Test Wood"] = 1 } end, function() return "a glade" end, function() return { north = 6 } end, function() return "" end, function() return { [5] = "a glade" } end, function() return { 5, 6 } end, function() return {} end, function() return {} end, function() return { [1] = "the Test Wood" } end
getRoomCoordinates, getPlayerRoom, roomExists, getRoomEnv, searchRoom, getPath = function() return 0, 0, 0 end, function() return 5 end, function() return true end, function() return 1 end, function() return {} end, function() return false end
getNetworkLatency = function() return 0.05 end
getProfileName = function() return "p" end
getConnectionInfo = function() return "achaea.com", 23, true end
getMudletVersion = function(k) if k == "table" then return 4, 19, 1, "" end return "4.19.1" end
getBackgroundColor, getFgColor, getBgColor = function() return 0, 0, 0 end, function() return 255, 255, 255 end, function() return 0, 0, 0 end
showColors, getClipboardText = function() end, function() return "" end
getScroll = function() return 1 end
math.round = math.round or function(n) return math.floor(n + 0.5) end
string.trim = string.trim or function(s) return (s:gsub("^%s*(.-)%s*$", "%1")) end
string.title = function(s) return (s:gsub("(%a)([%w_']*)", function(a, b) return a:upper() .. b:lower() end)) end
string.starts = string.starts or function(s, a) return s:sub(1, #a) == a end
string.ends = string.ends or function(s, a) return a == "" or s:sub(-#a) == a end
string.cut = string.cut or function(s, n) return s:sub(1, n) end
string.split = function(s, d) s = tostring(s); d = d or " "; local o, p = {}, 1; while true do local a, b = s:find(d, p, true); if not a then o[#o + 1] = s:sub(p); return o end; o[#o + 1] = s:sub(p, a - 1); p = b + 1 end end
table.contains = function(t, v) for k, x in pairs(t) do if x == v or k == v then return true end; if type(x) == "table" and table.contains(x, v) then return true end end return false end
table.index_of = function(t, v) for i, x in ipairs(t) do if x == v then return i end end end
table.size = function(t) local n = 0; for _ in pairs(t) do n = n + 1 end return n end
table.is_empty = function(t) return next(t) == nil end
table.keys = function(t) local o = {}; for k in pairs(t) do o[#o + 1] = k end return o end
table.deepcopy = function(t) if type(t) ~= "table" then return t end local o = {}; for k, v in pairs(t) do o[k] = table.deepcopy(v) end return o end
deepcopy = table.deepcopy
table.n_union = function(a, b) local o = {}; for _, x in ipairs(a) do o[#o + 1] = x end; for _, x in ipairs(b) do o[#o + 1] = x end return o end
table.union = function(a, b) local o = {}; for k, x in pairs(a) do o[k] = x end; for k, x in pairs(b) do o[k] = x end return o end
table.save, table.load = function() end, function() end
io.exists = function() return false end
spairs = function(t, f) local ks = {}; for k in pairs(t) do ks[#ks + 1] = k end; if f then table.sort(ks, function(a, b) return f(t, a, b) end) else table.sort(ks, function(a, b) return tostring(a) < tostring(b) end) end; local i = 0; return function() i = i + 1; if ks[i] ~= nil then return ks[i], t[ks[i]] end end end
utf8 = setmetatable({ char = function() return "-" end, len = function(s) return #s end }, { __index = function() return function(s) return s end end })
color_table = setmetatable({}, { __index = function() return { 200, 200, 200 } end })
rex = { match = function() end, gmatch = function() return function() end end, new = function() return { match = function() end } end, gsub = function(s) return s end, split = function(s) return function() end end, find = function() end }
yajl = { to_string = function() return "{}" end, to_value = function() return {} end, encode = function() return "{}" end, decode = function() return {} end }
lfs = { attributes = function() return nil end, dir = function() return function() end end, mkdir = function() return true end, currentdir = function() return "" end }
getHTTP, postHTTP, downloadFile, openUrl = function() end, function() end, function() end, function() end
debugc = function() end
local realopen = io.open
io.open = function(p, m) if tostring(p):find("Z:/none", 1, true) then return nil, "no file" end; return realopen(p, m) end
os.remove, os.rename, os.execute = function() return nil end, function() return nil end, function() return nil end
raise_err = {}
hasFocus, lockRoom, unlockRoom, roomLocked = function() return true end, function() return true end, function() return true end, function() return false end
table.n_intersection = function(a, b) local o = {}; for _, x in ipairs(a) do if table.contains(b, x) then o[#o + 1] = x end end return o end
table.intersection, table.complement, table.n_complement, table.n_flatten = table.n_intersection, function(a, b) local o = {}; for k, x in pairs(a) do if b[k] ~= x then o[k] = x end end return o end, function(a, b) local o = {}; for _, x in ipairs(a) do if not table.contains(b, x) then o[#o + 1] = x end end return o end, function(a) return a end
table.update = function(a, b) for k, x in pairs(b) do a[k] = x end return a end
display = function() end
showHandlerError = nil

local function tick()
  local due = timers; timers = {}
  for _, f in ipairs(due) do
    local ok, why
    if type(f) == "string" then local g, e = loadstring(f, "=timer:" .. f:sub(1, 60)); if g then ok, why = pcall(g) else ok, why = false, e end
    elseif type(f) == "function" then ok, why = pcall(f) else ok = true end
    if not ok then return tostring(why) end
  end
end

function bodies_login(class, state)
  line, matches, multimatches = "", { "" }, {}
  gmcp = {
    Room = { Info = { num = 5, area = "the Test Wood", name = "a glade", details = { "outdoors" }, exits = { north = 6 }, environment = "Forest", coords = "1,0,0,0", map = "" }, Players = { { name = "Foeman", fullname = "Foeman" } }, AddPlayer = { name = "Foeman", fullname = "Foeman" }, RemovePlayer = "Foeman" },
    IRE = { Target = { Info = { id = "77", short_desc = "a rat", hpperc = "50%" }, Set = "77" }, Rift = { List = {}, Change = {} }, Display = {}, Time = { List = {}, Update = {} }, Tasks = { List = {} } },
    Comm = { Channel = { Text = { channel = "ct", talker = "Bob", text = "hi" }, List = {}, Players = {} } },
    Core = {},
    Char = { Name = { name = "Somebody", fullname = "Somebody" },
      Status = { class = class, name = "Somebody", fullname = "Somebody", level = "99 (12%)", xp = "12.5%", race = "Human", city = "Ashtan (4)", house = "(None)", order = "(None)", gold = "100", bank = "100", target = "None", specialisation = "Two Handed", unread_msgs = "0", unread_news = "0", mayancrowns = "0", boundcredits = "0", credits = "0", lessons = "0" },
      Vitals = { hp = "5000", maxhp = "6000", mp = "4000", maxmp = "5000", ep = "20000", maxep = "20000", wp = "20000", maxwp = "20000", nl = "12", bal = "1", eq = "1", vote = "1", string = "", charstats = { "Bleed: 0", "Rage: 20", "Kai: 10", "Stance: None", "Form: Tykonos", "Spec: Two Handed" } },
      Afflictions = { List = {}, Add = { name = "asthma", cure = "", desc = "" }, Remove = { "asthma" } },
      Defences = { List = { { name = "blindness", desc = "x" } }, Add = { name = "blindness", desc = "x" }, Remove = { "blindness" } },
      Items = { List = { location = "room", items = { { id = "77", name = "a rat", icon = "animal", attrib = "m" } } }, Add = { location = "room", item = { id = "78", name = "a rat", attrib = "m" } }, Update = { location = "inv", item = { id = "9", name = "a longsword", attrib = "l" } }, Remove = { location = "room", item = { id = "78", name = "a rat", attrib = "m" } } },
      Skills = { Groups = {}, List = {}, Info = {} } } }
  local errs = {}
  local function try(name, f, ...) if type(f) ~= "function" then errs[#errs + 1] = name .. ": no function"; return end local ok, why = pcall(f, ...); if not ok then errs[#errs + 1] = name .. ": " .. tostring(why) end end
  if ataxia_loadSettings then try("load", ataxia_loadSettings) end
  try("defaults", ataxia_installSystem)
  try("basher", bodies_basher)
  if ataxiaCheckForMissing then try("missing", ataxiaCheckForMissing) end
  try("vitals", ataxia_Vitals_Update or function() end)
  try("login", levilogin)
  for _, e in ipairs({ "gmcp.Char.Vitals", "gmcp.Char.Status", "gmcp.Room.Info", "gmcp.Char.Items.List", "gmcp.Room.Players", "gmcp.Char.Afflictions.List", "gmcp.Char.Defences.List", "gmcp.IRE.Rift.List" }) do try("event " .. e, function() bodies_gmcp(e) end) end
  -- A change of class and back: dragonform, an elemental form.
  for _, c in ipairs({ "Red Dragon", "fire Elemental Lord", class }) do
    gmcp.Char.Status.class = c
    bodies_gmcp("gmcp.Char.Status"); bodies_gmcp("gmcp.Char.Vitals")
  end
  for i = 1, 3 do local e = tick(); if e then errs[#errs + 1] = "timer: " .. e end end
  for _, e in ipairs(handlerErrors) do errs[#errs + 1] = e end
  -- The state that a logged-in player has: without it the bodies fail for a reason that only this world has.
  if type(ataxia.vitals.hp) ~= "number" or type(ataxia.vitals.bleed) ~= "number" then errs[#errs + 1] = "the made login gives no vitals" end
  if type(ataxia.playersHere) ~= "table" then errs[#errs + 1] = "the made login gives no people in the room" end
  if state == "pvp" then target = "Foeman"; try("target", function() expandAlias = expandAlias; matches = { "t foeman", "foeman" }; switchTarget("foeman") end)
  elseif state == "hunt" then target = 77; try("hunt", function() ataxiaBasher.enabled = true end)
  end
  if type(target) == "string" and lb and lb.initTarget then lb.initTarget(target) end -- the game's "Your target is now" line does it
  if twohanded_resetFractures then try("fractures", twohanded_resetFractures) end
  bodies_target = target
  if #errs > 0 then return table.concat(errs, "\nLOGIN ") end
end
-- A command with a value that is not there: "enemy nil", "get table: 0x55".
local function empty()
  for _, c in ipairs(sent) do
    local l = " " .. c:lower() .. " "
    if l:find("[^%w]nil[^%w]") or l:find("table: ", 1, true) or l:find("function: ", 1, true) then return "it sends " .. c end
  end
end
-- The state as it was before a body ran: the globals and the first level of our tables. A value that is changed in place stays changed.
local OURS = { "_G", "ataxia", "ataxiaTemp", "ataxiaBasher", "ataxiaTables", "tAffs", "zgui", "mmp" }
local function remember()
  local kept = {}
  for _, name in ipairs(OURS) do
    local t = name == "_G" and _G or rawget(_G, name)
    if type(t) == "table" then
      local copy = {}
      for k, v in next, t do copy[k] = v end
      kept[#kept + 1] = { t, copy }
    end
  end
  return function()
    for _, pair in ipairs(kept) do
      local t, copy = pair[1], pair[2]
      for k in next, t do if copy[k] == nil then rawset(t, k, nil) end end
      for k, v in next, copy do if rawget(t, k) ~= v then rawset(t, k, v) end end
    end
  end
end
local cache = {}
function bodies_fire_cold(...)
  local back = remember()
  local err = bodies_fire(...)
  back()
  timers = {}
  return err
end
function bodies_fire(code, name, m, ln, mm)
  local f = type(code) == "function" and code or cache[code]
  if not f then local e; f, e = loadstring(code, "=" .. name); if not f then return "SYNTAX " .. tostring(e) end; cache[code] = f end
  matches, line, command = m, ln, ln
  multimatches = mm or { m, m }
  local had = target
  sent, handlerErrors = {}, {}
  local ok, why = pcall(f)
  if target == nil and had ~= nil then target = had; return "it leaves us with no target" end
  target = bodies_target
  if not ok then return tostring(why) end
  local e = tick()
  if e then return "in a timer: " .. e end
  return handlerErrors[1] or empty()
end
