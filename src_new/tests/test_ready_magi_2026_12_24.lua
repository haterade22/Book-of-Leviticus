-- test_ready_magi_2026_12_24.lua -- is a Magi ready for the tower? (board row q43, v4.7.860; docs/reviews/rca-ready-magi-2026-12-24.md)
-- Four readers and four refuters found in the Magi kite (mnemosyne/018) and around it: ways in which we stood in a deadly room for a second cast, or stepped
-- into the rest of the pack. The REAL code runs: the round (basher/001, 002, 014, 017), the swarm (009), the kite (018), the lock breakers (can(x)/003), and
-- the game's lines go through the real triggers (022, 778, 086). One shared Lua state: every global is restored at the end.
ataxia_isMaintainer = function() return true end -- the maintainer's items (misc_scripts/038); the runner puts it back

local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local TL = dofile("src_new/tests/trigger_lib.lua")
local LEV = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local MOT = LEV .. "magi_offense_tracking/"
local STORM_FILE, BOIL_LINE = MOT .. "022_Stormhammer_Cast.lua", "wield left staff569815;wield right shield45368;cast bloodboil"
local BELCH_FILE, STARE_FILE = LEV .. "778_Belch_Landed.lua", LEV .. "mnemosyne/086_Death_Stare_Kill.lua"
local STORM_LINE = "The sky above grows dark as you call upon powerful magics. Raising your hands balefully, you cause "
local BELCH_LINE = "Your rotten breath befouls the air, plaguing all who stand before you with choking filth."
local STARE_LINE = "A witch 1 freezes for a moment before dying. Instantly."

local clock = 90000
getEpoch = function() return clock end

local echoes = {}
function ataxiaEcho(m) echoes[#echoes + 1] = tostring(m) end
function get_Battlerage() end
function table.contains(t, v)
  if type(t) ~= "table" then return false end
  for _, x in pairs(t) do if x == v then return true end end
  return false
end
local sent = {}
send = function(c) sent[#sent + 1] = tostring(c) end
-- The paint calls of the real triggers.
selectCurrentLine = function() end
selectString = function() return 0 end
fg, bg, setBold, deselect, resetFormat = function() end, function() end, function() end, function() end, function() end

gmcp = { Room = { Info = { area = "", num = 7200, details = { "indoors" } } },
         Char = { Status = { class = "Magi" }, Vitals = { hp = 8000, maxhp = 20000, bal = "1", eq = "1" },
                  Defences = {} } }
ataxia = { settings = { separator = ";", sipping = { manause = 30 }, defences = { current = "" } },
           vitals = { hpp = 50, hp = 10000, maxhp = 20000, mp = 10000, maxmp = 10000, rage = 0 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, ownDenizens = { "ashbeast" },
                 fleeThresholdPct = 25, shieldThresholdPct = 40 }
ataxiaTemp = { denizenState = {} } -- basher/008 makes it at load; in the whole suite its reader is there
target = 101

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
ataxia.mnemosyne = {
  map = MAP, run = { ripple = 1 },
  explore = { on = true, fromRoom = 100, fromDir = "n" },
  _navRefusal = function() return nil end,
  _cfg = function() return cfg end,
  _roomHasDenizens = function() return count() > 0 end,
  _denizenCount = count,
  _scheduleTick = function() end,
  _tacticalArm = function() end,
  _disarmMove = function() end,
  _exploreEcho = function(m) echoes[#echoes + 1] = tostring(m) end,
  echo = function(m) echoes[#echoes + 1] = tostring(m) end,
  runHasAffix = function() return false end,
}

local function load(path)
  local okL, errL = pcall(dofile, path)
  if not okL then error("failed to load " .. path .. ": " .. tostring(errL), 0) end
end
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
load(SCR .. "ataxia/003_Queueing_Related.lua")
load(SCR .. "basher/001_Bashing_Functions.lua")
load(SCR .. "basher/002_Class_Bashing.lua")
load(SCR .. "basher/017_Magi_Reflection.lua")
load(SCR .. "mnemosyne/009_Swarm_Tactics.lua")
load(SCR .. "mnemosyne/018_Magi_Kite.lua")
load(SCR .. "can(x)/003_Lock_breakers.lua")
load(SCR .. "basher/014_Dead_Breath.lua")
trueDef = function(d) return tostring(d):lower() end
load(SCR .. "deffing/001_Defence_API.lua")
local M = ataxia.mnemosyne
local S, K = M.swarm, M.magiKite
function ataxiaBasher_assembleBattlerage() return "BRAGE" end
ataxiaBasher_magiStormPrep = function() end
ataxiaBasher_validTargets = function() return 0 end

local function body(file)
  local fh = assert(io.open(file, "r"))
  local src = fh:read("*a"); fh:close()
  return assert((loadstring or load)(assert(src:match("%]%]%-%-\r?\n(.*)$"), "no header: " .. file), file))
end
-- Deliver a line the way it reaches Mudlet: wrapped, each row on its own, through the real patterns.
local function deliver(file, l)
  local hit = false
  for _, row in ipairs(TL.wrap(l, 119)) do
    line = row
    if TL.anyMatches(TL.patterns(file), row) then body(file)(); hit = true end
  end
  line = nil
  return hit
end
local function has(s, part) return tostring(s):find(part, 1, true) ~= nil end
local function sentHas(part)
  for _, c in ipairs(sent) do if has(c, part) then return true end end
  return false
end
local function setHp(pct)
  ataxia.vitals.hpp = pct
  ataxia.vitals.hp, ataxia.vitals.maxhp = pct * 200, 20000
  gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = pct * 200, 20000
end
local function mobs(n, base)
  ataxia.denizensHere = {}
  for i = 1, n do ataxia.denizensHere[tostring((base or 100) + i)] = "a witch " .. i end
end
local function land(room, n)
  MAP.current = room
  gmcp.Room.Info.num = 7000 + room
  mobs(n or 0)
end
-- boon: the Hot Springs flag. Room 100 (cleared) is south of the fight room 200.
local function world(n, hp, boon)
  clock = 90000
  if K.active() then K.stop("fixture") end
  S.onRipple()
  sent, echoes = {}, {}
  ataxiaTemp = { denizenState = {} }
  ataxiaBasher_dmgSamples, ataxiaBasher_incSamples = {}, {}
  S._lastEmergencyAt, S._lastDisengageAt, S._hsSaid = nil, nil, nil
  S.state = "idle"
  S.recoverGround, S.recoverTarget, S.recoverStarted = nil, nil, nil
  if S._stopMoveWatch then S._stopMoveWatch("fixture") end
  if S._clearHold then S._clearHold() end
  cfg.swarm = { enabled = true, threshold = 3 }
  MAP.current = 200
  MAP.rooms = {
    [100] = { visited = true, exits = { north = 200 } },
    [200] = { visited = true, exits = { south = 100 } },
  }
  M.explore.on, M.explore.fromRoom, M.explore.fromDir = true, 100, "n"
  gmcp.Room.Info.num, gmcp.Room.Info.area, gmcp.Room.Info.details = 7200, "", { "indoors" }
  gmcp.Room.Info.name = nil
  gmcp.Char.Status.class = "Magi"
  gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
  ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, ownDenizens = { "ashbeast" },
                   fleeThresholdPct = 25, shieldThresholdPct = 40, shielded = false }
  ataxia.afflictions, ataxia.defences = {}, {}
  ataxia.vitals.mp, ataxia.vitals.maxmp = 10000, 10000
  mnemEvocationFire, mnemEvocationEarth, mnemMasterOfFour, mnemEvocationWater = false, false, false, false
  mnemWintersHeart, magiKkractle, mnemRollHide, mnemTerrorSkies, mnemDeluge = false, false, false, false, nil
  S.grounded, S.flying, S.flightConfirmed, S.flightUpAt, S.flightDownAt = nil, nil, nil, nil, nil
  magiHotSprings = boon ~= false
  target = 101
  mobs(n or 1)
  setHp(hp or 50)
end

local function round()
  sent = {}
  ataxiaBasher_assembleAttack()
  return sent[#sent]
end

function cecho() end
function affed(w) local v = ataxia.afflictions[w:lower()] if v == nil or v == false then return false end return type(v) ~= "number" or v > 0 end
treeCurableAffsV3 = { "asthma", "slickness", "anorexia", "clumsiness", "weariness", "paralysis", "stupidity" }

local WIELD = "wield left staff569815;wield right shield45368;"
local STORM = "cast stormhammer at 101 and 102 and 103"
local STEP = "setalias lvmove stand/leap s"
local function phase() return ataxiaTemp.magiKite and ataxiaTemp.magiKite.phase or "none" end
local function eq(up) gmcp.Char.Vitals.eq = up and "1" or "0" end
-- A room that we came into some time ago, on the walked grid: 300 - 100 - 200 (we stand in 200).
local function grid(n, hp, ago)
  world(n, hp, false)
  attemptedLockBreak, ataxiaTemp.class, ataxiaBasher.targetList = nil, "Magi", {}
  mnemDeathStare, mnemDeadBreath, mnemDeathtempest = false, false, false
  S._dyingFastAt, S._leftAt = nil, nil
  MAP.rooms = { [300] = { visited = true, exits = { north = 100 }, edges = { north = 100 } },
                [100] = { visited = true, exits = { north = 200, south = 300 }, edges = { north = 200, south = 300 } },
                [200] = { visited = true, exits = { south = 100 }, edges = { south = 100 } } }
  ataxiaTemp.mnemRoomEnteredAt, ataxiaTemp.denizensRoomAt = clock - (ago or 20), clock - (ago or 20) + 0.1
  M.run.ripple, M.run.boss = 10, nil
end
local function kiteIn(n, hp) grid(n or 3, hp or 30); S.onVitals(); sent = {} end

local ok, err = pcall(function()

describe("a kite that starts on the health line (v4.7.860)", function()
  it("after a pull whose step out it took away: the next round goes, it does not wait 8 s for a step that is gone", function()
    grid(3, 60, 0.5); M.run.ripple = 35
    ataxiaTemp.attackHits = { { room = 7200, sum = 4300, last = clock } }
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(S._retreatInFlight() and true or false).toBe(true)
    clock = clock + 0.3; setHp(34); S.onVitals()
    expect(phase()).toBe("cast"); expect(S.state).toBe("idle")
    expect(S._retreatInFlight() and true or false).toBe(false)
    expect(has(round(), STORM)).toBe(true)
  end)

  it("this visit's cast is out and its equilibrium still runs: the step out is queued now, with no second cast", function()
    grid(3, 38); cfg.swarm.threshold = 9
    round(); deliver(STORM_FILE, STORM_LINE); eq(false)
    clock = clock + 1; sent = {}; setHp(34); S.onVitals()
    expect(phase()).toBe("out"); expect(sentHas(STEP)).toBe(true)
    expect(sentHas("cast stormhammer")).toBe(false)
  end)

  it("with equilibrium up the cast goes first, as asked (\"Cast, step out, return\")", function()
    grid(3, 38); cfg.swarm.threshold = 9
    round(); deliver(STORM_FILE, STORM_LINE); eq(true)
    clock = clock + 5; sent = {}; setHp(34); S.onVitals()
    expect(phase()).toBe("cast"); expect(sentHas("lvmove")).toBe(false)
    -- a cast of the room before this one is no cast of this visit
    grid(3, 38); cfg.swarm.threshold = 9; ataxiaTemp.magiKiteCastAt, ataxiaTemp.magiKiteCastRoom = clock - 1, 100; eq(false)
    setHp(34); S.onVitals(); expect(phase()).toBe("cast")
  end)
end)

describe("dying fast in the cast phase (v4.7.860)", function()
  -- 20,000 maximum health: 10% is 2,000, under the panic floor of 3,000. The biggest blow is no lethal one.
  local function low(hp, rate)
    kiteIn(3, 30); expect(phase()).toBe("cast")
    ataxiaTemp.attackHits = { { room = 7200, sum = 1100, last = clock } }
    clock = clock + 1; setHp(hp)
    local real = ataxiaBasher_isDamageRateExtreme
    if rate then ataxiaBasher_isDamageRateExtreme = function() return true end end
    S.onVitals()
    ataxiaBasher_isDamageRateExtreme = real
    return phase()
  end
  it("health at the panic floor: out, no cast", function()
    expect(low(10)).toBe("out"); expect(sentHas(STEP)).toBe(true)
    sent = {}; ataxiaBasher_attack(); expect(#sent).toBe(0) -- the hold: no round deletes the step
  end)
  it("the damage-rate alarm at or under the escape line: out; without it the cast goes on", function()
    expect(low(25, true)).toBe("out"); expect(sentHas(STEP)).toBe(true)
    expect(low(25)).toBe("cast"); expect(sentHas("lvmove")).toBe(false)
  end)
  it("the alarm alone above the escape line takes no cast away (the death of 2026-12-07 10:03)", function()
    expect(low(60, true)).toBe("cast"); expect(sentHas("lvmove")).toBe(false)
  end)
  it("a kite that starts there leaves at once, also with the one retreat spent", function()
    grid(3, 10); S.onVitals(); expect(phase()).toBe("out"); expect(sentHas(STEP)).toBe(true)
    grid(3, 10); S.retreatSpentAt, ataxiaTemp.mnemSpentRipple = clock - 40, 10
    S.onVitals(); S.retreatSpentAt = nil
    expect(phase()).toBe("out"); expect(sentHas(STEP)).toBe(true)
  end)
end)

describe("not into the room where the rest of them stand (v4.7.860)", function()
  -- Five in 200; we pull, two follow us into 100.
  local function pulled(only, n)
    grid(n or 5, 80, 0.5)
    if only then MAP.rooms[100].exits.south, MAP.rooms[100].edges.south = nil, nil end
    S.onVitals(); if S.state == "idle" then S.onTick() end
    expect(S.state).toBe("pulling")
    round(); deliver(STORM_FILE, STORM_LINE); clock = clock + 4.7
    M.explore.fromRoom, M.explore.fromDir = 200, "s"
    MAP.current = 100; gmcp.Room.Info.num = 7100; ataxia.denizensHere = { ["101"] = "a witch 1", ["102"] = "a witch 2" }
    ataxiaTemp.mnemRoomEnteredAt, ataxiaTemp.denizensRoomAt = clock, clock + 0.1
    clock = clock + 3.2; S.onVitals(); S.onTick()
    sent = {}; setHp(34); S.onVitals()
  end
  it("three stayed in 200: the kite's way out of 100 is the other door", function()
    pulled(); expect(phase()).toBe("cast")
    expect(K.outDir()).toBe("s")
    round(); sent = {}; deliver(STORM_FILE, STORM_LINE)
    expect(sentHas("setalias lvmove stand/leap s")).toBe(true); expect(sentHas("leap n")).toBe(false)
  end)
  it("no other door: no kite, and it says why; with the explorer off that door is still a way out", function()
    pulled(true); expect(phase()).toBe("none")
    S.reset("test")                                       -- until then the swarm room has rank 2 and refuses itself
    expect(S._exitRank("n")).toBe(1)
    local dir, why = K.outDir()
    expect(dir).toBeNil(); expect(why).toBe("some were left alive in the only cleared room next door")
    M.explore.on = false; expect(K.outDir()).toBe("n"); M.explore.on = true
  end)
  it("two of three followed: the funnel keeps that door shut, and after its reset two may go to the one", function()
    pulled(true, 3); expect(phase()).toBe("none")
    expect(S.swarmRoom).toBe(200); expect(S._exitRank("n")).toBe(2)
    expect(select(2, K.outDir())).toBe("no cleared room next door")
    S.reset("test"); expect(S._stayedLately(200)).toBe("1")
    if S._retreatBlock() == nil then S.retreatSpentAt, ataxiaTemp.mnemSpentRipple = clock, 10 end
    expect(K.outDir()).toBe("n"); S.retreatSpentAt = nil
  end)
  it("they are dead now: the room is a way out again", function()
    pulled(true); S.reset("test"); expect(K.outDir()).toBeNil()
    for _, id in ipairs({ "103", "104", "105" }) do S._leftSlain(id) end
    expect(K.outDir()).toBe("n")
  end)

  -- The kite's own step out of 200, and one of the three comes along.
  local function followed(only)
    kiteIn(3, 34)
    if only then MAP.rooms[100].exits.south, MAP.rooms[100].edges.south = nil, nil end
    round(); deliver(STORM_FILE, STORM_LINE); expect(phase()).toBe("out")
    clock = clock + 2; K.step(34)
    clock = clock + 3; M.explore.fromRoom, M.explore.fromDir = 200, "s"
    MAP.current = 100; gmcp.Room.Info.num = 7100; ataxia.denizensHere = { ["101"] = "a witch 1" }
    ataxiaTemp.mnemRoomEnteredAt, ataxiaTemp.denizensRoomAt = clock, clock + 0.1
    K.step(34); clock = clock + 1.6; K.step(34); expect(phase()).toBe("cast"); sent = {}
  end
  it("one of three followed the kite's step: the next step goes to the room behind, not back to the two", function()
    followed(); expect(ataxiaTemp.magiKite.fight).toBe(100)
    expect(K.outDir()).toBe("s")
    ataxiaTemp.magiKiteRests = nil; expect(K.outDir()).toBe("n") -- without the note: the door we came by
  end)
  it("the ladder's way out at low health does not lead into the room where the kite left the others", function()
    followed(); ataxia.denizensHere = { ["101"] = "a witch 1", ["150"] = "a witch 50" }
    K.stop("test"); ataxiaTemp.mnemLeftRooms = nil
    local real = S._spentExemption
    S.retreatSpentAt, ataxiaTemp.mnemSpentRipple, S._spentExemption = clock, 10, function() return "low", "test" end
    local ok, err = pcall(function()
      expect(S._deadlyRest("n")).toBe("2"); expect(S._deadlyRest("s")).toBeNil()
      for _, id in ipairs({ "102", "103", "104", "105" }) do S._leftSlain(id) end
      expect(S._deadlyRest("n")).toBeNil()
    end)
    S._spentExemption, S.retreatSpentAt = real, nil
    if not ok then error(err, 0) end
  end)
  it("with no other door: not from one back to two; with the explorer off, or two here against one there, that door", function()
    followed(true); expect(K.outDir()).toBeNil()
    M.explore.on = false; expect(K.outDir()).toBe("n"); M.explore.on = true
    S._leftSlain("103"); ataxia.denizensHere["104"] = "a witch 4"; expect(K.outDir()).toBe("n")
  end)
  it("the two are dead now: the door we came by is first again", function()
    followed(); S._leftSlain("102"); S._leftSlain("103"); expect(K.outDir()).toBe("n")
  end)
end)

describe("some followed the kite and some stayed: the door back to its own old room (v4.7.860)", function()
  -- We land in `room` beside `ids`; the list is proven this room's.
  local function landIn(room, ids, dirIn, from)
    clock = clock + 3; M.explore.fromRoom, M.explore.fromDir = from, dirIn
    MAP.current = room; gmcp.Room.Info.num = 7000 + room; ataxia.denizensHere = {}
    for _, id in ipairs(ids) do ataxia.denizensHere[id] = "a witch " .. id end
    ataxiaTemp.mnemRoomEnteredAt, ataxiaTemp.denizensRoomAt, ataxiaTemp.denizensRoom = clock, clock + 0.1, 7000 + room
    K.step(34); clock = clock + 1.6
  end
  local function castOut() sent = {}; round(); deliver(STORM_FILE, STORM_LINE); clock = clock + 0.3; K.step(34) end
  -- 200 is the fight room; 101 and 102 come along to 100, `n` others stay. No other door.
  local function split(n, spent, hp)
    kiteIn(2 + n, 34)
    MAP.rooms[100].exits.south, MAP.rooms[100].edges.south = nil, nil
    castOut(); landIn(100, { "101", "102" }, "s", 200); K.step(34)
    expect(phase()).toBe("cast"); expect(ataxiaTemp.magiKite.fight).toBe(100)
    if spent then S.retreatSpentAt, ataxiaTemp.mnemSpentRipple = clock - 5, 10 else S.retreatSpentAt = nil end
    if hp then setHp(hp) end
    expect(S._retreatBlock() ~= nil).toBe(spent or false)
    return K.outDir()
  end
  -- What the ladder itself does on the next prompts, with the kite stopped as a refused door stops it.
  local function ladderSends()
    K.stop("test", { cool = true }); sent = {}
    for _ = 1, 4 do clock = clock + 0.5; S.onVitals() end
    return sentHas("setalias lvmove stand/leap n")
  end
  it("two here and two there: the kite steps through that door itself, and the ladder's one retreat is not spent on it", function()
    expect(split(2)).toBe("n")
    castOut(); expect(phase()).toBe("out"); expect(sentHas("setalias lvmove stand/leap n")).toBe(true)
    S.onVitals(); expect(phase()).toBe("out"); expect(S._retreatInFlight() and true or false).toBe(false); expect(S.retreatSpentAt).toBeNil()
  end)
  it("more there than here, at the escape line: the ladder leaps there while it has its retreat, so the kite does; with it spent we stay with the two", function()
    expect(split(3)).toBe("n"); expect(ladderSends()).toBe(true)
    expect(split(3, true)).toBeNil(); expect(ladderSends()).toBe(false)
    expect(split(2, true)).toBe("n"); expect(split(1, true)).toBe("n"); S.retreatSpentAt = nil
  end)
  it("above the escape line the ladder sends nothing, so not from two into four; dying fast it leaves at any health", function()
    expect(split(4, false, 60)).toBeNil(); expect(ladderSends()).toBe(false)
    expect(split(4, false, 36)).toBeNil(); expect(split(4, false, 35)).toBe("n")
    expect(split(2, false, 60)).toBe("n")
    local real = S._dyingFast
    split(4, false, 60); S._dyingFast = function() return true end
    local dying = K.outDir(); S._dyingFast = real
    expect(dying).toBe("n")
  end)
  it("the door stays shut when this kite is over, for 120 s and for this ripple; a kill and a visit take it off", function()
    expect(split(4, true)).toBeNil(); K.stop("test", { cool = true }); clock = clock + 10.5
    expect(K.active()).toBe(false); expect(K.outDir()).toBeNil()
    clock = clock + 105; expect(K.outDir()).toBeNil(); clock = clock + 5; expect(K.outDir()).toBe("n"); clock = clock - 20
    expect(K.outDir()).toBeNil(); M.run.ripple = 11; expect(K.outDir()).toBe("n")
    split(3, true); K.stop("test"); S._leftSlain("103"); expect(K.outDir()).toBe("n") -- two there now
    split(4, true); MAP.current = 200; K.stop("test"); MAP.current = 100; expect(K.outDir()).toBe("n")
    S.retreatSpentAt = nil
  end)
  it("back in that room with no kite, its own list ends the note: three who walked away shut no door, and a pull's newer count holds", function()
    split(4, true); K.stop("test", { cool = true }); ataxia.denizensHere = {}
    local function visit(proven)
      clock = clock + 3; MAP.current = 200; gmcp.Room.Info.num = 7200; ataxia.denizensHere = {}
      ataxiaTemp.mnemRoomEnteredAt, ataxiaTemp.denizensRoomAt, ataxiaTemp.denizensRoom = clock, clock + 0.1, proven and 7200 or 7100
      setHp(90); S.onVitals()
      MAP.current = 100; gmcp.Room.Info.num = 7100; ataxia.denizensHere = { ["160"] = "a witch 60", ["161"] = "a witch 61" }
      setHp(34); return K.outDir()
    end
    expect(visit(false)).toBeNil(); expect(visit(true)).toBe("n")
    split(1, true); K.stop("test", { cool = true }); visit(true)
    ataxiaTemp.mnemLeftRooms = { ripple = 10, rooms = { [200] = { ids = { ["103"] = true, ["104"] = true, ["105"] = true, ["106"] = true }, at = clock } } }
    expect(K.outDir()).toBeNil(); S.retreatSpentAt = nil
  end)
  it("the door is judged by the reading that the kite's start was judged by, not by an older one", function()
    split(4, false, 60); expect(K.outDir()).toBeNil(); expect(K.outDir(34)).toBe("n")
    K.stop("test"); expect((K.wanted(34))).toBe(true)
  end)
  it("nobody follows: they all stand in there, and the next kite in this room knows it", function()
    kiteIn(3, 34); MAP.rooms[100].exits.south, MAP.rooms[100].edges.south = nil, nil
    castOut(); landIn(100, {}, "s", 200); eq(false); K.step(34); K.step(34); K.step(34) -- three looks, one note
    expect(phase()).toBe("away"); eq(true); K.stop("test")
    ataxia.denizensHere = { ["160"] = "a witch 60", ["161"] = "a witch 61" }; setHp(60)
    expect(K.outDir()).toBeNil(); setHp(34); expect(K.outDir()).toBe("n")
  end)
  it("three rooms: each keeps who stayed in it, and who came along is off the older one", function()
    kiteIn(3, 34); castOut(); landIn(100, { "101", "150" }, "s", 200); K.step(34)
    castOut(); landIn(300, { "150" }, "s", 100); K.step(34)
    local R = ataxiaTemp.magiKiteRests.rooms
    expect(R[200].ids["102"] ~= nil and R[200].ids["103"] ~= nil).toBe(true); expect(R[200].ids["101"]).toBeNil()
    expect(R[100].ids["101"] ~= nil).toBe(true); expect(R[300]).toBeNil()
  end)
  it("one who dies while the step waits, under a list that is not proven, is not one of the rest", function()
    kiteIn(3, 34); castOut(); expect(S._roomListProven()).toBe(false); S._leftSlain("103")
    landIn(100, { "101" }, "s", 200); K.step(34)
    local ids = ataxiaTemp.magiKiteRests.rooms[200].ids
    expect(ids["103"]).toBeNil(); expect(ids["102"] ~= nil).toBe(true)
  end)
  it("where the ladder would hover, not leap, more there than here is no way out", function()
    expect(split(3)).toBe("n")
    local realIn, realHover = S._indoors, S._canHover
    S._indoors, S._canHover = function() return false end, function() return true end
    local there = K.outDir()
    S._indoors, S._canHover = realIn, realHover
    expect(there).toBeNil()
  end)
  it("a blow of that room over our health: the two beside us may have given it; one of another kind in there, known for such a blow, shuts the door", function()
    split(1, true) -- 34% of 20,000 is 6,800
    ataxiaTemp.attackHits = { { room = 200, sum = 7000, last = clock - 6 } }; expect(K.outDir()).toBe("n")
    local rest = ataxiaTemp.magiKiteRests.rooms[200].ids
    expect(rest["103"]).toBe(ataxiaBasher_mobKey("a witch 3"))
    local OGRE = ataxiaBasher_mobKey("an ogre")
    rest["103"] = OGRE; expect(K.outDir()).toBe("n")
    ataxiaTemp.magiKiteBlows = { [OGRE] = { [10] = 6700 } }; expect(K.outDir()).toBe("n")
    ataxiaTemp.magiKiteBlows = { [OGRE] = { [10] = 7000 } }; expect(K.outDir()).toBeNil()
    ataxia.denizensHere["102"] = "an ogre"; expect(K.outDir()).toBe("n") -- one of them is here as well
    S.retreatSpentAt = nil
  end)
  it("one who always comes after the settle time: the third landing in a row beside somebody ends the kite, with no pursuit", function()
    kiteIn(3, 34)
    MAP.rooms[100].exits.south, MAP.rooms[100].edges.south = nil, nil
    castOut(); landIn(100, { "150" }, "s", 200); K.step(34)
    expect(phase()).toBe("cast"); expect(ataxiaTemp.magiKite.follows).toBe(0)
    ataxia.denizensHere["101"] = "a witch 1"
    castOut(); expect(phase()).toBe("out"); landIn(200, { "103" }, "n", 100); K.step(34)
    expect(phase()).toBe("cast"); expect(ataxiaTemp.magiKite.follows).toBe(0)
    ataxia.denizensHere["101"] = "a witch 1"
    castOut(); expect(phase()).toBe("out"); landIn(100, { "150" }, "s", 200); K.step(34)
    expect(K.active()).toBe(false); expect(S._pursued() and true or false).toBe(false)
    expect(has(ataxiaTemp.magiKiteLastStop, "each of the last 3 rooms")).toBe(true)
  end)
  it("a landing where nobody is starts that count again", function()
    kiteIn(3, 34); castOut(); ataxiaTemp.magiKite.crowded = 2
    landIn(100, {}, "s", 200); K.step(34)
    expect(K.active()).toBe(true); expect(ataxiaTemp.magiKite.crowded).toBe(0)
  end)
  it("one who walks in while the step waits for its equilibrium stood with us too: he follows, or he is one of the rest", function()
    kiteIn(3, 34); castOut(); ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 7200, clock - 1
    ataxia.denizensHere["120"] = "a witch 20"; K.step(34); landIn(100, { "120" }, "s", 200); K.step(34)
    expect(ataxiaTemp.magiKite.follows).toBe(1)
    local n = 0; for _ in pairs(ataxiaTemp.magiKiteRests.rooms[200].ids) do n = n + 1 end
    expect(n).toBe(4)
    -- a list that is not this room's says nothing about who stands here
    kiteIn(3, 34); castOut(); ataxiaTemp.denizensRoom = 7999; ataxia.denizensHere = {}; K.step(34)
    expect(ataxiaTemp.magiKite.inThere.ids["103"] ~= nil).toBe(true)
    -- the next room's list comes just before its Room.Info, under our room's number
    kiteIn(3, 34); castOut(); ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 7200, clock - 0.1
    ataxia.denizensHere = { ["150"] = "a witch 50" }; K.step(34)
    expect(ataxiaTemp.magiKite.inThere.ids["103"] ~= nil).toBe(true); expect(ataxiaTemp.magiKite.inThere.ids["150"]).toBeNil()
  end)
  it("health not known (0 in a blackout): the kite's own clock waits next door, for K.AWAY_MAX s at most", function()
    kiteIn(3, 34); castOut(); landIn(100, {}, "s", 200); sent = {}
    local realHp = ataxiaBasher_safeHp
    ataxiaBasher_safeHp = function() return 0 end
    K.step(0); expect(phase()).toBe("away"); expect(ataxiaTemp.magiKite.waitSaid).toBe("blind"); expect(#sent).toBe(0)
    clock = clock + K.AWAY_MAX + 0.1; K.step(0); local after = phase()
    -- the 20 s run from the first look without a reading, not from the arrival
    ataxiaBasher_safeHp = realHp; kiteIn(3, 34); castOut(); landIn(100, {}, "s", 200)
    ataxiaTemp.magiKite.arrivedAt = clock - 30; sent = {}
    ataxiaBasher_safeHp = function() return 0 end; K.step(0); local late = phase()
    ataxiaBasher_safeHp = realHp
    expect(after).toBe("back"); expect(late).toBe("away")
    K.step(34); expect(phase()).toBe("back"); expect(ataxiaTemp.magiKite.blindAt).toBeNil()
    kiteIn(3, 34); castOut(); landIn(100, {}, "s", 200); K.step(34); expect(phase()).toBe("back")
  end)
end)

describe("the ladder's one retreat is spent, and its door leads to fewer (v4.7.860)", function()
  -- We stand in 100 with two; `n` of them stayed in 200, the only cleared door unless `other`.
  local function left(n, spent, other)
    grid(2, 30); sent = {}
    MAP.current = 100; gmcp.Room.Info.num = 7100
    if not other then MAP.rooms[100].exits.south, MAP.rooms[100].edges.south = nil, nil end
    M.explore.fromRoom, M.explore.fromDir = 200, "s"
    ataxiaTemp.mnemRoomEnteredAt, ataxiaTemp.denizensRoomAt = clock - 5, clock - 4.9
    local ids = { ["101"] = true }
    for i = 1, n do ids[tostring(150 + i)] = true end
    ataxiaTemp.mnemLeftRooms = { ripple = 10, rooms = { [200] = { ids = ids, at = clock - 5 } } }
    if spent then S.retreatSpentAt, ataxiaTemp.mnemSpentRipple = clock - 5, 10 else S.retreatSpentAt = nil end
    expect(S._stayedLately(200)).toBe(tostring(n)); expect(S._retreatBlock() ~= nil).toBe(spent)
    return K.outDir()
  end
  it("two here and one there: the kite takes that door, and it starts and steps there", function()
    expect(left(1, true)).toBe("n")
    S.onVitals(); expect(phase()).toBe("cast")
    round(); sent = {}; deliver(STORM_FILE, STORM_LINE); S.retreatSpentAt = nil
    expect(phase()).toBe("out"); expect(sentHas("setalias lvmove stand/leap n")).toBe(true)
  end)
  it("as many there or more, or a ladder that still has its retreat, or another door: not that door", function()
    expect(left(2, true)).toBeNil(); expect(left(3, true)).toBeNil()
    expect(left(1, false)).toBeNil()
    expect(left(1, true, true)).toBe("s")
    S.retreatSpentAt = nil
  end)
  it("not beside one whose last blow is over our health; a nightmare that formed in there counts for one; a summoner: no count", function()
    left(1, true) -- 30% of 20,000 is 6,000
    ataxiaTemp.attackHits = { { room = 200, sum = 5900, last = clock - 6 } }; expect(K.outDir()).toBe("n")
    ataxiaTemp.attackHits = { { room = 200, sum = 7000, last = clock - 6 } }; expect(K.outDir()).toBeNil()
    ataxiaTemp.attackHits = { { room = 200, sum = 7000, last = clock - 40 } }; expect(K.outDir()).toBe("n")
    ataxiaTemp.mnemLeftRooms.rooms[200].spawned = true; expect(K.outDir()).toBeNil()
    left(1, true); ataxiaTemp.mnemSummoner = { key = "x", name = "x", ripple = 10, at = clock }; expect(K.outDir()).toBeNil()
    S.retreatSpentAt = nil
  end)
  local function intoTheOne(explorer)
    left(1, true); S.onVitals(); round(); deliver(STORM_FILE, STORM_LINE); S.retreatSpentAt = nil
    clock = clock + 2; M.explore.fromRoom, M.explore.fromDir = 100, "n"
    MAP.current = 200; gmcp.Room.Info.num = 7200; ataxia.denizensHere = { ["151"] = "a witch 51" }
    ataxiaTemp.mnemRoomEnteredAt, ataxiaTemp.denizensRoomAt = clock, clock + 0.1
    MAP.rooms[100].visited = true
    M.explore.on = explorer
    K.step(30); clock = clock + 1.6; K.step(30)
    M.explore.on = true
    expect(phase()).toBe("cast"); expect(ataxiaTemp.magiKite.fight).toBe(200)
    return ataxiaTemp.magiKite.follows
  end
  it("the one who stood in there before us is no follower: we hit him, with no count, no pursuit, and no way back to the two", function()
    expect(intoTheOne(true)).toBe(0); expect(S._pursued() and true or false).toBe(false)
    expect(K.outDir()).toBeNil()
    -- with the explorer off each door is a way out, and the count is what ends the way back and forth
    expect(intoTheOne(false)).toBe(1)
  end)
end)

describe("a boss alone who comes along (v4.7.860)", function()
  local function boss(follows, sky)
    grid(1, 30); M.run.ripple, M.run.boss = 25, "a witch 1"
    if follows then ataxiaTemp.mnemBossFollows = { ripple = 25, id = "101" } end
    if sky then gmcp.Room.Info.details, gmcp.Room.Info.name = {}, "A windswept plain" end
    ataxiaTemp.attackHits = { { room = 7200, sum = 1500, last = clock, at = clock } }
    local okW, why = K.wanted(30)
    M.run.boss = nil
    return okW and true or false, tostring(why)
  end
  it("no step out from him: the cast and the stand of reflections are worth more; the sky is still a way", function()
    expect((boss(false))).toBe(true)
    local okW, why = boss(true)
    expect(okW).toBe(false); expect(why).toBe(S._loneFollower() or why); expect(why ~= "nil").toBe(true)
    expect((boss(true, true))).toBe(true)
  end)
end)

describe("a rider is the kite's one cast too (v4.7.860)", function()
  local realBoon = ataxiaBasher_towerBoon
  local function boons(...) for _, n in ipairs({ ... }) do _G[n] = true end; ataxiaBasher_towerBoon = function(f) return f == true end end
  it("the belch's landing line steps us out", function()
    kiteIn(3, 30); boons("mnemDeadBreath")
    expect(round()).toBe("queue addclearfull freestand belch"); sent = {}
    expect(deliver(BELCH_FILE, BELCH_LINE)).toBe(true)
    expect(phase()).toBe("out"); expect(sentHas(STEP)).toBe(true)
    -- the plain belch line, with no boon, hits nobody: no step
    kiteIn(3, 30); deliver(BELCH_FILE, "You belch loudly, much to the disgust of those around you."); expect(phase()).toBe("cast")
  end)
  it("Death Stare's kill line steps us out, but not when nobody is left", function()
    kiteIn(3, 30); boons("mnemDeathStare")
    expect(has(round(), "consider 101")).toBe(true); sent = {}
    expect(deliver(STARE_FILE, STARE_LINE)).toBe(true)
    expect(phase()).toBe("out"); expect(sentHas(STEP)).toBe(true)
    kiteIn(3, 30); ataxia.denizensHere = {}; deliver(STARE_FILE, STARE_LINE); expect(phase()).toBe("cast")
  end)
  it("a soulstorm waits for the cast; outside the kite it goes", function()
    local real = ataxiaBasher_deathtempestStorm
    ataxiaBasher_deathtempestStorm = function() return "soulstorm 101" end
    kiteIn(3, 30); expect(has(round(), "soulstorm")).toBe(false); expect(has(sent[#sent], STORM)).toBe(true)
    grid(1, 90); expect(has(round(), "soulstorm 101")).toBe(true)
    ataxiaBasher_deathtempestStorm = real
  end)
  it("the wand of reflection is pointed: out while its reflections stand", function()
    kiteIn(3, 30); ataxiaBasher.wandReflection = true; ataxia.wandReflectionThreshold = 25
    round(); sent = {}
    expect(phase()).toBe("cast")
    -- 23% of 20,000 is above the panic floor: under it the kite leaves on its own before the wand is asked.
    kiteIn(3, 23); expect(phase()).toBe("cast"); ataxiaBasher.wandReflection = true
    sent = {}; ataxiaBasher_attack()
    expect(sentHas("point wand")).toBe(true); expect(phase()).toBe("out"); expect(sentHas(STEP)).toBe(true)
    -- and the wait for 70% health is over with the step out: it held the cast of the next visit
    expect(ataxiaTemp.wandReflectActive).toBeNil()
    -- with no kite the wait stands, as before
    grid(1, 23); cfg.swarm.enabled = false; ataxiaBasher.wandReflection = true; round()
    expect(sentHas("point wand")).toBe(true); expect(ataxiaTemp.wandReflectActive).toBe(true)
    -- a kite that starts during the wait: out too, and with no way out the wait stays (an attack would destroy the reflections)
    ataxiaTemp.wandReflectActive = true; cfg.swarm.enabled = true; kiteIn(3, 30)
    ataxiaTemp.wandReflectActive, ataxiaTemp.wandReflectAt, ataxiaBasher.wandReflection = true, clock, true
    ataxiaBasher_attack(); expect(phase()).toBe("out"); expect(sentHas(STEP)).toBe(true); expect(ataxiaTemp.wandReflectActive).toBeNil()
    kiteIn(3, 30); MAP.rooms[100].visited = false
    ataxiaTemp.wandReflectActive, ataxiaTemp.wandReflectAt, ataxiaBasher.wandReflection = true, clock, true
    ataxiaBasher_attack(); expect(phase()).toBe("none"); expect(ataxiaTemp.wandReflectActive).toBe(true); expect(sentHas("stormhammer")).toBe(false)
    ataxia.wandReflectionThreshold = nil
  end)
  it("off equilibrium the step is queued first: its cq all would delete a point that the game holds", function()
    kiteIn(3, 23); ataxiaBasher.wandReflection = true; ataxia.wandReflectionThreshold = 25
    sent = {}; eq(false); ataxiaBasher_attack(); eq(true)
    local at, all, step
    for i, c in ipairs(sent) do if has(c, "point wand") then at = i end; if has(c, "cq all") then all = i end; if has(c, "lvmove") then step = i end end
    expect(at ~= nil and step ~= nil and all ~= nil).toBe(true); expect(all < at).toBe(true); expect(step < at).toBe(true)
    ataxia.wandReflectionThreshold = nil
  end)
  ataxiaBasher_towerBoon = realBoon
end)

describe("a lock cure and the kite's one cast (v4.7.860)", function()
  local function beat(affs)
    sent, ataxia.afflictions, attemptedLockBreak = {}, affs, nil
    ataxia_lockBreakHeartbeat()
    return sentHas("cast bloodboil")
  end
  it("a pair waits for the cast and for the step; a complete lock breaks at once; next door the pair goes", function()
    kiteIn(3, 30); expect(beat({ asthma = true, slickness = true })).toBe(false)
    kiteIn(3, 30); expect(beat({ asthma = true, slickness = true, anorexia = true })).toBe(true)
    kiteIn(3, 30); round(); deliver(STORM_FILE, STORM_LINE); expect(phase()).toBe("out")
    expect(beat({ asthma = true, slickness = true })).toBe(false)
    ataxia.afflictions = {}; clock = clock + 5; land(100, 0); K.step(34); expect(phase()).toBe("away")
    expect(beat({ asthma = true, slickness = true })).toBe(true)
  end)
  it("under peace, which keeps the cast back, the pair does not wait; in a web the game refuses the cure too; the queued step still goes first", function()
    for _, t in ipairs({ { true, "peace" }, { false, "webbed" }, { false, "peace", "webbed" }, { false, "peace", "aeon" } }) do
      kiteIn(3, 30); expect(K.castReady()).toBe(true)
      local a = { asthma = true, slickness = true }
      for i = 2, #t do a[t[i]] = true end
      expect(beat(a)).toBe(t[1])
    end
    kiteIn(3, 30); round(); deliver(STORM_FILE, STORM_LINE); expect(phase()).toBe("out")
    expect(beat({ asthma = true, slickness = true, peace = true })).toBe(false)
  end)
end)

describe("the Hot Springs heal in the waits next door (v4.7.860)", function()
  local function next_(sum, explorer)
    kiteIn(3, 34); magiHotSprings = true
    round(); deliver(STORM_FILE, STORM_LINE); clock = clock + 5; setHp(45)
    ataxiaTemp.attackHits = { { room = 7200, sum = sum, last = clock } }
    M.explore.on = explorer
    land(100, 0); K.step(45); clock = clock + 1.6; sent = {}; K.step(45)
    M.explore.on = true
    return sentHas(BOIL_LINE), phase()
  end
  it("a blow that two of would kill: we wait, and the heal goes", function()
    local boil, ph = next_(5000, true); expect(ph).toBe("away"); expect(boil).toBe(true)
  end)
  it("the explorer off and going back in unsafe: we wait, and the heal goes", function()
    local boil, ph = next_(9500, false); expect(ph).toBe("away"); expect(boil).toBe(true)
  end)
  it("a bleed that must clot first: the same", function()
    local real = M._bleedHold
    M._bleedHold = function() return true, 300 end; M._bleedText = M._bleedText or function(b) return tostring(b) end
    local boil, ph = next_(500, true); M._bleedHold = real
    expect(ph).toBe("away"); expect(boil).toBe(true)
  end)
end)

describe("a Magi of 8,900 maximum health: the panic floor of 3000 is near the 35% line (v4.7.860)", function()
  local function abs(h, max)
    max = max or 8900
    ataxia.vitals.hp, ataxia.vitals.maxhp, ataxia.vitals.hpp = h, max, math.floor(h / max * 100 + 0.5)
    gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = h, max
  end
  local function start(h, max) grid(3, 34); abs(h, max); S.onVitals(); return phase() end
  -- Out on the cast, landed next door, healed to `h`; the biggest blow of the last 30 s was `blow`.
  local function nextDoor_(h, blow, floor, springs, max)
    start(3100); cfg.swarm.panicHp, magiHotSprings = floor, springs == true; round(); deliver(STORM_FILE, STORM_LINE); clock = clock + 5
    ataxiaTemp.attackHits = blow and { { room = 7200, sum = blow, last = clock } } or {}
    land(100, 0); ataxia.vitals.hpp = 40; K.step(40); clock = clock + 1.6; abs(h, max); sent, echoes = {}, {}; K.step(ataxia.vitals.hpp)
    return phase()
  end
  it("at 3,100 (35%) the cast goes, at 2,990 we leave first; with 7,400 the floor is above the line: out, and the recovery heals next door", function()
    expect(start(3100)).toBe("cast"); expect(start(2990)).toBe("out")
    expect(start(2590, 7400)).toBe("out"); expect(ataxiaTemp.magiKite.cycles).toBe(0)
    clock = clock + 2; land(100, 0); K.step(35); clock = clock + 1.6; K.step(35)
    expect(phase()).toBe("none"); expect(S.state).toBe("recovering")
  end)
  it("with little maximum health the lower escape line counts: no wait at 5,000 of 5,000 for a blow of 2,100", function()
    expect(nextDoor_(5000, 2100, nil, false, 5000)).toBe("back")
    expect(nextDoor_(3700, 800, nil, false, 7400)).toBe("back")
    expect(nextDoor_(3300, 800, nil, false, 7400)).toBe("away") -- under 35% of 7,400 (2,590) with that blow
  end)
  it("a wait next door does not use up the time that a bound prompt gets: 21 s of waiting, one prompt of paralysis, then back", function()
    expect(nextDoor_(3400, 1000)).toBe("away")
    clock = clock + 21; ataxiaTemp.attackHits[1].last = clock; K.step(38); expect(phase()).toBe("away")
    abs(4200); ataxia.afflictions.paralysis = true; K.step(47); expect(phase()).toBe("away")
    ataxia.afflictions.paralysis = nil; K.step(47); expect(phase()).toBe("back")
  end)
  it("in the air the same: up at 3,400 with a blow of 600, down at 3,700; past K.AIR_MAX the hover takes the flight", function()
    local function air(h, more)
      grid(3, 34); gmcp.Room.Info.details, gmcp.Room.Info.name = {}, "A windswept plain"
      abs(3100); S.onVitals(); round(); deliver(STORM_FILE, STORM_LINE); expect(phase()).toBe("up")
      ataxiaTemp.attackHits = { { room = 7200, sum = 600, last = clock } }
      gmcp.Room.Info.name = "Flying above A windswept plain"; ataxia.denizensHere = {}
      clock = clock + 1; K.step(35); clock = clock + (more or 6); ataxiaTemp.attackHits[1].last = clock
      abs(h); sent = {}; K.step(ataxia.vitals.hpp)
      return phase()
    end
    expect(air(3400)).toBe("air"); expect(sentHas("land")).toBe(false)
    expect(air(3700)).toBe("down"); expect(sentHas("land")).toBe(true)
    expect(air(3400, K.AIR_MAX + 1)).toBe("none"); expect(sentHas("land")).toBe(false)
    -- health not known (0 in a blackout): up, for K.AWAY_MAX s at most
    local realHp = ataxiaBasher_safeHp
    ataxiaBasher_safeHp = function() return 0 end
    local first, said, later = air(5000), ataxiaTemp.magiKite and ataxiaTemp.magiKite.waitSaid, nil
    clock = clock + K.AWAY_MAX + 0.1; K.step(0); later = phase()
    ataxiaBasher_safeHp = realHp
    expect(first).toBe("air"); expect(said).toBe("blind"); expect(later).toBe("down")
  end)
  it("next door we wait for one blow above the floor: in at 3,400 with a blow of 600 we would leave again with no cast", function()
    expect(nextDoor_(3400, 600, 3000, true)).toBe("away"); expect(sentHas("lvmove")).toBe(false)
    expect(has(table.concat(echoes, " "), "one blow of 600 in there would put us under 3000")).toBe(true)
    expect(sentHas(BOIL_LINE)).toBe(true) -- the wait heals
    expect(nextDoor_(3700, 600)).toBe("back"); expect(sentHas("setalias lvmove stand/n")).toBe(true)
  end)
  it("no floor (0), or no blow known: no such wait", function()
    expect(nextDoor_(3400, 600, 0)).toBe("back"); expect(nextDoor_(3400, nil)).toBe("back")
  end)
end)

describe("the kite starts while the pull's slow walk is under way (merge review of v4.7.860)", function()
  -- A pull in room 200: the stormhammer is out, the queued step south runs, and the game says that we walk slowly. Then a prompt at `hp`; 0.7 s later we
  -- stand in 100, where nobody is. What we sent on the arrival comes back.
  local function walkOut(leg, slowline, hp)
    grid(3, 60, 0.5); M.run.ripple = 35
    if leg then ataxia.afflictions.brokenleftleg = true end
    ataxiaTemp.attackHits = { { room = 7200, sum = 4300, last = clock } }
    S.onVitals(); if S.state == "idle" then S.onTick() end
    round(); deliver(STORM_FILE, STORM_LINE)
    expect(S.state).toBe("pulling")
    clock = clock + 4.7
    if slowline then S.onMoveLine(slowline); if S._moveWatch and not S._moveWatch.slowAt then S.onSlowWalk() end end
    clock = clock + 0.3; sent = {}; setHp(hp)
    S.onVitals()
    local started, spent = phase(), S._retreat ~= nil
    clock = clock + 0.7; sent = {}
    MAP.current = 100; gmcp.Room.Info.num = 7100; M.explore.fromRoom, M.explore.fromDir = 200, "s"
    S.onRoomInfo(); ataxia.denizensHere = {}; ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 7100, clock
    S.onVitals(); clock = clock + 0.3; S.onVitals()
    local out = table.concat(sent, " | ")
    S.reset("test"); if K.active() then K.stop("test") end
    return started, spent, out
  end
  it("a hobble: that step still lands, so the retreat is spent and nothing takes us back into the pack", function()
    local started, spent, out = walkOut(true, "You slowly hobble south.", 34)
    expect(started ~= "none").toBe(true); expect(spent).toBe(true)
    expect(has(out, "/n")).toBe(false); expect(has(out, "leap n")).toBe(false)
  end)
  it("frozen, on whole legs: the same", function()
    local started, spent, out = walkOut(false, "You begin moving your frozen body slowly south.", 34)
    expect(started ~= "none").toBe(true); expect(spent).toBe(true)
    expect(has(out, "/n")).toBe(false); expect(has(out, "leap n")).toBe(false)
  end)
  it("no walk under way: the step was in the queue, the reset took it, and its note goes too", function()
    local started, spent = walkOut(false, nil, 34)
    expect(started ~= "none").toBe(true); expect(spent).toBe(false)
  end)
end)

describe("the pull hit against a shield, and mana that we do not have (v4.7.860)", function()
  local realPending = S.pullHitPending
  local function hit(n, shielded, mp)
    grid(n, 90); ataxiaBasher.shielded = shielded; ataxia.vitals.mp = mp or 10000
    S.pullHitPending = function() return true end
    local cmd, kind = ataxiaBasher_magiPullHit()
    local whole = ataxiaBasher_magiBashing()
    S.pullHitPending = realPending
    return cmd, kind, whole
  end
  it("our target's shield is up: at another one; alone the erode, before the battlerage", function()
    local cmd, kind = hit(2, true); expect(cmd).toBe("staff cast horripilation at 102"); expect(kind).toBe("staffcast")
    local whole; cmd, kind, whole = hit(1, true)
    expect(cmd).toBe("cast erode at 101"); expect(kind).toBe("erode"); expect(whole).toBe(WIELD .. "cast erode at 101;BRAGE")
    cmd, kind, whole = hit(1, false)
    expect(cmd).toBe("staff cast horripilation at 101"); expect(whole).toBe(WIELD .. "BRAGE;staff cast horripilation at 101")
    cmd, kind = hit(3, true); expect(kind).toBe("stormhammer") -- it needs no answer to a shield (as in the kite)
  end)
  it("a room cast that costs more than our mana is not ordered; an unknown reading does not stop it", function()
    grid(3, 90)
    local function casts(mp)
      ataxia.vitals.mp = mp; mnemWintersHeart, mnemEvocationFire, mnemEvocationEarth, mnemEvocationWater = true, true, true, true
      local out = {}
      for _, f in ipairs({ ataxiaBasher_winterDeepfreeze, ataxiaBasher_magiQuake, ataxiaBasher_magiFlood, ataxiaBasher_magiHellfumes }) do out[#out + 1] = f("") ~= "" and "yes" or "no" end
      mnemWintersHeart, mnemEvocationFire, mnemEvocationEarth, mnemEvocationWater = false, false, false, false
      ataxia.vitals.mp, ataxiaTemp.floodFirstPickAt = 10000, nil
      return table.concat(out, " ") -- 500, 250, 250 and 200 mana (BASE)
    end
    expect(casts(500)).toBe("yes yes yes yes"); expect(casts(499)).toBe("no yes yes yes")
    expect(casts(249)).toBe("no no no yes"); expect(casts(199)).toBe("no no no no"); expect(casts(0)).toBe("yes yes yes yes")
  end)
  it("a kept erode with no shield up any more is the staffcast; against the shield it stays", function()
    grid(1, 90); ataxiaBasher.shielded = false
    expect((ataxiaBasher_refreshHit(WIELD .. "cast erode at 101", clock, 101))).toBe(WIELD .. "staff cast horripilation at 101")
    ataxiaBasher.shielded = true
    expect((ataxiaBasher_refreshHit(WIELD .. "cast erode at 101", clock, 101))).toBe(WIELD .. "cast erode at 101")
    ataxiaBasher.shielded = false
  end)
  it("a kept stormhammer that we cannot pay goes in as the staffcast", function()
    grid(3, 90)
    ataxia.vitals.mp = 1199; expect((ataxiaBasher_refreshHit(WIELD .. STORM, clock, 101))).toBe(WIELD .. "staff cast horripilation at 101")
    ataxia.vitals.mp = 1200; expect((ataxiaBasher_refreshHit(WIELD .. STORM, clock, 101))).toBe(WIELD .. STORM)
    ataxia.vitals.mp = 0; expect((ataxiaBasher_refreshHit(WIELD .. STORM, clock, 101))).toBe(WIELD .. STORM)
    ataxia.vitals.mp = 10000
  end)
end)

end)
if K and K.active and K.active() then pcall(K.stop, "test end") end
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
