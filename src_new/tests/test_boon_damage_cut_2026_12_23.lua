-- test_boon_damage_cut_2026_12_23.lua -- v4.7.838: Forgeweaver, Fae-Lapse and Oracle count for the damage that they stop (mnemosyne/014).
--
-- The maintainer, 2026-12-23, ripple 47 as Serpent: "There is NO way Fae lapse and Forgeweaver are not rated higher than power up and the other
-- boon here." The screen: Power Up 33, Razor Leaf 30, Fae-Lapse 28, Forgeweaver 27 with "full plate: -14% damage taken" printed and not scored.
-- REAL code: mnemosyne/004, 007, 010, 011, 014, 015. The numbers are those of the live insights of that day. Every global is restored at the end.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()
ataxia = { settings = {}, mnemosyne = {}, vitals = {}, afflictions = {},
  armour = { classArmourType = { Serpent = "scalemail", Runewarden = "fullplate", Bard = "ringmail" } } }
ataxiaBasher, ataxiaTemp = { inMnemosyne = true }, {}
ataxiaCape = nil
gmcp = { Char = { Status = { class = "Serpent" }, Vitals = { hp = 7000, maxhp = 7500, mp = 6000, maxmp = 6500 } } }
getEpoch = function() return 5000 end
for _, f in ipairs({ "004_Parsers", "007_History", "010_Boon_Seed", "011_Bonuses", "014_Boon_Advisor", "015_Boon_Combos" }) do
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/" .. f .. ".lua")
end
local M = ataxia.mnemosyne
local W = M.BOON_WEIGHTS
local held = {}
M._heldBoons = function() return held end

local function group(from, n, measured, ...)
  local rows = {}
  for _, r in ipairs({ ... }) do rows[#rows + 1] = { now = { ["physical cutting"] = r[1] }, change = r[2] } end
  return { from = from, n = n, measured = measured, rows = rows }
end
local ins
local function data()
  ins = { armour = {
      Serpent = { group(1, 275, true, { .28, -.1428 }), group(11, 195, true, { .28, -.1293 }), group(31, 52, true, { .28, -.1177 }),
                  group("died", 12, true, { .28, -.039 }) },
      Bard = { group(1, 99, false, { 0, -.288 }, { .2, -.218 }, { .4, -.101 }, { .51, .004 }) },
      Runewarden = { group(1, 321, false, { 0, -.258 }, { .4, -.09 }) } },
    boon_usage = { Serpent = { denial = { atk = 29.323, hits = 44.185, interval = 3.732, n = 65, held_n = 0 } } } }
  ataxiaWades = { insights = function() return ins end }
end
local function score(name, class, ripple, have, screen)
  held = {}
  for _, n in ipairs(have or {}) do held[n] = true end
  gmcp.Char.Status.class = class or "Serpent"
  M.run = { active = true, ripple = ripple or 47, pendingMonsters = {}, lastOffered = {} }
  return M.scoreBoon(name, M._advisorContext(), W, screen)
end
local function part(r, text)
  for _, p in ipairs(r.parts) do if p.why:find(text, 1, true) then return p.pts, p.why end end
end

describe("boons that stop damage (v4.7.838)", function()
  it("the maintainer's screen: Forgeweaver and Fae-Lapse stand above Power Up and Razor Leaf", function()
    data()
    local forge, fae = score("Forgeweaver").score, score("Fae-Lapse").score
    for _, n in ipairs({ "Power Up", "Razor Leaf" }) do
      local s = score(n).score
      expect(forge > s).toBeTrue()
      expect(fae > s).toBeTrue()
    end
  end)

  -- v4.7.840, the maintainer: "the purpose of this boon is how many times a MOB had to waste an attack razing our shield!"
  it("Shattered Glass: the attacks wasted on its shield, never the kills", function()
    data()
    ataxiaWades.offence = function() return { kills = 14.12, n = 275 } end
    ataxiaWades.procCounted = function() return true end
    ataxiaWades.procLine = function() return "Shattered Glass: 13.05 a ripple held (15.74 kills a ripple)" end
    local r = score("Shattered Glass")
    expect(r.primary[1]).toBe("denizens waste 2.2 attacks a ripple on its shield = 5.1% of the hits we take (13 of 68 shields)")
    expect(part(r, "hits denied")).toBe(46)                       -- 14.12 x 0.83 x 13/68 = 2.24 of 44.2 hits, x 3 x 3
    ins.off = { Serpent = {} }                                    -- the rows that the screen prints
    local shown = table.concat(M.offenceRows(r, M._advisorContext(), "Serpent"), "\n")
    expect(shown:find("denizens waste 2.2 attacks a ripple", 1, true) ~= nil).toBeTrue()
    expect(shown:find("kills a ripple", 1, true)).toBeNil()
    ins.boon_usage.Serpent.glass = { shields = 32, wasted = 17 }  -- what the wades count from now on joins the 68
    expect(part(score("Shattered Glass"), "hits denied")).toBe(72)
    ins.boon_usage.Serpent.glass, ins.boon_usage.Serpent.denial.kills = nil, 28.24 -- the kills of the same ripples go first
    expect(part(score("Shattered Glass"), "hits denied")).toBe(91)
    ins.boon_usage.Serpent.denial.kills = nil
    r = score("Shattered Glass", nil, nil, { "Reckless Rage" })
    expect(part(r, "hits denied")).toBeNil()
    expect(r.primary[1]).toBe("Reckless Rage is held: its shield does nothing")
    expect(part(r, "rarity credit removed") < 0).toBeTrue()
    r = score("(ECHO) Shattered Glass", nil, nil, { "Shattered Glass" })
    expect(part(r, "hits denied")).toBeNil()
    expect(table.concat(r.primary, " "):find("this echo adds", 1, true)).toBeNil()
    ataxiaWades.offence = function() return nil, 0 end
    r = score("Shattered Glass")
    expect(part(r, "rarity credit removed")).toBeNil()            -- no data is no reason to rank it lower
    expect(part(r, "hits denied")).toBeNil()
    expect(r.primary[1]:find("not known yet", 1, true) ~= nil).toBeTrue()
  end)
  it("Forgeweaver: the cut of our depth on the scale of resistance to all damage, the magic loss charged once", function()
    data()
    local r = score("Forgeweaver")
    local pts, why = part(r, "less damage taken")
    expect(pts).toBe(106)                                          -- 11.77% x 9: the row from ripple 31
    expect(why).toBe("full plate: 12% less damage taken")
    expect(part(r, "Magical weakness")).toBeNil()
    expect(table.concat(r.effects, "|"):find("-10% Magical resist", 1, true) ~= nil).toBeTrue() -- the screen still says it
    expect(part(score("Forgeweaver", nil, 5), "less damage taken")).toBe(129)                    -- 14.28%: ripple 5 has the first row
    ins.armour.Serpent[3].n = 12                                   -- too few ripples: the row before it
    expect(part(score("Forgeweaver"), "less damage taken")).toBe(116)
    ins.armour.Serpent[1].n, ins.armour.Serpent[2].n = 2, 2        -- no row with enough: no points, and the magic loss stays
    expect(part(score("Forgeweaver"), "less damage taken")).toBeNil()
    expect(part(score("Forgeweaver"), "Magical weakness") < 0).toBeTrue()
  end)

  -- v4.7.845, the maintainer, asked which of the two LEVI takes first: "Roll hide, its overall more impactful".
  it("Roll Hide stands above Forgeweaver, for each class, ripple and order, also when the plate stops more", function()
    local function first(class, ripple, bands, have)
      held = {}
      for _, n in ipairs(have or {}) do held[n] = true end
      gmcp.Char.Status.class = class
      M.run = { active = true, ripple = ripple, pendingMonsters = {}, lastOffered = {} }
      return M.rankOffer({ "Forgeweaver", "Roll Hide", "Power Up" }, M._advisorContext(), W, bands)[1].name
    end
    data()
    ataxia.armour.classArmourType.Magi = "cloth"
    ins.armour.Magi = { group(1, 116, true, { 0, -.31 }) }           -- more than any class of ours: 279 points
    for _, class in ipairs({ "Serpent", "Runewarden", "Bard", "Magi", "Monk" }) do
      for _, ripple in ipairs({ 1, 20, 47 }) do
        for _, bands in ipairs({ true, false }) do expect(first(class, ripple, bands)).toBe("Roll Hide") end
      end
    end
    expect(part(score("Roll Hide"), "sheds every follower")).toBe(126)               -- 106 for our plate from ripple 31, and 20 above it
    expect(part(score("Roll Hide", "Runewarden"), "sheds every follower")).toBe(120) -- plate is worn already
    expect(part(score("Roll Hide", nil, 47, { "Roll Hide" }), "sheds every follower")).toBeNil()
    expect(first("Serpent", 47, true, { "Roll Hide" })).toBe("Forgeweaver")          -- we hold it: the plate is next
    ataxiaWades = nil
    expect(first("Serpent", 47, true)).toBe("Roll Hide")
  end)

  it("no cut for full plate wearers, for no data, and none twice", function()
    data()
    expect(M.forgeweaverCut("Runewarden", 47)).toBeNil()
    expect(part(score("Forgeweaver", "Runewarden"), "Magical weakness") < 0).toBeTrue()
    expect(M.forgeweaverCut("Magi", 47)).toBeNil()
    expect(M.forgeweaverCut(nil, 47)).toBeNil()
    expect(part(score("Forgeweaver", nil, 47, { "Forgeweaver" }), "less damage taken")).toBeNil()
    ataxia.armour.config = { forgeweaver = false }                 -- `armour forgeweaver off`: the armour stays
    expect(M.forgeweaverCut("Serpent", 47)).toBeNil()
    ataxia.armour.config = nil
    ataxiaWades = nil
    expect(M.forgeweaverCut("Serpent", 47)).toBeNil()
    expect(part(score("Forgeweaver"), "Magical weakness") < 0).toBeTrue()
  end)

  it("an armour that was not captured gets the smallest gain, and says so", function()
    data()
    local pts, why = part(score("Forgeweaver", "Bard"), "less damage taken")
    expect(pts).toBe(91)
    expect(why:find("at least: your armour was not captured", 1, true) ~= nil).toBeTrue()
  end)

  it("cloth: the plate's gain counts once, not again as a class fit", function()
    data()
    ataxia.armour.classArmourType.Magi = "cloth"
    ins.armour.Magi = { group(1, 116, false, { .4, -.0734 }) }
    expect(part(score("Forgeweaver", "Magi"), "less damage taken")).toBe(66)
    expect(part(score("Forgeweaver", "Magi"), "fits magi")).toBeNil()
    ataxia.armour.config = { forgeweaver = false }                   -- nobody wears it: neither the cut nor the fit
    local off = score("Forgeweaver", "Magi")
    ataxia.armour.config = nil
    expect(part(off, "less damage taken")).toBeNil()
    expect(part(off, "fits magi")).toBeNil()
    ins.armour.Magi = nil
    expect(part(score("Forgeweaver", "Magi"), "fits magi")).toBe(30) -- no numbers: the class fit, as before
  end)

  it("an echo adds a step also when our wades measured the boon, and Oracle reads the screen", function()
    data()
    local d = ins.boon_usage.Serpent.denial
    d.held_n, d.held_procs, d.held_hits, d.held_atk = 6, 17, 265, 180
    expect(part(score("Fae-Lapse"), "hits denied")).toBe(35)       -- 17/265 x 0.6 x 9 points a percent
    expect(part(score("(ECHO) Fae-Lapse", nil, 47, { "Fae-Lapse" }), "hits denied")).toBe(17) -- half a copy: 10% to 15%
    expect(part(score("Oracle"), "hits denied")).toBe(27)
    expect(part(score("(ECHO) Oracle", nil, 47, { "Oracle" }, "attacks against you have a 6% chance to fully miss."), "hits denied")).toBe(27)
  end)

  it("what speaks for a boon comes before what it costs", function()
    local out = {}
    for _, p in ipairs(M.reasonOrder({ { pts = -60, why = "cost" }, { pts = 5, why = "small" }, { pts = 30, why = "big" } })) do out[#out + 1] = p.why end
    expect(table.concat(out, ";")).toBe("big;small;cost")
    expect(#M.reasonOrder(nil)).toBe(0)
  end)

  it("Fae-Lapse: 0.6 of a hit a proc; an echo counts for its step alone", function()
    data()
    local first = part(score("Fae-Lapse"), "hits denied")
    expect(first >= 30 and first <= 36).toBeTrue()                 -- about 6% x 0.6 x 9
    local echo = part(score("(ECHO) Fae-Lapse", nil, 47, { "Fae-Lapse" }), "hits denied")
    expect(echo > 0 and echo < first).toBeTrue()                   -- 10% to 15%: less than the first 10%
  end)
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
