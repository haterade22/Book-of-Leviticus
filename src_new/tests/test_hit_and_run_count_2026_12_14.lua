-- test_hit_and_run_count_2026_12_14.lua -- the count rule of the hit and run (mnemosyne/009,
-- S._hitRunCountHard, S._countTank; the setting in mnemosyne/003).
--
-- The maintainer, 2026-12-14, a Serpent in the tower: "implement a system that detects how many denizens
-- are in the room, and tries a hit and run tactic instead of tanking all 4, unless absolutely neccessary".
-- His room, seen live 2026-12-14 (verbatim):
--   You bunch your powerful muscles and launch yourself in a majestic leap westwards.
--   Belching lake of fire. (indoors)
--   There are 3 lava wyrms here. A massive centipede is coiled tightly in a corner. An icewall is here, blocking passage to the east.
--   You see exits leading north, east, and west.
-- From wade 20, 3 or more hostile denizens start the cycle from the first round, with no 4000 hit and
-- no room rate. A crowded room that cannot be fought hit and run says why, once a room, and records it.
--
-- REAL code: ataxia/003, basher/001, 002, 003, 017, mnemosyne/003, 009, 018. One shared Lua state:
-- every global is restored at the end.
local mock = require("mock_mudlet")

-- The snapshot first (Gemini review, 2026-12-14): a stub set before it was "restored" as itself.
local before = {}
for k, v in pairs(_G) do before[k] = v end
local realTableContains = table.contains -- a stub on the shared `table`, restored at the end
ataxia_isMaintainer = function() return true end

local clock = 90000
getEpoch = function() return clock end

local echoes, sent, rows = {}, {}, {}
function ataxiaEcho(m) echoes[#echoes + 1] = tostring(m) end
cecho = function(m) echoes[#echoes + 1] = tostring(m) end
function get_Battlerage() end
function table.contains(t, v)
  if type(t) ~= "table" then return false end
  for _, x in pairs(t) do if x == v then return true end end
  return false
end
send = function(c) sent[#sent + 1] = tostring(c) end
local timers = 0
tempTimer = function() timers = timers + 1; return timers end
killTimer = function() end
ataxia_decision = function(sys, act, why) rows[#rows + 1] = { sys = sys, act = act, why = tostring(why) } end
ataxiaWhy = setmetatable({ on = function() return true end, live = function() return false end },
  { __index = function() return function() end end })
local saved = 0
ataxia_saveSettings = function() saved = saved + 1 end

gmcp = { Room = { Info = { area = "", num = 200, details = { "indoors" } } },
         Char = { Status = { class = "Serpent" }, Vitals = { hp = 13192, maxhp = 13192, bal = "1", eq = "1" },
                  Defences = {} } }
ataxia = { settings = { separator = ";", sipping = { manause = 30 }, defences = { current = "" } },
           vitals = { hpp = 100, hp = 13192, maxhp = 13192, mp = 7788, maxmp = 7788, rage = 0 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, fleeThresholdPct = 25, shieldThresholdPct = 40 }
ataxiaTemp = {}
bashStats = {}
target = nil

local cfg = { swarm = { enabled = true, threshold = 3 } }
local MAP = {
  current = 200, rooms = {},
  OFFSETS = { north = {0,1}, south = {0,-1}, east = {1,0}, west = {-1,0} },
  OPPOSITE = { north = "south", south = "north", east = "west", west = "east", up = "down", down = "up" },
}
local LONG = { n = "north", s = "south", e = "east", w = "west", u = "up", d = "down" }
local SHORT = {}
for s, l in pairs(LONG) do SHORT[l] = s end
function MAP.normDir(d) return LONG[d] or (SHORT[d] and d) or nil end
function MAP.shortDir(d) return SHORT[d] or d end
local function count() local n = 0 for _ in pairs(ataxia.denizensHere) do n = n + 1 end return n end
local NAV_NONE = function() return nil end
ataxia.mnemosyne = {
  map = MAP, run = { ripple = 31 },
  explore = { on = true, fromRoom = 100, fromDir = "w", lavaRooms = {}, lavaEdges = {} },
  _navRefusal = NAV_NONE,
  _cfg = function() return cfg end,
  _roomHasDenizens = function() return count() > 0 end,
  _denizenCount = count,
  _scheduleTick = function() end,
  _tacticalArm = function() end,
  _disarmMove = function() end,
  _exploreEcho = function(m) echoes[#echoes + 1] = tostring(m) end,
  echo = function(m) echoes[#echoes + 1] = tostring(m) end,
  runHasAffix = function() return false end,
  roomIsLava = function(k) return k ~= nil and ataxia.mnemosyne.explore.lavaRooms[k] == true end,
  edgeIsLava = function() return false end,
}

local function load(path)
  local okL, errL = pcall(dofile, path)
  if not okL then error("failed to load " .. path .. ": " .. tostring(errL), 0) end
end
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
load(SCR .. "ataxia/003_Queueing_Related.lua")
load(SCR .. "basher/001_Bashing_Functions.lua")
load(SCR .. "basher/002_Class_Bashing.lua")
load(SCR .. "basher/003_Bash_Stats_Functions.lua")
load(SCR .. "basher/017_Magi_Reflection.lua")
load(SCR .. "mnemosyne/003_Commands.lua")
load(SCR .. "mnemosyne/009_Swarm_Tactics.lua")
load(SCR .. "mnemosyne/018_Magi_Kite.lua")
local M = ataxia.mnemosyne
local S, K = M.swarm, M.magiKite
function ataxiaBasher_assembleBattlerage() return "" end
ataxiaBasher_magiStormPrep = function() end
ataxiaBasher_magiShouldBloodboil = function() return false end
ataxiaBasher_validTargets = function() return 0 end

local function has(s, part) return tostring(s):find(part, 1, true) ~= nil end
local function echoCount(part)
  local n = 0
  for _, e in ipairs(echoes) do if has(e, part) then n = n + 1 end end
  return n
end
local function row(sys, act, part)
  for _, r in ipairs(rows) do
    if r.sys == sys and (act == nil or r.act == act) and (part == nil or has(r.why, part)) then return r end
  end
  return nil
end

-- The room of the paste (seen live 2026-12-14): 3 lava wyrms and a massive centipede; we leapt in westwards,
-- so the cleared room 100 is east. `opts.n` gives fewer of them.
local PASTE = { "a lava wyrm", "a lava wyrm", "a lava wyrm", "a massive centipede" }
local function world(opts)
  opts = opts or {}
  clock = clock + 1000
  if K.active() then K.stop("fixture") end
  S.onRipple()
  sent, echoes, rows = {}, {}, {}
  ataxiaTemp = { denizenState = {} }
  bashStats = {}
  ataxiaBasher_dmgSamples, ataxiaBasher_incSamples = {}, {}
  S._lastEmergencyAt, S._lastDisengageAt, S._lastPanicAt, S._dyingFastAt, S._leftAt = nil, nil, nil, nil, nil
  S.state = "idle"
  S.retreatSpentAt, S._retreat = nil, nil
  if S._stopMoveWatch then S._stopMoveWatch("fixture") end
  -- hitRunRate = 0: no room rate here; the count rule alone (default: 3 from wade 20).
  cfg.swarm = { enabled = true, threshold = 3, hitRunRate = 0 }
  for k, v in pairs(opts.cfg or {}) do cfg.swarm[k] = v end
  MAP.rooms = {
    [100] = { visited = opts.unexplored ~= true, exits = { west = 200 } },
    [200] = { visited = true, exits = { east = 100, north = 300, west = 400 } },
  }
  MAP.current, gmcp.Room.Info.num = 200, 200
  M.run.ripple = opts.ripple or 31
  M.explore.on, M.explore.moving, M.explore.settling = true, nil, nil
  M.explore.fromRoom, M.explore.fromDir = 100, "w"
  M.explore.lavaRooms = {}
  M._navRefusal = NAV_NONE
  gmcp.Room.Info.details = { "indoors" }
  gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
  ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, fleeThresholdPct = 25, shieldThresholdPct = 40 }
  ataxia.afflictions, ataxia.defences = {}, {}
  mnemRollHide, mnemTerrorSkies, mnemDeluge, magiHotSprings, mnemBravado = false, false, nil, nil, nil
  mnemMaklaksPromise = nil
  S.pursuedAt, S.wallRaised, S.icyRooms, M.run.boss = nil, {}, {}, nil
  S.pulls, S.noTactics = {}, {}
  ataxia.denizensHere = {}
  for i = 1, (opts.n or 4) do ataxia.denizensHere[tostring(472160 + i)] = PASTE[i] or "a lava wyrm" end
  target = 472161
  ataxia.vitals.hp, ataxia.vitals.hpp = 13192, 100
  gmcp.Char.Vitals.hp = 13192
end

local NOHR = "denizens here, no hit and run"

local ok, err = pcall(function()

describe("hit and run by the count: it starts", function()
  it("the paste's room (3 lava wyrms + a massive centipede) at wade 31: hit and run from the first round, no hit taken", function()
    world()
    expect(ataxiaBasher_biggestHitHere(30)).toBeNil()   -- no Health lost: line in this room
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(S._hitRun ~= nil).toBe(true)
    expect(S._hitRun.count).toBe(4)
    expect(row("swarm", "hit and run", "4 denizens here (the count rule: 3 or more from wade 20)") ~= nil).toBe(true)
  end)

  it("wade 20 is enough (the default from), wade 19 is not", function()
    world({ ripple = 20 })
    S.onVitals()
    expect(S.state).toBe("pulling")
    world({ ripple = 19 })
    S.onVitals()
    expect(S.state).toBe("idle")
    expect(echoCount(NOHR)).toBe(0)
  end)

  it("two denizens: no count rule, nothing said", function()
    world({ n = 2 })
    S.onVitals()
    expect(S.state).toBe("idle")
    expect(echoCount(NOHR)).toBe(0)
  end)

  it("next door the room still calls for the cycle by the count we left (S._hitRunStill)", function()
    world()
    S.onVitals()
    local still, why = S._hitRunStill(200)
    expect(still).toBe(true)
    expect(why).toBe("4 denizens there when we left")
    S._hitRun.count = 2
    expect((S._hitRunStill(200))).toBe(false)
  end)
end)

describe("hit and run by the count: unless absolutely necessary (said once, recorded)", function()
  local function twice()
    S.onVitals()
    clock = clock + 6                                  -- past S.SAY_EVERY: a throttle would say it again
    S.onVitals()
  end

  it("no way back that we cleared (the room behind is unexplored)", function()
    world({ unexplored = true })
    twice()
    expect(S.state).toBe("idle")
    expect(echoCount(NOHR)).toBe(1)
    expect(row("swarm", "hold", "not a room we cleared") ~= nil).toBe(true)
  end)

  it("the way back is lava", function()
    world()
    M.explore.lavaRooms[100] = true
    twice()
    expect(S.state).toBe("idle")
    expect(echoCount(NOHR)).toBe(1)
    expect(row("swarm", "hold", "never lava") ~= nil).toBe(true)
  end)

  it("the one retreat is spent: a crowd alone keeps the one-retreat rule", function()
    world()
    S.retreatSpentAt = clock - 1
    twice()
    expect(S.state).toBe("idle")
    expect(echoCount(NOHR)).toBe(1)
    expect(row("swarm", "hold", "we already left one room") ~= nil).toBe(true)
  end)

  it("a last stand holds", function()
    world()
    local was = ataxiaBasher_lastStandLive
    ataxiaBasher_lastStandLive = function() return true end
    twice()
    ataxiaBasher_lastStandLive = was
    expect(S.state).toBe("idle")
    expect(echoCount(NOHR)).toBe(1)
    expect(row("swarm", "hold", "a last stand holds") ~= nil).toBe(true)
  end)

  -- On a prompt the lock retreat (S._maybeLockRetreat) goes first, leaves and says so. A QUIET refusal is
  -- that path's to say (Gemini review, 2026-12-14): recorded here, never echoed a second time.
  it("a lock forming (the lock retreat decides): recorded, not echoed (the lock retreat says it)", function()
    world()
    local was = S._lockStage
    S._lockStage = function() return 1, "a lock forming" end
    S._maybeHitRun(100)
    clock = clock + 6
    S._maybeHitRun(100)
    S._lockStage = was
    expect(S.state).toBe("idle")
    expect(echoCount(NOHR)).toBe(0)
    expect(row("swarm", "hold", "the lock retreat decides") ~= nil).toBe(true)
  end)

  it("the boon screen pause", function()
    world()
    M._navRefusal = function() return "paused at the boon screen" end
    twice()
    M._navRefusal = NAV_NONE
    expect(S.state).toBe("idle")
    expect(echoCount(NOHR)).toBe(1)
    expect(row("swarm", "hold", "paused at the boon screen") ~= nil).toBe(true)
  end)

  it("the explorer off", function()
    world()
    M.explore.on = false
    twice()
    M.explore.on = true
    expect(S.state).toBe("idle")
    expect(echoCount(NOHR)).toBe(1)
    expect(row("swarm", "hold", "the explorer is off") ~= nil).toBe(true)
  end)

  it("our own cycle running is no refusal: nothing said while the swarm pulls", function()
    world()
    S.onVitals()
    expect(S.state).toBe("pulling")
    echoes = {}
    S.onVitals()
    expect(echoCount(NOHR)).toBe(0)
  end)

  it("out of the tower: nothing said, whatever the count", function()
    world()
    ataxiaBasher.inMnemosyne = false
    M.explore.on = false
    twice()
    expect(echoCount(NOHR)).toBe(0)
  end)
end)

describe("hit and run by the count: the setting", function()
  it("mnem swarm hitrun count 5: four denizens no longer start it; count off ends the rule; count from 32", function()
    world()
    M.command("swarm hitrun count 5")
    expect(cfg.swarm.hitRunCount).toBe(5)
    S.onVitals()
    expect(S.state).toBe("idle")
    M.command("swarm hitrun count 4")
    expect(cfg.swarm.hitRunCount).toBe(4)
    M.command("swarm hitrun count off")
    expect(cfg.swarm.hitRunCount).toBe(0)
    expect((S._hitRunCountHard())).toBe(false)
    M.command("swarm hitrun count 3")
    M.command("swarm hitrun count from 32")
    expect(cfg.swarm.hitRunCountFrom).toBe(32)
    expect((S._hitRunCountHard())).toBe(false)         -- wade 31 < 32
    M.command("swarm hitrun count from 20")
    expect((S._hitRunCountHard())).toBe(true)
  end)

  it("mnem swarm hitrun again 2, 0 and off: the number of further swings; 11 and a word are refused with the usage (v4.7.849)", function()
    world()
    expect(S._hitRunAgainMax()).toBe(3)                -- the default, with nothing saved
    M.command("swarm hitrun again 2")
    expect(cfg.swarm.hitRunAgain).toBe(2); expect(S._hitRunAgainMax()).toBe(2)
    echoes = {}
    for _, bad in ipairs({ "11", "-1", "often", "" }) do M.command("swarm hitrun again " .. bad) end
    expect(cfg.swarm.hitRunAgain).toBe(2); expect(echoCount("again 0-10, 0 = off")).toBe(4)
    M.command("swarm hitrun again off")
    expect(cfg.swarm.hitRunAgain).toBe(0); expect(S._hitRunAgainMax()).toBe(0)
    echoes = {}
    M.command("swarm hitrun")
    expect(echoCount("more swings before a tumble out")).toBe(0)
    M.command("swarm hitrun again 3")
    local see, seen = ataxia.settings.seebalances, ataxiaTemp.balanceLineSeen
    ataxia.settings.seebalances, ataxiaTemp.balanceLineSeen = true, nil
    echoes = {}
    M.command("swarm hitrun")
    expect(echoCount("up to <cyan>3<reset> more swings before a tumble out")).toBe(1)
    ataxia.settings.seebalances = nil                  -- without the game's balance times there is no second swing, and the command says so
    echoes = {}
    M.command("swarm hitrun")
    expect(echoCount("up to <cyan>3<reset>")).toBe(0); expect(echoCount("aconfig seebalances on")).toBe(1)
    ataxiaTemp.balanceLineSeen = true                  -- another script switched it on: the line was seen
    echoes = {}
    M.command("swarm hitrun")
    expect(echoCount("up to <cyan>3<reset> more swings before a tumble out")).toBe(1)
    ataxia.settings.seebalances, ataxiaTemp.balanceLineSeen = see, seen
    cfg.swarm.hitRunAgain = nil
  end)

  it("the settings echoes show it (mnem swarm hitrun, mnem swarm status)", function()
    world()
    echoes = {}
    M.command("swarm hitrun")
    expect(echoCount("in a room with <cyan>3<reset> or more denizens")).toBe(1)
    echoes = {}
    S.status()
    expect(echoCount("|3+@r20")).toBe(1)
    cfg.swarm.hitRunCount = 0
    echoes = {}
    S.status()
    expect(echoCount("|count off")).toBe(1)
  end)
end)

end)

if K and K.active and K.active() then pcall(K.stop, "test end") end
table.contains = realTableContains
if mock and mock.reset then pcall(mock.reset) end -- the handlers 009 and 018 registered close over this file's S
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
