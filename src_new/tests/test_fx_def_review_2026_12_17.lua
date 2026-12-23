--- test_fx_def_review_2026_12_17.lua -- the review fixes of the overnight adaptive build, defence side
--- (docs/reviews/rca-overnight-adaptive-2026-12-17.md, row 3 and the MEDIUM/LOW rows of the same review):
--- * `shikudostance` is OUR form. It never says who the attacker is (defence/001, 003_Kill_Alarms, 003_Parrying).
--- * a Tekura who is not our target has no measured pace: the arms pre-restore is allowed, not held.
--- * the Pariah raises are put back only when WE raised them, and also on death, a new target and the full list.
--- * the Bard impatience order of the heartbeat knows the aeon; the Tekura leg slot is released and has one owner.
--- Each case names its break-back. Every global this file changes is restored at the end.

local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local now, boxes, handlers, restored, decisions

local function fresh(facing, o)
  o = o or {}
  mock.reset()
  send = function(cmd) mock.sent_commands[#mock.sent_commands + 1] = cmd end
  now, boxes, handlers, restored, decisions = 1000, {}, {}, {}, {}
  target = o.target or "Murray"
  ataxia = { settings = { separator = ";" }, afflictions = {}, defences = {}, bals = { used = {} }, parrying = {} }
  ataxiaTemp, ataxiaBasher = {}, { enabled = false }
  ataxiaDanger, zgui, shikudostance, ataxiaOpponent = nil, nil, o.stance, o.opponent
  classDetect = { state = { attackerClass = o.attackerClass or facing, attackerName = o.attacker or "Murray" } }
  getEpoch = function() return now end
  cecho = function() end
  ataxiaEcho = function() end
  ataxia_boxEcho = function(s) boxes[#boxes + 1] = s end
  ataxia_decision = function(sys, kind, why) decisions[#decisions + 1] = sys .. ":" .. kind .. ":" .. tostring(why) end
  tempTimer, killTimer = function() return 1 end, function() return true end
  killAnonymousEventHandler = function() end
  registerAnonymousEventHandler = function(e, f)
    handlers[e] = handlers[e] or {}
    handlers[e][#handlers[e] + 1] = f
    return 1
  end
  raiseEvent = function(e, ...)
    for _, f in ipairs(handlers[e] or {}) do f(e, ...) end
  end
  affed = function(a) local v = ataxia.afflictions[a]; return v and v ~= 0 or false end
  ataxia_facingClass = function() return facing end
  ataxia_partyCallAllowed = function() return false end
  ataxia_updateSelfLimbWindow, partyrelay, ataxia_heartseedFake = function() end, false, function() end
  selfLimbDamage = { config = { guiWindow = false, criticalAlerts = false, warningAlerts = false, bothArmsFlee = false } }
  Algedonic = { whatcures = { kelp = { "weariness", "asthma" } } }
  gmcp = { Char = { Afflictions = {} } }
  -- A priority table that is only the set's own values, and the two calls that move it.
  prios = { voyria = 2, haemophilia = 11 }
  ataxia_getPrio = function(a) return prios[a] or 0 end
  ataxia_defaultPrioAff = function(a) return ({ voyria = 2, haemophilia = 11 })[a] end
  ataxia_setAffPrio = function(a, n) prios[a] = n end
  ataxia_restorePrio = function(a) restored[#restored + 1] = a; prios[a] = ataxia_defaultPrioAff(a) end
  ataxia_isClass = function() return false end
  ataxia_tryVultureTalon = function() end
  dofile(LEVI .. "levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua")
  dofile(LEVI .. "levi_scripts/algedonic_defense_1.0/003_Kill_Alarms.lua")
  dofile(LEVI .. "ataxia/self_limb_tracking/002_Track_The_Damage.lua")
  dofile(LEVI .. "ataxia/self_limb_tracking/004_Defensive_Reactions.lua")
  dofile(LEVI .. "levi_scripts/defence/001_Pre_Apply.lua")
  -- dofile put the real helpers back over the stubs of the priority table: stub them again.
  ataxia_getPrio = function(a) return prios[a] or 0 end
  ataxia_defaultPrioAff = function(a) return ({ voyria = 2, haemophilia = 11 })[a] end
  ataxia_setAffPrio = function(a, n) prios[a] = n end
  ataxia_restorePrio = function(a) restored[#restored + 1] = a; prios[a] = ataxia_defaultPrioAff(a) end
end

local function hit(limb, pct)
  ataxia_parseLimbDamageLine("As Murray strikes you, you perceive that he has dealt " .. pct .. "% damage to your " .. limb .. ".")
end
local function both(a, b)
  for _ = 1, 5 do hit(a, "16.8"); hit(b, "16.8") end
  mock.sent_commands = {}
end
local ARMS = "curing queue insert 1 restoration to arms"
local function count(cmd)
  local n = 0
  for _, c in ipairs(mock.sent_commands) do if c == cmd then n = n + 1 end end
  return n
end
local function slots()
  local out = {}
  for _, c in ipairs(mock.sent_commands) do out[#out + 1] = c:match("^curing prioaff (%w+)$") end
  return table.concat(out, ",")
end

local ok, err = pcall(function()

describe("shikudostance is our form, not his (review HIGH 3)", function()
  -- Break-back: put `if shikudostance and shikudostance ~= "" then return false end` back into facingTekura.
  it("after one Shikudo form of ours, the arms pre-restore still goes against a Monk", function()
    fresh("Monk", { stance = "rain" })
    both("left arm", "right arm")
    expect(ataxia_preRestore()).toBe(true)
    expect(count(ARMS)).toBe(1)
  end)
  it("a Shikudo attacker (the class detector) still does not get it", function()
    fresh("Monk", { stance = "rain", attackerClass = "Shikudo" })
    both("left arm", "right arm")
    expect(ataxia_preRestore()).toBe(false)
  end)
  -- Break-back: put the shikudostance test back into AntiTekura.
  it("the prone-leg priority goes against a Monk with our stance set", function()
    fresh("Monk", { stance = "oak" })
    ataxia.afflictions.prone, ataxia.afflictions.damagedleftleg = true, true
    Algedonic.Prioritize()
    expect(slots()).toBe("damagedleftleg")
  end)
  -- Break-back: restore `or (... "Monk" and shikudostance ...)` in the two checks of 003_Parrying.
  it("the parry reads the attacker class only: a Monk with our stance set is not parried as a Shikudo", function()
    fresh("Monk", { stance = "rain" })
    dofile(LEVI .. "ataxia/self_limb_tracking/003_Parrying.lua")
    local calls = 0
    ataxia_shikudoParry = function() calls = calls + 1 end
    selfLimbDamage.config = { enabled = true, autoParry = true, antiShikudo = true, parryMode = "auto", parryWeights = {} }
    pcall(ataxia_parryCheck)
    selfLimbDamage.config.parryMode = "stand"
    pcall(ataxia_parryCheck)
    expect(calls).toBe(0)
    classDetect.state.attackerClass = "Shikudo"
    selfLimbDamage.config.parryMode = "auto"
    pcall(ataxia_parryCheck)
    selfLimbDamage.config.parryMode = "stand"
    pcall(ataxia_parryCheck)
    expect(calls).toBe(2)
  end)
end)

describe("a Tekura who is not our target (review MEDIUM, Pre_Apply)", function()
  -- Break-back: drop the target test in worksOn: no pace for him, the arms are held for ever.
  it("no pace is measured for him: the arms restoration goes, with a decision-log reason", function()
    fresh("Monk", { target = "Someoneelse", opponent = { limbPace = function() return nil end } })
    both("left arm", "right arm")
    expect(ataxia_preRestore()).toBe(true)
    expect(count(ARMS)).toBe(1)
    local found = false
    for _, d in ipairs(decisions) do if d:find("not our target", 1, true) then found = true end end
    expect(found).toBeTrue()
  end)
  it("our target with no pace is still 'he does not work on the arms'", function()
    fresh("Monk", { opponent = { limbPace = function() return nil end } })
    both("left arm", "right arm")
    expect(ataxia_preRestore()).toBe(false)
  end)
end)

describe("the Pariah raises (review MEDIUM, Anti_Priorities)", function()
  -- Break-back: drop the `raised[aff]` test in RestoreSwaps.
  it("a cure against another class never overwrites the player's own value", function()
    fresh("Blademaster")
    prios.voyria = 5 -- the player's own tuning of the normal set
    ataxia.prioritySwaps = {}
    Algedonic.RestoreSwaps("voyria")
    expect(#restored).toBe(0)
    expect(prios.voyria).toBe(5)
  end)
  it("RestoreSwaps stands alone: no priority helper loaded, no throw", function()
    fresh("Blademaster")
    ataxia_getPrio, ataxia_defaultPrioAff, ataxia_restorePrio = nil, nil, nil
    ataxia.prioritySwaps = {}
    expect(pcall(Algedonic.RestoreSwaps, "voyria")).toBeTrue()
  end)
  local function raised()
    fresh("Pariah")
    ataxia.prioritySwaps = { pariahDefence = { active = true } }
    ataxia.afflictions.voyria = true
    ataxiaTemp.pariahTreeDone = true
    Algedonic.pariahDefenceSwap()
    expect(prios.voyria).toBe(1)
  end
  it("a raise of ours is put back by its cure", function()
    raised()
    Algedonic.RestoreSwaps("voyria")
    expect(restored[1]).toBe("voyria")
    expect(prios.voyria).toBe(2)
  end)
  -- Break-back: drop the Algedonic.pariahRelease line from 407: the raise stays after we die.
  it("our death (the real 407 body) puts it back and clears the tree flag", function()
    raised()
    ataxiaBasher_onDeath = function() end
    matches = { "You have been slain by Murray." }
    local f = assert(io.open("src_new/triggers/levi_ataxia/for_levi/leviticus/407_Player_Slain.lua", "r"))
    local t = f:read("*a"); f:close()
    assert((loadstring or load)(t:match("%]%]%-%-\r?\n(.*)$"), "407"))()
    expect(prios.voyria).toBe(2)
    expect(ataxiaTemp.pariahTreeDone).toBeNil()
  end)
  -- Break-back: drop the facing test from the "changed target" handler (release at every change).
  it("a new target while a Pariah is still on us keeps the raise", function()
    raised()
    raiseEvent("changed target")
    expect(prios.voyria).toBe(1)
    expect(ataxiaTemp.pariahTreeDone).toBeTrue()
  end)
  -- Break-back: remove the "changed target" handler.
  it("a new target with no Pariah on us puts it back", function()
    raised()
    ataxia_facingClass = function() return "Blademaster" end
    raiseEvent("changed target")
    expect(prios.voyria).toBe(2)
    expect(ataxiaTemp.pariahTreeDone).toBeNil()
  end)
  -- Break-back: remove the list handler: a cure line lost in a blackout leaves the raise and the tree flag for ever.
  it("the full list without voyria puts it back; with voyria held it stays", function()
    raised()
    gmcp.Char.Afflictions.List = { { name = "voyria" } }
    raiseEvent("gmcp.Char.Afflictions.List")
    expect(prios.voyria).toBe(1)
    expect(ataxiaTemp.pariahTreeDone).toBeTrue()
    gmcp.Char.Afflictions.List = { { name = "asthma" } }
    raiseEvent("gmcp.Char.Afflictions.List")
    expect(prios.voyria).toBe(2)
    expect(ataxiaTemp.pariahTreeDone).toBeNil()
  end)
end)

describe("bardFirst knows the aeon (review MEDIUM)", function()
  -- Break-back: drop `not Algedonic.aeonUp()` from bardFirst.
  it("impatience held under an aeon we were given: no order, as bardImpatience", function()
    fresh("Bard")
    ataxia.afflictions.impatience, ataxia.afflictions.aeon = true, true
    ataxiaTemp.aeonGiven = true
    expect(Algedonic.bardImpatience()).toBe(false)
    expect(Algedonic.bardFirst()).toBeNil()
    ataxia.afflictions.aeon = nil
    expect(Algedonic.bardFirst()).toBe("impatience")
  end)
end)

describe("the Tekura leg slot has one owner (review LOW)", function()
  -- Break-back: drop the release in Prioritize.
  it("we stop facing a Monk: the slot is taken back", function()
    fresh("Monk")
    ataxia.afflictions.prone, ataxia.afflictions.damagedleftleg = true, true
    Algedonic.Prioritize()
    expect(ataxiaTemp.tekuraLegPrio).toBe("damagedleftleg")
    ataxia_onPrioSlot("damagedleftleg", true)
    ataxia_facingClass = function() return "Blademaster" end
    mock.sent_commands = {}
    Algedonic.Prioritize()
    expect(ataxiaTemp.tekuraLegPrio).toBeNil()
    expect(slots()).toBe("none")
  end)
  -- Break-back: drop the dispatch test in AntiTekura: the legs and the throat flip the one slot every prompt.
  it("with head and throat gone the dispatch window owns the slot, not the legs", function()
    fresh("Monk")
    local a = ataxia.afflictions
    a.prone, a.damagedleftleg, a.crushedthroat, a.damagedhead = true, true, true, true
    Algedonic.Prioritize()
    expect(ataxiaTemp.tekuraLegPrio).toBeNil()
    expect(slots()).toBe("crushedthroat")
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
