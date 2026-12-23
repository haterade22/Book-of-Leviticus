-- 014: Death's Demise and Gravedigger stay above every other boon in BOTH orders (the maintainer, 2026-12-14).
-- Live, wade 279, ripple 1, the trial's OFF arm (today's sort): a Lessers-tailored screen recommended Resilience of Lessers
-- (score 220) over Death's Demise (190). His order: analysis > Death's Demise / Gravedigger > legendary > immunity > defence.
require("mock_mudlet")
local saved = {}
local function set(name, value) saved[name] = { _G[name] }; _G[name] = value end
set("ataxia", { settings = {}, mnemosyne = {} })
set("ataxiaTemp", {})
set("gmcp", { Char = { Status = { class = "Serpent" }, Vitals = {} } })
set("ataxiaWades", { insights = function() return {} end, offence = function() return nil, 0 end })
set("ataxia_bracers", function() return true end)
local dir = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/"
for _, f in ipairs({ "010_Boon_Seed.lua", "004_Parsers.lua", "011_Bonuses.lua", "014_Boon_Advisor.lua", "015_Boon_Combos.lua" }) do
  dofile(dir .. f)
end
local M, W = ataxia.mnemosyne, ataxia.mnemosyne.BOON_WEIGHTS
M.history = { boonLibrary = M.BOON_SEED }
M.boonInfo = function(name) return M.BOON_SEED[name] end
local function ctx(held, cats)
  return { class = "Serpent", held = held or {}, immune = {}, cats = cats or {}, resists = {}, ripple = 1, hp = 95 }
end
-- The screen of wade 279 (.tmp/dd/screen.txt): we held one Offence boon and no Defence boon, so Defence was "short".
local SCREEN = { "Strength of Lessers", "Death's Demise", "Resilience of Lessers", "Restoration" }
local function best(list, c, bands)
  local ranked = M.rankOffer(list, c, W, bands)
  return (M.recommendOf(ranked)).name, ranked
end
local function scoreOf(ranked, name)
  for _, r in ipairs(ranked) do if r.name == name then return r.score end end
end

describe("014 health anchor in both orders (2026-12-14)", function()
  it("the wade 279 screen recommends Death's Demise with bands off, though Resilience of Lessers scores more", function()
    local name, ranked = best(SCREEN, ctx({}, { offence = 1 }), false)
    expect(name).toBe("Death's Demise")
    expect(scoreOf(ranked, "Resilience of Lessers") > scoreOf(ranked, "Death's Demise")).toBeTrue() -- the case is real
  end)
  it("the same screen recommends Death's Demise with bands on", function()
    expect((best(SCREEN, ctx({}, { offence = 1 }), true))).toBe("Death's Demise")
  end)
  it("Gravedigger is the anchor the same way, in both orders", function()
    local list = { "Furious Speed", "Gravedigger", "Resilience of Lessers", "Restoration" }
    expect((best(list, ctx({}, { offence = 1 }), false))).toBe("Gravedigger")
    expect((best(list, ctx({}, { offence = 1 }), true))).toBe("Gravedigger")
  end)
  it("a held Death's Demise does not block its echo: the echo still ranks first", function()
    local list = { "Furious Speed", "(ECHO) Death's Demise", "Resilience of Lessers", "Restoration" }
    local held = { ["Death's Demise"] = true }
    expect((best(list, ctx(held, { defence = 1 }), false))).toBe("Death's Demise")
    expect((best(list, ctx(held, { defence = 1 }), true))).toBe("Death's Demise")
  end)
  it("Death's Demise beside a held Gravedigger is no anchor: it sorts by its points (bands off) or is dead (bands on)", function()
    local held = { ["Gravedigger"] = true }
    expect((best(SCREEN, ctx(held, { offence = 1 }), false)) == "Death's Demise").toBeFalse()
    expect((best(SCREEN, ctx(held, { offence = 1 }), true)) == "Death's Demise").toBeFalse()
  end)
end)

for name, v in pairs(saved) do _G[name] = v[1] end
