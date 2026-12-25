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

-- The review of T123 (2026-12-24): the room's item list takes back the note of a wall that is not there, and until then that note was all that kept a
-- later trip from ordering a new one, which nobody priced: 2.97 s more among the four.
describe("1c. a later trip whose wall is gone raises no new one", function()
  local function trip(maklak, wyrm, centi, stands)
    world()
    mnemMaklaksPromise = maklak
    blows(500, 300, 4253)
    S.onVitals()
    expect(S.mode).toBe("wall")
    S.decorate("kill 472161", ";")
    expect(S.wallRaised[200]).toBe("east")
    if wyrm then blows(wyrm, centi, 4253) end
    local hr = S._hitRun
    hr.hit, hr.hitTarget, hr.hitAt, hr.landedAt = "kill 472161", 472161, clock, clock
    MAP.current, gmcp.Room.Info.num = 100, 100
    ataxia.denizensHere = {}
    ataxiaTemp.healthSipAt = clock
    S.state = "funnel"
    if not stands then S.wallRaised[200] = nil end   -- S._wallNoteCheck
    rows = {}
    expect(S._hitRunGoIn()).toBe(true)
    return ataxiaTemp.chainAlias.lvmove.text
  end
  it("without Maklak's Promise: a step in, the hit, a step out", function()
    expect(trip(false)).toBe("stand/w/kill 472161/stand/e")
    expect(S.mode).toBe("pull")
    expect(row("swarm", "no wall", "our wall is gone") ~= nil).toBe(true)
  end)
  it("the wall stands: over it, both ways, as before", function()
    expect(trip(false, nil, nil, true)).toBe("stand/leap w/kill 472161/stand/leap e")
  end)
  it("with Maklak's Promise the wall holds them: a new one, at the price of those in there", function()
    expect(has(trip(true), "point ")).toBe(true)
    expect(S.wallRaised[200]).toBe("east")
    expect(trip(true, 3500, 1137)).toBe("stand/w/kill 472161/stand/e") -- 2.3 rounds of 11,637: under the line
  end)
  -- The pull begins behind a wall that goes before our hit does.
  local function wallGoes(maklak, wyrm, centi)
    world()
    mnemMaklaksPromise = maklak
    S.wallRaised[200] = "east"
    blows(wyrm, centi, 4253)
    S.onVitals()
    expect(S.mode).toBe("wall")
    S.wallRaised[200] = nil
    S.decorate("kill 472161", ";")
    return ataxiaTemp.chainAlias.lvmove.text
  end
  it("the wall goes between the decision and the hit: the pull began behind it, so no new one", function()
    expect(wallGoes(false, 1854, 1137)).toBe("stand/e")
  end)
  it("the same with Maklak's Promise: a new one, at its price", function()
    expect(has(wallGoes(true, 500, 300), "stand/point ")).toBe(true)
    expect(wallGoes(true, 3500, 1137)).toBe("stand/e")
  end)
  it("the same with Maklak's Promise when we leave with no hit: the plain step", function()
    local was, wasD = S._pullNoSwing, S.dyingFastRecent
    S._pullNoSwing = function() return false end -- it would send at once, over the wall that still stands
    S.dyingFastRecent = function() return true end
    local ok, text = pcall(wallGoes, true, 500, 300)
    S._pullNoSwing, S.dyingFastRecent = was, wasD
    if not ok then error(text, 0) end
    expect(S._hitRun.outFirst).toBe("DYING FAST")
    expect(text).toBe("stand/e")
  end)
  -- Trip after trip, next door again each time.
  local function again()
    S.state, S._hitRun.inHit, S._hitRun.arrivedIn = "funnel", nil, nil
    S._hitRun.hit, S._hitRun.hitTarget, S._hitRun.hitAt = "kill 472161", 472161, clock
    if S.wallRaised[200] and S._moveWatch then S._moveWatch.ranAt = clock end
    S.wallRaised[200] = nil
    expect(S._hitRunGoIn()).toBe(true)
    return ataxiaTemp.chainAlias.lvmove.text
  end
  it("one trip was too dear: the next one asks again, for the way in counts on Maklak's wall", function()
    expect(trip(true, 3500, 1137)).toBe("stand/w/kill 472161/stand/e")
    expect(S.mode).toBe("pull")
    ataxiaTemp.magiKiteBlows = nil -- the record keeps the biggest blow
    blows(500, 300, 4253)
    expect(has(again(), "stand/point ")).toBe(true)
    expect(S.mode).toBe("wall")
  end)
  it("a swarm that follows: a trip goes in only with a wall behind it, at any price", function()
    expect(trip(true, 3500, 1137)).toBe("stand/w/kill 472161/stand/e")
    local was = S._pursued
    S._pursued = function() return true, "it followed" end
    local ok, text = pcall(again)
    S._pursued = was
    if not ok then error(text, 0) end
    expect(has(text, "stand/point ")).toBe(true)
  end)
  it("a boss in there walks through it: no new wall on a later trip, and no trip at all when they follow", function()
    trip(true)
    local wasBoss, wasP = M.run.boss, S._pursued
    M.run.boss = WYRM
    local ok, err = pcall(function()
      expect(again()).toBe("stand/w/kill 472161/stand/e")
      S._pursued = function() return true, "it followed" end
      S.state, S._hitRun.inHit = "funnel", nil
      S.wallRaised[200] = nil
      expect(S._hitRunGoIn()).toBe(false)
    end)
    M.run.boss, S._pursued = wasBoss, wasP
    if not ok then error(err, 0) end
  end)
  it("they follow and the wall sheds nobody: a boss in there, also behind a standing wall, or ice in there -- no trip", function()
    local wasP = S._pursued
    local function goes(boss, ice, stands)
      trip(true)
      S.state, S._hitRun.inHit = "funnel", nil
      S._hitRun.hit, S._hitRun.hitTarget, S._hitRun.hitAt = "kill 472161", 472161, clock
      M.run.boss = boss
      S.icyRooms = ice and { [200] = true } or {}
      S.wallRaised[200] = stands and "east" or nil
      S._pursued = function() return true, "it followed" end
      local ok, went = pcall(S._hitRunGoIn)
      local okC, cost = pcall(S._wallCostWhy, 4, S._hitRun and S._hitRun.kinds or {})
      M.run.boss, S._pursued = nil, wasP
      if not ok then error(went, 0) end
      if not okC then error(cost, 0) end
      return went, cost
    end
    expect((goes())).toBe(true)
    expect((goes(nil, nil, true))).toBe(true)
    expect((goes(WYRM, nil, true))).toBe(false)
    expect((goes(nil, true))).toBe(false)
  end)
  it("the price of a wall that a boss walks through is asked, also when they follow", function()
    trip(true)
    ataxiaTemp.magiKiteBlows = nil
    blows(3500, 1137, 4253)
    local wasP, kinds = S._pursued, S._hitRun.kinds
    S._pursued = function() return true, "it followed" end
    local ok, free = pcall(S._wallCostWhy, 4, kinds)
    M.run.boss = WYRM
    local okB, priced = pcall(S._wallCostWhy, 4, kinds)
    M.run.boss, S._pursued = nil, wasP
    expect(ok and okB).toBe(true)
    expect(free).toBeNil()
    expect(has(priced, "no new wall")).toBe(true)
  end)
  it("Roll Hide and a standing wall: over it when it holds them, a tumble when a boss is in there", function()
    local was = S._outTumbles
    local function out(boss)
      trip(true)
      S.state, S._hitRun.inHit = "funnel", nil
      S._hitRun.hit, S._hitRun.hitTarget, S._hitRun.hitAt = "kill 472161", 472161, clock
      S.wallRaised[200] = "east"
      mnemRollHide, M.run.boss = true, boss
      S._outTumbles = function() return true, "the test" end
      local ok, went = pcall(S._hitRunGoIn)
      mnemRollHide, M.run.boss, S._outTumbles = false, nil, was
      if not ok then error(went, 0) end
      return ataxiaTemp.chainAlias.lvmove.text
    end
    expect(out()).toBe("stand/leap w/kill 472161/stand/leap e")
    expect(out(WYRM)).toBe("stand/leap w/kill 472161/stand/tumble e")
  end)
  it("two greaters in there: with Maklak's Promise the wall isolates them at any price", function()
    trip(true)
    blows(3500, 1137, 4253)
    local was, name = S._isGreater, "centipede"
    S._isGreater = function(n) return tostring(n):find(name, 1, true) ~= nil end
    local ok, one, two = pcall(function()
      local a = again() -- one greater in there
      name = "wyrm" -- three
      return a, again()
    end)
    S._isGreater = was
    if not ok then error(one, 0) end
    expect(one).toBe("stand/w/kill 472161/stand/e")
    expect(has(two, "stand/point ")).toBe(true)
  end)
  it("a lost entry never raised a wall: its re-send orders it again, also after its Running line; one that rose is leapt", function()
    trip(true)
    expect(S._hitRun.inHit).toBe(true)
    S._hitRunResend()
    expect(has(ataxiaTemp.chainAlias.lvmove.text, "/stand/point ")).toBe(true)
    S._moveWatch.ranAt = clock                     -- the `point` behind it can still wait for our balance, or be eaten
    S._hitRunResend()
    expect(has(ataxiaTemp.chainAlias.lvmove.text, "/stand/point ")).toBe(true)
    S._moveWatch.ranAt = clock
    S.onEntryExits(); S.onIcewall("east")
    S._hitRunResend()
    expect(has(ataxiaTemp.chainAlias.lvmove.text, "point ")).toBe(false)
    expect(has(ataxiaTemp.chainAlias.lvmove.text, "stand/leap w/")).toBe(true)
  end)
  it("an entry given up as lost takes its note with it", function()
    trip(true)
    expect(S.wallRaised[200]).toBe("east")
    expect(S._hitRunInLost("the test")).toBe(true)
    expect(S.wallRaised[200]).toBeNil()
  end)
  -- The third review of T123.
  it("a wall that was ordered and lost, in a cycle that began without one: the old way in is a walk, no leap", function()
    expect(trip(true, 3500, 1137)).toBe("stand/w/kill 472161/stand/e")
    ataxiaTemp.magiKiteBlows = nil
    blows(500, 300, 4253)
    expect(has(again(), "stand/point ")).toBe(true)
    expect(S.mode).toBe("wall")
    S._hitRunInLost("the test")                    -- the note goes with the entry
    expect(S.wallRaised[200]).toBeNil()
    S.state, S._hitRun = "funnel", nil
    S._beginReenter()
    expect(ataxiaTemp.chainAlias.lvmove.text).toBe("stand/w")
  end)
  it("a wall that stands, or that is noted next door only: the old way in leaps it", function()
    trip(true)
    S.wallOrder = nil                              -- the game's line came
    S.state, S._hitRun = "funnel", nil
    S._beginReenter()
    expect(ataxiaTemp.chainAlias.lvmove.text).toBe("stand/leap w")
    trip(true)
    S.state, S._hitRun, S.wallRaised = "funnel", nil, { [100] = "west" }
    S._beginReenter()
    expect(ataxiaTemp.chainAlias.lvmove.text).toBe("stand/leap w")
    trip(true)
    S.state, S._hitRun, S.wallRaised = "funnel", nil, { [200] = "north" } -- a wall on another door of that room
    S._beginReenter()
    expect(ataxiaTemp.chainAlias.lvmove.text).toBe("stand/w")
  end)
  it("the wall's line before the map has us in there: the note goes to the room that was walled", function()
    trip(true)                                     -- the queued hit finds nobody: the whole entry runs in one tick
    S._moveWatch.ranAt = clock
    S.onEntryExits()                               -- "You see exits leading ...": the room we went into
    S.onIcewall("east")
    expect(S.wallRaised[200]).toBe("east")
    expect(S.wallRaised[100]).toBeNil()
    expect(S.wallOrder).toBeNil()
    S._forgetUnraised()                            -- our `cq all` takes nothing: that wall is up
    expect(S.wallRaised[200]).toBe("east")
    trip(true)                                     -- the step in was refused: hit and `point` ran here, and no exits line came
    S._moveWatch.ranAt = clock
    S.onIcewall("east")
    expect(S.wallRaised[100]).toBe("east")
    S._forgetUnraised()
    expect(S.wallRaised[200]).toBeNil()
    trip(true)
    S._moveWatch.ranAt = clock
    S.onEntryExits()
    S.onIcewall("north")                           -- another direction is not our order's: a wall where we stand
    expect(S.wallRaised[100]).toBe("north")
    expect(type(S.wallOrder)).toBe("table")
  end)
  it("an entry that cannot be one alias sends nothing, so it orders no wall", function()
    expect(trip(true, 3500, 1137)).toBe("stand/w/kill 472161/stand/e")
    ataxiaTemp.magiKiteBlows = nil
    blows(500, 300, 4253)
    S.state, S._hitRun.inHit, S._hitRun.arrivedIn, S.wallRaised[200] = "funnel", nil, nil, nil
    local was = S._hitRunHit
    S._hitRunHit = function() return "say a/b" end
    sent = {}
    local ok, went = pcall(S._hitRunGoIn)
    S._hitRunHit = was
    if not ok then error(went, 0) end
    expect(went).toBe(false)
    expect(row("swarm", "hold", "cannot be one alias") ~= nil).toBe(true)
    expect(S.wallRaised[200]).toBeNil()
    expect(S.wallOrder).toBeNil()
    expect(S.mode).toBe("pull")
    -- The wall stands and an older order has not ended: an entry that orders nothing takes no note with it.
    S.state, S._hitRun.inHit, S.wallRaised[200], S.wallOrder = "funnel", nil, "east", { room = 200, dir = "east", at = clock }
    local set = ataxia_setChainAlias
    ataxia_setChainAlias = function() return nil, "the test" end
    local ok2, sent2 = pcall(S._hitRunSendInHit, true)
    ataxia_setChainAlias = set
    expect(ok2).toBe(true)
    expect(sent2).toBe(false)
    expect(S.wallRaised[200]).toBe("east")
  end)
  it("next door with an order that raised nothing: the way back in is a walk, by the entry and by the old way", function()
    for _, hitRun in ipairs({ true, false }) do
      trip(true, 3500, 1137)
      S.state, S._hitRun.inHit, S._hitRun.arrivedIn = "funnel", nil, nil
      S.mode, S.wallRaised[200], S.wallOrder = "wall", "east", { room = 200, dir = "east", at = clock }
      if not hitRun then S._hitRun = nil end
      S._beginReenter()
      expect(ataxiaTemp.chainAlias.lvmove.text:find("^stand/w") ~= nil).toBe(true)
      expect(S.wallRaised[200]).toBeNil()
    end
  end)
  -- The fifth review of T123 (2026-12-24).
  local function order(mode)
    trip(true, 3500, 1137)
    S.mode, S.wallRaised[200], S.wallOrder = mode or "wall", "east", { room = 200, dir = "east", at = clock }
  end
  it("we land and no line came: no 8 s behind a wall that is not there; with the line the window stays", function()
    for _, rose in ipairs({ false, true }) do
      order()
      S._hitRun = nil
      if rose then MAP.current = 200; S.onIcewall("east") end
      MAP.current = 100
      S._enterFunnel()
      expect(S.mode).toBe(rose and "wall" or "pull")
      expect(S.wallRaised[200]).toBe(rose and "east" or nil)
      expect((S._funnelWindow()) > 5).toBe(rose)
      expect(S.wallOrder).toBeNil()
    end
  end)
  it("a pull that ends because its move cannot go takes its order along", function()
    order()
    MAP.current, S.state, S._hitRun = 200, "pulling", nil
    S._moveCannotGo(S._moveWatch, "the test")
    expect(S.state).toBe("idle")
    expect(S.wallOrder).toBeNil()
    expect(S.wallRaised[200]).toBeNil()
  end)
  it("the note of another wall in that room stays; a new ripple ends the order", function()
    order()
    S.wallRaised[200] = "north"
    expect(S._forgetUnraised()).toBe(false)
    expect(S.wallRaised[200]).toBe("north")
    order()
    S.state = "idle"                               -- no cycle that S.reset would end
    M.run.ripple = M.run.ripple + 1
    S.onRipple()
    expect(S.wallOrder).toBeNil()
  end)
  it("`There is already a wall present` in a third room is the player's own: no note, and the order lives", function()
    order()
    MAP.current = 300
    expect((S.onWallStands())).toBe(false)
    expect(S.wallRaised[300]).toBeNil()
    expect(type(S.wallOrder)).toBe("table")
    MAP.current = 200
    expect(S.onWallStands()).toBe(true)
    expect(S.wallOrder).toBeNil()
  end)
  it("a wall that is noted only on our side of the door: the entry leaps in, it does not walk into it", function()
    trip(true, 3500, 1137)
    S.state, S._hitRun.inHit, S._hitRun.arrivedIn = "funnel", nil, nil
    S._hitRun.hit, S._hitRun.hitTarget, S._hitRun.hitAt = "kill 472161", 472161, clock
    S.wallRaised = { [100] = "west" }
    S._hitRunGoIn()
    expect(ataxiaTemp.chainAlias.lvmove.text).toBe("stand/leap w/kill 472161/stand/leap e") -- the step out meets the same wall
  end)
  -- The sixth review (2026-12-24): 4.7.854 sends a lost step again after 0.35 s, and that re-send takes the order before we land.
  local function pull()
    world()
    cfg.swarm.hitRunCount, mnemMaklaksPromise = 0, false
    blows(500, 300, nil)
    S.onTick()
    expect(S.mode).toBe("wall")
    S.decorate("kill 472161", ";")
    expect(has(ataxiaTemp.chainAlias.lvmove.text, "stand/point ")).toBe(true)
    expect(S.funnelRoom).toBe(100)
  end
  it("a pull that was sent again lands behind no wall: the short wait; its wall rose after all: the long one", function()
    for _, rose in ipairs({ false, true }) do
      pull()
      S._moveWatch.resend()
      expect(ataxiaTemp.chainAlias.lvmove.text).toBe("stand/leap e")
      expect(S.wallRaised[200]).toBeNil()
      if rose then S.onIcewall("east") end
      MAP.current = 100
      S._enterFunnel()
      expect(S.mode).toBe(rose and "wall" or "pull")
      expect((S._funnelWindow()) > 5).toBe(rose)
    end
  end)
  it("...and a wall that is noted on our side of the door, or a note of another door in there", function()
    pull(); S.wallOrder, S.wallRaised, MAP.current = nil, { [100] = "west" }, 100
    S._enterFunnel()
    expect(S.mode).toBe("wall")
    pull(); S.wallOrder, S.wallRaised, MAP.current = nil, { [200] = "north" }, 100
    S._enterFunnel()
    expect(S.mode).toBe("pull")
  end)
  it("`There is already a wall present`, read when the map has us next door already: the note is of the room we left", function()
    pull(); MAP.current = 100
    expect(S.onWallStands()).toBe(true)
    expect(S.wallRaised[200]).toBe("east")
    expect(S.wallRaised[100]).toBeNil()
    expect(S.wallOrder).toBeNil()
    S._enterFunnel()
    expect(S.mode).toBe("wall")
    expect(S.wallRaised[200]).toBe("east")
    trip(true)                                     -- a hit and run's step in was refused: its `point` ran next door, where we stand
    expect(S._hitRun.inHit).toBe(true)
    S._moveWatch.ranAt = clock
    expect(S.onWallStands()).toBe(true)
    expect(S.wallRaised[100]).toBe("east")
  end)
  it("an order is no wall on that door, from either side of it", function()
    order(); MAP.current = 100
    expect((S._wallOnDoor("w"))).toBe(false)
    MAP.current = 200
    expect((S._wallOnDoor("e"))).toBe(false)
    S.onIcewall("east")
    expect((S._wallOnDoor("e"))).toBe(true)
    MAP.current = 100
    expect((S._wallOnDoor("w"))).toBe(true)
  end)
  it("the Magi's kite asks the same: its room next door is behind an order, not behind a wall", function()
    pull()
    expect((K.outDir())).toBe("e")
    S.onIcewall("east")
    expect((K.outDir())).toBeNil()
  end)
  it("a wall on another door of that room is no reason to leap out: a leap waits for the balance of the hit", function()
    trip(true, 3500, 1137)
    S.state, S._hitRun.inHit, S._hitRun.arrivedIn = "funnel", nil, nil
    S._hitRun.hit, S._hitRun.hitTarget, S._hitRun.hitAt = "kill 472161", 472161, clock
    S.wallRaised = { [100] = "north" }
    S._hitRunGoIn()
    expect(ataxiaTemp.chainAlias.lvmove.text).toBe("stand/w/kill 472161/stand/e")
  end)
  it("the package loads again in mid pull: the order goes, and the note that only it wrote", function()
    pull()
    load(SCR .. "mnemosyne/009_Swarm_Tactics.lua")
    expect(S.wallOrder).toBeNil()
    expect(S.wallRaised[200]).toBeNil()
    pull(); S.onIcewall("east")
    load(SCR .. "mnemosyne/009_Swarm_Tactics.lua")
    expect(S.wallRaised[200]).toBe("east")
  end)
end)

describe("1d. `mnem swarm icewall maklak`: a new wall only where it holds somebody", function()
  -- The hit and run (S._maybeHitRun) and the swarm's own pull (S._maybePull) ask the same.
  local function mode(maklak, setting, hitRun, wall, greaters)
    world()
    mnemMaklaksPromise = maklak
    M.command("swarm icewall " .. setting)
    if not hitRun then cfg.swarm.hitRunCount = 0 end
    if wall then S.wallRaised[200] = "east" end
    blows(500, 300, hitRun and 4253 or nil)
    local was = S._greaterCount
    if greaters then S._greaterCount = function() return greaters end end
    local ok, err = pcall(hitRun and S.onVitals or S.onTick)
    S._greaterCount = was
    if not ok then error(err, 0) end
    expect(S.state).toBe("pulling")
    return S.mode
  end
  it("on, the default: each crowd indoors gets the wall, as the maintainer chose", function()
    world()
    expect(S._cfg().icewall).toBe(true)
    for _, hitRun in ipairs({ true, false }) do
      expect(mode(false, "on", hitRun)).toBe("wall")
      expect(row("swarm", "no wall") == nil).toBe(true)
      expect(mode(true, "on", hitRun)).toBe("wall")
    end
  end)
  it("maklak: no new wall without the boon, and one with it", function()
    expect(mode(false, "maklak", true)).toBe("pull")
    expect(mode(true, "maklak", true)).toBe("wall")
    expect(mode(true, "maklak", false)).toBe("wall")
    expect(mode(false, "maklak", false)).toBe("pull")
    expect(row("swarm", "no wall", "without Maklak's Promise") ~= nil).toBe(true)
  end)
  it("maklak: a wall that stands is still leapt, and two greater elementals still get theirs", function()
    expect(mode(false, "maklak", false, true)).toBe("wall")
    expect(row("swarm", "no wall") == nil).toBe(true)
    expect(mode(false, "maklak", false, false, 2)).toBe("wall")
    expect(mode(false, "maklak", false, false, 1)).toBe("pull")
  end)
  it("the command: maklak, on, off and the plain toggle; off raises none, with the boon too", function()
    world()
    M.command("swarm icewall MAKLAK")
    expect(cfg.swarm.icewall).toBe("maklak")
    expect(echoCount("only with Maklak's Promise") > 0).toBe(true)
    M.command("swarm icewall on")
    expect(cfg.swarm.icewall).toBe(true)
    M.command("swarm icewall")
    expect(cfg.swarm.icewall).toBe(false)
    expect(S._crowdWall()).toBe(false)
    expect(mode(true, "off", false)).toBe("pull")
    expect(row("swarm", "no wall") == nil).toBe(true)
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
