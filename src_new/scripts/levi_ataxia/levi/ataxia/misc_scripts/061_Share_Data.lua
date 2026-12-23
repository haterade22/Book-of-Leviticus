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
-- NOTHING LEAVES THE COMPUTER. The command writes a file and shows it; the player attaches it to a page by hand. There is no upload, no token and no
-- address of ours in this package.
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
local function link(text, code, tip)
  if cechoLink then cechoLink("<cyan>[" .. text .. "]<reset> ", code, tip, true) end
end

-- The recorder writes a source in lower case and without its article (basher/001 ataxiaBasher_mobKey). When it knows no source it writes "~" and the
-- start of the GAME'S LINE (020 onHit), which can name anyone. So: known to our denizen table, or a name of two to six words in small letters
-- without a possessive ("agathon's falcon"). A killer keeps its article ("a fire wyrm").
function D.source(name, boss)
  if type(name) ~= "string" then return nil end
  if name == boss then return name end
  if name:find("^~") then return "?" end
  if ataxiaMobs and ataxiaMobs.expect and ataxiaMobs.expect(name) then return name end
  local key = name:gsub("^[Aa]n? ", "")
  local _, gaps = key:gsub(" ", "")
  if key:find("^%l[%l ,%-']*$") and gaps >= 1 and gaps <= 5 and not key:find("s?'s? ") then return name end
  return "?"
end

-- { [name] = count } with each name cleaned.
local function sources(map, boss)
  local out = {}
  for name, count in pairs(map) do
    local k = D.source(name, boss) or "?"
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

-- One row as it may go, or nil.
function D.clean(row)
  local may = type(row) == "table" and KINDS[row.e]
  if not may then return nil end
  local out = { t = row.t, e = row.e }
  for k in pairs(may) do out[k] = row[k] end
  if out.who then out.who = whoOf(out.who) end
  if out.killer then out.killer = D.source(out.killer, row.boss) end
  if type(row.hits) == "table" then -- { seconds, amount, type, who, the line }: the line stays here
    out.hits = {}
    for i, h in ipairs(row.hits) do out.hits[i] = { h[1], h[2], h[3], D.source(h[4], row.boss) or "?" } end
  end
  if type(row.hit) == "table" then
    out.hit = {}
    for i, h in ipairs(row.hit) do
      if type(h) == "table" then
        local c = {}
        for j, v in ipairs(h) do c[j] = type(v) == "string" and (j == 2 and (v:match("^[%l ]+$") or "?") or D.source(v, row.boss)) or v end -- 2 = the kind of damage
        out.hit[i] = c
      end
    end
  end
  if row.e == "death" and type(row.tac) == "table" then -- { seconds, what, why, .. }: the why is free text
    out.tac = {}
    for i, h in ipairs(row.tac) do out.tac[i] = { h[1], h[2] } end
  end
  for _, k in ipairs({ "den", "kills" }) do
    if may[k] and type(row[k]) == "table" then out[k] = sources(row[k], row.boss) end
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

-- Writes the file. Its path and what is in it, or nil and why.
function D.make()
  local codec = ataxiaFightShare
  if not (codec and codec.enc and codec.dec) then return nil, "misc_scripts/053 is not loaded" end
  local dec = yajl and yajl.to_value or codec.dec
  local rows, bytes, used, info = {}, 0, 0, { starts = 0, deaths = 0, deepest = 0, class = nil }
  local mine = names()
  for _, f in ipairs(D.files()) do
    if bytes >= D.MAX_BYTES then break end
    local h = io.open(dir() .. "/" .. f, "rb")
    if h then
      used = used + 1
      local part = {}
      for l in h:lines() do
        bytes = bytes + #l
        local ok, row = pcall(dec, (l:gsub("\r$", "")))
        if ok and type(row) == "table" then
          if row.e == "open" and type(row.name) == "string" and #row.name >= 3 then mine[#mine + 1] = row.name:lower() end
          local c = D.clean(row)
          if c then
            part[#part + 1] = codec.enc(D.hideNames(c, mine))
            if c.e == "start" then info.starts = info.starts + 1 elseif c.e == "death" then info.deaths = info.deaths + 1 end
            info.deepest = math.max(info.deepest, tonumber(c.n) or 0)
            info.class = info.class or (c.who and c.who.class)
          end
        end
      end
      h:close()
      rows[#rows + 1] = table.concat(part, "\n")
    end
  end
  if #rows == 0 or info.deepest == 0 then return nil, "no wade is recorded yet (<profile>/wades)" end
  local text = codec.enc({ e = "share", v = 1, ver = tostring(ataxiaVersion), files = used }) .. "\n" .. table.concat(rows, "\n") .. "\n"
  if lfs and lfs.mkdir then pcall(lfs.mkdir, D.outDir()) end
  local path = string.format("%s/levi-wades_%s_%s.txt", D.outDir(), tostring(info.class or "unknown"):gsub("%W", ""), os.date("%Y-%m-%d_%H%M%S"))
  local h = io.open(path, "wb")
  local ok = h and h:write(text)
  if h then h:close() end
  if not ok then return nil, "cannot write " .. path end
  info.bytes, info.files = #text, used
  return path, info
end

function D.command()
  local ok, path, info = pcall(D.make)
  if not ok or not path then return say("<indian_red>FAILED<reset> -- " .. tostring(ok and info or path)) end
  say(string.format("<green>READY<reset> -- your wade records in one file: %d starts, deepest ripple %d, %d deaths, %d KB. <white>Nothing was sent.<reset>",
    info.starts, info.deepest, info.deaths, math.ceil(info.bytes / 1024)))
  say("In it: class, race, level, stats, boons, damage, denizens, times. Not in it: your name, gold, chat, rooms.")
  say("To send it: read it, open the page, drag the file in. <yellow>The page is public<reset>; you can also give the file to Leviticus.")
  link("Read it", string.format("openUrl(%q)", "file:///" .. path), "open the file")
  link("Open its folder", string.format("openUrl(%q)", "file:///" .. D.outDir()), D.outDir())
  link("Open the page", string.format("openUrl(%q)", D.PAGE), "a new issue in LEVI's public repository (needs a GitHub account)")
  if cecho then cecho("\n") end
end
