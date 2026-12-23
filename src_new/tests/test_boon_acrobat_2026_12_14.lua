-- 014: a measured survival effect scores, and Acrobat's instant tumble is worth our escapes (v4.7.673, the maintainer 2026-12-14:
-- "Acrobat should be weighted higher as it allows us to stay alive easier"). His screen, Serpent, today's sort ("defence first"):
--   1. RARE Lady Luck's Legacy  Offence combo echo x3  score 60  (Luck of Spades: needs 2 parts; about 24% ...)
--   2. COMMON Acrobat  Defence  score 30   wade ends: 15% fewer while held (64 wades)
--   3. COMMON Elder Wisdom  Offence combo echo x5  score 30
--   4. COMMON Restoration  score 8
--   RECOMMEND Lady Luck's Legacy (ahead of Acrobat by 30).
require("mock_mudlet")
local saved = {}
local function set(name, value) saved[name] = { _G[name] }; _G[name] = value end
set("ataxia", { settings = {}, mnemosyne = {} })
set("ataxiaTemp", {})
set("gmcp", { Char = { Status = { class = "Serpent" }, Vitals = {} } })
local ins = {}
local ok, err = pcall(function()
-- The wade log's two readers as 020 builds them (R.boonLine, R.boonStat), over the test's insights.
set("ataxiaWades", {
  insights = function() return ins end,
  offence = function() return nil, 0 end,
  boonLine = function(name) return type(ins.boons) == "table" and ins.boons[name] or nil end,
  boonStat = function(name)
    local row = type(ins.bstat) == "table" and ins.bstat[name]
    if type(row) ~= "table" then return nil end
    return { verdict = (row[1] == "good" or row[1] == "bad") and row[1] or nil, wades = row[2], offered = row[3], taken = row[4],
             without = row[5], heldClosed = row[6] }
  end,
})
set("ataxia_bracers", function() return true end)
local dir = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/"
for _, f in ipairs({ "010_Boon_Seed.lua", "004_Parsers.lua", "011_Bonuses.lua", "014_Boon_Advisor.lua", "015_Boon_Combos.lua" }) do
  dofile(dir .. f)
end
end)
local M, W = ataxia.mnemosyne, ataxia.mnemosyne.BOON_WEIGHTS
M.history = { boonLibrary = M.BOON_SEED }
-- The categories and tags that the screen showed (the seed lacks some of them).
local SHOWN = {
  -- The screen of 2026-12-14 is a Season 2 screen: Lady Luck's Legacy was RARE and echoed (3). Season 3 made it legendary with no echo
  -- (classleads 179 #38), which sorts it into the legendary band: the dated fixture keeps what the screen showed.
  ["Lady Luck's Legacy"] = { category = "Offence", comboBoon = true, maxEchoes = 3, rarity = "rare" },
  ["Acrobat"] = { category = "Defence" },
  ["Elder Wisdom"] = { category = "Offence", comboBoon = true, maxEchoes = 5 },
  ["Death's Demise"] = { category = "Defence" },
  ["Adroit"] = { category = "Defence" },
}
M.boonInfo = function(name)
  local rec = {}
  for k, v in pairs(M.BOON_SEED[name] or {}) do rec[k] = v end
  for k, v in pairs(SHOWN[name] or {}) do rec[k] = v end
  return rec
end
local SCREEN = { "Lady Luck's Legacy", "Acrobat", "Elder Wisdom", "Restoration" }
local LINE = "wade ends: 15% fewer while held (64 wades)"
-- The live insights of 2026-12-14 12:15 (insights.json): Acrobat held in 64 wades, verdict good. Elements 5 and 6 of bstat are the
-- current season's closed wades without it and with it. The combo data gives Luck of Spades about a quarter in the ripples left.
local function live(line, held, without, name)
  name = name or "Acrobat"
  ins = { head = "analysis of 207 wades, 2026-12-14 12:15", boons = { [name] = line },
          bstat = { [name] = { line and "good" or "", 64, 127, 64, without or 143, held or 64 } },
          boon_usage = { Serpent = { combo = { screens = 300, remaining = { ["20"] = 20 },
            offers = { ["Hidden Gem"] = 6, ["Prodigy"] = 6 } } } } }
end
local function ctx(class, held, immune)
  return { class = class or "Serpent", held = held or {}, immune = immune or {}, cats = {}, resists = {}, ripple = 20, hp = 95 }
end
local function rank(bands) return M.rankOffer(SCREEN, ctx(), W, bands) end
local function row(ranked, name) for _, r in ipairs(ranked) do if r.name == name then return r end end end
local function part(r, word)
  for _, p in ipairs(r.parts) do if p.why:find(word, 1, true) then return p.pts end end
  return 0
end
local function copyW(over)
  local w = {}
  for k, v in pairs(W) do w[k] = v end
  for k, v in pairs(over or {}) do w[k] = v end
  return w
end

describe("014 Acrobat and the measured survival effect (v4.7.673, 2026-12-14)", function()
  it("the test file loaded", function() expect(ok).toBeTrue(); if not ok then print(err) end end)
  it("the maintainer's screen recommends Acrobat, today's sort, above Lady Luck's Legacy", function()
    live(LINE)
    local ranked = rank(false)
    expect((M.recommendOf(ranked)).name).toBe("Acrobat")
    local acro, luck = row(ranked, "Acrobat"), row(ranked, "Lady Luck's Legacy")
    expect(luck.score >= 45).toBeTrue()           -- the case is real: the combo still pays Lady Luck's Legacy
    expect(acro.score).toBe(67)                    -- 30 Defence + 30 (15% fewer) + 9 (tumble) - 2 (balance)
    expect(acro.score > 60).toBeTrue()             -- above the 60 that Lady Luck's Legacy had live (his combo data)
    expect(part(acro, LINE)).toBe(30)
    expect(part(acro, "instant tumble:")).toBe(9)
    expect(part(acro, "cost: +50% tumble balance")).toBe(-2)
  end)
  it("with bands on, Acrobat's good verdict moves it from band 3 to 4 (as before) and it ranks first", function()
    live(LINE)
    local ranked = rank(true)
    local acro = row(ranked, "Acrobat")
    expect(acro.band).toBe(4)
    expect(acro.bandInfo.moves[1]).toBe("our wades: good, up")
    expect((M.recommendOf(ranked)).name).toBe("Acrobat")
  end)
  it("a band-1 Offence boon with a big survival line stays band 1 (the part has no band tag)", function()
    live("wade ends: 40% fewer while held (64 wades)", 64, 143, "Elder Wisdom")
    local r = M.scoreBoon("Elder Wisdom", ctx(), W)
    expect(part(r, "wade ends:")).toBe(40)
    expect((M.bandOf(r, ctx(), W, { wades = 64, offered = 0, taken = 0 }))).toBe(1)
  end)
  it("a small sample scores nothing: fewer than 30 wades held, or fewer than 30 without, in the current season", function()
    live(LINE, 29, 143)
    expect(part(M.scoreBoon("Acrobat", ctx(), W), "wade ends:")).toBe(0)
    live(LINE, 64, 29)
    expect(part(M.scoreBoon("Acrobat", ctx(), W), "wade ends:")).toBe(0)
    local pct, why = M.survivalFacts("Acrobat", W)
    expect(pct).toBeNil()
    expect(why).toBe("too few wades: 64 held, 29 without (30 and 30 needed)")
  end)
  it("an older analysis without the season counts scores nothing (the head's all-season total is not used)", function()
    live(LINE)
    ins.bstat.Acrobat = { "good", 64, 127, 64 }
    expect(part(M.scoreBoon("Acrobat", ctx(), W), "wade ends:")).toBe(0)
  end)
  it("an effect without a verdict ('not sure'), or of 0%, scores and prints nothing", function()
    live("wade ends: 15% fewer while held (64 wades, not sure)")
    expect(part(M.scoreBoon("Acrobat", ctx(), W), "wade ends:")).toBe(0)
    live("wade ends: 0% fewer while held (64 wades)")
    local r = M.scoreBoon("Acrobat", ctx(), W)
    expect(r.survivalScored).toBeNil()
    expect(#r.rates).toBe(0)
  end)
  it("a negative effect subtracts, and both directions are capped at 40", function()
    live("wade ends: 10% MORE while held (64 wades)")
    expect(part(M.scoreBoon("Acrobat", ctx(), W), "wade ends:")).toBe(-20)
    live("wade ends: 40% MORE while held (64 wades)")
    expect(part(M.scoreBoon("Acrobat", ctx(), W), "wade ends:")).toBe(-40)
    live("wade ends: 40% fewer while held (64 wades)")
    expect(part(M.scoreBoon("Acrobat", ctx(), W), "wade ends:")).toBe(40)
  end)
  it("a held boon (its echo) gains nothing", function()
    live("wade ends: 5% fewer while held (40 wades)", 40, 143, "Elder Wisdom")
    expect(part(M.scoreBoon("Elder Wisdom", ctx(), W), "wade ends:")).toBe(10)
    expect(part(M.scoreBoon("(ECHO) Elder Wisdom", ctx(nil, { ["Elder Wisdom"] = true }), W), "wade ends:")).toBe(0)
  end)
  it("a voided Death's Demise (Gravedigger held) and a redundant immunity gain nothing", function()
    live("wade ends: 20% fewer while held (50 wades)", 50, 143, "Death's Demise")
    expect(part(M.scoreBoon("Death's Demise", ctx(), W), "wade ends:")).toBe(40)
    expect(part(M.scoreBoon("Death's Demise", ctx(nil, { Gravedigger = true }), W), "wade ends:")).toBe(0)
    live("wade ends: 20% fewer while held (50 wades)", 50, 143, "Adroit")
    expect(part(M.scoreBoon("Adroit", ctx(), W), "wade ends:")).toBe(40)
    expect(part(M.scoreBoon("Adroit", ctx(nil, nil, { clumsiness = true }), W), "wade ends:")).toBe(0)
  end)
  it("an un-immune cost cuts the survival points too (Trainwreck: half of the 40 survives)", function()
    live(nil, 50, 143, "Trainwreck")
    local without = M.scoreBoon("Trainwreck", ctx(), W).score
    live("wade ends: 20% fewer while held (50 wades)", 50, 143, "Trainwreck")
    local r = M.scoreBoon("Trainwreck", ctx(), W)
    expect(part(r, "wade ends:")).toBe(40)
    local diff = r.score - without
    expect(diff >= 19 and diff <= 21).toBeTrue()
  end)
  it("the tumble rate is per class: a Runewarden scores it, a Bard and an unknown class do not", function()
    live(nil)
    expect(part(M.scoreBoon("Acrobat", ctx("Runewarden"), W), "instant tumble:")).toBe(9)
    expect(part(M.scoreBoon("Acrobat", ctx("Bard"), W), "instant tumble:")).toBe(0)
    expect(part(M.scoreBoon("Acrobat", ctx("Bard"), W), "cost: +50%")).toBe(0)
    expect(part(M.scoreBoon("Acrobat", ctx("Nobody"), W), "instant tumble:")).toBe(0)
  end)
  it("Acrobat with zero tumbles in our data scores only the measured effect", function()
    live(LINE)
    local r = M.scoreBoon("Acrobat", ctx(), copyW({ tumblesPerRipple = 0 }))
    expect(part(r, "instant tumble:")).toBe(0)
    expect(part(r, "cost: +50% tumble balance")).toBe(0)
    expect(r.score).toBe(60)                        -- 30 Defence + 30 survival
  end)
  it("the tumble value never goes below zero, and a zero gain or a missing denominator is no part", function()
    local gain, cost = M.tumbleValue(W, "Serpent")
    expect(math.abs(gain - 9.33) < 0.01).toBeTrue() -- 1.22 x 4.19 x 1.28 = 6.54% of 631% = 1.04% x 9
    expect(math.abs(cost - 1.55) < 0.01).toBeTrue() -- 1.22 x 0.5 x 4.55 = 2.78 s of 143.7 s = 1.93% x 0.8
    local g2, c2 = M.tumbleValue(copyW({ tumbleCombatSec = 20 }), "Serpent")
    expect(c2 <= g2).toBeTrue()                     -- the cost is clamped to the gain
    expect((M.tumbleValue(copyW({ tumbleLossPerSec = 0 }), "Serpent"))).toBeNil()
    expect((M.tumbleValue(copyW({ tumbleRippleLoss = 0 }), "Serpent"))).toBeNil()
    expect((M.tumbleValue(copyW({ tumbleCombatSec = 0 }), "Serpent"))).toBeNil()
  end)
end)

for name, v in pairs(saved) do _G[name] = v[1] end
