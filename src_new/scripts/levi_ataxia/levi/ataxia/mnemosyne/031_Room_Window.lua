--[[mudlet
type: script
name: Room Window
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    THE ROOM WINDOW (v4.7.824, `mnem room on|off`). User, 2026-12-22, about the space between the chat and the wade map: "Identify the best
    use of this space and fill it in with tha information for us". It holds what decides the next two seconds and stood in no window:
      1. the room's danger: one round of all the denizens here, against our health and the escape line;
      2. each denizen: its health, its biggest blow in the last ripple where we met its kind ("~": not this ripple), and what CONSIDER told us (it chases, blocks the door, breaks shields,
         takes no critical strikes, enrages, flies, heals, resists);
      3. next door: what each glance out of this room saw, and how old it is;
      4. what is ready: bloodshield, FRENZY, the sip, the tree, the mantle's beat, the ground runes of this room.
    Outside the tower no blow is on record, so only the health and the traits are shown there.
    The Limb Counter keeps our vitals, the wade and the damage taken; nothing is shown twice.

    M.roomPanel.lines(width, rows) is pure text (decho) and is what the tests read. The drawing is throttled: DRAW_GAP s, and only a changed text.
    GUI objects live in ataxiagui.roomWindow, session facts on ataxiaTemp (docs/adrs/001). Colours: the style module's roles.
]]--

local M = ataxia.mnemosyne
M.roomPanel = M.roomPanel or {}
local P = M.roomPanel

local DRAW_GAP = 0.4       -- s between two drawings
local MOST_ROWS = 7        -- denizens listed
local DOOR_OLD = 60        -- s: a glance older than this is not shown (they roam)
local DOOR_FRESH = 10      -- s: after this the glance is grey (the explorer trusts it as long: mnemosyne/008 AHEAD_MAX)
local FRENZY_CD = 30       -- basher/001 LYC_FRENZY_CD
local LEAST_GAP = 100      -- pixels between the chat and the map that a new window needs

local function now() return (getEpoch and getEpoch()) or 0 end
local function text(role) local S = ataxiagui and ataxiagui.style; return S and S.TEXT and S.TEXT[role] or "white" end
local function try(fn, ...) -- a helper that is missing or fails gives nil, never a dead window
  if type(fn) ~= "function" then return nil end
  local r = { pcall(fn, ...) }
  if r[1] then return r[2], r[3], r[4] end
end
local function comma(n)
  local s = tostring(math.floor((tonumber(n) or 0) + 0.5))
  while true do local k; s, k = s:gsub("^(%-?%d+)(%d%d%d)", "%1,%2"); if k == 0 then return s end end
end

-- ---------------------------------------------------------------------------
-- What we know
-- ---------------------------------------------------------------------------

local function health()
  local v = (ataxia and ataxia.vitals) or {}
  return tonumber(try(ataxiaBasher_safeHp)) or tonumber(v.hp), tonumber(v.maxhp)
end

-- What CONSIDER and our own fights say of a kind, the most dangerous first.
local TRAITS = { { "tracks", "chases" }, { "blocks", "blocks the door" }, { "nocrit", "no crits" }, { "hardcrit", "hard to crit" },
  { "enrages", "enrages" }, { "heals", "heals itself" }, { "flyer", "flies" } }
function P.traits(name)
  local out = {}
  if try(ataxiaBasher_breaksShields, name) then out[1] = "breaks shields" end
  local key = try(ataxiaBasher_resistKey, name)
  local row = key and ataxiaBasher and ataxiaBasher.denizenResist and ataxiaBasher.denizenResist[key]
  if type(row) ~= "table" then return out end
  for _, t in ipairs(TRAITS) do if row[t[1]] then out[#out + 1] = t[2] end end
  -- "resists 33%: blunt, cutting": the types of one number together, the biggest number first.
  for _, side in ipairs({ { "weak", "weak" }, { "resist", "resists" } }) do
    local by, order = {}, {}
    for dtype, q in pairs(type(row[side[1]]) == "table" and row[side[1]] or {}) do
      q = tostring(q)
      if not by[q] then by[q] = {}; order[#order + 1] = q end
      table.insert(by[q], (dtype:gsub("^physical ", "")))
    end
    table.sort(order, function(x, y)
      local m, n = tonumber(x:match("%d+")) or 0, tonumber(y:match("%d+")) or 0
      if m ~= n then return m > n end
      return x < y
    end)
    for _, q in ipairs(order) do
      table.sort(by[q])
      out[#out + 1] = side[2] .. (q:find("%d") and " " .. q .. ": " or " ") .. table.concat(by[q], " ")
    end
  end
  return out
end

local function inTower() return ataxiaBasher ~= nil and ataxiaBasher.inMnemosyne == true end

-- The hostile denizens here: { id, name, hpp, blow, old, target }, the target first, then the hardest hitter.
function P.denizens()
  local out, K = {}, M.magiKite
  local state = (ataxiaTemp and ataxiaTemp.denizenState) or {}
  for id, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    if type(name) == "string" and not try(ataxiaBasher_isOwnDenizen, name) then
      local key = try(ataxiaBasher_mobKey, name) or name:lower()
      local st = state[id] or state[tonumber(id)]
      local mine = tonumber(id) ~= nil and tonumber(id) == tonumber(target)
      local blow, at = try(K and K.knownBlow, key)
      out[#out + 1] = { id = tonumber(id) or 0, name = name, blow = tonumber(blow), old = tonumber(at) ~= tonumber(M.run and M.run.ripple), target = mine,
        hpp = mine and try(ataxiaBasher_infoHp) or (st and tonumber(st.hpp)) or nil }
    end
  end
  table.sort(out, function(a, b)
    if a.target ~= b.target then return a.target end
    if (a.blow or 0) ~= (b.blow or 0) then return (a.blow or 0) > (b.blow or 0) end
    return a.id < b.id
  end)
  return out
end

-- A glance's answer (mnemosyne/008 M._glanceResolve): kept for each door of the room, for this ripple.
function P.noteGlance(room, dir, n, what)
  if room == nil or dir == nil then return end
  ataxiaTemp = ataxiaTemp or {}
  local r, T = tonumber(M.run and M.run.ripple) or 0, ataxiaTemp.roomDoors
  if type(T) ~= "table" or T.ripple ~= r then T = { ripple = r, rooms = {} }; ataxiaTemp.roomDoors = T end
  T.rooms[room] = T.rooms[room] or {}
  T.rooms[room][dir] = { n = tonumber(n) or 0, what = what or {}, at = now() }
end

local ARTICLES = { a = true, an = true, the = true }
local function noArticle(s)
  local word, rest = tostring(s):match("^(%a+) (.+)$")
  return word and ARTICLES[word:lower()] and rest or tostring(s)
end

-- "A towering angelic razer stands motionlessly here." -> "towering angelic razer"
local STANDS = { " stands ", " is ", " are ", " sits ", " lies ", " looms ", " lurks ", " hovers ", " floats ", " prowls ", " waits ", " crouches ",
  " paces ", " glares ", " here" }
function P.shortName(sentence)
  local s = noArticle((tostring(sentence):gsub("^[Tt]here are ", "")))
  local cut = #s + 1
  for _, w in ipairs(STANDS) do local at = s:find(w, 2, true); if at and at < cut then cut = at end end
  return (s:sub(1, math.min(cut - 1, 28)):gsub("[%s,%.]+$", ""))
end

-- ---------------------------------------------------------------------------
-- The text (decho). Every row is WIDTH columns on the panel's own fills, so the window is one surface (v4.7.830; the maintainer, 2026-12-23:
-- "I want more professional look and not cheap"). The model is the Limb Counter's framed tables: style manual, section 4.
-- ---------------------------------------------------------------------------

local WHITE, BODY, HEAD, EDGE, EMPTY = { 255, 255, 255 }, { 16, 16, 22 }, { 38, 38, 52 }, { 70, 70, 95 }, { 48, 48, 48 }
local SOFT = { high = { 70, 170, 100 }, mid = { 214, 160, 40 }, low = { 190, 65, 65 } }
local function style() return (ataxiagui and ataxiagui.style) or {} end
local function rgb(role) return (color_table and color_table[text(role)]) or WHITE end
local function panel() return style().PANEL or { head = HEAD, body = BODY, edge = EDGE } end
local function cell(t, fg, bg) return t == "" and "" or string.format("<%d,%d,%d:%d,%d,%d>%s", fg[1], fg[2], fg[3], bg[1], bg[2], bg[3], t) end

-- A row: the strip at the left, the cells ({ text, fg, bg }), body fill to the end. A cell that would pass the width is cut.
local function row(cells, width, edge, fill)
  local p, left = panel(), width - 1
  fill = fill or p.body
  local out = cell(" ", WHITE, edge or p.edge)
  for _, c in ipairs(cells) do
    local t = tostring(c[1]):gsub("<", "(")
    if #t > left then t = t:sub(1, left) end
    out, left = out .. cell(t, c[2] or WHITE, c[3] or fill), left - #t
  end
  return out .. cell(string.rep(" ", left), WHITE, fill) .. "<r>"
end

-- A section head: " TITLE  note" and a word at the right end in its own colour. What does not fit is left out, never cut.
local function head(title, note, right, role, width)
  local sec = panel().sections and panel().sections[title] or panel()
  note, right = note or "", right or ""
  if #title + 3 + #note + 2 + #right + 1 > width then note = "" end
  if #title + 3 + #right + 1 > width then right = "" end
  return row({ { " " .. title }, { "  " .. note, rgb("body") }, { string.rep(" ", width - 1 - 1 - #title - 2 - #note - #right - 1) }, { right .. " ", rgb(role or "value") } },
    width, sec.edge, sec.head)
end

local function padded(s, n) s = tostring(s); return #s > n and s:sub(1, math.max(n - 1, 0)) .. "~" or s .. string.rep(" ", n - #s) end
local function right(s, n) return string.rep(" ", math.max(0, n - #s)) .. s end

-- What the room does to us: { word, role, hp %, line %, round %, round, about }.
local function danger(n)
  local hp, max = health()
  local d = { pct = hp and max and max > 0 and hp * 100 / max or nil }
  if n == 0 or not inTower() then return d end
  local round, count, known = try(M.swarm and M.swarm._roomRound, nil, n, false)
  round, count, known = tonumber(round), tonumber(count), tonumber(known)
  d.line = tonumber((try(M.swarm and M.swarm.escapeLine))) or 25
  if not (d.pct and round and round > 0) then d.word, d.short, d.role = "a round of theirs: not known yet", "round not known", "plain"; return d end
  local left = (hp - d.line * max / 100) / round
  d.round, d.roundPct, d.about = round, round * 100 / max, (known or 0) < (count or 0)
  d.role = left < 1 and "danger" or left < 2.5 and "caution" or "safe"
  local rounds = left >= 20 and "20+ rounds" or string.format("%.1f rounds", left)
  if left <= 0 then d.word, d.short = "UNDER THE ESCAPE LINE", "UNDER THE LINE"
  else d.word, d.short = string.format("%s to the escape line (%d%%)", rounds, d.line), rounds .. " left" end
  return d
end

-- Our health: under the escape line red, the part that their next round takes amber, the rest green. The words after it have the same colours.
local function budget(d, width)
  if not d.pct then return nil end
  local n = math.max(16, math.min(40, width - 48))
  local cells, H = { { " HP ", rgb("plain") } }, style().HUD or {}
  local none, soft, pct = H.empty or EMPTY, H.soft or SOFT, math.min(100, math.max(0, d.pct))
  for i = 1, n do
    local at = (i - 0.5) * 100 / n
    local c = none
    if at <= pct then
      c = d.line and at <= d.line and soft.low or d.roundPct and at > pct - d.roundPct and soft.mid or soft.high
      if not d.line then c = pct >= 66 and soft.high or pct >= 33 and soft.mid or soft.low end
    end
    cells[#cells + 1] = { " ", WHITE, c }
  end
  cells[#cells + 1] = { string.format(" %d%%", math.floor(d.pct + 0.5)) }
  if d.round then cells[#cells + 1] = { string.format("  their round %s%s = %d%%", d.about and "about " or "", comma(d.round), math.floor(d.roundPct + 0.5)), rgb("caution") } end
  return row(cells, width)
end

-- What it can do that changes our next step is amber, the rest is plain.
local LOUD = { ["breaks shields"] = true, chases = true, ["blocks the door"] = true, enrages = true, ["heals itself"] = true }
-- The traits in rows of `width` columns: { { text, role }, ... } for each row. A trait goes on in the next row at a space, never cut.
local function traitRows(name, width)
  local rows, line, used = {}, {}, 0
  local function put(s, role)
    if used > 0 and used + #s > width then rows[#rows + 1], line, used = line, {}, 0; s = s:gsub("^ +", "") end
    line[#line + 1], used = { s, role }, used + #s
  end
  local list = P.traits(name)
  for i, t in ipairs(list) do
    local role, tail, first = LOUD[t] and "caution" or "plain", i < #list and "," or "", true
    if #t + 1 <= width then put((used > 0 and " " or "") .. t .. tail, role)
    else for w in (t .. tail):gmatch("%S+") do put((used > 0 and " " or "") .. w:sub(1, width), role) end end
  end
  if #line > 0 then rows[#rows + 1] = line end
  return rows
end

-- The columns: marker, name, health (a bar when there is room), its biggest blow and our share, what it can do.
local function columnsOf(width)
  local c = { bar = width >= 72 and 10 or 0, blow = inTower() }
  local fixed = 1 + 2 + 1 + (c.bar > 0 and c.bar + 1 or 0) + 4 + 2 + (c.blow and 15 or 0)
  c.name = math.max(16, math.min(30, math.floor((width - fixed) * 0.48)))
  c.trait = width - fixed - c.name - 1
  return c
end

local function denizenRows(d, width, max, spare)
  local c, out = columnsOf(width), {}
  local share = d.blow and max and max > 0 and math.floor(d.blow * 100 / max + 0.5) or nil
  local hitRole = not share and "plain" or share >= 35 and "danger" or share >= 20 and "caution" or "value"
  local ink = d.target and rgb("value") or rgb("body")
  local cells = { { d.target and " >" or "  ", rgb("here") }, { padded(noArticle(d.name), c.name) .. " ", ink } }
  if c.bar > 0 then
    local full = d.hpp and d.hpp > 0 and math.max(1, math.floor(d.hpp / 10 + 0.5)) or 0
    cells[#cells + 1] = { string.rep(" ", full), WHITE, d.target and rgb("value") or rgb("plain") }
    cells[#cells + 1] = { string.rep(" ", c.bar - full), WHITE, (style().HUD or {}).empty or EMPTY }
    cells[#cells + 1] = { " " }
  end
  cells[#cells + 1] = { right(d.hpp and math.floor(d.hpp + 0.5) .. "%" or "??", 4) .. "  ", d.hpp and ink or rgb("plain") }
  if c.blow then cells[#cells + 1] = { right(d.blow and (d.old and "~" or "") .. comma(d.blow) or "?", 7) .. right(share and share .. "%" or "", 5) .. "   ", rgb(hitRole) } end
  local traits = c.trait >= 8 and traitRows(d.name, c.trait) or {}
  local at = width - 1 - c.trait - 1
  local shown = math.min(#traits, 1 + math.max(0, spare))
  if shown < #traits and shown > 0 then -- no room for the rest: say how many words went
    local gone, last = 0, traits[shown]
    for i = shown + 1, #traits do gone = gone + #traits[i] end
    local used = 0
    for _, t in ipairs(last) do used = used + #t[1] end
    while #last > 1 and used + #(" +" .. gone) > c.trait do used, gone = used - #last[#last][1], gone + 1; last[#last] = nil end
    last[#last + 1] = { " +" .. gone, "caution" }
  end
  for i = 1, math.max(1, shown) do
    local r = i == 1 and cells or { { string.rep(" ", at) } }
    for _, t in ipairs(traits[i] or {}) do r[#r + 1] = { t[1], rgb(t[2]) } end
    out[i] = row(r, width)
  end
  return out, shown - 1
end

local function denizenHead(width)
  local c = columnsOf(width)
  return row({ { "  " .. padded("DENIZEN", c.name) .. " " .. padded("HEALTH", (c.bar > 0 and c.bar + 1 or 0) + 4 + 2) .. (c.blow and padded("BIGGEST HIT", 15) or "") .. "WATCH FOR",
    rgb("plain") } }, width)
end

-- Next door: a row for each door that a glance saw, the fullest first.
local function doorRows(width)
  local cur, T = M.map and M.map.current, ataxiaTemp and ataxiaTemp.roomDoors
  local doors = type(T) == "table" and T.ripple == (tonumber(M.run and M.run.ripple) or 0) and cur ~= nil and T.rooms[cur] or {}
  local names, out = {}, {}
  for dir, d in pairs(doors) do if now() - d.at <= DOOR_OLD and now() >= d.at then names[#names + 1] = dir end end
  table.sort(names, function(a, b) if doors[a].n ~= doors[b].n then return doors[a].n > doors[b].n end; return a < b end)
  for _, dir in ipairs(names) do
    local d, who = doors[dir], {}
    for _, s in ipairs(d.what) do who[#who + 1] = P.shortName(s) end
    local age = math.floor(now() - d.at)
    local old, count = age > DOOR_FRESH, d.n == 0 and "empty" or tostring(d.n)
    local said = d.n == 0 and "" or #who > 0 and table.concat(who, ", ") or d.n == 1 and "denizen" or "denizens"
    out[#out + 1] = row({ { "  " .. padded(((M.map.shortDir and M.map.shortDir(dir)) or dir):upper(), 4), old and rgb("plain") or rgb("value") },
      { padded(count, 6), rgb(old and "plain" or d.n == 0 and "safe" or d.n >= 3 and "danger" or "caution") },
      { padded(said, width - 1 - 12 - 9), old and rgb("plain") or rgb("body") }, { right(age .. "s ago", 8), rgb("plain") } }, width)
  end
  return out
end

-- What is ready: { word, "ready" | "wait" | "info", how long }.
function P.ready()
  local T, out = ataxiaTemp or {}, {}
  local v = (ataxia and ataxia.vitals) or {}
  local function add(word, isReady, wait) out[#out + 1] = { word, isReady and "ready" or "wait", not isReady and wait or nil } end
  if T.bloodshieldReady or tonumber(T.bloodshieldKills) or T.bloodshieldUp then
    local kills, full = try(ataxiaBasher_bloodshieldKillsNow) -- without a kill the cloak drains: the stored flags stay up
    if try(ataxiaBasher_bloodshieldIsUp) then add("bloodshield UP", true)
    else add("bloodshield", full == true, (kills or 0) .. "/5 kills") end
  end
  if try(ataxiaBasher_towerBoon, mnemLycFury) then
    local left = FRENZY_CD - (now() - (tonumber(T.lycFrenzyAt) or -math.huge))
    add("frenzy", left <= 0, math.ceil(math.max(left, 0)) .. "s")
  end
  if v.sipbal ~= nil then add("sip", v.sipbal == true, "used") end
  add("tree", not T.usedTree, "used")
  local beat = try(M.mantleNext)
  if beat then add("mantle cures", false, "in " .. math.ceil(beat) .. "s") end
  local runes = try(ataxiaBasher_groundRunesHere)
  if type(runes) == "table" and #runes > 0 then out[#out + 1] = { "runes here: " .. table.concat(runes, ", "), "info" } end
  return out
end

-- The ready things as chips, as many to a row as fit.
local CHIP = { ready = { { 25, 75, 45 }, { 255, 255, 255 } }, wait = { { 38, 38, 52 }, { 160, 160, 170 } }, info = { { 25, 55, 105 }, { 255, 255, 255 } } }
local function readyRows(width)
  local rows, cells, used = {}, { { " " } }, 2
  local set = style().CHIP or CHIP
  for _, r in ipairs(P.ready()) do
    local s = " " .. r[1] .. (r[3] and " " .. r[3] or "") .. " "
    local c = set[r[2]] or CHIP.wait
    if used > 2 and used + #s > width then rows[#rows + 1] = row(cells, width); cells, used = { { " " } }, 2 end
    cells[#cells + 1], cells[#cells + 2], used = { s, c[2], c[1] }, { " " }, used + #s + 1
  end
  rows[#rows + 1] = row(cells, width)
  return rows
end

-- `rows`: the rows of the window. The denizens and what is ready always stand; the doors give way first, and the spare rows go to the traits.
function P.lines(width, rows)
  width, rows = math.max(50, tonumber(width) or 88), math.max(8, tonumber(rows) or 40)
  local list, _, max = P.denizens(), health()
  local d, ready, doors = danger(#list), readyRows(width), doorRows(width)
  local note = #list == 0 and "nobody here" or #list == 1 and "1 denizen" or #list .. " denizens"
  local wide = d.word and #d.word + #note + 10 <= width
  local out = { head("ROOM", note, wide and d.word or d.short, d.role, width) }
  local bar = budget(d, width)
  if bar then out[#out + 1] = bar end
  while #ready > 1 and #out + 1 + #ready + (#list > 0 and 2 or 0) > rows do ready[#ready] = nil end -- a low window: the head stays in sight
  local free = rows - #out - 1 - #ready - (#list > 0 and 1 or 0)
  local most = math.min(#list, MOST_ROWS, math.max(1, #list > free and free - 1 or free))
  free = free - most - (#list > most and 1 or 0)
  local wanted, tw = 0, columnsOf(width).trait -- what the traits need comes before the doors
  if tw >= 8 then for i = 1, most do wanted = wanted + math.max(0, #traitRows(list[i].name, tw) - 1) end end
  local seen = math.min(#doors, math.max(0, free - wanted - 1))
  if seen > 0 then free = free - 1 - seen end
  if #list > 0 then out[#out + 1] = denizenHead(width) end
  for i = 1, most do
    local r, took = denizenRows(list[i], width, max, free)
    free = free - math.max(0, took)
    for _, l in ipairs(r) do out[#out + 1] = l end
  end
  if #list > most then out[#out + 1] = row({ { "  and " .. (#list - most) .. " more", rgb("plain") } }, width) end
  local function gap() if free > 0 then free = free - 1; out[#out + 1] = row({}, width) end end
  if seen > 0 then
    gap()
    out[#out + 1] = head("NEXT DOOR", nil, nil, nil, width)
    for i = 1, seen do out[#out + 1] = doors[i] end
  end
  gap()
  out[#out + 1] = head("READY", nil, nil, nil, width)
  for _, l in ipairs(ready) do out[#out + 1] = l end
  return out, row({}, width)
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

function P.enabled()
  local c = (M._cfg and M._cfg()) or {}
  return c.roomWindow ~= false
end

-- The free space between the chat and the game map, in percent of the main window; nil and why when there is none.
function P.place()
  local w, h = getMainWindowSize()
  local chat = ataxia.chat and ataxia.chat.window
  local map = zgui and zgui.map and zgui.map.window
  if not (chat and map and chat.get_y and map.get_y and w and w > 0 and h and h > 0) then return nil, "no chat or map window" end
  local x, top = chat:get_x(), chat:get_y() + chat:get_height()
  local wide, high = chat:get_width(), map:get_y() - top
  if high < LEAST_GAP then return nil, "no free space between the chat and the map" end
  local function pct(v, of) return string.format("%.2f%%", v * 100 / of) end
  return { x = pct(x, w), y = pct(top, h), width = pct(wide, w), height = pct(high, h) }
end

local function gui() ataxiagui = ataxiagui or {}; ataxiagui.roomWindow = ataxiagui.roomWindow or {}; return ataxiagui.roomWindow end

-- The player put the window somewhere before: Mudlet has its place on disk and loads it, whatever we pass.
local NAME = "ataxia.mnemosyne.room.window"
local function placed() return io.exists ~= nil and io.exists(getMudletHomeDir() .. "/AdjustableContainer/" .. NAME .. ".lua") == true end

function P.build()
  local G = gui()
  if G.window then return true end
  local S = ataxiagui.style
  if not (S and S.CHROME) then return false, "the style module is not loaded yet" end
  local okP, at, why = pcall(P.place)
  if not okP or not at then
    if (M._cfg and M._cfg() or {}).roomWindow ~= true and not placed() then return false, why or tostring(at) end -- asked for by hand: over the chat's lower part
    at = { x = "71.5%", y = "36.9%", width = "28.4%", height = "22.6%" }
  end
  local ok, err = pcall(function()
    G.window = Adjustable.Container:new({
      name = NAME, x = at.x, y = at.y, width = at.width, height = at.height,
      adjLabelstyle = S.CHROME.adjLabelstyle, buttonstyle = S.CHROME.buttonstyle, titleText = "Room", titleStyle = S.CHROME.titleStyle,
      lockStyle = S.CHROME.lockStyle,
    }, main)
    G.window:changeMenuStyle("dark")
    G.console = Geyser.MiniConsole:new({
      name = "ataxiaRoomWindow", x = 2, y = 2, width = "100%-4", height = "100%-4", autoWrap = false, color = "black",
      font = "Consolas", fontSize = G.window:get_width() >= 600 and 11 or 9, -- the panel's type; a small window gets small type
    }, G.window)
  end)
  if not ok then G.window, G.console = nil, nil; return false, tostring(err) end
  try(ataxiaLayouts and ataxiaLayouts.late) -- its place for this screen size (misc_scripts/058)
  return true
end

local function columns()
  local n = getColumnCount and try(getColumnCount, "ataxiaRoomWindow")
  return tonumber(n) and n > 0 and n - 1 or 90
end

function P.draw(force)
  local G = gui()
  if not (G.window and G.console) or not P.enabled() or G.window.hidden then return false end
  local t = now()
  if not force and G.drawnAt and t >= G.drawnAt and t - G.drawnAt < DRAW_GAP then return false end
  G.drawnAt = t
  local rows = tonumber(getRowCount and try(getRowCount, "ataxiaRoomWindow")) or 0
  local ok, lines, blank = pcall(P.lines, columns(), rows > 0 and rows - 1 or nil)
  -- A text shorter than the console hangs at its bottom: the rest is filled, so the head stands at the top.
  if ok then for _ = #lines + 1, rows - 1 do lines[#lines + 1] = blank end end
  local s = ok and table.concat(lines, "\n") or "<255,96,96>FAILED: " .. tostring(lines):gsub("<", "(")
  if s == G.shown and not force then return false end
  G.shown = s
  G.console:clear()
  G.console:decho(s .. "\n")
  return true
end

function P.show()
  if not P.enabled() then local G = gui(); if G.window then G.window:hide() end; return false, "switched off" end
  local ok, why = P.build()
  if not ok then return false, why end
  gui().window:show()
  P.draw(true)
  return true
end

function P.toggle(state)
  M._cfg().roomWindow = state and true or false
  if ataxia_saveSettings then ataxia_saveSettings(false) end
  local ok, why = P.show()
  M.echo("Room window " .. (state and (ok and "<green>ON<reset>" or "<indian_red>FAILED<reset> -- " .. tostring(why)) or "<grey>OFF<reset>") .. ".")
end

ataxiaTemp = ataxiaTemp or {}
for _, k in ipairs({ "roomWinLoadH", "roomWinVitalsH" }) do if ataxiaTemp[k] then killAnonymousEventHandler(ataxiaTemp[k]) end end
-- The chat and the map must stand first: they are built at the load of the profile and at the login.
ataxiaTemp.roomWinLoadH = registerAnonymousEventHandler("sysLoadEvent", function() tempTimer(3, function() P.show() end) end)
ataxiaTemp.roomWinVitalsH = registerAnonymousEventHandler("gmcp.Char.Vitals", function()
  local G = gui()
  if not G.window then
    if not P.enabled() or (G.triedAt and now() - G.triedAt < 30) then return end
    G.triedAt = now()
    if not P.show() then return end
  end
  P.draw()
end)
