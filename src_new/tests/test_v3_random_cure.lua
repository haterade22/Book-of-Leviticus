--- test_v3_random_cure.lua -- one eat takes one of the herb's afflictions at RANDOM (kb/CONFLICTS.md #107)
--
-- The fact (kb/afflictions/README.md, section 3): which affliction one eat cures is random among the herb's
-- afflictions on the eater, not the list order and not the curing priority. Our own ferrum eats over lethargy +
-- nausea cured nausea 17 and lethargy 14 (tools/cure_random_measure.py, OURS); the maintainer, 2026-12-16:
-- "curing is RNG when you have more than one affliction in that same category". Until then onHerbCureV3 weighted
-- the candidates 4/2/1 by list position. A salve is different: in our own records it took the same affliction
-- each time, so the salve keeps its order weights (salveCureTableV3, 007). A smoke splits evenly too (not
-- measured: we never held two of one pipe's afflictions at a smoke).
-- An eat also proves anorexia absent (anorexia blocks eating): the branches that held it are dropped, not stripped.
--
-- The REAL tracker (007, 008), public API (017) and cure table (curing/002) run here, driven by the REAL bodies
-- of the kelp and smoke triggers on verbatim lines (LcJC = kb/raw/logs/2026-10-11_mystor_shikudo-vs-apostate_
-- win_LcJC-rJ5.txt, iJVmpL = kb/raw/logs/2026-10-11_mystor_shikudo-vs-infernal-dwc_win_c.iJVmpL.txt). Every
-- global the loaded files create or replace is restored at the end (one shared Lua state for all test files).

local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

for _, k in ipairs({ "afflictionStatesV3", "affConfigV3", "simpleAffsV3", "affCacheV3", "targetBurningLevelV3",
  "affLastConfirmedV3", "targetDefensesV3", "cureBalancesV3", "cureBalanceTimerIDsV3", "passiveCooldownsV3",
  "negativeConfirmTimersV3", "tAffsV2", "tAffStacksV2" }) do
  _G[k] = nil
end
ataxiaTemp, tAffs, affTimers = {}, {}, {}

for _, f in ipairs({
  "src_new/scripts/levi_ataxia/levi/ataxia/017_Affliction_Management.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/curing/002_Wide_Groups.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/affliction_tracking_core/008_V3_Integration.lua",
}) do
  local ok, err = pcall(dofile, f)
  if not ok then error("Failed to load " .. f .. ": " .. tostring(err)) end
end

table.contains = table.contains or function(t, v)
  for _, x in pairs(t) do if x == v then return true end end
  return false
end

local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function body(path)
  local fh = assert(io.open(path, "r"))
  local src = fh:read("*a"); fh:close()
  return assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$"), "=" .. path))
end
local KELP_BODY = body(TRIG .. "herbs/003_Kelp_(Unknown).lua")
local SMOKE_BODY = body(TRIG .. "390_Smoked.lua")
local AURUM = "Agathon eats an aurum flake."                        -- LcJC:235
local DRAG = "Agathon takes a long drag off his pipe."              -- iJVmpL:1177

local now = 1000
local function world()
  now = 1000
  mock.reset()
  getEpoch = function() return now end
  target = "Agathon"
  isTargeted = function(n) return n == target end
  raiseEvent = function() end
  checkTargetLocks = function() end
  ataxiaEcho, ataxia_Echo, zgui, cecho, fg = function() end, function() end, nil, function() end, function() end
  ataxiaTemp = { tarAffTimers = {} }
  tAffs, affTimers = {}, {}
  tBals = { tree = true, focus = true, plant = true, timers = {} }
  passiveFailsafe, anorexiaFailsafe, lastFocus, pariah, myrebounding = nil, nil, nil, nil, nil
  lastKelp, lastKelpAffs, kelpDisambiguateTimer, onTargetSmokeV2 = nil, nil, nil, nil
  ataxiaNDB_getClass = function() return "Apostate" end
  haveDef = function() return false end
  gmcp, ataxiaTables = {}, {}
  affConfigV3.enabled = true
  resetStatesV3()
end
local function fire(fn, text)
  line = text
  matches = { text, "Agathon" }
  fn()
end
local P = function(a) return getAffProbabilityV3(a) end
local function near(got, want, what)
  if math.abs(got - want) > 1e-9 then
    error(string.format("%s: expected %.4f but got %.4f", what, want, got), 2)
  end
end

local ok, err = pcall(function()
describe("an eat takes one of the held afflictions at random (onHerbCureV3, 007)", function()
  it("aurum over asthma + weariness: each is left at 1/2", function()
    world()
    tarAffed("asthma", "weariness")
    fire(KELP_BODY, AURUM)
    near(P("asthma"), 1 / 2, "asthma")              -- 4/2/1 by the kelp row read 2/3 or 1/3
    near(P("weariness"), 1 / 2, "weariness")
  end)

  it("aurum over three kelp afflictions: each is left at 2/3, whatever its place in the row", function()
    world()
    tarAffed("asthma", "clumsiness", "sensitivity")
    fire(KELP_BODY, AURUM)
    for _, a in ipairs({ "asthma", "clumsiness", "sensitivity" }) do near(P(a), 2 / 3, a) end
  end)

  it("the order of curingTable.kelp does not move a probability", function()
    world()
    tarAffed("asthma", "weariness", "clumsiness")
    fire(KELP_BODY, AURUM)
    local first = { asthma = P("asthma"), weariness = P("weariness"), clumsiness = P("clumsiness") }
    local saved, rev = curingTable.kelp, {}
    for i = #curingTable.kelp, 1, -1 do rev[#rev + 1] = curingTable.kelp[i] end
    curingTable.kelp = rev
    local fine, e = pcall(function()
      world()
      tarAffed("asthma", "weariness", "clumsiness")
      fire(KELP_BODY, AURUM)
    end)
    curingTable.kelp = saved
    if not fine then error(e, 0) end
    for a, p in pairs(first) do near(P(a), p, a .. " with the row reversed") end
  end)

  it("lobelia over masochism + fratricide: fratricide takes an even share (no cure-last)", function()
    world()
    tarAffed("masochism", "fratricide")
    onHerbCureV3("lobelia")
    near(P("masochism"), 1 / 2, "masochism")
    near(P("fratricide"), 1 / 2, "fratricide")
  end)

  it("a smoke over two smoke afflictions splits evenly too, and proves asthma absent", function()
    world()
    tarAffed("slickness", "disloyalty", "asthma")
    afflictionStatesV3 = { { affs = { slickness = true, disloyalty = true, asthma = true }, prob = 0.5 },
      { affs = { slickness = true, disloyalty = true }, prob = 0.5 } }
    rebuildCacheV3()
    fire(SMOKE_BODY, DRAG)
    expect(P("asthma")).toBe(0)
    near(P("slickness"), 1 / 2, "slickness")
    near(P("disloyalty"), 1 / 2, "disloyalty")
  end)

  it("a smoke over both pipes: half to his choice of pipe, then even inside it (smokeWeightsV3)", function()
    world()
    tarAffed("aeon", "dazed", "disloyalty")          -- elm, elm, valerian
    fire(SMOKE_BODY, DRAG)
    near(P("aeon"), 3 / 4, "aeon")                    -- cured in 1/4 of the weight
    near(P("dazed"), 3 / 4, "dazed")
    near(P("disloyalty"), 1 / 2, "disloyalty")       -- cured in 1/2: the valerian pipe has it alone
  end)

  it("a salve keeps its order weights (the salve claim is UNVERIFIED for V3's lists, CONFLICTS #107)", function()
    world()
    tarAffed("dazzled", "stuttering")
    onSalveCureV3("head")
    near(P("dazzled"), 1 / 3, "dazzled, first in the head list")
    near(P("stuttering"), 2 / 3, "stuttering")
  end)
end)

describe("weighAffV3: soft evidence moves a weight, never settles it (007)", function()
  it("asthma at 1/2 with a ratio of 2 reads 2/3; no branch is added or dropped", function()
    world()
    afflictionStatesV3 = { { affs = { asthma = true }, prob = 0.5 }, { affs = { weariness = true }, prob = 0.5 } }
    rebuildCacheV3()
    expect(weighAffV3("asthma", 2)).toBeTrue()
    near(P("asthma"), 2 / 3, "asthma")
    near(P("weariness"), 1 / 3, "weariness")
    expect(#afflictionStatesV3).toBe(2)
  end)

  it("nothing to weigh when no branch, or every branch, holds it", function()
    world()
    tarAffed("weariness")
    expect(weighAffV3("asthma", 2)).toBeFalse()
    expect(P("asthma")).toBe(0)
    tarAffed("asthma")
    expect(weighAffV3("asthma", 2)).toBeFalse()
    expect(P("asthma")).toBe(1)
  end)
end)

describe("an eat proves anorexia absent: the branches that held it go (targetAteWrapper, 008)", function()
  it("a focus over anorexia + stupidity, then an eat: stupidity is certain", function()
    world()
    tarAffed("anorexia", "stupidity")
    onTargetFocusV3()                               -- takes one of the two
    near(P("stupidity"), 1 / 2, "stupidity after the focus")
    fire(KELP_BODY, AURUM)
    near(P("stupidity"), 1, "stupidity after the eat")  -- 1/2 when the eat only stripped anorexia
    expect(P("anorexia")).toBe(0)
    expect(tAffs.anorexia).toBe(false)
  end)

  -- Every eat trigger goes through the one proof (targetAteProofV3, 008), not only the herbs that branch.
  local H = TRIG .. "herbs/"
  local EATS = {
    { "005_Bloodroot_TEST.lua", "Agathon eats a magnesium chip.", { "Agathon", "magnesium chip" } },
    { "006_Ash.lua", "Agathon eats some prickly ash bark.", { "Agathon", "some prickly ash bark" }, function() tAffs.crescendo = 1 end },
    { "010_Lobelia.lua", "Agathon eats a lobelia seed.", nil, function()
        multimatches = { { "Agathon eats a lobelia seed.", "Agathon", "a lobelia seed" }, { "x" },
          { "Agathon straightens, as if some great burden had been lifted from his shoulders." } }
      end },
    { "011_Target_Has_Deafness.lua", "Agathon eats a hawthorn berry.", { "Agathon", "hawthorn berry" } },
    { "012_Target_has_blindness.lua", "Agathon eats some bayberry bark.", { "Agathon" } },
    { "014_Antimony_Ginger.lua", "Agathon eats an antimony flake.", { "Agathon", "an antimony flake" } },
  }
  local function eatBy(e)
    predictBal, selectString, fg, resetFormat, taTempers = function() end, function() end, function() end,
      function() end, function() end
    restorePassiveCure, serpent, tdeliverance = function() end, nil, nil
    if e[4] then e[4]() end
    line = e[2]
    matches = e[3] and { e[2], unpack(e[3]) } or { e[2] }
    body(H .. e[1])()
  end
  for _, e in ipairs(EATS) do
    it(e[1] .. ": the eat drops the branches that held anorexia", function()
      world()
      tarAffed("anorexia", "stupidity")
      onTargetFocusV3()
      near(P("stupidity"), 1 / 2, "stupidity after the focus")
      eatBy(e)
      near(P("stupidity"), 1, "stupidity after the eat")
      expect(P("anorexia")).toBe(0)
    end)
  end

  it("an eat line inside the last eat's clock is an illusion: no weight moves, anorexia is still erased", function()
    world()
    tarAffed("anorexia", "stupidity")
    onTargetFocusV3()
    startCureBalanceV3("herb")                        -- he ate a moment ago
    eatBy(EATS[4])
    near(P("stupidity"), 1 / 2, "stupidity")         -- 1 if the illusion had proved anything
    expect(P("anorexia")).toBe(0)
  end)

  it("an eat that V3 does not branch (hawthorn) starts the herb clock: a fake eat line right after is gated", function()
    world()
    eatBy(EATS[4])                                    -- hawthorn: no branch, but the clock starts
    expect(canTargetCureV3("herb")).toBeFalse()
    tarAffed("anorexia", "stupidity")
    onTargetFocusV3()
    eatBy(EATS[1])                                    -- a magnesium eat 0.0 s later: an illusion
    near(P("stupidity"), 1 / 2, "stupidity")
  end)

  it("a certain anorexia is still only erased (a cure we did not see), with the others kept", function()
    world()
    tarAffed("anorexia", "paralysis")
    fire(KELP_BODY, AURUM)
    expect(P("anorexia")).toBe(0)
    expect(P("paralysis")).toBe(1)
  end)
end)
end)

mock.reset()
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
table.contains = savedContains
if not ok then error(err) end
