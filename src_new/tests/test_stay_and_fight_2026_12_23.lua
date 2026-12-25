-- test_stay_and_fight_2026_12_23.lua -- one or two hard hitters that our health covers (mnemosyne/009 S._standsIn, v4.7.842).
-- OURS, the Serpent wade of 2026-12-23: 61 of 73 planned hit and run cycles were against one or two denizens, one attack each, out at
-- 95% health, and the tumble out took 8.3 s of balance. The bar of a hard hit is 4000 health; our maximum was about 30,000.
-- REAL code: ataxia/003, basher/001, 002, 003, 017, mnemosyne/003, 009, 018 (the harness of test_hit_and_run_crowd_2026_12_14.lua).
local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local realTableContains = table.contains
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
ataxia_saveSettings = function() end

local MAXHP = 13192
gmcp = { Room = { Info = { area = "", num = 200, details = { "indoors" } } },
         Char = { Status = { class = "Serpent" }, Vitals = { hp = MAXHP, maxhp = MAXHP, bal = "1", eq = "1" },
                  Defences = {} } }
ataxia = { settings = { separator = ";", sipping = { manause = 30 }, defences = { current = "" } },
           vitals = { hpp = 100, hp = MAXHP, maxhp = MAXHP, mp = 7788, maxmp = 7788, rage = 0 },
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
  map = MAP, run = { ripple = 33 },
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
local function setHp(hp)
  ataxia.vitals.hp, gmcp.Char.Vitals.hp = hp, hp
  ataxia.vitals.hpp = math.floor(hp * 100 / MAXHP)
end

local WYRM, CENTI = "a lava wyrm", "a massive centipede"
local PASTE = { WYRM, WYRM, WYRM, CENTI }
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
  S.state, S.mode, S._hitRun = "idle", nil, nil
  S.retreatSpentAt, S._retreat, S._fled = nil, nil, nil
  if S._stopMoveWatch then S._stopMoveWatch("fixture") end
  cfg.swarm = { enabled = true, threshold = 3, hitRunRate = 0 }
  MAP.rooms = {
    [100] = { visited = true, exits = { west = 200 } },
    [200] = { visited = true, exits = { east = 100, north = 300, west = 400 } },
    [300] = { exits = {} }, [400] = { exits = {} },
  }
  MAP.current, gmcp.Room.Info.num = 200, 200
  M.run.ripple = 33
  M.explore.on, M.explore.moving, M.explore.settling = true, nil, nil
  M.explore.fromRoom, M.explore.fromDir = 100, "w"
  M.explore.lavaRooms = {}
  M._navRefusal = NAV_NONE
  gmcp.Room.Info.details = { "indoors" }
  gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
  ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, fleeThresholdPct = 25, shieldThresholdPct = 40 }
  ataxia.afflictions, ataxia.defences = {}, {}
  mnemRollHide, mnemTerrorSkies, mnemDeluge, magiHotSprings, mnemBravado = false, false, nil, nil, nil
  mnemMaklaksPromise = true                       -- held in the death: "followers: Maklak's Promise sheds them."
  S.pursuedAt, S.wallRaised, S.icyRooms, M.run.boss = nil, {}, {}, nil
  S.pulls, S.noTactics = {}, {}
  ataxia.denizensHere = {}
  for i = 1, (opts.n or 4) do ataxia.denizensHere[tostring(472160 + i)] = PASTE[i] or WYRM end
  target = 472161
  setHp(opts.hp or MAXHP)
end

-- Each kind's blow, as S.noteRoomHit files it (018 K.noteBlow), and the room's biggest attack (basher/001).
local function blows(wyrm, centi, roomBig)
  if wyrm then K.noteBlow(ataxiaBasher_mobKey(WYRM), wyrm, "blunt", clock) end
  clock = clock + 1
  if centi then K.noteBlow(ataxiaBasher_mobKey(CENTI), centi, "cutting", clock) end
  if roomBig then ataxiaTemp.attackHits = { { at = clock, last = clock, sum = roomBig, room = 200 } } end
end

local ok, err = pcall(function()

describe("one or two hard hitters that our health covers", function()
  local BIG = 30000
  local function health(pct, max)
    max = max or BIG
    gmcp.Char.Vitals.maxhp, ataxia.vitals.maxhp = max, max
    ataxia.vitals.hp, gmcp.Char.Vitals.hp = max * pct / 100, max * pct / 100
    ataxia.vitals.hpp = pct
  end
  -- `n` wyrms with a blow of 4500 (over the bar of 4000), three lives, at `pct` of `max` health.
  local held = {}
  local function room(n, pct, max)
    world({ n = n })
    mnemMaklaksPromise = false
    M.run.lives, held = 3, {}
    M._heldBoons = function() return held end
    blows(4500, nil, 4500)
    health(pct, max)
  end
  local function starts() S.onVitals(); return S._hitRun ~= nil end

  it("stays while the health covers the blows, and says so; the cycle starts when it no longer does", function()
    room(1, 100)
    expect(starts()).toBeFalse()
    expect(row("swarm", "stay and fight", "1 in there, ~4500 a round: 3.0 rounds leave 55%, the escape line is 35%") ~= nil).toBeTrue()
    expect(#sent).toBe(0)
    expect(echoCount("STAY AND FIGHT")).toBe(1)
    clock = clock + 6                          -- one echo a room and ripple, not one each 5 s
    health(81); expect(starts()).toBeFalse()   -- 36%
    expect(echoCount("STAY AND FIGHT")).toBe(1)
    health(80); expect(starts()).toBeTrue()    -- 35%: the line itself is not over the line
  end)
  it("with 13,000 health the same blow starts the cycle at once, as before", function()
    room(1, 100, 13192); expect(starts()).toBeTrue()
  end)
  it("two cost a round more; three or more keep the count rule", function()
    room(2, 100)                               -- 4 x 9000 is more than we have
    expect(starts()).toBeTrue()
    room(2, 100, 60000); expect(starts()).toBeFalse()
    local _, text = S._standsIn()
    expect(text).toContain("2 in there, ~9000 a round: 4.0 rounds leave 40%")
    room(3, 100, 200000); expect(starts()).toBeTrue()
    expect((S._standsIn())).toBeFalse()
  end)
  it("a tumble without Acrobat is 4 s in the room: two rounds more", function()
    room(1, 90); mnemRollHide = true           -- 5 rounds leave 15%, 3 leave 45%
    expect(starts()).toBeTrue()
    room(1, 90); mnemRollHide = true; held["Acrobat"] = 1
    expect(starts()).toBeFalse()
    mnemRollHide = false
    room(1, 90); ataxia.afflictions = { brokenleftleg = true, brokenrightleg = true }
    expect(S._legsOut()).toBeTrue(); expect((S._standsIn())).toBeFalse()
    room(1, 90); S.icyRooms = { [200] = true }   -- ice: the way out is a tumble too
    expect((S._standsIn())).toBeFalse()
    S.swarmRoom, MAP.current = 200, 100          -- and from next door it is that room's ice that counts
    expect((S._standsIn({ ataxiaBasher_mobKey(WYRM) }, 1))).toBeFalse()
    S.icyRooms = { [100] = true }
    expect((S._standsIn({ ataxiaBasher_mobKey(WYRM) }, 1))).toBeTrue()
    S.swarmRoom = nil
  end)
  it("never on what we cannot price or must not risk", function()
    local lock, prey, hidden = ataxia_lockStage, M.runHasAffix, ataxia_healthHidden
    for name, set in pairs({
      ["last life"] = function() M.run.lives = 1 end,
      ["lives not known"] = function() M.run.lives = nil end,
      ["the boss"] = function() M.run.boss = "lava wyrm" end,
      ["Bravado"] = function() mnemBravado = true end,
      ["hidden health"] = function() ataxia_healthHidden = function() return "recklessness" end end,
      ["a lock"] = function() ataxia_lockStage = function() return 1 end end,
      ["Prey"] = function() M.runHasAffix = function(a) return a == "Prey" end end,
      ["dying fast"] = function() S._dyingFastAt = clock end,
      ["a blow not known"] = function() ataxia.denizensHere["472161"] = CENTI end,
    }) do
      room(1, 100)
      expect(S._standsIn()).toBeTrue()
      set()
      if S._standsIn() then error("it stays with: " .. name) end
      ataxia_lockStage, M.runHasAffix, ataxia_healthHidden, mnemBravado, S._dyingFastAt = lock, prey, hidden, nil, nil
    end
  end)
  it("the boss: named in the room we left, and in this room under another name", function()
    room(1, 100); M.run.boss = "lava wyrm"
    local here = S._bossHere
    S._bossHere = function() return false end
    local a = S._standsIn({ ataxiaBasher_mobKey(WYRM) }, 1)
    S._bossHere = function() return true end
    M.run.boss = nil
    local b = S._standsIn()
    S._bossHere = here
    expect(a).toBeFalse(); expect(b).toBeFalse()
  end)
  it("the room rate alone: we stay on it, and a rate over the blows is what counts", function()
    room(1, 100)
    cfg.swarm.hitRunRate, cfg.swarm.hitRunHit = 30, 9000   -- no single hard hit here
    ataxiaTemp.mnemRateRooms = { [200] = { at = clock, pct = 31, ripple = 33 } }
    expect((S._roomRateHard())).toBeTrue()
    local on, why, st = S._hitRunWhy()                     -- 31% in 6 s = 3100 a round of 2 s: the blow of 4500 is more
    expect(on).toBeFalse(); expect(st).toBe("stands"); expect(why).toContain("~4500 a round")
    ataxiaTemp.mnemRateRooms[200].pct = 60                 -- 20% a round: 3 leave 40%
    local _, text = S._standsIn()
    expect(text).toContain("~6000 a round: 3.0 rounds leave 40%")
    ataxiaTemp.mnemRateRooms[200].pct = 66                 -- 34%
    expect((S._hitRunWhy())).toBeTrue()
    ataxiaTemp.mnemRateRooms = { [100] = { at = clock, pct = 66, ripple = 33 } }   -- another room's rate is not this one's
    expect((S._standsIn())).toBeTrue()
    S.swarmRoom, MAP.current = 200, 100                    -- next door: the rate of the room we go back to
    ataxiaTemp.mnemRateRooms = { [200] = { at = clock, pct = 66, ripple = 33 } }
    expect((S._standsIn({ ataxiaBasher_mobKey(WYRM) }, 1))).toBeFalse()
    S.swarmRoom = nil
  end)
  it("a crowd is never ours: two greaters, a threshold or a count rule of 2", function()
    room(2, 100, 60000); expect((S._hitRunWhy())).toBeFalse()
    cfg.swarm.threshold = 2; expect((S._hitRunWhy())).toBeTrue()
    room(2, 100, 60000); cfg.swarm.hitRunCount = 2; expect((S._hitRunCountHard())).toBeTrue(); expect((S._hitRunWhy())).toBeTrue()
    room(3, 100, 200000); cfg.swarm.threshold, cfg.swarm.hitRunCount = 6, 0   -- three stay out of it whatever the player sets
    expect((S._standsIn())).toBeFalse()
    -- The same answer next door, or we walk in plainly and hit and run begins inside.
    local GREATER = "a greater fire elemental"
    local key = ataxiaBasher_mobKey(GREATER)
    local function next2(k) return (S._standsIn({ k, k }, 2)) end
    room(2, 100, 60000); K.noteBlow(key, 4500, "fire", clock)
    ataxia.denizensHere = { ["472161"] = GREATER, ["472162"] = GREATER }
    expect(S._greaterCount()).toBe(2); expect((S._hitRunWhy())).toBeTrue(); expect(next2(key)).toBeFalse()
    ataxia.denizensHere["472162"] = WYRM
    expect((S._hitRunWhy())).toBeFalse()       -- one greater is no crowd
    local wyrm = ataxiaBasher_mobKey(WYRM)
    expect(next2(wyrm)).toBeTrue()
    cfg.swarm.threshold = 2; expect(next2(wyrm)).toBeFalse()
    cfg.swarm.threshold, cfg.swarm.hitRunCount = 3, 2; expect(next2(wyrm)).toBeFalse()
    M.run.ripple = 5; blows(4500, nil, 4500)   -- the count rule begins at ripple 20
    expect(next2(wyrm)).toBeTrue()
  end)
  -- Out at 60%, healed next door, plainly back in: each time the target is lower. The third cycle must not end hit and run here.
  it("a cycle that gets the target lower gives the pull budget back", function()
    local function cycles(step, trips)
      S.pulls[200], S.noTactics[200], S._spentAgain[200], S.entrySnap[200] = nil, nil, nil, nil
      room(1, 60)
      local info = { id = "472161", hpperc = "90%" }
      gmcp.IRE = { Target = { Info = info } }
      local most = 0
      for i = 0, (trips or 6) - 1 do
        info.hpperc = (90 - step * i) .. "%"
        health(60); K.noteBlow(ataxiaBasher_mobKey(WYRM), 4500, "blunt", clock)
        ataxiaTemp.attackHits = { { at = clock, last = clock, sum = 4500, room = 200 } }
        S.state, S._hitRun, S._retreat, S.retreatSpentAt = "idle", nil, nil, nil
        S._maybeHitRun(60)
        most = math.max(most, S.pulls[200] or 0)
        clock = clock + 20
      end
      gmcp.IRE = nil
      return most, S.noTactics[200]
    end
    local most, off = cycles(10)
    expect(most).toBe(1); expect(off).toBeNil()
    most, off = cycles(0)                        -- no progress, but one round of him is too much to stand here (v4.7.849): the trips go on
    expect(most).toBe(3); expect(off).toBeNil()
    most, off = cycles(0, 13)                    -- a real stalemate: never "in place" where we cannot stand; next door gives the room to the sweep
    expect(most).toBe(3); expect(off).toBeNil(); expect(S._spentAgain[200]).toBe(4)
  end)
  it("the player's press and the damage alarm go before it", function()
    room(1, 100)
    expect((S._hitRunWhy())).toBeFalse()
    expect((S._hitRunWhy(true))).toBeTrue()
    expect(S._maybeHitRun(100, { alarm = true })).toBeTrue()
    room(1, 100)
    local forced = S.hitRunForced
    S.hitRunForced = function() return "the player's hit and run" end
    local a = S._hitRunWhy()
    S.hitRunForced = forced
    expect(a).toBeTrue()
  end)
  it("next door the way back in is a plain one when we can stay, a hit and run when not", function()
    room(1, 100)
    S._hitRun = { room = 200, kinds = S._kindsHere(), count = 1 }
    ataxia.denizensHere, MAP.current = {}, 100
    local still, why = S._hitRunStill(200)
    expect(still).toBeFalse(); expect(why).toContain("we stay and fight")
    health(60)
    expect((S._hitRunStill(200))).toBeTrue()
    health(100)
    local forced = S.hitRunForced
    S.hitRunForced = function() return "the player's hit and run" end
    local press = S._hitRunStill(200)
    S.hitRunForced = forced
    expect(press).toBeTrue()
    S._hitRun.outFirst = "DYING FAST"           -- the room that set off the alarm
    expect((S._hitRunStill(200))).toBeTrue()
    S._hitRun.outFirst = nil
    ataxia.afflictions = { clumsiness = true, weariness = true, nausea = true }
    expect(S._fitToEscape()).toBeFalse()        -- not cured: no plain way in
    local asks, askHidden = 0, S._askHidden
    S._askHidden = function() asks = asks + 1 end
    expect((S._hitRunStill(200))).toBeTrue()
    S._askHidden = askHidden
    expect(asks).toBe(0)                        -- and no DIAGNOSE in front of the way in
  end)

  -- THE RIPPLE'S BOSS (2026-12-24): only when the room rate is the one reason, below ripple 30 (S._bossStands). `blow`: his biggest one, % of our health.
  local TEN = 10000
  local function bossRoom(pct, blow, o)
    o = o or {}
    local max = o.max or TEN
    world({ n = 1 })
    mnemMaklaksPromise = false
    ataxiaMobs = { expect = function() return { big = 1 } end }     -- a biggest blow on record that changes nothing
    M.run.lives, held, M.run.ripple, M.run.boss = 3, {}, o.ripple or 10, "lava wyrm"
    M._heldBoons = function() return held end
    cfg.swarm.hitRunRate = o.bar or 30
    if blow then blows(max * blow / 100, nil, max * blow / 100) end
    health(pct, max)
    ataxiaTemp.mnemRateRooms = { [200] = { at = clock, pct = o.rate or 31, ripple = M.run.ripple } }
  end
  local function stays() local on, _, st = S._hitRunWhy(); return on == false and st == "stands" end

  it("the boss by the room rate alone: we stay while four rounds leave us above the line", function()
    bossRoom(96, 10.7)
    expect((S._standsIn())).toBeFalse()                    -- not asked as `rateOnly`: the boss, as before
    expect(select(2, S._standsIn())).toBe("the boss")
    expect(stays()).toBeTrue(); expect(starts()).toBeFalse()
    expect(row("swarm", "stay and fight", "the boss: 1 in there, ~1070 a round: 4.0 rounds leave 53%, the escape line is 35%") ~= nil).toBeTrue()
    expect(#sent).toBe(0)
    bossRoom(89, 12.4); expect(stays()).toBeTrue(); expect(starts()).toBeFalse()
    bossRoom(87, 18.1); expect(starts()).toBeTrue()
    bossRoom(89, 18.7); expect(starts()).toBeTrue()
    bossRoom(90, 15); expect(starts()).toBeTrue()          -- three rounds would leave 45%, four leave 30%
    bossRoom(96, 5, { rate = 48 }); expect(stays()).toBeFalse()   -- the rate is more than his blows: 16% a round
  end)
  it("the boss: a slow tumble out is six rounds", function()
    bossRoom(96, 10.7); mnemRollHide = true                -- 31%; five would leave 42%
    expect(starts()).toBeTrue()
    bossRoom(96, 10.7); mnemRollHide = true; held["Acrobat"] = 1
    expect(starts()).toBeFalse()
    mnemRollHide = false
  end)
  it("the boss: what sends us out as before", function()
    local lock, prey, hidden = ataxia_lockStage, M.runHasAffix, ataxia_healthHidden
    for name, set in pairs({
      ["last life"] = function() M.run.lives = 1 end,
      ["lives not known"] = function() M.run.lives = nil end,
      ["Bravado"] = function() mnemBravado = true end,
      ["hidden health"] = function() ataxia_healthHidden = function() return "recklessness" end end,
      ["a lock"] = function() ataxia_lockStage = function() return 1 end end,
      ["Prey"] = function() M.runHasAffix = function(a) return a == "Prey" end end,
      ["dying fast"] = function() S._dyingFastAt = clock end,
      ["a blow not known"] = function() ataxiaTemp.magiKiteBlows = nil end,
    }) do
      bossRoom(96, 10.7)
      expect(stays()).toBeTrue()
      set()
      if S._standsIn(nil, nil, true) or stays() then error("it stays with: " .. name) end
      ataxia_lockStage, M.runHasAffix, ataxia_healthHidden, mnemBravado, S._dyingFastAt = lock, prey, hidden, nil, nil
    end
    bossRoom(96, 10.7, { ripple = 29 }); expect(stays()).toBeTrue()
    bossRoom(96, 10.7, { ripple = 30 }); expect(stays()).toBeFalse(); expect((S._hitRunWhy())).toBeTrue()
    bossRoom(75, 5, { bar = 20, rate = 20 }); expect(stays()).toBeTrue()      -- 48%
    bossRoom(74, 5, { bar = 20, rate = 20 }); expect(stays()).toBeFalse(); expect((S._hitRunWhy())).toBeTrue()
    bossRoom(96, 5, { bar = 20, rate = 20 })                                  -- one more in there, a weak one
    ataxia.denizensHere["472162"] = CENTI; blows(nil, 100)
    expect(select(2, S._standsIn(nil, nil, true))).toBe("the boss"); expect(starts()).toBeTrue()
  end)
  it("the boss: a big hit, the damage alarm and the player's press are asked as before", function()
    bossRoom(96, 10.7, { max = 40000 }); expect(stays()).toBeTrue()           -- 4280, below the ripple of the big-hit rule
    bossRoom(96, 10.7, { max = 40000 }); cfg.swarm.hitRunFrom = 5
    local on, why = S._hitRunWhy()
    expect(on).toBeTrue(); expect(why).toContain("one attack here took 4280")
    bossRoom(96, 10.7); expect((S._hitRunWhy(true))).toBeTrue()
    local forced = S.hitRunForced
    S.hitRunForced = function() return "the player's hit and run" end
    on = S._hitRunWhy()
    S.hitRunForced = forced
    expect(on).toBeTrue()
  end)
  it("the boss: one of the rounds is the biggest blow on record for his kind", function()
    local big
    local function table1() ataxiaMobs = { expect = function(k) return k == ataxiaBasher_mobKey(WYRM) and { big = big } or nil end } end
    bossRoom(96, 10.7); big = 2200; table1()               -- 96 - 3 x 10.7 - 22
    local on, text = S._standsIn(nil, nil, true)
    expect(on).toBeTrue(); expect(text).toContain("~1070 a round and one of ~2200: 4.0 rounds leave 41%")
    bossRoom(89, 10.7); table1(); expect((S._standsIn(nil, nil, true))).toBeFalse()   -- 34%; without the record 46%
    big = 900; expect(select(2, S._standsIn(nil, nil, true))).toContain("~1070 a round: 4.0 rounds leave 46%")
    M.run.boss = nil; big = 9000                           -- no boss: his record is not asked
    expect((S._standsIn(nil, nil, true))).toBeTrue()
    -- The real table: Hildabroom at ripple 10, her psychic blow (22% on 2026-12-23) not seen yet.
    local HILDA = "Hildabroom, the Wicked Witch"
    local function hilda(pct)
      bossRoom(pct, nil, { max = 10682 })
      M.run.boss, ataxia.denizensHere["472161"] = HILDA, HILDA
      K.noteBlow(ataxiaBasher_mobKey(HILDA), 1175, "cold", clock)
      load(SCR .. "basher/020_Denizen_Blows_Data.lua"); load(SCR .. "basher/021_Denizen_Blows.lua")
      return (S._standsIn(nil, nil, true))
    end
    expect(hilda(97)).toBeTrue(); expect(hilda(85)).toBeFalse()
    -- No biggest blow on record: no row (Hycanthus), a rough row (Beck: only his typical blow), no table.
    for _, name in ipairs({ "Hycanthus, the Tester", "Chief Constable Beck" }) do
      bossRoom(97, nil)
      M.run.boss, ataxia.denizensHere["472161"] = name, name
      K.noteBlow(ataxiaBasher_mobKey(name), 1070, "cutting", clock)
      load(SCR .. "basher/020_Denizen_Blows_Data.lua"); load(SCR .. "basher/021_Denizen_Blows.lua")
      local on2, why2 = S._standsIn(nil, nil, true)
      expect(on2).toBeFalse(); expect(why2).toBe("the boss: his biggest blow is not on record")
    end
    bossRoom(97, 10.7); expect((S._standsIn(nil, nil, true))).toBeTrue()
    ataxiaMobs = nil; expect((S._standsIn(nil, nil, true))).toBeFalse()
  end)
  it("the boss, next door: a plain way in when the rate alone sent us out, a hit and run after a big hit", function()
    bossRoom(96, 10.7)
    S._hitRun = { room = 200, kinds = S._kindsHere(), count = 1 }
    ataxia.denizensHere, MAP.current, S.swarmRoom = {}, 100, 200
    local still, why = S._hitRunStill(200)
    expect(still).toBeFalse(); expect(why).toContain("we stay and fight: the boss: 1 in there")
    S._hitRun.big = 4280; expect((S._hitRunStill(200))).toBeTrue()
    S._hitRun.big = nil
    ataxiaMobs = { expect = function() return { big = 4500 } end }        -- 96 - 3 x 10.7 - 45: his record counts next door too
    expect((S._hitRunStill(200))).toBeTrue()
    ataxiaMobs = { expect = function() return { big = 1 } end }
    local line = S.escapeLine
    S.escapeLine = function() return 55 end                               -- Echo of Nemuritoaure: 53% is under it
    expect((S._hitRunStill(200))).toBeTrue()
    S.escapeLine = line
    expect((S._hitRunStill(200))).toBeFalse()
    S._hitRun.count = 2; expect((S._hitRunStill(200))).toBeTrue()
    S._hitRun.count = 1
    ataxia.denizensHere = { ["472161"] = WYRM }            -- he came after us
    expect((S._hitRunStill(200))).toBeTrue()
    S.swarmRoom = nil
  end)
  it("the boss, in the shadow record: the row says what the live rule said", function()
    local function said(o)
      bossRoom(89, 18.7, { ripple = 25, max = o and 40000 or TEN })
      if o then cfg.swarm.hitRunFrom = 5 end
      expect(starts()).toBeTrue()
      for _, r in ipairs(rows) do if has(r.act, "small room") then return r.why end end
      return ""
    end
    expect(said()).toContain("the stay rule: the boss: 1 in there, ~1870 a round: 4.0 rounds leave 14%")
    local big = said(true)
    expect(big).toContain("the stay rule: the boss"); expect(has(big, "the stay rule: the boss:")).toBeFalse()
  end)
end)

end)

if K and K.active and K.active() then pcall(K.stop, "test end") end
table.contains = realTableContains
if mock and mock.reset then pcall(mock.reset) end
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
