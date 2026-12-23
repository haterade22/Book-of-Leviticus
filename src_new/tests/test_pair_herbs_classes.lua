--- test_pair_herbs_classes.lua -- PAIR ACROSS HERBS in the classes past the Serpent and the Apostate (2026-12-18): the shared
--- question ataxia_pairRound / ataxia_pairOpts (affliction_tracking_core/007) and the four slots that ask it: the Shaman's jinx
--- partner (shaman/028), the Pariah's sting (pariah/001), the Depthswalker's venom (depthswalker/015) and the Psion's preparation
--- (psion/001). The REAL files run on boards of V3 probabilities. The boards come from the census of 2026-12-18
--- (kb/mechanics/foundations.md, "Pair across herbs"): each gave a lock piece beside another affliction of its herb. Every case
--- names its break-back; each was reverted alone once and seen to fail. The classes where the rule lost kills in the
--- simulators (Bard, Dragon, Shikudo, Runewarden, Infernal, Alchemist) do not ask it. Globals are restored at the end.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableContains = table.contains

local fileOk, fileErr = pcall(function()
local LEVI = "src_new/scripts/levi_ataxia/levi/"
local P, CLS, BLOCK, skips = {}, "Runewarden", "weariness", {}

local function board(probs, cls, blocker)
  P, CLS, BLOCK, skips = probs, cls or "Priest", blocker or "voyria", {}
  ataxiaTemp = {}
  for k in pairs(tAffs) do tAffs[k] = nil end
  for k, v in pairs(P) do if v >= 0.3 then tAffs[k] = true end end
end

ataxiaWhy, ataxiaOpponent = nil, nil
tAffs, tBals, ataxiaTemp = {}, {}, {}
ataxia = { settings = { separator = "::" }, afflictions = {}, vitals = {}, defences = {}, playersHere = { "Bob" } }
gmcp = { Room = { Info = { num = 1, details = { "indoors" } } }, Char = { Status = {}, Vitals = { bal = "1", eq = "1" } } }
target = "Bob"
registerAnonymousEventHandler = function() return 1 end
killAnonymousEventHandler = function() end
tempTimer, tempAlias, killAlias, killTimer = function() return 1 end, function() return 1 end, function() end, function() end
table.contains = function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
getEpoch = function() return 1000 end
send = function() end
cecho, decho, ataxiaEcho, leviEcho = function() end, function() end, function() end, function() end
combatQueue = function() return "" end
ataxia_selfArmsOut = function() return false end
depthswalkerQueue = function() return "" end
haveWord = function() return false end
haveshadow = false
lb = { Bob = { hits = { head = 0 } } }
pariah, psion, depthswalker, shamanOffense, ataxiaGroupLock = nil, nil, nil, nil, nil
for _, f in ipairs({ "ataxia/ataxia/001_Default_Curing_Prios.lua", "ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua",
  "ataxia/ataxia/012_Group_Lock_Engine.lua", "ataxia/ataxia/013_Opponent_Data.lua", "ataxia/ataxia/007_Pariah_things.lua",
  "levi_scripts/shaman/028_Shaman_Offense.lua", "levi_scripts/pariah/001_Pariah_Logic.lua",
  "levi_scripts/depthswalker/015_CC_Depthswalker.lua", "levi_scripts/psion/001_Levi_Psion_Logic.lua" }) do dofile(LEVI .. f) end
-- The board, after the files that define the live readers.
affConfigV3 = { enabled = true }
getAffProbabilityV3 = function(a) return P[a] or 0 end
haveAff = function(a) return (P[a] or 0) >= 0.3 end
haveAffV3 = haveAff
ataxia_targetClass = function() return CLS:lower() end
ataxiaNDB_getClass = function() return CLS end
getLockingAffliction = function(kind)
  if kind == "name" then return BLOCK end
  return ({ voyria = "plague", stupidity = "stupid", recklessness = "reckless", paralysis = "paralyse" })[BLOCK] or BLOCK
end
checkAffList = function(list, n) local c = 0 for _, a in ipairs(list) do if haveAff(a) then c = c + 1 end end return c >= n end

local function logOn()
  ataxiaWhy = { live = function() return true end, state = function() return { stack = { "pvp" }, frames = { pvp = {} } } end,
    on = function() return true end, skip = function(name, fmt, ...) skips[#skips + 1] = name .. " | " .. string.format(fmt, ...) end,
    pick = function() end, hold = function() end, open = function() end }
end

describe("pair across herbs: the shared question (007 ataxia_pairOpts, ataxia_pairRound)", function()
  -- Break-back: ataxia_PAIR_PARA_HELD = 0.3 (haveAff's guess): the 0.5 case reads paralysis as held.
  it("paralysis counts as held at the lock's bar of 0.70, not at 0.50", function()
    board({ paralysis = 0.5 }); expect(ataxia_pairOpts("clumsiness").paraHeld).toBeFalse()
    board({ paralysis = 0.7 }); expect(ataxia_pairOpts("clumsiness").paraHeld).toBeTrue()
  end)

  it("reads FITNESS by class (a Monk spec too) and the class blocker", function()
    board({}, "Shikudo", "weariness")
    local o = ataxia_pairOpts("weariness")
    expect(o.fitness).toBeTrue(); expect(o.useful.weariness).toBeTrue()
    board({}, "Priest", "voyria"); expect(ataxia_pairOpts("weariness").fitness).toBeFalse()
    expect((ataxia_pairRound("t", "weariness", { "asthma", "darkshade" }))).toBe("darkshade")
    board({}, "Shikudo", "weariness"); expect((ataxia_pairRound("t", "weariness", { "asthma", "darkshade" }))).toBe("asthma")
  end)

  -- Break-back: drop the W.skip call in ataxia_pairRound: both changes go out with no word in the log.
  it("a replacement and a coin toss that is left are both in the decision log; a kept pick is silent", function()
    board({}); logOn()
    expect((ataxia_pairRound("Shaman jinx", "clumsiness", { "asthma", "impatience" }))).toBe("impatience")
    expect(skips[1]).toBe("pair across herbs | Shaman jinx: impatience beside clumsiness (soak), not asthma: they share a herb")
    local pick, kind = ataxia_pairRound("Shaman jinx", "clumsiness", { "asthma" })
    expect(pick).toBe("asthma"); expect(kind).toBe("coin")
    expect(skips[2]).toBe("pair across herbs | Shaman jinx: no piece the pair rule allows: asthma beside clumsiness stays one eat's coin toss")
    ataxia_pairRound("Shaman jinx", "clumsiness", { "impatience" })
    expect(#skips).toBe(2)
    ataxiaWhy = nil
  end)

  it("a fault in the log never changes the pick", function()
    board({})
    ataxiaWhy = { live = function() return true end, state = function() error("boom") end, skip = function() end }
    expect((ataxia_pairRound("t", "clumsiness", { "asthma", "impatience" }))).toBe("impatience")
    ataxiaWhy = nil
  end)
end)

describe("pair across herbs: the Shaman's jinx partner (shaman/028 pairPartner)", function()
  local function jinx(mode, relapse)
    ataxiaTemp.canJinx = true
    shamanOffense.state.mode, shamanOffense.state.relapseTarget = mode, relapse
    ataxiaTemp.relapse = relapse ~= nil   -- the game said that it took (trigger shaman/009)
    local f = ({ lock = "selectLockCurses", bleed = "selectBleedCurses", damage = "selectGroupCurses" })[mode]
    local a, b = shamanOffense[f]()
    return tostring(a) .. "+" .. tostring(b)
  end
  -- Break-back (each selector's own pairPartner line removed): lock and bleed give impatience+stupid, damage the same.
  it("lock: impatience with paralysis on its way back is not paired with stupidity (goldenseal)", function()
    board({}); expect(jinx("lock", "paralysis")).toBe("impatience+asthma")
    board({ impatience = 1 }); expect(jinx("lock", "paralysis")).toBe("asthma+stupid")
  end)
  it("bleed: the same", function()
    board({}); expect(jinx("bleed", "paralysis")).toBe("impatience+asthma")
  end)
  it("damage (GROUP_PRIORITY): paralysis beside impatience, never stupidity", function()
    board({}); expect(jinx("damage", nil)).toBe("impatience+paralyse")
  end)
  -- Break-back: `and shamanOffense.state.relapseTarget ~= "paralysis"` back in pairPartner: impatience+asthma.
  it("a relapse target left over from lock or bleed does not take paralysis from the group round", function()
    board({}); expect(jinx("damage", "paralysis")).toBe("impatience+paralyse")
  end)
  it("with paralysis held the stack around the lock piece stays (the kelp stack he asked for)", function()
    board({ paralysis = 1, impatience = 1 }); expect(jinx("lock", nil)).toBe("asthma+clumsy")
  end)
  it("a curse that waits for its gate is no replacement: no anorexia before slickness, no manaleech before asthma", function()
    board({ paralysis = 1, asthma = 0, impatience = 0.5 })
    P.paralysis = 0.5
    local got = jinx("lock", nil)
    expect(got:find("anorexia", 1, true)).toBeNil(); expect(got:find("manaleech", 1, true)).toBeNil()
  end)
  it("PAIR_HERBS off gives the old partner", function()
    board({}); shamanOffense.PAIR_HERBS = false
    expect(jinx("lock", "paralysis")).toBe("impatience+stupid")
    shamanOffense.PAIR_HERBS = true
  end)
end)

describe("pair across herbs: the Pariah's sting beside its trace (pariah/001 pairPlague)", function()
  local function moment(last)
    pariah.config.sand, pariah.state.bladePrepared = false, true
    local S = pariah.session()
    S.ensorcell, S.last, S.lastAt, S.links = { at = 0, ran = true }, last, 999, 2
    S.exposed, S.exposedAt, S.burrowed = true, 999, true
    local d = pariah.decide()
    return tostring(d.eq) .. " / " .. tostring(d.trace), d.reason
  end
  -- Break-back: the pairPlague block in pariah.decide removed: "swarm sting rebbies Bob / trace jackal Bob".
  it("no rebbies (kelp) beside JACKAL's asthma while paralysis is missing: the next plague, and the reason", function()
    board({ haemophilia = 1 }, "Priest")
    local got, why = moment("bear")
    expect(got).toBe("swarm sting pyramides Bob / trace jackal Bob")
    expect(why:find("pair across herbs: ", 1, true)).toBe(1)
  end)
  it("with paralysis held rebbies goes beside the asthma (the stack)", function()
    board({ haemophilia = 1, paralysis = 1, pyramides = 1 }, "Priest")
    expect((moment("bear"))).toBe("swarm sting rebbies Bob / trace jackal Bob")
  end)
  -- Break-back: serpent = "paralysis" in TRACE_AFF: the pyramides are taken away from the paralysis that covers them.
  it("pyramides beside SERPENT's paralysis stays: bloodroot cures it only after paralysis (AB 2880)", function()
    board({ haemophilia = 1, asthma = 1, rebbies = 1 }, "Priest") -- mycalium is missing too, so the rule could swap
    expect((moment("jackal"))).toBe("swarm sting pyramides Bob / trace serpent Bob")
  end)
  it("pariah.config.pairHerbs = false gives the old plague", function()
    board({ haemophilia = 1 }, "Priest"); pariah.config.pairHerbs = false
    expect((moment("bear"))).toBe("swarm sting rebbies Bob / trace jackal Bob")
    pariah.config.pairHerbs = nil
  end)
end)

describe("pair across herbs: the Depthswalker's venom beside its instill rung (depthswalker/015 selectVenom)", function()
  local function venom(instill, mode)
    depthswalker.state.mode, depthswalker.selections.instill = mode or "lock", instill
    return depthswalker.selectVenom()
  end
  -- Break-back: selectVenom returning baseVenom(): kalmia beside the clumsiness rung.
  it("paralysis at 0.5: degeneration's clumsiness takes curare, not kalmia", function()
    board({ paralysis = 0.5 }); expect(venom("degeneration")).toBe("curare")
    board({ paralysis = 0.5 }); expect(venom("leach")).toBe("curare") -- parasite is kelp too
  end)
  it("paralysis held at 1: kalmia stays (the stack around asthma)", function()
    board({ paralysis = 1 }); expect(venom("degeneration")).toBe("kalmia")
  end)
  -- An invariant over every board, not a break-back: no rung of these two ladders shares a herb with a lock piece a venom
  -- gives, so the rule never reaches its curare there. Break-back: put "asthma" into the depression ladder's goldenseal
  -- place (INSTILL_STACKS.depression[1] = "clumsiness"): curare comes out.
  it("curare never goes on a depression or madness blade, on every board (record 2384)", function()
    local L = { "asthma", "slickness", "anorexia", "nausea", "stupidity", "depression", "hypochondria", "shadowmadness" }
    local bad = 0
    for _, ins in ipairs({ "depression", "madness" }) do
      for m = 0, 2 ^ #L - 1 do
        local p, x = { paralysis = 0.5 }, m
        for i = 1, #L do if x % 2 == 1 then p[L[i]] = 1 end x = math.floor(x / 2) end
        board(p)
        if venom(ins) == "curare" then bad = bad + 1 end
      end
    end
    expect(bad).toBe(0)
  end)
  -- Break-back: the BLADE_AFF[venom] == rung line removed: kalmia or curare comes out in place of euphorbia.
  it("euphorbia beside the nausea rung stays: the same affliction twice is no pair", function()
    board({ paralysis = 0.5, depression = 1 }); expect(venom("depression")).toBe("euphorbia")
    board({ paralysis = 1, depression = 1 }); expect(venom("depression")).toBe("euphorbia")
  end)
  it("depression and madness blades: the venom is the mode's own on every board, rule on or off", function()
    local L = { "asthma", "slickness", "anorexia", "nausea", "stupidity", "depression", "hypochondria", "shadowmadness", "weariness" }
    local diff = 0
    for _, mode in ipairs({ "lock", "dictate", "madpression", "damage" }) do
      for _, ins in ipairs({ "depression", "madness" }) do
        for m = 0, 2 ^ #L - 1 do
          local p, x = { paralysis = 0.5 }, m
          for i = 1, #L do if x % 2 == 1 then p[L[i]] = 1 end x = math.floor(x / 2) end
          board(p)
          local on = venom(ins, mode)
          if on ~= depthswalker.baseVenom() then diff = diff + 1 end
        end
      end
    end
    expect(diff).toBe(0)
  end)
  -- Break-back: xentio (clumsiness) back for a missing weariness, in either place: the weariness never lands.
  it("a missing weariness takes vernalius, never xentio: as the class blocker of a truelocked target and in the kelp stack", function()
    depthswalker.config.pairHerbs = false
    local oldGet = getLockingAffliction
    local held = { paralysis = 1, asthma = 1, slickness = 1, anorexia = 1, impatience = 1, nausea = 1, clumsiness = 1, recklessness = 1 }
    board(held, "Serpent", "weariness")
    getLockingAffliction = function() return "weariness" end
    local lock = venom("depression", "lock")
    board(held, "Serpent", "weariness")
    local stack = venom("leach", "dictate")   -- selectVenomSecondary: not a depression or madness blade
    getLockingAffliction = oldGet; depthswalker.config.pairHerbs = nil
    expect(lock).toBe("vernalius"); expect(stack).toBe("vernalius")
  end)
  it("depthswalker.config.pairHerbs = false gives the mode's own venom", function()
    depthswalker.config.pairHerbs = false
    board({ paralysis = 0.5 }); expect(venom("degeneration")).toBe("kalmia")
    depthswalker.config.pairHerbs = nil
  end)
end)

describe("pair across herbs: the Psion's preparation beside its weave (psion/001 pairPrepare)", function()
  local function round()
    psion.state.mode, tprepare, inverted = "mind", nil, false
    return psion.buildAttack()
  end
  -- Break-back: the pairPrepare line in psion.buildAttack removed: "weave prepare vapours::weave sever Bob".
  it("paralysis at 0.5: SEVER's clumsiness takes disruption, not vapours", function()
    board({ paralysis = 0.5, haemophilia = 1, unweavingmind = 1, unweavingbody = 1 }, "Serpent")
    expect(round()).toBe("weave prepare disruption::weave sever Bob")
    expect(psion.state.lastPrepare).toBe("disruption")   -- what the echo reads: the preparation that went out
  end)
  it("paralysis at 0.5: OVERHAND's impatience on a prone target takes disruption, not rattle", function()
    board({ paralysis = 0.5, haemophilia = 1, asthma = 1, prone = 1 })
    expect(round()).toBe("weave prepare disruption::weave overhand Bob")
  end)
  it("paralysis held at 1: vapours stays beside SEVER (the stack)", function()
    board({ paralysis = 1, haemophilia = 1, unweavingmind = 1, unweavingbody = 1 }, "Serpent")
    expect(round()).toBe("weave prepare vapours::weave sever Bob")
  end)
  it("psion.config.pairHerbs = false gives the old preparation", function()
    psion.config.pairHerbs = false
    board({ paralysis = 0.5, haemophilia = 1, unweavingmind = 1, unweavingbody = 1 }, "Serpent")
    expect(round()).toBe("weave prepare vapours::weave sever Bob")
    psion.config.pairHerbs = nil
  end)
end)

describe("pair across herbs, the review fixes: the shared question", function()
  -- Break-back: smokeShut = true in ataxia_pairOpts (or `or true` for the asthma read): the first board reads the smoke as shut.
  it("smokeShut is false while asthma is neither the first piece nor held, true otherwise", function()
    board({}); expect(ataxia_pairOpts("clumsiness").smokeShut).toBeFalse()
    board({ asthma = 0.2 }); expect(ataxia_pairOpts("clumsiness").smokeShut).toBeFalse()
    board({ asthma = 0.5 }); expect(ataxia_pairOpts("clumsiness").smokeShut).toBeTrue()
    board({}); expect(ataxia_pairOpts("asthma").smokeShut).toBeTrue()
  end)

  -- Break-back: `if not pick or kind == "kept" then return` as before: the kept swap leaves no row.
  it("every pick that is not the caller's own first candidate is in the log, a kept one too", function()
    board({ paralysis = 1 }); logOn()
    local aff = function(c) return ({ vapours = "asthma", dazzle = "clumsiness" })[c] end
    local pick, kind, why = ataxia_pairRound("Psion preparation", "asthma", { "vapours", "dazzle" }, aff)
    expect(pick).toBe("dazzle"); expect(kind).toBe("kept")
    expect(why).toBe("clumsiness beside asthma, not vapours: the same affliction twice is a waste")
    expect(skips[1]).toBe("pair across herbs | Psion preparation: " .. why)
    ataxia_pairRound("Psion preparation", "weariness", { "vapours", "dazzle" }, aff)   -- the caller's first candidate: silent
    expect(#skips).toBe(1)
    ataxiaWhy = nil
  end)
end)

describe("pair across herbs, the review fixes: the Psion's round", function()
  local function round(mode, head)
    psion.state.mode, tprepare, inverted = mode or "mind", nil, false
    lb.Bob.hits.head = head or 0
    local got = psion.buildAttack()
    lb.Bob.hits.head = 0
    return got
  end
  local function pairRows()
    local rows = {}
    for _, s in ipairs(skips) do if s:find("pair across herbs", 1, true) == 1 then rows[#rows + 1] = s end end
    return rows
  end

  -- Break-back: move `prepare = psion.pairPrepare(prepare, weave)` back above the overrides (right after selectWeave).
  it("a cleave round (shield up) keeps its preparation: the swap is for a weave that is not sent", function()
    board({ paralysis = 0.5, haemophilia = 1, unweavingmind = 1, unweavingbody = 1, shield = 1 }, "Serpent"); logOn()
    expect(round()).toBe("weave prepare vapours::weave cleave Bob")
    expect(#pairRows()).toBe(0)
    ataxiaWhy = nil
  end)
  it("an invert round (flurry) keeps its preparation, and the log says nothing of a swap", function()
    board({ paralysis = 0.5, haemophilia = 1, criticalmind = 1 }, "Serpent"); logOn()
    expect(round("flurry")).toBe("weave prepare vapours::weave invert Bob mind spirit")
    expect(#pairRows()).toBe(0)
    ataxiaWhy = nil
  end)
  it("the normal round still pairs (the weave that goes out is the one that was asked)", function()
    board({ paralysis = 0.5, haemophilia = 1, unweavingmind = 1, unweavingbody = 1 }, "Serpent"); logOn()
    expect(round()).toBe("weave prepare disruption::weave sever Bob")
    expect(#pairRows()).toBe(1)
    ataxiaWhy = nil
  end)

  -- Break-back: let the preparation stay vapours beside DEATHBLOW (the old helper's silent skip), or drop the row of a kept pick.
  it("DEATHBLOW gives asthma: vapours is swapped on purpose, with a decision row (paralysis missing)", function()
    board({ paralysis = 0.5, haemophilia = 1 }); logOn()
    expect(round(nil, 50)).toBe("weave prepare disruption::weave deathblow Bob")
    expect(pairRows()[1]).toBe("pair across herbs | Psion preparation: paralysis beside asthma, not vapours: the same affliction twice is a waste")
    ataxiaWhy = nil
  end)
  it("DEATHBLOW with paralysis held: dazzle (the stack around asthma), with the row", function()
    board({ paralysis = 1, haemophilia = 1 }); logOn()
    expect(round(nil, 50)).toBe("weave prepare dazzle::weave deathblow Bob")
    expect(pairRows()[1]).toBe("pair across herbs | Psion preparation: clumsiness beside asthma, not vapours: the same affliction twice is a waste")
    ataxiaWhy = nil
  end)
  it("DEATHBLOW with nothing else to give: the preparation stays (no allowed piece, nothing to swap in)", function()
    board({ paralysis = 1, haemophilia = 1, clumsiness = 1, epilepsy = 1 })
    expect(round(nil, 50)).toBe("weave prepare vapours::weave deathblow Bob")
  end)

  -- Break-back: drop `or psion.isLimbPrepped("head")` from the overhand line of weaveAff: the first board reads stupidity and rattle stays.
  it("OVERHAND on a head that this blow breaks gives impatience: disruption, not rattle", function()
    board({ paralysis = 0.5, haemophilia = 1, asthma = 1 })
    expect(round(nil, 75)).toBe("weave prepare disruption::weave overhand Bob")
    lb.Bob.hits.head = 75; expect(psion.weaveAff("overhand")).toBe("impatience")
    lb.Bob.hits.head = 0; expect(psion.weaveAff("overhand")).toBe("stupidity")   -- head not prepped, standing: the knock-down's stupidity
  end)

  -- Break-back: delete the "puncture" line (or the "backhand" line) of weaveAff.
  it("the map: PUNCTURE gives weariness, BACKHAND stupidity then dizziness", function()
    board({})
    expect(psion.weaveAff("puncture")).toBe("weariness")
    expect(psion.weaveAff("backhand")).toBe("stupidity")
    board({ stupidity = 1 }); expect(psion.weaveAff("backhand")).toBe("dizziness")
    expect(psion.weaveAff("unweave body")).toBeNil()
  end)
  it("PUNCTURE's weariness (kelp) takes disruption while paralysis is under 0.70, not vapours", function()
    board({ paralysis = 0.5, haemophilia = 1, unweavingmind = 1, unweavingbody = 1 }, "Priest")
    expect(round()).toBe("weave prepare disruption::weave puncture Bob")
  end)
  it("BACKHAND's stupidity (goldenseal, no lock piece) keeps the preparation", function()
    board({ paralysis = 0.5, haemophilia = 1, asthma = 1, prone = 1, impatience = 1 })
    expect(round()).toBe("weave prepare rattle::weave backhand Bob")
  end)
end)

describe("pair across herbs, the review fixes: the Shaman", function()
  local function jinx(mode, relapse, noPair)
    ataxiaTemp.canJinx = true
    shamanOffense.state.mode, shamanOffense.state.relapseTarget = mode, relapse
    ataxiaTemp.relapse = relapse ~= nil   -- the game said that it took (trigger shaman/009)
    local f = ({ lock = "selectLockCurses", bleed = "selectBleedCurses", group = "selectGroupCurses" })[mode]
    local a, b = shamanOffense[f](noPair)
    return tostring(a) .. "+" .. tostring(b)
  end
  local function pairRows() local n = 0 for _, s in ipairs(skips) do if s:find("pair across herbs", 1, true) == 1 then n = n + 1 end end return n end

  -- Break-back: put the confusion rows back into LOCK_PRIORITY, BLEED_PRIORITY and GROUP_PRIORITY (and the piece into GROUP_SPEC).
  it("confusion is no curse: it is never a primary or a partner, in any table (VODUN CONFUSION, record 1707)", function()
    local held = { paralysis = 1, impatience = 1, asthma = 1, clumsiness = 1, weariness = 1, stupidity = 1, manaleech = 1, anorexia = 1, slickness = 1 }
    for _, mode in ipairs({ "lock", "bleed", "group" }) do
      board(held)
      local got = jinx(mode, nil, true)
      expect(got:find("confusion", 1, true)).toBeNil()
    end
    expect(shamanOffense.GROUP_SPEC.pieces.confusion).toBeNil()
  end)
  -- Break-back: delete the `if word == "confusion" ...` line of classBlocker: the Psion's blocker is cursed (`curse Bob confusion`).
  it("a Psion's class blocker is confusion and no curse gives it: no class curse, the round finishes", function()
    local truelock = { asthma = 1, anorexia = 1, slickness = 1, impatience = 1, paralysis = 1 }
    board(truelock, "Psion", "confusion")
    expect(shamanOffense.classBlocker()).toBeNil()
    for _, mode in ipairs({ "lock", "bleed", "group" }) do
      shamanOffense.state.mode = mode
      shamanOffense.computeStrategy()
      expect(shamanOffense.state.strategy).toBe("finish")
    end
    board({ asthma = 1 }, "Psion", "confusion")
    for _, mode in ipairs({ "lock", "bleed", "group" }) do
      expect(jinx(mode, nil, true):find("confusion", 1, true)).toBeNil()
    end
    board({}, "Serpent", "weariness"); expect(shamanOffense.classBlocker()).toBe("weariness")
  end)

  -- Break-back: the paralysis test in pairPartner back to `not hasAff(entry.aff)`: the 0.5 board gives impatience+asthma.
  it("paralysis at 0.5 is offered as the partner (the rule refuses the same-herb piece below 0.70)", function()
    board({ paralysis = 0.5 }); expect(jinx("lock", nil)).toBe("impatience+paralyse")
    board({ paralysis = 0.5 }); expect(jinx("bleed", nil)).toBe("impatience+paralyse")
  end)
  -- Break-back: drop the relapse test (and ok(entry)) from the paralysis candidate.
  it("paralysis is not offered while its relapse is on its way", function()
    board({ paralysis = 0.5 }); expect(jinx("lock", "paralysis")).toBe("impatience+asthma")
  end)
  it("paralysis held at 0.7 is not offered: the stack around impatience stays", function()
    board({ paralysis = 0.7 }); expect(jinx("lock", nil)).toBe("impatience+stupid")   -- the stack around the lock piece
  end)

  -- Break-back: drop `not resting[e.aff]` from the pairPartner call in selectGroupCurses.
  it("group fallback: a piece the engine rests is not the partner", function()
    local pick = ataxiaGroupLock.pick
    ataxiaGroupLock.pick = function() return { prefer = "damage", picks = {}, line = "x", view = { resting = { paralysis = true } } } end
    board({}); local rest = jinx("group", nil)
    ataxiaGroupLock.pick = function() return { prefer = "damage", picks = {}, line = "x", view = { resting = {} } } end
    board({}); local free = jinx("group", nil)
    ataxiaGroupLock.pick = pick
    expect(rest).toBe("impatience+asthma"); expect(free).toBe("impatience+paralyse")
  end)

  -- Break-back: selectGroupCurses(true) at the damage call, or at the tzantza call, back to selectGroupCurses().
  it("damage mode uses only the primary: the rule is not asked, nothing in the log", function()
    board({ haemophilia = 1 }); logOn(); ataxiaTemp.canJinx = true
    shamanOffense.state.mode, shamanOffense.state.strategy, shamanOffense.state.dollTarget = "damage", "damage", target
    shamanOffense.buildAttack()
    expect(pairRows()).toBe(0)
    ataxiaWhy = nil
  end)
  it("tzantza build sends the old partner: stupid beside impatience, never paralyse (only six tzantza afflictions count)", function()
    board({}); ataxiaTemp.canJinx = true
    shamanOffense.state.mode, shamanOffense.state.strategy, shamanOffense.state.dollTarget = "tzantza", "tzantza_build", target
    local sent = shamanOffense.buildAttack()
    expect(sent:find("jinx impatience stupid Bob", 1, true) ~= nil).toBeTrue()
    expect(sent:find("paralyse", 1, true)).toBeNil()
  end)
end)

describe("pair across herbs, the review fixes: the Pariah", function()
  local function moment(last)
    pariah.config.sand, pariah.state.bladePrepared = false, true
    local S = pariah.session()
    S.ensorcell, S.last, S.lastAt, S.links = { at = 0, ran = true }, last, 999, 2
    S.exposed, S.exposedAt, S.burrowed = true, 999, true
    local d = pariah.decide()
    return tostring(d.eq) .. " / " .. tostring(d.trace)
  end
  -- Break-back: `has(first)` back in pairPlague (the 0.30 read): asthma at 0.5 keeps rebbies.
  it("asthma at 0.5 is not held: rebbies beside JACKAL's asthma gives way (the 0.70 bar)", function()
    board({ haemophilia = 1, asthma = 0.5 }, "Priest")
    expect(moment("bear")).toBe("swarm sting pyramides Bob / trace jackal Bob")
  end)
  it("asthma held at 1: the guard keeps the old plague (the trace gives nothing the round needs)", function()
    board({ haemophilia = 1, asthma = 1 }, "Priest")
    expect(moment("bear")).toBe("swarm sting rebbies Bob / trace jackal Bob")
  end)
  -- Break-back: pass one alternative again (`{ p, other }` with a single pickPlague(p)).
  it("every missing plague is a candidate: mycalium and sandfever are both goldenseal", function()
    board({}, "Priest")
    ataxiaTemp.opponentOrder = { Bob = { pyramides = 1, flushings = 2, rebbies = 3, mycalium = 8, sandfever = 9 } }   -- sandfever is the next plague
    local pick = pariah.pairPlague("mycalium", "skein")
    expect(pick == "mycalium" or pick == "sandfever").toBeFalse()
  end)
end)
end)

table.contains = tableContains
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not fileOk then error(fileErr) end
