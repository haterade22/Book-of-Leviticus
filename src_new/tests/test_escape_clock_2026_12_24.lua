-- test_escape_clock_2026_12_24.lua -- the ways out of the wades of 2026-12-15 to -23 (OURS, decision logs), v4.7.847:
--   1. a refusal to leave starts no 2 s emergency clock; an escape that was sent, or a tactic that was torn down, does;
--   2. one round of the denizens is 1.5 s from ripple 50, never more than 2;
--   3. "fully recovered" ends the dying-fast memory, and a real alarm comes back by itself;
--   4. an escape that landed beside a denizen owns the moment no longer; a leap in the queue, a quiet room and the first 2 s keep it.
-- REAL code and the harness of test_funnel_and_swing_2026_12_24.lua; the hits come through the real trigger 351.
local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local realTableContains = table.contains
ataxia_isMaintainer = function() return true end

local clock = 700000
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
local timers = {}
tempTimer = function(sec, fn) timers[#timers + 1] = { sec = sec, fn = fn }; return #timers end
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
  for i = 1, (opts.n or 4) do ataxia.denizensHere[472160 + i] = PASTE[i] or WYRM end
  target = 472161
  setHp(opts.hp or MAXHP)
end

local TL = dofile("src_new/tests/trigger_lib.lua")
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
-- One line of the game through a trigger file: its real pattern must match, then its real body runs.
local function game(file, text)
  local caps = TL.captures(TL.patterns(TRIG .. file), text)
  if not caps then error(file .. " does not match: " .. text, 2) end
  matches, line = caps, text
  dofile(TRIG .. file)
end
local function healthLost(n, t) game("351_Health_Lost_By_Type.lua", "Health lost: " .. n .. " (" .. t .. ").") end
local function slain(name) game("340_Slain.lua", "You have slain " .. name .. ", retrieving the corpse.") end
local function sentHas(part)
  for _, c in ipairs(sent) do if has(c, part) then return true end end
  return false
end
local function sentCount(cmd)
  local n = 0
  for _, c in ipairs(sent) do if c == cmd then n = n + 1 end end
  return n
end
local function rowsOf(act, part)
  local n = 0
  for _, r in ipairs(rows) do if r.sys == "swarm" and r.act == act and has(r.why, part) then n = n + 1 end end
  return n
end
-- The gmcp room change, as the real handler of 009 stamps it.
local function at(room)
  MAP.current, gmcp.Room.Info.num = room, room
  S.onRoomInfo()
end
local function health(hp, max)
  gmcp.Char.Vitals.maxhp, ataxia.vitals.maxhp = max, max
  gmcp.Char.Vitals.hp, ataxia.vitals.hp = hp, hp
  ataxia.vitals.hpp = math.floor(hp * 100 / max)
end
-- Stubs of what the trigger bodies and the Serpent round call and this test does not read.
bashConsoleEcho, bashConsoleLine, deleteFull = function() end, function() end, function() end
ataxiaBasher_addmob, ataxiaBasher_areaKey = function() end, function() return "" end
ataxiaBasher_searingLightwall = function() return "" end
ataxiaMobs, ataxiaWades, ataxiaFightState, ataxiaTargetPrio = nil, nil, nil, nil
ataxiaBasher_isOwnDenizen = function() return false end
ataxiaBasher_outsideConfirmed = function() return false end

-- A room of the wade: `names` in it, at `ripple`, with `hp` of `max` health; next door is room 100, cleared.
local function wade(names, ripple, hp, max)
  world({ n = 0 })
  timers = {}
  mnemMaklaksPromise, mnemRollHide, mnemToxicologist, mnemSerpentsMaw, mnemAssassinsBlade = false, false, true, nil, nil
  M.run.ripple, M.run.lives = ripple, 3
  bashStats = { attacks = 0, slain = 0 }
  ataxiaTemp.bashStats = nil
  M.runHasAffix = function() return false end
  M._exploreTick = function() return S.onTick() end
  M._balEqUp = nil
  ataxiaTemp.mnemRoomNum = nil
  at(200)
  ataxia.denizensHere = {}
  for i, n in ipairs(names) do ataxia.denizensHere[477000 + i] = n end
  target = 477001
  health(hp, max)
end
local GAR, BITE = "garrote 477001", "purge;secrete camus;bite 477001"

load(SCR .. "basher/020_Denizen_Blows_Data.lua")
load(SCR .. "basher/021_Denizen_Blows.lua")
local MOBS = ataxiaMobs

local LONE = { "an Arcadian archer" }
local TWO = { "an Arcadian archer", "an Arcadian archer" }
local function pct(p) health(math.floor(30000 * p / 100), 30000) end
-- A cleared room next door (100, east) and one behind it (500, south of 100). `o.out`: the rooms are outdoors.
local function fight(names, o)
  o = o or {}
  wade(names, o.ripple or 40, 30000, 30000)
  cfg.swarm.hitRun = false                              -- the ladder alone
  mnemToxicologist = nil
  MAP.rooms[200].exits = { east = 100 }
  MAP.rooms[100].exits = { west = 200, south = 500 }
  MAP.rooms[500] = { visited = true, exits = { north = 100 } }
  gmcp.Room.Info.details = o.out and {} or { "indoors" }
  gmcp.Room.Info.name = "a room"
  ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 200, clock
  clock = clock + 6
end
local function spent() S.retreatSpentAt, ataxiaTemp.mnemSpentRipple = clock - 10, M.run.ripple end
local function hits(n, each) for _ = 1, n do healthLost(each, "physical cutting"); clock = clock + 0.6 end end
local function land(room, names)                        -- the List comes with the Room.Info
  ataxia.denizensHere = {}
  for i, n in ipairs(names or {}) do ataxia.denizensHere[477000 + i] = n end
  at(room)
  ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = room, clock
  S.escapeCheckRoom()
end
local function moves() return sentCount("cq all") end
local function chain() local a = ataxiaTemp.chainAlias and ataxiaTemp.chainAlias.lvmove; return tostring(a and a.text) end

local ok, err = pcall(function()

describe("1. a refusal starts no clock", function()
  -- 2026-12-22 09:28:13.855: "38% ... NOT leaving: we already left one room"; the alarms at 44, 40 and 30% were held until the leap of 15.866.
  local function refused()
    fight(TWO)
    spent()
    hits(3, 2700)
    pct(51)
    sent, rows = {}, {}
    S.onVitals()
    expect(rowsOf("hold", "NOT leaving: we already left one room")).toBe(1)
    expect(#sent).toBe(0)
  end
  it("refused at 51%, a lethal hit 0.5 s later at 12%: out on that prompt, and once", function()
    refused()
    clock = clock + 0.5
    healthLost(3643, "physical cutting")
    pct(12)
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(chain()).toContain("leap e")
    local n = moves()
    for _ = 1, 8 do clock = clock + 0.2; S.onVitals() end -- the next prompts, the leap in the queue: no second one
    expect(moves()).toBe(n)
    expect(rowsOf("leap", "")).toBe(1)
  end)
  it("one row a second, with Roll Hide, a cooling panic and a lock forming too", function()
    refused()
    rows = {}
    for _ = 1, 9 do clock = clock + 0.1; S.onVitals() end
    expect(#rows).toBe(0)
    clock = clock + 0.2; S.onVitals()
    expect(rowsOf("hold", "NOT leaving")).toBe(1)
    fight(TWO)
    S.pursuedAt = clock
    mnemRollHide, S._lastPanicAt = true, clock - 3
    S.noTactics[200] = true
    local lock = ataxia_lockStage
    ataxia_lockStage = function() return 1 end
    pct(20)
    rows = {}

    cfg.swarm.leaveLow = 0 -- two here at 20%: S._lowCrowd would leave on the first prompt
    for _ = 1, 9 do clock = clock + 0.1; S.onVitals() end
    ataxia_lockStage = lock
    expect(rowsOf("hold", "but the last panic was")).toBe(1)
    expect(rowsOf("hold", "PRE-LOCK") <= 1).toBeTrue()
    expect(#rows <= 4).toBeTrue()
  end)
  it("the tick's refusal too: at 30% the swarm follows us; 0.3 s later that memory (45 s) has ended: out on that prompt", function()
    fight(TWO)
    cfg.swarm.leaveLow = 0 -- else S._lowCrowd lets us out before that memory ends
    S.pursuedAt = clock - 44.8
    pct(30)
    sent, rows = {}, {}
    expect(S.onTick()).toBeFalse()
    expect(rowsOf("hold", "NOT leaving: the swarm follows every retreat")).toBe(1)
    expect(S._lastEmergencyAt).toBeNil()
    clock = clock + 0.3
    S.onVitals()
    expect(S.state).toBe("pulling")
  end)
  it("no route out: the reset has run, so the clock stays: no second reset in 2 s (v4.7.314)", function()
    fight(TWO)
    MAP.rooms[200].exits = {}
    pct(30)
    local function pull() S.state, S.swarmRoom, S.funnelRoom, S.funnelAt = "funnel", 100, 200, clock end -- we hold this room
    pull(); sent, rows = {}, {}
    S.onVitals()
    expect(moves()).toBe(1); expect(S.state).toBe("idle")
    expect(rowsOf("hold", "no route out")).toBe(1)
    for _ = 1, 9 do clock = clock + 0.2; pull(); S.onVitals(); S.onTick() end
    expect(moves()).toBe(1)
    clock = clock + 0.3; pull(); S.onVitals()
    expect(moves()).toBe(2)
  end)
  it("our escape waits in the queue: each alarm holds and starts no clock, and when the move is lost the next prompt acts (09:28:05.6)", function()
    fight(LONE)
    hits(3, 3000)
    pct(60)
    gmcp.Char.Vitals.bal = "0"
    sent = {}
    S.onVitals()
    expect(S.state).toBe("pulling")
    local t0, n = clock, moves()
    for _ = 1, 14 do clock = clock + 0.2; hits(1, 1500); clock = clock - 0.6; S.onVitals() end
    expect(moves()).toBe(n)
    expect(S._lastEmergencyAt).toBe(t0)
    expect(rowsOf("hold", "the escape already under way has it") <= 3).toBeTrue()
    S._moveWatch.lost = "not started 1.0s after we could move, after 2 re-sends"
    clock = clock + 0.1
    S.onVitals()
    expect(rowsOf("act again", "is LOST")).toBe(1)
    expect(S._lastEmergencyAt).toBe(clock)
  end)
  it("the panic floor with the escape off and no shed ready: nothing sent, no clock", function()
    fight(LONE)
    cfg.swarm.escape = false
    mnemRollHide, S._lastPanicAt = true, clock - 3
    pct(20)
    sent = {}
    S.onVitals()
    expect(#sent).toBe(0)
    expect(S._lastEmergencyAt).toBeNil()
  end)
end)

describe("1b. two refusals on every prompt are two lines in 5 s, not one a second", function()
  it("the hit and run's and the ladder's", function()
    fight(TWO)
    cfg.swarm.hitRun = nil
    hits(3, 5000)                                         -- a sixth of our health in one attack: hit and run
    S.pursuedAt = clock                                   -- the swarm follows: neither may go
    pct(51)
    sent, rows, echoes, S._said = {}, {}, {}, nil
    for i = 1, 40 do
      clock = clock + 0.1
      if i % 5 == 0 then hits(1, 5000); clock = clock - 0.6 end
      S.onVitals()
    end
    expect(#sent).toBe(0)
    expect(rowsOf("hold", "NOT stepping out") > 0).toBeTrue()
    expect(rowsOf("hold", "NOT stepping out") <= 5).toBeTrue()
    expect(echoCount("NOT stepping out")).toBe(1)
    expect(echoCount("NOT leaving")).toBe(1)
  end)
end)

describe("2. one round of the denizens", function()
  it("1.5 s from ripple 50, 2 s below, and 2 with no ripple or no table", function()
    for rip, want in pairs({ [1] = 2, [12] = 2, [33] = 2, [49] = 2, [50] = 1.53, [54] = 1.53, [60] = 1.51 }) do
      M.run.ripple = rip
      expect(S.roundSec()).toBe(want)
    end
    M.run.ripple = nil
    expect(S.roundSec()).toBe(2)
    M.run.ripple = 60
    ataxiaMobs = nil
    expect(S.roundSec()).toBe(2)
    ataxiaMobs = MOBS
  end)
  -- 5.5 s of balance for a tumble in, three of them at 1500 each: 3 rounds are 13,500, 4 are 18,000.
  local THREE = { "a giant spider", "a giant spider", "a barrow bat" }
  local function landed(names, ripple)
    wade(names, ripple, 30000, 30900)
    S.onTick()
    expect(S.state).toBe("pulling")
    S.decorate("attack", ";", "purge;secrete camus;bite 477001")
    S.onVitals()
    ataxia.denizensHere = {}
    at(100)
    clock = clock + 0.5
    S.onTick()
    expect(S.state).toBe("funnel")
  end
  local function wayIn(ripple)
    landed(THREE, ripple)
    S.icyRooms = { [100] = true }
    for _, n in ipairs(THREE) do K.noteBlow(ataxiaBasher_mobKey(n), 1500, "blunt", clock) end
    health(16000, 30900)
    return S._tumbleInWhy(S._hitRun.kinds, S._hitRun.count, S._hitRunInVerb())
  end
  it("a tumble in at ripple 52 is 4 rounds, not 3: 16,000 health do not pay for it", function()
    expect(tostring(wayIn(52))).toContain("4 rounds of the 3")
    expect(wayIn(45)).toBeNil()
  end)
  it("the pull's hit: one round of 5000 of 30,765 is 8% a second at ripple 45 and 11% at 52", function()
    local function swing(ripple)
      wade({ "an elite Quisalis assassin" }, ripple, 25000, 30765)
      K.noteBlow(ataxiaBasher_mobKey("an elite Quisalis assassin"), 5000, "blunt", clock)
      ataxiaMobs = { beat = MOBS.beat }                 -- the blows by our own record only
      clock = clock + 6
      healthLost(4100, "physical cutting")
      clock = clock + 0.1
      S.onVitals()
      expect(S.pullHitPending()).toBeTrue()
      local cmd = ataxiaBasher_serpentBashing()
      ataxiaMobs = MOBS
      return cmd
    end
    expect(swing(45)).toBe(BITE)
    expect(swing(52)).toBe(GAR)
  end)
end)

describe("3. healed, the old alarm is over", function()
  -- 2026-12-23 12:25:36.454 "fully recovered (100%)", 36.526 "DYING FAST (100%)" and up again, 39.174 recovered once more.
  local function hover()
    fight(TWO, { out = true })
    hits(3, 4500)
    pct(55)
    sent, rows = {}, {}
    S.onVitals()
    expect(rowsOf("hover", "flying to recover")).toBe(1)
    gmcp.Room.Info.name = "Flying above a room"
    ataxia.denizensHere = {}
    S._noteAirborne()
    for _ = 1, 4 do clock = clock + 0.7; pct(60); S.onVitals() end -- the watchdog still fires up there
    expect((S.dyingFastRecent())).toBeTrue()
    clock = clock + 0.6
    pct(100)
    S.onTick()                                          -- the confirming DIAGNOSE
    clock = clock + 2
  end
  it("down at 100%, and the next prompts stay down", function()
    hover()
    S.onTick()
    expect(rowsOf("land and resume", "fully recovered")).toBe(1)
    gmcp.Room.Info.name = "a room"
    land(200, TWO)
    for _ = 1, 5 do clock = clock + 0.1; S.onVitals() end
    expect(S.state).toBe("idle")
    expect(rowsOf("hover", "flying to recover")).toBe(1)
    expect((S.dyingFastRecent())).toBeFalse()
  end)
  it("in lava the memory stays", function()
    hover()
    local lava = M.roomLava
    M.roomLava = function() return true end
    S._recoverEndHolds(true)
    M.roomLava = lava
    expect((S.dyingFastRecent())).toBeTrue()
  end)
  it("a ground recovery ends and the window is still extreme beside a denizen: the alarm is back on the next prompt, and we leave", function()
    fight({})
    spent()
    pct(80)
    S._recoverHere("a test")
    clock = clock + 2
    pct(96)
    S.onTick()                                          -- the confirming DIAGNOSE
    hits(3, 5200)
    S.onVitals()
    expect(S._dyingFastAt).toBe(clock)
    clock = clock + 0.2
    S.onTick()
    expect(S.state).toBe("idle")
    expect(rowsOf("land and resume", "fully recovered")).toBe(1)
    expect(S._dyingFastAt).toBeNil()
    land(200, LONE)
    clock = clock + 0.1
    sent = {}
    S.onVitals()
    expect(S._dyingFastAt).toBe(clock)
    expect(ataxiaTemp.dyingFastReal).toBe(clock)
    expect(S.state).toBe("pulling")
    expect(chain()).toContain("leap e")
  end)
end)

describe("4. an escape that has landed", function()
  -- 2026-12-23 14:11:52.233 the leap, 52.59 landed, 52.935 the boss beside us, 55.040 (55%) and 57.192 (45%) "the escape already under way has it".
  local t0
  local function leap(o)
    fight(LONE, o)
    hits(3, 3500)
    pct(o and o.hp or 55)
    sent, rows = {}, {}
    S.disengage("incoming damage")
    expect(S.state).toBe("pulling")
    t0 = clock
  end
  local function kills() healthLost(9500, "physical cutting"); pct(30) end -- the next blow like this one is death: the one retreat does not refuse
  it("a denizen beside us: 2.8 s after the leap the ladder decides again", function()
    leap()
    clock = t0 + 0.36; land(100)
    clock = t0 + 0.66; S.onTick()
    expect(S.state).toBe("funnel")
    clock = t0 + 0.70; land(100, LONE)
    S.onTick()
    clock = t0 + 1.30; pct(47); S.onVitals()
    expect(S._escapeOwns()).toBeTrue()
    clock = t0 + 2.81; kills()
    sent = {}
    S.onVitals()
    expect(S._escapeOwns() and S.swarmRoom == 100).toBeTrue() -- a new escape, out of this room
    expect(chain()).toContain("leap s")
    expect(moves() > 0).toBeTrue()
  end)
  it("not in the first 2 s: the disengage starts no clock, and the next prompts send no second escape", function()
    leap()
    clock = t0 + 0.36; land(100, LONE); kills()
    sent = {}
    for _ = 1, 7 do clock = clock + 0.2; S.onVitals(); S.onTick() end
    expect(moves()).toBe(0)
    expect(S.swarmRoom).toBe(200)
  end)
  it("a leap that still waits in the queue keeps it, beside the denizens we leave", function()
    leap()
    gmcp.Char.Vitals.bal = "0"
    kills()
    sent = {}
    for _ = 1, 30 do clock = clock + 0.2; S.onVitals() end
    expect(clock - t0 > 5).toBeTrue()
    expect(S._escapeOwns()).toBeTrue()
    expect(moves()).toBe(0)
  end)
  -- What a plain end at the landing would break: both arms out open the one retreat, so a second way out left a room that was quiet.
  it("a quiet room keeps it: no second way out, we heal here", function()
    leap({ hp = 30 })
    local arms = ataxiaBasher_weaponRefused
    ataxiaBasher_weaponRefused = function() return true, "both arms" end
    clock = t0 + 0.36; land(100)
    sent = {}
    for _ = 1, 20 do clock = clock + 0.3; S.onVitals(); S.onTick() end
    ataxiaBasher_weaponRefused = arms
    expect(moves()).toBe(0)
    expect(S.state).toBe("recovering")
    expect(S.recoverGround).toBeTrue()
    expect(MAP.current).toBe(100)
  end)
  -- The review of v4.7.847: a last-resort door (no way back is known, so there is no funnel room) into a room with denizens. The recovery that
  -- started there held our attacks and asked no way out for 2 s: the ride home went at 3.0 s, not at 1.6 s.
  local WRETCHES = { "an unsidhe wretch", "an unsidhe wretch", "an unsidhe wretch", "an unsidhe wretch" }
  local function anyDoor(order)
    fight(WRETCHES, { ripple = 45 })
    M.explore.fromRoom, M.explore.fromDir = nil, nil
    MAP.rooms[200].exits, MAP.rooms[100].exits = { east = 100 }, { south = 500 }
    MAP.rooms[100].visited = nil
    hits(3, 3500)
    pct(30)
    if order then ataxiaTemp.mnemOut = { at = clock, ripple = M.run.ripple, from = 200 } end   -- after fight(): it sets the clock and the ripple
    sent, rows = {}, {}
    S.disengage("incoming damage")
    expect(S.state).toBe("pulling")
    expect(S.funnelRoom).toBeNil()
    t0 = clock
  end
  it("through a last-resort door among denizens: no recovery there, and the next prompt can leave", function()
    anyDoor()
    ataxia.afflictions.webbed = true
    clock = t0 + 0.36; land(100, WRETCHES)
    clock = t0 + 0.9; S.onVitals(); S.onTick()
    expect(S.state).toBe("idle")
    expect(rowsOf("recover here", "")).toBe(0)
    sent = {}
    clock = t0 + 1.6; ataxia.afflictions.webbed = nil
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(S.swarmRoom).toBe(100)
    expect(chain()).toContain("leap s")
  end)
  it("a lock retreat that lands there keeps its way back: this is still where it landed, so no second one goes from here", function()
    anyDoor()
    S._lockReturn = { from = 200, at = clock, label = "PRE-LOCK" }
    ataxia.afflictions.webbed = true
    clock = t0 + 0.36; land(100, WRETCHES)
    clock = t0 + 0.9; S.onVitals(); S.onTick()
    expect(S.state).toBe("idle")
    expect(S._lockReturn and S._lockReturn.from).toBe(200)
    expect(S._lockReturn.landed ~= nil).toBeTrue()
  end)
  it("the player's own ESCAPE that lands there keeps its order, and heals", function()
    anyDoor(true)
    ataxia.afflictions.webbed = true
    clock = t0 + 0.36; land(100, WRETCHES)
    clock = t0 + 0.9; S.onTick()
    expect(S.state).toBe("recovering")
    expect(ataxiaTemp.mnemOut ~= nil).toBeTrue()
  end)
  it("the same door into a quiet room: we heal there", function()
    anyDoor()
    clock = t0 + 0.36; land(100)
    clock = t0 + 0.9; S.onVitals(); S.onTick()
    expect(S.state).toBe("recovering")
  end)
  it("landed outdoors in a quiet room at 30%: the first tick reads the landing, the next heals; no hover, no tick for the sweep", function()
    leap({ hp = 30 })                                   -- from indoors
    gmcp.Room.Info.details = {}
    clock = t0 + 0.36; land(100)
    sent = {}
    clock = t0 + 0.66
    expect(S.onTick()).toBeTrue()
    expect(S.state).toBe("funnel")
    clock = t0 + 2.4; S.onVitals()
    expect(S.onTick()).toBeTrue()
    expect(S.state).toBe("recovering")
    expect(S.recoverGround).toBeTrue()
    expect(sentHas("fly")).toBeFalse()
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
