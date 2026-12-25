-- test_boon_pool_2026_12_24.lua -- a class with no damage row of its own reads the pool of all classes (mnemosyne/014, v4.7.857).
--
-- Until then each damage type weighed the same for it. OURS, 2026-12-24: Arcane Will (+25% magical, -10% physical resistance) was the RECOMMEND for a
-- Blademaster whose damage was 85% physical and under 1% magical.
-- REAL code: mnemosyne/001, 002, 004, 007, 010, 011, 014, 015, 020 (its dmgShare and dmgRank). Every global is restored at the end.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()
ataxia = { settings = {}, mnemosyne = {}, vitals = {}, afflictions = {}, defences = {}, denizensHere = {}, armour = { classArmourType = {} } }
ataxiaBasher, ataxiaTemp, ataxiaWades, ataxiaCape = { inMnemosyne = true }, {}, nil, nil
gmcp = { Char = { Status = { class = "Blademaster", name = "Tester" }, Vitals = { hp = 7000, maxhp = 7500, mp = 6000, maxmp = 6500 } },
         Room = { Info = { num = 1, name = "a dune" } } }
getEpoch = function() return 5000 end
for _, f in ipairs({ "001_HTTP_Client", "002_Reporter_API", "004_Parsers", "007_History", "010_Boon_Seed", "011_Bonuses", "015_Boon_Combos",
                     "020_Wade_Log", "014_Boon_Advisor" }) do
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/" .. f .. ".lua")
end
local M = ataxia.mnemosyne
local W = M.BOON_WEIGHTS
local ins = {}
ataxiaWades.insights = function() return ins end
M._heldBoons = function() return {} end
-- The live library's texts (the seed has no Arcane Will and an older Shin Enhanced).
local TEXT = {
  ["Arcane Will"] = { "Gain 25% magical resistance, but lose 10% physical resistance.", "uncommon" },
  ["Earthen Will"] = { "Gain 15% physical resistance, but lose 10% magical resistance.", "uncommon" },
  ["Arcane Mastery"] = { "Your magic damage is increased by 15% and you gain 15% magic resistance.", "common" },
}
local lib = M.boonInfo
M.boonInfo = function(n)
  local t = TEXT[n]
  if t then return { description = t[1], rarity = t[2], category = "Defence" } end
  return lib(n) or M.BOON_SEED[n]
end

-- The pool of data/levi-stats.json, 2026-12-24: 824 ripples of 23 wades.
local SHARE = { Physical = .48, Fire = .164, Psychic = .066, Poison = .051, Cold = .04, Asphyxiation = .039, Magical = .037, Electric = .018, Arcane = 0 }
local function pool(n, w, share)
  local text = {}
  for k in pairs(share or SHARE) do text[k] = "x" end
  return { { from = 1, n = n or 824, w = w or 23, share = share or SHARE, text = text } }
end
local function data(n, w, share)
  ins = { dmg = pool(n, w, share), boon_usage = {
    Runewarden = { damage = { { from = 1, n = 69, w = 3, share = { Physical = .1, Magical = .5 } } } } } }
end
local function at(class)
  gmcp.Char.Status.class = class
  M.run = { active = true, ripple = 5, pendingMonsters = {}, lastOffered = {} }
  return M._advisorContext()
end
local function score(name, class)
  local ctx = at(class or "Blademaster")
  local r = M.scoreBoon(name, ctx, W)
  return r, (M.bandOf(r, ctx, W, nil))
end
local function part(r, text)
  for _, p in ipairs(r.parts) do if p.why:find(text, 1, true) then return p.pts, p.why end end
end
local function first(names, class, bands) return M.rankOffer(names, at(class or "Blademaster"), W, bands)[1].name end

describe("a class with no damage row of its own reads the pool of all classes (v4.7.857)", function()
  it("Arcane Will is costly for a Blademaster, and the screen says whose damage it is", function()
    data()
    local r, band = score("Arcane Will")
    local pts, why = part(r, "-10% Physical weakness")
    expect(pts).toBe(-65)                                                     -- 10 x 1.5 x (48% / a third) x 3
    expect(why).toBe("-10% Physical weakness, 48% of our damage, our no. 1 type, all classes")
    expect(part(r, "+25% Magical resistance, 4% of our damage, all classes")).toBe(6)
    expect(table.concat(r.rates, "|"):find("physical: 48% of damage taken (824 ripples, all classes)", 1, true) ~= nil).toBeTrue()
    expect(band).toBe(0.5)
    expect(first({ "Arcane Will", "Crystal Blue Protection" }, nil, true)).toBe("Crystal Blue Protection")
    expect(first({ "Arcane Will", "Earthen Will" }, nil, false)).toBe("Earthen Will")
  end)
  it("an empty row list is no row; a class with its own row keeps it", function()
    data()
    ins.boon_usage.Blademaster = { damage = {} }
    expect((select(2, score("Arcane Will")))).toBe(0.5)
    local r, band = score("Arcane Will", "Runewarden")                        -- 50% magical, 10% physical: a defence for it
    expect(band).toBe(3)
    for _, p in ipairs(r.parts) do expect(p.why:find("all classes", 1, true)).toBeNil() end
  end)
  it("a row of its own under 30 ripples: the pool while the pool is large enough, else its own small row, flat", function()
    data()
    local own = { from = 1, n = 9, w = 1, share = { Physical = .85 } }
    ins.boon_usage.Blademaster = { damage = { own } }
    local r, band = score("Arcane Will")
    expect(band).toBe(0.5)
    expect(part(r, "-10% Physical weakness")).toBe(-65)
    expect(table.concat(r.rates, "|"):find("(824 ripples, all classes)", 1, true) ~= nil).toBeTrue()
    own.n = 30                                                                -- enough ripples: its own damage, and the screen says how many wades
    r = score("Arcane Will")
    expect((part(r, "-10% Physical weakness"))).toBeLessThan(-65)
    expect(table.concat(r.rates, "|"):find("85% of damage taken (30 ripples, 1 wade)", 1, true) ~= nil).toBeTrue()
    own.n = 9
    data(29, 23)                                                              -- the pool is small too: its own row is shown, and nothing is weighed by it
    ins.boon_usage.Blademaster = { damage = { own } }
    r = score("Arcane Will")
    expect(part(r, "-10% Physical weakness")).toBe(-15)
    expect(table.concat(r.rates, "|"):find("85% of damage taken (9 ripples", 1, true) ~= nil).toBeTrue()
    expect(table.concat(r.rates, "|"):find("all classes", 1, true)).toBeNil()
  end)
  it("too few ripples or too few wades in the pool: the flat weight, and the screen still shows the share", function()
    for _, few in ipairs({ { 29, 23 }, { 824, 2 } }) do
      data(few[1], few[2])
      local r, band = score("Arcane Will")
      expect(part(r, "-10% Physical weakness")).toBe(-15)
      expect(band).toBe(3)
      expect(table.concat(r.rates, "|"):find("all classes)", 1, true) ~= nil).toBeTrue()
    end
    data()
    ins.dmg = nil                                                             -- no pool in the file
    expect(part(score("Arcane Will"), "-10% Physical weakness")).toBe(-15)
  end)
  it("a zero in the pool is no measured zero of ours: a mastery keeps the least weight, with a new and an old file", function()
    data(824, 23, { Physical = .9, Magical = 0 })
    expect(part(score("Arcane Mastery"), "+15% Magical resistance")).toBe(4)  -- 15 x 0.25
    ins.boon_usage = nil
    expect(part(score("Arcane Mastery"), "+15% Magical resistance")).toBe(4)
    data(9, 1, { Physical = .9, Magical = 0 })                                -- and a small pool does not count for it at all
    expect(part(score("Arcane Mastery"), "+15% Magical resistance")).toBe(15)
    data()
    ins.boon_usage.Blademaster = { damage = { { from = 1, n = 9, w = 1, share = { Physical = 1, Magical = 0 } } } }
    expect(part(score("Arcane Mastery"), "+15% Magical resistance") or 0).toBe(0) -- our own zero counts
  end)
  it("the points that the pool adds do not lift a resistance over a boon that the LEVI team placed", function()
    data()
    local r = score("Battle-Scarred")
    expect(part(r, "+10% Physical resistance")).toBe(43)
    expect(math.floor(r.raised + 0.5)).toBe(33)                               -- 43 less the flat 10
    expect(math.floor(score("Arcane Will").raised + 0.5)).toBe(-69)           -- 25 x (0.25 - 1) for the gain, -15 x (4.32 - 1) for the loss
    for _, pair in ipairs({ { "Negotiator", "Earthen Will" }, { "Rage-Fuelled", "Physical Mastery" } }) do
      expect(score(pair[2]).score > score(pair[1]).score).toBeTrue()          -- on its points alone it would come first
      for _, bands in ipairs({ true, false }) do expect(first(pair, nil, bands)).toBe(pair[1]) end
    end
  end)
end)
end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
