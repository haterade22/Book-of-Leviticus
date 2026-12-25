--[[mudlet
type: script
name: Share Data
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- SHARE DATA -- `levi share`: one cleaned file of your wade records, for the people who make LEVI better (the maintainer, 2026-12-23: "make an
-- option for the players who use our system to send us logs and data if they want to that we could use").
--
-- NOTHING LEAVES THE COMPUTER. The command writes a file and shows it; the player attaches it to a page by hand. There is no upload and no token in
-- this package; D.PAGE is a page that the player opens.
-- WHAT IS IN IT: a LIST OF WHAT MAY GO (KINDS, WHO), so a new field of the wade log (mnemosyne/020) stays out until it is named here. Left out:
-- the character's name, gold, room names, the text of the game's lines, our reasons, the file names of the death logs. A source of damage that our
-- denizen table does not know and that can be a person (one word, or a possessive: a pet) becomes "?", and so does a claim that names no boon we know (it
-- is typed text); the character's own name becomes "me" wherever it still stands.
-- Docs: .claude/projects/mnemosyne/10-wade-log.md, "Data from other players".

ataxiaShare = ataxiaShare or {}
local D = ataxiaShare

D.PAGE = "https://github.com/haterade22/Book-of-Leviticus/issues/new?title=Wade%20data&body=Drag%20the%20file%20into%20this%20field."
D.MAX_BYTES = 3 * 1024 * 1024 -- of records read in one go, the newest first: the reading is Lua and Mudlet waits for it

local WHO = { class = "string", race = "string", spec = "string", knight = "string", lvl = "number", mhp = "number", mmp = "number" }
local function set(list) local t = {} for w in list:gmatch("%S+") do t[w] = true end return t end
-- row kind = its fields; `who` and the fields with names (hits, killer, hit, tac) are cleaned below. `t` and `e` always go.
local KINDS = {
  start = set("paused coin who"),
  status = set("affixes auto boss divinity dlevel dspeed go lives n objective prog rerolls reward run stilled who"),
  offer = set("n at b"), band = set("arm at band how n today"), claim = set("at b before before_t class how n ok"),
  claim_pools = set("after b before before_t claim_t class dt go n reason"), held = set("b n"), stat = set("con dex int n str"),
  rip = set("aff boss cbt dbase deaths din dodge done dout focus focusx gnaw hid hit kills limb minhp n nk out partial poolClass pools refused revel sec"
    .. " tac thirst tireless waves"),
  death = set("aff auto boss defs den hits hp killer lives mp n nk sec shield tac who"),
  spec = set("n knight was"), pause = set("n"), left = set("n"), ["end"] = set("n threads who"), open = set("ver v who"),
}

local function say(text)
  if leviEcho then leviEcho("share", text) elseif ataxiaEcho then ataxiaEcho(text) end
end
-- What the file holds, for each place that says it. KINDS and WHO above are the truth: a field that goes in there is named here.
local IN_IT = "In it: <white>all your recorded wades<reset>, the newest 3 MB, with the time of each: class, race, level, stats, boons, damage, afflictions, "
  .. "defences, denizens, deaths, lives, rewards, what LEVI chose, and a random number that ties your files together. Not in it: your name, gold, chat, rooms."
local function link(text, code, tip)
  if cechoLink then cechoLink("<cyan>[" .. text .. "]<reset> ", code, tip, true) end
end

-- The recorder writes a source in lower case and without its article (basher/001 ataxiaBasher_mobKey). When it knows no source it writes "~" and the
-- start of the GAME'S LINE (020 onHit), which can name anyone. So: known to our denizen table, or a name of two to six words in small letters
-- without a possessive ("agathon's falcon") that the records themselves hold as a denizen (`seen`, D.denizens). Until 2026-12-24 the small letters
-- were enough, and another player's full name with a title is small letters too ("agathon smith, the bold"). What it costs: 3 of 8,360 entries of
-- our own records become "?" (OURS, 21 files). A killer keeps its article ("a fire wyrm").
local ARTICLE = { a = "", an = "", the = "" }
local function bare(name) return (name:gsub("^(%a+) ", function(w) return ARTICLE[w:lower()] end)) end -- no article, as the recorder writes it
function D.source(name, boss, seen)
  if type(name) ~= "string" then return nil end
  if name == boss then return name end
  if name:find("^~") then return "?" end
  if ataxiaMobs and ataxiaMobs.expect and ataxiaMobs.expect(name) then return name end
  local key = bare(name)
  local _, gaps = key:gsub(" ", "")
  if seen and seen[key:lower()] and key:find("^%l[%l ,%-']*$") and gaps >= 1 and gaps <= 5 and not key:find("s?'s? ") then return name end
  return "?"
end

-- The denizens of these rows, added to `seen`: the room's own list at a death (den), what we killed, and the bosses. A player is in none of them:
-- the list is the game's item list, and a slain player is one word, which D.source holds back. But a denizen can be named after a player ("an effigy of
-- Agathon"): one with a capital that neither our table knows nor is the boss vouches for nothing. It cost 0 of 18,668 names in our 21 files (OURS).
function D.denizens(rows, seen)
  local function add(name, boss)
    if type(name) ~= "string" then return end
    local key = bare(name)
    if key:find("%u") and not boss and not (ataxiaMobs and ataxiaMobs.expect and ataxiaMobs.expect(name)) then return end
    seen[key:lower()] = true
  end
  for _, row in ipairs(rows) do
    for _, k in ipairs({ "den", "kills" }) do
      if type(row[k]) == "table" then for name in pairs(row[k]) do add(name, name == row.boss) end end
    end
    add(row.boss, true)
  end
  return seen
end

-- { [name] = count } with each name cleaned.
local function sources(map, boss, seen)
  local out = {}
  for name, count in pairs(map) do
    local k = D.source(name, boss, seen) or "?"
    out[k] = (out[k] or 0) + (tonumber(count) or 1)
  end
  return out
end

local function boon(name)
  local M = ataxia and ataxia.mnemosyne
  local base = type(name) == "string" and name:gsub("^%(ECHO%) ", "") or name
  return M and M.knownBoon and M.knownBoon(base) and name or "?"
end

local function whoOf(w)
  local out = {}
  for k, t in pairs(WHO) do if type(w) == "table" and type(w[k]) == t then out[k] = w[k] end end
  return out
end

-- One row as it may go, or nil. `seen`: the denizens of all rows (D.denizens); without it only our own table knows a denizen.
function D.clean(row, seen)
  local may = type(row) == "table" and KINDS[row.e]
  if not may then return nil end
  local out = { t = row.t, e = row.e }
  for k in pairs(may) do out[k] = row[k] end
  if out.who then out.who = whoOf(out.who) end
  if out.killer then out.killer = D.source(out.killer, row.boss, seen) end
  if type(row.hits) == "table" then -- { seconds, amount, type, who, the line }: the line stays here
    out.hits = {}
    for i, h in ipairs(row.hits) do out.hits[i] = { h[1], h[2], h[3], D.source(h[4], row.boss, seen) or "?" } end
  end
  if type(row.hit) == "table" then
    out.hit = {}
    for i, h in ipairs(row.hit) do
      if type(h) == "table" then
        local c = {}
        for j, v in ipairs(h) do c[j] = type(v) == "string" and (j == 2 and (v:match("^[%l ]+$") or "?") or D.source(v, row.boss, seen)) or v end -- 2 = the kind of damage
        out.hit[i] = c
      end
    end
  end
  if row.e == "death" and type(row.tac) == "table" then -- { seconds, what, why, .. }: the why is free text
    out.tac = {}
    for i, h in ipairs(row.tac) do out.tac[i] = { h[1], h[2] } end
  end
  for _, k in ipairs({ "den", "kills" }) do
    if may[k] and type(row[k]) == "table" then out[k] = sources(row[k], row.boss, seen) end
  end
  if (row.e == "claim" or row.e == "claim_pools") and row.b ~= nil then out.b = boon(row.b) end
  return out
end

local function dir() return getMudletHomeDir() .. "/wades" end
function D.outDir() return getMudletHomeDir() .. "/levi-share" end

-- The records, the newest first.
function D.files()
  local out = {}
  if lfs and lfs.dir and lfs.attributes and lfs.attributes(dir()) then
    for f in lfs.dir(dir()) do if f:find("^%d%d%d%d%-%d%d%-%d%d_%d+%.jsonl$") then out[#out + 1] = f end end
  end
  table.sort(out, function(a, b) return a > b end)
  return out
end

local function names()
  local st, nm = gmcp and gmcp.Char and gmcp.Char.Status or {}, gmcp and gmcp.Char and gmcp.Char.Name or {}
  local out = {}
  for _, n in ipairs({ st.name or false, nm.name or false }) do
    n = type(n) == "string" and n:match("^%a+") or nil
    if n and #n >= 3 then out[#out + 1] = n:lower() end
  end
  return out
end

-- Whole words only, in any case; in the values and in the denizens' names, never in a field's name (a character can be called Fire).
function D.hideNames(v, list)
  if type(v) == "table" then
    local out = {}
    for k, x in pairs(v) do -- a key with a space is no field: a denizen's name (den, kills)
      out[type(k) == "string" and k:find(" ") and D.hideNames(k, list) or k] = D.hideNames(x, list)
    end
    return out
  end
  if type(v) ~= "string" then return v end
  return (v:gsub("%a+", function(w)
    for _, n in ipairs(list) do if w:lower() == n then return "me" end end
  end))
end

-- `ataxia.settings.share = { answer = "yes" | "no" | nil, asked = n, id = "12 hex digits" }`, saved.
local function cfg()
  if not (ataxia and type(ataxia.settings) == "table") then return {} end
  if type(ataxia.settings.share) ~= "table" then ataxia.settings.share = {} end
  return ataxia.settings.share
end
local function save() if ataxia_saveSettings then pcall(ataxia_saveSettings, false, { keepNdb = true }) end end

-- The random number in the file's first line: two files of one player are one player (tools/player_import.py), also when they share no row. Made of the
-- clock, a table's address and math.random, never of a name. `levi share off` forgets it. Nil before the settings load: it could not be kept.
local function shareId()
  if not (ataxia and type(ataxia.settings) == "table") then return nil end
  local c = cfg()
  if type(c.id) ~= "string" or not c.id:find("^%x%x%x%x%x%x%x%x%x%x%x%x$") then
    local s, a, b = tostring({}) .. tostring(getEpoch and getEpoch() or os.time()) .. tostring(math.random()), 5381, 52711
    for i = 1, #s do a, b = (a * 33 + s:byte(i)) % 16777216, (b * 31 + s:byte(i) * 7) % 16777216 end
    c.id = string.format("%06x%06x", a, b)
    save()
  end
  return c.id
end

-- Writes the file. Its path and what is in it, or nil and why.
function D.make()
  local codec = ataxiaFightShare
  if not (codec and codec.enc and codec.dec) then return nil, "misc_scripts/053 is not loaded" end
  local dec = yajl and yajl.to_value or codec.dec
  local rows, bytes, used, info = {}, 0, 0, { starts = 0, deaths = 0, deepest = 0 }
  local mine, seen = names(), {}
  for _, f in ipairs(D.files()) do
    if bytes >= D.MAX_BYTES then break end
    local h = io.open(dir() .. "/" .. f, "rb")
    if h then
      used = used + 1
      local part, all = {}, {}
      for l in h:lines() do
        bytes = bytes + #l
        local ok, row = pcall(dec, (l:gsub("\r$", "")))
        if ok and type(row) == "table" then
          if row.e == "open" and type(row.name) == "string" and #row.name >= 3 then mine[#mine + 1] = row.name:lower() end
          all[#all + 1] = row
        end
      end
      h:close()
      D.denizens(all, seen)
      for _, row in ipairs(all) do
        local c = D.clean(row, seen)
        if c then
          part[#part + 1] = codec.enc(D.hideNames(c, mine))
          if c.e == "start" then info.starts = info.starts + 1 elseif c.e == "death" then info.deaths = info.deaths + 1 end
          info.deepest = math.max(info.deepest, tonumber(c.n) or 0)
        end
      end
      rows[#rows + 1] = table.concat(part, "\n")
    end
  end
  if #rows == 0 or info.deepest == 0 then return nil, "no wade is recorded yet (<profile>/wades)" end
  local text = codec.enc({ e = "share", v = 1, ver = tostring(ataxiaVersion), files = used, id = shareId() }) .. "\n" .. table.concat(rows, "\n") .. "\n"
  if lfs and lfs.mkdir then pcall(lfs.mkdir, D.outDir()) end
  local path = D.outDir() .. "/levi-wades.txt" -- written over: the new one holds what the old one held, up to MAX_BYTES
  local h = io.open(path, "wb")
  local ok = h and h:write(text)
  if h then h:close() end
  if not ok then return nil, "cannot write " .. path end
  info.bytes, info.files = #text, used
  return path, info
end

function D.command(arg)
  if arg == "on" then return D.answer("yes") elseif arg == "off" then return D.answer("no") end
  local ok, path, info = pcall(D.make)
  if not ok or not path then return say("<indian_red>FAILED<reset> -- " .. tostring(ok and info or path)) end
  say(string.format("<green>READY<reset> -- your wade records in one file: %d starts, deepest ripple %d, %d deaths, %d KB. <white>Nothing was sent.<reset>",
    info.starts, info.deepest, info.deaths, math.ceil(info.bytes / 1024)))
  say(IN_IT)
  say("To send it: read it, open the page, drag the file in. <yellow>The page is public<reset>; you can also give the file to Leviticus.")
  link("Read it", string.format("openUrl(%q)", "file:///" .. path), "open the file")
  link("Open its folder", string.format("openUrl(%q)", "file:///" .. D.outDir()), D.outDir())
  link("Open the page", string.format("openUrl(%q)", D.PAGE), "a new issue in LEVI's public repository (needs a GitHub account)")
  if cecho then cecho("\n") end
end

-- THE QUESTION AFTER A WADE (v4.7.841; docs/plans/player-data-pipeline.md, "The ask"). A wade that the game ended (020 onEnd) at ripple D.ASK_FROM or
-- deeper is followed by one question, three times at most. A no is final until `levi share on`. After a yes each such wade is followed by one link
-- that writes the file. LEVI does not write it by itself: Mudlet stands still for 1 to 3 s meanwhile, and the player can be in a fight by then.
-- Nothing is sent. The maintainer is never asked: those wades are copied by the tools.
D.ASK_FROM, D.ASK_MOST, D.ASK_WAIT = 5, 3, 15 -- the wait in seconds: the lines of the wade's end come first

local function ask(n)
  local c = cfg()
  c.asked = (tonumber(c.asked) or 0) + 1
  save()
  say(string.format("your wade ended at ripple %d. May LEVI learn from your wades? They make it better for your class.", n))
  say("A yes writes one cleaned file now, and after each wade I show a link that writes it again. You send it by hand, to a <yellow>public<reset> page.")
  say(IN_IT)
  link("Yes", 'ataxiaShare.answer("yes")', "write the file, and a link for it after each wade: levi share on")
  link("No", 'ataxiaShare.answer("no")', "never ask again: levi share off")
  link("Show me the file", "ataxiaShare.command()", "write it now and look: levi share")
  if cecho then cecho("\n") end
end

function D.answer(a)
  if not (ataxia and type(ataxia.settings) == "table") then
    return say("<indian_red>not kept<reset> -- your settings are not loaded yet. Type it again after the login.")
  end
  cfg().answer = a
  if a ~= "yes" then cfg().id = nil end
  save()
  if a == "yes" then
    say("<green>ON<reset> -- a link for the file after each wade from ripple " .. D.ASK_FROM .. " on. Nothing is sent by itself. <white>levi share off<reset> ends it.")
    if type(ataxia.settings.wadelog) == "table" and ataxia.settings.wadelog.on == false then
      say("<yellow>Your wade log is off<reset>, so no new wade is recorded and no link comes. <white>wadelog on<reset> starts it.")
    end
    return D.command()
  end
  say("<indian_red>off<reset> -- no file, and I do not ask again. <white>levi share on<reset> changes it.")
end

-- 020 onEnd, with the last ripple. True when something was planned, else nil and why.
function D.onWadeEnd(n)
  n = tonumber(n)
  if not n or n < D.ASK_FROM then return nil, "too short a wade" end
  if #names() == 0 then return nil, "no name yet" end -- the next line cannot tell whose wade it is
  if ataxia_isMaintainer and ataxia_isMaintainer() then return nil, "the maintainer" end
  local c = cfg()
  if c.answer == "no" then return nil, "answered no" end
  if c.answer ~= "yes" and (tonumber(c.asked) or 0) >= D.ASK_MOST then return nil, "asked " .. D.ASK_MOST .. " times" end
  if not tempTimer then return nil, "no timer" end
  tempTimer(D.ASK_WAIT, function()
    if ataxiaBasher and ataxiaBasher.inMnemosyne then return end -- the next wade has begun: after that one
    local a = cfg().answer
    if a == "yes" then
      say(string.format("your wade ended at ripple %d. The file with it is one click away; Mudlet stands still for a few seconds.", n))
      link("Write the file", "ataxiaShare.command()", "write it now: levi share. Nothing is sent. levi share off ends this")
      if cecho then cecho("\n") end
    elseif a ~= "no" then ask(n) end
  end)
  return true
end
