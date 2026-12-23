--- test_pair_herbs.lua -- PAIR ACROSS HERBS (the maintainer, 2026-12-17, after losing to Serpent rounds of kalmia + xentio):
--- "asthma and clumsiness, they eat kelp, 50/50 to move onto the next logic... you should hit with paralysis and clumsiness
--- and you KNOW they will eat paralysis." One eat takes ONE held affliction of the eaten herb at random (kb/CONFLICTS.md
--- #107). The rule is affliction_tracking_core/007 (ataxia_herbOf, ataxia_herbPairOk, ataxia_curedBefore, ataxia_pairPick);
--- the second slots that read it are serpent/002 (pickVenom, pickVenomRelapse, the group slot) and apostate/015 (the three
--- secondary curse chains). These cases run the REAL 007, the REAL 001 priorities and the REAL Apostate 015. The Serpent's
--- whole rounds are in test_serpent_adaptive.lua ("pair across herbs") and test_serpent_spar_fixes.lua. Each case names
--- its break-back: the rule off (serpent.config.pairHerbs / apostate.config.pairHerbs = false) gives the old pick.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local fileOk, fileErr = pcall(function()
local LEVI = "src_new/scripts/levi_ataxia/levi/"
for _, f in ipairs({
  LEVI .. "ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua",
  LEVI .. "ataxia/ataxia/001_Default_Curing_Prios.lua",
  LEVI .. "levi_scripts/apostate/015_CC_Apostate.lua",
}) do
  local ok, err = pcall(dofile, f)
  if not ok then error("Failed to load " .. f .. ": " .. tostring(err)) end
end

describe("pair across herbs: the rule (affliction_tracking_core/007)", function()
  it("ataxia_herbOf names the herb an eat uses, nil for no herb", function()
    expect(ataxia_herbOf("asthma")).toBe("kelp")
    expect(ataxia_herbOf("clumsiness")).toBe("kelp")
    expect(ataxia_herbOf("paralysis")).toBe("bloodroot")
    expect(ataxia_herbOf("slickness")).toBe("bloodroot")
    expect(ataxia_herbOf("darkshade")).toBe("ginseng")
    expect(ataxia_herbOf("impatience")).toBe("goldenseal")
    expect(ataxia_herbOf("anorexia")).toBeNil()
    expect(ataxia_herbOf("voyria")).toBeNil()
  end)

  it("a lock piece never shares a herb with the other piece, in either slot (the review of 2026-12-17, finding 1)", function()
    -- The lost round, both ways round: asthma and clumsiness.
    local ok, why = ataxia_herbPairOk("clumsiness", "asthma")
    expect(ok).toBeFalse()
    expect(why).toBe("asthma is a lock piece, and clumsiness and asthma share the herb kelp")
    expect((ataxia_herbPairOk("asthma", "clumsiness"))).toBeFalse()
    expect((ataxia_herbPairOk("stupidity", "impatience"))).toBeFalse()
    expect((ataxia_herbPairOk("impatience", "stupidity"))).toBeFalse()
    -- Asthma and weariness: the maintainer, 2026-11-08, "you now have to try and figure out if they have asthma or weariness".
    expect((ataxia_herbPairOk("asthma", "weariness"))).toBeFalse()
    -- Two afflictions of one herb with no lock piece: the stack before asthma.
    expect(select(2, ataxia_herbPairOk("clumsiness", "weariness"))).toBe("buffer")
    -- Other herbs, or no herb.
    expect(select(2, ataxia_herbPairOk("clumsiness", "darkshade"))).toBe("cross")
    expect(select(2, ataxia_herbPairOk("asthma", "anorexia"))).toBe("cross")
    -- Paralysis as the candidate is never moved, also beside slickness (bloodroot).
    expect(select(2, ataxia_herbPairOk("slickness", "paralysis"))).toBe("paralysis")
    expect((ataxia_herbPairOk("paralysis", "slickness"))).toBeFalse()
  end)

  it("a FITNESS class: asthma + weariness is sanctioned in either order; strict, weariness is a lock piece (finding 2)", function()
    local F = { fitness = true }
    expect(select(2, ataxia_herbPairOk("weariness", "asthma", F))).toBe("fitness")
    expect(select(2, ataxia_herbPairOk("asthma", "weariness", F))).toBe("fitness")
    expect(select(2, ataxia_herbPairOk("clumsiness", "weariness", F))).toBe("buffer")
    expect((ataxia_herbPairOk("clumsiness", "weariness", { fitness = true, wearinessLock = true }))).toBeFalse()
    expect((ataxia_herbPairOk("weariness", "asthma", { fitness = false }))).toBeFalse()
    -- The blocker outranks a soak: asthma first, a gecko he eats first beside it would let FITNESS cure the asthma.
    local yes = function() return true end
    local pick, kind = ataxia_pairPick("asthma", { "slickness", "weariness" }, nil, yes, { fitness = true, smokeShut = true })
    expect(pick).toBe("weariness"); expect(kind).toBe("fitness")
  end)

  it("the stack around a lock piece (o.paraHeld): a lock piece and a NON-lock piece of its herb, never two lock pieces", function()
    local H = { paraHeld = true }
    expect(select(2, ataxia_herbPairOk("clumsiness", "asthma", H))).toBe("stack")
    expect(select(2, ataxia_herbPairOk("asthma", "weariness", H))).toBe("stack")
    expect((ataxia_herbPairOk("paralysis", "slickness", H))).toBeFalse()
    expect((ataxia_herbPairOk("clumsiness", "asthma", { paraHeld = false }))).toBeFalse()
  end)

  it("ataxia_curedBefore reads our priorities with no confident model, the model's order with one", function()
    ataxiaOpponent, target = nil, "Bob"
    expect(ataxia_curedBefore("paralysis", "asthma")).toBeTrue()
    expect(ataxia_curedBefore("darkshade", "asthma")).toBeFalse()
    ataxiaOpponent = { rank = function(_, aff) return ({ paralysis = 9, asthma = 2 })[aff], 0.8, "MODEL" end }
    expect(ataxia_curedBefore("paralysis", "asthma")).toBeFalse()
    ataxiaOpponent = { rank = function(_, aff) return ({ paralysis = 9, asthma = 2 })[aff], 0.2, "DEFAULT" end }
    expect(ataxia_curedBefore("paralysis", "asthma")).toBeTrue()
    ataxiaOpponent = nil
  end)

  it("ataxia_pairPick: paralysis anywhere, then a lock piece he eats first, then a buffer, then another herb, else nil", function()
    local yes = function() return true end
    local no = function() return false end
    -- Paralysis first, also behind a piece that would soak (finding 8).
    expect(ataxia_pairPick("clumsiness", { "impatience", "paralysis" }, nil, yes)).toBe("paralysis")
    -- A lock piece on another herb that he eats first soaks his eat; slickness only while his smoke is shut.
    local pick, kind = ataxia_pairPick("asthma", { "slickness" }, nil, yes, { smokeShut = true })
    expect(pick).toBe("slickness"); expect(kind).toBe("soak")
    pick, kind = ataxia_pairPick("asthma", { "slickness" }, nil, yes, { smokeShut = false })
    expect(kind).toBe("cross")
    -- A filler never soaks (finding 3): the lock piece behind it does; the class venom's affliction (o.useful) may.
    pick, kind = ataxia_pairPick("asthma", { "stupidity", "impatience" }, nil, yes)
    expect(pick).toBe("impatience"); expect(kind).toBe("soak")
    pick, kind = ataxia_pairPick("asthma", { "stupidity", "impatience" }, nil, yes, { useful = { stupidity = true } })
    expect(pick).toBe("stupidity"); expect(kind).toBe("soak")
    -- Nothing soaks: the stack of the first piece's herb with no lock piece.
    pick, kind = ataxia_pairPick("clumsiness", { "asthma", "weariness" }, nil, no)
    expect(pick).toBe("weariness"); expect(kind).toBe("buffer")
    -- No buffer: another herb.
    pick, kind = ataxia_pairPick("asthma", { "weariness", "anorexia" }, nil, no)
    expect(pick).toBe("anorexia"); expect(kind).toBe("cross")
    -- Only the coin toss: nil.
    expect(ataxia_pairPick("clumsiness", { "asthma" }, nil, no)).toBeNil()
    -- A venom list through affOf.
    local aff = { kalmia = "asthma", vernalius = "weariness", curare = "paralysis" }
    expect(ataxia_pairPick("clumsiness", { "kalmia", "vernalius", "curare" }, function(v) return aff[v] end, no)).toBe("curare")
  end)

  it("ataxia_pairSecond keeps the caller's pick while it is allowed, and says when only a coin toss is left", function()
    local no = function() return false end
    -- Allowed: kept, even when a soak stands later (the class venom keeps slot 2: finding 3).
    local pick, kind = ataxia_pairSecond("paralysis", { "stupidity", "asthma" }, nil, function() return true end)
    expect(pick).toBe("stupidity"); expect(kind).toBe("kept")
    pick, kind = ataxia_pairSecond("clumsiness", { "asthma", "weariness" }, nil, no)
    expect(pick).toBe("weariness"); expect(kind).toBe("buffer")
    pick, kind = ataxia_pairSecond("asthma", { "weariness" }, nil, no)
    expect(pick).toBe("weariness"); expect(kind).toBe("coin")
  end)
end)

describe("pair across herbs: the Apostate's curse 2 (apostate/015)", function()
  local P
  local function board(probs)
    P = probs
    getAffProbabilityV3 = function(a) return P[a] or 0 end
    haveAff = function(a) return (P[a] or 0) >= 0.3 end
    isAffCertainV3 = function(a) return (P[a] or 0) >= 1 end
    getLockingAffliction = function(what) if what == "name" then return "recklessness" end return "reckless" end
    ataxiaWhy, ataxiaOpponent, target = nil, nil, "Bob"
    apostate.config.pairHerbs = nil
  end

  it("curse 1 clumsy (the kelp stack): curse 2 is impatience, not asthma", function()
    board({ paralysis = 1 })
    expect(apostate.selectSecondaryCurse("clumsy")).toBe("impatience")
    -- Break-back: the rule off gives the old coin toss.
    apostate.config.pairHerbs = false
    expect(apostate.selectSecondaryCurse("clumsy")).toBe("asthma")
  end)

  it("curse 1 weariness (no FITNESS class known): curse 2 is impatience, not asthma", function()
    board({ paralysis = 1 })
    expect(apostate.selectSecondaryCurse("weariness")).toBe("impatience")
  end)

  it("against a FITNESS class asthma may go beside weariness (weariness shuts FITNESS, asthma's other cure)", function()
    board({ paralysis = 1 })
    ataxia_targetClass = function() return "blademaster" end
    expect(apostate.selectSecondaryCurse("weariness")).toBe("asthma")
    ataxia_targetClass = function() return "magi" end
    expect(apostate.selectSecondaryCurse("weariness")).toBe("impatience")
    -- The Monk specs are FITNESS classes too (finding 2).
    for _, spec in ipairs({ "shikudo", "tekura" }) do
      ataxia_targetClass = function() return spec end
      expect(apostate.selectSecondaryCurse("weariness")).toBe("asthma")
    end
    ataxia_targetClass = nil
  end)

  it("paralysis still comes first", function()
    board({})
    expect(apostate.selectSecondaryCurse("clumsy")).toBe("paralysis")
  end)

  it("curse 1 asthma: no weariness beside it (the maintainer, 2026-11-08); the class lock goes", function()
    board({ paralysis = 1, impatience = 1, manaleech = 1, slickness = 1, anorexia = 1 })
    expect(apostate.selectSecondaryCurse("asthma")).toBe("reckless")
    apostate.config.pairHerbs = false
    expect(apostate.selectSecondaryCurse("asthma")).toBe("weariness")
  end)

  it("the mental flood: no impatience beside stupidity, no stupidity beside impatience; stupid + dizzy is the stack", function()
    board({ paralysis = 1 })
    expect(apostate.selectSecondaryCurseMental("stupid")).toBe("dizzy")
    -- Impatience first: no goldenseal mental beside it, either way round (finding 1); vertigo is lobelia.
    expect(apostate.selectSecondaryCurseMental("impatience")).toBe("vertigo")
    apostate.config.pairHerbs = false
    expect(apostate.selectSecondaryCurseMental("stupid")).toBe("impatience")
  end)

  it("group mode: no asthma beside the class blocker weariness", function()
    board({ paralysis = 1, impatience = 1 })
    expect(apostate.selectSecondaryCurseGroup("weariness")).toBe("manaleech")
    apostate.config.pairHerbs = false
    expect(apostate.selectSecondaryCurseGroup("weariness")).toBe("asthma")
  end)
end)
end)

-- Restore the shared Lua state.
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not fileOk then error(fileErr) end
