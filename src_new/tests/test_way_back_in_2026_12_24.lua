-- test_way_back_in_2026_12_24.lua -- no second leap while the first still waits in the queue. OURS, the raw record 2026-12-24_191946_Blademaster,
-- 20:07:45 to 20:07:47: the lines and their times are the game's. REAL code: ataxia/003, basher/001, mnemosyne/009 and the trigger mnemosyne/114.
-- One shared Lua state: every global is put back at the end.
local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock = 900000
getEpoch = function() return clock end
local sent, timers = {}, {}
function ataxiaEcho() end
cecho = function() end
send = function(c) sent[#sent + 1] = tostring(c) end
tempTimer = function(s, f) timers[#timers + 1] = { at = clock + s, f = f }; return #timers end
killTimer = function(id) if timers[id] then timers[id].f = nil end end
ataxia_decision = function() end
gmcp = { Room = { Info = { area = "", num = 200, details = { "indoors" } } },
         Char = { Status = { class = "Blademaster" }, Vitals = { hp = 30000, maxhp = 30000, bal = "0", eq = "1" }, Defences = {} } }
ataxia = { settings = { separator = ";", sipping = { manause = 30 }, defences = { current = "" } },
           vitals = { hpp = 100, hp = 30000, maxhp = 30000, mp = 10000, maxmp = 10000, rage = 0 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true }
ataxiaTemp, bashStats, target = {}, {}, 384816

local cfg = { swarm = { enabled = true, threshold = 3, hitRunRate = 0 } }
local LONG = { n = "north", s = "south" }
local SHORT = { north = "n", south = "s" }
local MAP = {
  current = 200, rooms = {}, OFFSETS = { north = { 0, 1 }, south = { 0, -1 } }, OPPOSITE = { north = "south", south = "north" },
  normDir = function(d) return LONG[d] or (SHORT[d] and d) or nil end, shortDir = function(d) return SHORT[d] or d end,
}
local function count() local n = 0 for _ in pairs(ataxia.denizensHere) do n = n + 1 end return n end
ataxia.mnemosyne = {
  map = MAP, run = { ripple = 50 }, explore = { on = true, fromRoom = 100, fromDir = "n", lavaRooms = {}, lavaEdges = {} },
  _navRefusal = function() return nil end, _cfg = function() return cfg end,
  _roomHasDenizens = function() return count() > 0 end, _denizenCount = count, _scheduleTick = function() end,
  _tacticalArm = function() ataxia.mnemosyne.explore.moving, ataxia.mnemosyne.explore.tacticalMove = true, true end,
  _disarmMove = function() ataxia.mnemosyne.explore.moving = nil end, _exploreEcho = function() end, echo = function() end,
  runHasAffix = function() return false end, roomIsLava = function() return false end, edgeIsLava = function() return false end,
  _heldBoons = function() return {} end,
}
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
for _, f in ipairs({ "ataxia/003_Queueing_Related.lua", "basher/001_Bashing_Functions.lua", "mnemosyne/009_Swarm_Tactics.lua" }) do
  local okL, e = pcall(dofile, SCR .. f)
  if not okL then error("failed to load " .. f .. ": " .. tostring(e), 0) end
end
local M = ataxia.mnemosyne
local S = M.swarm

local TL = dofile("src_new/tests/trigger_lib.lua")
local T114 = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/114_Escape_Move_Answer.lua"
local PATS = TL.patterns(T114)
local function game(text) -- one line through the real trigger: its own patterns decide
  if not TL.anyMatches(PATS, text) then error("trigger 114 does not take: " .. text, 0) end
  local l, m = line, matches
  line, matches = text, { text }
  dofile(T114)
  line, matches = l, m
end
local function entries() local n = 0 for _, c in ipairs(sent) do if c:find("queue addclear free lvmove", 1, true) then n = n + 1 end end return n end
local function run(sec) -- in steps, as the timers of the watch come
  for _ = 1, math.floor(sec / 0.05 + 0.5) do
    clock = clock + 0.05
    for _, t in ipairs(timers) do if t.f and t.at <= clock then local f = t.f; t.f = nil; f() end end
  end
end

local OLD_STEP = "[System]: Running queued balance command: S" -- the STAND before it is no line for trigger 114
local STUN, FREE = "You are too stunned to be able to do anything.", "You are no longer stunned."
local ADDED, RAN = "[System]: Added LVMOVE to your free queue.", "[System]: Running queued free command: LVMOVE"

-- 20:07:45.488: the pull's old step out `s` still waits in the balance queue, and our own step goes.
local function world()
  clock = clock + 1000
  S.reset("fixture")
  S.onRipple()
  timers = {}
  ataxiaTemp = { denizenState = {} }
  S.pursuedAt, S.wallRaised, S.icyRooms, S._graveGrabs = nil, {}, {}, nil
  MAP.current = 200
  MAP.rooms = { [100] = { visited = true, exits = { north = 200 } }, [200] = { visited = true, exits = { south = 100 } } }
  M.explore.moving, M.explore.fromRoom, M.explore.fromDir = nil, 100, "n"
  ataxia.afflictions, ataxia.denizensHere = {}, { ["384816"] = "a leukaurum malagma", ["384817"] = "a golden malagma" }
  gmcp.Char.Vitals.bal = "0"
  S.state, S.mode = "pulling", "pull"
  S.swarmRoom, S.funnelRoom, S.backShort, S.backLong, S.fwdShort = 200, 100, "s", "south", "n"
  S._noteRetreat(200)
  sent = {}
  S._tacticalGo("s")
  expect(entries()).toBe(1)
end
local function stunned(on) ataxia.afflictions.stun = on or nil end
local function balance() gmcp.Char.Vitals.bal = "1" end

local ok, err = pcall(function()

describe("our entry stands in the queue: the freeing line does not send it again", function()
  it("20:07:45: the old step ran into the stun, and our leap was added after it", function()
    world()
    clock = clock + 0.075; balance(); stunned(true)
    game(OLD_STEP); game(STUN)
    expect(S._moveWatch.eaten).toBe("a stun")
    clock = clock + 0.095; game(ADDED); game(STUN) -- the last one was for another command (45.663)
    run(0.8)
    stunned(false); game(FREE)
    expect(entries()).toBe(1)
    clock = clock + 0.1; game(RAN)
    MAP.current = 100
    run(3)
    expect(entries()).toBe(1)
  end)
  it("the old step ran, our entry was added, and the stun line of another command came after", function()
    world()
    clock = clock + 0.075; stunned(true)
    game(OLD_STEP); game(ADDED); game(STUN)
    expect(S._moveWatch.eaten).toBeNil()
    run(0.8)
    stunned(false); balance(); game(FREE)
    run(0.2) -- less than the entry needs to be lost
    expect(entries()).toBe(1)
  end)
  it("our entry was added first, and then the old step ran into the stun (lava: no `cq all` before the entry)", function()
    world()
    clock = clock + 0.1; game(ADDED)
    clock = clock + 0.2; stunned(true)
    game(OLD_STEP); game(STUN)
    run(0.8)
    stunned(false); balance(); game(FREE)
    run(0.2)
    expect(entries()).toBe(1)
  end)
end)

describe("our entry is gone: it goes again", function()
  it("at once when the stun ate the entry's own step (v4.7.846)", function()
    world()
    clock = clock + 0.1; game(ADDED); game(RAN)
    game("You must regain balance first."); game("s was added to your balance queue.")
    clock = clock + 2; balance(); stunned(true)
    game(OLD_STEP); game(STUN)
    expect(entries()).toBe(1)
    clock = clock + 0.4; stunned(false); game(FREE)
    expect(entries()).toBe(2)
  end)
  it("at once also when that entry had been added behind an eaten old step", function()
    world()
    clock = clock + 0.075; stunned(true)
    game(OLD_STEP); game(STUN)
    clock = clock + 0.1; game(ADDED)
    clock = clock + 0.5; stunned(false); game(FREE)
    expect(entries()).toBe(1)
    clock = clock + 0.1; game(RAN); game("s was added to your balance queue.")
    clock = clock + 1; stunned(true); game(OLD_STEP); game(STUN)
    clock = clock + 0.4; stunned(false); game(FREE)
    expect(entries()).toBe(2)
  end)
  it("after the watch's second when it was added and then lost without a line", function()
    world()
    clock = clock + 0.075; balance(); stunned(true)
    game(OLD_STEP); game(STUN); game(ADDED)
    clock = clock + 0.8; stunned(false); game(FREE)
    run(0.9)
    expect(entries()).toBe(1)
    run(0.6)
    expect(entries()).toBe(2)
  end)
  it("at once when the game never said that it was added", function()
    world()
    clock = clock + 0.075; stunned(true)
    game(OLD_STEP); game(STUN)
    clock = clock + 0.8; stunned(false); game(FREE)
    expect(entries()).toBe(2)
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
