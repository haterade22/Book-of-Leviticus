--- test_auto_pick_2026_12_17.lua -- `mnem autopick` (mnemosyne/027): the advisor's RECOMMEND claimed by itself on a
--- boon screen, OFF by default.
---
--- The maintainer, 2026-12-17: "what is the command to have wades go on automatically (boon selection, etc?)", then
--- "build the autopick and keep it off by default".
---
--- Real code here: mnemosyne/001-004, 007, 010, 011, 014, 015, 021 and 027; the real offer capture fed the verbatim
--- rows of a live screen (kb/raw/live/boon_claim_refused_2026-12-03.txt, lines 18-25, ripple 10); the real BOON CLAIM
--- alias (002); the real answer triggers 077 (taken), 126 (refused) and 130 (a second pick); the cape's real kill
--- trigger 343. The advisor's own timers run as Mudlet runs them: the summary BOON_FILL_IDLE s after the screen,
--- autopick's decision one tick (tempTimer 0) after the summary.

local mock = require("mock_mudlet")
local L = dofile("src_new/tests/trigger_lib.lua")

local DIR = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local ALIAS = "src_new/aliases/levi_ataxia/for_levi/levi_062424/mnemosyne/002_Boon_Claim.lua"
local CAPE_TRIG = TRIG .. "343_Cape_Stack.lua"
local ANOTHER_TRIG = TRIG .. "mnemosyne/130_Claim_Another_Boon.lua"
-- The game's answers to BOON CLAIM, verbatim: kb/raw/live/boon_claim_refused_2026-12-03.txt (lines 9, 15, 27).
local YES, NO = "A fulgent eddy falls still.", "No such echo of power lingers for you to claim."
-- A second pick, verbatim: kb/raw/live/mnemosyne_resume_boons_list_2026-12-03.txt:171.
local ANOTHER = "Claim another boon."
-- The cape's kill line, verbatim: kb/raw/live/master_of_four_proc_2026-11-29.txt:18.
local KILL_LINE = "You feel a surge of energy course through your body as a sycophantic shoulder cape feeds upon the lifeforce of your fallen foe."

-- The live screen of ripple 10, read verbatim from the raw file (divider to divider).
local RAW_SCREEN = {}
do
  local n = 0
  for ln in io.lines("kb/raw/live/boon_claim_refused_2026-12-03.txt") do
    n = n + 1
    if n >= 18 and n <= 25 then RAW_SCREEN[#RAW_SCREEN + 1] = ln end
  end
end
local RAW_NAMES = { "(ECHO) Legacy", "Dulled Senses", "Iron Throat", "Restoration" }

local SAVED = {}
local function setGlobal(name, value)
  if SAVED[name] == nil then SAVED[name] = { v = _G[name] } end
  _G[name] = value
end

local clock = 10000
local rows = {}
setGlobal("getEpoch", function() return clock end)
setGlobal("yajl", { to_string = function() return "JSON" end, to_value = function() return {} end })
setGlobal("postHTTP", function() end)
setGlobal("getHTTP", function() end)
-- mnemBandRank = false: the advisor's score order, with no draw of the boon bands trial (014).
setGlobal("ataxia", { settings = { separator = ";", reporting = { enabled = false }, mnemBandRank = false } })
setGlobal("ataxiaBasher", { inMnemosyne = true })
setGlobal("ataxiaTemp", {})
setGlobal("ataxiaWades", nil)
setGlobal("ataxiaStones", nil)
setGlobal("ataxiaCape", nil)
setGlobal("ataxiaAutoPick", nil)
setGlobal("bashStats", {})
setGlobal("ataxiaEcho", function() end)
setGlobal("ataxia_saveSettings", function() end)
setGlobal("ataxia_decision", function(sys, action, why) rows[#rows + 1] = { sys = sys, action = action, why = why } end)
setGlobal("mnemDeathsDemise", false)
setGlobal("zgui", {})
setGlobal("gmcp", { Char = { Vitals = {}, Status = { class = "Magi" } } })
setGlobal("matches", nil)
setGlobal("line", nil)
for _, f in ipairs({ "selectString", "setBold", "fg", "deselect", "resetFormat", "enableTimer", "disableTimer" }) do
  setGlobal(f, function() end)
end
-- Mudlet's expandAlias runs the alias that takes the line: here, the real BOON CLAIM alias.
setGlobal("expandAlias", function(cmd)
  local arg = cmd:match("^[Bb][Oo][Oo][Nn] [Cc][Ll][Aa][Ii][Mm] (.+)$")
  if not arg then return send(cmd) end
  matches = { cmd, arg }
  dofile(ALIAS)
  matches = nil
end)
local realSave, realLoad = table.save, table.load
table.save, table.load = nil, nil

for _, f in ipairs({ "001_HTTP_Client.lua", "002_Reporter_API.lua", "003_Commands.lua", "004_Parsers.lua", "007_History.lua",
                     "010_Boon_Seed.lua", "011_Bonuses.lua", "014_Boon_Advisor.lua", "015_Boon_Combos.lua",
                     "021_Death_Cape.lua", "027_Auto_Pick.lua" }) do
  dofile(DIR .. f)
end
local M = ataxia.mnemosyne
local A = ataxiaAutoPick
M._historySave = function() end

local function copy(v)
  if type(v) ~= "table" then return v end
  local o = {}
  for k, x in pairs(v) do o[k] = copy(x) end
  return o
end
local LIB = copy(M.history.boonLibrary)

local function reset(settings)
  mock.sent_commands, mock.echoed_lines, mock.active_timers, mock.active_triggers = {}, {}, {}, {}
  rows = {}
  clock = 10000
  ataxiaTemp = {}
  bashStats = {}
  ataxia.settings = { separator = ";", reporting = { enabled = false }, mnemBandRank = false }
  for k, v in pairs(settings or {}) do ataxia.settings[k] = v end
  ataxiaBasher.inMnemosyne = true
  mnemDeathsDemise = false
  gmcp.Char.Vitals = {}
  M._capturing, M._captureForceFinish, M._lastAdvice, M._fillBusyAt = false, nil, nil, nil
  -- We hold Legacy: the screen offers its echo (the raw file's own note).
  M.history = { run = 300, claims = { { run = 300, ripple = 9, name = "Legacy", rarity = "rare", echoes = 1 } },
                offers = {}, affixes = {}, library = {}, boonLibrary = copy(LIB) }
  M.run = { active = true, ripple = 10, pendingMonsters = {}, lastOffered = {} }
  M._boonLibGen = (M._boonLibGen or 0) + 1
end

-- Fire the armed timers of one delay, in the order they were armed (the mock's fire_timers has no order).
local function fireDelay(d)
  local ids = {}
  for id, t in pairs(mock.active_timers) do if t.delay == d then ids[#ids + 1] = id end end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local t = mock.active_timers[id]
    mock.active_timers[id] = nil
    if t and type(t.callback) == "function" then t.callback() end
  end
  return #ids
end

-- The offer capture, fed rows as the game prints them, through the real 004 capture.
local function feed(rowsIn)
  M.onBoonsOffered()
  for _, ln in ipairs(rowsIn) do
    line = ln
    for _, t in pairs(mock.active_triggers) do
      if t.regex and t.pattern == "^.*$" and type(t.callback) == "function" then t.callback() end
    end
  end
  line = nil
end

-- A screen modelled on the raw rows ("Name:   description"), with the seed's descriptions, for screens of which
-- kb/raw holds only the names.
local function seedRows(names)
  local out = { "--------------------------------------------------------------------------------" }
  for _, n in ipairs(names) do
    local base = n:gsub("^%(ECHO%) ", "")
    out[#out + 1] = n .. ":   " .. ((M.BOON_SEED[base] and M.BOON_SEED[base].description) or "A boon.")
  end
  out[#out + 1] = "--------------------------------------------------------------------------------"
  return out
end

-- The advisor's summary (BOON_FILL_IDLE s after the screen), then autopick's tick. The offered boons count as
-- contemplated, so the summary prints at once rather than after a contemplate chain (that path ends in the same
-- M.offerSummary: test_mnemosyne.lua, "only the offered boons we miss data of").
local function advise()
  for _, n in ipairs(M.run.lastOffered or {}) do
    local b = M._baseBoonName(n)
    M.history.boonLibrary[b] = M.history.boonLibrary[b] or {}
    M.history.boonLibrary[b].contemplatedAt = M.history.boonLibrary[b].contemplatedAt or (M.seasonStarts()[#M.seasonStarts()].at + 1)
  end
  fireDelay(M.BOON_FILL_IDLE)
  fireDelay(0)
end

local function fireRow(path, row)
  local caps = L.captures(L.patterns(path), row)
  if not caps then error("the row did not match " .. path .. ": " .. row) end
  matches, line = caps, row
  dofile(path)
  matches, line = nil, nil
end

-- The game's answer through the real trigger 077 or 126 (077's pattern is plain words: a plain find is its test).
local function game(text)
  local fired = 0
  for _, f in ipairs({ "077_Boon_Claim_Confirmed.lua", "126_Boon_Claim_Refused.lua" }) do
    local p = L.patterns(TRIG .. "mnemosyne/" .. f)[1]
    local hit
    if p.pat:sub(1, 1) == "^" then hit = L.matches(p.pat, p.type, text)
    else hit = text:find(p.pat, 1, true) ~= nil end
    if hit then
      fired = fired + 1
      matches, line = { text }, text
      dofile(TRIG .. "mnemosyne/" .. f)
      matches, line = nil, nil
    end
  end
  if fired ~= 1 then error("the answer '" .. text .. "' fired " .. fired .. " triggers") end
end

local function claimsSent()
  local out = {}
  for _, c in ipairs(mock.sent_commands) do
    if type(c) == "string" and c:lower():find("^boon claim ") then out[#out + 1] = c end
  end
  return out
end

local function printed()
  return (table.concat(mock.echoed_lines, "\n"):gsub("<[%w_:, ]+>", ""))
end

local function count(text)
  local n = 0
  for _, l in ipairs(mock.echoed_lines) do
    if (l:gsub("<[%w_:, ]+>", "")):find(text, 1, true) then n = n + 1 end
  end
  return n
end

local function rowWith(text)
  for _, r in ipairs(rows) do
    if r.sys == "autopick" and (tostring(r.action) .. " " .. tostring(r.why)):find(text, 1, true) then return r end
  end
  return nil
end

-- Run `fn`, then put back every global that it created or changed.
local function keepGlobals(fn)
  local before = {}
  for k, v in pairs(_G) do before[k] = v end
  local ok, err = pcall(fn)
  for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
  for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
  if not ok then error(err, 0) end
end

-- =====================================================================================
describe("the raw screen is the live one", function()
  it("reads the four options of ripple 10 from kb/raw through the real capture", function()
    reset()
    expect(#RAW_SCREEN).toBe(8)
    feed(RAW_SCREEN)
    expect(table.concat(M.run.lastOffered, ",")).toBe(table.concat(RAW_NAMES, ","))
  end)
end)

describe("OFF by default", function()
  it("an install or a save with no setting claims nothing, and says nothing", function()
    keepGlobals(function()
      reset()
      expect(ataxia.settings.mnemAutoPick).toBeNil()
      expect(A.on()).toBe(false)
      feed(RAW_SCREEN)
      advise()
      expect(M._lastAdvice and M._lastAdvice.recommend ~= nil).toBeTrue() -- the advisor did run
      expect(#claimsSent()).toBe(0)
      expect(printed():find("autopick", 1, true)).toBeNil()
      -- A claim by hand while autopick is off writes no decision row (the review LOW of 2026-12-17). Break-back: the row unguarded.
      expandAlias("boon claim " .. M._lastAdvice.recommend, false)
      expect(rowWith("")).toBeNil()
    end)
  end)

  it("a saved false claims nothing", function()
    keepGlobals(function()
      reset({ mnemAutoPick = false })
      feed(RAW_SCREEN)
      advise()
      expect(#claimsSent()).toBe(0)
    end)
  end)
end)

describe("ON: one claim of the RECOMMEND, stamped on the game's answer", function()
  it("sends exactly one BOON CLAIM of the advisor's RECOMMEND, after its block, with one line why", function()
    keepGlobals(function()
      reset({ mnemAutoPick = true })
      feed(RAW_SCREEN)
      advise()
      local rec = M._lastAdvice.recommend
      expect(type(rec)).toBe("string")
      local sent = claimsSent()
      expect(#sent).toBe(1)
      expect(sent[1]:lower()).toBe(("boon claim " .. rec):lower())
      expect(count("AUTOPICK: claims " .. rec)).toBe(1)
      -- After the advisor's own RECOMMEND line.
      local recAt, pickAt
      for i, l in ipairs(mock.echoed_lines) do
        local plain = l:gsub("<[%w_:, ]+>", "")
        if not recAt and plain:find("RECOMMEND " .. rec, 1, true) then recAt = i end
        if plain:find("AUTOPICK: claims", 1, true) then pickAt = i end
      end
      expect(recAt ~= nil and pickAt ~= nil and recAt < pickAt).toBeTrue()
      expect(rowWith("boon claim " .. rec) ~= nil).toBeTrue()
      -- Not claimed until the game says so.
      expect(ataxiaTemp.autoPick.claims).toBe(0)
      expect(ataxiaTemp.autoPick.screen.state).toBe("sent")
      game(YES)
      expect(ataxiaTemp.autoPick.claims).toBe(1)
      expect(ataxiaTemp.autoPick.screen.state).toBe("claimed")
      expect(rowWith("claimed " .. rec .. ": the game confirmed it") ~= nil).toBeTrue()
    end)
  end)

  it("never a second claim for one screen: a decision again or a re-print sends nothing", function()
    keepGlobals(function()
      reset({ mnemAutoPick = true })
      feed(RAW_SCREEN)
      advise()
      expect(#claimsSent()).toBe(1)
      A.decide("again")
      feed(RAW_SCREEN)          -- the same screen printed again: no new summary, no new claim
      advise()
      A.onAdvice(M.run.lastOffered, nil, M._lastAdvice.ranked)
      fireDelay(0)
      expect(#claimsSent()).toBe(1)
    end)
  end)

  it("a second screen gets its own claim", function()
    keepGlobals(function()
      reset({ mnemAutoPick = true })
      feed(RAW_SCREEN)
      advise()
      game(YES)
      fireRow(TRIG .. "mnemosyne/" .. "016_Run_Pause.lua", "You whisper to the Mnemosyne and beseech that it grow still for a time.")
      -- The screen of ripple 9 in the same file (names only there): Creville's Legacy, Desperation, Legacy, Restoration.
      M.run.active, M.run.ripple = true, 11
      ataxiaTemp.mnemOfferChain = nil
      feed(seedRows({ "Creville's Legacy", "Desperation", "Iron Throat", "Restoration" }))
      advise()
      local sent = claimsSent()
      expect(#sent).toBe(2)
      expect(sent[2]:lower()).toBe(("boon claim " .. M._lastAdvice.recommend):lower())
      expect(ataxiaTemp.autoPick.screens).toBe(2)
    end)
  end)

  it("a second pick of the same screen (Claim another boon.) gets one more claim, of the options left", function()
    keepGlobals(function()
      reset({ mnemAutoPick = true })
      feed(RAW_SCREEN)
      advise()
      local first = M._lastAdvice.recommend
      game(YES)
      fireRow(ANOTHER_TRIG, ANOTHER)
      fireDelay(0)
      local sent = claimsSent()
      expect(#sent).toBe(2)
      expect(sent[2]:lower() ~= sent[1]:lower()).toBeTrue()
      expect(sent[2]:lower()).toBe(("boon claim " .. M._lastAdvice.recommend):lower())
      expect(M._lastAdvice.recommend ~= first).toBeTrue()
      game(YES)
      expect(ataxiaTemp.autoPick.claims).toBe(2)
    end)
  end)
end)

describe("a refusal ends it on that screen", function()
  it("the refusal line says so once; nothing is sent again", function()
    keepGlobals(function()
      reset({ mnemAutoPick = true })
      feed(RAW_SCREEN)
      advise()
      game(NO)
      expect(ataxiaTemp.autoPick.screen.state).toBe("refused")
      expect(count("the game refused the claim of")).toBe(1)
      A.decide("again")
      A.decide("again")
      for _ = 1, 3 do clock = clock + 6; fireDelay(A.RECHECK); fireDelay(0) end
      expect(#claimsSent()).toBe(1)
      expect(ataxiaTemp.autoPick.claims).toBe(0)
    end)
  end)
end)

describe("it waits, with one line", function()
  it("no clean RECOMMEND: every option blocked by its own text (Meathead, Boulder)", function()
    keepGlobals(function()
      reset({ mnemAutoPick = true })
      feed(seedRows({ "Meathead", "Boulder" }))
      advise()
      expect(#claimsSent()).toBe(0)
      expect(count("autopick waits: no clean RECOMMEND")).toBe(1)
      expect(rowWith("waits (the advisor): no clean RECOMMEND") ~= nil).toBeTrue()
    end)
  end)

  it("a fight is on: waits, then claims once the hits stop", function()
    keepGlobals(function()
      reset({ mnemAutoPick = true })
      feed(RAW_SCREEN)
      bashStats.lastIncomingAt = clock + M.BOON_FILL_IDLE - 1  -- a hit one second before the summary
      clock = clock + M.BOON_FILL_IDLE
      advise()
      expect(#claimsSent()).toBe(0)
      expect(count("autopick waits: a fight is on")).toBe(1)
      clock = clock + 1
      fireDelay(A.RECHECK)                 -- 2 s after the hit: still waits, and says nothing new
      expect(#claimsSent()).toBe(0)
      expect(count("autopick waits: a fight is on")).toBe(1)
      clock = clock + A.RECHECK
      fireDelay(A.RECHECK)
      expect(#claimsSent()).toBe(1)
    end)
  end)

  it("a claim by hand before the advice: autopick leaves the screen", function()
    keepGlobals(function()
      reset({ mnemAutoPick = true })
      feed(RAW_SCREEN)
      matches = { "boon claim iron throat", "iron throat" }
      dofile(ALIAS)
      matches = nil
      advise()
      expect(#claimsSent()).toBe(1)
      expect(claimsSent()[1]:lower()).toBe("boon claim iron throat")
      expect(count("autopick waits: a claim was already sent for this screen")).toBe(1)
    end)
  end)

  it("a tie: two options with the same score in today's order", function()
    keepGlobals(function()
      reset({ mnemAutoPick = true })
      feed({ "--------------------------------------------------------------------------------",
             "Twin Alpha:                   Gain 25% resistance to asphyxiation damage.",
             "Twin Beta:                    Gain 25% resistance to asphyxiation damage.",
             "--------------------------------------------------------------------------------" })
      advise()
      expect(#claimsSent()).toBe(0)
      expect(count("autopick waits: the advisor is not sure -- a tie")).toBe(1)
    end)
  end)

  it("no description of the RECOMMEND", function()
    local why = A.unsure({ name = "Novel", desc = nil, parts = {} }, nil, false)
    expect(why).toBe("no description of Novel: its score is partly a guess")
    expect(A.unsure({ name = "Restoration", restore = true, parts = {} }, nil, false)).toBeNil()
  end)

  it("mnem advise (by hand, after the screen) never claims", function()
    keepGlobals(function()
      reset()
      feed(RAW_SCREEN)
      advise()                                -- ranked while off: nothing sent
      ataxia.settings.mnemAutoPick = true     -- on, with no decision of its own
      A.onAdvice(M.run.lastOffered, { noRecord = true }, M._lastAdvice.ranked)
      fireDelay(0)
      expect(#claimsSent()).toBe(0)
    end)
  end)
end)

-- v4.7.857: until then the cape's timer owned the screen, and each screen with a stack waited about 3 minutes.
describe("a cape stack (the real 021): a clean RECOMMEND goes at once, the cape's pick is the backstop", function()
  local plain = it
  local function it(name, fn) plain(name, function() keepGlobals(fn) end) end
  -- 20 kills through the real trigger 343, then `quiet` s with none.
  local function stack(quiet)
    gmcp.Char.Vitals = { hp = "10000", maxhp = "10000" }
    raiseEvent("gmcp.Char.Vitals")
    for i = 1, 20 do
      clock = clock + 2
      gmcp.Char.Vitals = { hp = tostring(10000 + i * 100), maxhp = tostring(10000 + i * 100) }
      raiseEvent("gmcp.Char.Vitals")
      fireRow(CAPE_TRIG, L.wrap(KILL_LINE, 120)[1])
    end
    clock = clock + (quiet or 0)
  end
  local function capeTimer() local id = ataxiaTemp.cape.timer; return id and mock.active_timers[id], id end
  local function fireCape(after)
    local t, id = capeTimer()
    mock.active_timers[id] = nil
    clock = clock + (after or t.delay)
    t.callback()
  end
  local function sentOf(text)
    local n = 0
    for _, c in ipairs(mock.sent_commands) do if c == text then n = n + 1 end end
    return n
  end
  local WEAK = { "Hidden Gem", "Deliquesce", "Singed Flesh", "Restoration" }
  local function weak(left)
    feed(seedRows(WEAK))
    fireRow(TRIG .. "mnemosyne/094_Boon_Rerolls_Left.lua",
      string.format("BOON REROLL to discard these options and see new ones (%d remaining).", left))
  end

  it("one claim, of the RECOMMEND, on autopick's tick; the cape's timer is dead", function()
    reset({ mnemAutoPick = true }); stack(); feed(RAW_SCREEN)
    local t, id = capeTimer()
    expect(t.delay > 100).toBeTrue()                      -- the cape's own claim is minutes away
    advise()
    expect(#claimsSent()).toBe(1)
    expect(claimsSent()[1]:lower()).toBe(("boon claim " .. M._lastAdvice.recommend):lower())
    expect(count("AUTOPICK: claims")).toBe(1); expect(count("autopick waits")).toBe(0)
    expect(ataxiaTemp.cape.timer).toBeNil(); expect(mock.active_timers[id]).toBeNil()
    clock = clock + 200; ataxiaCape.plan("the timer"); fireDelay(A.RECHECK) -- before the answer
    expect(#claimsSent()).toBe(1)
    game(YES)
    clock = clock + 200; ataxiaCape.plan("the timer"); fireDelay(A.RECHECK) -- and after it
    expect(#claimsSent()).toBe(1); expect(ataxiaTemp.autoPick.claims).toBe(1)
  end)

  it("a kill line that comes after our claim arms no cape timer", function()
    reset({ mnemAutoPick = true }); stack(); feed(RAW_SCREEN); advise()
    fireRow(CAPE_TRIG, L.wrap(KILL_LINE, 120)[1])
    expect(ataxiaTemp.cape.timer).toBeNil(); expect(#claimsSent()).toBe(1)
  end)

  it("the second pick of a boss screen: the cape arms again, autopick claims first, and the timer dies", function()
    reset({ mnemAutoPick = true }); stack(); feed(RAW_SCREEN); advise(); game(YES)
    fireRow(ANOTHER_TRIG, ANOTHER)
    expect(capeTimer() ~= nil).toBeTrue()
    fireDelay(0)
    expect(#claimsSent()).toBe(2); expect(claimsSent()[2] ~= claimsSent()[1]).toBeTrue()
    expect(ataxiaTemp.cape.timer).toBeNil()
    game(YES)
    expect(ataxiaTemp.autoPick.claims).toBe(2); expect(ataxiaTemp.cape.screen.open).toBe(false)
  end)

  -- Each screen that autopick leaves: one line, the cape's timer stays, and the cape claims at its own time.
  local TIE = { "--------------------------------------------------------------------------------",
                "Twin Alpha:                   Gain 25% resistance to asphyxiation damage.",
                "Twin Beta:                    Gain 25% resistance to asphyxiation damage.",
                "--------------------------------------------------------------------------------" }
  it("a tie: autopick waits and the cape claims", function()
    reset({ mnemAutoPick = true }); stack(); feed(TIE); advise()
    expect(#claimsSent()).toBe(0); expect(count("autopick waits: the advisor is not sure -- a tie")).toBe(1)
    expect(capeTimer() ~= nil).toBeTrue()
    fireCape()
    expect(#claimsSent()).toBe(1); expect(count("CAPE PICK: claims Twin")).toBe(1)
    expect(ataxiaTemp.autoPick.screen.state).toBe("other")
    fireDelay(A.RECHECK); A.decide("again")
    expect(#claimsSent()).toBe(1)
  end)

  it("a harm, no ranking, an option that is not on the screen: the cape's timer stays", function()
    for _, spoil in ipairs({ function(sc) sc.ranked[1].flags = { "pointless beside the cape" } end,
                             function(sc) sc.ranked = nil end,
                             function(sc) sc.names = { "Some Other Boon" } end }) do
      reset(); stack(); feed(RAW_SCREEN); advise()
      ataxia.settings.mnemAutoPick = true
      local _, id = capeTimer()
      spoil(ataxiaTemp.autoPick.screen)
      expect(A.decide("test")).toBe(false)
      expect(#claimsSent()).toBe(0)
      expect(ataxiaTemp.cape.timer).toBe(id); expect(mock.active_timers[id] ~= nil).toBeTrue()
    end
  end)

  it("every option blocked: autopick waits, and the cape decides at its own time", function()
    reset({ mnemAutoPick = true }); stack(); feed(seedRows({ "Meathead", "Boulder" })); advise()
    expect(#claimsSent()).toBe(0); expect(count("autopick waits: no clean RECOMMEND")).toBe(1)
    expect(capeTimer() ~= nil).toBeTrue()
    fireCape()
    expect(#claimsSent()).toBe(0); expect(count("CAPE PICK: no claim")).toBe(1) -- its own refusal, as before
  end)

  it("a fight: autopick looks again and claims when it is over; the cape's timer waits meanwhile", function()
    reset({ mnemAutoPick = true }); stack(); feed(RAW_SCREEN)
    bashStats.lastIncomingAt = clock - 1; advise()
    expect(#claimsSent()).toBe(0); expect(capeTimer() ~= nil).toBeTrue()
    clock = clock + A.FIGHT_QUIET + 1; fireDelay(A.RECHECK)
    expect(#claimsSent()).toBe(1); expect(ataxiaTemp.cape.timer).toBeNil()
  end)

  it("the game refuses our claim: autopick sends nothing more, and the cape arms again for the open screen", function()
    reset({ mnemAutoPick = true }); stack(); feed(RAW_SCREEN); advise(); game(NO)
    expect(ataxiaTemp.autoPick.screen.state).toBe("refused")
    expect(capeTimer() ~= nil).toBeTrue()
    A.decide("again"); fireDelay(A.RECHECK)
    expect(#claimsSent()).toBe(1)
    fireCape()
    expect(#claimsSent()).toBe(2); expect(count("CAPE PICK: claims")).toBe(1)
    A.decide("again")
    expect(#claimsSent()).toBe(2)
  end)

  it("a weak set with time on the cape goes back, and the new set is claimed at once", function()
    reset({ mnemAutoPick = true }); stack(); weak(1); advise()
    expect(sentOf("boon reroll")).toBe(1); expect(#claimsSent()).toBe(0)
    feed(seedRows({ "Verdant Scales", "Hidden Gem", "Restoration" })); advise()
    expect(claimsSent()[1]).toBe("boon claim Verdant Scales"); expect(#claimsSent()).toBe(1)
    expect(ataxiaTemp.cape.timer).toBeNil()
  end)

  it("the stack ends soon: no reroll, the claim goes at once", function()
    reset({ mnemAutoPick = true }); stack(ataxiaCape.TOLD_RESET - 30); weak(1); advise()
    expect(sentOf("boon reroll")).toBe(0); expect(#claimsSent()).toBe(1)
    expect(count("AUTOPICK: claims")).toBe(1); expect(ataxiaTemp.cape.timer).toBeNil()
  end)

  it("the cape claims while a reroll waits for its set: no second claim when the wait ends", function()
    reset({ mnemAutoPick = true }); stack(); weak(1); advise()
    expect(ataxiaTemp.autoPick.screen.state).toBe("rerolling")
    fireCape()
    expect(#claimsSent()).toBe(1)
    fireDelay(A.REROLL_WAIT); fireDelay(0)
    expect(#claimsSent()).toBe(1); expect(ataxiaTemp.autoPick.screen.state).toBe("other")
  end)

  -- Break-back: without the line in A.decide the claim goes in the moment in which the alarm asks for WADE STILL.
  it("a red alarm with a stack: the player keeps the time for WADE STILL, and the cape claims later; without a stack it claims at once", function()
    local realWatch = ataxiaCureWatch
    for _, alarm in ipairs({ function() ataxiaTemp.foodTrouble = { hornEmpty = 1 } end,
                             function() ataxiaCureWatch = { facts = function() return { { fluid = "mending", n = 0 } } end, banner = function() end } end }) do
      reset({ mnemAutoPick = true }); alarm(); stack(); feed(RAW_SCREEN); advise()
      expect(#claimsSent()).toBe(0); expect(count("autopick waits: the red alarm")).toBe(1)
      fireDelay(A.RECHECK); expect(#claimsSent()).toBe(0); expect(count("autopick waits: the red alarm")).toBe(1)
      fireCape()
      expect(#claimsSent()).toBe(1); expect(count("CAPE PICK: claims")).toBe(1)
      reset({ mnemAutoPick = true }); alarm(); feed(RAW_SCREEN); advise()
      expect(#claimsSent()).toBe(1)
      ataxiaTemp.foodTrouble, ataxiaCureWatch = nil, realWatch
    end
    reset({ mnemAutoPick = true }) -- a cure that is only low is no red alarm
    ataxiaCureWatch = { facts = function() return { { fluid = "health", n = 50 } } end, banner = function() end }
    stack(); feed(RAW_SCREEN); advise()
    ataxiaCureWatch = realWatch
    expect(#claimsSent()).toBe(1)
  end)

  it("autopick off: the cape's timer alone, and its claim at its own time", function()
    reset(); stack(); feed(RAW_SCREEN)
    local t, id = capeTimer(); local delay = t.delay
    advise()
    expect(#claimsSent()).toBe(0); expect(printed():lower():find("autopick", 1, true)).toBeNil()
    expect(ataxiaTemp.cape.timer).toBe(id); expect(t.delay).toBe(delay)
    expect(delay).toBe(ataxiaCape.TOLD_RESET - ataxiaCape.MARGIN)
    fireCape()
    expect(#claimsSent()).toBe(1); expect(count("CAPE PICK: claims")).toBe(1)
  end)

  it("Death's Demise held: the cape arms nothing, and autopick claims as on any screen", function()
    reset({ mnemAutoPick = true }); mnemDeathsDemise = true; stack(); feed(RAW_SCREEN)
    expect(ataxiaTemp.cape.timer).toBeNil()
    advise()
    expect(#claimsSent()).toBe(1); expect(count("AUTOPICK: claims")).toBe(1)
  end)
end)

describe("a boon reroll for a weak set (v4.7.832)", function()
  local plain = it
  local function it(name, fn) plain(name, function() keepGlobals(fn) end) end
  local WEAK = { "Hidden Gem", "Deliquesce", "Singed Flesh", "Restoration" }
  local GOOD = { "Verdant Scales", "Hidden Gem", "Restoration" }
  local FOOT = "BOON REROLL to discard these options and see new ones (%d remaining)."
  local function screen(names, left)
    feed(seedRows(names))
    if left then fireRow(TRIG .. "mnemosyne/094_Boon_Rerolls_Left.lua", string.format(FOOT, left)) end
  end
  local function rerolls()
    local n = 0
    for _, c in ipairs(mock.sent_commands) do if c == "boon reroll" then n = n + 1 end end
    return n
  end
  local function exact(file, text) -- 170 and 171: the exact whole line
    local pt = L.patterns(TRIG .. "mnemosyne/" .. file)[1]
    expect(pt.type).toBe(3); expect(pt.pat).toBe(text)
    dofile(TRIG .. "mnemosyne/" .. file)
  end

  it("a weak set goes back, once, and the new set is claimed from", function()
    reset({ mnemAutoPick = true })
    screen(WEAK, 1); advise()
    expect(rerolls()).toBe(1); expect(#claimsSent()).toBe(0)
    expect(printed()).toContain("AUTOPICK: boon reroll -- the best is only")
    A.decide("again"); expect(rerolls()).toBe(1)
    screen(GOOD); advise()
    expect(rerolls()).toBe(1); expect(claimsSent()[1]).toBe("boon claim Verdant Scales")
  end)

  it("no reroll left, a good set, or autopick off: no BOON REROLL", function()
    reset({ mnemAutoPick = true }); screen(WEAK); advise()
    expect(rerolls()).toBe(0); expect(#claimsSent()).toBe(1)
    reset({ mnemAutoPick = true }); screen(GOOD, 3); advise()
    expect(rerolls()).toBe(0); expect(#claimsSent()).toBe(1)
    reset(); screen(WEAK, 2); advise()
    expect(rerolls()).toBe(0); expect(#claimsSent()).toBe(0)
    expect(printed()).toContain("BOON REROLL is worth it")
  end)

  it("the game says none is left, or no new set comes: the set that stands is claimed from", function()
    reset({ mnemAutoPick = true }); screen(WEAK, 1); advise()
    exact("170_Boon_Reroll_Refused.lua", "You have no boon rerolls remaining.")
    expect(#claimsSent()).toBe(1); expect(rerolls()).toBe(1); expect(M.run.rerolls).toBe(0)
    reset({ mnemAutoPick = true }); screen(WEAK, 1); advise()
    fireDelay(A.REROLL_WAIT)
    expect(#claimsSent()).toBe(1); expect(rerolls()).toBe(1)
  end)

  it("a boss screen: the good one is claimed, then the weak rest goes back, and the new set is the last pick", function()
    reset({ mnemAutoPick = true })
    screen({ "Verdant Scales", "Hidden Gem", "Deliquesce", "Restoration" }, 1); advise()
    expect(claimsSent()[1]).toBe("boon claim Verdant Scales"); expect(rerolls()).toBe(0)
    game(YES)
    fireRow(ANOTHER_TRIG, ANOTHER); fireDelay(0)
    expect(rerolls()).toBe(1); expect(#claimsSent()).toBe(1)
    screen({ "Azure Scales", "Singed Flesh", "Restoration" })
    expect(M.offerPicks()).toBe(1); expect(A.st().screen.pick).toBe(2)
    advise()
    expect(claimsSent()[2]).toBe("boon claim Azure Scales")
    M.onGo()
    expect(ataxiaTemp.mnemLastPick).toBeNil()
  end)

  -- The review of 2026-12-23: the state of a boss screen's second pick lived on, and the next ripple's screen read as "the last pick".
  local MIDDLE = { "Ascetic", "Hidden Gem", "Restoration" } -- band 2: the last reroll waits
  it("after a boss screen with both picks claimed the next screen is a new one: the last reroll stays", function()
    for _, go in ipairs({ true, false }) do
      reset({ mnemAutoPick = true })
      screen({ "Verdant Scales", "Azure Scales", "Hidden Gem", "Restoration" }, 1); advise()
      game(YES); fireRow(ANOTHER_TRIG, ANOTHER); fireDelay(0)
      expect(#claimsSent()).toBe(2); game(YES)
      if go then M.onGo() end
      screen(MIDDLE, 1); advise()
      expect(ataxiaTemp.mnemLastPick).toBeNil()
      expect(rerolls()).toBe(0); expect(claimsSent()[3]).toBe("boon claim Ascetic")
    end
  end)
  it("the climb ends with a pick open: the next climb starts clean", function()
    reset({ mnemAutoPick = true }); ataxiaTemp.mnemLastPick, ataxiaTemp.mnemBoonPair = true, { secondOpen = true }
    M.onRunEnd()
    expect(ataxiaTemp.mnemLastPick).toBeNil(); expect(ataxiaTemp.mnemBoonPair).toBeNil()
    -- A still that ran out: the start line comes, and no end was seen.
    ataxiaTemp.mnemLastPick, ataxiaTemp.mnemBoonPair = true, { secondOpen = true }
    M.onRunStart()
    expect(ataxiaTemp.mnemLastPick).toBeNil(); expect(ataxiaTemp.mnemBoonPair).toBeNil()
  end)
  it("a look while a reroll waits keeps its timer; off and on again decides the set that stands", function()
    reset({ mnemAutoPick = true }); screen(WEAK, 1); advise()
    A.command("on"); expect(#claimsSent()).toBe(0)
    fireDelay(A.REROLL_WAIT); expect(#claimsSent()).toBe(1)
    reset({ mnemAutoPick = true }); screen(WEAK, 1); advise()
    A.command("off"); A.command("on")
    expect(#claimsSent()).toBe(1); expect(rerolls()).toBe(1)
  end)
  it("an option whose rarity was not read keeps the set", function()
    reset({ mnemAutoPick = true }); screen(WEAK, 3)
    local real = M.scoreBoon
    M.scoreBoon = function(n, ...) local r = real(n, ...); if n == "Singed Flesh" then r.rec = setmetatable({ rarity = false }, { __index = r.rec }) end return r end
    local ok, err = pcall(advise)
    M.scoreBoon = real
    if not ok then error(err, 0) end
    expect(rerolls()).toBe(0); expect(#claimsSent()).toBe(1)
  end)

  it("in a fight nothing goes back; the gain line counts to three", function()
    reset({ mnemAutoPick = true }); bashStats.lastIncomingAt = clock - 1
    screen(WEAK, 1); advise()
    expect(rerolls()).toBe(0); expect(#claimsSent()).toBe(0)
    clock = clock + A.FIGHT_QUIET + 1; fireDelay(A.RECHECK)
    expect(rerolls()).toBe(1)
    M.run.rerolls = nil; exact("171_Boon_Reroll_Gained.lua", "A fresh eddy of possibility coalesces - you have gained a boon reroll.")
    expect(M.run.rerolls).toBeNil()
    M.run.rerolls = 2
    for _ = 1, 2 do exact("171_Boon_Reroll_Gained.lua", "A fresh eddy of possibility coalesces - you have gained a boon reroll.") end
    expect(M.run.rerolls).toBe(3)
  end)
end)

describe("the command, status and help", function()
  it("mnem autopick on|off saves only what is typed; bare shows the status", function()
    keepGlobals(function()
      reset()
      M.command("autopick")
      expect(ataxia.settings.mnemAutoPick).toBeNil()
      expect(printed():find("autopick: off", 1, true) ~= nil).toBeTrue()
      M.command("autopick on")
      expect(ataxia.settings.mnemAutoPick).toBe(true)
      M.command("autopick off")
      expect(ataxia.settings.mnemAutoPick).toBe(false)
    end)
  end)

  it("on at an open, ranked screen decides at once", function()
    keepGlobals(function()
      reset()
      feed(RAW_SCREEN)
      advise()
      expect(#claimsSent()).toBe(0)
      M.command("autopick on")
      expect(#claimsSent()).toBe(1)
    end)
  end)

  it("mnem status and mnem help name it", function()
    keepGlobals(function()
      reset()
      M.status()
      M.help()
      local p = printed()
      expect(p:find("Autopick:", 1, true) ~= nil).toBeTrue()
      expect(p:find("mnem autopick [on|off]", 1, true) ~= nil).toBeTrue()
    end)
  end)
end)

-- =====================================================================================
-- Gaps found by breaking 027 on purpose (2026-12-18): each case below failed to catch at least one break of the code.
describe("the advisor is not sure: what counts as a tie (A.unsure)", function()
  local function opt(t) t.parts = t.parts or {}; t.desc = t.desc or "A boon."; return t end
  it("bands: the same band and inner points is a tie; another band, another inner or the pair's inner is not", function()
    local a = opt({ name = "A", band = 3, inner = 10 })
    expect(A.unsure(a, opt({ name = "B", band = 3, inner = 10 }), true) ~= nil).toBeTrue()
    expect(A.unsure(a, opt({ name = "B", band = 2, inner = 10 }), true)).toBeNil()
    expect(A.unsure(a, opt({ name = "B", band = 3, inner = 9 }), true)).toBeNil()
    -- the pair's inner points (a combo) outrank the plain ones on both sides
    local p = opt({ name = "P", band = 3, inner = 10, pairInner = 12 })
    expect(A.unsure(p, opt({ name = "B", band = 3, inner = 10 }), true)).toBeNil()
    expect(A.unsure(p, opt({ name = "B", band = 3, inner = 5, pairInner = 12 }), true) ~= nil).toBeTrue()
  end)
  it("a blocked or a redundant second option makes no tie", function()
    local a = opt({ name = "A", band = 3, inner = 10, score = 50 })
    expect(A.unsure(a, opt({ name = "B", band = 3, inner = 10, blocked = "conflict" }), true)).toBeNil()
    expect(A.unsure(a, opt({ name = "B", band = 3, inner = 10, redundant = "held" }), true)).toBeNil()
    expect(A.unsure(a, opt({ name = "B", score = 50, blocked = "conflict" }), false)).toBeNil()
  end)
  it("today's sort: the same score is a tie unless exactly one of the two is anchored (top tier)", function()
    local a, b = opt({ name = "A", score = 50 }), opt({ name = "B", score = 50 })
    expect(A.unsure(a, b, false) ~= nil).toBeTrue()
    expect(A.unsure(a, opt({ name = "B", score = 49 }), false)).toBeNil()
    expect(A.unsure(opt({ name = "A", score = 50, topTier = true }), b, false)).toBeNil()
    local viaPart = opt({ name = "A", score = 50, parts = { { pts = 5, why = "top tier: legendary" } } })
    expect(A.unsure(viaPart, b, false)).toBeNil()
    expect(A.unsure(viaPart, opt({ name = "B", score = 50, topTier = true }), false) ~= nil).toBeTrue()
  end)
end)

describe("autopick never claims when a rule says wait (the gaps of 2026-12-18)", function()
  -- A ranked, open screen with autopick off; the case turns it on and decides itself.
  local function openScreen()
    reset()
    feed(RAW_SCREEN)
    advise()
    expect(#claimsSent()).toBe(0)
    ataxia.settings.mnemAutoPick = true
    return ataxiaTemp.autoPick.screen
  end

  it("a permanent harm in the RECOMMEND: waits and says so", function()
    keepGlobals(function()
      local sc = openScreen()
      sc.ranked[1].flags = { "pointless beside the cape" }
      local ok, why = A.decide("test")
      expect(ok).toBe(false)
      expect(why:find("permanent harm", 1, true) ~= nil).toBeTrue()
      expect(#claimsSent()).toBe(0)
    end)
  end)

  it("the RECOMMEND is not an option of the open screen: waits", function()
    keepGlobals(function()
      local sc = openScreen()
      sc.names = { "Some Other Boon" }
      local ok, why = A.decide("test")
      expect(ok).toBe(false)
      expect(why:find("is not an option of the open screen", 1, true) ~= nil).toBeTrue()
      expect(#claimsSent()).toBe(0)
    end)
  end)

  it("not in the tower, or switched off before the tick: nothing is sent", function()
    keepGlobals(function()
      openScreen()
      ataxiaBasher.inMnemosyne = false
      local ok, why = A.decide("test")
      expect(ok).toBe(false)
      expect(why).toBe("not in the tower")
      ataxiaBasher.inMnemosyne = true
      ataxia.settings.mnemAutoPick = false
      ok, why = A.decide("test")
      expect(ok).toBe(false)
      expect(why).toBe("autopick is off")
      expect(#claimsSent()).toBe(0)
    end)
  end)

  it("the advice of another screen decides nothing", function()
    keepGlobals(function()
      local sc = openScreen()
      local r1, r2 = A.onAdvice({ "Not", "This", "Screen" }, nil, sc.ranked)
      expect(r1).toBeNil()
      expect(r2).toBe("advice for another screen")
      fireDelay(0)
      expect(#claimsSent()).toBe(0)
    end)
  end)

  it("leaving the tower closes the screen: no claim on it later", function()
    keepGlobals(function()
      openScreen()
      A.screenGone("left the tower")
      local ok, why = A.decide("test")
      expect(ok).toBe(false)
      expect(why).toBe("no boon screen is open")
      expect(#claimsSent()).toBe(0)
    end)
  end)

  it("an empty offer opens no screen", function()
    keepGlobals(function()
      reset({ mnemAutoPick = true })
      expect(A.onScreen({})).toBeNil()
      expect(ataxiaTemp.autoPick == nil or ataxiaTemp.autoPick.screens == 0).toBeTrue()
    end)
  end)
end)

describe("autopick: whose claim and whose refusal (the gaps of 2026-12-18)", function()
  it("a second pick is allowed only on a claimed screen, and its row says 'of the options left'", function()
    keepGlobals(function()
      reset({ mnemAutoPick = true })
      feed(RAW_SCREEN)
      advise()
      -- the screen is sent, not claimed: a second-pick advice is refused
      local r1, r2 = A.onAdvice(M.run.lastOffered, { secondPick = true }, M._lastAdvice.ranked)
      expect(r1).toBeNil()
      expect(r2).toBe("a second pick with no claimed screen")
      game(YES)
      fireRow(ANOTHER_TRIG, ANOTHER)
      fireDelay(0)
      expect(#claimsSent()).toBe(2)
      expect(ataxiaTemp.autoPick.screen.pick).toBe(2)
      expect(rowWith("of the options left") ~= nil).toBeTrue()
    end)
  end)

  it("a claim by hand that the game confirms is not counted as ours", function()
    keepGlobals(function()
      reset({ mnemAutoPick = true })
      feed(RAW_SCREEN)
      matches = { "boon claim iron throat", "iron throat" }
      dofile(ALIAS)
      matches = nil
      game(YES)
      expect(ataxiaTemp.autoPick.claims).toBe(0)
      expect(rowWith("the game confirmed it")).toBeNil()
    end)
  end)

  it("the refusal of a boon that is not ours changes nothing; a refusal of a claim by hand changes nothing", function()
    keepGlobals(function()
      reset({ mnemAutoPick = true })
      feed(RAW_SCREEN)
      advise()
      expect(ataxiaTemp.autoPick.screen.auto ~= nil).toBeTrue()
      A.onClaimRefused("Some Other Boon")
      expect(ataxiaTemp.autoPick.screen.state).toBe("sent")
      -- a hand claim (state other) that the game refuses, with a boon name in the text
      reset({ mnemAutoPick = true })
      feed(RAW_SCREEN)
      matches = { "boon claim iron throat", "iron throat" }
      dofile(ALIAS)
      matches = nil
      ataxiaTemp.autoPick.screen.auto = "Iron Throat"
      A.onClaimRefused("Iron Throat")
      expect(ataxiaTemp.autoPick.screen.state).toBe("other")
    end)
  end)

  it("`mnem autopick on` is saved", function()
    keepGlobals(function()
      reset()
      local saves = 0
      local old = ataxia_saveSettings
      ataxia_saveSettings = function() saves = saves + 1 end
      local ok, err = pcall(M.command, "autopick on")
      ataxia_saveSettings = old
      if not ok then error(err, 0) end
      expect(saves).toBe(1)
    end)
  end)
end)

-- Teardown: every replaced global back, whatever failed above.
pcall(function()
  table.save, table.load = realSave, realLoad
  for name, s in pairs(SAVED) do _G[name] = s.v end
end)
