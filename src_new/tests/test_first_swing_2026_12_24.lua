-- test_first_swing_2026_12_24.lua -- the way out is decided before the first swing (v4.7.848), from the wades of 2026-12-21 to 23 (OURS):
--   1. a crowd is pulled on the first prompt of a visit, so the FIRST swing carries the step out (the tick came 0.5 s later: a second swing);
--   2. the way back in ends on its first prompt, for the same reason;
--   3. a room that our records call deadly is fought hit and run at every ripple (2026-12-23 13:43:23, ripple 19: 201% of our health in 10 s);
--   4. the pull remembers the target that its swing really hit;
--   5. the first round of a visit asks for itself, for the visits in which our vitals come only after it (26 of 72);
--   6. the pull's hit may be the rider that hits the room, Death Stare first;
--   7. what the review of v4.7.848 found; and from a boss alone with us the step goes before a tumble of 4 s.
-- The numbers: kb/mechanics/deadly-rooms.md. REAL code: ataxia/003, basher/001, 002, 003, 017, 020, 021, mnemosyne/003, 009, 018
-- (the harness of test_funnel_and_swing_2026_12_24.lua).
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
load(SCR .. "basher/014_Dead_Breath.lua")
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

-- The arrival as the game sends it: Room.Info, the list, then the prompt (S.onVitals); the first attack goes out behind that prompt.
local THREE = { "a giant spider", "a giant spider", "a barrow bat" }
local function arrive(names, ripple, o)
  o = o or {}
  wade(names or THREE, ripple or 12, o.hp or 11000, o.max or 11305)
  at(100); clock = clock + 5
  local here = ataxia.denizensHere
  ataxia.denizensHere = {}
  at(200)
  ataxia.denizensHere = here
  ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 200, clock
  rows, sent = {}, {}
end
local function swing() return S.decorate("queue addclearfull freestand stand;garrote 477001", ";", "garrote 477001") end
local OUT = "queue addclear free lvmove"
local function mobs(fn)
  ataxiaMobs = {}
  dofile(SCR .. "basher/020_Denizen_Blows_Data.lua")
  dofile(SCR .. "basher/021_Denizen_Blows.lua")
  local okM, errM = pcall(fn)
  ataxiaMobs = nil
  if not okM then error(errM, 0) end
end

local ok, err = pcall(function()

describe("1. a crowd is pulled before the first swing", function()
  it("ripple 12, three of them: decided on the arrival's prompt, and the first swing carries the step out", function()
    arrive()
    S.onVitals()
    expect(S.state).toBe("pulling"); expect(S._hitRun).toBeNil()
    expect(swing()).toContain(OUT)
    expect(sentHas("setalias lvmove")).toBeTrue()
    expect(S.onTick()).toBeTrue()                       -- the tick 0.5 s later starts nothing new
    expect(S.pulls[200]).toBe(1)
  end)
  it("the control: two of them are no crowd, the swing goes alone", function()
    arrive({ "a giant spider", "a barrow bat" })
    S.onVitals()
    expect(S.state).toBe("idle")
    expect(swing():find(OUT, 1, true)).toBeNil()
  end)
  it("once a visit, and only in its first second: after that the tick decides", function()
    arrive()
    local here = ataxia.denizensHere
    ataxia.denizensHere = { [477001] = "a giant spider" }
    S.onVitals()                                        -- looked: one denizen
    ataxia.denizensHere = here
    clock = clock + 0.2; S.onVitals()
    expect(S.state).toBe("idle")
    S.onTick(); expect(S.state).toBe("pulling")
    arrive(); clock = clock + 1.1
    S.onVitals(); expect(S.state).toBe("idle")
    arrive(); clock = clock + 0.9
    S.onVitals(); expect(S.state).toBe("pulling")
  end)
  it("no list of this room yet: the look waits for it", function()
    arrive()
    ataxiaTemp.denizensRoom = 100
    S.onVitals(); expect(S.state).toBe("idle")
    ataxiaTemp.denizensRoom = 200; clock = clock + 0.1
    S.onVitals(); expect(S.state).toBe("pulling")
  end)
  it("the sweep's step is landing, the boon screen, a bond, the Magi kite, a room without tactics: nothing starts here", function()
    local cases = {
      moving = function() M.explore.moving = { dir = "w" } end,
      screen = function() M._navRefusal = function() return "the boon screen is open" end end,
      bound = function() ataxia.afflictions = { transfixation = true } end,
      notactics = function() S.noTactics[200] = true end,
      off = function() cfg.swarm.enabled = false end,
    }
    for name, set in pairs(cases) do
      arrive(); set()
      S.onVitals()
      expect(name .. " " .. tostring(S.state)).toBe(name .. " idle")
    end
    arrive()
    local active = K.active
    K.active = function() return true end
    S.onVitals()
    K.active = active
    expect(S.state).toBe("idle")
  end)
  it("no way back known yet: the room is not written off, and the tick asks again", function()
    arrive()
    local exits = MAP.rooms[200].exits
    MAP.rooms[200].exits = {}
    S.onVitals()
    expect(S.state).toBe("idle"); expect(S.noTactics[200]).toBeNil()
    MAP.rooms[200].exits = exits; clock = clock + 0.5
    S.onTick()
    expect(S.state).toBe("pulling")
  end)
  it("low health: the ladder decides, not the pull", function()
    arrive(nil, nil, { hp = 3000 })
    S.onVitals()
    expect(S._escaping ~= nil or S.state ~= "pulling").toBeTrue()
    expect(rowsOf("pull", "")).toBe(0); expect(rowsOf("pull and wall", "")).toBe(0)
  end)
end)

describe("2. the way back in ends on its first prompt", function()
  local function back(hitrun)
    arrive()
    S.onVitals(); swing()
    if hitrun then S._hitRun = { room = 200, count = 3, at = clock, why = "x" } end
    local there = ataxia.denizensHere
    ataxia.denizensHere = {}; clock = clock + 2; at(100)
    ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 100, clock
    S.onTick(); S.onVitals()                            -- landed next door, nobody came
    expect(S.state).toBe("funnel")
    clock = clock + 5; S._beginReenter()
    expect(S.state).toBe("reenter")
    clock = clock + 1; at(200); ataxia.denizensHere = there
  end
  it("a pull's and a hit and run's: idle at once, and the next pull is decided before the first swing", function()
    for _, hr in ipairs({ false, true }) do
      back(hr)
      S.onVitals()
      expect(S.state).toBe("reenter")                   -- the list is still the one of next door
      ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 200, clock
      S.onVitals()
      expect(S.state).toBe("pulling"); expect(S._hitRun).toBeNil()
      expect(swing()).toContain(OUT)
      expect(S.pulls[200]).toBe(2)
    end
  end)
  it("not while the step is on its way, and not in another room", function()
    back()
    ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 200, clock
    M.explore.moving = { dir = "w" }
    S.onVitals(); expect(S.state).toBe("reenter")
    M.explore.moving = nil
    at(100); ataxiaTemp.denizensRoom = 100
    S.onVitals(); expect(S.state).toBe("reenter")
  end)
end)

describe("3. a room that our records call deadly is fought hit and run at every ripple", function()
  local TOADS = { "a massive swamp python", "a massive swamp python", "a fungal toad" }
  it("2026-12-23 13:43:23, ripple 19, 11,305 health: two pythons and a toad, before their first blow", function()
    mobs(function()
      arrive(TOADS, 19, { hp = 11305 })
      S.onVitals()
      expect(S._hitRun ~= nil).toBeTrue()
      expect(rowsOf("hit and run", "who stands here deals about 2")).toBe(1)
      expect(rowsOf("hit and run", "of our health in 10 s")).toBe(1)
      expect(swing()).toContain(OUT)
      expect((S._hitRunStill(200))).toBeTrue()          -- next door it still is: by who stood there
      S._hitRun.kinds = { "a fungal toad" }
      expect((S._hitRunStill(200))).toBeFalse()
    end)
  end)
  it("not one toad, not the boss, not for the alarm, not with leaveRate 0", function()
    mobs(function()
      arrive({ "a fungal toad" }, 19, { hp = 11305 }); expect((S._hitRunWhy())).toBeFalse()
      arrive(TOADS, 19, { hp = 11305 })
      expect((S._hitRunWhy())).toBeTrue()
      expect((S._hitRunWhy(true))).toBeFalse()
      M.run.boss = "a fungal toad"
      expect((S._hitRunWhy())).toBeFalse()
      M.run.boss = nil
      cfg.swarm.leaveRate = 0
      expect((S._hitRunWhy())).toBeFalse()
    end)
  end)
  it("two that we can stand against stay a fight (S._standsIn is asked first)", function()
    mobs(function()
      arrive({ TOADS[1], TOADS[2] }, 19, { hp = 8000, max = 8000 })
      expect((S._knownDeadly())).toBeTrue()
      local stands = S._standsIn
      S._standsIn = function() return true, "we stand" end
      local go, why, how = S._hitRunWhy()
      S._standsIn = stands
      expect(go).toBeFalse(); expect(why).toBe("we stand"); expect(how).toBe("stands")
    end)
  end)
end)

local hps = {}
ataxiaBasher_dsGet = function(id) return hps[id] and { hpp = hps[id] } or nil end
describe("4. the pull remembers the target its swing really hit", function()
  it("a round built before anybody read its health: 100%, so the first reading is progress", function()
    arrive()
    hps = {}
    ataxiaBasher_attack()
    expect(S.entrySnap[200].id).toBe(477001); expect(S.entrySnap[200].hp).toBe(100)
    hps[477001] = 60
    expect(S._pullProgress(200, 3, 0)).toBeTrue()
  end)
  it("decided with the last room's target: the chip on the new one is progress, and the budget comes back", function()
    arrive()
    hps = {}
    target = 999
    S.onVitals()
    expect(S.entrySnap[200].id).toBeNil()               -- 999 is not in here (v4.7.849)
    target = 477001                                     -- the basher picks behind the prompt
    swing()
    expect(S.entrySnap[200].id).toBe(477001); expect(S.entrySnap[200].hp).toBe(100)
    hps[477001] = 83
    expect(S._pullProgress(200, 3, 0)).toBeTrue()
    expect(S.pulls[200]).toBe(0)
  end)
  it("the control: the same target keeps the health it had, so no chip is no progress", function()
    arrive()
    hps = { [477001] = 60 }
    S.onVitals(); hps[477001] = 55; swing()               -- battlerage took 5 in between
    expect(S.entrySnap[200].hp).toBe(60)
    hps[477001] = 60
    expect(S._pullProgress(200, 3, 0)).toBeFalse()
  end)
end)

-- Our vitals do not always come between the room and the first attack (26 of 72): the round asks for itself (basher/001 attackRound, S.firstLook).
describe("5. the first round of a visit asks before it is built", function()
  local TOADS = { "a massive swamp python", "a massive swamp python", "a fungal toad" }
  local function firstRound() for _, c in ipairs(sent) do if has(c, "queue addclearfull") and has(c, " 477001") then return c end end return "no round" end
  it("a crowd, and no vitals since the room changed: the real round carries the pull's step", function()
    arrive()
    ataxiaBasher_attack()
    expect(S.state).toBe("pulling")
    expect(firstRound()).toContain(OUT)
  end)
  it("the deadly room of 2026-12-23 13:43:23: the real round carries the hit and run's step", function()
    mobs(function()
      arrive(TOADS, 19, { hp = 11305 })
      ataxiaBasher_attack()
      expect(S._hitRun ~= nil).toBeTrue()
      expect(firstRound()).toContain(OUT)
    end)
  end)
  it("the way back in: the round ends it and carries the next step", function()
    arrive()
    S.state, S.swarmRoom = "reenter", 200
    ataxiaBasher_attack()
    expect(S.state).toBe("pulling")
    expect(firstRound()).toContain(OUT)
  end)
  it("the control: two of them, the round goes alone", function()
    arrive({ "a giant spider", "a barrow bat" })
    ataxiaBasher_attack()
    expect(S.state).toBe("idle")
    expect(firstRound()).toContain(" 477001")
    expect(firstRound():find(OUT, 1, true)).toBeNil()
  end)
  it("once a visit, and only in its first second", function()
    arrive({ "a giant spider" })
    S.firstLook()
    ataxia.denizensHere = { [477001] = THREE[1], [477002] = THREE[2], [477003] = THREE[3] }
    ataxiaTemp.mnemPullLookAt = nil
    clock = clock + 0.2
    expect(S.firstLook()).toBeFalse(); expect(S.state).toBe("idle")
    arrive(); clock = clock + 1.1
    expect(S.firstLook()).toBeFalse(); expect(S.state).toBe("idle")
    arrive(); clock = clock + 0.9
    expect(S.firstLook()).toBeTrue(); expect(S.state).toBe("pulling")
    mobs(function()                                    -- the hit and run has no age of its own
      arrive(TOADS, 19, { hp = 11305 }); clock = clock + 1.1
      expect(S.firstLook()).toBeFalse(); expect(S._hitRun).toBeNil()
    end)
  end)
  it("not while a step of ours is landing, not with the tactics off, not in the middle of another tactic; an old list waits", function()
    local cases = {
      moving = function() M.explore.moving = { dir = "w" } end,
      off = function() cfg.swarm.enabled = false end,
      funnel = function() S.state = "funnel" end,
      list = function() ataxiaTemp.denizensRoom = 100 end,
    }
    for name, set in pairs(cases) do
      arrive(); set()
      expect(name .. " " .. tostring(S.firstLook())).toBe(name .. " false")
      expect(name .. " " .. tostring(ataxiaTemp.mnemFirstLookAt)).toBe(name .. " nil")
      expect(S.state == "pulling").toBeFalse()
    end
  end)
  it("when the step goes without a hit, there is no round", function()
    arrive()
    local look = S.firstLook
    for _, hold in ipairs({ "swarmHold", "escapeMode" }) do
      sent, rows = {}, {}
      S.firstLook = function() ataxiaTemp[hold] = true; return true end
      ataxiaBasher_attack()
      ataxiaTemp[hold] = nil
      expect(hold .. " " .. firstRound()).toBe(hold .. " no round")
    end
    S.firstLook = look
  end)
  it("an error in the look costs no round", function()
    arrive()
    local look = S.firstLook
    S.firstLook = function() error("x") end
    ataxiaBasher_attack()
    S.firstLook = look
    expect(firstRound()).toContain(" 477001")
  end)
  it("a shield round, a flee: no look (the danger level has spoken)", function()
    arrive()
    local level = ataxiaBasher_dangerLevel
    ataxiaBasher_dangerLevel = function() return "wait", "test" end
    ataxiaBasher_attack()
    expect(S.state).toBe("idle"); expect(ataxiaTemp.mnemFirstLookAt).toBeNil()
    mnemBravado = true                                 -- the shield does nothing: the round goes on, its reason stays the danger
    ataxiaBasher_dangerLevel = function() return "shield", "test" end
    ataxiaBasher_attack()
    ataxiaBasher_dangerLevel, mnemBravado = level, nil
    expect(firstRound()).toContain(" 477001")
    expect(S.state).toBe("idle"); expect(ataxiaTemp.mnemFirstLookAt).toBeNil()
  end)
end)

local TOADS = { "a massive swamp python", "a massive swamp python", "a fungal toad" }
describe("6. the pull's hit is the blow that hits the room", function()
  local function round() for _, c in ipairs(sent) do if has(c, "queue addclearfull") then return c end end return "no round" end
  local function boons(stare, breath)
    mnemDeathStare, mnemDeadBreath = stare, breath
    ataxiaTemp.belchAt, ataxiaTemp.belchPendingAt, ataxiaTemp.belchFouledRoom = nil, nil, nil
  end
  local function after() mnemDeathStare, mnemDeadBreath = nil, nil end
  it("Death Stare goes in the first round of a crowd and of a deadly pair, with the step out behind it", function()
    arrive(); boons(true)
    ataxiaBasher_attack()
    expect(S.state).toBe("pulling")
    expect(round()).toContain("consider 477001;" .. OUT)
    expect(has(round(), "bite")).toBeFalse()
    mobs(function()
      arrive({ TOADS[1], TOADS[2] }, 19, { hp = 7000, max = 8000 }); boons(true)
      ataxiaBasher_attack()
      expect(S._hitRun ~= nil).toBeTrue()
      expect(round()).toContain("consider 477001;" .. OUT)
      expect(S._hitRun.hit).toBeNil()                  -- the way back in repeats a swing, not the one kill
    end)
    after()
  end)
  it("the ripple's charge is spent: the swing is the hit, and the way back in keeps it", function()
    mobs(function()
      arrive(TOADS, 19, { hp = 11305 }); boons(true)
      ataxiaTemp.deathStareRipple, ataxiaTemp.deathStareUsed = ataxiaBasher_deathStareRipple(), true
      ataxiaBasher_attack()
      expect(has(round(), "consider")).toBeFalse()
      expect(round()).toContain(OUT)
      expect(S._hitRun.hit ~= nil).toBeTrue()
    end)
    after()
  end)
  it("the belch by its 3.4 s: with health for them, not without, not hidden, and not where the foul air is held back", function()
    local held = ataxiaBasher_areaHeld
    mobs(function()
      ataxiaMobs = { expect = function() return { blow = 1000, every = 3 } end }    -- three of them: 8.8% a second of 11,305
      local function belch(hp, o)
        o = o or {}
        arrive(nil, nil, { hp = hp }); boons(nil, true)
        ataxia.vitals.mp, ataxia.vitals.maxmp = 7788, 7788
        ataxiaBasher_areaHeld = function() return o.held == true end
        ataxia_healthHidden = o.hidden and function() return "recklessness" end or nil
        ataxiaTemp.swarmPullDir, S.state, S.swarmRoom = "e", "pulling", 200 -- the pull is under way
        return ataxiaBasher_pullHitRider(";", "Serpent")
      end
      expect(belch(11305)).toBe("belch")
      expect(math.floor(S._knownRate() * 10)).toBe(88)
      expect(belch((S.escapeLine() + 31) * 113.05)).toBe("belch")
      expect(belch((S.escapeLine() + 29) * 113.05)).toBeNil() -- 3.4 s cost 30%
      expect(belch(11305, { hidden = true })).toBeNil()
      expect(belch(11305, { held = true })).toBeNil()
    end)
    ataxiaBasher_areaHeld, ataxia_healthHidden = held, nil
    after()
  end)
  it("our own gas in that room: the next visits hit with the swing, another room and a minute later belch again", function()
    arrive(nil, nil, { hp = 11305 }); boons(nil, true); ataxiaTemp.belchLaidAt = nil
    ataxiaBasher_attack()
    expect(round()).toContain(";belch;" .. OUT)
    local function again(sec, set)
      clock = clock + sec
      arrive(nil, nil, { hp = 11305, keep = true }); boons(nil, true)
      if set then set() end
      ataxiaBasher_attack()
      return has(round(), ";belch;")
    end
    local at0 = clock
    local laid = { ataxiaTemp.belchLaidRoom, ataxiaTemp.belchLaidAt }          -- stamped at the pick
    for _, line in ipairs({ ataxiaBasher_belchLanded, ataxiaBasher_belchFouled }) do -- and by each of the game's two lines
      ataxiaTemp.belchLaidRoom, ataxiaTemp.belchLaidAt = nil, nil
      line(true)
      expect(ataxiaTemp.belchLaidRoom).toBe(200); expect(ataxiaTemp.belchLaidAt).toBe(at0)
    end
    local function keep(room) return function() ataxiaTemp.belchLaidRoom, ataxiaTemp.belchLaidAt = room or laid[1], clock - 20 end end
    expect(again(7, keep())).toBeFalse()
    expect(round()).toContain(" 477001")
    expect(again(7, keep(999))).toBeTrue()
    expect(again(7, function() ataxiaTemp.belchLaidRoom, ataxiaTemp.belchLaidAt = laid[1], clock - 61 end)).toBeTrue()
    expect(laid[1]).toBe(200); expect(laid[2]).toBe(at0)
    after()
  end)
  it("the deepfreeze as the hit: the swing has the next 6 s, also in the next room", function()
    arrive(nil, nil, { hp = 11305 })
    mnemWintersHeart = true
    ataxiaTemp.deepfreezeGapAt, ataxiaTemp.deepfreezePendingAt = nil, nil
    ataxiaTemp.swarmPullDir, S.state, S.swarmRoom = "e", "pulling", 200
    expect(ataxiaBasher_pullHitRider(";", "Infernal")).toBe("cast deepfreeze")
    ataxiaTemp.swarmPullDir, S.state = nil, "idle"
    clock = clock + 3.5; gmcp.Room.Info.num = 100
    expect(ataxiaBasher_deepfreezeRider(";", "Infernal")).toBe("")
    clock = clock + 3
    expect(ataxiaBasher_deepfreezeRider(";", "Infernal")).toContain("cast deepfreeze")
    gmcp.Room.Info.num, mnemWintersHeart = 200, nil
  end)
  it("not off balance, not prone, not without a pull; and every other owner of the equilibrium still shuts the gate", function()
    local function ask(set)
      arrive(); boons(true)
      ataxiaTemp.swarmPullDir, S.state, S.swarmRoom = "e", "pulling", 200
      if set then set() end
      local cmd = ataxiaBasher_pullHitRider(";", "Serpent")
      M._balEqUp = nil
      return cmd
    end
    expect(ask()).toBe("consider 477001")
    expect(ask(function() M._balEqUp = function() return false end end)).toBeNil()
    expect(ask(function() ataxia.afflictions = { prone = true } end)).toBeNil()
    expect(ask(function() ataxiaTemp.swarmPullDir = nil end)).toBeNil()
    local owns = ataxia_escapeOwnsEq
    expect(ask(function() ataxia_escapeOwnsEq = function() return true, "an escape", "escape" end end)).toBeNil()
    ataxia_escapeOwnsEq = owns
    after()
  end)
end)

describe("7. the review of v4.7.848, and the step before the tumble from a boss alone", function()
  local function held(boon) M._heldBoons = function() return boon and { [boon] = true } or {} end end
  it("a deadly room without Acrobat: we walk, because the tumble stays 4 s in there; with Acrobat it heals behind a tumble", function()
    mobs(function()
      local pair = { TOADS[1], TOADS[2] }
      for _, c in ipairs({ { nil, false }, { "Acrobat", true } }) do
        arrive(pair, 19, { hp = 6640, max = 8000 }); mnemRollHide = true; held(c[1])   -- 83%, under the return line
        S.onVitals()
        expect(S._hitRun ~= nil).toBeTrue(); expect(S._hitRun.countOnly).toBeNil()
        local tumbles, why = S._outTumbles()
        expect(tumbles).toBe(c[2])
        if not c[2] then expect(why).toContain("a tumble stays 4 s in there") end
        swing()
        expect(sentHas("tumble e")).toBe(c[2])
      end
      arrive(pair, 19, { hp = 6640, max = 8000 }); mnemRollHide = true; held(nil)      -- the reasons to get away come first
      S.onVitals(); S._hitRun.outFirst = "DYING FAST"
      expect((S._outTumbles())).toBeTrue()
    end)
    M._heldBoons, mnemRollHide = nil, false
  end)
  it("a deadly crowd keeps the count's cycle: it walks, and waits behind our wall as long as a pull", function()
    mobs(function()
      arrive(TOADS, 19, { hp = 11305 }); S.onVitals()
      expect(S._hitRun.countOnly).toBeTrue(); expect(S._hitRun.big).toBeNil()
      expect(row("stand shadow", nil, "the room rate")).toBeNil()
      arrive({ TOADS[1], TOADS[2] }, 19, { hp = 8000, max = 8000 }); S.onVitals()
      expect(S._hitRun.countOnly).toBeNil()
    end)
  end)
  it("the kite says why it does not fly: the last fly never took", function()
    arrive()
    gmcp.Room.Info.details = {}
    expect(tostring(K.flyWhyNot()):find("never took", 1, true)).toBeNil()
    S._flyNotTook = { room = 200, at = clock }
    expect(K.flyWhyNot()).toContain("the last fly in this room never took")
    S._flyNotTook = nil
  end)
  it("next door, a room with the boss in it is not still hard by its known blows", function()
    mobs(function()
      arrive(TOADS, 19, { hp = 11305 }); S.onVitals()
      expect((S._hitRunStill(200))).toBeTrue()
      M.run.boss = "a fungal toad"
      expect((S._hitRunStill(200))).toBeFalse()
      M.run.boss = nil
    end)
  end)
  it("outside Mnemosyne no room is known to be deadly", function()
    mobs(function()
      arrive(TOADS, 19, { hp = 11305 })
      expect((S._knownDeadly())).toBeTrue()
      ataxiaBasher.inMnemosyne = false
      expect((S._knownDeadly())).toBeFalse()
    end)
  end)
  it("our step out has landed (funnel) or still waits (pulling): the arrival starts no second pull", function()
    for _, state in ipairs({ "pulling", "funnel" }) do
      arrive(); S.state, S.swarmRoom = state, 100
      expect(S._arrivalPull()).toBeFalse()
      expect(S.pulls[200]).toBeNil()
      expect(ataxiaTemp.mnemPullLookAt).toBeNil()           -- and the look of this visit is not used up
    end
  end)
  local W = "Chief Inspector Wavel El-Mellon Cloussoi the Third"
  -- The boss alone with us in room 200, Roll Hide held, 29% health. The move that goes, or "nothing".
  local function moved()
    for i = #sent, 1, -1 do
      local m = sent[i]:match("setalias lvmove (.+)$")
      if m then return m end
    end
    return "nothing"
  end
  local function boss(o)
    o = o or {}
    arrive(o.with and { W, o.with } or { W }, 25, { hp = o.hp or 3300 }); mnemRollHide = true
    held(o.acrobat and "Acrobat" or nil)
    M.run.boss, ataxiaBasher.shieldBreakers = W, o.breaks and { [W] = 1, [W:lower()] = 1, [ataxiaBasher_mobKey(W)] = 1 } or nil
    if o.noBack then M.explore.fromRoom, M.explore.fromDir, MAP.rooms[100].exits = nil, nil, {} end
    if o.set then o.set() end
    if o.first then S.panicFirst(ataxia.vitals.hpp) else S.onVitals() end -- the basher's own question, also with the explorer off
    return moved()
  end
  local function over() M.run.boss, M._heldBoons, mnemRollHide, M.runHasAffix = nil, nil, false, function() return false end end
  it("Roll Hide without Acrobat, a boss alone: the first way out is a step and not 4 s beside him", function()
    expect(boss()).toBe("stand/e")
    expect(rowsOf("panic", "the boss is alone with us: step e is out at once")).toBe(1)
    expect(S._shedsPursuers()).toBeTrue(); expect(S._hitRunShedBy(true)).toBe("Roll Hide") -- the verb only: the boon stays for every other question
    expect(boss({ acrobat = true })).toBe("stand/tumble e")          -- that tumble leaves at once
    for _, other in ipairs({ "a barrow bat", "a zealous wretch" }) do -- before and after him in the list of kinds
      expect(boss({ with = other })).toBe("stand/tumble e")          -- the others are shed
    end
    expect(boss({ set = function() M.run.boss = "Duke Semiro" end })).toBe("stand/tumble e")
    expect(boss({ set = function() M.runHasAffix = function(a) return a == "Prey" or a == "Prey on the Weak" end end })).toBe("stand/tumble e")
    M.runHasAffix = function() return false end
    local chases = S.chases
    S.chases = function() return true, "known" end
    local known = boss()
    S.chases = chases
    expect(known).toBe("stand/tumble e")
    expect(boss({ set = function() ataxiaTemp.mnemBossFollows = { ripple = 25, id = "477001" } end })).toBe("stand/tumble e")
    expect(boss({ set = function() ataxiaTemp.mnemBossFollows = { ripple = 24, id = "477001" } end })).toBe("stand/e")
    expect(boss({ set = function() ataxiaTemp.mnemSummoner = { key = ataxiaBasher_mobKey(W), name = W, ripple = 25 } end })).toBe("stand/tumble e") -- he summons us back from a step
    expect(boss({ set = function() ataxiaTemp.mnemSummoner = { key = ataxiaBasher_mobKey(W), name = W, ripple = 24 } end })).toBe("stand/e")
    expect(boss({ set = function() ataxiaTemp.mnemSummoner = { key = "giant spider", name = "a giant spider", ripple = 25 } end })).toBe("stand/e")
    ataxiaTemp.mnemSummoner = nil
    expect(boss({ set = function() S.icyRooms = { [200] = true } end })).toBe("stand/tumble e")
    expect(boss({ set = function() S.wallRaised = { [200] = "east" } end })).toBe("stand/n") -- another door, not our wall's
    expect(boss({ set = function() S.wallRaised, MAP.rooms[200].exits = { [200] = "east" }, { east = 100 } end })).toBe("stand/tumble e") -- a step does not cross it
    over()
  end)
  -- The last look at v4.7.848: the step had spent the one retreat, and beside him again nothing went for the rest of the 20 s.
  it("he summons us back after the step: the tumble that the step did not use goes, whatever the retreat says", function()
    local function back(o)
      o = o or {}
      expect(boss({ breaks = o.breaks })).toBe("stand/e")
      clock = clock + 0.3; at(100); ataxia.denizensHere = {}; S.onVitals()     -- landed: the retreat is spent
      expect(S.retreatSpentAt ~= nil).toBeTrue()
      clock = clock + 2; ataxiaTemp.mnemSummoner = nil
      if o.name ~= false then S.onSummoned(o.name or W) end
      if o.old then ataxiaTemp.mnemWalkedOut.at = clock + 1 end
      at(200); ataxia.denizensHere = { [477001] = W }
      ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 200, clock
      if o.hp then health(o.hp, 11390) end
      sent = {}; clock = clock + 0.5; S.onTick(); clock = clock + 2; S.onVitals(); clock = clock + 2; S.onTick(); S.onVitals()
      return moved()
    end
    expect(back({ breaks = true })).toBe("stand/tumble e")
    for _, o in ipairs({
      { breaks = false },                                   -- the last stand's shield holds him: no 4 s for a tumble that he may call us back from
      { breaks = true, name = false },                      -- we walked back in: the one retreat stays spent, as before
      { breaks = true, hp = 6800 },                         -- 59%: not the last stand's health yet, so no 4 s beside him
      { breaks = true, old = true },                        -- a summon from before the step says nothing of it
    }) do
      expect(back(o) ~= "stand/tumble e").toBeTrue(); expect(S._tumbleUnused()).toBeFalse()
    end
    over()
  end)
  -- The re-checks of the first cut: 4.7.847 tumbled in each of these, and that cut sent nothing.
  it("a boss alone at 29% health: something goes in every state in which 4.7.847 tumbled", function()
    local follows = function() ataxiaTemp.mnemBossFollows = { ripple = 25, id = "477001" } end
    local walked = function() follows(); S.retreatSpentAt = clock - 5; ataxiaTemp.mnemWalkedOut = { room = 200, from = 100, left = {}, ripple = 25 } end
    local cool = function() follows(); ataxiaTemp.lastStandCoolUntil = clock + 8 end
    for _, breaks in ipairs({ true, false }) do
      expect(boss({ breaks = breaks, set = follows })).toBe("stand/tumble e")
      expect(boss({ breaks = breaks, set = walked })).toBe("stand/tumble e")
      expect(boss({ breaks = breaks, set = cool })).toBe("stand/tumble e")
      expect(boss({ breaks = breaks, noBack = true })).toBe("stand/e")
      expect(boss({ breaks = breaks, set = function() cfg.swarm.escape = false end })).toBe("stand/e")
      expect(boss({ breaks = breaks, first = true, set = function() M.explore.on = false end })).toBe("stand/e")
    end
    over()
  end)
  it("an old walk into the room where a boss stands now is not his coming along: the step goes first (the fourth review of v4.7.849)", function()
    local function old(ids) return function()
      ataxiaTemp.mnemWalkedOut = { room = 200, from = 100, at = clock - 200, left = {}, ripple = 25, with = ids }
      ataxiaTemp.mnemLeftRooms = nil                                 -- that room was cleared since: its note is gone
    end end
    expect(boss({ set = old({ ["477009"] = "barrow bat" }) })).toBe("stand/e")
    expect(boss({ set = old({ ["477001"] = "giant spider" }) })).toBe("stand/tumble e")
    over()
  end)
  it("he comes along after the step: then the tumble goes, for the panic's step and for the ladder's leap", function()
    for _, case in ipairs({ { true }, { false }, { true, "one door" }, { false, "one door" } }) do -- the panic off: the ladder's own leap and its record
      local panic = case[1]
      local first = boss({ set = function() cfg.swarm.panic = panic end })
      expect(first).toBe(panic and "stand/e" or "stand/leap e")
      local him = ataxia.denizensHere
      sent = {}
      clock = clock + 0.3; at(100)
      M.explore.fromRoom, M.explore.fromDir = 200, "e"
      ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 100, clock
      ataxia.denizensHere = him
      MAP.rooms[100].exits = { west = 200, south = 400 }; MAP.rooms[400] = { visited = true, exits = { north = 100 } }
      if case[2] then MAP.rooms[100].exits = { west = 200 } end      -- only back: he came along, so nobody is left there
      S.onTick(); S.onVitals()
      clock = clock + 11; health(3300, 11305)                        -- the panic's own pause of 10 s
      S.onTick(); S.onVitals()
      expect(ataxiaTemp.mnemBossFollows ~= nil).toBeTrue()
      expect(moved()).toContain("tumble ")
      if case[2] then
        expect(moved()).toContain("tumble w")
      end
    end
    over()
  end)
  -- The third re-check: the second decision. `sec` after the landing he stands beside us; `first`: the basher asks before S.onVitals.
  local function along(o)
    expect(boss({ breaks = o.breaks, first = o.first, set = o.set })).toBe("stand/e")
    local him = ataxia.denizensHere
    sent = {}
    clock = clock + 0.3; at(100)
    M.explore.fromRoom, M.explore.fromDir = 200, "e"
    MAP.rooms[100].exits = { west = 200 }
    if o.two then MAP.rooms[100].exits.south = 400; MAP.rooms[400] = { visited = true, exits = { north = 100 } } end
    ataxia.denizensHere = {}
    ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 100, clock
    if o.sec then clock = clock + o.sec end
    ataxia.denizensHere = o.here or him
    ataxiaTemp.denizensRoomAt = clock
    health(3300, 11305)
    if o.idle then S.state = "idle" end -- the tick has seen him and ended the recovery; without it the panic asks in the recovery
    if o.first then S.panicFirst(ataxia.vitals.hpp) else S.onVitals() end
    return moved()
  end
  it("he comes along: the tumble goes at once, with the explorer off, the ladder off, the basher first, and when he comes late", function()
    local xoff = function() M.explore.on = false end
    expect(along({ first = true, set = xoff, breaks = true })).toBe("stand/tumble w") -- one door; nothing had judged the landing
    expect(rowsOf("panic", "he came along after the step")).toBe(1)
    expect(along({ first = true, set = xoff, two = true })).toContain("tumble ")
    expect(along({ first = true, set = function() cfg.swarm.escape = false end, breaks = true })).toBe("stand/tumble w") -- not after the panic's pause of 10 s
    expect(along({ first = true, idle = true, two = true, sec = 0.3 })).toContain("tumble ")       -- the basher first: not a second step
    expect(along({ first = true, idle = true, two = true, sec = 3 })).toContain("tumble ")         -- too late for S._noteBoss
    expect(ataxiaTemp.mnemBossFollows).toBeNil()
    over()
  end)
  it("only HIS coming along opens the way back: not another denizen, not a list of another room, not another ripple", function()
    local xoff = function() M.explore.on = false end
    expect(along({ first = true, set = xoff, idle = true, here = { [477009] = "a barrow bat" } })).toBe("nothing") -- he is still in there
    expect(S._cameAlong(200)).toBeFalse()
    expect(along({ first = true, set = xoff, idle = true })).toBe("stand/tumble w")
    ataxiaTemp.mnemWalkedOut = { room = 100, from = 200, left = { ["477001"] = true }, boss = true, ripple = 25 }
    S._retreat = nil
    expect(S._cameAlong(200)).toBeTrue(); expect(S._cameAlong(300)).toBeFalse()
    ataxiaTemp.denizensRoom = 200; expect(S._cameAlong(200)).toBeFalse()
    ataxiaTemp.mnemWalkedOut.left = {}; expect(S._cameAlong(200)).toBeFalse(); ataxiaTemp.denizensRoom = 100 -- seen here before, and now no list of this room
    ataxiaTemp.mnemWalkedOut.left = { ["477001"] = true }
    -- the room we fled and whose next blow kills: he is here, so nothing in there strikes
    local bigIn, exempt, fit = ataxiaBasher_biggestHitIn, S._spentExemption, S._fitToEscape
    ataxiaBasher_biggestHitIn = function() return 99999, "x" end
    S._spentExemption, S._fitToEscape = function() return "deadly", "x" end, function() return false end
    S._fled, ataxiaTemp.mnemPanicFrom = { room = 200, num = 200, at = clock }, { room = 200, at = clock }
    local free = { S._fledDeadly(200) == false, S._isUTurn("w") == false, S._deadlyDoorNo("w") == nil }
    ataxiaTemp.mnemWalkedOut.boss = nil
    local held = { S._fledDeadly(200) == true, S._isUTurn("w") == true, S._deadlyDoorNo("w") ~= nil }
    ataxiaBasher_biggestHitIn, S._spentExemption, S._fitToEscape, S._fled = bigIn, exempt, fit, nil
    ataxiaTemp.mnemWalkedOut.boss = true
    for i = 1, 3 do expect(free[i]).toBeTrue(); expect(held[i]).toBeTrue() end
    ataxiaTemp.mnemWalkedOut.ripple = 24; expect(S._cameAlong(200)).toBeFalse(); ataxiaTemp.mnemWalkedOut.ripple = 25
    ataxiaTemp.mnemWalkedOut.boss = nil; expect(S._cameAlong(200)).toBeFalse() -- a pull's walk from others keeps the rules of 4.7.847
    over()
  end)
  it("a pull's and a hit and run's step from a boss alone walks, before every reason to get away; a summoner is tumbled from", function()
    arrive({ "a giant spider" }); mnemRollHide = true; held(nil)
    M.run.boss = "a giant spider"
    S._hitRun = { outFirst = "DYING FAST" }
    local tumbles, why = S._outTumbles()
    expect(tumbles).toBeFalse(); expect(why).toContain("the boss is alone in there")
    ataxiaTemp.mnemSummoner = { key = "giant spider", name = "a giant spider", ripple = 12 } -- none summoned us back after a tumble (OURS)
    expect((S._outTumbles())).toBeTrue()
    ataxiaTemp.mnemSummoner = nil
    ataxia.denizensHere[477002] = "a barrow bat"
    expect((S._outTumbles())).toBeTrue()
    S._hitRun = nil
    over()
  end)
end)

-- 2026-12-24 15:22:32 and 15:27:57, ripple 60 (OURS): dead at 88% and at 84% health, with 44% and 48% mana. The strikes and the mana before each are the
-- raw record's; test_priest_mana_2026_12_24.lua has the rule itself.
describe("8. a corrupted priest and our mana near half (v4.7.849)", function()
  local PRIEST, MAXMP = "a corrupted priest", 15212
  local real016 = {}
  for _, k in ipairs({ "ataxia_effHp", "ataxia_effHpp", "ataxia_manaIsLife", "ataxia_fontMana", "ataxia_numbDebt" }) do real016[k] = _G[k] or false end
  load(SCR .. "basher/016_Numb_Debt.lua")
  load(SCR .. "mnemosyne/032_Priest_Mana.lua")
  local P = M.priest
  local function moves()
    local out = {}
    for _, c in ipairs(sent) do
      local m = c:match("^setalias lvmove (.+)$")
      if m then out[#out + 1] = m end
    end
    return table.concat(out, " | ")
  end
  -- He is here (with `with`), at `mp` mana and 88% health; one prompt.
  local function priest(mp, o)
    o = o or {}
    arrive({ PRIEST, o.with }, 60, { hp = o.hp or 27100, max = 30765 })
    clock = clock + 3 -- not the arrival's prompt
    ataxiaTemp.denizensRoomAt = clock
    M.runHasAffix = function(a) return a == (o.affix or "Heretical") or (o.prey and a == "Prey") end
    M._heldBoons = function() return o.acrobat and { Acrobat = true } or {} end
    mnemRollHide = o.roll ~= false
    gmcp.Char.Vitals.mp, gmcp.Char.Vitals.maxmp, ataxia.vitals.mp, ataxia.vitals.maxmp = mp, MAXMP, mp, MAXMP
    if o.set then o.set() end
    if o.first then S.panicFirst(ataxiaBasher_safeHpp()) else S.onVitals() end
    return moves()
  end
  local function over() M._heldBoons, mnemRollHide, M.runHasAffix = nil, false, function() return false end end

  it("the mana of the two deaths and of the last strike before them: we leave at once, by a step, at 88% health", function()
    for _, mp in ipairs({ 8063, 7875, 7315, 6754 }) do
      expect(mp .. " " .. priest(mp)).toBe(mp .. " stand/e")
      expect(rowsOf("panic", "a corrupted priest kills at half mana: step e is out at once")).toBe(1)
      expect(rowsOf("panic", "that is our MANA")).toBe(1)
    end
    expect(priest(7315, { first = true })).toBe("stand/e") -- the basher asks before the swarm's prompt
    over()
  end)
  it("with 60% mana and more, or another denizen, we fight on", function()
    expect(priest(9200)).toBe("")
    expect(priest(7315, { affix = "Impasse", set = function() ataxia.denizensHere = { [477001] = "a lava wyrm" } end })).toBe("")
    over()
  end)
  it("with Acrobat the tumble leaves as fast and sheds him; Prey tumbles; ice and a wall on the only door too", function()
    expect(priest(7315, { acrobat = true })).toBe("stand/tumble e")
    expect(priest(7315, { prey = true })).toBe("stand/tumble e")
    expect(priest(7315, { set = function() S.icyRooms = { [200] = true } end })).toBe("stand/tumble e")
    expect(priest(7315, { set = function() S.wallRaised, MAP.rooms[200].exits = { [200] = "east" }, { east = 100 } end })).toBe("stand/tumble e")
    over()
  end)
  it("not alone: the others do not keep us there; when our health is the reason the tumble sheds them, as before", function()
    expect(priest(7315, { with = "a lava wyrm" })).toBe("stand/e")
    expect(priest(8250, { with = "a lava wyrm", hp = 6000 })).toBe("stand/tumble e") -- 54% mana, 19% health
    over()
  end)
  -- The second review of v4.7.849: at 55% mana it was a step out of a crowd that was killing us, and the crowd follows a step.
  it("in a crowd that kills us the tumble sheds them while his next blow does not kill yet; under 53% mana the step", function()
    local function dying(mp, with)
      return priest(mp, { with = with, hp = 20000, set = function() S._dyingFastAt = clock; S.dyingFastRecent = function() return true, 0 end end })
    end
    local real = S.dyingFastRecent
    expect(P.near ~= nil).toBeTrue()
    expect(dying(8350, "a lava wyrm")).toBe("stand/tumble e"); expect(P.near()).toBeTrue()
    expect(dying(8000, "a lava wyrm")).toBe("stand/e")
    expect(dying(8350)).toBe("stand/e")                                          -- alone with him: the step, as before
    S.dyingFastRecent, S._dyingFastAt = real, nil
    over()
  end)
  -- The third review: at 52.5% mana and 33% health it stepped to and fro with the whole crowd behind us, 14 steps and dead; the tumble shed them.
  it("a crowd that came along after the step: from 51 to 53% mana the next way out is the tumble; at 51% and less he goes first", function()
    local function chased(mp, set)
      expect(priest(mp, { with = "a lava wyrm", set = set })).toBe("stand/e")
      clock = clock + 0.3; at(100); ataxia.denizensHere = {}; S.onVitals()
      clock = clock + 0.8; ataxia.denizensHere = { [477001] = PRIEST, [477002] = "a lava wyrm" }; ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 100, clock
      return S._priestStepFirst(), S._rollTumbles()
    end
    local step, tumble = chased(8000); expect(step).toBeFalse(); expect(tumble).toBeTrue()   -- 52.6%
    step, tumble = chased(7700); expect(step).toBeTrue(); expect(tumble).toBeFalse()         -- 50.6%: his next blow kills
    -- Its kind summoned us an hour ago: it came along all the same (the last review of v4.7.849: step after step, no tumble).
    step, tumble = chased(8000, function() ataxiaTemp.mnemSummoner = { key = "lava wyrm", ripple = 58, at = clock - 3600 } end)
    expect(ataxiaTemp.mnemWalkedOut.with["477002"]).toBe("lava wyrm"); expect(step).toBeFalse(); expect(tumble).toBeTrue()
    ataxiaTemp.mnemSummoner = nil
    chased(8000); ataxia.denizensHere[477002] = nil; expect(S._priestStepFirst()).toBeTrue() -- he alone came
    priest(8000, { with = "a lava wyrm" }); clock = clock + 0.3; at(100)                      -- they are beside us before our own prompt
    ataxia.denizensHere = { [477001] = PRIEST, [477002] = "a lava wyrm" }; ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 100, clock
    if S._retreat then S._retreat.landedAt = nil; ataxiaTemp.mnemWalkedOut = nil end
    expect(S._priestStepFirst()).toBeFalse()
    chased(8000); ataxiaTemp.mnemWalkedOut.ripple = 59; expect(S._priestStepFirst()).toBeTrue() -- a walk of an older ripple says nothing
    over()
  end)
  -- The fourth review: the record of a walk stands for the whole ripple. An old pull into this room made the FIRST way out from him the 4 s tumble.
  it("an old walk into this room is no step away from him: the first way out is the step", function()
    local function born(w, ids, mp)
      return priest(mp or 8000, { with = "a lava wyrm", set = function()
        w.room, w.ripple, w.at = 200, 60, clock - w.age
        w.with = ids; ataxiaTemp.mnemWalkedOut = w
      end })
    end
    local WYRM = { ["477002"] = "lava wyrm" }
    expect(born({ from = 100, age = 200 }, WYRM)).toBe("stand/e")                 -- a pull, minutes ago
    expect(born({ from = 100, age = 1 }, WYRM)).toBe("stand/e")                   -- a pull a second ago: not from him
    expect(born({ from = 100, age = 1, priest = true }, WYRM)).toBe("stand/tumble e") -- away from him, and the wyrm came with it
    expect(born({ from = 100, age = 1, priest = true }, nil)).toBe("stand/tumble e")  -- not known who stood there: whoever is here counts
    expect(born({ from = 100, age = 1, priest = true }, { ["477001"] = "corrupted priest", ["477009"] = "lava wyrm" })).toBe("stand/e") -- he came, that wyrm stayed
    expect(born({ from = 100, age = 16, priest = true }, WYRM)).toBe("stand/e")   -- too long ago
    over()
  end)
  it("two of his blows fit into a tumble: up to 51.5% mana it is the step, also with the crowd behind us", function()
    local walk = function() ataxiaTemp.mnemWalkedOut = { room = 200, from = 100, at = clock, priest = true, ripple = 60 } end
    expect(priest(7830, { with = "a lava wyrm", set = walk })).toBe("stand/e")           -- 51.47%
    expect(priest(7840, { with = "a lava wyrm", set = walk })).toBe("stand/tumble e")    -- 51.54%
    over()
  end)
  -- The planned way out of a cycle (S._outTumbles) and the note of a retreat ask the same rule; and each only in the room where he is.
  it("the hit and run's way out: a walk beside him, whatever else asks for a tumble; from next door his room decides nothing here", function()
    local room = S.swarmRoom
    priest(7315, { with = "a lava wyrm" }); S.reset("test"); S.swarmRoom = 200
    local real = S.dyingFastRecent
    S.dyingFastRecent = function() return true, 0 end
    local tumble, why = S._outTumbles(); expect(tumble).toBeFalse(); expect(has(why, "a corrupted priest is here and our mana is near half")).toBeTrue()
    expect(S._rollTumbles()).toBeFalse(); expect(S._rollTumbles({ "lava wyrm" })).toBeTrue()
    S._retreat = nil; S._noteRetreat(200); expect(S._retreat.bossStep).toBe(true)
    S.swarmRoom = 100; local out = S._outTumbles(); expect(out).toBeTrue()           -- "next door" of that room
    gmcp.Char.Vitals.mp, ataxia.vitals.mp = 12000, 12000
    S.swarmRoom = 200; expect((S._outTumbles())).toBeTrue(); expect(S._rollTumbles()).toBeTrue()
    S._retreat = nil; S._noteRetreat(200); expect(S._retreat.bossStep).toBeNil()
    mnemRollHide = false; gmcp.Char.Vitals.mp, ataxia.vitals.mp = 7315, 7315
    expect(S._priestStepFirst()).toBeFalse(); S._retreat = nil; S._noteRetreat(200); expect(S._retreat.bossStep).toBeNil() -- no Roll Hide: no tumble to replace
    S.dyingFastRecent, S._retreat, S.swarmRoom = real, nil, room
    over()
  end)
  it("one or two hard hitters that our health covers: not beside him with low mana (row 881, both deaths of 2026-12-24)", function()
    local real = { S._roomRound, S._roomRateHard }
    S._roomRound, S._roomRateHard = function(_, n) return 2000, n, n end, function() return nil end
    priest(12000); expect((S._standsIn())).toBeTrue()
    priest(8900); expect((S._standsIn())).toBeTrue()                                 -- 58.5%: 85, and five rounds of 6.5% leave more than the escape line
    priest(8600); expect((S._standsIn())).toBeFalse()                                -- 56.5%: 65
    S._roomRound, S._roomRateHard = real[1], real[2]
    over()
  end)
  it("without Roll Hide the ladder leaves", function()
    expect(priest(7315, { roll = false }) ~= "").toBeTrue()
    local said = false
    for _, r in ipairs(rows) do said = said or r.act ~= "escape mode" and has(r.why, "(that is our MANA, 48%: under half") end
    expect(said).toBeTrue()                              -- "LOW HP -- 1%" alone would mislead at 88% health
    priest(7315, { roll = false, set = function() ataxia.afflictions = { paralysis = true } end })
    expect(rowsOf("hold", "(that is our MANA, 48%: under half")).toBe(1) -- and the row that says why we do not leave yet
    ataxia.afflictions = {}
    over()
  end)
  it("the one retreat is spent: his blow is a lethal hit, so we leave all the same", function()
    expect(priest(7315, { set = function() S.retreatSpentAt = clock - 5 end })).toBe("stand/e")
    expect(priest(7315, { roll = false, set = function() S.retreatSpentAt = clock - 5 end }) ~= "").toBeTrue()
    over()
  end)
  it("he comes along after the step: we leave again, and not by a tumble of 4 s", function()
    expect(priest(7315)).toBe("stand/e")
    MAP.rooms[100].exits = { west = 200, south = 500 }; MAP.rooms[500] = { visited = true, exits = { north = 100 } }
    clock = clock + 0.3; at(100); ataxia.denizensHere = {}; S.onVitals()
    clock = clock + 0.8; ataxia.denizensHere = { [477001] = PRIEST }; ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 100, clock
    sent = {}; S.onVitals(); clock = clock + 2; S.onTick(); S.onVitals()
    expect(moves() ~= "").toBeTrue(); expect(moves():find("tumble", 1, true)).toBeNil()
    over()
  end)
  for k, v in pairs(real016) do _G[k] = v or nil end
  M.priest = nil
end)

-- A Monk's kept hit (board q34). Every fifth round or so of a Shikudo Monk ends with a transition, so the round that is kept is of the form that he has left.
describe("9. a Shikudo Monk goes back in with the combo of the form that he is in", function()
  it("the pull's Rain combo took him to Oak: the entry of the hit and run carries the Oak combo, twice asked", function()
    mobs(function()
      arrive({ "a massive swamp python", "a massive swamp python", "a fungal toad" }, 19, { hp = 11305 })
      gmcp.Char.Status.class = "Monk"
      ataxia.vitals.stance, ataxia.vitals.form, ataxia.vitals.kata = false, "Rain", 5
      gmcp.Char.Vitals.charstats = { "Bleed: 0", "Rage: 0", "Kai: 0", "Form: Rain", "Kata: 5" }
      ataxiaBasher.monkMindCrush = "off"
      S.onVitals()
      local round = ataxiaBasher_monkBashing2()
      S.decorate("queue addclearfull freestand stand;" .. round, ";", round)
      expect(S._hitRun ~= nil).toBeTrue()
      expect(S._hitRun.hit).toContain("combo 477001 ruku torso kuro left frontkick left transition oak")
      ataxia.vitals.form, ataxia.vitals.kata = "Oak", 0                       -- the combo ran
      gmcp.Char.Vitals.charstats = { "Bleed: 0", "Rage: 0", "Kai: 0", "Form: Oak", "Kata: 0" }
      clock = clock + 2; at(100); clock = clock + 2
      expect((S._hitRunHit())).toBe("combo 477001 livestrike nervestrike risingkick head")
      ataxia.vitals.kata = 6
      for _ = 1, 2 do expect((S._hitRunHit())).toBe("combo 477001 livestrike nervestrike risingkick head transition willow") end
      S.fwdShort, S.backShort = "w", "e"
      expect(S._hitRunEntry()).toContain("combo 477001 livestrike nervestrike risingkick head transition willow")
      -- A round that only takes a form is no hit: the last combo goes in.
      S._hitRun.hit = "adopt rain form;"
      at(200); S.state, ataxiaTemp.swarmPullDir = "pulling", "e"
      S.decorate("queue addclearfull freestand stand;scs;", ";", "scs;")
      expect(S._hitRun.hit).toBeNil()
    end)
    gmcp.Char.Status.class = "Serpent"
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
