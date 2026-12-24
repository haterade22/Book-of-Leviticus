-- test_funnel_and_swing_2026_12_24.lua -- the wait next door and the pull's hit (v4.7.846), from the wade of 2026-12-23 (OURS, Serpent, ripples 42 to 54):
--   1. a pull's hit is the garrote where our own record of the blows prices the room as hard; the first swing in a room is the first that WENT;
--   2. everyone who could follow us died next door: no more waiting, and no way back into an empty room; the reason of a whole 8 s window is a row;
--   3. the DIAGNOSE at the landing only when an affliction is tracked;
--   4. the hit's target is gone: no re-send carries that hit, and "in and out in one tick" is no lost move.
-- REAL code: ataxia/003, basher/001, 002, 003, 017, mnemosyne/003, 009, 018 (the harness of test_stay_and_fight_2026_12_23.lua), and the lines of
-- the record through the real patterns and bodies of the triggers 340, 351, mnemosyne/063 and /114, denizen_attacks_misc_lines/003, serpent/026.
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

local ok, err = pcall(function()

describe("1. the short swing by the blows we know (v4.7.846)", function()
  -- One row of the decision log: who stood there, one round of them all by our record, the attack that started the cycle, our health.
  local function row(o)
    wade(o.names, o.ripple, o.hp, o.max)
    for i, n in ipairs(o.names) do K.noteBlow(ataxiaBasher_mobKey(n), i == 1 and o.round - (o.other or 0) or o.other, "blunt", clock) end
    clock = clock + 6                                   -- no damage in the 5 s window but what comes now
    for _, h in ipairs(o.hits) do healthLost(h[1], h[2]) end
    clock = clock + 0.1
    S.onVitals()
    expect(S.state).toBe("pulling"); expect(S.pullHitPending()).toBeTrue()
    expect(ataxiaBasher_roomRatePct(1) <= 10).toBeTrue() -- the old rule: the bite
    local _, why = ataxiaBasher_serpentShortSwing()
    return ataxiaBasher_serpentBashing(), why
  end
  local ASSASSIN = "an elite Quisalis assassin"
  it("17:11:03: one round is ~9516 of 30,765 health: the garrote is the pull's hit", function()
    local cmd, why = row({ names = { ASSASSIN }, ripple = 51, round = 9516, hits = { { 1764, "physical cutting" }, { 2344, "physical blunt" } }, hp = 27272, max = 30765 })
    expect(cmd).toBe(GAR)
    expect(why).toContain("about 15% of our health a second by the blows we know of them (one round ~9516)")
  end)
  it("17:15:28: the same round after one blow of 4071: the garrote", function()
    expect((row({ names = { ASSASSIN }, ripple = 51, round = 9516, hits = { { 4071, "poison" } }, hp = 25263, max = 30765 }))).toBe(GAR)
  end)
  it("17:35:11: two of them, one round ~10624: the garrote", function()
    expect((row({ names = { "an agitated jaguar", "a shaggy water buffalo" }, ripple = 54, round = 10624, other = 4000, hits = { { 4651, "physical cutting" } },
      hp = 26114, max = 30765 }))).toBe(GAR)
  end)
  it("16:25:55: one round ~4169 of 31,610 is under the line: the bite stays", function()
    local cmd, why = row({ names = { "a chaos orb", "a Theran villager" }, ripple = 42, round = 4169, other = 1900, hits = { { 4368, "magical" } }, hp = 24035, max = 31610 })
    expect(cmd).toBe(BITE); expect(why).toBeNil()
  end)
  it("only a pull's hit asks the blows: a room we fight in place keeps the bite", function()
    wade({ ASSASSIN }, 51, 30000, 30765)
    K.noteBlow(ataxiaBasher_mobKey(ASSASSIN), 9516, "blunt", clock)
    expect(S.state).toBe("idle")
    expect(ataxiaBasher_serpentBashing()).toBe(BITE)
  end)
  it("16:35:44: the bloodshield went first; 1.67 s after we came in the swing is still the first: the garrote, and then the bite", function()
    local five = { "a manifested nightmare", "a one-eyed, convulsing priest", "a sneering psychopathic inmate", "a blood-spattered jester", "an unmoving man" }
    wade(five, 45, 31186, 31186)
    S.noTactics[200] = true                             -- "3 hit-and-run cycles made no progress": fought in place
    at(100)
    game("serpent/026_Bash_Swing_Gone.lua", "You slip behind a manifested nightmare and garrote it with your whip.") -- the last swing, in another room
    clock = clock + 6
    local t0 = clock
    at(200)                                             -- 16:35:42.417, the leap back in: no step of the sweep, so no mnemArrival
    clock = t0 + 0.263; healthLost(3105, "psychic")
    clock = t0 + 0.478; healthLost(1302, "physical cutting"); healthLost(1991, "magical"); healthLost(1969, "magical")
    clock = t0 + 0.739; healthLost(1448, "physical cutting")
    clock = t0 + 1.670; health(23390, 31186)
    expect(ataxiaTemp.mnemArrival).toBeNil()
    expect(S.pullHitPending()).toBeFalse()
    local short, why = ataxiaBasher_serpentShortSwing()
    expect(short).toBeTrue(); expect(why).toContain("the first swing where we take about 10% of our health a second (line 10%)")
    expect(ataxiaBasher_serpentBashing()).toBe(GAR)
    expect(ataxiaBasher_serpentBashing()).toBe(GAR)     -- a round that is only queued is not gone
    game("serpent/026_Bash_Swing_Gone.lua", "You sink your fangs into a manifested nightmare, injecting just the proper amount of camus.")
    expect(ataxiaBasher_serpentBashing()).toBe(BITE)
  end)
  it("in blackout the swing's own line does not come: its balance line ends the first swing (OURS, 2026-12-23 13:18:15)", function()
    wade({ ASSASSIN }, 51, 30000, 30765)
    local rate = ataxiaBasher_roomRatePct
    ataxiaBasher_roomRatePct = function() return 21 end
    clock = clock + 1
    game("825_Balance_Used.lua", "Balance used: 2.8s.")
    local seen = ataxiaBasher_serpentShortSwing()       -- no blackout: a balance line can be a tumble's
    ataxia.afflictions.blackout = true
    game("825_Balance_Used.lua", "Balance used: 2.8s.")
    local dark = ataxiaBasher_serpentShortSwing()
    ataxiaBasher_roomRatePct = rate
    expect(seen).toBeTrue(); expect(dark).toBeFalse()
  end)
  it("a look in the same room opens no new first swing; under dementia only the sweep's own step does", function()
    wade({ ASSASSIN }, 51, 30000, 30765)
    clock = clock + 1
    game("serpent/026_Bash_Swing_Gone.lua", "You sink your fangs into an elite Quisalis assassin, injecting just the proper amount of camus.")
    local rate = ataxiaBasher_roomRatePct
    ataxiaBasher_roomRatePct = function() return 21 end
    clock = clock + 1; S.onRoomInfo()
    local look = ataxiaBasher_serpentShortSwing()
    clock = clock + 1; gmcp.Room.Info.num = 999; S.onRoomInfo()
    local other = ataxiaBasher_serpentShortSwing()
    MAP.drActive = function() return true end
    local demented = ataxiaBasher_serpentShortSwing()
    ataxiaTemp.mnemArrival = { at = clock }
    local step = ataxiaBasher_serpentShortSwing()
    MAP.drActive, ataxiaBasher_roomRatePct = nil, rate
    expect(look).toBeFalse(); expect(other).toBeTrue(); expect(demented).toBeFalse(); expect(step).toBeTrue()
  end)
end)

-- 17:23, ripple 52: two giant spiders and a barrow bat, the count rule, out through the door of room 200 into 100.
local THREE = { "a giant spider", "a giant spider", "a barrow bat" }
local function landed(names, ripple, hp)
  wade(names or THREE, ripple or 52, hp or 30000, 30900)
  S.onTick()
  expect(S.state).toBe("pulling")
  S.decorate("attack", ";", "purge;secrete camus;bite 477001")
  S.onVitals()                                          -- the last prompt in there: who stands there
  local there = ataxia.denizensHere
  ataxia.denizensHere = {}
  at(100)
  sent = {}
  clock = clock + 0.5
  S.onTick()
  expect(S.state).toBe("funnel")
  return there
end

describe("2. everyone who could follow us died next door (v4.7.846)", function()
  local function follow(there) ataxia.denizensHere = there; clock = clock + 0.7; S.onTick(); expect(S.peakFollowers).toBe(3) end
  local function kill(id, name) ataxia.denizensHere[id] = nil; slain(name) end
  it("17:23:35: the third of the three died: on with the sweep in 0.4 s, not after 8 s, and not back into the empty room", function()
    local mode = nil
    local there = landed()
    S.mode = "wall"                                     -- their door is walled: the window of 8 s
    expect((S._funnelWindow())).toBe(8)
    follow(there)
    kill(477002, "a giant spider")                      -- the blade kills the OTHER spider: the basher's target is still 477001
    clock = clock + 1.1
    kill(477001, "a giant spider"); target = 477003
    S.onTick()
    expect((S._funnelWindow())).toBe(8)                 -- the bat still lives
    clock = clock + 4
    S.onTick()
    timers = {}
    kill(477003, "a barrow bat")
    expect(#timers > 0 and timers[#timers].sec <= 0.41).toBeTrue()
    local w, why = S._funnelWindow()
    expect(w).toBe(0); expect(why).toBe("all of them followed us and died here")
    clock, sent = clock + 0.4, {}
    timers[#timers].fn()
    expect(S.state).toBe("idle"); expect(S._hitRun).toBeNil()
    expect(rowsOf("go on", "all of them followed us and died here: on with the sweep")).toBe(1)
    expect(sentHas("setalias lvmove")).toBeFalse()
    expect(rowsOf("back in", "")).toBe(0)
  end)
  it("one of the three did not come: the whole wait, however many others die here", function()
    local there = landed()
    S.mode = "wall"
    follow(there)
    kill(477001, "a giant spider"); kill(477003, "a barrow bat")
    slain("a manifested nightmare"); slain("a barrow bat")
    ataxia.denizensHere = {}
    expect((S._funnelWindow())).toBe(8)
    clock = clock + 3
    expect(S.onTick()).toBeTrue(); expect(S.state).toBe("funnel")
  end)
  it("a kill in another room, and the kills of the last trip, do not count", function()
    local there = landed()
    S.mode = "wall"
    S.onSlain(477001, "a giant spider", true); S.onSlain(477002, "a giant spider", true); S.onSlain(477003, "a barrow bat", true)
    expect((S._funnelWindow())).toBe(8)
    follow(there)
    kill(477002, "a giant spider"); kill(477001, "a giant spider")
    S._enterFunnel(); S.mode = "wall"                   -- the next landing
    ataxia.denizensHere = {}
    slain("a barrow bat")
    expect((S._funnelWindow())).toBe(8)
  end)
  it("then nothing marks that room as one with a denizen left alive, so the next escape may use its door", function()
    local there = landed()
    follow(there)
    ataxiaTemp.escapeBound = { ripple = 52, rooms = { [200] = { armed = true, leftId = "477002", leftCount = 3, leftLanded = true, leftAt = clock } } }
    expect(S._leftAlive(200)).toBeTrue()
    kill(477001, "a giant spider"); kill(477001, "a giant spider"); kill(477003, "a barrow bat") -- 477002 died as a cleave's victim
    ataxia.denizensHere = {}
    clock = clock + 0.4; S.onTick()
    expect(S.state).toBe("idle")
    expect(S._leftAlive(200)).toBeFalse()
    expect(S._stayedLately(200)).toBeNil()
  end)
  it("one of the same kind that never stood in there does not count for one that did not follow", function()
    local there = landed()
    S.mode = "wall"
    expect(type(S._hitRun.seen)).toBe("table")
    ataxia.denizensHere = { [477001] = there[477001], [477003] = there[477003], [478000] = "a giant spider" } -- 478000 walked in from elsewhere
    clock = clock + 0.7; S.onTick(); S.onVitals()
    ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 100, clock
    S._noteRoomIds()
    expect(ataxiaTemp.mnemRoomIds.ids["478000"] or ataxiaTemp.mnemRoomIds.ids[478000]).toBeTrue()
    kill(478000, "a giant spider"); kill(477001, "a giant spider"); kill(477003, "a barrow bat")
    expect(S._funnelAllDead()).toBeFalse()              -- 477002 still stands in there
    expect((S._funnelWindow())).toBe(8)
  end)
  it("without a cycle the count is the one of the pull's start, so nobody is declared dead by it", function()
    local there = landed()
    follow(there)
    S._hitRun = nil
    kill(477002, "a giant spider"); kill(477001, "a giant spider"); kill(477003, "a barrow bat")
    ataxia.denizensHere = {}
    expect(S._funnelAllDead()).toBeFalse()
  end)
  it("hurt, we heal next door first: the sweep's own rule", function()
    local there = landed()
    follow(there)
    kill(477002, "a giant spider"); kill(477001, "a giant spider"); kill(477003, "a barrow bat")
    health(18000, 30900)
    clock = clock + 0.4
    expect(S.onTick()).toBeTrue()
    expect(S.state).toBe("recovering")
  end)
  it("the reason of a whole window is a row: once a window, and again after a fight here (16:35, Dreambound)", function()
    local there = landed()
    M.runHasAffix = function(n) return n == "Dreambound" end
    S.mode, rows = "wall", {}
    S.onTick(); clock = clock + 1; S.onTick()
    expect(rowsOf("hold", "the whole 8 s next door: a nightmare can form and follow")).toBe(1)
    follow(there)
    ataxia.denizensHere = {}
    clock = clock + 1; S.onTick()
    expect(rowsOf("hold", "the whole 8 s next door: a nightmare can form and follow")).toBe(2)
    clock = clock + 20; S.onTick()                      -- nobody looked in between: the window's end says it too, but not twice
    expect(rowsOf("hold", "the whole 8 s next door")).toBe(2)
  end)
  it("the landing itself says it, and a window that may end early says nothing", function()
    wade(THREE, 52, 30000, 30900)
    M.runHasAffix = function(n) return n == "Dreambound" end
    S.onTick(); S.decorate("attack", ";"); S.onVitals(); S.mode = "wall"
    ataxia.denizensHere = {}; at(100); S.onTick()
    expect(rowsOf("hold", "the whole 8 s next door: a nightmare can form and follow")).toBe(1)
    landed(); S.mode = "wall"
    for _, k in ipairs({ "giant spider", "barrow bat" }) do K.noteBlow(k, 1500, "blunt", clock) end
    rows = {}; clock = clock + 0.3; S.onTick()
    expect(rowsOf("hold", "the whole 8 s")).toBe(0)
  end)
end)

describe("3. the DIAGNOSE at the landing (v4.7.846; v4.7.390 sent it each time)", function()
  local lock = { ataxia_lockStage, ataxia_lockComponents }
  ataxia_lockComponents = function()
    local c, a = {}, ataxia.afflictions
    for _, k in ipairs({ "asthma", "slickness", "anorexia" }) do if a[k] then c[#c + 1] = k:sub(1, 3) end end
    return c
  end
  ataxia_lockStage = function() local n = #ataxia_lockComponents(); return n < 2 and 0 or n - 1 end
  -- Out of the room with `affs` tracked at the landing, and `K` blows of 1500 known.
  local function out(affs)
    wade(THREE, 52, 30000, 30900)
    for _, k in ipairs({ "giant spider", "barrow bat" }) do K.noteBlow(k, 1500, "blunt", clock) end
    S.onTick(); S.decorate("attack", ";"); S.onVitals()
    ataxia.denizensHere = {}; at(100)
    ataxia.afflictions, sent = affs, {}
    clock = clock + 0.5
    S.onTick()
    expect(S.state).toBe("funnel")
  end
  it("nothing tracked: the look alone, and no equilibrium spent", function()
    out({})
    expect(sentCount("ql")).toBe(1); expect(sentCount("diagnose")).toBe(0)
    out({ blindness = true, deafness = true, unknown = 0 })
    expect(sentCount("diagnose")).toBe(0)
    expect(S._hitRunNeedMet(S._hitRun) ~= nil).toBeTrue()
  end)
  it("a phantom that holds S._hitRunNeedMet, a hidden count, a lock that holds S._hitRunReady: one DIAGNOSE, as before", function()
    out({ weariness = true })
    expect(sentCount("diagnose")).toBe(1)
    expect(S._hitRunNeedMet(S._hitRun)).toBeNil()       -- the phantom holds it...
    ataxia.afflictions = {}                             -- ...the game's list clears it
    expect(S._hitRunNeedMet(S._hitRun)).toContain("no heal needed")
    out({ unknown = 2 })
    expect(sentCount("diagnose")).toBe(1)
    out({ asthma = true, slickness = true })
    expect(sentCount("diagnose")).toBe(1)
    ataxiaTemp.healthSipAt = clock
    local ready, why = S._hitRunReady()
    expect(ready).toBeFalse(); expect(why).toContain("curing first")
    ataxia.afflictions = {}
    expect((S._hitRunReady())).toBeTrue()
  end)
  it("a phantom that comes after the landing: the wait ends at 12 s and the recovery asks the game", function()
    out({})
    ataxia.afflictions = { asthma = true, slickness = true }
    clock = clock + 5; S.onTick()
    expect(S.state).toBe("funnel"); expect(sentCount("diagnose")).toBe(0)
    clock = clock + 8; S.onTick()
    expect(S.state).toBe("recovering"); expect(sentCount("diagnose")).toBe(1)
  end)
  ataxia_lockStage, ataxia_lockComponents = lock[1], lock[2]
end)

describe("4. the hit's target is gone (v4.7.846)", function()
  local RUN, GONE = "[System]: Running queued free command: LVMOVE", "Nothing can be seen here by that name."
  local function ran() game("mnemosyne/114_Escape_Move_Answer.lua", RUN) end
  local function gone(text) game("denizen_attacks_misc_lines/003_Target_Not_Here.lua", text or GONE) end
  local function exits(text) game("mnemosyne/063_Room_Exits_Line.lua", text or "You see exits leading northeast and northwest.") end
  -- Next door, healed, the entry (in, bite, out) queued: 16:54:45.177.
  -- `all`: whoever we saw in there stays a target for the next way in (v4.7.849); else 477001 alone.
  local function entry(all)
    landed()
    for _, k in ipairs({ "giant spider", "barrow bat" }) do K.noteBlow(k, 1500, "blunt", clock) end
    ataxiaTemp.healthSipAt = clock + 1
    clock = clock + 2.5
    sent, rows, timers = {}, {}, {}
    S.onTick()
    expect(S.state).toBe("pulling"); expect(S._hitRun.inHit).toBeTrue()
    expect(sentHas("bite 477001")).toBeTrue()
    expect(S.pulls[200]).toBe(2)
    if not all then S._hitRun.seen = { [477001] = true } end
    clock = clock + 0.3
    sent, rows, timers = {}, {}, {}
  end
  local function spent() return S._hitRun.gone ~= nil and S._hitRun.gone[477001] ~= nil end
  it("16:54:45: in, no target, out in one tick: next door at once, the way back decides again and carries no bite", function()
    entry()
    ran(); exits(); gone(); exits("You see exits leading north, southeast, and south.")
    expect(S.state).toBe("funnel"); expect(S._hitRun.inHit).toBeNil(); expect(spent()).toBeTrue()
    expect(S._hitRun.inHitLost).toBeNil(); expect(S.pulls[200]).toBe(1); expect(S._moveWatch).toBeNil()
    expect(ataxiaTemp.swarmHold).toBeNil(); expect(ataxiaTemp.escapeMode).toBeNil()
    expect(rowsOf("in and out", "the hit's target was gone, and we are next door again")).toBe(1)
    expect(timers[#timers].sec <= 0.11).toBeTrue()
    clock = clock + 0.1
    timers[#timers].fn()
    expect(S.state).toBe("reenter")
    expect(sentHas("setalias lvmove stand/")).toBeTrue(); expect(sentHas("bite")).toBeFalse()
    expect(rowsOf("resend move", "")).toBe(0)
  end)
  it("each proof alone is missing: it is not called through, and the move watch's re-send carries no bite", function()
    local function notThrough(play)
      entry(); play()
      expect(S.state).toBe("pulling"); expect(S._hitRun.inHit).toBeTrue()
      expect(spent()).toBeTrue()                        -- the note alone
      gmcp.Char.Vitals.bal = "1"; MAP.current, MAP.drActive = 100, nil
      S._checkMoveWatch(); clock = clock + 1.1; sent = {}
      S._checkMoveWatch()
      expect(sentHas("bite")).toBeFalse()
      expect(S.state).toBe("reenter"); expect(sentHas("setalias lvmove stand/")).toBeTrue()
    end
    notThrough(function() ran(); gone(); exits(); exits() end)      -- the step in was refused: no room before the hit
    notThrough(function() ran(); exits(); gone() end)               -- no room after it
    notThrough(function() ran(); exits(); gone(); gmcp.Char.Vitals.bal = "0"; exits() end)
    notThrough(function() ran(); exits(); gone(); clock = clock + 0.5; exits() end)
    notThrough(function() exits(); gone(); exits() end)             -- the entry has not run
    notThrough(function() ran(); exits(); gone(); MAP.drActive = function() return true end; exits() end)
    for _, where in ipairs({ 200, 4711 }) do                        -- the map stands in the swarm room, or elsewhere
      notThrough(function() ran(); exits(); gone(); MAP.current = where; exits(); expect(ataxiaTemp.swarmHold).toBeTrue() end)
    end
  end)
  it("the re-send that carries no hit holds no round back either (2026-12-21 11:51:48)", function()
    entry()
    ran(); gone()
    expect(ataxiaTemp.swarmHold).toBeTrue()
    S._checkMoveWatch(); clock = clock + 1.1
    S._checkMoveWatch()
    expect(S.state).toBe("reenter")
    expect(ataxiaTemp.swarmHold).toBeNil()
  end)
  it("each of the game's wordings ends the hit, also when the step in took the balance and we stand in there", function()
    for _, text in ipairs({ "You detect nothing here by that name.", "You cannot see that being here.", "I do not recognise anything called that here." }) do
      entry(); ran(); at(200); S.onVitals()
      expect(S._hitRun.arrivedIn ~= nil).toBeTrue()
      gone(text); exits()
      expect(spent()).toBeTrue(); expect(S.state).toBe("pulling")
      expect(S.onTargetMissing()).toBeFalse()           -- the same one is noted once
    end
  end)
  it("v4.7.849: the way back in and the re-send bite another that we saw in there, never the missing one", function()
    entry(true)
    ran(); exits(); gone(); exits("You see exits leading north, southeast, and south.")
    expect(S.state).toBe("funnel"); expect(spent()).toBeTrue()
    clock = clock + 0.1
    timers[#timers].fn()
    expect(S.state).toBe("pulling")
    expect(sentHas("bite 477001")).toBeFalse()
    local who = tonumber(S._hitRun.aim)
    expect(who ~= 477001 and S._hitRun.seen[who]).toBeTrue()
    expect(sentHas("bite " .. who)).toBeTrue()
    expect(rowsOf("in, hit, out", "left out: at ")).toBe(1)
    entry(true)
    ran(); gone(); exits(); exits()
    gmcp.Char.Vitals.bal = "1"; MAP.current, MAP.drActive = 100, nil
    S._checkMoveWatch(); clock = clock + 1.1; sent = {}
    S._checkMoveWatch()
    expect(S.state).toBe("pulling"); expect(sentHas("bite 477001")).toBeFalse(); expect(sentHas("bite " .. S._hitRun.aim)).toBeTrue()
  end)
  it("16:35:41: a round that was held and runs next door says nothing of the target in there", function()
    wade(THREE, 52, 30000, 30900)
    S.onTick(); S.decorate("attack", ";", "bite 477001")
    ataxia.denizensHere = {}; at(100)
    gone("You detect nothing here by that name.")
    expect(S._hitRun.hit).toBe("bite 477001"); expect(S._hitRun.gone).toBeNil()
    MAP.current = 200; gone()
    expect(spent()).toBeTrue()                          -- the same line in there does
  end)
  it("no cycle: both lines do nothing", function()
    wade(THREE, 52, 30000, 30900)
    expect(S.onTargetMissing()).toBeFalse(); expect(S.onEntryExits()).toBeFalse()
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
