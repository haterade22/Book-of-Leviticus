-- 010, 011, 014 (2026-12-19): the seed and the advisor's numbers after the Season 3 post (classleads 179, 2026-12-19, BASE).
-- The numbers are the game's post; the game's own boon text is pending, so each test names the post's line, not a captured screen.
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
local function ctx(held, resists) return { class = "Serpent", held = held or {}, immune = {}, cats = {}, resists = resists or {}, ripple = 31 } end

describe("Season 3 boon news in the seed (classleads 179)", function()
  it("the mastery boons give 15% resistance", function()
    for _, n in ipairs({ "Fire Mastery", "Venom Mastery", "Asphyxiation Mastery", "Arcane Mastery" }) do
      expect(M.BOON_SEED[n].description:find("gain 15%% %a+ resistance") ~= nil).toBeTrue()
    end
  end)
  it("rarities and echoes", function()
    for _, n in ipairs({ "Hawk Eyes", "Siren's Song", "Antidexterous", "Single Minded Focus" }) do expect(M.BOON_SEED[n].rarity).toBe("rare") end
    for _, n in ipairs({ "Lady Luck's Legacy", "Legacy", "Fae-Lapse" }) do expect(M.BOON_SEED[n].rarity).toBe("legendary") end
    expect(M.BOON_SEED["Lady Luck's Legacy"].maxEchoes).toBe(0)
    expect(M.BOON_SEED["Lady Luck's Legacy"].echo).toBeNil()
    expect(M.BOON_SEED["Legacy"].description:find("10%% chance") ~= nil).toBeTrue()
    expect(M.BOON_SEED["Fae-Lapse"].description:find("10%% chance") ~= nil).toBeTrue()
    expect(M.BOON_SEED["Fae-Lapse"].maxEchoes).toBe(4) -- the game's "Maximum echoes:" row, 2026-12-21 11:59:55
    expect(M.BOON_SEED["Hawk Eyes"].maxEchoes).toBe(3)
    expect(M.BOON_SEED["Single Minded Focus"].description:find("4%% critical") ~= nil).toBeTrue()
    expect(M.BOON_COMBO_RECIPES["It All Ogre Now"] ~= nil).toBeTrue()
    expect(M.BOON_SEED["It All Ogre Now"].description:find("66%% more damage") ~= nil).toBeTrue()
  end)
  it("Death's Demise: +33% for each echo, 3 echoes", function()
    local s = M.BOON_SEED["Death's Demise"]
    expect(s.maxEchoes).toBe(3)
    expect(M.topNumber(M.BOON_TOP_TIER["Death's Demise"], s.description)).toBe(133) -- "increased by 33%", the sentence of Changes 467
    expect(s.echo:find("166%%") ~= nil).toBeTrue()
  end)
  it("Gravedigger: a 100% cape; Star of Winter: +3 lives, still a top pick by its name", function()
    local g = M.BOON_TOP_TIER["Gravedigger"]
    expect(g.base).toBe(100)
    expect(M.topNumber(g, M.BOON_SEED["Gravedigger"].description)).toBe(100)
    expect(M.scoreBoon("Star of Winter", ctx(), W).topTier).toBe(true)
    expect(M.scoreBoon("Gravedigger", ctx(), W).topTier).toBe(true)
  end)
  it("the two removed boons are marked removed, and stay in the seed", function()
    expect(M.boonRemoved("Phaestean Fortitude")).toBe(true)
    expect(M.boonRemoved("Pain Procrastinator")).toBe(true)
    expect(M.boonRemoved("Gravedigger")).toBe(false)
    expect(M.BOON_SEED["Phaestean Fortitude"] ~= nil).toBeTrue()
    local r = M.scoreBoon("Phaestean Fortitude", ctx(), W)
    local flagged = false
    for _, f in ipairs(r.flags) do if f:find("removed in Season 3", 1, true) then flagged = true end end
    expect(flagged).toBeTrue()
  end)
end)

describe("Season 3: held boon resistances multiply (classleads 179 #8)", function()
  it("combineResists is 1 - prod(1 - r), weaknesses included", function()
    expect(M.combineResists({ 25, 25, 25 })).toBe(57.81)   -- 1 - .75^3, not 75
    expect(M.combineResists({ 25, -10 })).toBe(17.5)
  end)
end)

for k, v in pairs(saved) do _G[k] = v[1] end
