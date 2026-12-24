--[[mudlet
type: script
name: Boon Pull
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
    BOON PULL (v4.7.780): the run tracker's shared boon list into our own catalogue.

    The maintainer, 2026-12-21: "we should be able to use their database to fill up ours as more people, more data and better
    information". Everybody who reports feeds it; GET /boons/export gives all of it and needs no token.

    WHO WINS (P.apply):
      * a boon that WE saw in this season: ours. The list only fills fields that are empty;
        What a whole contemplate of this season did not name (a conflict, a recipe) stays empty;
      * any other boon: the list's text, rarity, echo count and recipe replace ours (ours is from the season before, or the
        seed's); its quote, category and conflicts only fill.
        They go through `_learnBoon`, so the season's NEW and CHANGED marks stay right. It is still not "seen" by us: the
        first offer of it is read and contemplated as before, and then ours wins;
      * where others were offered it (classes, lowest and highest ripple): always the list's, we have no such numbers.
    THE LIST IS ANOTHER PERSON'S SERVER: every value has its type and its length checked, and text loses "<" and ">" (our
    echoes read them as colours) and control characters.

    WHEN: with reporting on, if the last pull is 12 hours old: 20 s after the profile loads, and (v4.7.846) 2 s after a wade
    begins, because a session that stays open for days never loads again. `mnem boondb pull` at any time.
    AN ITEM IS NO BOON (v4.7.846): the list has two rows that are a PROBE of a gear piece ("A regal robe of serpentine
    revelation", 2026-12-24). They are not read, and one that is in the saved catalogue already is taken out (P.clean).
    Depends on 001 (the address), 004 (`_splitBoonList`) and 007 (the catalogue).
]]--

ataxia.mnemosyne = ataxia.mnemosyne or {}
local M = ataxia.mnemosyne
M.pull = {} -- functions only
local P = M.pull

local EVERY = 12 * 3600   -- seconds between two pulls of our own
local LOAD_WAIT = 20      -- seconds after the load: the saved data is merged by then, and the tracker's resume has gone out
local ENTER_WAIT = 2      -- seconds after a wade begins: the start line and the run's own request to the tracker go first
local ANSWER_WAIT = 60    -- a pull with no answer after this is given up
local MAX_BODY = 4000000  -- bytes; the list had 216,782 on 2026-12-21
local MAX_NAME, MAX_TEXT, MAX_LIST = 60, 2000, 40

local function state()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.boonPull = ataxiaTemp.boonPull or {}
  return ataxiaTemp.boonPull
end

local function url() return M._baseUrl() .. "/boons/export" end

-- A string that is safe to store and to print, or nil.
local function text(v, max)
  if type(v) ~= "string" or #v > max then return nil end
  v = v:gsub("[%c<>]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  return v ~= "" and v or nil
end

local function whole(v, low, high)
  v = type(v) == "number" and v or nil
  return v and v == math.floor(v) and v >= low and v <= high and v or nil
end

local function names(v)
  local out = {}
  for _, n in ipairs(type(v) == "table" and v or {}) do
    n = text(n, MAX_NAME)
    if n and #out < MAX_LIST then out[#out + 1] = n end
  end
  return #out > 0 and out or nil
end

local RARITY = { common = true, uncommon = true, rare = true, epic = true, legendary = true, divine = true, mythical = true }

-- The text of a gear piece: PROBE's two fields that every piece has and no boon can have.
local function isItem(...)
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if type(v) == "string" and (v:find("Decay time:", 1, true) or v:find("Restorations made:", 1, true)) then return true end
  end
  return false
end

-- The gear pieces that an earlier pull stored as boons go out of the saved catalogue. Returns how many went.
function P.clean()
  local lib, n = M.history.boonLibrary, 0
  if type(lib) ~= "table" then return 0 end
  for name, rec in pairs(lib) do
    if type(rec) == "table" and isItem(rec.description, rec.quote, rec.baseDescription) then
      lib[name], n = nil, n + 1
    end
  end
  if n > 0 then
    M._boonLibGen = (M._boonLibGen or 0) + 1 -- the combo index reads the catalogue (015)
    if M._historySaveSoon then M._historySaveSoon() end
  end
  return n
end

-- One row of the list as a row of our catalogue, or nil.
-- `known`: every name of the list, so that a recipe with "Foo and Bar" in it splits right.
function P.row(b, known)
  if type(b) ~= "table" then return nil end
  local name = text(b.name, MAX_NAME)
  if not name or name:find("^%(ECHO%)") or isItem(b.description, b.quote) then return nil end
  local rarity = text(b.rarity, 20)
  local category = text(b.category, 20)
  -- Before `text` closes the gaps that mark a screen line glued to the front ("Combo Boon?:        Yes ...").
  local desc = M._splitGluedMeta(b.description)
  local r = {
    description = text(desc, MAX_TEXT), quote = text(b.quote, MAX_TEXT),
    rarity = rarity and RARITY[rarity:lower()] and rarity:lower() or nil,
    category = category and category:lower() ~= "unset" and category or nil,
    unlockedBy = text(b.unlocked_by, 300), maxEchoes = whole(b.num_echoes_possible, 0, 100),
    conflictsWith = names(b.conflicts_with),
    trackerClasses = names(b.classes_seen),
    trackerMin = whole(b.min_ripple, 0, 1000), trackerMax = whole(b.max_ripple, 0, 1000),
  }
  if r.unlockedBy then r.unlocksFrom = names(M._splitBoonList(r.unlockedBy, known)) end
  return name, r, type(b.created_at) == "string" and b.created_at or ""
end

-- Did we read the boon's whole text this season? Then what it does not name (a conflict, a recipe) is not there.
local function readByUs(rec, start) return (tonumber(rec.contemplatedAt) or 0) >= start end

-- Did we see this boon ourselves in season `S`, which began at `start`?
local function seenByUs(rec, S, start)
  return tonumber(rec.seenSeason) == S or readByUs(rec, start)
end

-- The list into the catalogue. Returns the counts: total, new, updated (a text, rarity or echo count of ours that was old),
-- filled (only empty fields).
function P.apply(list)
  local n = { total = 0, new = 0, updated = 0, filled = 0 }
  if type(list) ~= "table" then return n end
  local lib = M.history.boonLibrary or {}
  M.history.boonLibrary = lib
  local S, start = M.season(), 0
  -- The list is this season's: in a season set by hand it would give an old catalogue the new texts.
  if S ~= M.seasonByDate() then return n, "the season is set by hand (mnem season auto)." end
  for _, d in ipairs(M.seasonStarts()) do if d.season == S then start = d.at end end
  -- A row from before the season's start says nothing about it. The same form as the server's, so the strings compare.
  local since = os.date("!%Y-%m-%dT%H:%M:%S", start)
  P.clean()
  local known = M._knownBoonNames()
  for _, b in ipairs(list) do
    local name = type(b) == "table" and text(b.name, MAX_NAME)
    if name then known[name] = true end
  end
  -- `_learnBoon` says each new or changed boon on its own row: right for one offer, not for a hundred at once.
  local say = M.echo
  M.echo = function() end
  local ok, err = pcall(function()
    for _, b in ipairs(list) do
      local name, r, created = P.row(b, known)
      if name then
        n.total = n.total + 1
        local rec = lib[name]
        if type(rec) ~= "table" then rec, lib[name] = nil, nil end -- a damaged record
        -- Apart from the merge: always the list's, and no field "filled" in the counts.
        local classes, low, high = r.trackerClasses, r.trackerMin, r.trackerMax
        r.trackerClasses, r.trackerMin, r.trackerMax = nil, nil, nil
        if rec and readByUs(rec, start) then r.conflictsWith, r.unlockedBy, r.unlocksFrom = nil, nil, nil end
        -- A 1 is also what a client sends for "Can echo: Yes" with no number (002): a floor, never beside a count of ours.
        if r.maxEchoes == 1 and not (rec and rec.maxEchoes) then r.echoFloor = true end
        -- The day before a season the detector is ahead: only fill then, or an old boon would be NEW after the start.
        local newer = S >= M.detectSeason() and created >= since and r.description and not (rec and seenByUs(rec, S, start))
        local kind
        if newer then
          local function differs(a, c) return a ~= nil and c ~= nil and a ~= c end
          if not rec then
            kind = "new"
          elseif differs(rec.description, r.description) or differs(rec.rarity, r.rarity) or differs(rec.maxEchoes, r.maxEchoes ~= 1 and r.maxEchoes or nil) then
            kind = "updated"
          end
          local seen = rec and rec.seenSeason or nil
          local own = rec and (rec.gameText or rec.contemplatedAt or rec.comboChecked)
          rec = M._learnBoon(name, r.description, r.rarity, r.maxEchoes,
            { unlockedBy = r.unlockedBy, unlocksFrom = r.unlocksFrom, echoFloor = r.maxEchoes == 1 or nil })
          rec.seenSeason, rec.trackerText = seen, true
          -- We had only the seed's text: the list's text is no base either. Our first own text is (007, SEED ONLY), else a wrong
          -- text of the list would mark the boon CHANGED.
          if not own and rec.newSeason ~= S then
            rec.gameText, rec.baseSeason, rec.baseDescription, rec.baseRarity, rec.baseUnlockedBy = nil, nil, nil, nil, nil
            rec.baseMaxEchoes, rec.baseUnlocksFrom, rec.changedSeason = nil, nil, nil
          end
        end
        local added, filled = M._boonDbMerge({ [name] = r })
        if not kind then kind = added > 0 and "new" or filled > 0 and "filled" or nil end
        if kind then n[kind] = n[kind] + 1 end
        rec = lib[name]
        rec.trackerClasses, rec.trackerMin, rec.trackerMax = classes, low, high
      end
    end
  end)
  M.echo = say
  M._boonLibGen = (M._boonLibGen or 0) + 1 -- the combo index reads the catalogue (015)
  if not ok then return n, err end
  return n
end

function P.start(byHand)
  local s = state()
  local now = os.time()
  if s.at and now - s.at < ANSWER_WAIT then
    if byHand then M.echo("The tracker's boon list is already on its way.") end
    return false
  end
  s.at, s.byHand = now, byHand and true or nil
  getHTTP(url(), {})
  return true
end

-- With reporting on only: a player who has no business with the tracker does not call it.
function P.auto()
  if not M._auto() then return false end
  if os.time() - (tonumber(M.history.trackerPullAt) or 0) < EVERY then return false end
  return P.start(false)
end

local function failed(s, why)
  local byHand = s.byHand
  s.at, s.byHand = nil, nil
  if byHand then
    M.echo("<indian_red>The tracker's boon list was not read<reset>: " .. why)
  else
    M.decho("boon list not read: " .. why)
  end
end

function P.onDone(_, from, body)
  local s = state()
  if from ~= url() or not s.at then return end
  if type(body) ~= "string" or #body > MAX_BODY then return failed(s, "the answer is empty or too large.") end
  local ok, list = pcall(yajl.to_value, body)
  if not ok or type(list) ~= "table" or type(list[1]) ~= "table" then return failed(s, "the answer is no list of boons.") end
  local n, err = P.apply(list)
  if n.total == 0 or err then return failed(s, err and tostring(err) or "no boon in it could be used.") end
  local byHand = s.byHand
  s.at, s.byHand = nil, nil
  M.history.trackerPullAt = os.time()
  if M._historySave then M._historySave() end
  if byHand or n.new + n.updated + n.filled > 0 then
    M.echo("Boon catalogue from the run tracker (" .. n.total .. " boons): <green>" .. n.new .. "<reset> new, <cyan>" .. n.updated
      .. "<reset> brought up to date, <cyan>" .. n.filled .. "<reset> filled in. What you saw yourself this season is unchanged.")
  end
end

function P.onError(_, err, from)
  local s = state()
  if from ~= url() or not s.at then return end
  failed(s, tostring(err))
end

-- Session ids on ataxiaTemp, and the old ones go first: a reinstall must not answer twice.
do
  local s = state()
  for _, k in ipairs({ "hDone", "hErr", "hLoad", "hEnter" }) do
    if s[k] then pcall(killAnonymousEventHandler, s[k]) end
  end
  s.hDone = registerAnonymousEventHandler("sysGetHttpDone", function(...) M.pull.onDone(...) end)
  s.hErr = registerAnonymousEventHandler("sysGetHttpError", function(...) M.pull.onError(...) end)
  -- The clean asks nobody, so it runs with reporting off too.
  local function after(wait) return function() tempTimer(wait, function() M.pull.clean(); M.pull.auto() end) end end
  s.hLoad = registerAnonymousEventHandler("sysLoadEvent", after(LOAD_WAIT))
  s.hEnter = registerAnonymousEventHandler("mnemosyne entered", after(ENTER_WAIT))
end
