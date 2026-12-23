-- test_panic_back_in_room_2026_12_17.lua -- the panic's 10 s cooldown does not hold in the room the last panic fled
-- (009 S._backInPanicRoom, death 2026-12-15 11:58:59, ripple 52, Runewarden, four robed dwarves in room 69024).
-- The death: DYING FAST tumbled se out of 69024 at 11:58:49.687 into the dead end 69056, which healed us to 100%; at
-- 57.372 we stood in 69024 again and the panic was refused, "the last panic was 7.8s ago (cooldown 10s)", then 9.3 s; dead
-- at 59.349. The replay of that death (replay/scenarios/2026-12-15_115859.lua) holds the end-to-end property; this file
-- holds each gate of the exception, with the death's own rooms, health and `Health lost:` lines, through the REAL trigger
-- (351_Health_Lost_By_Type) and the real 009 / basher/001. The map and the game are stand-ins. Live-check row 450.
-- One shared Lua state: every global is restored at the end.

ataxia_isMaintainer = function() return true end
local mock = require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock = 70000
getEpoch = function() return clock end
local sent, echoes = {}, {}
registerAnonymousEventHandler = function() return 1 end
killAnonymousEventHandler = function() end
send = function(c) sent[#sent + 1] = tostring(c) end
ataxiaEcho = function(m) echoes[#echoes + 1] = tostring(m) end
leviEcho = function(_, m) echoes[#echoes + 1] = tostring(m) end
cecho = function() end
ataxia_boxEcho = function() end
tempTimer = function() return 1 end
killTimer = function() end

local OFFSETS = { north = { 0, 1 }, south = { 0, -1 }, east = { 1, 0 }, west = { -1, 0 }, northeast = { 1, 1 },
                  northwest = { -1, 1 }, southeast = { 1, -1 }, southwest = { -1, -1 } }
local OPP = { north = "south", south = "north", east = "west", west = "east", northeast = "southwest",
              southwest = "northeast", northwest = "southeast", southeast = "northwest", up = "down", down = "up" }
local LONG = { n = "north", s = "south", e = "east", w = "west", d = "down", u = "up", ne = "northeast",
               nw = "northwest", se = "southeast", sw = "southwest" }
local SHORT = {}
for s, l in pairs(LONG) do SHORT[l] = s end
local MAP = { rooms = {}, OFFSETS = OFFSETS, OPPOSITE = OPP }
function MAP.normDir(d) return LONG[d] or (SHORT[d] and d) or nil end
function MAP.shortDir(d) return SHORT[d] or d end

local cfg = { swarm = { enabled = true, threshold = 3 } }
gmcp = { Room = { Info = { num = 69024, details = { "indoors" } } },
         Char = { Status = { class = "Runewarden" }, Vitals = { bal = "1", eq = "1" } } }
ataxia = { settings = { separator = ";" }, vitals = { hpp = 100 }, afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true }
ataxiaTemp = {}
local function mobs() local n = 0; for _ in pairs(ataxia.denizensHere) do n = n + 1 end; return n end
ataxia.mnemosyne = {
  map = MAP, run = { ripple = 52, active = true },
  explore = { on = false, lavaRooms = {}, lavaEdges = {} },
  _navRefusal = function() end, roomIsLava = function() return false end, edgeIsLava = function() return false end,
  _cfg = function() return cfg end, _roomHasDenizens = function() return mobs() > 0 end, _denizenCount = mobs,
  _scheduleTick = function() end, _tacticalArm = function() end, _disarmMove = function() end,
  _exploreEcho = function(m) echoes[#echoes + 1] = tostring(m) end, echo = function(m) echoes[#echoes + 1] = tostring(m) end,
  _heldBoons = function() return {} end, runHasAffix = function() return false end,
}
local function load(path)
  local okL, errL = pcall(dofile, path)
  if not okL then error("failed to load " .. path .. ": " .. tostring(errL), 0) end
end
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
load(SCR .. "ataxia/003_Queueing_Related.lua")
load(SCR .. "basher/001_Bashing_Functions.lua")
load(SCR .. "basher/003_Bash_Stats_Functions.lua") -- bashStats_recordIncoming: the trigger's way into the attack record
load(SCR .. "basher/008_Denizen_State.lua")
load(SCR .. "mnemosyne/009_Swarm_Tactics.lua")
local M = ataxia.mnemosyne
local S = M.swarm

-- Run a real trigger on a game line: its own pattern must match, then its body runs.
local HIT = "src_new/triggers/levi_ataxia/for_levi/leviticus/351_Health_Lost_By_Type.lua"
local function fire(path, text)
  local pats = TL.patterns(path)
  if not TL.anyMatches(pats, text) then error("no pattern of " .. path .. " matches: " .. text, 0) end
  line, matches = text, TL.captures(pats, text)
  local okF, errF = pcall(dofile, path)
  line, matches = nil, nil
  if not okF then error(errF, 0) end
end

local MAX = 16371
local DWARVES = { [570044] = "a robed dwarf", [569868] = "a robed dwarf", [569780] = "a robed dwarf",
                  [570069] = "a robed dwarf" }
local t0
-- Stand in `room` (gmcp first, then the arrival handlers the real file registers on gmcp.Room / gmcp.Room.Info).
local function enter(room, den)
  MAP.current = room
  gmcp.Room.Info = { num = room, details = { "indoors" } }
  ataxia.denizensHere = den or {}
  ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = room, clock
  S.onRoomInfo()
  S.escapeCheckRoom()
end
local function vitals(hp)
  ataxia.vitals.hp, ataxia.vitals.hpp = hp, math.floor(hp * 100 / MAX)
  gmcp.Char.Vitals.hp = tostring(hp)
end

-- The death to 11:58:49.687: four dwarves in 69024 (69024 se = 69056, a dead end), the first volley at 48.627, the panic
-- tumble se. `S._maybePanic` is the real path: it stamps the cooldown and the room it fled.
local function panickedOut()
  clock = clock + 1000
  t0 = clock
  sent, echoes = {}, {}
  ataxiaTemp = { denizenState = {} }
  S.onRipple()
  S._lastPanicAt, S._lastEmergencyAt, S._lastDisengageAt, S._dyingFastAt, S._leftAt = nil, nil, nil, nil, nil
  S._fled, S._escapeStartedAt, S._said, S._prevHp, S.state = nil, nil, nil, nil, "idle"
  ataxiaBasher_incSamples, ataxiaBasher_dmgSamples = {}, {}
  ataxia.afflictions, ataxia.defences = {}, {}
  ataxia.vitals = { hp = MAX, maxhp = MAX, hpp = 100 }
  gmcp.Char.Vitals = { hp = tostring(MAX), maxhp = tostring(MAX), bal = "1", eq = "1" }
  MAP.rooms = {
    [69024] = { visited = true, exits = { northeast = 0, southeast = 69056, southwest = 0 } },
    [69056] = { visited = true, exits = { northwest = 69024 } },
  }
  mnemRollHide = true
  enter(69024, DWARVES)
  clock = t0 + 0.058 -- 48.627
  for _, l in ipairs({ "Health lost: 3822 (cold).", "Health lost: 643 (physical cutting).",
                       "Health lost: 802 (physical blunt).", "Health lost: 891 (fire)." }) do fire(HIT, l) end
  vitals(13435)
  clock = t0 + 0.984 -- 49.553: DYING FAST at 82%
  if not S._maybePanic(82, true) then error("the panic did not go at 82%: " .. tostring(echoes[#echoes]), 0) end
  -- Its landing (49.690) and the end of its recovery (53.555): what the live log shows; the recovery's own path is not
  -- under test here.
  clock = t0 + 1.121
  ataxiaTemp.tumbleDir = nil
  enter(69056, {})
  S.state, S.recoverGround = "idle", nil
  S._clearHold(); S.escapeOff()
  S.retreatSpentAt = nil
  if S._retreat then S._retreat.landedAt = clock end
  S._retreat = nil
  vitals(MAX)
end
-- Back into 69024 at 57.372 (7.8 s after the panic), and optionally the volley of 57.424 through the real trigger.
local function backIn(volley)
  clock = t0 + 8.803
  enter(69024, DWARVES)
  if volley then
    clock = t0 + 8.855
    for _, l in ipairs({ "Health lost: 3324 (cold).", "Health lost: 955 (fire).", "Health lost: 3146 (cold).",
                         "Health lost: 967 (fire)." }) do fire(HIT, l) end
    vitals(7979)
  end
end

local ok, err = pcall(function()

describe("the panic is not refused by its cooldown in the room the last panic fled", function()
  it("the panic records the room it fled, not yet left", function()
    panickedOut()
    expect(ataxiaTemp.mnemPanicFrom.room).toBe(69024)
    expect(ataxiaTemp.mnemPanicFrom.away).toBeTrue() -- we stand in 69056 now
  end)

  it("57.424: back in 69024 after a hit of this visit (49%), the tumble se is ready 7.9 s after the last panic", function()
    panickedOut()
    backIn(true)
    expect(S._backInPanicRoom(49)).toBeTrue()
    local dir, why = S.panicTumbleReady(49, true)
    expect(dir).toBe("se")
    expect(why).toBeNil()
  end)

  it("the real panic goes and its row says why the cooldown did not hold", function()
    panickedOut()
    backIn(true)
    expect(S._maybePanic(49, true)).toBeTrue()
    local saw = false
    for _, e in ipairs(echoes) do if e:find("back in the room the last panic fled", 1, true) then saw = true end end
    expect(saw).toBeTrue()
    expect(ataxiaTemp.mnemPanicFrom.room).toBe(69024) -- the new panic fled 69024 again
    expect(ataxiaTemp.mnemPanicFrom.away).toBeFalse()
  end)

  it("at the panic floor in the fled room, no hit of this visit is needed", function()
    panickedOut()
    backIn(false)
    local floorHp = S.panicLine()
    expect((S.panicTumbleReady(floorHp, false))).toBe("se")
  end)
end)

describe("the cooldown still holds everywhere else", function()
  it("57.374, back in 69024 with no hit of this visit yet: a rate alarm from the old visit's memory is refused", function()
    -- The death file's named risk: a hit and run (or a judged return) into the fled room with the alarm still warm
    -- would tumble straight back out.
    panickedOut()
    backIn(false)
    expect(S._backInPanicRoom(100)).toBeFalse()
    local dir, why = S.panicTumbleReady(100, true)
    expect(dir).toBeNil()
    expect(why:find("cooldown 10s", 1, true) ~= nil).toBeTrue()
  end)

  it("a hit taken in 69024 BEFORE the panic does not count as one of this visit", function()
    panickedOut()
    backIn(false)
    -- the 48.627 volley is still in the attack record, under 69024
    local found = false
    for _, h in ipairs(ataxiaTemp.attackHits) do if h.room == 69024 then found = true end end
    expect(found).toBeTrue()
    expect(S._backInPanicRoom(49)).toBeFalse()
  end)

  it("another room than the one the panic fled: refused by the cooldown", function()
    panickedOut()
    clock = t0 + 8.803
    MAP.rooms[69099] = { visited = true, exits = { north = 69056 } }
    enter(69099, DWARVES)
    clock = t0 + 8.855
    fire(HIT, "Health lost: 3324 (cold).")
    local dir, why = S.panicTumbleReady(49, true)
    expect(dir).toBeNil()
    expect(why:find("cooldown 10s", 1, true) ~= nil).toBeTrue()
  end)

  it("still in the room we fled, the tumble not gone (no other room since): refused by the cooldown", function()
    panickedOut()
    -- Undo the landing: we never left 69024.
    ataxiaTemp.mnemPanicFrom = { room = 69024, away = false }
    clock = t0 + 2.0
    enter(69024, DWARVES)
    expect(ataxiaTemp.mnemPanicFrom.away).toBeFalse()
    clock = t0 + 2.1
    fire(HIT, "Health lost: 3324 (cold).")
    local dir, why = S.panicTumbleReady(49, true)
    expect(dir).toBeNil()
    expect(why:find("cooldown 10s", 1, true) ~= nil).toBeTrue()
  end)

  it("a panic taken back restores the room record of the panic before it", function()
    panickedOut()
    local older = ataxiaTemp.mnemPanicFrom
    S._undoPanic(69056, S._lastPanicAt, older)
    expect(ataxiaTemp.mnemPanicFrom).toBe(older)
    S._undoPanic(69056, nil, nil)
    expect(ataxiaTemp.mnemPanicFrom).toBeNil()
  end)
end)

end)

-- Restore every global this file replaced or made.
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
