--- test_cavalry_mount_2026_12_22.lua -- the mount that was left behind (v4.7.820: basher/013, mnemosyne/024 U.RULES["Cavalry"]).
---
--- OURS, 2026-12-22: 09:27:34 a tentacle pulled us out of the sky and the owl stayed there; no saddle until the wade ended at 10:32, with
--- Cavalry ("When you are mounted, you deal 10% more damage.") held from 09:42:25. RUB URN brings the same owl from any place at once:
--- the lines and the items below are CAPTURED that day (kb/raw/live/2026-12-22_urn_and_whistle.txt).
---
--- The REAL code runs, and the real triggers (clean-up/001, curing_bals/014, 737). One Lua state: every global is restored at the end.

local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local TL = dofile("src_new/tests/trigger_lib.lua")
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local LEV = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local CAST = "queue add eqbal rub urn"
local RAN = "[System]: Running queued eqbal command: RUB URN"

local ok, err = pcall(function()
local clock = 50000
getEpoch = function() return clock end
local timers, sent, rows, echoes = {}, {}, {}, {}
tempTimer = function(s, f) timers[#timers + 1] = { at = clock + s, f = f }; return #timers end
killTimer = function(id) if timers[id] then timers[id].f = nil end return true end
send = function(c) sent[#sent + 1] = tostring(c) end
ataxiaEcho = function(m) echoes[#echoes + 1] = tostring(m) end
leviEcho = function(_, m) echoes[#echoes + 1] = tostring(m) end
cecho = function(m) echoes[#echoes + 1] = tostring(m) end
ataxia_decision = function(sys, action, why) rows[#rows + 1] = sys .. "|" .. action .. "|" .. tostring(why) end
ataxia_paused = function() return false end
ataxia_eqSeconds = function(b) return b * 0.85 end
local curable = 0
ataxia_randomCurableCount = function() return curable end
get_Battlerage = function() end
haveDef = function() return false end
queue_Scan = function() end
ataxiaWades, ataxiaWhy, ataxia_healthHidden, ataxia_effHp, ataxia_effHpp = nil, nil, nil, nil, nil
ataxia_attackQueueRan, ataxia_attackQueueCleared, ataxiaBasher_bashRan, ataxiaBasher_bashRound, ataxiaBasher_bashCycle = nil, nil, nil, nil, nil
ataxia_loadCureRound, ataxiaBasher_mnemLdeck, ataxia_noteRecovery, ataxia_deathRoomHold = nil, nil, nil, nil
battleRage_Timers = {}
target, secondTarget = 501, nil -- no resistance recon beside the round
gmcp = { Room = { Info = { area = "", num = 7200, details = { "indoors" } } },
         Char = { Status = { class = "Runewarden", level = "100 " }, Vitals = { bal = "1", eq = "1", hp = 1, maxhp = 1 }, Defences = {} },
         IRE = { Target = { Info = { hpperc = "90%", id = "501" } } } }
ataxia = { settings = { separator = ";" }, vitals = {}, afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher, ataxiaTemp, ataxiaTables = {}, {}, {}
ataxiaBoonUse = nil
local MAP = { current = 200, rooms = {}, OFFSETS = {}, OPPOSITE = {} }
MAP.normDir = function(d) return d end
MAP.shortDir = function(d) return d end
local function count() local n = 0 for _ in pairs(ataxia.denizensHere) do n = n + 1 end return n end
local cfg = { swarm = { enabled = true, threshold = 3 } }
local held, info = {}, {}
ataxia.mnemosyne = {
  map = MAP, run = { ripple = 5 }, explore = { on = true },
  _navRefusal = function() return nil end, _cfg = function() return cfg end,
  _roomHasDenizens = function() return count() > 0 end, _denizenCount = count,
  _scheduleTick = function() end, _tacticalArm = function() end, _disarmMove = function() end,
  _exploreEcho = function() end, echo = function(m) echoes[#echoes + 1] = tostring(m) end,
  runHasAffix = function() return false end, _heldBoons = function() return held end,
  boonInfo = function(n) return info[n] end,
}

local handlers = {}
registerAnonymousEventHandler = function(e, f) handlers[e] = f; return "h" .. e end
killAnonymousEventHandler = function() return true end
local function load(path)
  local okL, errL = pcall(dofile, path)
  if not okL then error("failed to load " .. path .. ": " .. tostring(errL), 0) end
end
load(SCR .. "basher/001_Bashing_Functions.lua")
load(SCR .. "self_limb_tracking/002_Track_The_Damage.lua")
load(SCR .. "basher/013_Mounts.lua")
load(SCR .. "mnemosyne/009_Swarm_Tactics.lua")
load(SCR .. "mnemosyne/024_Boon_Use.lua")
ataxiaBasher_bashingFuncs = setmetatable({}, { __index = function() return "tAttackUse" end })
tAttackUse = function() return "bash 501" end
local M, U = ataxia.mnemosyne, ataxiaBoonUse
local S = M.swarm
ataxiaBasher_incomingRate = function() return 0, 5 end

local function body(file)
  local fh = assert(io.open(file, "r")); local text = fh:read("*a"); fh:close()
  return assert((loadstring or _G.load)(assert(text:match("%]%]%-%-\r?\n(.*)$"), "no header: " .. file), file))
end
local function deliver(file, l, caps)
  line = l
  local hit = TL.anyMatches(TL.patterns(file), l)
  if hit then matches = { l, unpack(caps or {}) }; body(file)() end
  line, matches = nil, nil
  return hit
end
local function pass(s)
  local till = clock + s
  while true do
    local nextT
    for _, t in ipairs(timers) do if t.f and t.at <= till and (not nextT or t.at < nextT.at) then nextT = t end end
    if not nextT then break end
    clock = math.max(clock, nextT.at)
    local f = nextT.f; nextT.f = nil; f()
  end
  clock = till
end
local function row(part)
  for _, r in ipairs(rows) do if r:find(part, 1, true) then return r end end
end
local function said(part)
  for _, e in ipairs(echoes) do if e:find(part, 1, true) then return true end end
  return false
end

-- The items of the game (CAPTURED shapes).
local OWL = { attrib = "mx", icon = "animal", id = "370833", name = "a giant spectral owl" }
local FALCON = { attrib = "m", icon = "animal", id = "175675", name = "a razor-beaked falcon" }
local function list(...) gmcp.Char.Items.List = { location = "room", items = { ... } }; handlers["gmcp.Char.Items.List"]("gmcp.Char.Items.List") end
local function add(item, where) gmcp.Char.Items.Add = { location = where or "room", item = item }; handlers["gmcp.Char.Items.Add"]("gmcp.Char.Items.Add") end
local function remove(item) gmcp.Char.Items.Remove = { location = "room", item = item }; handlers["gmcp.Char.Items.Remove"]("gmcp.Char.Items.Remove") end

local function world(gone)
  clock = clock + 1000
  timers, sent, rows, echoes = {}, {}, {}, {}
  ataxiaTemp = { me = "Leviticus" }
  mnemCavalry, held, info = true, {}, {}
  ataxiaBasher_groundRuneFree = nil -- the ground runes have a test of their own
  mnemRobustRestoration, mnemMindPalace = false, false
  ataxia.settings = { separator = ";", user = { mount = "370833" } }
  ataxia.mountid = "urn/Leviticus"
  ataxia.afflictions, ataxia.defences, ataxia.denizensHere = {}, {}, {}
  ataxia.vitals = { mp = 7000, maxmp = 7788, hp = 9000, maxhp = 10000, hpp = 90 }
  gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
  gmcp.Char.Items = {}
  ataxiaBasher.enabled, ataxiaBasher.inMnemosyne, ataxiaBasher.paused, ataxiaBasher.manual = true, true, nil, true
  ataxiaBasher.mountIds = { [370833] = "a giant spectral owl" }
  ataxiaBasher.targetList, ataxiaBasher.fleeThresholdPct, ataxiaBasher.shieldThresholdPct = {}, 25, 40
  M.run.ripple, M.explore.on, MAP.current = 5, true, 200
  S.state, S.recoverStarted, S.recoverGround, S.flying, S._retreat, S._leftAt, S._lastDyingAt = "idle", nil, nil, nil, nil, nil, nil
  list(OWL, FALCON)
  if gone then list(FALCON); clock = clock + gone end
end
-- The game's answer to RUB URN, in its order: the item, the line, the cost, and 2 s later the server's vault.
local function urnAnswers()
  deliver(LEV .. "clean-up/001_Queue_Scanning.lua", RAN, { "RUB URN" })
  gmcp.Char.Vitals.bal = "0"
  add(OWL)
  deliver(LEV .. "737_Urn_Called.lua", "As you rub one hand over a petite ceramic urn, the air in front of you warps and changes as a giant spectral owl coalesces.",
    { "a giant spectral owl" })
  deliver(LEV .. "curing_bals/014_Recovery_Used.lua", "Balance used: 2.0s.", { "Balance", "2.0" })
end

describe("Where the mount is (basher/013)", function()
  it("is read from the room list, by id: here, gone, and back", function()
    world()
    expect(ataxiaBasher_mountGone()).toBeNil()
    list(FALCON); clock = clock + 7
    expect(ataxiaBasher_mountGone()).toBe(7)
    list(FALCON); clock = clock + 1 -- the next room keeps the first stamp
    expect(ataxiaBasher_mountGone()).toBe(8)
    add(OWL); expect(ataxiaBasher_mountGone()).toBeNil()
    remove(OWL); clock = clock + 3; expect(ataxiaBasher_mountGone()).toBe(3)
  end)
  it("a wild owl, an inventory list and our mount's corpse are not our mount", function()
    world(5)
    add({ attrib = "m", id = "99", name = "a giant spectral owl" }); expect(ataxiaBasher_mountGone()).toBe(5)
    add(OWL, "inv"); expect(ataxiaBasher_mountGone()).toBe(5)
    add({ attrib = "mdt", id = "370833", name = "the corpse of a giant spectral owl" }); expect(ataxiaBasher_mountGone()).toBe(5)
    world(); gmcp.Char.Items.List = { location = "rep123", items = {} }
    handlers["gmcp.Char.Items.List"]("gmcp.Char.Items.List"); clock = clock + 5
    expect(ataxiaBasher_mountGone()).toBeNil()
  end)
  it("nothing read yet is no loss (a reload)", function()
    world(); ataxiaTemp.mountSeen = nil
    expect(ataxiaBasher_mountGone()).toBeNil()
    expect(U.beforeStep("x")).toBe(false)
  end)
  it("the call: the urn when we own one, else the whistle with the id, else nothing", function()
    world()
    expect(ataxiaBasher_mountCall()).toBe("rub urn")
    ataxia.mountid = 370833; ataxia.settings.user.urn = true -- `vault <id>` was typed
    expect(ataxiaBasher_mountCall()).toBe("rub urn")
    ataxia.settings.user.urn = nil
    local realGet = ataxia.getMount
    ataxia.getMount = function() return "370833" end
    local c, uses = ataxiaBasher_mountCall(); expect(c .. "/" .. uses).toBe("whistle mount 370833/eq")
    ataxia.getMount = function() return "mount" end
    expect(ataxiaBasher_mountCall()).toBe("whistle mount 370833")
    ataxiaBasher.mountIds = {}; expect(ataxiaBasher_mountCall()).toBeNil()
    ataxia.getMount = realGet
  end)
end)

describe("Cavalry calls the mount that was left behind", function()
  it("before the next step, gone for 31 s: RUB URN, the walk waits for the vault, then goes on", function()
    world(31)
    expect(U.beforeStep("in a clear room before the next step")).toBe(true)
    expect(table.concat(sent, "|")).toBe(CAST)
    clock = clock + 0.1; urnAnswers()
    expect(row("boon use|landed|Cavalry: balance used: 2.0 s") ~= nil).toBe(true)
    expect(ataxia.settings.user.urn).toBe(true)
    expect(U.beforeStep("x")).toBe(true) -- off balance
    pass(2); gmcp.Char.Vitals.bal = "1"
    expect(U.beforeStep("x")).toBe(true) -- the balance is back, the vault line is not in: a step now leaves the owl again
    ataxiaBasher_mountedSet(true, "vaulted on")
    expect(U.beforeStep("x")).toBe(false)
    expect(row("|failed|")).toBeNil()
    ataxiaBasher_mountedSet(false, "thrown"); pass(10) -- thrown inside the 5 s: the call did its work all the same
    expect(row("|failed|")).toBeNil(); expect(ataxiaTemp.mountCallFails).toBeNil()
    local n = 0; for _, c in ipairs(sent) do if c == CAST then n = n + 1 end end
    expect(n).toBe(1)
  end)
  it("no vault comes: the walk goes on after 4 s", function()
    world(31); U.beforeStep("x"); urnAnswers(); gmcp.Char.Vitals.bal = "1"
    pass(3.5); expect(U.beforeStep("x")).toBe(true)
    pass(0.6); expect(U.beforeStep("x")).toBe(false)
  end)
  it("in a recovery with nobody here too", function()
    world(31); S.state = "recovering"
    expect(U.wait("in the ground recovery")).toBe(true); expect(sent[1]).toBe(CAST)
  end)
  it("not while a pull, a funnel or a hit and run waits for followers", function()
    for _, st in ipairs({ "funnel", "pulling", "reenter" }) do
      world(31); S.state = st
      expect(U.wait("x")).toBe(false); expect(#sent).toBe(0)
    end
  end)
  it("the owl comes and no vault follows (curing usevault no): two calls in ten minutes, not one each half minute", function()
    world(31)
    for _ = 1, 100 do
      if U.beforeStep("x") and sent[#sent] == CAST and not ataxiaTemp.mountCallOpen then urnAnswers() end
      pass(2); gmcp.Char.Vitals.bal = "1"
      if not ataxiaTemp.mountCallOpen then list(FALCON) end
      pass(4); MAP.current = MAP.current + 1
    end
    local n = 0; for _, c in ipairs(sent) do if c == CAST then n = n + 1 end end
    expect(n).toBe(2); expect(said("did not put you in the saddle 2 times")).toBe(true)
  end)
  it("a mount whose id we do not know is not lost while we ride it; on foot by the game's word it is", function()
    world(); ataxiaTemp = { me = "Leviticus", mounted = true }; ataxiaBasher.mountIds = {}
    list(OWL); clock = clock + 31; list(OWL)
    expect(ataxiaBasher_mountGone()).toBeNil(); expect(U.beforeStep("x")).toBe(false); expect(ataxiaTemp.mounted).toBe(true)
    ataxiaBasher_mountedSet(false, "thrown"); list(FALCON); clock = clock + 31
    expect(ataxiaBasher_mountGone()).toBe(31)
  end)
  it("the walk's hold asks the rule that was used, whichever rule comes first", function()
    for name in pairs(U.RULES) do
      world(31); mnemRobustRestoration = true
      ataxiaTemp.boonUseStep = { room = MAP.current, ripple = 5, n = 2, first = clock, at = clock - 1, rule = name }
      if U.RULES[name].uses == "bal" then gmcp.Char.Vitals.bal = "0" else gmcp.Char.Vitals.eq = "0" end
      expect(U.beforeStep("x")).toBe(true)
    end
  end)
  it("mnem use says that no mount is known", function()
    world(); held = { Cavalry = true }; ataxia.mountid, ataxia.settings.user.mount, ataxiaBasher.mountIds = 0, nil, {}
    U.command(""); expect(said("no mount is known")).toBe(true); expect(said("RUB URN")).toBe(false)
  end)
  it("not: gone for 29 s, here, no boon, a denizen here, 59% health, in the air, in a fight, switched off", function()
    world(29); expect(U.beforeStep("x")).toBe(false)
    world(); clock = clock + 100; expect(U.beforeStep("x")).toBe(false)
    world(31); mnemCavalry = false; expect(U.beforeStep("x")).toBe(false)
    world(31); ataxia.denizensHere = { [1] = "a rat" }; expect(U.wait("x")).toBe(false)
    world(31); ataxia.vitals.hp, ataxia.vitals.hpp = 5900, 59; expect(U.wait("x")).toBe(false)
    world(31); S.flying = true; S.flightConfirmed = true; expect(U.wait("x")).toBe(false); S.flightConfirmed = nil
    world(31); expect(U.round()).toBeNil()
    world(31); ataxia.settings.boonUse = false; expect(U.beforeStep("x")).toBe(false)
    world(31); ataxiaBasher.inMnemosyne = false; expect(U.beforeStep("x")).toBe(false)
    expect(#sent).toBe(0)
  end)
  it("an equilibrium line, or balance that stayed up, is not its landing", function()
    world(31); U.wait("x")
    deliver(LEV .. "clean-up/001_Queue_Scanning.lua", RAN, { "RUB URN" })
    deliver(LEV .. "curing_bals/014_Recovery_Used.lua", "Equilibrium used: 0.71s.", { "Equilibrium", "0.71" })
    gmcp.Char.Vitals.eq = "0"
    expect(row("|landed|")).toBeNil()
    pass(1); expect(row("boon use|refused|Cavalry: it ran and took no balance (1)") ~= nil).toBe(true)
  end)
  it("two calls that bring no mount stop it with one line; a vault starts it again", function()
    world(31)
    for _ = 1, 4 do
      if U.wait("x") then
        deliver(LEV .. "clean-up/001_Queue_Scanning.lua", RAN, { "RUB URN" })
        deliver(LEV .. "curing_bals/014_Recovery_Used.lua", "Balance used: 2.0s.", { "Balance", "2.0" })
      end
      pass(12)
    end
    expect(#sent).toBe(2); expect(ataxiaTemp.mountCallFails).toBe(2); expect(said("did not put you in the saddle 2 times")).toBe(true)
    add(OWL); remove(OWL); clock = clock + 31; expect(U.wait("x")).toBe(false)
    ataxiaBasher_mountedSet(true, "vaulted on")
    expect(U.wait("x")).toBe(true)
  end)
  it("no urn: the whistle, and its equilibrium is the landing", function()
    world(31); ataxia.mountid = 0
    expect(U.wait("x")).toBe(true); expect(sent[1]).toBe("queue add eqbal whistle mount 370833")
    deliver(LEV .. "clean-up/001_Queue_Scanning.lua", "[System]: Running queued eqbal command: WHISTLE MOUNT 370833", { "WHISTLE MOUNT 370833" })
    deliver(LEV .. "curing_bals/014_Recovery_Used.lua", "Equilibrium used: 3.40s.", { "Equilibrium", "3.40" })
    expect(row("boon use|landed|Cavalry: equilibrium used: 3.40 s") ~= nil).toBe(true)
  end)
  it("its flag is in the list that a claim arms and a new run clears", function()
    local P = io.open(SCR .. "mnemosyne/004_Parsers.lua"):read("*a")
    expect(P:find('["Cavalry"]              = "mnemCavalry"', 1, true) ~= nil).toBe(true)
  end)
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
