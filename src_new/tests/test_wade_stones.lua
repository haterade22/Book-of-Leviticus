--- test_wade_stones.lua -- the wade stones (mnemosyne/022): WADE SKIP at the right screen, by itself.
---
--- The maintainer, 2026-12-14: "On our first ripple we should also try and wade skip a wade stone of lessers to
--- get death's demise ... We get to use one wade stone of legend ... keep ongoing and automatic." The game's
--- rules: kb/raw/live/wade_stones_2026-12-14.txt (HELP 14.12); the plan and its numbers: kb/mechanics/wade-stones.md.
---
--- Real code: mnemosyne/001-004, 007, 010, 014, 015, 022; the real triggers 077 (claim taken), 130 (a second
--- pick), 142 (the `ii stone` row) and highlighting/059 (the cast line); the real offer screen capture.

local mock = require("mock_mudlet")
local L = dofile("src_new/tests/trigger_lib.lua")

local DIR = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local ROW_TRIG = TRIG .. "mnemosyne/142_Wade_Stone_Row.lua"
local CAST_TRIG = TRIG .. "highlighting/059_Wade_Stone_Tailored.lua"
local ANOTHER_TRIG = TRIG .. "mnemosyne/130_Claim_Another_Boon.lua"
local YES_TRIG = TRIG .. "mnemosyne/077_Boon_Claim_Confirmed.lua"
-- `ii stone`, verbatim: kb/raw/live/wade_stones_2026-12-14.txt:4-9.
local II_ROWS = {
  "   stone607604         a wade stone of Classes",
  "   stone394236         a wade stone of Classes",
  "   stone394430         a wade stone of Classes",
  "   stone472109         a wade stone of Classes",
  "   stone264203         a wade stone of Legend",
  "   stone472201         a wade stone of Lessers",
}
-- A MEMSHOP LIST row (same file, :15): not a stone we hold.
local SHOP_ROW = "97    a wade stone of Offence                  30"
-- The cast line, verbatim from the capture of 2026-09-01 quoted in trigger highlighting/059.
local CAST = "You cast the wade stone across the river Mnemosyne, each skip across the ephemeral waters elliciting soft "
  .. "ripples as you sense that your next boon offering shall be tailored to Legendary Boons."
local YES, ANOTHER = "A fulgent eddy falls still.", "Claim another boon."

local SAVED = {}
local function setGlobal(name, value)
  if SAVED[name] == nil then SAVED[name] = { v = _G[name] } end
  _G[name] = value
end

local clock = 10000
local rows = {}
setGlobal("getEpoch", function() return clock end)
-- The mock's own send: an earlier file in the suite can leave `send` replaced (the runner's LEAK list).
setGlobal("send", mock.send)
setGlobal("yajl", { to_string = function() return "JSON" end, to_value = function() return {} end })
setGlobal("postHTTP", function() end)
setGlobal("getHTTP", function() end)
setGlobal("ataxia", { settings = { separator = ";", reporting = { enabled = false }, mnemBandRank = false } })
setGlobal("ataxiaBasher", { inMnemosyne = true })
setGlobal("ataxiaTemp", {})
setGlobal("ataxiaWades", nil)
setGlobal("ataxiaCape", nil)
setGlobal("ataxiaStones", nil)
setGlobal("resetBashingStats", nil)
setGlobal("ataxiaEcho", function() end)
setGlobal("ataxia_saveSettings", function() end)
setGlobal("ataxia_decision", function(sys, action, why) rows[#rows + 1] = { sys = sys, action = action, why = why } end)
setGlobal("zgui", {})
setGlobal("gmcp", { Char = { Vitals = {}, Status = { class = "Serpent" } } })
setGlobal("matches", nil)
setGlobal("line", nil)
for _, f in ipairs({ "selectString", "setBold", "fg", "deselect", "resetFormat", "enableTimer", "disableTimer" }) do
  setGlobal(f, function() end)
end
local realSave, realLoad = table.save, table.load
table.save, table.load = nil, nil

for _, f in ipairs({ "001_HTTP_Client.lua", "002_Reporter_API.lua", "003_Commands.lua", "004_Parsers.lua", "007_History.lua",
                     "010_Boon_Seed.lua", "014_Boon_Advisor.lua", "015_Boon_Combos.lua", "022_Wade_Stones.lua" }) do
  dofile(DIR .. f)
end
local M = ataxia.mnemosyne
local St = ataxiaStones
M._historySave = function() end
M._historySaveSoon = function() end

local RIPPLE_TRIG = TRIG .. "mnemosyne/002_Ripple_Level.lua"
local isMaint = true
local escapeOwns, lava = false, false

local function reset()
  mock.sent_commands, mock.echoed_lines, mock.active_timers, mock.active_triggers = {}, {}, {}, {}
  rows = {}
  clock = 10000
  ataxiaTemp = {}
  ataxia.settings.wadeStones = nil
  ataxia.vitals = { bleed = 0 }
  isMaint, escapeOwns, lava = true, false, false
  ataxiaBasher.inMnemosyne = true
  gmcp.Char.Status.class = "Serpent"
  M._capturing, M._captureForceFinish, M._lastAdvice = false, nil, nil
  M.history = { run = 300, claims = {}, offers = {}, affixes = {}, library = {}, boonLibrary = {} }
  M.run = { active = true, ripple = 0, pendingMonsters = {}, lastOffered = {} }
end
setGlobal("ataxia_isMaintainer", function() return isMaint end)
setGlobal("ataxia_escapeOwnsEq", function() if escapeOwns then return true, "escape mode: an escape is leaving the room" end return false end)
M.roomLava = function() return lava end -- 008's, not loaded here

local function fireRow(path, row)
  local caps = L.captures(L.patterns(path), row)
  if not caps then error("the row did not match " .. path .. ": " .. row) end
  matches, line = caps, row
  dofile(path)
  matches, line = nil, nil
end

local function stockRows() for _, r in ipairs(II_ROWS) do fireRow(ROW_TRIG, r) end end
-- "You wade N ripples deep into the tides of memory:" through the real trigger 002 (kb/raw/live/gowade_session_2026-12-02.txt:271).
local function rippleLine(n) fireRow(RIPPLE_TRIG, "You wade " .. n .. " ripples deep into the tides of memory:") end

-- The real offer screen: the capture, fed the screen's rows.
local function screen(names)
  M.onBoonsOffered()
  local feed = { "----------------------------------------" }
  for _, n in ipairs(names) do feed[#feed + 1] = n .. ":   A boon." end
  feed[#feed + 1] = "BOON CLAIM <boon name> to pick one of the options."
  for _, ln in ipairs(feed) do
    line = ln
    for _, t in pairs(mock.active_triggers) do
      if t.regex and t.pattern == "^.*$" and type(t.callback) == "function" then t.callback() end
    end
  end
  line = nil
end

-- 077's pattern is an unanchored regex of plain words, which trigger_lib does not take: a plain find is the same test.
local function claimed()
  local p = L.patterns(YES_TRIG)[1]
  if not YES:find(p.pat, 1, true) then error("077 does not match the claim line") end
  matches, line = { YES }, YES
  dofile(YES_TRIG)
  matches, line = nil, nil
end
local function another() fireRow(ANOTHER_TRIG, ANOTHER) end

local function fire(key)
  local id = ataxiaTemp.wadeStones and ataxiaTemp.wadeStones[key]
  local t = id and mock.active_timers[id]
  if not t then return false end
  mock.active_timers[id] = nil
  t.callback()
  return true
end

-- A row of the cast line through trigger 059 (its first pattern is plain text; the second, unanchored, is not
-- taken by trigger_lib, so the row is fed as Mudlet would hand it over).
local function cast(text)
  matches, line = { text }, text
  dofile(CAST_TRIG)
  matches, line = nil, nil
end

local function sent(prefix)
  local out = {}
  for _, c in ipairs(mock.sent_commands) do
    if type(c) == "string" and c:lower():find("^" .. prefix) then out[#out + 1] = c end
  end
  return out
end

local function stoneRow(text)
  for _, r in ipairs(rows) do
    if r.sys == "stones" and (tostring(r.action) .. " " .. tostring(r.why)):find(text, 1, true) then return r end
  end
  return nil
end

-- A wave: GO!, then its own WADE STATUS.
local function wave(n, boss)
  M.onGo()
  rippleLine(n)
  if boss then M.run.boss = boss end
end

-- A fresh run up to the claim of its starter screen, the stock and the ripple read: the first safe moment.
local function toFirstSafeMoment()
  reset()
  M.onRunStart()
  M.run.active = true
  screen({ "Sinuosity", "Flayer", "The Human Spirit", "Restoration" })
  rippleLine(1)                  -- the screen's own WADE STATUS
  claimed()
  fire("settleTimer")            -- -> `ii stone`
  stockRows()
  fire("stockTimer")             -- -> the decision
end

-- After a claim: the settle, the stock (already read) and the decision.
local function afterClaim()
  claimed()
  fire("settleTimer")
  fire("stockTimer")
end

local function ctx(t)
  t.uses, t.fails, t.held = t.uses or {}, t.fails or {}, t.held or {}
  t.stock = t.stock or { Lessers = 1, Legend = 1, Classes = 4 }
  t.class = t.class or "serpent"
  return t
end

-- =====================================================================================
describe("the stock: `ii stone` rows", function()
  it("reads the maintainer's six rows verbatim through trigger 142", function()
    reset()
    stockRows()
    expect(St.count("Classes")).toBe(4)
    expect(St.count("Legend")).toBe(1)
    expect(St.count("Lessers")).toBe(1)
    expect(ataxiaTemp.wadeStones.stock.ids.Lessers[1]).toBe("stone472201")
    stockRows()                                -- the same rows again: no double count
    expect(St.count("Classes")).toBe(4)
  end)
  it("a MEMSHOP LIST row is not a stone we hold", function()
    expect(L.anyMatches(L.patterns(ROW_TRIG), SHOP_ROW)).toBeFalse()
  end)
end)

describe("the plan (St.plan)", function()
  it("Lessers first, on the first screen we can tailor", function()
    expect((St.plan(ctx({ U = 1 })))).toBe("Lessers")
  end)
  it("not beside Gravedigger", function()
    local kind, _, _, skips = St.plan(ctx({ U = 1, held = { Gravedigger = true } }))
    expect(kind).toBe("Classes")
    expect(skips[1][1]).toBe("Lessers")
  end)
  it("Classes up to the class's number, then nothing until ripple 10", function()
    expect((St.plan(ctx({ U = 2, uses = { Lessers = 1 } })))).toBe("Classes")
    expect((St.plan(ctx({ U = 4, uses = { Lessers = 1, Classes = 2 } })))).toBe("Classes")
    expect((St.plan(ctx({ U = 6, uses = { Lessers = 1, Classes = 3 } })))).toBeNil()
    expect((St.plan(ctx({ U = 9, uses = { Lessers = 1, Classes = 3 } })))).toBeNil()
  end)
  it("a thin or unmeasured class pool gets one Classes stone", function()
    expect(St.classUses("serpent")).toBe(3)
    expect(St.classUses("apostate")).toBe(1)
    expect((St.plan(ctx({ U = 3, class = "apostate", uses = { Lessers = 1, Classes = 1 } })))).toBeNil()
  end)
  it("Legend on the first non-boss screen from ripple 10: ripple 11", function()
    local u = { Lessers = 1, Classes = 3 }
    expect((St.plan(ctx({ U = 9, uses = u })))).toBeNil()
    expect((St.plan(ctx({ U = 10, uses = u })))).toBeNil()          -- a boss floor
    expect((St.plan(ctx({ U = 11, uses = u })))).toBe("Legend")
    expect((St.plan(ctx({ U = 12, uses = { Lessers = 1, Classes = 3, Legend = 1 } })))).toBeNil()
  end)
  it("never toward a boss floor, never with a tailoring pending, never with the ripple unknown", function()
    local kind, why = St.plan(ctx({ U = 5 }))
    expect(kind).toBeNil()
    expect(why:find("boss floor", 1, true) ~= nil).toBeTrue()
    kind, why = St.plan(ctx({ U = 2, pending = { kind = "Lessers" } }))
    expect(kind).toBeNil()
    expect(why:find("pending", 1, true) ~= nil).toBeTrue()
    expect((St.plan(ctx({ U = nil })))).toBeNil()
  end)
  -- v4.7.784, the maintainer 2026-12-21: a first Death's Demise before ripple 15 or not at all.
  it("Lessers: not from ripple 15 on without a Death's Demise; for an echo it still goes", function()
    expect((St.plan(ctx({ U = 14 })))).toBe("Lessers")
    local kind, _, _, skips = St.plan(ctx({ U = 16 }))
    expect(kind).toBe("Legend")
    expect(skips[1][2]:find("only before ripple 15", 1, true) ~= nil).toBeTrue()
    expect((St.plan(ctx({ U = 16, held = { ["Death's Demise"] = true } })))).toBe("Lessers")
  end)
  it("each limit holds: Lessers once, Legend once, Classes three times", function()
    expect((St.plan(ctx({ U = 11, uses = { Lessers = 1, Legend = 1, Classes = 3 } })))).toBeNil()
    expect((St.plan(ctx({ U = 1, uses = { Lessers = 1 } })))).toBe("Classes")
  end)
  -- v4.7.840: kb/mechanics/wade-stones.md, "Which stones, and until when".
  it("Defence on the other screens up to ripple 19, after the stones with a limit", function()
    local all = { Lessers = 1, Legend = 1, Classes = 3 }
    local stock = { Lessers = 1, Legend = 1, Classes = 4, Defence = 9, Offence = 5, Utility = 5 }
    local got = {}
    for u = 1, 22 do got[u] = St.plan(ctx({ U = u, uses = all, stock = stock })) or "-" end
    expect(table.concat(got, " ")).toBe("Defence Defence Defence Defence - Defence Defence Defence Defence - "
      .. "Defence Defence Defence Defence - Defence Defence Defence Defence - - -")
    expect((St.plan(ctx({ U = 2, uses = { Lessers = 1 }, stock = stock })))).toBe("Classes")
    expect((St.plan(ctx({ U = 11, uses = { Lessers = 1, Classes = 3 }, stock = stock })))).toBe("Legend")
    local kind, _, short = St.plan(ctx({ U = 6, uses = all }))          -- none held: said, never bought
    expect(kind).toBeNil()
    expect(short[1]).toBe("Defence")
    expect(St.perWade("Defence", "serpent")).toBe(11)
    expect(St.perWade("Defence", "apostate")).toBe(13)
    expect(St.perWade("Classes", "serpent")).toBe(3)
  end)
  it("a Serpent's Classes stones stop when Toxicologist is held; another class's do not", function()
    local u, stock = { Lessers = 1, Classes = 1 }, { Classes = 3, Defence = 2 }
    local kind, _, _, skips = St.plan(ctx({ U = 3, uses = u, stock = stock, held = { Toxicologist = true } }))
    expect(kind).toBe("Defence")
    expect(skips[#skips][2]:find("Toxicologist is held", 1, true) ~= nil).toBeTrue()
    expect((St.plan(ctx({ U = 3, uses = u, stock = stock })))).toBe("Classes")
    expect((St.plan(ctx({ U = 3, uses = u, stock = stock, class = "runewarden", held = { Toxicologist = true } })))).toBe("Classes")
  end)
  it("a kind with no stone is short, not bought", function()
    local kind, _, short = St.plan(ctx({ U = 1, stock = { Classes = 2 } }))
    expect(kind).toBe("Classes")
    expect(short[1]).toBe("Lessers")
  end)
end)

describe("who: the maintainer by default, every other player by choice", function()
  it("the maintainer: on with the setting unset", function()
    reset()
    expect(St.on()).toBeTrue()
    expect(ataxia.settings.wadeStones.on).toBeNil()   -- the default is not written into the save
  end)
  it("another player: off, told once at a boon screen, and on after `mnem stones on`", function()
    reset()
    isMaint = false
    expect(St.on()).toBeFalse()
    M.onRunStart()
    screen({ "Sinuosity", "Restoration" })
    rippleLine(1)
    claimed()
    fire("settleTimer")
    expect(#sent("ii stone")).toBe(0)
    expect(#sent("wade skip")).toBe(0)
    local said = table.concat(mock.echoed_lines, "\n")
    local _, told = said:gsub("mnem stones on", "")
    expect(told).toBe(1)
    screen({ "Flayer", "Restoration" })                -- a second screen: no second line
    _, told = table.concat(mock.echoed_lines, "\n"):gsub("mnem stones on", "")
    expect(told).toBe(1)
    St.command("on")
    expect(St.on()).toBeTrue()
  end)
  it("another player with `mnem stones on`: the stones go out", function()
    reset()
    isMaint = false
    St.command("on")
    M.onRunStart()
    screen({ "Sinuosity", "Restoration" })
    rippleLine(1)
    claimed()
    fire("settleTimer")
    stockRows()
    fire("stockTimer")
    expect(sent("wade skip")[1]).toBe("wade skip stone472201")
  end)
end)

describe("the send moment", function()
  it("after the starter screen's claim: reads the stock, then WADE SKIP the Lessers stone", function()
    toFirstSafeMoment()
    expect(sent("ii stone")[1]).toBe("ii stone")
    expect(sent("wade skip")[1]).toBe("wade skip stone472201")
    expect(stoneRow("WADE SKIP stone472201 (Lessers)") ~= nil).toBeTrue()
  end)
  it("with no ripple line after the screen, asks WADE STATUS and decides on its answer", function()
    reset()
    M.onRunStart()
    screen({ "Sinuosity", "Restoration" })
    claimed()
    fire("settleTimer")
    expect(sent("wade status")[1] ~= nil).toBeTrue()
    stockRows()
    rippleLine(1)
    fire("stockTimer")
    expect(sent("wade skip")[1]).toBe("wade skip stone472201")
  end)
  it("not while the screen is open: a second pick keeps it open", function()
    reset()
    M.onRunStart()
    screen({ "Sinuosity", "Flayer", "Restoration" })
    rippleLine(1)
    claimed()
    another()
    fire("settleTimer")
    expect(#sent("ii stone")).toBe(0)
    expect(#sent("wade skip")).toBe(0)
  end)
  it("a claim line with no screen open does nothing", function()
    reset()
    claimed()
    expect(fire("settleTimer")).toBeFalse()
  end)
  it("not in a wave: GO! closes the window", function()
    reset()
    M.onRunStart()
    screen({ "Sinuosity", "Restoration" })
    rippleLine(1)
    claimed()
    M.onGo()
    expect(fire("settleTimer")).toBeFalse()      -- GO! killed it
    local ok, why = St.consider("test")
    expect(ok).toBeFalse()
    expect(why:find("wave", 1, true) ~= nil).toBeTrue()
  end)
  it("in the reload gap (run.active false, the climb open) as in the run; with no climb it says so", function()
    toFirstSafeMoment()
    ataxiaTemp.wadeStones.sent = nil
    M.run.active = false
    local _, why = St.consider("test")
    expect(tostring(why):find("no run is tracked", 1, true)).toBeNil()
    M.history.climb = nil
    _, why = St.consider("test")
    expect(why).toBe("no run is tracked")
  end)
  it("not in a paused climb, and not with the setting off", function()
    toFirstSafeMoment()
    mock.sent_commands = {}
    ataxiaTemp.wadeStones.sent = nil
    M.run.paused = true
    local ok, why = St.consider("test")
    expect(ok).toBeFalse()
    expect(why:find("paused", 1, true) ~= nil).toBeTrue()
    M.run.paused = nil
    St.command("off")
    ok, why = St.consider("test")
    expect(ok).toBeFalse()
    expect(why:find("off", 1, true) ~= nil).toBeTrue()
    expect(#sent("wade skip")).toBe(0)
  end)
  it("not while an escape owns the next command, in lava or bleeding", function()
    for _, case in ipairs({ "escape", "lava", "bleed" }) do
      reset()
      M.onRunStart()
      screen({ "Sinuosity", "Restoration" })
      rippleLine(1)
      stockRows()
      ataxiaTemp.wadeStones.stale = nil
      if case == "escape" then escapeOwns = true elseif case == "lava" then lava = true else ataxia.vitals.bleed = 120 end
      afterClaim()
      expect(#sent("wade skip")).toBe(0)
      expect(stoneRow(case == "escape" and "an escape owns" or (case == "lava" and "lava" or "bleeding")) ~= nil).toBeTrue()
    end
  end)
end)

describe("bleeding under the game's clot line", function()
  it("60 bleeding holds no stone when the explorer's bar is 100 (Clot at: 100 bleeding)", function()
    reset()
    M._bleedBars = function() return 100, 20, 100 end
    local okS, errS = pcall(function()
      M.onRunStart()
      screen({ "Sinuosity", "Restoration" })
      rippleLine(1)
      stockRows()
      ataxiaTemp.wadeStones.stale = nil
      ataxia.vitals.bleed = 60
      afterClaim()
      expect(#sent("wade skip")).toBe(1)
    end)
    M._bleedBars = nil
    if not okS then error(errS, 0) end
  end)
end)

describe("a bleeding does not cost the stone (review 2026-12-15)", function()
  local function bleedingClaim(bleed)
    reset()
    M.onRunStart()
    screen({ "Sinuosity", "Restoration" })
    rippleLine(1)
    stockRows()
    ataxiaTemp.wadeStones.stale = nil
    ataxia.vitals.bleed = bleed
    afterClaim()
    expect(#sent("wade skip")).toBe(0)
  end

  it("the first screen after a login: the clot line is asked, and the second look 1.5 s later casts", function()
    local bar, asks = 30, 0
    M._bleedBars = function() return bar end
    M._bleedAskLine = function() asks = asks + 1; return true end
    local okS, errS = pcall(function()
      bleedingClaim(60)
      expect(asks).toBe(1)
      bar = 100                                   -- the answer: Clot at: 100 bleeding
      mock.fire_timers()
      expect(#sent("wade skip")).toBe(1)
    end)
    M._bleedBars, M._bleedAskLine = nil, nil
    if not okS then error(errS, 0) end
  end)

  it("over the bar: one more look only, and none after GO!", function()
    bleedingClaim(400)
    mock.fire_timers(); mock.fire_timers()
    ataxia.vitals.bleed = 0
    mock.fire_timers()
    expect(#sent("wade skip")).toBe(0)
    bleedingClaim(400)
    ataxia.vitals.bleed = 0
    St.onGo()
    mock.fire_timers()
    expect(#sent("wade skip")).toBe(0)
  end)
end)

describe("the ripple is the game's, not a counter", function()
  it("a reroll on ripple 9's screen: the game says 10 (a boss floor), so nothing goes out", function()
    toFirstSafeMoment()
    cast(CAST)
    local r = M.history.stones
    r.pending, r.uses.Classes = nil, 3             -- Lessers spent, Classes spent: Legend is all that is left
    mock.sent_commands = {}
    wave(9)
    screen({ "Flayer", "Sinuosity", "Restoration" })
    rippleLine(10)                                 -- the screen's own WADE STATUS
    screen({ "Kinslayer", "Stout", "Restoration" }) -- BOON REROLL
    rippleLine(10)                                 -- ...and its WADE STATUS (reporting on sends it again)
    afterClaim()
    expect(St.upcoming()).toBe(10)
    expect(#sent("wade skip")).toBe(0)
  end)
  it("a reroll of a boss screen keeps the pending tailoring", function()
    toFirstSafeMoment()
    cast(CAST)
    wave(5, "the wizard Hycanthus")
    screen({ "Darkwalker", "Ogre's Speed", "Crimson Scales", "Restoration" })
    expect(M.history.stones.pending ~= nil).toBeTrue()
    rippleLine(6)
    screen({ "Momentum", "Bloodquell", "Vigorous", "Restoration" }) -- BOON REROLL
    expect(M.history.stones.pending ~= nil).toBeTrue()
    claimed()
    wave(6)
    screen({ "Strength of Lessers", "Resilience of Lessers", "Death's Demise" })
    expect(M.history.stones.pending).toBeNil()
    expect(M.history.stones.last.offered:find("Death's Demise", 1, true) ~= nil).toBeTrue()
  end)
  it("a screen after a wave with no ripple line yet: asks, never the number from before the wave", function()
    toFirstSafeMoment()
    cast(CAST)
    mock.sent_commands = {}
    wave(1)
    screen({ "Strength of Lessers", "Resilience of Lessers", "Death's Demise" })
    claimed()
    fire("settleTimer")
    expect(#sent("wade skip")).toBe(0)
    expect(sent("wade status")[1] ~= nil).toBeTrue()
    rippleLine(2)
    fire("stockTimer")
    expect(sent("wade skip")[1]).toBe("wade skip stone607604")
  end)
  it("a paused climb resumed at its screen: the next ripple is the game's", function()
    reset()
    M.history.climb = { run = 300, ripple = 19, paused = true }
    M.run.paused = true
    M.onRunStart()
    screen({ "Hot Springs", "Azure Scales", "Restoration" })
    rippleLine(19)                                 -- "You wade 19 ripples deep" after the resume's screen
    expect(St.upcoming()).toBe(19)
  end)
  it("a pause that ran out: the resume's screen, then ripple 1 of a new climb -- Lessers, never Legend", function()
    reset()
    M.history.climb = { run = 300, ripple = 15, paused = true }
    M.run.paused = true
    M.onRunStart()
    M.run.ripple = 15
    screen({ "Sinuosity", "Restoration" })
    rippleLine(1)                                  -- the game: a new climb
    expect(St.upcoming()).toBe(1)
    claimed()
    fire("settleTimer")
    stockRows()
    fire("stockTimer")
    expect(sent("wade skip")[1]).toBe("wade skip stone472201")
  end)
end)

describe("the cast line, the pending tailoring, the boss screen", function()
  it("counts the stone on the game's line and drops it from the stock", function()
    toFirstSafeMoment()
    cast(CAST)
    expect(M.history.stones.uses.Lessers).toBe(1)
    expect(M.history.stones.pending.kind).toBe("Lessers")
    expect(St.count("Lessers")).toBe(0)
  end)
  it("a wrapped cast counts once: the second row only names the pool", function()
    toFirstSafeMoment()
    local rows2 = L.wrap(CAST, 120)
    for _, r in ipairs(rows2) do cast(r) end
    expect(M.history.stones.uses.Lessers).toBe(1)
  end)
  it("a 'tailored to <X> Boons' line alone never counts (WADE STATUS, a refusal, a re-read)", function()
    toFirstSafeMoment()
    cast("Your next boon offering shall be tailored to Starter Boons.")
    expect(M.history.stones.uses.Lessers).toBeNil()
    expect(M.history.stones.pending).toBeNil()
    cast(CAST)
    clock = clock + 20
    cast("Your next boon offering shall be tailored to Legendary Boons.")
    expect(M.history.stones.uses.Lessers).toBe(1)
    expect(M.history.stones.uses.Legend).toBeNil()
  end)
  it("one at a time: nothing goes out while one is pending", function()
    toFirstSafeMoment()
    cast(CAST)
    mock.sent_commands = {}
    ataxiaTemp.wadeStones.nextRipple = 2
    local ok, why = St.consider("test")
    expect(ok).toBeFalse()
    expect(why:find("pending", 1, true) ~= nil).toBeTrue()
    expect(#sent("wade skip")).toBe(0)
  end)
  it("no answer: not counted, tried at most twice a run, and the stock is read again", function()
    toFirstSafeMoment()
    fire("confirmTimer")
    expect(M.history.stones.uses.Lessers).toBeNil()
    expect(M.history.stones.fails.Lessers).toBe(1)
    expect(ataxiaTemp.wadeStones.stale).toBeTrue()
    expect((St.plan(ctx({ U = 2, fails = { Lessers = 2 } })))).toBe("Classes")
  end)
  it("a cast by hand counts toward the limits too, and the stock is read again", function()
    reset()
    cast(CAST)
    expect(M.history.stones.uses.Legend).toBe(1)
    expect(ataxiaTemp.wadeStones.stale).toBeTrue()
  end)
  it("the run's counts are on the run history: a new run number starts again", function()
    toFirstSafeMoment()
    cast(CAST)
    expect(St.rec().uses.Lessers).toBe(1)
    M.history.run = M.history.run + 1
    expect(St.rec().uses.Lessers).toBeNil()
  end)
  it("a reload after the starter screen's cast (reporting off) keeps the count and the pending tailoring", function()
    toFirstSafeMoment()
    M.history.climb = nil                           -- no ripple line reached the climb record before the cast
    cast(CAST)
    local run = M.history.run
    M.run = { ripple = 0, pendingMonsters = {}, lastOffered = {} } -- _clearStaleRun: active is gone
    ataxiaTemp = {}
    M.onGo()
    rippleLine(1)                                   -- GO!'s WADE STATUS after the reload
    expect(M.history.run).toBe(run)
    expect(St.rec().uses.Lessers).toBe(1)
    expect(St.rec().pending.kind).toBe("Lessers")
  end)
end)

describe("never a buy", function()
  it("a kind that is out says MEMSHOP BUY once a run, and nothing is sent to the shop", function()
    reset()
    M.onRunStart()
    screen({ "Sinuosity", "Restoration" })
    rippleLine(1)
    claimed()
    fire("settleTimer")
    fireRow(ROW_TRIG, II_ROWS[1])              -- one Classes stone only
    fire("stockTimer")
    local said = table.concat(mock.echoed_lines, "\n")
    expect(said:find("MEMSHOP BUY 102", 1, true) ~= nil).toBeTrue()
    expect(said:find("75 threads; a wade uses about 1)", 1, true) ~= nil).toBeTrue()
    expect(sent("wade skip")[1]).toBe("wade skip stone607604")
    expect(#sent("memshop")).toBe(0)
    expect(M.history.stones.warned.Lessers).toBeTrue()
  end)
end)

-- Teardown: every replaced global back, whatever failed above.
pcall(function()
  table.save, table.load = realSave, realLoad
  for name, s in pairs(SAVED) do _G[name] = s.v end
end)
