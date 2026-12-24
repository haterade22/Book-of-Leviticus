-- test_target_priority_2026_12_19.lua -- which denizen the basher takes next: the most threat per kill (basher/023)
--
-- The maintainer, 2026-12-19: "We need to ensure our system accounts for who to target as a priority, either highest
-- threat to us (afflictions, damages, etc) or easiest to kill and get rid of." REAL code: basher/020+021 (the measured
-- blows, ataxiaMobs.expect), basher/023 (ataxiaTargetPrio), genrunning/002 (search_targets). The trigger 340 pattern is
-- run on a real slain line. Every global is put back at the end.

local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local TL = dofile("src_new/tests/trigger_lib.lua")
local T_SLAIN = "src_new/triggers/levi_ataxia/for_levi/leviticus/340_Slain.lua"
local T_DEALT = "src_new/triggers/levi_ataxia/for_levi/leviticus/350_Damage_Dealt.lua"
-- The elemental hits harder than the toad: rows of this test (below), because the generated table changes at each export. In that of
-- 2026-12-24 the toad is the harder one (24 blows, it had 9).
local ELEM, TOAD, RAT = "a lesser water elemental", "a fungal toad", "a sewer rat"

local echoes, decisions = {}, {}
local clock = 70000
getEpoch = function() return clock end
function ataxiaEcho(m) echoes[#echoes + 1] = tostring(m) end
function leviEcho(_, m) echoes[#echoes + 1] = tostring(m) end
cecho, send, raiseEvent, bashConsoleEcho = function() end, function() end, function() end, function() end
tempTimer, killTimer = function() return 1 end, function() end
ataxia_decision = function(sys, action, why) decisions[#decisions + 1] = { sys = sys, action = action, why = why } end
ataxiaWhy = setmetatable({ on = function() return false end }, { __index = function() return function() end end })
mmp = { speedWalkCounter = 0, paused = false, pause = function() end }
gmcp = { Room = { Info = { area = "", num = 300 } }, Char = { Status = { class = "Bard" }, Vitals = {} } }
ataxia = { settings = { separator = ";" }, vitals = { hpp = 100 }, afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = false, targetList = {}, noShieldBreak = { mobs = {} } }
ataxiaTemp, bashStats = {}, {}
ataxiaMobs = nil -- a table of our own: the one of another test file keeps its rows

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
for _, p in ipairs({ "basher/001_Bashing_Functions.lua", "basher/020_Denizen_Blows_Data.lua", "basher/021_Denizen_Blows.lua",
  "basher/023_Target_Priority.lua", "genrunning/002_search_targets.lua" }) do
  local okL, errL = pcall(dofile, SCR .. p)
  if not okL then error("failed to load " .. p .. ": " .. tostring(errL), 0) end
end
local P = ataxiaTargetPrio
ataxiaMobs.data["lesser water elemental"] = { n = 95, b = 1400, m = 3000, mk = "cold", x = 1.2, e = 2, t = { cold = { 1400, 3000, 100 } } }
ataxiaMobs.data["fungal toad"] = { n = 9, b = 1124, m = 2415, mk = "cold", x = 1.0, e = 1.8, t = { cold = { 1124, 2415, 100 } } }

local function has(s, part) return tostring(s):find(part, 1, true) ~= nil end
local function reset()
  echoes, decisions = {}, {}
  ataxiaTemp = {}
  ataxiaBasher.targetPrio = nil
  ataxiaBasher.targetList = { [ataxiaBasher_areaKey()] = { TOAD, ELEM, RAT } }
  target, secondTarget = nil, nil
end
local function kill(id, name, dmg)
  target = id
  P.onDealt(dmg)
  P.onSlain(name)
end

local ok, err = pcall(function()

describe("2026-12-19: the next target is the one with the most threat per kill (basher/023)", function()
  it("the elemental hits harder per second than the toad (the measured blows)", function()
    reset()
    expect(P.threat(ELEM) > P.threat(TOAD)).toBeTrue()
  end)

  it("nothing killed yet: the harder hitter goes first, before the list's first", function()
    reset()
    ataxia.denizensHere = { [101] = TOAD, [102] = ELEM }
    search_targets()
    expect(target).toBe(102)
    expect(#echoes).toBe(1)
    expect(has(echoes[1], "TARGET " .. ELEM)).toBeTrue()
    expect(has(echoes[1], "list first " .. TOAD)).toBeTrue()
  end)

  it("the toad dies in a tenth of the damage: it goes first (threat over kill damage)", function()
    reset()
    kill(201, TOAD, 4000); kill(202, ELEM, 60000)
    target = nil
    ataxia.denizensHere = { [101] = TOAD, [102] = ELEM }
    search_targets()
    expect(target).toBe(101)
    expect(#echoes).toBe(0)                                       -- the list's first: no echo
    expect(has(decisions[#decisions].why, "4000 damage to kill")).toBeTrue()
  end)

  it("manual mode names the new target, with its id", function()
    reset()
    local savedAllowed, savedManual = ataxia_partyCallAllowed, ataxiaBasher.manual
    ataxia_partyCallAllowed, ataxiaBasher.manual = function() return false end, true
    ataxia.denizensHere = { [101] = TOAD }
    local fine, why = pcall(search_targets)
    ataxia_partyCallAllowed, ataxiaBasher.manual = savedAllowed, savedManual
    if not fine then error(why, 0) end
    local said = false
    for _, e in ipairs(echoes) do said = said or e == "Now targeting: " .. TOAD .. " (101)" end
    expect(said).toBeTrue()
  end)

  it("the target in hand is kept while it lives, even when another scores higher", function()
    reset()
    target = 101
    ataxia.denizensHere = { [101] = TOAD, [102] = ELEM }
    search_targets()
    expect(target).toBe(101)
  end)

  it("no measured threat and no kill for any of them: the list's order, as before", function()
    reset()
    ataxiaBasher.targetList = { [ataxiaBasher_areaKey()] = { RAT, "a gutter cat" } }
    ataxia.denizensHere = { [101] = "a gutter cat", [102] = RAT }
    search_targets()
    expect(target).toBe(102)
    expect(#echoes).toBe(0)
  end)

  it("targetPrio = false: the list's order", function()
    reset()
    ataxiaBasher.targetPrio = false
    ataxia.denizensHere = { [101] = TOAD, [102] = ELEM }
    search_targets()
    expect(target).toBe(101)
  end)

  it("in the tower a kind that chases us goes before a harder hitter that stays; outside the tower it does not", function()
    reset()
    local seen = {}
    ataxia.mnemosyne = { swarm = { chases = function(n) seen[n] = true; if n == TOAD then return true, "a fungal toad: 8 of 8 steps out followed" end end } }
    ataxia.denizensHere = { [101] = TOAD, [102] = ELEM, [103] = RAT }
    ataxiaBasher.inMnemosyne = true
    search_targets()
    expect(target).toBe(101)
    expect(has(decisions[#decisions].why, "it follows us out of the room (a fungal toad: 8 of 8")).toBeTrue()
    target = nil; ataxiaBasher.inMnemosyne = nil
    search_targets()
    expect(target).toBe(102)
    ataxia.mnemosyne = nil
  end)

  it("two chasers: the score picks between them; no measured threat at all: the chaser still goes first", function()
    reset()
    ataxia.mnemosyne = { swarm = { chases = function(n) return n ~= RAT end } }
    ataxiaBasher.inMnemosyne = true
    ataxia.denizensHere = { [101] = TOAD, [102] = ELEM, [103] = RAT }
    search_targets()
    expect(target).toBe(102)
    reset()
    ataxiaBasher.targetList = { [ataxiaBasher_areaKey()] = { RAT, "a gutter cat" } }
    ataxia.mnemosyne = { swarm = { chases = function(n) return n ~= RAT end } }
    ataxia.denizensHere = { [101] = "a gutter cat", [102] = RAT }
    search_targets()
    expect(target).toBe(101)
    ataxia.mnemosyne, ataxiaBasher.inMnemosyne = nil, nil
  end)

  it("a kill keeps what we put into that denizen; a hit on no target counts for none", function()
    reset()
    target = nil; P.onDealt(999)
    target = 301; P.onDealt(1000); P.onDealt(500)
    target = 302; P.onDealt(7)                                    -- another denizen's hits stay its own
    target = 301; P.onSlain(TOAD)
    expect(P.ehp(TOAD)).toBe(1500)
  end)

  -- v4.7.816, the maintainer (2026-12-22): "ensure you re prioritize our targeting list which is static. Can we make it dyanmic?"
  local function seen(id, pct) gmcp.IRE = { Target = { Info = { id = tostring(id), hpperc = pct .. "%" } } }; P.onInfo() end
  local function two(a, b) -- 101 chosen by us among two alike, then 102's health is known
    reset(); clock = clock + 1000
    ataxia.denizensHere = { [101] = a or RAT }
    search_targets(); expect(target).toBe(101)
    ataxia.denizensHere[102] = b or RAT
    echoes = {}
    clock = clock + 10
  end

  it("of two alike the wounded one goes first, also when it is not the list's first", function()
    reset()
    ataxiaBasher.targetList = { [ataxiaBasher_areaKey()] = { RAT, "a gutter cat" } }
    ataxia.denizensHere = { [101] = RAT, [102] = "a gutter cat" }
    seen(102, 40)
    search_targets()
    expect(target).toBe(102)
    expect(has(decisions[#decisions].why, "40% health left")).toBeTrue()
  end)

  it("a health seen more than 60 s ago does not count: it may have healed", function()
    reset(); seen(102, 40)
    expect(P.left(102)).toBe(0.4)
    clock = clock + 60; expect(P.left(102)).toBe(0.4)
    clock = clock + 1; expect(P.left(102)).toBe(1)
    seen(103, 50); expect(ataxiaTemp.targetPrio.hp[102]).toBeNil() -- swept
    expect(P.left(999)).toBe(1)
  end)

  it("\"-1\" is no reading: it changes nothing", function()
    reset(); seen(102, -1); expect(P.left(102)).toBe(1)
    seen(102, 40); seen(102, -1); expect(P.left(102)).toBe(0.4)
    seen(102, 0); expect(P.left(102)).toBe(0.02)
  end)

  it("a splash kill of another one does not forget the health of the target in hand", function()
    two(); seen(101, 20); seen(102, 5)
    P.onSlain(RAT)                                      -- the slain line has no id
    expect(P.left(101)).toBe(0.2)
    search_targets(); expect(target).toBe(101)          -- nearly dead: finished
  end)

  it("in the tower a nearly dead one goes before a fresh chaser; at 26% the chaser goes first", function()
    reset()
    ataxia.mnemosyne = { swarm = { chases = function(n) return n == TOAD end } }
    ataxiaBasher.inMnemosyne = true
    ataxia.denizensHere = { [101] = TOAD, [102] = RAT }
    seen(102, 25); search_targets(); expect(target).toBe(102)
    expect(has(decisions[#decisions].why, "nearly dead, so before those that follow us out")).toBeTrue()
    target = nil; seen(102, 26); search_targets(); expect(target).toBe(101)
    ataxia.mnemosyne, ataxiaBasher.inMnemosyne = nil, nil
  end)

  it("in a fight: one twice as good takes over; less than that does not", function()
    two(); seen(102, 51); search_targets(); expect(target).toBe(101)
    clock = clock + 2; seen(102, 50); search_targets(); expect(target).toBe(102)
    expect(#echoes).toBe(1)
    expect(has(echoes[1], "2.0 times as good as " .. RAT .. " (100% health left)")).toBeTrue()
  end)

  it("the damage already done counts for the one in hand; nearly dead, it is finished", function()
    two(); seen(101, 60); seen(102, 40); search_targets(); expect(target).toBe(101)
    two(); seen(101, 25); seen(102, 2); search_targets(); expect(target).toBe(101)
    two(); seen(101, 26); seen(102, 2); search_targets(); expect(target).toBe(102)
  end)

  it("a chaser that comes in takes over from a fresh one that stays, not from one that is half dead", function()
    local function run(pct)
      two(RAT, "a gutter cat")
      ataxiaBasher.targetList = { [ataxiaBasher_areaKey()] = { RAT, "a gutter cat" } }
      ataxia.mnemosyne = { swarm = { chases = function(n) return n ~= RAT end } }
      ataxiaBasher.inMnemosyne = true
      seen(101, pct); search_targets()
      ataxia.mnemosyne, ataxiaBasher.inMnemosyne = nil, nil
      return target
    end
    expect(run(100)).toBe(102)
    expect(run(50)).toBe(101)
  end)

  it("never the player's or a leader's target, never in the shield swap, never while a pull's hit waits", function()
    two(); seen(102, 5); target = 103; ataxia.denizensHere[103] = RAT; search_targets(); expect(target).toBe(103)
    -- `t 101` or "Target: 101" for the one that we picked ourselves: switchTarget stores a string, and from then on it is theirs.
    two(); seen(102, 5); target = "101"; search_targets(); expect(target).toBe("101")
    two(); seen(102, 5); ataxiaTemp.retarget = 55; search_targets(); expect(target).toBe(101)
    two(); seen(102, 5); ataxia.mnemosyne = { swarm = { pullHitPending = function() return true end } }
    search_targets(); expect(target).toBe(101); ataxia.mnemosyne = nil
    two(); seen(102, 5); ataxiaBasher.targetPrio = false; search_targets(); expect(target).toBe(101)
  end)

  it("not in a flee, a pull or an escape", function()
    for _, k in ipairs({ "bashFlee", "fleeReturning", "swarmHold", "escapeMode" }) do
      two(); seen(102, 5); ataxiaTemp[k] = true; search_targets(); expect(target).toBe(101)
      ataxiaTemp[k] = nil; clock = clock + 1; search_targets(); expect(target).toBe(102)
    end
    two(); seen(102, 5); ataxiaBasher.paused = true; search_targets(); ataxiaBasher.paused = nil; expect(target).toBe(101)
  end)

  it("a change in a fight stops no walk, and the old one's shield does not come with us; a new target stops the walk as before", function()
    local savedMmp, pauses = mmp, 0
    mmp = { speedWalkCounter = 3, paused = false, pause = function() pauses = pauses + 1 end }
    local fine, why = pcall(function()
      two(); expect(pauses).toBe(1)                     -- the first target
      seen(102, 5); ataxiaBasher.shielded = true
      search_targets(); expect(target).toBe(102)
      expect(pauses).toBe(1); expect(ataxiaBasher.shielded).toBeFalse()
    end)
    mmp, ataxiaBasher.shielded = savedMmp, nil
    if not fine then error(why, 0) end
  end)

  it("the shield swap keeps whose target it is: ours stays ours there and back, the player's stays the player's", function()
    two(); ataxiaBasher_shieldedTarget(); expect(target).toBe(102); expect(P.ours()).toBeTrue()
    ataxiaBasher_retargetShielded(); expect(target).toBe(101); expect(P.ours()).toBeTrue()
    two(); target = "101"
    ataxiaBasher_shieldedTarget(); expect(target).toBe(102); expect(P.ours()).toBeFalse()
    ataxiaBasher_retargetShielded(); expect(target).toBe("101"); expect(P.ours()).toBeFalse()
  end)

  it("one look a second, one change each 3 s", function()
    two(); search_targets(); seen(102, 5); clock = clock + 0.9; search_targets(); expect(target).toBe(101)
    clock = clock + 0.1; search_targets(); expect(target).toBe(102)
    ataxia.denizensHere[103] = RAT; seen(103, 2); seen(102, 100)
    clock = clock + 2; search_targets(); expect(target).toBe(102)
    clock = clock + 1; search_targets(); expect(target).toBe(103)
  end)

  it("the shield swap takes the best other one, and none when it is alone", function()
    reset(); ataxiaBasher.targetList = { [ataxiaBasher_areaKey()] = { TOAD, RAT, ELEM } }; ataxia.denizensHere = { [101] = TOAD, [102] = RAT, [103] = ELEM }; seen(103, 40)
    target, secondTarget = 101, TOAD
    ataxiaBasher_shieldedTarget()
    expect(target).toBe(103); expect(ataxiaTemp.retarget).toBe(101); expect(ataxiaTemp.retargetsecond).toBe(TOAD)
    reset(); ataxia.denizensHere = { [101] = TOAD }; target = 101
    ataxiaBasher_shieldedTarget()
    expect(target).toBe(101); expect(ataxiaTemp.retarget).toBeNil()
  end)

  it("the slain line gives the trigger the name, and both triggers call basher/023", function()
    local caps = TL.captures(TL.patterns(T_SLAIN), "You have slain a fungal toad, retrieving the corpse.")
    expect(caps[2]).toBe(TOAD)
    local function src(p) local f = assert(io.open(p, "rb")); local s = f:read("*a"); f:close(); return s end
    expect(has(src(T_SLAIN), "ataxiaTargetPrio.onSlain, matches[2]")).toBeTrue()
    expect(has(src(T_DEALT), "ataxiaTargetPrio.onDealt(amount)")).toBeTrue()
    expect(has(src(T_DEALT), "ataxiaAttackDps.onDamage(amount, bashStats and bashStats.lastHitWasCrit)")).toBeTrue()  -- v4.7.764
  end)
end)

end)

for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
