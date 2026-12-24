-- test_hit_and_run_crowd_2026_12_14.lua -- the crowd death of 2026-12-14 (mnemosyne/009) and the Gemini review
-- of the count rule (commit 06776652).
--
-- The death (Serpent, wade 33; <profile>/wades/deaths/2026-12-14_103943.txt), seen live 2026-12-14:
--   Belching lake of fire. (indoors)
--   There are 3 lava wyrms here. A massive centipede is coiled tightly in a corner.
--   A lava wyrm opens its gaping maw and latches on to your arm.
--   Health lost: 1854 (physical blunt).
--   Rearing up on its hind legs, a giant centipede darts forward and bites a chunk of flesh from your abdomen.
--   Health lost: 1137 (physical cutting).
--   You raise your hands dramatically and summon an icewall to the east.
--   Equilibrium used: 2.37s.
--   (MNEM): [explore] [swarm] HIT AND RUN -- one health sip (87%), one blow in there is not lethal: back in to hit again.
--   (MNEM): [explore] [swarm] LOW HP (23%) -- retreating to recover -> w.
-- 1. The step out walled the door first: two rounds of four in the room. 2. Back in at 87% on "one blow is not
-- lethal"; five denizens took 64% in 0.73 s. 3. The low-health retreat went into an unexplored room.
-- (3's root cause, the setalias capture, is test_send_capture_2026_12_14.lua.)
--
-- REAL code: ataxia/003, basher/001, 002, 003, 017, mnemosyne/003, 009, 018. One shared Lua state: every
-- global is restored at the end.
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
  -- The beat of the denizens by the shipped table (basher/020), and no blow from it: this file files its own.
  local B = {}
  for line in io.lines("src_new/scripts/levi_ataxia/levi/ataxia/basher/020_Denizen_Blows_Data.lua") do
    if line:find("^ataxiaMobs.RHYTHM = ") then B = loadstring("return " .. line:match("= (.*)$"))() end
  end
  ataxiaMobs = { beat = function(r) return B[math.min(14, math.max(1, math.floor(r / 5)))] end }
end

-- Each kind's blow, as S.noteRoomHit files it (018 K.noteBlow), and the room's biggest attack (basher/001).
local function blows(wyrm, centi, roomBig)
  if wyrm then K.noteBlow(ataxiaBasher_mobKey(WYRM), wyrm, "blunt", clock) end
  clock = clock + 1
  if centi then K.noteBlow(ataxiaBasher_mobKey(CENTI), centi, "cutting", clock) end
  if roomBig then ataxiaTemp.attackHits = { { at = clock, last = clock, sum = roomBig, room = 200 } } end
end

local ok, err = pcall(function()

describe("1. the step out: no new wall when the rounds of its seconds would put us under the escape line", function()
  it("the death: 4 here (wyrm 1854, centipede 1137, the attack of 4253), 94%: the plain step, said", function()
    world({ hp = 12400 })
    blows(1854, 1137, 4253)
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(S.mode).toBe("pull")                    -- was "wall": point, then the leap after 2.37 s of equilibrium
    expect(row("swarm", "no wall", "2.3 rounds of the 4 here") ~= nil).toBe(true)
    expect(S._hitRun.shedBy).toBeNil()             -- no new wall: Maklak's Promise sheds nobody, said so
  end)

  it("the control: blows of 500 and 300 at full health -- 2.3 rounds leave 68%, the wall goes up", function()
    world()
    blows(500, 300, 4253)
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(S.mode).toBe("wall")
    expect(row("swarm", "no wall") == nil).toBe(true)
  end)

  it("the pull (no hit and run) asks the same: no wall, the plain pull", function()
    world({ hp = 12400 })
    cfg.swarm.hitRunCount = 0                      -- no count rule: the swarm's own pull
    blows(1854, 1137, nil)
    S.onTick()
    expect(S.state).toBe("pulling")
    expect(S.mode).toBe("pull")
    expect(row("swarm", "no wall", "2.3 rounds of the 4 here") ~= nil).toBe(true)
  end)
end)

describe("1b. how many rounds a new wall costs (v4.7.848): 2.97 s of equilibrium after the short swing, at the beat of the ripple", function()
  -- The room of the death with a round of 3000 of 13192 each: two rounds leave 54%, 2.3 leave 48%, 3.1 leave 30%; the escape line stands at 40%.
  local function wall(ripple, hp)
    world({ hp = hp })
    M.run.ripple = ripple
    local line = S.escapeLine
    S.escapeLine = function() return 40 end
    local round = S._roomRound
    S._roomRound = function() return 3000, 4, 4 end
    local why = S._wallCostWhy(4)
    S.escapeLine, S._roomRound = line, round
    return why
  end
  it("ripple 24: 2.0 rounds; 49: 2.3; 50: 3.1", function()
    expect(wall(24)).toBeNil(); expect(wall(49)).toBeNil()
    expect(has(wall(50), "3.1 rounds of the 4 here (~3000 a round, 4 known by their own blow) leave 30%, under the escape line 40%")).toBe(true)
    expect(wall(24, 11300)).toBeNil()                  -- two rounds leave 40.2%
    expect(has(wall(25, 11300), "2.3 rounds of the 4 here")).toBe(true)
    expect(has(wall(24, 11200), "it costs 2.97 s of equilibrium (OURS) after the hit's balance; 2.0 rounds")).toBe(true)
  end)
  it("no table of the beats: two rounds, as before", function()
    world(); ataxiaMobs = nil
    local round = S._roomRound
    S._roomRound = function() return 5000, 4, 4 end
    local why = S._wallCostWhy(4)
    S._roomRound = round
    expect(has(why, "2.0 rounds of the 4 here")).toBe(true)
  end)
end)

describe("2. the way back in: one round of EVERY denizen there must leave us above the escape line", function()
  local function nextDoor(hp)
    world()
    blows(2265, 1315, 4953)                        -- 10:39:00.276 (wyrm, neck) and 10:38:56.231 (centipede)
    S._hitRun = { room = 200, count = 4, kinds = S._kindsHere(), landedAt = clock - 1 }
    MAP.current, gmcp.Room.Info.num = 100, 100
    ataxia.denizensHere = {}
    ataxiaTemp.healthSipAt = clock
    setHp(hp)
  end

  it("the death: 87% (11566) after one sip -- not back in: the round of 4 needs 12728", function()
    nextDoor(11566)
    local okR, why = S._hitRunReady()
    expect(okR).toBe(false)
    expect(has(why, "one round of the 4 in there")).toBe(true)
    expect(has(why, "we need 12728 and have 11566")).toBe(true)
  end)

  it("healed past it: back in", function()
    nextDoor(12800)
    expect((S._hitRunReady())).toBe(true)
  end)

  it("hidden health: the estimate is held to the same bar", function()
    nextDoor(MAXHP)
    local wasH, wasE = ataxia_healthHidden, ataxia_effHp
    ataxia_healthHidden = function() return true end
    ataxia_effHp = function() return 11566 end
    local okR = S._hitRunReady()
    ataxia_healthHidden, ataxia_effHp = wasH, wasE
    expect(okR).toBe(false)
  end)

  it("no blow known (Bravado prints no Health lost): the ordinary bar, return line and cured", function()
    nextDoor(9000)                                 -- 68%
    ataxiaTemp.magiKiteBlows, ataxiaTemp.attackHits = nil, nil
    local okR, why = S._hitRunReady()
    expect(okR).toBe(false)
    expect(has(why, "the blows in there are not known")).toBe(true)
  end)

  it("one denizen: its round is one blow, the rule of 2026-12-01 stands", function()
    nextDoor(7000)
    S._hitRun.count, S._hitRun.kinds = 1, { ataxiaBasher_mobKey(WYRM) }
    expect((S._hitRunReady())).toBe(true)
  end)
end)

describe("3. the low-health retreat: a cleared room before an unexplored one", function()
  -- The room of the death: east is the swept room we came from, behind our own icewall; north and west
  -- are unexplored. No validated way back (the anchor is stale) and dying fast: the last resort.
  local function deathRoom()
    world({ hp = 3104 })
    S.wallRaised[200] = "east"
    M.explore.fromRoom, M.explore.fromDir = nil, nil
  end

  it("takes east, over our wall, not north or west (said)", function()
    deathRoom()
    local was = S._dyingFast
    S._dyingFast = function() return true end
    local okE = S._beginEscape()
    S._dyingFast = was
    expect(okE).toBe(true)
    expect(S.backShort).toBe("e")
    expect(row("swarm", "hold", "the retreat takes the cleared room e") ~= nil).toBe(true)
    expect(S.moveVerb("e")).toBe("leap")
  end)

  it("a leg out: no leap, and a tumble does not cross our wall -- the old last resort", function()
    deathRoom()
    local was, wasL = S._dyingFast, S._oneLegOut
    S._dyingFast = function() return true end
    S._oneLegOut = function() return true end
    local okE = S._beginEscape()
    S._dyingFast, S._oneLegOut = was, wasL
    expect(okE).toBe(true)                         -- it did leave (review: `~= "e"` passed on a refusal too)
    expect(S.backShort).toBe("n")                  -- the panic's ranked scan, as before
  end)

  it("never a known lava room", function()
    deathRoom()
    M.explore.lavaRooms[100] = true
    expect(S._clearedDoor()).toBeNil()
  end)
end)

describe("Gemini review of the count rule", function()
  it("HIGH: the count is live in the cycle's room -- thinned to 2, the room no longer calls for it", function()
    world()
    S.onVitals()
    expect(S._hitRun.count).toBe(4)
    ataxia.denizensHere = { ["472161"] = WYRM, ["472164"] = CENTI }
    S.onVitals()
    expect(S._hitRun.count).toBe(2)
    expect((S._hitRunStill(200))).toBe(false)
  end)

  it("HIGH: a stale denizen list (the room we left) starts nothing", function()
    world()
    ataxiaTemp.denizensRoom = 100                  -- the List of the room we left; gmcp.Room.Info says 200
    expect(S._maybeHitRun(100)).toBe(false)
    expect(S.state).toBe("idle")
    ataxiaTemp.denizensRoom = 200                  -- this room's List landed
    expect(S._maybeHitRun(100)).toBe(true)
  end)

  it("MEDIUM: a walled funnel of the count rule keeps the pull's window", function()
    world()
    S.mode, S._hitRun = "wall", { countOnly = true }
    expect(S._funnelWindow()).toBe(8)
    S._hitRun = { countOnly = nil }                -- a hard hitter: time for one sip
    expect(S._funnelWindow()).toBe(2)
    S._hitRun = nil
  end)

  it("MEDIUM: a crowded room says it once a room and ripple, not once per reason", function()
    world()
    S._countTank(4, "reason one")
    S._countTank(4, "reason two")
    expect(echoCount("denizens here, no hit and run")).toBe(1)
  end)

  it("MEDIUM: S._cfg writes no count default into the saved settings", function()
    world()
    S._cfg()
    expect(cfg.swarm.hitRunCount).toBeNil()
    expect(cfg.swarm.hitRunCountFrom).toBeNil()
    expect(S._hitRunCountBar()).toBe(3)
    expect(S.hitRunCountFrom()).toBe(20)
  end)

  it("MEDIUM: our own mount is no denizen of the round", function()
    world()
    local was = ataxiaBasher_isMount                -- basher/013's reader (not loaded here), by id as it is
    ataxiaBasher_isMount = function(id) return tonumber(id) == 472164 end
    local n = #S._kindsHere()
    ataxiaBasher_isMount = was
    expect(n).toBe(3)
  end)

  it("LOW: mnem swarm hitrun count FROM 25 (upper case) is read", function()
    world()
    M.command("swarm hitrun count FROM 25")
    expect(cfg.swarm.hitRunCountFrom).toBe(25)
  end)
end)

describe("Gemini review of v4.7.669", function()
  local function nextDoor(hp)
    world()
    blows(2265, 1315, 4953)
    S._hitRun = { room = 200, count = 4, kinds = S._kindsHere(), landedAt = clock - 1 }
    S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort, S.state = 200, 100, "w", "e", "funnel"
    MAP.current, gmcp.Room.Info.num = 100, 100
    ataxia.denizensHere = {}
    ataxiaTemp.healthSipAt = clock
    setHp(hp)
  end

  it("HIGH: the 12 s wait ends into a recovery to the room's round, never a re-entry at 87%", function()
    nextDoor(11566)
    S._hitRun.landedAt = clock - 13                -- past HIT_RUN_WAIT_MAX
    S._beginReenter()
    expect(S.state).toBe("recovering")
    expect(S.recoverTarget >= 97).toBe(true)       -- 12728 of 13192
  end)

  it("HIGH: a blow of an earlier ripple is not this ripple's round (Bravado files none)", function()
    world()
    M.run.ripple = 15
    blows(900, 900, nil)                           -- wade 15
    M.run.ripple = 33
    S._hitRun = { room = 200, count = 4, kinds = S._kindsHere(), landedAt = clock - 1 }
    MAP.current, gmcp.Room.Info.num = 100, 100
    ataxia.denizensHere = {}
    ataxiaTemp.healthSipAt = clock
    setHp(10000)                                   -- 75%: under the ordinary 85%
    local okR, why = S._hitRunReady()
    expect(okR).toBe(false)
    expect(has(why, "the blows in there are not known")).toBe(true)
  end)

  it("HIGH: Maklak's Promise under Prey keeps the wall (it is what sheds them)", function()
    world({ hp = 12400 })
    blows(1854, 1137, 4253)
    M.runHasAffix = function(n) return n == "Prey" end
    local why = S._wallCostWhy(4)
    M.runHasAffix = function() return false end
    expect(why).toBeNil()
  end)

  it("MEDIUM: two greater elementals keep their isolation wall", function()
    world({ hp = 12400 })
    blows(1854, 1137, 4253)
    local was = S._greaterCount
    S._greaterCount = function() return 2 end
    local why = S._wallCostWhy(4)
    S._greaterCount = was
    expect(why).toBeNil()
  end)

  it("MEDIUM: a big hit in another room does not price this room's unknown denizens", function()
    world({ hp = 12400 })
    ataxiaTemp.attackHits = { { at = clock, last = clock, sum = 4500, room = 999 } }
    expect(S._wallCostWhy(4)).toBeNil()
  end)

  it("HIGH: a walled cleared door is not taken with Roll Hide under Prey or with LEAP off; on ice it is", function()
    local function door(setup)
      world({ hp = 3104 })
      S.wallRaised[200] = "east"
      setup()
      local d = S._clearedDoor()
      mnemRollHide, S.icyRooms, cfg.swarm.leap = false, {}, nil
      M.runHasAffix = function() return false end
      return d
    end
    expect(door(function() mnemRollHide = true; M.runHasAffix = function(n) return n == "Prey" end end)).toBeNil()
    expect(door(function() S.icyRooms[200] = true end)).toBe("e") -- the tumble crosses the wall (2026-12-14, 009 S._icyHere)
    expect(door(function() cfg.swarm.leap = false end)).toBeNil()
    expect(door(function() end)).toBe("e")
  end)

  it("HIGH: our wall on the far side with a leg out: not that door", function()
    world({ hp = 3104 })
    S.wallRaised[100] = "west"
    local was = S._oneLegOut
    S._oneLegOut = function() return true end
    local d = S._clearedDoor()
    S._oneLegOut = was
    expect(d).toBeNil()
  end)

  it("MEDIUM: under Prey the escape keeps the door it chose (its wall needs the checked way back)", function()
    world({ hp = 3104 })
    local wasP, wasD, wasDoor = S._preyTracks, S._escapeDoor, S._clearedDoor
    S._preyTracks = function() return true end
    S._escapeDoor = function() return "n", "north", "s", 300 end
    local asked = false
    S._clearedDoor = function() asked = true; return "e", "east", 100 end
    pcall(S._beginEscape)
    S._preyTracks, S._escapeDoor, S._clearedDoor = wasP, wasD, wasDoor
    expect(asked).toBe(false)
  end)

  it("HIGH: a missing list blocks at most 2 s, said once; under dementia the stamp is not read", function()
    world()
    ataxiaTemp.denizensRoom = 100
    expect(S._roomListFresh()).toBe(false)
    clock = clock + 2.1
    expect(S._roomListFresh()).toBe(true)
    expect(row("swarm", "hold", "no denizen list for this room") ~= nil).toBe(true)
    world()
    ataxiaTemp.denizensRoom = 100
    MAP.drActive = function() return true end
    local fresh = S._roomListFresh()
    MAP.drActive = nil
    expect(fresh).toBe(true)
  end)

  it("LOW: with the swarm off, a stale list says nothing", function()
    world()
    cfg.swarm.enabled = false
    ataxiaTemp.denizensRoom = 100
    S.onVitals()
    expect(echoCount("denizens here, no hit and run")).toBe(0)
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
