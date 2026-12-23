-- test_combo_completes_2026_12_22.lua -- v4.7.822: the last part of a combo counts with the free boon it gives (mnemosyne/014).
--
-- User, 2026-12-22, about the boon screen of ripple 66: "I would weigh higher the completing the one combo boon needed to unblock the combo
-- boon over Aurum scales". The screen (OURS, 2026-12-22_154314, 15:51:32): Borrowed Power, Battlemaster's Fury, Candour, Elixir Addict,
-- Aurum Scales, Restoration. Elixir Addict was the last part of Physical Stimulant; the game gave it with the claim (15:52:30).
-- REAL code: mnemosyne/004, 007, 010, 011, 014, 015. One Lua state: every global is restored at the end.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()
ataxia = { settings = {}, mnemosyne = {}, vitals = {}, afflictions = {} }
ataxiaBasher, ataxiaTemp = { inMnemosyne = true }, {}
ataxiaWades, ataxiaCape = nil, nil
gmcp = { Char = { Status = { class = "Runewarden" }, Vitals = { hp = 7000, maxhp = 7500, mp = 6000, maxmp = 6500 } } }
getEpoch = function() return 5000 end
for _, f in ipairs({ "004_Parsers", "007_History", "010_Boon_Seed", "011_Bonuses", "014_Boon_Advisor", "015_Boon_Combos" }) do
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/" .. f .. ".lua")
end
local M = ataxia.mnemosyne
local W = M.BOON_WEIGHTS
local held = {}
M._heldBoons = function() return held end

local function score(name, have)
  held = {}
  for _, n in ipairs(have or {}) do held[n] = true end
  M.run = { active = true, ripple = 66, pendingMonsters = {}, lastOffered = {} }
  local ctx = M._advisorContext()
  local r = M.scoreBoon(name, ctx, W)
  r.redundant = M.redundantOf(r)
  local band, inner, info = M.bandOf(r, ctx, W, nil)
  return { r = r, band = band, inner = inner, info = info }
end
local TWO = { "Healing Metabolism", "Tainted Grail" }
-- One recipe of our own beside the seed's: `last` completes `reward`.
local function recipe(reward, last, fn)
  local feeds, prog, unlock = M.comboFeeds, M.comboProgress, M.comboIsUnlock
  M.comboIsUnlock = function() return false end
  M.comboFeeds = function(n) return n == last and { reward } or {} end
  M.comboProgress = function(rw) return { reward = rw, have = 1, need = 2, missing = { last }, complete = false } end
  local okR, errR = pcall(fn)
  M.comboFeeds, M.comboProgress, M.comboIsUnlock = feeds, prog, unlock
  if not okR then error(errR, 0) end
end

describe("the last part of a combo (v4.7.822)", function()
  it("ripple 66: Elixir Addict, which gives Physical Stimulant, goes above Aurum Scales", function()
    local addict = score("Elixir Addict", TWO)
    expect(addict.r.gives and addict.r.gives.name).toBe("Physical Stimulant")
    expect(addict.info.costly).toBeNil()
    expect(M.harmOf(addict.r)).toBeNil() -- autopick and the cape may take it too
    local best = 0
    for _, n in ipairs({ "Borrowed Power", "Battlemaster's Fury", "Candour", "Aurum Scales", "Restoration" }) do
      local o = score(n, TWO)
      best = math.max(best, o.band * 1000 + o.inner)
      expect(o.r.gives).toBeNil()
    end
    expect(addict.band * 1000 + addict.inner).toBeGreaterThan(best)
  end)
  it("without the other parts it is Costly as before", function()
    local a = score("Elixir Addict", { "Tainted Grail" })
    expect(a.band).toBe(0.5); expect(a.r.gives).toBeNil()
    expect(M.harmOf(a.r)).toBe("it costs healing from moss and potash")
  end)
  it("the text keeps its start, which other code reads", function()
    local a, text = score("Elixir Addict", TWO), nil
    for _, p in ipairs(a.r.parts) do if p.why:find("^COMPLETES the Physical Stimulant combo") then text = p end end
    expect(text ~= nil).toBeTrue()
    expect(text.pts).toBeGreaterThan(W.comboCompletes - 1)
  end)
  it("a legendary free boon counts with its own points and lifts the pick to band 4, never to 5", function()
    recipe("It All Ogre Now", "Aurum Scales", function()
      local a = score("Aurum Scales")
      expect(a.band).toBe(4)
      expect(a.r.score).toBeGreaterThan(score("It All Ogre Now").r.score)
    end)
    recipe("Gravedigger", "Aurum Scales", function() expect(score("Aurum Scales").band).toBe(4) end)
  end)
  it("a free boon with a permanent affliction makes the pick Costly, and no automatic claim takes it", function()
    recipe("Hot Mess", "Aurum Scales", function()
      expect(M.harmOf(score("Hot Mess").r) ~= nil).toBeTrue()
      local a = score("Aurum Scales")
      expect(a.band).toBe(0.5)
      expect(M.harmOf(a.r):find("Hot Mess", 1, true) ~= nil).toBeTrue()
    end)
  end)
  it("a free boon that would lock us is refused with its last part: nobody can decline it", function()
    recipe("Meathead", "Aurum Scales", function()
      local a = score("Aurum Scales")
      expect(a.r.blocked ~= nil).toBeTrue(); expect(a.band).toBe(0)
    end)
  end)
  it("a free boon that conflicts with what we hold lifts nothing", function()
    recipe("Gravedigger", "Candour", function()
      local plain = score("Candour").band
      local a = score("Candour", { "Death's Demise" })
      expect(a.band).toBeGreaterThan(0)
      expect(a.band < 4).toBeTrue()
      expect(plain).toBe(4)
    end)
  end)
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
