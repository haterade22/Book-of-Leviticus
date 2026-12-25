-- test_bloodshield_2026_12_22.lua -- v4.7.815, the maintainer (2026-12-22): "This is an amazing thing we should use more the bloodshield".
-- OURS, kb/raw/live/2026-12-22_bloodshield_reusable.txt: a full cloak raises it again and again (18 to 101 s apart); kills keep it full,
-- three minutes without one empty it; our own attacks do not end the shield, one attack of theirs does.
--   1. the cloak's blood (basher/001 ataxiaBasher_bloodshieldKill, Hot, Ready, IsUp), through the real triggers 340, 769, 038, 039;
--   2. the quiet raise (ataxiaBasher_bloodshieldQuiet): before a new door (008), in the waits (008, 009), each guard;
--   3. the prices of a raise in a fight (ataxiaBasher_bloodshieldFight).
-- REAL code: ataxia/003, basher/001, mnemosyne/005, 008, 009, 030. Only the world (vitals, sends, timers) is stubbed.
require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local clock, sent, rows, echoes = 50000, {}, {}, {}

getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = tostring(c) end
cecho = function() end
leviEcho, bashConsoleLine, bashConsoleEcho, deleteFull, expandAlias = cecho, cecho, cecho, cecho, cecho
ataxiaEcho = function(t) echoes[#echoes + 1] = tostring(t) end
fg, bg, setBold, resetFormat, deselect = cecho, cecho, cecho, cecho, cecho
selectString = function() return 1 end
ataxia_decision = function(sys, act, why) rows[#rows + 1] = { sys = sys, act = act, why = tostring(why) } end
ataxiaWhy = setmetatable({ on = function() return true end, live = function() return false end },
  { __index = function() return function() end end })
tempTimer = function() return 1 end
killTimer = function() return true end
registerAnonymousEventHandler = function() return 1 end
killAnonymousEventHandler = function() return true end
affed = function(a) local v = ataxia.afflictions[a]; return v ~= nil and v ~= false and v ~= 0 end
ataxiaBasher_isMount, ataxiaBoonUse, ataxiaWades, ataxiaTargetPrio, ataxiaSupplies, ataxia_escapeOwnsEq = nil, nil, nil, nil, nil, nil
ataxiaCureWatch, retardDropDetectionTimer, mnemRollHide, mnemBravado, mnemRecklessRage = nil, nil, nil, nil, nil
mnemHomebound, mnemSeclusion, mnemSenselessFlurry = nil, nil, nil
target = nil

gmcp = { Room = { Info = { area = "", num = 100, details = { "indoors" } } },
         Char = { Status = { class = "Runewarden" }, Vitals = {}, Defences = {}, Items = {} } }
ataxia = { settings = { separator = ";", sipping = {}, reporting = {}, defences = { current = "" } }, vitals = {}, afflictions = {},
           defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = false, manual = true, inMnemosyne = true, targetList = {} }
ataxiaTemp = {}

local ok, err = pcall(function()

for _, p in ipairs({ "ataxia/003_Queueing_Related.lua", "basher/001_Bashing_Functions.lua", "mnemosyne/005_Ripple_Map.lua",
                     "mnemosyne/008_Explorer.lua", "mnemosyne/009_Swarm_Tactics.lua", "mnemosyne/030_Wait_Sip.lua" }) do dofile(SCR .. p) end
ataxiaBasher_isOwnDenizen = function(n) return n == "a razor-beaked falcon" end
ataxiaBasher_senselessFlurryNumb, ataxiaBasher_safeHpp = nil, nil
local M = ataxia.mnemosyne
local S, MAP = M.swarm, M.map
M.echo, M._exploreEcho, S._echo = function() end, function() end, function() end
local cfg = { swarm = { enabled = true, threshold = 3 } }
M._cfg = function() return cfg end
M.runHasAffix = function() return false end
M._scheduleTick = function() end

local BS = "activate bloodshield"
local function raises() local n = 0 for _, c in ipairs(sent) do if c:find("bloodshield", 1, true) then n = n + 1 end end return n end
local function game(path, text, m1) line = text; matches = { text, m1 }; dofile(TRIG .. path) end
local function kill() game("340_Slain.lua", "You have slain a dryad handmaiden, retrieving the corpse.", "a dryad handmaiden") end
local function raised() game("highlighting/038_Bloodshield_Raised.lua", "A crimson shield springs into existence around you, encasing your entire body.") end
local function gone() game("highlighting/039_Bloodshield_Lost.lua", "The crimson shield surrounding you winks out of existence.") end
local function hot() game("769_Blood_Maiden_Cloak.lua", "A cloak of the Blood Maiden seems to grow hot against your skin.") end
local function refused() game("840_Blood_Maiden_Cloak_Empty.lua", "You have not shed enough blood to activate your cloak's power.") end
local function ready() return (ataxiaBasher_bloodshieldReady()) end
local function world(full)
  clock = clock + 1000
  sent, rows, echoes = {}, {}, {}
  ataxiaTemp = { denizenState = {} }
  ataxiaBasher.bloodMaiden = true
  ataxia.afflictions, ataxia.denizensHere, ataxia.defences, ataxia.settings.paused, ataxia.retardation = {}, {}, {}, nil, nil
  ataxia.vitals = { hpp = 98, hp = 9800, maxhp = 10000, sipbal = true }
  gmcp.Char.Vitals = { hp = 9800, maxhp = 10000, mp = 10000, maxmp = 10000, bal = "1", eq = "1" }
  M.run = { ripple = 40, active = true, lives = 3 }
  S.onRipple()
  MAP.reset()
  M.explore.on, M.explore.moving, M.explore.tacticalMove, M.explore.settling = true, false, false, false
  gmcp.Room.Info.num = 100
  MAP.onRoom(100, "A quiet hall.", { north = 101 }, nil)
  S.state, S.recoverGround = "idle", nil
  if full then hot() end
end

describe("the cloak's blood (v4.7.815)", function()
  it("five kills fill it, four do not; the raise takes nothing", function()
    world()
    for _ = 1, 4 do clock = clock + 10; kill() end
    expect(ready()).toBeFalse()
    clock = clock + 10; kill()
    expect(ready()).toBeTrue()
    raised(); expect(ready()).toBeFalse()              -- up
    clock = clock + 1; gone(); expect(ready()).toBeTrue()  -- and again, with no kill between
  end)
  it("three minutes without a kill empty it; then five more fill it", function()
    world(true)
    clock = clock + 174; expect(ready()).toBeTrue()
    clock = clock + 1; expect(ready()).toBeFalse()
    for _ = 1, 4 do kill() end
    expect(ready()).toBeFalse()
    kill(); expect(ready()).toBeTrue()
  end)
  it("each kill keeps it: 170 s apart for ten kills", function()
    world(true)
    for _ = 1, 10 do clock = clock + 170; kill(); expect(ready()).toBeTrue() end
  end)
  it("a gap between the kills starts the count again", function()
    world()
    for _ = 1, 4 do kill() end
    clock = clock + 200; kill()
    expect(ready()).toBeFalse()
  end)
  it("a raise by hand after a restart proves that it is full", function()
    world(); expect(ready()).toBeFalse()
    raised(); clock = clock + 1; gone()
    expect(ready()).toBeTrue()
    clock = clock + 180; expect(ready()).toBeFalse()   -- the raise is not a kill
  end)
  it("the cloak's own refusal line: empty at once, no rest; five kills fill it again", function()
    world(true); ataxiaBasher_bloodshieldSent()
    refused()
    expect(ready()).toBeFalse(); expect(ataxiaTemp.bloodshieldSentAt).toBeNil(); expect(#echoes).toBe(0)
    for _ = 1, 4 do kill() end
    expect(ready()).toBeFalse()
    kill(); expect(ready()).toBeTrue()
  end)
  it("a raise long after the last kill that we counted: the cloak is full from now", function()
    world(true); clock = clock + 176; raised()
    clock = clock + 3; gone(); expect(ready()).toBeTrue()
    clock = clock + 180; expect(ready()).toBeFalse()
    world(true); clock = clock + 100; raised(); clock = clock + 80; gone()
    expect(ready()).toBeFalse()                        -- a raise is not a kill
  end)
  it("the winks-out line lost: GMCP has no bloodshield, so none is up after 2 s; GMCP has one: it is up", function()
    world(true); raised()
    clock = clock + 1.9; expect(ready()).toBeFalse()
    clock = clock + 0.2; expect(ready()).toBeTrue()
    world(true); raised(); ataxia.defences.bloodshield = true
    clock = clock + 60; expect(ready()).toBeFalse()
  end)
  it("8 s of sends with no raise: 60 s of rest, said once; the hot line ends the rest", function()
    world(true)
    for _ = 1, 16 do expect(ready()).toBeTrue(); ataxiaBasher_bloodshieldSent(); clock = clock + 0.5 end
    expect(ready()).toBeFalse()
    expect(#echoes).toBe(1)
    clock = clock + 59; expect(ready()).toBeFalse()
    clock = clock + 2; expect(ready()).toBeTrue()
    for _ = 1, 16 do ready(); ataxiaBasher_bloodshieldSent(); clock = clock + 0.5 end
    expect(ready()).toBeFalse()
    hot(); expect(ready()).toBeTrue()
  end)
end)

describe("raised in the quiet moments (v4.7.815)", function()
  it("before the step through a new door: the raise first, then the step in the free queue", function()
    world(true); sent = {}
    M._exploreMove("n")
    local iB, iQ
    for i, c in ipairs(sent) do if c == BS then iB = i elseif c == "queue addclear free lvmove" then iQ = i end end
    expect(iB ~= nil and iQ ~= nil and iB < iQ).toBeTrue()
    for _, c in ipairs(sent) do if c ~= BS then expect(c:find("bloodshield", 1, true)).toBeNil() end end
    expect(raises()).toBe(1)
  end)
  it("a glance has just taken the equilibrium: the step waits for it, 1 s at most, then the raise and the step (v4.7.831)", function()
    world(true); gmcp.Char.Vitals.eq = "0"; sent = {}; ataxiaTemp.mnemGlanceDefer = nil
    expect(M._shieldDefers("n")).toBeTrue()
    expect(#sent).toBe(0); expect(ataxiaTemp.bloodshieldSentAt).toBeNil()
    clock = clock + 0.25
    expect(M._shieldDefers("n")).toBeTrue()                -- one wait, not a new one
    gmcp.Char.Vitals.eq = "1"
    expect(M._shieldDefers("n")).toBeFalse()
    M._exploreMove("n"); expect(raises()).toBe(1); expect(sent[1]).toBe(BS)
    world(true); gmcp.Char.Vitals.eq = "0"; ataxiaTemp.mnemGlanceDefer = nil
    expect(M._shieldDefers("n")).toBeTrue()
    for _ = 1, 4 do clock = clock + 0.25; M._shieldDefers("n") end
    expect(M._shieldDefers("n") and ataxiaTemp.mnemGlanceDefer.at < clock).toBeFalse() -- over: the step goes
  end)
  it("no wait without a shield to raise: balance down, one up, the cloak off or empty, a walked door", function()
    for _, off in ipairs({ function() gmcp.Char.Vitals.bal = "0" end, raised, function() ataxiaBasher.bloodMaiden = false end,
                           function() ataxiaTemp.bloodshieldReady = nil end, function() MAP.rooms[100].edges = { north = 101 } end }) do
      world(true); gmcp.Char.Vitals.eq = "0"; ataxiaTemp.mnemGlanceDefer = nil; off()
      expect(M._shieldDefers("n")).toBeFalse()
    end
  end)
  -- The review of 2026-12-24: at 14:49:32 (OURS) a Matic went at the door, its 1.8 s of balance refused the raise in M._exploreMove, and the
  -- first blows of the room hit us. The real card layer (basher/010) with the real shield and the real gate.
  it("before a card that is drawn at the door: the raise, then the draw; not prone or bound", function()
    dofile(SCR .. "basher/010_Mnemosyne_Legend_Deck.lua")
    ldm = { deck = {}, state = {}, getCharges = function() return 3 end }
    local function door(full, aff)
      world(full); ataxiaTemp.ldeckListed = { Seasone = true, Matic = true }; ataxiaTemp.mnemLdeckAt = {}
      if aff then ataxia.afflictions[aff] = true end
      return ataxiaBasher_ldeckBeforeDoor(4), table.concat(sent, "|")
    end
    local waits, out = door(true)
    expect(waits).toBeTrue(); expect(out).toBe(BS .. "|queue add freestand ldeck draw seasone elixir")
    gmcp.Char.Vitals.bal = "0"; raised(); sent = {}
    ataxiaBasher_mnemLdeckConfirm("Seasone")
    expect(ataxiaBasher_ldeckBeforeDoor(4)).toBeTrue()
    expect(table.concat(sent, "|")).toBe("queue add freestand ldeck draw matic") -- it is up: no second raise
    waits, out = door(false)
    expect(waits).toBeTrue(); expect(out).toBe("queue add freestand ldeck draw seasone elixir")
    for _, aff in ipairs({ "prone", "webbed" }) do
      waits, out = door(true, aff)
      expect(waits).toBeFalse(); expect(out).toBe("")
    end
  end)
  it("not again on a retry, not while one is up, not through a door we walked, not for a tactical move", function()
    world(true); M._exploreMove("n"); clock = clock + 5; sent = {}
    M._exploreMove("n", true); expect(raises()).toBe(0)
    world(true); raised(); sent = {}; M._exploreMove("n"); expect(raises()).toBe(0)
    world(true); MAP.rooms[100].edges = { north = 101 }; M._exploreMove("n"); expect(raises()).toBe(0)
    world(true); M.explore.tacticalMove = true; M._exploreMove("n"); expect(raises()).toBe(0)
  end)
  it("in the holds of the sweep, the recovery on the ground and the wait next door; not in the hover", function()
    for _, h in ipairs({ "haemo", "bleed", "lastword", "spawn" }) do world(true); M._holdWait(h); expect(raises()).toBe(1) end
    world(true); S.state, S.recoverGround = "recovering", true; S._armRecoverHold(); expect(raises()).toBe(1)
    world(true); S.state, S.recoverGround = "recovering", nil; S._armRecoverHold(); expect(raises()).toBe(0)
    world(true); S.state = "funnel"; S._sipWait("next door", 90); expect(raises()).toBe(1)
  end)
  it("before the way back in: the raise first, then the move", function()
    world(true)
    MAP.rooms[100].visited = true
    MAP.rooms[101] = { visited = true, exits = { south = 100 } }
    S.state, S.mode, S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort = "funnel", "pull", 101, 100, "n", "s"
    sent = {}
    local go = S._tacticalGo
    S._tacticalGo = function() sent[#sent + 1] = "THE MOVE" end
    S._beginReenter()
    S._tacticalGo = go
    expect(S.state).toBe("reenter")
    expect(sent[1]).toBe(BS)
    expect(sent[#sent]).toBe("THE MOVE")
    S.swarmRoom, S.funnelRoom, S.state = nil, nil, "idle"
  end)
  it("one send for each 1.4 s until the raise line", function()
    world(true); M._holdWait("haemo"); clock = clock + 1; M._holdWait("haemo"); expect(raises()).toBe(1)
    clock = clock + 0.5; M._holdWait("haemo"); expect(raises()).toBe(2)
    raised(); clock = clock + 1.5; M._holdWait("haemo"); expect(raises()).toBe(2)
  end)
  it("each guard says why and sends nothing", function()
    local function no(part, set)
      world(true); set()
      local went, why = ataxiaBasher_bloodshieldQuiet("a test")
      expect(went).toBeFalse()
      expect(tostring(why):find(part, 1, true) ~= nil).toBeTrue()
      expect(raises()).toBe(0)
    end
    no("cloak is off", function() ataxiaBasher.bloodMaiden = false end)
    no("a denizen is here", function() ataxia.denizensHere = { ["1"] = "a dryad handmaiden" } end)
    no("balance or equilibrium", function() gmcp.Char.Vitals.bal = "0" end)
    no("balance or equilibrium", function() gmcp.Char.Vitals.eq = "0" end)
    no("prone", function() ataxia.afflictions.prone = true end)
    no("webbed", function() ataxia.afflictions.webbed = true end)
    no("retardation", function() ataxia.afflictions.retardation = true end)
    no("paused", function() ataxia.settings.paused = true end)
    no("a tumble", function() ataxiaTemp.tumbleDir = "n"; ataxiaTemp.tumbleAt = clock end)
    ataxiaTemp.tumbleDir = nil
    no("the escape owns", function() ataxia_escapeOwnsEq = function() return true, "a pull" end end)
    ataxia_escapeOwnsEq = nil
  end)
  it("our falcon is not a denizen to wait for", function()
    world(true); ataxia.denizensHere = { ["1"] = "a razor-beaked falcon" }
    expect((ataxiaBasher_bloodshieldQuiet("a test"))).toBeTrue()
  end)
end)

describe("the price of a raise in a fight (v4.7.815)", function()
  local F = function(...) return ataxiaBasher_bloodshieldFight(...) end
  it("a boss, 4 on the list, a big blow; an ordinary room at good health does not", function()
    world(true)
    expect(F(1, 1, true, nil)).toBe("a boss is here")
    expect(F(4, 4, false, nil)).toBe("4 target denizens")
    expect(F(2, 2, false, "a big blow: 4995")).toBe("a big blow: 4995")
    expect(F(2, 2, false, nil)).toBeNil()
  end)
  it("under 60% health against one or two; not against three, not for a target that our next hit ends", function()
    world(true); ataxia.vitals.hpp = 59
    expect(F(2, 2, false, nil)).toBe("59% health against 2")
    expect(F(3, 3, false, nil)).toBeNil()
    local info = ataxiaBasher_infoHp
    ataxiaBasher_infoHp = function() return 20 end
    expect(F(1, 1, false, nil)).toBeNil()
    ataxiaBasher_infoHp = function() return 21 end
    expect(F(1, 1, false, nil)).toBe("59% health against 1")
    ataxiaBasher_infoHp = info
    ataxia.vitals.hpp = 60; expect(F(2, 2, false, nil)).toBeNil()
    ataxia.vitals.hpp = 0; expect(F(2, 2, false, nil)).toBeNil() -- no reading
  end)
  -- 2026-12-23 14:11 to 14:14: the glyph took 3414, 4120 and 3649 with the shield up; the cane fell on the reflection.
  local function reflected()
    game("magi_offense_tracking/041_Reflection_Destroyed.lua", "Chief Inspector Wavel El-Mellon Cloussoi the Third rages, seeing his attack fall on your reflection.")
  end
  local function blow(amount) ataxiaTemp.mnemRoomHits = { { t = clock, amount = amount, room = 100, named = true } } end
  it("an attack that goes through it is counted, and after two of them no more against that one denizen", function()
    world(true); ataxia.vitals.hpp = 59
    ataxia.denizensHere = { ["1"] = "Chief Inspector Wavel El-Mellon Cloussoi the Third", ["2"] = "a razor-beaked falcon" }
    raised(); blow(3414); gone()
    expect(table.concat(echoes, "|"):find("went THROUGH it", 1, true) ~= nil).toBeTrue()
    clock = clock + 5; expect(F(1, 1, false, nil)).toBe("59% health against 1")
    raised(); blow(3000); gone(); reflected()                -- another hit at the same moment, but his fell on the reflection: stopped
    clock = clock + 5; expect(F(1, 1, false, nil)).toBe("59% health against 1")
    raised(); blow(4120); gone()
    clock = clock + 5
    local why, no = F(1, 1, false, nil)
    expect(why).toBeNil(); expect(no:find("attacks go through it (2 of 3)", 1, true) ~= nil).toBeTrue()
    ataxia.denizensHere["3"] = "a fungal toad"               -- two here: not his alone
    expect(F(2, 2, false, nil)).toBe("59% health against 2")
    ataxia.denizensHere = { ["3"] = "a fungal toad" }
    expect(F(1, 1, false, nil)).toBe("59% health against 1")
    ataxia.denizensHere = { ["1"] = "Chief Inspector Wavel El-Mellon Cloussoi the Third" }
    expect(F(1, 1, false, nil)).toBeNil()
    M.run.ripple = 41                                                  -- a new ripple counts from the start, before any new shield
    expect(ataxiaBasher_bloodshieldUseless()).toBeNil()
    raised(); blow(4120); gone(); clock = clock + 5
    expect(F(1, 1, false, nil)).toBe("59% health against 1")
  end)
  it("an old hit is not the attack that ended it, and with two denizens nothing is counted", function()
    world(true); ataxia.denizensHere = { ["1"] = "a fungal toad" }
    raised(); blow(900); clock = clock + 0.5; gone()
    expect(ataxiaTemp.bloodshieldVs["a fungal toad"].stopped).toBe(1)
    expect(table.concat(echoes, "|"):find("is blocked", 1, true) ~= nil).toBeTrue()
    raised(); blow(657); ataxiaTemp.mnemRoomHits[1].named = nil; gone() -- 14:11:58.025: an affix's tick, no attack line of his
    expect(ataxiaTemp.bloodshieldVs["a fungal toad"].passed).toBe(0)
    ataxia.denizensHere["2"] = "a giant honey bee"
    raised(); blow(900); gone()
    expect(ataxiaTemp.bloodshieldVs["a fungal toad"].passed).toBe(0)
  end)
  it("one each 3 s against one or two, each 10 s in a crowd", function()
    world(true); raised()
    clock = clock + 2.9
    local why, waits = F(1, 1, true, nil)
    expect(why).toBeNil(); expect(waits:find("rose 2.9 s ago", 1, true) ~= nil).toBeTrue()
    clock = clock + 0.1; expect(F(1, 1, true, nil)).toBe("a boss is here")
    expect(F(5, 5, false, nil)).toBeNil()
    clock = clock + 7; expect(F(5, 5, false, nil)).toBe("5 target denizens")
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
