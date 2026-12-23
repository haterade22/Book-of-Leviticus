--- test_serpent_stuck_evade.lua -- the hypnosis chain waits for a STUCK hindrance; EVADE when engaged (2026-12-18)
---
--- The maintainer: "It takes three balances to stick something ... Asthma stuck as tree is down and herb balance is down
--- and stays down for longer than our next balance". So HYPNOTISE on zz and vv starts only once a hindering affliction
--- that is not paralysis is STUCK (serpentRoutes.hinderStuck, serpent/004), and each hold writes its reason. And a walk
--- out of a room while someone has us engaged is EVADE <dir> (serpent/003 E.moveWord, the movement aliases).
--- Loads the REAL tracker (017, 007, 008), the REAL offence (002), kill routes (004) and auto-evade (003), and the REAL
--- alias files. Every global that the loaded files create or change is restored at the end.

local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

for _, k in ipairs({ "serpent", "serpentRoutes", "Algedonic", "lastImpulsed", "lastReboundingFlay", "lastImpatienceAttempt",
  "serpOffenseMode", "serpStrategy", "attackMode", "ekaneliaReady", "affTimers", "hSuggRequest", "hSuggActive",
  "afflictionStatesV3", "affConfigV3", "simpleAffsV3", "affCacheV3", "targetBurningLevelV3", "affLastConfirmedV3",
  "targetDefensesV3", "cureBalancesV3", "cureBalanceTimerIDsV3", "passiveCooldownsV3", "negativeConfirmTimersV3",
  "curingTable" }) do
  _G[k] = nil
end
ataxia = { settings = { separator = "::" }, playersHere = { "Agathon", "Claes" }, afflictions = {} }
ataxiaTemp, tAffs, affTimers = {}, {}, {}
ataxiaBasher = { enabled = false }
Algedonic = {}
table.contains = table.contains or function(t, v)
  for _, x in pairs(t) do if x == v then return true end end
  return false
end

local clock, sends, echoes, rows = 100, {}, {}, {}
getEpoch = function() return clock end
gmcp = { Char = { Status = { class = "Serpent" }, Vitals = { bal = "1", eq = "1" } } }

local S = "src_new/scripts/levi_ataxia/levi/"
for _, f in ipairs({
  S .. "ataxia/017_Affliction_Management.lua",
  S .. "ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua",
  S .. "ataxia/affliction_tracking_core/008_V3_Integration.lua",
  S .. "levi_scripts/serpent/002_Serpent_Offense.lua",
  S .. "levi_scripts/serpent/004_Serpent_Kill_Routes.lua",
  S .. "levi_scripts/serpent/003_Auto_Evade.lua",
  S .. "ataxia/ataxia/003_Queueing_Related.lua",
  S .. "ataxia/misc_scripts/054_Fight_State.lua",
}) do
  local ok, err = pcall(dofile, f)
  if not ok then error("Failed to load " .. f .. ": " .. tostring(err)) end
end
local TL = dofile("src_new/tests/trigger_lib.lua")
local R = serpentRoutes

-- 003's engage triggers, by a piece of their pattern, taken before world() resets the mock.
local TRIG = {}
for key, part in pairs({ engage = "moves in to engage", easeOff = "backs away and eases off",
  lash = "lashes out at you as you turn to flee", blow = "delivers a vicious blow to your back" }) do
  for _, t in pairs(mock.active_triggers) do
    if t.pattern:find(part, 1, true) then TRIG[key] = t end
  end
end
-- A game line through 003's real pattern and its real callback.
local function game(key, text)
  local t = assert(TRIG[key], "003 registered no trigger for: " .. key)
  matches = assert(TL.captures({ { pat = t.pattern, type = 1 } }, text), "003's pattern does not take: " .. text)
  if type(t.callback) == "function" then t.callback() else assert((loadstring or load)(t.callback))() end
end

local function world()
  mock.reset()
  clock, sends, echoes, rows = 100, {}, {}, {}
  getEpoch = function() return clock end
  send = function(c) sends[#sends + 1] = c end
  raiseEvent = function() end
  target = "Agathon"
  isTargeted = function(n) return n == target end
  checkTargetLocks = function() end
  combatQueue = function() return "" end
  rTabSize = function(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end; return n end
  ataxia_wantClumsiness = function() return true end
  getLockingAffliction = function() return "paralyse" end
  ataxiaNDB_getClass = function() return "Serpent" end
  ataxia_needLockBreak = function() return false end
  ataxia_needPreLockCure = function() return false end
  ataxia_canActive = function() return true end
  ataxiaEcho, zgui, cecho = function() end, nil, function() end
  leviEcho = function(_, m) echoes[#echoes + 1] = m end
  Algedonic.Echo = function(m) echoes[#echoes + 1] = m end
  ataxiaWhy = { live = function() return true end,
    skip = function(n, fmt, ...) rows[#rows + 1] = n .. ": " .. string.format(fmt, ...) end,
    pick = function(n, fmt, ...)
      local okF, text = pcall(string.format, fmt, ...)
      rows[#rows + 1] = "pick " .. n .. ": " .. (okF and text or fmt)
    end }
  ataxiaTemp, tAffs, affTimers = { tarAffTimers = {} }, {}, {}
  tBals = { tree = true, focus = true, timers = {} }
  ataxia.afflictions = {}
  ataxia.playersHere = { "Agathon", "Claes" }
  ataxiaBasher = { enabled = false, inMnemosyne = false }
  gmcp = { Char = { Status = { class = "Serpent" }, Vitals = { bal = "1", eq = "1" } } }
  Rebounding, Shielded, reboundHold, classDetect, tarClass = false, false, nil, nil, ""
  hypSeal2, snapped = nil, nil
  resetStatesV3()
  serpOffenseMode, serpStrategy = "lock", "lock"
  lastImpulsed, lastImpatienceAttempt, lastReboundingFlay = {}, 0, 0
  hSuggRequest, hSuggActive = "", ""
  serpent.config.hypnosisRider, serpent.config.hypnotiseFirst = true, nil
  serpent.config.hypnoWaitStuck = true
  serpent.config.engagedEvade = true
  serpent.hypnosis.mode = "fratricide"
  serpent.hypnosis.restUntil, serpent.hypnosis.restWho = nil, nil
  serpent.hypnosis.reset()
  serpent.cureTracking = { kelpCures = 0, ginsengCures = 0, bloodrootCures = 0, focusCures = 0, lastReset = 0, trackingWindow = 6 }
  local s = serpent.state
  s.attackInFlight, s.firstAttack, s.dispelSent = false, false, true
  s.impatienceDelivered, s.relapsePhase, s.stupidityImpulseSent, s.voyriaSent = false, false, false, false
  s.geckoStripAttempted, s.postGeckoLockdown, s.lastRebounding, s.groupPress = false, false, false, false
  s.stuck = nil
  serpent.evade.engaged, serpent.evade.roomNum = {}, nil
end
local function has(s, needle) return s:find(needle, 1, true) ~= nil end
local function rowWith(part)
  for _, r in ipairs(rows) do if has(r, part) then return r end end
  return nil
end
local function round()
  sends = {}
  serpent.state.attackInFlight = false
  serp_ekanelia_offense()
  return table.concat(sends, "\n")
end
-- One eat of his: the real stamp the herb-cure line makes (007 ataxia_noteTargetEat, called from onHerbCureV3). It
-- stamps the eat only: no cure, no branch, so a held affliction stays at its probability.
local function eat(herb) ataxia_noteTargetEat(herb or "kelp") end
-- One eat through the REAL path of the eat triggers (008 targetAteWrapper -> onHerbCureV3): the stamp, the cure, the
-- branch over the afflictions that herb can cure, and his herb clock.
local function realEat(herb) targetAteWrapper(herb or "kelp") end

local ok, err = pcall(function()

describe("hinderStuck, the pure rule (serpent/004)", function()
  local function view(t) t.now = t.now or 10; t.affs = t.affs or R.HINDER; t.since = t.since or {}; t.eats = t.eats or {}; return t end
  it("nothing held: nil, and the reason says so", function()
    local aff, why = R.hinderStuck(view({}))
    expect(aff).toBeNil()
    expect(has(why, "nothing that hinders is held")).toBeTrue()
  end)
  it("held through 0 eats: not stuck, the reason names it and what stuck needs", function()
    local aff, why = R.hinderStuck(view({ since = { clumsiness = 9 } }))
    expect(aff).toBeNil()
    expect(has(why, "clumsiness held 1.0 s through 0 of his eats")).toBeTrue()
    expect(has(why, "stuck needs 2 eats")).toBeTrue()
  end)
  it("EATS: held through 2 of his eats is stuck; an eat before the landing does not count", function()
    expect((R.hinderStuck(view({ since = { asthma = 8 }, eats = { 8.5, 9.5 } })))).toBe("asthma")
    expect((R.hinderStuck(view({ since = { asthma = 8 }, eats = { 7.5, 9.5 } })))).toBeNil()
  end)
  it("TREE: one eat with his herb AND his tree down is stuck; with his tree up it is not", function()
    local aff, why = R.hinderStuck(view({ since = { clumsiness = 9 }, eats = { 9.5 }, herbLeft = 0.8, treeLeft = 11 }))
    expect(aff).toBe("clumsiness")
    expect(has(why, "his herb balance down 0.8 s more and his tree 11.0 s")).toBeTrue()
    expect((R.hinderStuck(view({ since = { clumsiness = 9 }, eats = { 9.5 }, herbLeft = 0.8, treeLeft = 0 })))).toBeNil()
  end)
  it("HOLD: held 2 rounds (3.26 s) with no eat is stuck; 3.0 s is not", function()
    expect((R.hinderStuck(view({ since = { slickness = 10 - 2 * R.ROUND } })))).toBe("slickness")
    expect((R.hinderStuck(view({ since = { slickness = 7 } })))).toBeNil()
  end)
  it("paralysis never counts, whatever it was held through", function()
    local aff = R.hinderStuck(view({ affs = { "paralysis" }, since = { paralysis = 1 }, eats = { 2, 3, 4 } }))
    expect(aff).toBeNil()
  end)
end)

describe("the opener stays curare + xentio", function()
  it("round one: curare and xentio on a class that clumsiness hinders; kalmia where it does not", function()
    world(); serpent.state.firstAttack = true
    local r = round()
    expect(has(r, "curare") and has(r, "xentio")).toBeTrue()
    expect(has(r, "hypnotise")).toBeFalse()
    world(); serpent.state.firstAttack = true
    ataxia_wantClumsiness = function() return false end
    r = round()
    expect(has(r, "curare") and has(r, "kalmia")).toBeTrue()
    expect(has(r, "xentio")).toBeFalse()
  end)
end)

describe("zz: HYPNOTISE waits for a stuck hindrance", function()
  it("nothing stuck: no hypnotise, and the hold has its reason row", function()
    world()
    expect(getEqAction()).toBeNil()
    local r = rowWith("the chain waits for a stuck hindrance on Agathon")
    expect(r ~= nil and has(r, "nothing that hinders is held")).toBeTrue()
    world(); tarAffed("paralysis")
    clock = clock + 5; eat(); eat()
    expect(getEqAction()).toBeNil()                   -- paralysis held through 2 eats: still no start
    world(); tarAffed("clumsiness")
    clock = clock + 0.5
    expect(getEqAction()).toBeNil()
    expect(rowWith("clumsiness held 0.5 s through 0 of his eats") ~= nil).toBeTrue()
  end)
  it("clumsiness held through 2 of his eats: hypnotise goes with the dstab, and the ride names why", function()
    world(); tarAffed("clumsiness")
    clock = clock + 0.4; eat("kelp"); clock = clock + 1.3; eat("ginseng"); clock = clock + 0.1
    local r = round()
    expect(has(r, "hypnotise Agathon::dstab Agathon")).toBeTrue()
    expect(serpent.hypnosis.stuckWhy).toBe("clumsiness stuck: held through 2 of his eats")
    expect(rowWith("with hypnotise Agathon (clumsiness stuck: held through 2 of his eats)") ~= nil).toBeTrue()
  end)
  it("an eat by another name does not count", function()
    world(); tarAffed("clumsiness")
    clock = clock + 0.4
    target = "Claes"; eat(); eat(); target = "Agathon"
    clock = clock + 0.1
    expect(getEqAction()).toBeNil()
  end)
  it("TREE: one eat with his herb balance and his tree down", function()
    world(); tarAffed("asthma")
    clock = clock + 0.5; eat("kelp"); startCureBalanceV3("herb")
    tBals.tree = false; ataxiaTemp.targetTreeAt = clock - 2
    clock = clock + 0.2
    expect((getEqAction())).toBe("hypnotise Agathon")
    expect(has(serpent.hypnosis.stuckWhy, "asthma stuck: held through his eat, his herb balance down")).toBeTrue()
    world(); tarAffed("asthma")
    clock = clock + 0.5; eat("kelp"); startCureBalanceV3("herb")
    clock = clock + 0.2
    expect(getEqAction()).toBeNil()                   -- his tree is up: he can still tree it
  end)
  it("HOLD: held 2 rounds with no eat", function()
    world(); tarAffed("slickness")
    clock = clock + 2 * R.ROUND + 0.01
    expect((getEqAction())).toBe("hypnotise Agathon")
  end)
  it("3: kelp over clumsiness + asthma (the REAL eat path) splits both under 0.70: the pair is still held, then stuck", function()
    world(); tarAffed("clumsiness"); tarAffed("asthma")
    clock = clock + 0.4
    realEat("kelp")
    expect(getAffProbabilityV3("clumsiness") < 0.70 and getAffProbabilityV3("asthma") < 0.70).toBeTrue()
    expect(getAffProbabilityV3("clumsiness") >= 0.30 and getAffProbabilityV3("asthma") >= 0.30).toBeTrue()
    clock = clock + 0.1
    local aff, why = serpent.hinderStuck()
    expect(aff).toBeNil()
    expect(has(why, "clumsiness or asthma held")).toBeTrue()          -- held as a pair, not "nothing held"
    clock = clock + R.STUCK_HOLD
    aff, why = serpent.hinderStuck()
    expect(aff).toBe("clumsiness or asthma")
    expect(has(why, "clumsiness or asthma stuck: held")).toBeTrue()
  end)
  it("3: the pair's since is the LATEST member's, and a member that falls under 0.30 ends it", function()
    world(); tarAffed("clumsiness"); clock = clock + 5; tarAffed("asthma")
    realEat("kelp")                                    -- the eat takes one of the two, 50/50
    local aff, why = serpent.hinderStuck()
    expect(aff).toBeNil()
    expect(has(why, "clumsiness or asthma held 0.0 s")).toBeTrue()   -- from the later landing, not 5 s
    expect(serpent.state.stuck.seen.clumsiness ~= nil and serpent.state.stuck.seen.asthma ~= nil).toBeTrue()
    world(); tarAffed("clumsiness")                    -- one affliction, no pair
    expect((serpent.hinderStuck())).toBeNil()
  end)
  it("3: two splits of two herbs are no pair (each 0.5, independent: 'neither' is possible)", function()
    world(); tarAffed("clumsiness"); tarAffed("sensitivity")
    clock = clock + 0.4; realEat("kelp")                -- clumsiness 0.5, sensitivity 0.5
    tarAffed("impatience"); tarAffed("stupidity")
    clock = clock + 0.4; realEat("goldenseal")          -- impatience 0.5, stupidity 0.5
    expect(getAffProbabilityV3("clumsiness") < 0.70 and getAffProbabilityV3("impatience") < 0.70).toBeTrue()
    expect(getAffProbabilityV3("clumsiness") >= 0.30 and getAffProbabilityV3("impatience") >= 0.30).toBeTrue()
    clock = clock + 0.1
    local aff, why = serpent.hinderStuck()
    expect(aff).toBeNil()
    expect(has(why, " or ")).toBeFalse()
    clock = clock + R.STUCK_HOLD + 1
    expect((serpent.hinderStuck())).toBeNil()
  end)
  it("3: the eat that split the pair is no eat it was held through (herb and tree down: still not stuck)", function()
    world(); tarAffed("clumsiness"); tarAffed("asthma")
    tBals.tree = false; ataxiaTemp.targetTreeAt = clock
    clock = clock + 0.4; realEat("kelp")
    clock = clock + 0.1
    local aff, why = serpent.hinderStuck()
    expect(aff).toBeNil()
    expect(has(why, "clumsiness or asthma held")).toBeTrue()
    clock = clock + 0.5; realEat("kelp")                -- an eat AFTER the pair formed counts
    clock = clock + 0.1
    aff, why = serpent.hinderStuck()
    expect(aff == nil or aff == "clumsiness or asthma").toBeTrue()
  end)
  it("4: a cure and a re-add without a new landing: the old stamp is not 'held since long ago'", function()
    world(); tarAffed("slickness")
    clock = clock + 1
    expect((serpent.hinderStuck())).toBeNil()          -- held 1 s: seen
    clock = clock + 1
    removeAffV3("slickness")                           -- cured
    expect((serpent.hinderStuck())).toBeNil()          -- seen as off: offAt stamped
    clock = clock + 10
    applyAffV3("slickness")                            -- back with no landing line (the stamp is 12 s old)
    affLastConfirmedV3.slickness = 100
    local aff, why = serpent.hinderStuck()
    expect(aff).toBeNil()
    expect(has(why, "slickness held 0.0 s")).toBeTrue()
  end)
  it("`srhypno wait off` (hypnoWaitStuck = false): the old start, with nothing stuck", function()
    world(); serpent.config.hypnoWaitStuck = false
    expect((getEqAction())).toBe("hypnotise Agathon")
  end)
  it("srhypno wait on|off sets and shows the switch", function()
    local fh = assert(io.open("src_new/aliases/levi_ataxia/for_levi/levi_062424/serpent/008_Hypnosis_Rider.lua", "r"))
    local src = fh:read("*a"); fh:close()
    local out = {}
    world(); cecho = function(m) out[#out + 1] = m end
    matches = { "srhypno wait off", "wait off" }
    assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$")))()
    expect(serpent.config.hypnoWaitStuck).toBeFalse()
    expect(has(table.concat(out), "stuck hindrance: <red>NO")).toBeTrue()
    matches = { "srhypno wait on", "wait on" }
    assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$")))()
    expect(serpent.config.hypnoWaitStuck).toBeTrue()
  end)
end)

describe("EVADE when engaged (serpent/003 E.moveWord)", function()
  local E
  local function engaged() world(); E = serpent.evade; game("engage", "Agathon moves in to engage you.") end
  it("Serpent, engaged by someone here: evade <dir>, with one line", function()
    engaged()
    sends = {}
    expect((E.moveWord("n"))).toBe("lvmove")
    expect(has(echoes[#echoes], "ENGAGED by agathon -- evade n")).toBeTrue()
    expect(sends[1]).toBe("setalias lvmove stand/evade n")   -- the stand is in the chain whether or not we are prone
  end)
  it("prone, separator `;`: the chain is one alias, and nothing goes out raw (3 `;` split in Mudlet)", function()
    engaged(); ataxia.settings.separator = ";"; ataxia.afflictions.prone = true
    sends = {}
    local w = E.moveWord("n")
    expect(w).toBe("lvmove")
    expect(#sends).toBe(1)
    expect(sends[1]).toBe("setalias lvmove stand/evade n")
    ataxia.settings.separator = "::"
  end)
  it("no chain alias possible: evade <dir> alone, and the reason is echoed", function()
    engaged()
    local saved = ataxia_setChainAlias
    ataxia_setChainAlias = function() return nil, "no commands" end
    local w = E.moveWord("n")
    ataxia_setChainAlias = saved
    expect(w).toBe("evade n")
    expect(has(echoes[#echoes], "chain alias is not set (no commands)")).toBeTrue()
  end)
  it("not engaged, or not a Serpent, or hunting: the plain walk", function()
    world(); E = serpent.evade
    local w, why = E.moveWord("n")
    expect(w).toBeNil(); expect(why).toBe("nobody here has us engaged")
    engaged(); gmcp.Char.Status.class = "Infernal"
    expect((E.moveWord("n"))).toBeNil()
    engaged(); ataxiaBasher.enabled = true
    expect((E.moveWord("n"))).toBeNil()
    engaged(); ataxiaBasher.inMnemosyne = true
    expect((E.moveWord("n"))).toBeNil()
  end)
  it("he eases off, engages someone else, or his lash used the engagement: the plain walk", function()
    engaged(); game("easeOff", "Agathon backs away and eases off.")
    expect((E.moveWord("n"))).toBeNil()
    engaged(); game("engage", "Agathon moves in to engage Claes.")
    expect((E.moveWord("n"))).toBeNil()
    engaged(); game("lash", "Agathon lashes out at you as you turn to flee.")
    expect((E.moveWord("n"))).toBeNil()
    engaged(); game("blow", "As you turn away from Agathon, he delivers a vicious blow to your back as you try to flee.")
    expect((E.moveWord("n"))).toBeNil()
  end)
  it("he left the room, or we changed rooms: the plain walk", function()
    engaged(); ataxia.playersHere = { "Claes" }
    expect((E.moveWord("n"))).toBeNil()
    engaged()
    gmcp.Room = { Info = { num = 1, exits = { n = 2 } } }; E.onRoom()
    gmcp.Room = { Info = { num = 2, exits = { s = 1 } } }; E.onRoom()
    expect((E.moveWord("s"))).toBeNil()
  end)
  it("2a: the first Room.Info after a load is no move: the engagement stays; a real move clears it", function()
    engaged()
    gmcp.Room = { Info = { num = 1, exits = { n = 2 } } }; E.onRoom()
    expect((E.moveWord("n"))).toBe("lvmove")
    gmcp.Room = { Info = { num = 2, exits = { s = 1 } } }; E.onRoom()
    expect((E.moveWord("s"))).toBeNil()
  end)
  it("2b: gmcp.Room.RemovePlayer drops that name from the engaged", function()
    engaged(); game("engage", "Claes moves in to engage you.")
    expect(#E.engagers()).toBe(2)
    gmcp.Room = { RemovePlayer = "Agathon" }; E.onRemovePlayer()
    local l = E.engagers()
    expect(#l).toBe(1); expect(l[1]).toBe("claes")
    expect(type(E.removeHandler)).toBe("number")
  end)
  it("2c: our death clears the engaged", function()
    engaged()
    expect(#E.engagers()).toBe(1)
    ataxiaFightState.onDeath()
    expect(#E.engagers()).toBe(0)
  end)
  it("srevade engaged off: the plain walk, with one line", function()
    engaged(); serpent.config.engagedEvade = false
    expect((E.moveWord("n"))).toBeNil()
    expect(has(echoes[#echoes], "plain walk n (srevade engaged is off)")).toBeTrue()
  end)
  it("each of the 12 REAL movement aliases sends evade, or the plain walk", function()
    local function alias(file)
      local fh = assert(io.open("src_new/aliases/levi_ataxia/for_levi/levi_062424/movement/" .. file, "r"))
      local src = fh:read("*a"); fh:close()
      sends = {}
      jumping, gliding, autoHarvesting = false, false, nil
      mmp = { paused = false }
      assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$")))()
      return sends[#sends], sends[1]
    end
    local ALL = { { "001_North.lua", "n" }, { "002_South.lua", "s" }, { "003_East.lua", "e" }, { "004_West.lua", "w" },
      { "005_Northwest.lua", "nw" }, { "006_Northeast.lua", "ne" }, { "007_Southwest.lua", "sw" },
      { "008_Southeast.lua", "se" }, { "009_Up.lua", "u" }, { "010_Down.lua", "d" }, { "011_In.lua", "in" },
      { "012_Out.lua", "out" } }
    for _, fd in ipairs(ALL) do
      engaged()
      local last, first = alias(fd[1])
      expect(last).toBe("queue addclear free lvmove")
      expect(first).toBe("setalias lvmove stand/evade " .. fd[2])
      world()
      expect(alias(fd[1])).toBe("queue addclear free " .. fd[2])
    end
    jumping, gliding, mmp = nil, nil, nil
  end)
end)

end)

-- Restore the shared Lua state.
table.contains = savedContains
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
