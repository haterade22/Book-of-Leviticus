-- test_ready_infernal_2026_12_24.lua -- the readiness check of an Infernal for the wade (q37), found before he plays one:
--   1. ARC (4.4 s of balance) and TYRANNY (3 s) are not the hit of a pull that cannot pay for them, for each knight;
--   2. a trip of the hit and run does not send TYRANNY or the hands again (they stand once in a room), nor an ARC that the room in there forbids;
--   3. TYRANNY and FURY stay in the round until our balance took them, and the game's line ends that;
--   4. SOULSHIELD goes first when he is dying, and its line leaves the denizen's shield flag alone;
--   5. two scimitars are wielded by two ids, and a lost blade comes back.
-- The lines are OURS (kb/raw/logs/ours/2026-10-27_135412_Tabethys.log, 2026-11-06_120238_Aegoth.log). REAL code: ataxia/003, basher/001, 002, 003, 015, 017,
-- 020, 021, misc_scripts/022, mnemosyne/003, 009, 018, triggers 332, 782, 842 (the harness of test_first_swing_2026_12_24.lua).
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
         Char = { Status = { class = "Infernal", level = "80 " }, Vitals = { hp = MAXHP, maxhp = MAXHP, bal = "1", eq = "1" },
                  Defences = {} } }
ataxia = { settings = { separator = ";", sipping = { manause = 30 }, defences = { current = "" } },
           vitals = { hpp = 100, hp = MAXHP, maxhp = MAXHP, mp = 7788, maxmp = 7788, rage = 0, knight = "Dual Cutting" },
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
load(SCR .. "basher/015_Two_Hand_Raze.lua")
load(SCR .. "basher/017_Magi_Reflection.lua")
load(SCR .. "misc_scripts/022_User_Config.lua")
load(SCR .. "mnemosyne/003_Commands.lua")
load(SCR .. "mnemosyne/009_Swarm_Tactics.lua")
load(SCR .. "mnemosyne/018_Magi_Kite.lua")
local M = ataxia.mnemosyne
local S, K = M.swarm, M.magiKite
local realBattlerage = ataxiaBasher_assembleBattlerage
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
local OUT = "queue addclear free lvmove"
local function mobs(fn)
  ataxiaMobs = {}
  dofile(SCR .. "basher/020_Denizen_Blows_Data.lua")
  dofile(SCR .. "basher/021_Denizen_Blows.lua")
  local okM, errM = pcall(fn)
  ataxiaMobs = nil
  if not okM then error(errM, 0) end
end
local realEscapeOwns = ataxia_escapeOwnsEq
local SNAKES = { "a massive swamp python", "a massive swamp python", "a fungal toad" } -- 20% of our health a second, by our own records
local RAISE = "Raising Severance, a vorpal sanguine scimitar above your head, you channel the Lord's wrath through it before driving it down into the ground at your feet."
local STAND = "Undead hands already claw at the living in this location."
local SPECS = { ["Dual Cutting"] = "dsl 477001", ["Two Handed"] = "slaughter 477001 speed", ["Dual Blunt"] = "doublewhirl 477001",
  ["Sword and Shield"] = "combination 477001 slice smash" }
local ROUNDS = { Infernal = "ataxiaBasher_infernalBashing", Runewarden = "ataxiaBasher_runewardenBashing", Paladin = "ataxiaBasher_paladinBashing",
  Unnamable = "ataxiaBasher_knightBashing" }

-- An Infernal who arrives in a room of `names` at `ripple`, with both balances up.
local function infernal(names, ripple, o)
  o = o or {}
  arrive(names, ripple, o)
  local class = o.class or "Infernal"
  gmcp.Char.Status.class = class
  gmcp.Char.Vitals.ep, gmcp.Char.Vitals.maxep = 100, 100
  ataxia.vitals.knight, ataxia.vitals.rage, ataxia.vitals.mp = o.spec or "Dual Cutting", 0, 7788
  ataxia.vitals.essence = nil
  ataxia.settings.weapons, ataxia.weaponDetect = nil, nil
  infArmyOfDead, infIndiscriminate, infFuryOfAges, infDaemonJaws, infNecroticAura = nil, nil, nil, nil, nil
  mnemResourceful, mnemGraveborn, mnemWintersHeart = nil, nil, nil
  ataxiaBasher.hyenaMaulReady, ataxiaBasher.shielded, ataxiaBasher.rageraze = false, false, false
  ataxiaBasher.battlerage = { [class] = { small = "ravage 477001", large = "spike 477001", raze = "shiver 477001", special = "soulshield" } }
  battleRage_Timers, ataxiaTemp.class = {}, class
end
-- Nothing leaves this room any more: the next round stands and fights.
local function stay()
  S.state, S._hitRun, S._retreat, ataxiaTemp.swarmPullDir, ataxiaTemp.escapeMode = "idle", nil, nil, nil, nil
  expect(ataxiaBasher_classRiderHeld()).toBeNil()
end
-- One round of his, as the dispatcher sends it.
local function round()
  local hit = _G[ROUNDS[gmcp.Char.Status.class]]()
  return S.decorate("queue addclearfull freestand stand;" .. hit, ";", hit)
end
local function balance(bal, eq) gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = bal and "1" or "0", eq == false and "0" or "1" end
local function first(s) return (tostring(s):gsub("^queue addclearfull freestand stand;", "")) end
-- The step out is taken: we stand next door, and the next way in is asked.
local function nextDoor()
  clock = clock + 2; ataxia.denizensHere = {}; at(100); clock = clock + 2
  return (S._hitRunHit())
end

local ok, err = pcall(function()

describe("1. the hit of a pull has to be paid before the step out", function()
  it("ARC in a deadly room: each knight, each spec sends his short swing with the step out behind it", function() mobs(function()
    for class in pairs(ROUNDS) do
      for spec, sw in pairs(SPECS) do
        infernal(SNAKES, 19, { class = class, spec = spec })
        infIndiscriminate = true
        S.onVitals(); expect(S.state).toBe("pulling")
        local cmd = round()
        expect(class .. " " .. spec .. (has(cmd, ";arc") and " arc" or " swing")).toBe(class .. " " .. spec .. " swing")
        if class == "Infernal" then expect(cmd).toContain(sw) end
        expect(cmd).toContain(OUT)
      end
    end
  end) end)
  it("ARC goes in the same room with no step out behind it, and in a pull that can pay for it", function() mobs(function()
    infernal(SNAKES, 19); infIndiscriminate = true
    expect(first(round())).toContain("arc")                       -- nothing pulls: the whole fight stands here
    infernal(nil, 12); infIndiscriminate = true
    ataxiaMobs.expect = function() return nil end                 -- nobody hits: 4.4 s cost nothing
    S.onVitals(); expect(S.state).toBe("pulling")
    local cmd = round(); expect(cmd).toContain("arc"); expect(cmd).toContain(OUT)
  end) end)
  it("the price is 4.4 s for ARC and 3 s for TYRANNY", function() mobs(function()
    local asked
    local real = S.hitMayCost
    S.hitMayCost = function(sec) asked[#asked + 1] = sec; return true end
    local okP, errP = pcall(function()
      infernal(SNAKES, 19); infIndiscriminate = true; S.onVitals(); asked = {}
      ataxiaBasher_knightArc(); expect(table.concat(asked, ",")).toBe("4.4")
      infernal(SNAKES, 19); infArmyOfDead = true; S.onVitals(); asked = {}
      ataxiaBasher_infGravehands(";"); expect(table.concat(asked, ",")).toBe("3")
    end)
    S.hitMayCost = real
    if not okP then error(errP, 0) end
  end) end)
  it("a denizen with no record costs as much as the usual one of this ripple, not nothing", function() mobs(function()
    local sum, rate = M._roomSum, S._knownRate
    local okP, errP = pcall(function()
      infernal(nil, 12); infIndiscriminate = true
      ataxiaMobs.expect = function() return nil end
      S.onVitals(); expect(S.state).toBe("pulling")
      expect(S.hitMayCost(4.4)).toBeTrue()                         -- by the records alone it is free
      M._roomSum = function(kinds) return #kinds * 60 end          -- three of them take 180% in 10 s
      expect(ataxiaBasher_knightArc()).toBe("")
      M._roomSum = function(kinds) return #kinds * 10 end
      expect(ataxiaBasher_knightArc()).toBe("arc")
    end)
    M._roomSum, S._knownRate = sum, rate
    if not okP then error(errP, 0) end
  end) end)
  it("a held ARC is no try: after ten held rounds it still goes where it may", function() mobs(function()
    infernal(SNAKES, 19); infIndiscriminate = true; S.onVitals()
    for _ = 1, 10 do expect(ataxiaBasher_knightArc()).toBe(""); clock = clock + 0.3 end
    stay()
    expect(ataxiaBasher_knightArc()).toBe("arc")
  end) end)
  it("TYRANNY in a deadly pull: the swing goes, and the room keeps its one cast", function() mobs(function()
    infernal(SNAKES, 19, { hp = 10000 }); infArmyOfDead = true; S.onVitals(); expect(S.state).toBe("pulling") -- 88% less 3 s of 20%: under the line
    local cmd = round()
    expect(has(cmd, "tyranny")).toBeFalse(); expect(cmd).toContain("dsl 477001"); expect(cmd).toContain(OUT)
    expect(ataxiaTemp.infTyrannyRoom).toBeNil()
    stay()
    expect(first(round())).toContain("tyranny")
  end) end)
end)

describe("2. a trip of the hit and run", function()
  -- The hit of the first trip is `hit`; what goes in on the next one?
  local function trip(hit, o)
    o = o or {}
    infernal(o.names or SNAKES, 19, o)
    S.onVitals()
    expect(S._hitRun ~= nil).toBeTrue()
    S.decorate("queue addclearfull freestand stand;" .. hit, ";", hit)
    if o.before then o.before() end
    return nextDoor()
  end
  it("TYRANNY is never sent again: the swing of his spec goes in its place", function() mobs(function()
    for spec, sw in pairs(SPECS) do expect(trip("tyranny;", { spec = spec })).toBe(sw) end
  end) end)
  it("the control: a dsl is kept as it is", function() mobs(function() expect(trip("dsl 477001;")).toBe("dsl 477001") end) end)
  it("the hands of an Apostate are not summoned again: his swing goes, alone or behind the battlerage of that round", function() mobs(function()
    local brage = ataxiaBasher_assembleBattlerage
    local okP, errP = pcall(function()
      for br, want in pairs({ [""] = "deadeyes 477001 bleed bleed", ["convulsions 477001"] = "convulsions 477001;deadeyes 477001 bleed bleed" }) do
        ataxiaBasher_assembleBattlerage = function() return br end
        infernal(SNAKES, 19, { class = "Apostate" }); infArmyOfDead = true
        S.onVitals(); stay()                                       -- no pull: the summon is the round
        local hit = ataxiaBasher_apostateBashing()
        expect(hit).toBe((br ~= "" and br .. ";" or "") .. "summon hands of the grave")
        expect(trip(hit, { class = "Apostate" })).toBe(want)
      end
    end)
    ataxiaBasher_assembleBattlerage = brage
    if not okP then error(errP, 0) end
  end) end)
  it("ARC: the short swing while the room in there is deadly, though next door nobody hits us", function() mobs(function()
    expect(trip("arc;")).toBe("dsl 477001")
    expect(S.hitMayCost(4.4)).toBeTrue() -- asked here, where we stand, the price would be nothing
  end) end)
  it("ARC goes in when who is in there cannot bring us under the line in 4.4 s, and not for two", function() mobs(function()
    local rate = S._knownRate
    local okP, errP = pcall(function()
      local function rated(n, gone)
        S._knownRate = rate
        return trip("arc;", { before = function()
          S._knownRate = function(kinds) return kinds and n or 0 end
          if gone then S._hitRun.gone = { [477003] = true } end
        end })
      end
      expect(rated(10)).toBe("arc")              -- 97% less 44% is over the 35% line
      expect(rated(10, true)).toBe("dsl 477001")
      expect(rated(15)).toBe("dsl 477001")       -- 97% less 66% is under it
    end)
    S._knownRate = rate
    if not okP then error(errP, 0) end
  end) end)
  it("ARC: the short swing when the trips began for one big blow or for the rate of that room, and with a kind that nobody measured", function() mobs(function()
    local rate, hard, sum = S._knownRate, S._roomRateHard, M._roomSum
    local okP, errP = pcall(function()
      local function free(set) S._knownRate = rate; return trip("arc;", { before = function() S._knownRate = function() return 0 end; if set then set() end end }) end
      expect(free()).toBe("arc")
      expect(free(function() S._hitRun.big = 5000 end)).toBe("dsl 477001")
      expect(free(function() S._roomRateHard = function(room) return room == 200, "this room took 40% of our health in 6 s", 40 end end)).toBe("dsl 477001")
      S._roomRateHard = hard
      expect(free(function() M._roomSum = function() return 180 end end)).toBe("dsl 477001")
      M._roomSum = sum
      expect(free(function() S._hitRun.kinds = nil end)).toBe("dsl 477001") -- nobody noted who stands in there
    end)
    S._knownRate, S._roomRateHard, M._roomSum = rate, hard, sum
    if not okP then error(errP, 0) end
  end) end)
  it("ARC with our health hidden: the short swing", function() mobs(function()
    local hid, rate = ataxia_healthHidden, S._knownRate
    local okP, errP = pcall(function()
      expect(trip("arc;", { before = function() S._knownRate = function() return 0 end; ataxia_healthHidden = function() return true end end })).toBe("dsl 477001")
    end)
    ataxia_healthHidden, S._knownRate = hid, rate
    if not okP then error(errP, 0) end
  end) end)
  it("the swing of a kept hit is the swing of the round, for each spec", function()
    for spec, sw in pairs(SPECS) do
      infernal({ "a giant spider" }, 5, { spec = spec })
      expect(ataxiaBasher_infernalBashing()).toContain(sw)
      expect(ataxiaBasher_knightSwing(477001)).toBe(sw)
    end
    expect(ataxiaBasher_knightSwing(nil)).toBeNil()
  end)
end)

describe("3. a piece stays in the round until our balance took it", function()
  local function calm() infernal({ "a giant spider", "a barrow bat" }, 5); infArmyOfDead = true end
  it("TYRANNY built off balance: it is in each rebuild, not in the first alone", function()
    calm(); balance(false)
    for _ = 1, 4 do expect(first(round())).toContain("tyranny"); clock = clock + 0.3 end
    balance(true); expect(first(round())).toContain("tyranny")
  end)
  it("it outlasts the 4.4 s of an ARC in front of it", function()
    calm(); balance(false); round(); clock = clock + 5; expect(first(round())).toContain("tyranny")
  end)
  it("DEATHAURA and FURY wait for the round behind it: their equilibrium held TYRANNY, and the room went without", function()
    calm(); infNecroticAura, infFuryOfAges = true, true
    local cmd = first(round()); expect(cmd).toContain("tyranny"); expect(has(cmd, "deathaura")).toBeFalse(); expect(has(cmd, "fury")).toBeFalse()
    clock = clock + 0.3; game("782_Gravehands_Up.lua", RAISE); clock = clock + 3
    cmd = first(round()); expect(cmd).toContain("deathaura"); expect(cmd).toContain("fury on"); expect(cmd).toContain("dsl 477001")
  end)
  it("the raise line ends it: the balance that TYRANNY took sends no second one", function()
    calm(); balance(false); round(); clock = clock + 0.3
    game("782_Gravehands_Up.lua", RAISE)
    for _ = 1, 10 do expect(has(round(), "tyranny")).toBeFalse(); clock = clock + 0.3 end
    clock = clock + 60; balance(true); expect(has(round(), "tyranny")).toBeFalse()
  end)
  it("the refusal ends it too: the hands stand", function()
    calm(); round(); clock = clock + 0.3
    game("782_Gravehands_Up.lua", STAND)
    expect(has(round(), "tyranny")).toBeFalse()
  end)
  it("with no line at all it ends by itself, and is not cast again in that room", function()
    calm(); balance(false); round()
    clock = clock + 6.1; expect(has(round(), "tyranny")).toBeFalse()
    balance(true); clock = clock + 60; expect(has(round(), "tyranny")).toBeFalse()
    gmcp.Room.Info.num = 300; expect(first(round())).toContain("tyranny")
  end)
  it("the hands of an Apostate cost equilibrium: a blow that takes the balance does not end them", function()
    calm(); gmcp.Char.Status.class = "Apostate"
    local function hands() clock = clock + 0.3; return ataxiaBasher_infGravehands(";") end
    balance(true, false); expect(hands()).toContain("summon hands of the grave")
    balance(false, false); expect(hands()).toContain("summon hands of the grave")
    balance(false, true); expect(hands()).toContain("summon hands of the grave")
    balance(false, false); expect(hands()).toBe("") -- the equilibrium came back and went: they are up
  end)
  it("another Infernal's cast is not ours", function()
    -- No row of a bystander is captured. The start of the line is what makes it ours, so a line that quotes it does not count.
    expect(TL.captures(TL.patterns(TRIG .. "782_Gravehands_Up.lua"), 'Archaeon says, "' .. RAISE .. '"')).toBeNil()
  end)
  it("FURY built off balance: in each rebuild until its line, then not again", function()
    infernal({ "a giant spider" }, 5); infFuryOfAges = true
    balance(false, false)
    for _ = 1, 4 do expect(first(round())).toContain("fury on"); clock = clock + 0.3 end
    ataxiaBasher_furyConfirmed("raised")
    expect(ataxiaTemp.infFuryOurs).toBe(true)
    ataxia.defences.fury = true
    for _ = 1, 4 do expect(has(round(), "fury")).toBeFalse(); clock = clock + 0.3 end
  end)
  it("FURY OFF built off balance: in each rebuild too", function()
    infernal({ "a giant spider" }, 5); infFuryOfAges = true
    ataxiaTemp.infFuryOn, ataxia.defences.fury, gmcp.Char.Vitals.ep = true, true, 10
    balance(false, false)
    for _ = 1, 4 do expect(first(round())).toContain("fury off"); clock = clock + 0.3 end
  end)
  it("FURY that drops inside the 30 s after its line is raised again", function()
    infernal({ "a giant spider" }, 5); infFuryOfAges = true
    ataxiaBasher_furyConfirmed("already"); clock = clock + 10
    ataxiaTemp.infFuryOn, ataxia.defences.fury = nil, nil              -- what deffing/001 lostDef does
    expect(has(round(), "fury")).toBeFalse(); expect(ataxiaTemp.infFuryOn).toBeNil()
    clock = clock + 25; expect(first(round())).toContain("fury on")
  end)
  it("FURY refused by the game: not sent again", function()
    infernal({ "a giant spider" }, 5); infFuryOfAges = true
    balance(false, false); expect(first(round())).toContain("fury on")
    clock = clock + 0.3; ataxiaBasher_furyRefused()
    for _ = 1, 4 do expect(has(round(), "fury on")).toBeFalse(); clock = clock + 0.3 end
  end)
end)

describe("4. SOULSHIELD", function()
  local function rage(n, hpp, o)
    infernal(o and o.names or { "a giant spider" }, 5)
    ataxia.vitals.rage = n
    setHp(math.floor(MAXHP * hpp / 100)); gmcp.Char.Vitals.maxhp, ataxia.vitals.maxhp = MAXHP, MAXHP
    ataxiaBasher.cullingBlade = o and o.blade or nil
    ataxiaTemp.bladeCooldown = nil
  end
  it("dying, against one denizen: before RAVAGE and SPIKE", function()
    rage(60, 90); expect(realBattlerage()).toContain("ravage")
    rage(60, 30); expect(realBattlerage()).toBe("soulshield;")
  end)
  it("dying, with a Culling Blade to save for, and with a rage floor: his own 20 rage are enough", function()
    rage(20, 30, { blade = true }); expect(realBattlerage()).toBe("soulshield;")
    rage(20, 90, { blade = true }); expect(realBattlerage()).toBe("")
    local afford = ataxiaBasher_rageAfford
    ataxiaBasher_rageAfford = function() return false end
    rage(20, 30); local got = realBattlerage()
    ataxiaBasher_rageAfford = afford
    expect(got).toBe("soulshield;")
  end)
  it("not with 19 rage, not on its cooldown, not inside the second of the last battlerage, not under indifference", function()
    rage(19, 30); expect(has(realBattlerage(), "soulshield")).toBeFalse()
    rage(60, 30); battleRage_Timers.special = 1; expect(has(realBattlerage(), "soulshield")).toBeFalse()
    rage(60, 30); ataxiaBasher_brFired(); expect(has(realBattlerage(), "soulshield")).toBeFalse()
    rage(60, 30); ataxia.afflictions.indifference = true; expect(has(realBattlerage(), "soulshield")).toBeFalse()
  end)
  it("recklessness shows a full bar: our estimate decides", function()
    local eff = ataxia_effHp
    ataxia_effHp = function() return math.floor(MAXHP * 0.3) end
    rage(60, 100); local got = realBattlerage()
    ataxia_effHp = eff
    expect(got).toBe("soulshield;")
  end)
  it("a target that is nearly dead does not hold it back", function()
    local info = ataxiaBasher_infoHp
    ataxiaBasher_infoHp = function() return 10 end
    rage(60, 90); ataxiaBasher.rageConserveThreshold = 15; local well = realBattlerage()
    rage(60, 30); ataxiaBasher.rageConserveThreshold = 15; local dying = realBattlerage()
    ataxiaBasher_infoHp = info
    expect(well).toBe(""); expect(dying).toBe("soulshield;")
  end)
  it("behind a denizen's shield: the rage raze leaves it the rage, and only while he is dying", function()
    local brage, valid = ataxiaBasher_assembleBattlerage, ataxiaBasher_validTargets
    ataxiaBasher_assembleBattlerage = realBattlerage
    local okP, errP = pcall(function()
      rage(25, 30); ataxiaBasher.shielded, ataxiaBasher.rageraze = true, true
      local cmd = ataxiaBasher_infernalBashing()
      expect(cmd).toContain("soulshield"); expect(cmd).toContain("razeslash 477001"); expect(has(cmd, "shiver")).toBeFalse()
      rage(25, 90); ataxiaBasher.shielded, ataxiaBasher.rageraze = true, true
      expect(ataxiaBasher_infernalBashing()).toContain("shiver 477001")
      -- Not dying, and the normal order picks SOULSHIELD: with two denizens, or while RAVAGE is on its cooldown. The rage raze goes.
      ataxiaBasher_validTargets = function() return 2 end
      rage(60, 90); ataxiaBasher.shielded, ataxiaBasher.rageraze = true, true; expect(realBattlerage()).toBe("soulshield;")
      cmd = ataxiaBasher_infernalBashing(); expect(cmd).toContain("shiver 477001"); expect(cmd).toContain("dsl 477001"); expect(has(cmd, "soulshield")).toBeFalse()
      ataxiaBasher_validTargets = valid
      rage(25, 90); battleRage_Timers.small = 1; ataxiaBasher.shielded, ataxiaBasher.rageraze = true, true; expect(realBattlerage()).toBe("soulshield;")
      expect(ataxiaBasher_infernalBashing()).toContain("shiver 477001")
    end)
    ataxiaBasher_assembleBattlerage, ataxiaBasher_validTargets = brage, valid
    if not okP then error(errP, 0) end
  end)
  it("DYING FAST counts at any health", function()
    local fast = S._dyingFast
    S._dyingFast = function() return true end
    rage(60, 90); local got = realBattlerage()
    S._dyingFast = fast
    expect(got).toBe("soulshield;")
  end)
  it("no other class: a Paladin's special is not moved", function()
    rage(60, 30); gmcp.Char.Status.class = "Paladin"
    ataxiaBasher.battlerage.Paladin = { small = "smite 477001", large = "rebuke 477001", raze = "disrupt 477001", special = "recovery" }
    expect(realBattlerage()).toContain("smite")
  end)
  it("its line leaves the denizen's shield up; a battlerage at the denizen takes the flag away", function()
    local arm = ataxiaBasher_brArm
    ataxiaBasher_brArm = function() end
    local okP, errP = pcall(function()
      infernal({ "a giant spider" }, 5)
      for _, l in ipairs({ "You think back to the moment when you were reborn from your doom", "A miasma of black flames springs up around you.", "The runes on your armour flare brightly as you adopt a defensive stance." }) do
        ataxiaBasher.shielded = true; game("332_Battlerage_Special.lua", l); expect(ataxiaBasher.shielded).toBe(true)
      end
      game("332_Battlerage_Special.lua", "You direct your voice in a high-pitched trill at a giant spider, dazing it."); expect(ataxiaBasher.shielded).toBe(false)
    end)
    ataxiaBasher_brArm = arm
    if not okP then error(errP, 0) end
  end)
end)

describe("5. two blades in two hands", function()
  local A, B = { id = "11", name = "Severance, a vorpal sanguine scimitar", attrib = "wW" }, { id = "12", name = "Malice, a vicious multi-tonal scimitar", attrib = "wW" }
  local function inventory(...)
    gmcp.Char.Items = { List = { location = "inv", items = { ... } } }
    ataxiaBasher_wieldItemsEvent("gmcp.Char.Items.List")
  end
  local function both() infernal({ "a giant spider" }, 5); return ataxiaBasher_knightWield end
  it("the saved ids first", function()
    local wield = both(); inventory(A, B, { id = "7", name = "a scimitar" }, { id = "8", name = "a scimitar" })
    ataxia.settings.weapons = { weapon1 = "scimitar7", weapon2 = "scimitar8" }
    expect(wield()).toBe("wield left scimitar7;wield right scimitar8")
    wield = both(); ataxia.settings.weapons = { weapon1 = "scimitar7", weapon2 = "scimitar8" } -- and while no inventory list came
    expect(wield()).toBe("wield left scimitar7;wield right scimitar8")
  end)
  it("a saved weapon that is not in the inventory: another one, and the setting stays", function()
    local wield = both(); inventory(B, { id = "8", name = "a scimitar" })
    ataxia.settings.weapons = { weapon1 = "scimitar7", weapon2 = "scimitar8" }
    expect(wield()).toBe("wield left 12;wield right scimitar8"); expect(ataxia.settings.weapons.weapon1).toBe("scimitar7")
    inventory(A, B); ataxia.settings.weapons = { weapon1 = "scimitar7" } -- the other slot is empty: two different ones all the same
    expect(wield()).toBe("wield left 11;wield right 12")
    ataxia.settings.weapons = { weapon1 = "scimitar7", weapon2 = "scimitar8" }
    inventory({ id = "8", name = "a scimitar" }); expect(wield()).toBe("wield left scimitar7;wield right scimitar8")
  end)
  it("a third blade in the pack changes nothing: what is in the hands goes first, each in its own hand", function()
    local function held(it, hand) return { id = it.id, name = it.name, attrib = hand } end
    local third = { id = "10", name = "a scimitar", attrib = "" }
    local wield = both(); inventory(third, held(A, "l"), held(B, "L")); expect(wield()).toBe("wield left 11;wield right 12")
    inventory(third, held(A, "L"), held(B, "l")); expect(wield()).toBe("wield left 12;wield right 11")
    inventory(third, held(A, "L")); expect(wield()).toBe("wield left 10;wield right 11")
    inventory(third, held(A, "l")); expect(wield()).toBe("wield left 11;wield right 10")
    gmcp.Char.Items.Update = { location = "inv", item = held(A, "") }; ataxiaBasher_wieldItemsEvent("gmcp.Char.Items.Update")
    expect(wield()).toBe("wield left 10;wield right 11")
  end)
  it("blades with names of their own: the scan says what they are, the inventory that we have them", function()
    local wield = both(); inventory({ id = "513336", name = "a daemonic sword of flesh and bone" }, { id = "513337", name = "a wicked blade of shattered chains" })
    ataxia.weaponDetect = { detected = { { id = "scimitar513336", type = "scimitar" }, { id = "scimitar513337", type = "scimitar" }, { id = "scimitar3", type = "scimitar" } } }
    expect(wield()).toBe("wield left scimitar513336;wield right scimitar513337")
  end)
  it("one item is no inventory: after an import, and for another character, the scan answers and the list is asked for", function()
    local asked, real = 0, sendGMCP
    local function world2(set)
      local wield = both()
      ataxia.weaponDetect = { detected = { { id = "scimitar21", type = "scimitar" }, { id = "scimitar22", type = "scimitar" } } }
      set(); asked = 0
      sendGMCP = function(m) if m == "Char.Items.Inv" then asked = asked + 1 end end
      local got = wield(); sendGMCP = real
      expect(got).toBe("wield left scimitar21;wield right scimitar22"); expect(asked).toBe(1)
    end
    world2(function()
      ataxiaTemp.twoHandListed = true -- by the version before this one
      gmcp.Char.Items = { Add = { location = "inv", item = { id = "5", name = "some gold sovereigns" } } }
      ataxiaBasher_wieldItemsEvent("gmcp.Char.Items.Add")
    end)
    world2(function() ataxiaTemp.me = "Leviticus"; inventory(A, B); ataxiaTemp.me = "Somebody" end)
  end)
  it("no saved ids: the two of the inventory", function()
    local wield = both(); inventory({ id = "9", name = "a shield" }, A, B)
    expect(wield()).toBe("wield left 11;wield right 12")
  end)
  it("no inventory yet: the two of the last scan, the most damage first, and the list is asked for once in 30 s", function()
    local wield, asked, real = both(), 0, sendGMCP
    sendGMCP = function(m) if m == "Char.Items.Inv" then asked = asked + 1 end end
    ataxia.weaponDetect = { detected = { { id = "scimitar405398", type = "scimitar", dmg = 64 }, { id = "battleaxe5", type = "battleaxe", dmg = 99 },
      { id = "scimitar3", type = "scimitar", dmg = 40 }, { id = "scimitar405403", type = "scimitar", dmg = 70 } } }
    local got = wield()
    sendGMCP = real
    expect(got).toBe("wield left scimitar405403;wield right scimitar405398"); expect(asked).toBe(1)
  end)
  it("the inventory outranks an old scan, and a blade that is gone is not named", function()
    local wield = both(); inventory(A, B)
    ataxia.weaponDetect = { detected = { { id = "scimitar3", type = "scimitar", dmg = 90 }, { id = "scimitar12", type = "scimitar", dmg = 50 } } }
    expect(wield()).toBe("wield left scimitar12;wield right 11")
    gmcp.Char.Items.Remove = { location = "inv", item = { id = "11", name = A.name } }
    ataxiaBasher_wieldItemsEvent("gmcp.Char.Items.Remove")
    expect(wield()).toBe("wield scimitar scimitar") -- one is left: the word twice in one command, and no `right`, which was always refused
  end)
  it("two morningstars of a Dual Blunt knight, the same way", function()
    local wield = both(); ataxia.vitals.knight = "Dual Blunt"
    inventory({ id = "11", name = "a morningstar" }, { id = "12", name = "a morningstar" }, { id = "13", name = "a scimitar" })
    expect(wield()).toBe("wield left 11;wield right 12")
  end)
  it("one saved id: the other hand gets another weapon", function()
    local wield = both(); inventory(A, B)
    ataxia.settings.weapons = { weapon1 = "scimitar11" }
    expect(wield()).toBe("wield left scimitar11;wield right 12")
    ataxia.settings.weapons = { weapon2 = "scimitar11" }
    expect(wield()).toBe("wield left 12;wield right scimitar11")
  end)

  local LOST = "842_Blades_Not_Wielded.lua"
  local REFUSED = "You must be wielding two scimitars or battleaxes to use this ability."
  it("a lost blade: both refusals bring both weapons back, at once and once in 5 s", function()
    for _, l in ipairs({ REFUSED, "You have no scimitars or battleaxes in your hands!" }) do
      both(); inventory(A, B); sent = {}
      game(LOST, l); expect(sentCount("unwield left;unwield right;wield left 11;wield right 12;grip")).toBe(1)
      clock = clock + 4.9; game(LOST, l); expect(#sent).toBe(1)
      clock = clock + 0.2; game(LOST, l); expect(#sent).toBe(2)
    end
  end)
  it("not while an arm is out, off balance, with the basher off, or in a fight with a player", function()
    local armOut = ataxia_selfArmOut
    local cases = {
      arm = function() ataxia_selfArmOut = function() return true end end,
      balance = function() balance(false) end,
      equilibrium = function() balance(true, false) end,
      off = function() ataxiaBasher.enabled = false end,
      player = function() target = "Archaeon" end,
    }
    for name, set in pairs(cases) do
      both(); inventory(A, B); ataxia_selfArmOut = armOut; balance(true); sent = {}
      set(); game(LOST, REFUSED)
      expect(name .. " " .. #sent).toBe(name .. " 0")
      expect(name .. " " .. tostring(ataxiaTemp.rewieldAt)).toBe(name .. " nil") -- the next refusal asks again
    end
    ataxia_selfArmOut = armOut; balance(true)
  end)
  it("two battleaxes in the hands are his pair, before a scimitar in the pack; one that is saved calls the other", function()
    local X, Y = { id = "31", name = "a battleaxe", attrib = "l" }, { id = "32", name = "a battleaxe", attrib = "L" }
    local wield = both(); inventory(A, B, X, Y); expect(wield()).toBe("wield left 31;wield right 32")
    inventory(A, B, X); expect(wield()).toBe("wield left 11;wield right 12") -- one axe is no pair of them
    ataxia.settings.weapons = { weapon1 = "battleaxe31" }
    inventory(A, B, X, { id = "32", name = "a battleaxe" }); expect(wield()).toBe("wield left battleaxe31;wield right 32")
  end)
  it("one saved blade, and the other one is on the ground: no hand is emptied, the echo says what to do, once in 30 s", function()
    both(); inventory(A); ataxia.settings.weapons = { weapon1 = "scimitar11" }; sent, echoes = {}, {}
    game(LOST, REFUSED); expect(#sent).toBe(1); expect(sentHas("unwield")).toBeFalse(); expect(echoCount("levi setup weapons scan")).toBe(1)
    clock = clock + 29; game(LOST, REFUSED); expect(#sent).toBe(1)
  end)
  it("one battleaxe left: LEVI cannot name two, so it empties no hand, and asks once in 30 s", function()
    both(); gmcp.Char.Status.class = "Paladin"; inventory({ id = "31", name = "a battleaxe", attrib = "l" }, { id = "32", name = "a battleaxe" }); sent = {}
    game(LOST, REFUSED); expect(table.concat(sent, "|")).toBe("wield scimitar scimitar;grip")
    clock = clock + 29; game(LOST, REFUSED); expect(#sent).toBe(1); clock = clock + 2; game(LOST, REFUSED); expect(#sent).toBe(2)
  end)
  it("a saved weapon that is gone, and no other one: no hand is emptied, and the echo names it", function()
    both(); inventory({ id = "8", name = "a scimitar", attrib = "L" })
    ataxia.settings.weapons = { weapon1 = "scimitar7", weapon2 = "scimitar8" }; sent, echoes = {}, {}
    game(LOST, REFUSED); expect(table.concat(sent, "|")).toBe("wield left scimitar7;wield right scimitar8;grip")
    expect(echoCount("scimitar7")).toBe(1); expect(echoCount("is not in your inventory")).toBe(1)
  end)
  it("trigger pve/002, empty slots: the pair of the inventory, else nothing is sent", function()
    local none = "You haven't got a weapon to do that with."
    both(); inventory(A, B); sent = {}; game("pve/002_Re_Wield.lua", none); expect(table.concat(sent, "|")).toBe("wield left 11;wield right 12")
    both(); inventory(A); sent = {}; game("pve/002_Re_Wield.lua", none); expect(#sent).toBe(0)
  end)
  it("it says so when it knows no two of them", function()
    both(); echoes = {}; game(LOST, REFUSED); expect(echoCount("levi setup weapons scan")).toBe(1)
    both(); inventory(A, B); echoes = {}; game(LOST, REFUSED); expect(echoCount("levi setup weapons scan")).toBe(0); expect(echoCount("wields both again")).toBe(1)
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
