--- test_serpent_adaptive.lua -- the Serpent's adaptive round (overnight build 2026-12-17).
---
--- The class venom (CLASS_LOCK_VENOM) goes behind the kelp pieces while it stalls (cured before our next round
--- WASTE_ROUNDS DSTABs running, then DEFER_SECONDS) or while the opponent model says his class cure is unused; the lock
--- distance reads his eat clock; the darkshade kill time is a setting (board question ach-11). The pure functions are
--- serpent/004's (the ones tools/sim/serpent/serpent_sim.py loads); whole rounds run the REAL offence (serpent/002) on the
--- REAL tracker (017, 007, 008) with the REAL opponent data (ataxia/013). A DSTAB "leaves" only when the send serial
--- rises (the send wrapper, misc_scripts/031): the held-key test sends with no rise. Every global is restored at the end.

local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

for _, k in ipairs({ "serpent", "serpentRoutes", "Algedonic", "lastImpulsed", "lastReboundingFlay",
  "lastImpatienceAttempt", "serpOffenseMode", "serpStrategy", "attackMode", "ekaneliaReady", "affTimers",
  "hSuggRequest", "hSuggActive", "afflictionStatesV3", "affConfigV3", "simpleAffsV3", "affCacheV3",
  "targetBurningLevelV3", "affLastConfirmedV3", "targetDefensesV3", "cureBalancesV3", "cureBalanceTimerIDsV3",
  "passiveCooldownsV3", "negativeConfirmTimersV3", "curingTable", "ataxiaOpponent", "ataxiaOpponentData" }) do
  _G[k] = nil
end
ataxia = { settings = { separator = "::" }, playersHere = { "Agathon", "Claes" }, afflictions = {} }
ataxiaTemp, tAffs, affTimers = {}, {}, {}
Algedonic = {}
table.contains = table.contains or function(t, v)
  for _, x in pairs(t) do if x == v then return true end end
  return false
end

for _, f in ipairs({
  "src_new/scripts/levi_ataxia/levi/ataxia/017_Affliction_Management.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/affliction_tracking_core/008_V3_Integration.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/013_Opponent_Data.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/023_Darkshade_Clock.lua",
  "src_new/scripts/levi_ataxia/levi/levi_scripts/serpent/002_Serpent_Offense.lua",
  "src_new/scripts/levi_ataxia/levi/levi_scripts/serpent/004_Serpent_Kill_Routes.lua",
}) do
  local ok, err = pcall(dofile, f)
  if not ok then error("Failed to load " .. f .. ": " .. tostring(err)) end
end

local R = serpentRoutes
local shippedCurareByModel = serpent.config.curareByModel -- the value as loaded, before world() sets it
local clock, sends, echoes, cls, bumps = 100, {}, {}, "alchemist", true
local function world(details)
  mock.reset()
  clock, sends, echoes, cls, bumps = 100, {}, {}, "alchemist", true
  getEpoch = function() return clock end
  -- The send wrapper's serial (misc_scripts/031): a send that leaves raises it. bumps = false: the held key.
  send = function(c)
    sends[#sends + 1] = c
    if bumps then ataxiaTemp.sendSerial = (ataxiaTemp.sendSerial or 0) + 1 end
  end
  raiseEvent = function() end
  target = "Agathon"
  isTargeted = function(n) return n == target end
  checkTargetLocks = function() end
  combatQueue = function() return "" end
  rTabSize = function(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end; return n end
  ataxia_targetClass = function() return cls end
  ataxia_wantClumsiness = function() return false end
  getLockingAffliction = function() return "paralyse" end
  ataxiaNDB_getClass = function() return "Alchemist" end
  ataxia_needLockBreak = function() return false end
  ataxia_needPreLockCure = function() return false end
  ataxia_canActive = function() return true end
  ataxia_echoOnChange = function(_, text, fn) fn(text) end
  ataxiaEcho, zgui, cecho = function() end, nil, function() end
  Algedonic.Echo = function(m) echoes[#echoes + 1] = m end
  ataxiaOpponent = nil
  ataxiaTemp, tAffs, affTimers = { tarAffTimers = {} }, {}, {}
  tBals = { tree = true, focus = true, timers = {} }
  ataxia.afflictions = {}
  gmcp = { Char = { Vitals = { bal = "1", eq = "1" } } }
  if details then gmcp.Room = { Info = { details = details } } end
  Rebounding, Shielded, reboundHold, classDetect, tarClass = false, false, nil, nil, ""
  hypSeal2, snapped = nil, nil
  resetStatesV3()
  serpOffenseMode, serpStrategy = "lock", "lock"
  lastImpulsed, lastImpatienceAttempt, lastReboundingFlay = {}, 0, 0
  hSuggRequest, hSuggActive = "", ""
  serpent.config.hypnosisRider, serpent.config.killRoutes, serpent.config.adaptive = false, true, true
  serpent.config.darkshadeKill = nil
  serpent.config.curareByModel = true
  serpent.hypnosis.reset()
  serpent.cureTracking = { kelpCures = 0, ginsengCures = 0, bloodrootCures = 0, focusCures = 0, lastReset = 0, trackingWindow = 6 }
  local s = serpent.state
  s.attackInFlight, s.firstAttack, s.dispelSent = false, false, true
  s.impatienceDelivered, s.relapsePhase, s.stupidityImpulseSent, s.voyriaSent = false, false, false, false
  s.geckoStripAttempted, s.postGeckoLockdown, s.lastRebounding, s.groupPress = false, false, false, false
  s.camusDelivered = false
  s.adapt = nil
end
local IN = { "indoors" }
local function round()
  sends = {}
  serpent.state.attackInFlight = false
  serp_ekanelia_offense()
  return table.concat(sends, "\n")
end
local function has(s, needle) return s:find(needle, 1, true) ~= nil end
local function echoed(part)
  for _, m in ipairs(echoes) do if has(m, part) then return true end end
  return false
end
-- The afflictions of the venoms our tests' DSTABs carry.
local VAFF = { curare = "paralysis", aconite = "stupidity", kalmia = "asthma", vernalius = "weariness", xentio = "clumsiness" }
-- One fight step: a round; its DSTAB's venoms LAND (the hit line: tarAffed) unless land == false; then 1.7 s on (our
-- DSTAB) and she has cured them (erAff), so each is gone at our next pick.
local function stalledRounds(n, land)
  local out = {}
  for i = 1, n do
    out[i] = round()
    local v1, v2 = out[i]:match("dstab %a+ (%a+) (%a+)")
    if land ~= false then
      for _, v in ipairs({ v1, v2 }) do if VAFF[v] then tarAffed(VAFF[v]) end end
    end
    clock = clock + 1.7
    for _, v in ipairs({ v1, v2 }) do if VAFF[v] then erAff(VAFF[v]) end end
  end
  return out
end

local ok, err = pcall(function()

describe("serpent/004: the adaptive class venom (pure)", function()
  local affOf = function(v) return ({ aconite = "stupidity", curare = "paralysis", kalmia = "asthma" })[v] end
  it("no waste, no deferral; WASTE_ROUNDS wasted DSTABs start one of DEFER_SECONDS", function()
    expect(R.classVenomDeferred("aconite", { now = 50, wasted = {} }, affOf)).toBeFalse()
    expect(R.classVenomDeferred("aconite", { now = 50, wasted = { aconite = R.WASTE_ROUNDS - 1 } }, affOf)).toBeFalse()
    local d, why, untilT = R.classVenomDeferred("aconite", { now = 50, wasted = { aconite = R.WASTE_ROUNDS } }, affOf)
    expect(d).toBeTrue()
    expect(untilT).toBe(50 + R.DEFER_SECONDS)
    expect(has(why, "stall: aconite (stupidity)")).toBeTrue()
  end)
  it("the deferral has an end: inside it deferred, after it not", function()
    expect((R.classVenomDeferred("aconite", { now = 55, wasted = {}, deferUntil = 60 }, affOf))).toBeTrue()
    expect(R.classVenomDeferred("aconite", { now = 60, wasted = {}, deferUntil = 60 }, affOf)).toBeFalse()
  end)
  it("the opponent model's unused class cure defers it, and the reason names the source and confidence", function()
    local opp = { source = "MODEL", conf = 0.7, unusedBlock = function(aff) return aff == "stupidity", "Salt" end }
    local d, why = R.classVenomDeferred("aconite", { now = 1, wasted = {}, opp = opp }, affOf)
    expect(d).toBeTrue()
    expect(has(why, "source MODEL conf 0.70: he never used Salt")).toBeTrue()
    opp.source = "DEFAULT"
    expect(R.classVenomDeferred("aconite", { now = 1, wasted = {}, opp = opp }, affOf)).toBeFalse()
  end)
  it("venomOrder: the class venom leads; deferred it takes only its own slot at the end; kelp first puts curare before it", function()
    local function o(cv, pieces, opt) return table.concat(R.venomOrder(cv, pieces, opt), " ") end
    expect(o("aconite", { "kalmia", "vernalius" }, {})).toBe("aconite kalmia vernalius")
    expect(o("aconite", { "kalmia", "vernalius" }, { deferred = true })).toBe("kalmia vernalius aconite")
    expect(o(nil, { "kalmia" }, { deferred = true })).toBe("kalmia")
    -- Review 2026-12-17, HIGH 5: kelp first with paralysis missing: pieces, curare, then the class venom.
    expect(o("aconite", { "kalmia", "vernalius" }, { kelpFirst = true, curareMissing = true }))
      .toBe("kalmia vernalius curare aconite")
    -- Paralysis held: kelp first means nothing, the class venom leads again.
    expect(o("aconite", { "kalmia" }, { kelpFirst = true, curareMissing = false })).toBe("aconite kalmia")
    -- Medium: the class venom IS a kelp piece (Druid, Sentinel: kalmia): deferred, the asthma piece keeps its place.
    expect(o("kalmia", { "kalmia", "vernalius" }, { deferred = true })).toBe("kalmia vernalius kalmia")
  end)
  it("countWaste: +1 for a venom whose affliction is gone, 0 when held, others keep their count", function()
    local held = { paralysis = true }
    local w = R.countWaste({ xentio = 2 }, { "curare", "aconite" }, function(a) return held[a] end, affOf)
    expect(w.curare).toBe(0); expect(w.aconite).toBe(1); expect(w.xentio).toBe(2)
    w = R.countWaste(w, nil, function() return false end, affOf)
    expect(w.aconite).toBe(1)
  end)
  it("his eat clock under our DSTAB makes a lock round count FAST_CURER times, and the line says so", function()
    local v = { held = {}, outdoors = true }
    expect(R.lockRound(v)).toBe(R.LOCK_ROUND)
    v.eatClock = R.ROUND + 0.1
    expect(R.lockRound(v)).toBe(R.LOCK_ROUND)
    v.eatClock = R.ROUND - 0.3
    expect(R.lockRound(v)).toBe(R.LOCK_ROUND * R.FAST_CURER)
    local _, lock, _, line = R.closest(v)
    expect(lock).toBe(4 * R.LOCK_ROUND * R.FAST_CURER + R.EXECUTE_AFTER)
    expect(has(line, "his eat clock 1.33 s is under our DSTAB")).toBeTrue()
  end)
  it("the darkshade kill time: the setting when set (ach-11), else the darkshade clock of the room", function()
    serpent.config.darkshadeKill = nil
    expect(R.darkKill({ held = {}, outdoors = true })).toBe(60)
    expect(R.darkKill({ held = {}, outdoors = false, lightwall = true })).toBe(22)
    serpent.config.darkshadeKill = 30
    expect(R.darkKill({ held = {}, outdoors = true })).toBe(30)
    serpent.config.darkshadeKill = nil
  end)
end)

describe("the stall on the class venom, whole rounds (real serpent/002)", function()
  it("ships with curare always first: the kelp-first rule is off until `srroutes curare model` (the maintainer lost a fight to kalmia+xentio rounds, 2026-12-17)", function()
    expect(shippedCurareByModel).toBe(false)
  end)
  it("an Alchemist that cures stupidity each round: aconite waits after 3 wasted DSTABs, kalmia takes its slot", function()
    world(IN)
    local r = stalledRounds(4)
    for i = 1, 3 do expect(has(r[i], "dstab Agathon curare aconite")).toBeTrue() end
    expect(has(r[4], "dstab Agathon curare kalmia")).toBeTrue()
    expect(echoed("aconite goes behind the kelp pieces (it stalls")).toBeTrue()
  end)
  it("the decision log's venom reason names the stall", function()
    world(IN)
    stalledRounds(3)
    local seen = {}
    ataxiaWhy = { live = function() return true end, skip = function() end, hold = function() end,
                  state = function() return nil end,
                  pick = function(name, fmt, ...) seen[#seen + 1] = name .. ": " .. string.format(fmt, ...) end }
    round()
    ataxiaWhy = nil
    local all = table.concat(seen, "\n")
    expect(has(all, "dstab: ")).toBeTrue()
    expect(has(all, "adaptive: stall: aconite (stupidity) was cured before our next round")).toBeTrue()
  end)
  it("a venom that never landed (a shield, rebounding, a parry, a miss, still queued) is no waste: aconite stays", function()
    world(IN)
    local r = stalledRounds(5, false)
    expect(has(r[5], "dstab Agathon curare aconite")).toBeTrue()
    expect(serpent.state.adapt.wasted.aconite).toBeNil()
  end)
  it("a venom blocked by rebounding after the DSTAB is NOT counted as wasted (ataxia_landed, blocked-hits 2026-12-18)", function()
    world(IN)
    local out = {}
    for i = 1, 5 do
      out[i] = round()
      local v1, v2 = out[i]:match("dstab %a+ (%a+) (%a+)")
      for _, v in ipairs({ v1, v2 }) do
        if VAFF[v] then
          tarAffed(VAFF[v])
          -- the rebound takes the give back: no landing, a block on the record (as ataxia_blockedSince reads it)
          ataxiaTemp.gaveAt = ataxiaTemp.gaveAt or {}
          ataxiaTemp.gaveAt.agathon = {}
          ataxiaTemp.blocks = { agathon = { { kind = "rebounding", at = clock + 0.1 } } }
          affLastConfirmedV3[VAFF[v]] = clock + 0.1
          erAff(VAFF[v])
        end
      end
      clock = clock + 1.7
    end
    expect(has(out[5], "dstab Agathon curare aconite")).toBeTrue()
    expect(next(serpent.state.adapt.wasted) == nil).toBeTrue()
  end)
  it("a group press's DSTAB is not kept for the waste count", function()
    world(IN)
    round()
    serpent.state.adapt.last = nil
    serpent.state.groupPress = true
    serp_sendAttack("dstab Agathon curare aconite", "")
    expect(serpent.state.adapt.last).toBeNil()
    serpent.state.groupPress = false
    serp_sendAttack("dstab Agathon curare aconite", "")
    expect(serpent.state.adapt.last[2]).toBe("aconite")
  end)
  it("a held key: rounds that never leave (no serial rise) count nothing, aconite stays", function()
    world(IN)
    bumps = false
    local r = stalledRounds(5)
    expect(has(r[5], "dstab Agathon curare aconite")).toBeTrue()
    expect(next(serpent.state.adapt.wasted) == nil).toBeTrue()
  end)
  it("the deferral ends after DEFER_SECONDS: aconite comes back, and the echo says so once", function()
    world(IN)
    stalledRounds(4)
    clock = clock + R.DEFER_SECONDS + 0.1
    local r = round()
    expect(has(r, "dstab Agathon curare aconite")).toBeTrue()
    expect(echoed("aconite is back in the venom order")).toBeTrue()
  end)
  it("a held stupidity is no waste: the count stays at 0", function()
    world(IN)
    for _ = 1, 4 do
      round()
      tarAffed("stupidity")
      clock = clock + 1.7
    end
    expect(serpent.state.adapt.wasted.aconite).toBe(0)
  end)
  it("a new target starts at zero", function()
    world(IN)
    stalledRounds(3)
    target = "Claes"
    local r = round()
    expect(has(r, "dstab Claes curare aconite")).toBeTrue()
  end)
  it("srroutes adapt off: the class venom keeps its place", function()
    world(IN)
    serpent.config.adaptive = false
    local r = stalledRounds(5)
    expect(has(r[5], "dstab Agathon curare aconite")).toBeTrue()
  end)
  it("a group press is not adapted (the group lock engine picks)", function()
    world(IN)
    serpent.state.groupPress = true
    serpent.adaptRound()
    expect(serpent.state.adapt).toBeNil()
  end)
end)

describe("the class venom table against the class cures (fix round 2026-12-17)", function()
  it("a Psion gets no aconite: EXPUNGE is blocked by confusion, not stupidity (kb/afflictions/class-cures.md)", function()
    world(IN); cls = "psion"
    local r = round()
    expect(has(r, "aconite")).toBeFalse()
    expect(has(r, "dstab Agathon curare kalmia")).toBeTrue()
  end)
  it("an Alchemist keeps aconite: SALT is blocked by stupidity", function()
    world(IN); cls = "alchemist"
    expect(has(round(), "dstab Agathon curare aconite")).toBeTrue()
  end)
end)

describe("the opponent model's habit, whole rounds", function()
  local function opp(unused)
    ataxiaOpponent = {
      confident = function() return true, 0.75, "9 votes" end,
      habit = function(name, what) if name == "Agathon" and what == "unused:Salt" then return unused end end,
      clock = function() return nil end,
    }
  end
  it("he never used Salt in 30 s of chances: aconite goes behind kalmia from the first round", function()
    world(IN)
    opp(1)
    local r = round()
    expect(has(r, "dstab Agathon curare kalmia")).toBeTrue()
    expect(echoed("the opponent model: his class cure is unused")).toBeTrue()
  end)
  it("a model that is not confident is DEFAULT: Salt unused changes nothing and no reason says MODEL", function()
    world(IN)
    opp(1)
    ataxiaOpponent.confident = function() return false, 0.3, "2.0 votes, 6 needed" end
    local seen = {}
    ataxiaWhy = { live = function() return true end, skip = function() end, hold = function() end,
                  state = function() return nil end,
                  pick = function(name, fmt, ...) seen[#seen + 1] = string.format(fmt, ...) end }
    local r = round()
    ataxiaWhy = nil
    expect(has(r, "dstab Agathon curare aconite")).toBeTrue()
    expect(has(table.concat(seen, "\n"), "MODEL")).toBeFalse()
  end)
  it("Salt used (0) or not known (nil): today's order", function()
    world(IN); opp(0)
    expect(has(round(), "dstab Agathon curare aconite")).toBeTrue()
    world(IN); opp(nil)
    expect(has(round(), "dstab Agathon curare aconite")).toBeTrue()
  end)
  it("classCureUnused reads the REAL class cure table: Salt is the Alchemist's, blocked by stupidity", function()
    world(IN); opp(1)
    local u, name = serpent.classCureUnused("Agathon", "stupidity")
    expect(u).toBeTrue(); expect(name).toBe("Salt")
    expect(serpent.classCureUnused("Agathon", "asthma")).toBeNil()
    cls = "monk"
    expect(serpent.classCureUnused("Agathon", "stupidity")).toBeNil()
  end)
  it("curare leaves the first slot only while the model is confident he cures paralysis before asthma (the maintainer, 2026-12-17)", function()
    local function model(sure, ranks)
      ataxiaOpponent = {
        confident = function() return sure, 0.8, "9 votes" end,
        rank = function(_, aff) return ranks[aff], 0.8, sure and "MODEL" or "DEFAULT" end,
        habit = function() return nil end, clock = function() return nil end,
      }
    end
    world(IN); cls = "blademaster"
    model(true, { paralysis = 2, asthma = 9 })
    local seen = {}
    ataxiaWhy = { live = function() return true end, skip = function() end, hold = function() end,
                  state = function() return nil end,
                  pick = function(name, fmt, ...) seen[#seen + 1] = string.format(fmt, ...) end }
    local r = round()
    ataxiaWhy = nil
    -- Pair across herbs (the maintainer, 2026-12-17): the kelp piece leads, curare goes beside it, not a second kelp piece.
    expect(has(r, "dstab Agathon kalmia curare")).toBeTrue()
    expect(has(table.concat(seen, "\n"), "source MODEL conf 0.80: he cures paralysis before asthma -> kelp first")).toBeTrue()
    expect(echoed("kelp before curare")).toBeTrue()
    -- Not confident: curare first (his rule of 2026-11-08).
    world(IN); cls = "blademaster"
    model(false, { paralysis = 2, asthma = 9 })
    expect(has(round(), "dstab Agathon curare kalmia")).toBeTrue()
    -- Confident, and he cures asthma first: curare first (the piece he cures last goes first).
    world(IN); cls = "blademaster"
    model(true, { paralysis = 9, asthma = 2 })
    expect(has(round(), "dstab Agathon curare kalmia")).toBeTrue()
    -- `srroutes curare first`: curare first even when the model says kelp.
    world(IN); cls = "blademaster"
    model(true, { paralysis = 2, asthma = 9 })
    serpent.config.curareByModel = false
    expect(has(round(), "dstab Agathon curare kalmia")).toBeTrue()
    serpent.config.curareByModel = true
  end)
  it("kelp first: curare, then the class venom (review 2026-12-17, HIGH 5), never the class venom first", function()
    local function model(ranks)
      ataxiaOpponent = {
        confident = function() return true, 0.8, "9 votes" end,
        rank = function(_, aff) return ranks[aff], 0.8, "MODEL" end,
        habit = function() return nil end, clock = function() return nil end,
      }
    end
    -- An Alchemist, kelp first: the kelp pieces lead (the class venom went first before this fix: "aconite kalmia"), and
    -- curare goes beside it (pair across herbs, 2026-12-17: not "kalmia vernalius", one kelp eat's coin toss).
    world(IN); cls = "alchemist"
    model({ paralysis = 2, asthma = 9 })
    local r = round()
    expect(has(r, "dstab Agathon kalmia curare")).toBeTrue()
    -- Weariness held: the asthma piece, then curare; the class venom is behind curare.
    world(IN); cls = "alchemist"
    model({ paralysis = 2, asthma = 9 })
    tarAffed("weariness")
    r = round()
    expect(has(r, "dstab Agathon kalmia curare")).toBeTrue()
    expect(has(r, "aconite")).toBeFalse()
    -- Apostate (voyria): no paralysis, kelp first: round 1 is not "voyria kalmia".
    world(IN); cls = "apostate"
    model({ paralysis = 2, asthma = 9 })
    r = round()
    expect(has(r, "dstab Agathon kalmia curare")).toBeTrue()
    expect(has(r, "voyria")).toBeFalse()
  end)
  it("a deferred class venom that is kalmia (Druid) defers its own slot only: the asthma piece still goes (review MEDIUM)", function()
    world(IN); cls = "druid"
    VAFF.kalmia = "asthma"
    local r = stalledRounds(4)
    expect(has(r[1], "dstab Agathon curare kalmia")).toBeTrue()
    expect(has(r[4], "dstab Agathon curare kalmia")).toBeTrue()
    expect(echoed("kalmia goes behind the kelp pieces")).toBeTrue()
  end)
  it("`srroutes adapt off` leaves the curare model on, and `curare first` leaves the class venom's deferral on (review MEDIUM)", function()
    local function model()
      ataxiaOpponent = {
        confident = function() return true, 0.8, "9 votes" end,
        rank = function(_, aff) return ({ paralysis = 2, asthma = 9 })[aff], 0.8, "MODEL" end,
        habit = function() return nil end, clock = function() return nil end,
      }
    end
    world(IN); cls = "blademaster"; model()
    serpent.config.adaptive = false
    expect(has(round(), "dstab Agathon kalmia curare")).toBeTrue()
    world(IN); cls = "alchemist"
    serpent.config.curareByModel = false
    local r = stalledRounds(4)
    expect(has(r[4], "dstab Agathon curare kalmia")).toBeTrue()
    serpent.config.curareByModel = true
  end)
  it("the state is per target through a round with the class venom off (A, B, A)", function()
    world(IN); cls = "alchemist"
    stalledRounds(3)
    expect(serpent.state.adapt.wasted.aconite).toBe(2)
    serpent.config.adaptive = false
    target = "Claes"
    serpent.adaptRound()
    expect(serpent.state.adapt == nil or serpent.state.adapt.tgt == "Claes").toBeTrue()
    serpent.config.adaptive = true
    target = "Agathon"
    serpent.adaptRound()
    expect(serpent.state.adapt.wasted.aconite or 0).toBe(0)
  end)
  it("a failing model read gives its reason (no silent return)", function()
    world(IN); cls = "alchemist"
    ataxiaOpponent = { confident = function() return true, 0.8, "x" end, rank = function() return nil end,
      habit = function() error("boom") end, clock = function() return nil end }
    local skips = {}
    ataxiaWhy = { live = function() return true end, skip = function(name, fmt, ...) skips[#skips + 1] = name .. ": " .. string.format(fmt, ...) end,
                  hold = function() end, state = function() return nil end, pick = function() end }
    round()
    ataxiaWhy = nil
    expect(has(table.concat(skips, "\n"), "habit read failed")).toBeTrue()
  end)
  -- PAIR ACROSS HERBS (the maintainer, 2026-12-17; serpent/002 pickVenom; the rule: affliction_tracking_core/007). He lost
  -- to rounds of `dstab kalmia xentio`: "asthma and clumsiness, they eat kelp, 50/50 to move onto the next logic... you
  -- should hit with paralysis and clumsiness and you KNOW they will eat paralysis." Break-back of each: `srroutes pair off`.
  it("pair across herbs: the lost round, kelp first, is xentio + curare, not xentio + kalmia", function()
    local function model()
      ataxiaOpponent = {
        confident = function() return true, 0.8, "9 votes" end,
        rank = function(_, aff) return ({ paralysis = 2, asthma = 9 })[aff], 0.8, "MODEL" end,
        habit = function() return nil end, clock = function() return nil end,
      }
    end
    world(IN); cls = "runewarden"; model()
    ataxia_wantClumsiness = function() return true end
    expect(has(round(), "dstab Agathon xentio curare")).toBeTrue()
    world(IN); cls = "runewarden"; model()
    ataxia_wantClumsiness = function() return true end
    serpent.config.pairHerbs = false
    expect(has(round(), "dstab Agathon xentio kalmia")).toBeTrue()
    serpent.config.pairHerbs = true
  end)
  it("pair across herbs: paralysis held: the stack around asthma (default) or the kelp stack before it (strict)", function()
    world(IN); cls = "occultist"
    ataxia_wantClumsiness = function() return true end
    tarAffed("paralysis")
    expect(has(round(), "dstab Agathon xentio kalmia")).toBeTrue()
    serpent.config.pairHerbs = "strict"
    serpent.state.attackInFlight = false
    expect(has(round(), "dstab Agathon xentio vernalius")).toBeTrue()
    serpent.config.pairHerbs = true
  end)
  it("pair across herbs: outdoors darkshade goes beside asthma where the old pick refreshed curare (\"at least it is useful to us\")", function()
    -- A Magi (no clumsiness, no class venom) with paralysis and weariness held: the round is kalmia and one more.
    local function board(details)
      world(details); cls = "magi"
      tarAffed("paralysis"); tarAffed("weariness")
    end
    board({ "the open air" })
    expect(has(round(), "dstab Agathon kalmia darkshade")).toBeTrue()
    -- Indoors darkshade has no clock (ataxia/023): the old pick.
    board(IN)
    expect(has(round(), "dstab Agathon kalmia curare")).toBeTrue()
    -- Break-back: the rule off, outdoors too.
    board({ "the open air" })
    serpent.config.pairHerbs = false
    expect(has(round(), "dstab Agathon kalmia curare")).toBeTrue()
    serpent.config.pairHerbs = true
  end)
  it("pair across herbs: the kalmia flay's ONE venom is not a DSTAB's second (review finding 4): slike, not darkshade", function()
    world({ "the open air" }); cls = "magi"; Shielded = true
    tarAffed("paralysis"); tarAffed("clumsiness"); tarAffed("weariness")
    local r = round()
    expect(has(r, "flay Agathon shield slike")).toBeTrue()
  end)
  it("pair across herbs, a FITNESS class (the REAL ataxia/012 list): asthma keeps weariness beside it, not a gecko (finding 2)", function()
    local env = setmetatable({}, { __index = _G })
    local chunk = assert(loadfile("src_new/scripts/levi_ataxia/levi/ataxia/ataxia/012_Group_Lock_Engine.lua"))
    setfenv(chunk, env)
    chunk()
    local FIT = env.ataxiaGroupLock.FITNESS
    -- Paralysis up; asthma and clumsiness at 0.5 after one kelp eat: kalmia leads, vernalius and gecko are candidates.
    local function board(c)
      world(IN); cls = c
      tarAffed("paralysis"); tarAffed("asthma"); tarAffed("clumsiness")
      onHerbCureV3("kelp")
    end
    local saved = ataxiaGroupLock
    ataxiaGroupLock = { FITNESS = FIT }
    board("blademaster")
    local fit = round()
    board("tekura")
    local spec = round()
    serpent.config.pairHerbs = "strict"
    board("magi")
    local other = round()
    serpent.config.pairHerbs = true
    ataxiaGroupLock = saved
    expect(has(fit, "dstab Agathon kalmia vernalius")).toBeTrue()
    expect(has(spec, "dstab Agathon kalmia vernalius") or has(spec, "dstab Agathon vernalius kalmia")).toBeTrue()
    -- No FITNESS, strict: asthma + weariness is the coin toss, so the slickness (he eats bloodroot first) goes beside it.
    expect(has(other, "dstab Agathon kalmia gecko")).toBeTrue()
  end)
  it("pair across herbs: the decision log names the replacement where only a coin toss was left (review finding 5)", function()
    world(IN); cls = "magi"
    tarAffed("paralysis"); tarAffed("weariness")
    local seen = {}
    ataxiaWhy = { live = function() return true end, skip = function() end, hold = function() end,
                  state = function() return nil end,
                  pick = function(name, fmt, ...) seen[#seen + 1] = string.format(fmt, ...) end }
    local r = round()
    ataxiaWhy = nil
    expect(has(r, "dstab Agathon kalmia curare")).toBeTrue()
    expect(has(table.concat(seen, "\n"), "pair across herbs: curare beside kalmia: no other piece the pair rule allows")).toBeTrue()
  end)
  it("pair across herbs: the stack opens only on paralysis at the lock's bar (0.70), not on a coin-toss 0.5 (re-review, New 1)", function()
    -- A bloodroot eat over paralysis and slickness leaves each at 0.5: haveAff (0.30) still says paralysis.
    world(IN); cls = "occultist"
    ataxia_wantClumsiness = function() return true end
    tarAffed("paralysis"); tarAffed("slickness")
    onHerbCureV3("bloodroot")
    expect(haveAff("paralysis")).toBeTrue()
    expect(getAffProbabilityV3("paralysis") < 0.7).toBeTrue()
    expect(has(round(), "dstab Agathon xentio vernalius")).toBeTrue()
    -- Paralysis certain: the stack around asthma may open.
    world(IN); cls = "occultist"
    ataxia_wantClumsiness = function() return true end
    tarAffed("paralysis")
    expect(getAffProbabilityV3("paralysis") >= 0.7).toBeTrue()
    expect(has(round(), "dstab Agathon xentio kalmia")).toBeTrue()
  end)
  it("the live view carries his eat clock", function()
    world(IN)
    ataxiaOpponent = { clock = function(name, ch) if name == "Agathon" and ch == "eat" then return 1.2 end end }
    expect(R.liveView(100).eatClock).toBe(1.2)
    ataxiaOpponent = nil
    expect(R.liveView(100).eatClock).toBeNil()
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
