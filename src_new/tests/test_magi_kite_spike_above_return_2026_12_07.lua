-- test_magi_kite_spike_above_return_2026_12_07.lua -- the Osterrych soldier death (Magi, ripple 41, the
-- explorer OFF). Evidence: death-log of 2026-12-07 10:02:29.749: "MAGI KITE -- 90% (incoming damage, and
-- the swarm cannot leave (the explorer is off)): cast, fly, heal, land. ... Ends at 85% and cured." The
-- kite then flew first and gave 2 staffcasts in 68 s against one soldier (100% -> 96%); the first
-- soldier had died to plain staffcasts in 12 s.
--
-- The fix (mnemosyne/018 K.wanted, basher/001 opts.spike): a damage spike at or above the kite's end
-- line (returnAt, 85%), with no lethal hit here, no one-cast room and no ripple boss here, starts no
-- kite; the round stays the cast. Under the line, or against the boss, the kite starts as before.
--
-- Ported to v4.7.673 from death/2026-12-07_100338 (dffe5ae2), never released before.
-- REAL code: ataxia/003, basher/001, 002, 017, mnemosyne/009, 018. One shared Lua state: every global
-- is restored at the end.

local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock = 50000
getEpoch = function() return clock end

local echoes, sent = {}, {}
function ataxiaEcho(m) echoes[#echoes + 1] = tostring(m) end
cecho = function(m) echoes[#echoes + 1] = tostring(m) end
function get_Battlerage() end
function table.contains(t, v)
  if type(t) ~= "table" then return false end
  for _, x in pairs(t) do if x == v then return true end end
  return false
end
send = function(c) sent[#sent + 1] = tostring(c) end
tempTimer = function() return 1 end
killTimer = function() end
ataxia_decision = function() end

local MAXHP = 15779 -- OURS, the death log
gmcp = { Room = { Info = { area = "", num = 68887, details = { "indoors" } } },
         Char = { Status = { class = "Magi" }, Vitals = { hp = MAXHP, maxhp = MAXHP, bal = "1", eq = "1" },
                  Defences = {} } }
ataxia = { settings = { separator = ";", sipping = { manause = 30 }, defences = { current = "" } },
           vitals = { hpp = 100, hp = MAXHP, maxhp = MAXHP, mp = 10000, maxmp = 10000, rage = 0 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, ownDenizens = { "ashbeast" },
                 fleeThresholdPct = 25, shieldThresholdPct = 40 }
ataxiaTemp = {}
target = 61083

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
  map = MAP, run = { ripple = 41 },
  explore = { on = false },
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
  -- the same strict match as mnemosyne/008 M._brazierIsBoss (not loaded here)
  _brazierIsBoss = function(name)
    local boss = ataxia.mnemosyne.run and ataxia.mnemosyne.run.boss
    if type(boss) ~= "string" or boss == "" or type(name) ~= "string" then return false end
    local a, b = name:lower(), boss:lower()
    return a:find(b, 1, true) ~= nil or b:find(a, 1, true) ~= nil
  end,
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
local M = ataxia.mnemosyne
local S, K = M.swarm, M.magiKite
function ataxiaBasher_assembleBattlerage() return "BRAGE" end
ataxiaBasher_magiStormPrep = function() end
ataxiaBasher_magiShouldBloodboil = function() return false end
ataxiaBasher_validTargets = function() return 0 end
-- 10:02:29.749: the danger level saw "incoming damage" (the spike).
ataxiaBasher_isDamageRateExtreme = function() return true end

local function has(s, part) return tostring(s):find(part, 1, true) ~= nil end
local function sentHas(part)
  for _, c in ipairs(sent) do if has(c, part) then return true end end
  return false
end
local function setPct(p)
  local hp = math.floor(MAXHP * p / 100)
  ataxia.vitals.hp, ataxia.vitals.maxhp, ataxia.vitals.hpp = hp, MAXHP, p
  gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = hp, MAXHP
end

-- The fight room 200 (exits south to the cleared room 100), one soldier, the explorer off, outdoors.
local function world(pct)
  clock = 50000
  if K.active() then K.stop("fixture") end
  S.onRipple()
  sent, echoes = {}, {}
  ataxiaTemp = {}
  ataxiaBasher_dmgSamples, ataxiaBasher_incSamples = {}, {}
  S.state = "idle"
  cfg.swarm = { enabled = true, threshold = 3, magiKite = true }
  MAP.current = 200
  MAP.rooms = {
    [100] = { visited = true, exits = { north = 200 } },
    [200] = { visited = true, exits = { south = 100 } },
  }
  M.explore.on = false
  M.run = { ripple = 41, boss = "a dread lich" } -- the boss is known, and it is not this soldier
  ataxia_healthHidden = function() return nil end
  gmcp.Room.Info.details = {}
  gmcp.Room.Info.name = "A field near Osterrych"
  gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
  ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, mnemLdeck = { enabled = true },
                   ownDenizens = { "ashbeast" }, fleeThresholdPct = 25, shieldThresholdPct = 40, shielded = false }
  ataxia.afflictions, ataxia.defences = {}, {}
  mnemRollHide, mnemTerrorSkies, mnemDeluge, magiKkractle = false, false, nil, false
  S.grounded, S.flying, S.flightConfirmed = nil, nil, nil
  target = 61083
  ataxia.denizensHere = { ["61083"] = "a soldier of Osterrych" }
  -- can(x)/002: a target-list denizen here -> no shield. The tower's answer in play (death-log
  -- 10:03:35.911: "Extreme incoming damage in no-flee area -- not leaving ..."), not the true that
  -- other test files leave in this global. Restored by the _G snapshot at the end.
  ataxiaBasher_canShield = function() return false end
  setPct(pct)
end

local ok, err = pcall(function()

describe("the Osterrych soldier death: a spike above the kite's end line keeps the cast", function()
  it("90%, one soldier, a spike, the swarm cannot leave: no kite, the round is the staffcast", function()
    world(90)
    local lvl = ataxiaBasher_dangerLevel()
    expect(K.active()).toBe(false)
    expect(lvl).toBe("attack")
    expect(has(ataxiaTemp.magiKiteWhyNot, "above the kite's end line 85%")).toBe(true)
    expect(sentHas("lvmove")).toBe(false)
    sent = {}
    ataxiaBasher_assembleAttack()
    expect(sentHas("staff cast")).toBe(true)
    expect(sentHas("lvmove")).toBe(false)
  end)
  it("80%, under the end line: the spike starts the kite as before", function()
    world(80)
    ataxiaBasher_dangerLevel()
    expect(K.active()).toBe(true)
  end)
  -- Gemini review 2026-12-14: never refuse on a guess.
  it("90% under hidden health (an estimate): the spike starts the kite", function()
    world(90)
    ataxia_healthHidden = function() return "recklessness" end
    ataxiaBasher_dangerLevel()
    expect(K.active()).toBe(true)
  end)
  it("90% with the ripple boss unknown (it may be this denizen): the spike starts the kite", function()
    world(90)
    M.run.boss = nil
    ataxiaBasher_dangerLevel()
    expect(K.active()).toBe(true)
  end)
  it("90% against the ripple boss: the kite starts as before", function()
    world(90)
    M.run.boss = "a soldier of Osterrych"
    ataxiaBasher_dangerLevel()
    expect(K.active()).toBe(true)
  end)
end)

end)

if K and K.active and K.active() then pcall(K.stop, "test end") end
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
