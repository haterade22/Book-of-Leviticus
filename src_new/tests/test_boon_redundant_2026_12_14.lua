-- 014: a REDUNDANT boon (does nothing for us now) is red, "do not take", never the RECOMMEND, and last (the maintainer, 2026-12-14:
-- "it should be RED or do not choose as we have a boon that already sheds the followers"). Bands on and off. Also the death cape's
-- pick (021) on an all-redundant screen, and a blocked boon (cannot be claimed) below a redundant one (can be claimed).
require("mock_mudlet")
local GLOBALS = { "ataxia", "ataxiaTemp", "gmcp", "ataxiaWades", "ataxia_bracers", "mnemRollHide", "mnemTerrorSkies", "ataxiaCape", "ataxiaBasher", "cecho",
  "getEpoch" }
local before = {}
for _, n in ipairs(GLOBALS) do before[n] = _G[n] end
local function set(name, value) _G[name] = value end
local M, W
local dir = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/"
local setupOk, setupErr = pcall(function()
  set("ataxia", { settings = {}, mnemosyne = {} })
  set("ataxiaTemp", {})
  set("ataxiaBasher", nil)
  set("gmcp", { Char = { Status = { class = "Serpent" }, Vitals = {} } })
  set("ataxiaWades", { insights = function() return {} end, offence = function() return nil, 0 end })
  set("ataxia_bracers", function() return true end)
  set("mnemRollHide", nil)
  set("mnemTerrorSkies", nil)
  set("ataxiaCape", nil)
  set("getEpoch", function() return 1000 end)
  for _, f in ipairs({ "010_Boon_Seed.lua", "004_Parsers.lua", "011_Bonuses.lua", "014_Boon_Advisor.lua", "015_Boon_Combos.lua",
                       "021_Death_Cape.lua" }) do
    dofile(dir .. f)
  end
  M, W = ataxia.mnemosyne, ataxia.mnemosyne.BOON_WEIGHTS
  M.history = { boonLibrary = M.BOON_SEED }
  M.boonInfo = function(name) return M.BOON_SEED[name] end
  M.rarityBadge = function(r) return "[" .. tostring(r) .. "] " end
  -- The swarm's own checks (009 is not loaded here): wall on, shed by the two boons' latches.
  M.swarm = { _bracers = function() return true end, _icewallOn = function() return true end,
    _shedsPursuers = function() return mnemRollHide == true or mnemTerrorSkies == true end }
end)
local function ctx(held) return { class = "Serpent", held = held or {}, immune = { clumsiness = true }, cats = {}, resists = {}, ripple = 31 } end
local function names(ranked) local t = {} for i, r in ipairs(ranked) do t[i] = r.name end return table.concat(t, ",") end
local function find(ranked, n) for _, r in ipairs(ranked) do if r.name == n then return r end end end
local function last(ranked) return ranked[#ranked] end
local function has(s, w) return s:find(w, 1, true) ~= nil end

local realCecho = _G.cecho
local function capture(list, c, bands)
  local out = {}
  local realEcho, realRank, realCtx = M.echo, M.bandRankOn, M._advisorContext
  _G.cecho = function(s) out[#out + 1] = s end
  M.echo = function(s) out[#out + 1] = s end
  M.bandRankOn = function() return bands, "setting" end
  M._advisorContext = function() return c end
  local ok, err = pcall(M.offerSummary, list, { noRecord = true })
  _G.cecho, M.echo, M.bandRankOn, M._advisorContext = realCecho, realEcho, realRank, realCtx
  assert(ok, err)
  return table.concat(out, "\n")
end
-- Synthetic scored rows, through the real ranking: the scorer is stubbed for the call.
local function rankRows(rows, bands)
  local real = M.scoreBoon
  M.scoreBoon = function(n)
    local s = rows[n]
    return { name = n, score = s.score, parts = {}, rec = {}, conflicts = {}, effects = {}, flags = {}, rates = {},
      redundant = s.redundant, blocked = s.blocked, restore = s.restore }
  end
  local list = {}
  for n in pairs(rows) do list[#list + 1] = n end
  table.sort(list)
  local ok, ranked = pcall(M.rankOffer, list, ctx(), W, bands)
  M.scoreBoon = real
  assert(ok, ranked)
  return ranked
end

describe("the setup", function()
  it("loaded", function() expect(setupErr).toBe(nil) end)
end)

for _, bands in ipairs({ true, false }) do
  local arm = bands and "bands on" or "bands off"
  describe("redundant boons, " .. arm, function()
    for _, shedder in ipairs({ "Roll Hide", "Terror of the Skies" }) do
      it("Maklak's Promise with " .. shedder .. " held is redundant, never recommended, and printed red", function()
        local c = ctx({ [shedder] = true })
        local list = { "Maklak's Promise", "Heroic Strength", "Stout" }
        local ranked = M.rankOffer(list, c, W, bands)
        expect(find(ranked, "Maklak's Promise").redundant ~= nil).toBeTrue()
        expect(M.recommendOf(ranked).name ~= "Maklak's Promise").toBeTrue()
        local text = capture(list, c, bands)
        expect(has(text, "DO NOT TAKE")).toBeTrue()
        expect(has(text, "<indian_red>Maklak's Promise")).toBeTrue()
        expect(has(text, "do not take: Roll Hide or Terror of the Skies already sheds the followers")).toBeTrue()
        expect(has(text, "<green>RECOMMEND<reset> <gold>Maklak")).toBeFalse()
      end)
    end
    it("Maklak's Promise with no Bracers of Frost, or the icewall off, is redundant", function()
      local c = ctx()
      M.swarm._bracers = function() return nil end
      local r = find(M.rankOffer({ "Maklak's Promise", "Stout" }, c, W, bands), "Maklak's Promise")
      M.swarm._bracers = function() return true end
      expect(r.redundant ~= nil).toBeTrue()
      M.swarm._icewallOn = function() return false end
      r = find(M.rankOffer({ "Maklak's Promise", "Stout" }, c, W, bands), "Maklak's Promise")
      M.swarm._icewallOn = function() return true end
      expect(r.redundant ~= nil).toBeTrue()
    end)
    it("Maklak's Promise without those boons is normal", function()
      local c = ctx()
      local mk = find(M.rankOffer({ "Maklak's Promise", "Heroic Strength" }, c, W, bands), "Maklak's Promise")
      expect(mk.redundant).toBe(nil)
      expect(has(capture({ "Maklak's Promise", "Heroic Strength" }, c, bands), "DO NOT TAKE")).toBeFalse()
    end)
    it("Death's Demise beside Gravedigger is redundant", function()
      local r = find(M.rankOffer({ "Death's Demise", "Stout" }, ctx({ Gravedigger = true }), W, bands), "Death's Demise")
      expect(r.redundant ~= nil).toBeTrue()
    end)
    it("an immunity we already hold, offered again, is redundant", function()
      local c = ctx()   -- clumsiness immune
      local ranked = M.rankOffer({ "Adroit", "Heroic Strength" }, c, W, bands)
      expect(find(ranked, "Adroit").redundant ~= nil).toBeTrue()
      expect(M.recommendOf(ranked).name).toBe("Heroic Strength")
      expect(has(capture({ "Adroit", "Heroic Strength" }, c, bands), "<indian_red>Adroit")).toBeTrue()
    end)
    it("an immunity boon with another effect is NOT redundant, though its immunity is held (Fluid Form)", function()
      local c = ctx()
      c.immune.dehydration = true
      local r = find(M.rankOffer({ "Fluid Form", "Stout" }, c, W, bands), "Fluid Form")
      expect(r.redundant).toBe(nil)
      expect(r.band == nil or r.band ~= 0).toBeTrue()
      expect(has(capture({ "Fluid Form", "Stout" }, c, bands), "DO NOT TAKE")).toBeFalse()
    end)
    it("a boon granting two immunities, we hold one, is NOT redundant; holding both makes it redundant", function()
      local c = ctx()
      c.immune.lethargy = true
      expect(find(M.rankOffer({ "Energetic", "Stout" }, c, W, bands), "Energetic").redundant).toBe(nil)
      c.immune.weariness = true
      local rf = M.comboFeeds   -- Energetic really is a combo component (010): not for this check
      M.comboFeeds = function() return {} end
      local ok, r = pcall(function() return find(M.rankOffer({ "Energetic", "Stout" }, c, W, bands), "Energetic") end)
      M.comboFeeds = rf
      assert(ok, r)
      expect(r.redundant ~= nil).toBeTrue()
    end)
    it("an immunity combo component is NOT redundant while it feeds a combo", function()
      local c = ctx()
      c.immune.lethargy, c.immune.weariness = true, true
      local rf, rp, ru = M.comboFeeds, M.comboProgress, M.comboIsUnlock
      M.comboFeeds = function(n) return n == "Energetic" and { "Some Reward" } or {} end
      M.comboProgress = function() return { have = 1, need = 3, complete = false } end
      M.comboIsUnlock = function() return false end
      local ok, r = pcall(function() return find(M.rankOffer({ "Energetic", "Stout" }, c, W, bands), "Energetic") end)
      M.comboFeeds, M.comboProgress, M.comboIsUnlock = rf, rp, ru
      assert(ok, r)
      expect(r.redundant).toBe(nil)
    end)
    it("a high-scoring redundant row still sorts below a low-scoring usable one", function()
      local ranked = rankRows({ Redundant = { score = 100, redundant = "does nothing" }, Usable = { score = 5 } }, bands)
      expect(names(ranked)).toBe("Usable,Redundant")
      expect(M.recommendOf(ranked).name).toBe("Usable")
    end)
    it("Restoration sorts above a redundant boon; a mere cost is not redundant", function()
      local c = ctx({ ["Roll Hide"] = true })
      local ranked = M.rankOffer({ "Maklak's Promise", "Restoration", "Deliquesce" }, c, W, bands)
      expect(find(ranked, "Restoration").redundant).toBe(nil)
      expect(find(ranked, "Deliquesce").redundant).toBe(nil)
      expect(names(ranked):match("Maklak's Promise$") ~= nil).toBeTrue()
    end)
    it("a blocked boon (cannot be claimed) sorts below a redundant one (can), which is the least bad", function()
      local ranked = rankRows({ Conflict = { score = -80, blocked = "conflicts with X" },
                                Redundant = { score = 10, redundant = "does nothing" } }, bands)
      expect(names(ranked)).toBe("Redundant,Conflict")
      local best, _, allBlocked = M.recommendOf(ranked)
      expect(best.name).toBe("Redundant")
      expect(allBlocked).toBeTrue()
    end)
    it("the same order when the blocked boon has the better points", function()
      local ranked = rankRows({ Conflict = { score = 50, blocked = "conflicts with X" },
                                Redundant = { score = -10, redundant = "does nothing" } }, bands)
      expect(names(ranked)).toBe("Redundant,Conflict")
    end)
    it("every option redundant: one line, no green RECOMMEND; Restoration is recommended when offered", function()
      local c = ctx({ ["Roll Hide"] = true })
      local text = capture({ "Maklak's Promise", "Adroit" }, c, bands)
      expect(has(text, "Every option is redundant")).toBeTrue()
      expect(has(text, "least bad: <gold>Maklak's Promise")).toBeTrue()
      expect(has(text, "RECOMMEND")).toBeFalse()
      expect(has(text, "<cyan>BOON REROLL")).toBeTrue()
      local ranked = M.rankOffer({ "Maklak's Promise", "Adroit", "Restoration" }, c, W, bands)
      expect(M.recommendOf(ranked).name).toBe("Restoration")
    end)
    it("the death cape claims the least bad option on an all-redundant screen, and never a worse one", function()
      local c = ctx({ ["Roll Hide"] = true })
      M.run = { lastOffered = { "Maklak's Promise", "Adroit" } }
      local realRank, realCtx = M.bandRankOn, M._advisorContext
      M.bandRankOn = function() return bands, "setting" end
      M._advisorContext = function() return c end
      local ok, name = pcall(ataxiaCape.recommendation)
      M.run, M.bandRankOn, M._advisorContext = nil, realRank, realCtx
      assert(ok, name)
      expect(name).toBe("Maklak's Promise")
    end)
  end)
end

describe("teardown", function()
  it("restores every global it replaced", function()
    for _, n in ipairs(GLOBALS) do _G[n] = before[n] end
    for _, n in ipairs(GLOBALS) do expect(_G[n] == before[n]).toBeTrue() end
  end)
end)

describe("M._onlyImmunities reads the whole description", function()
  it("only immunity clauses count; a number or another effect word in a clause voids it", function()
    expect(M._onlyImmunities("You are immune to the clumsiness affliction.")).toBeTrue()
    expect(M._onlyImmunities("You are immune to lethargy and weariness.")).toBeTrue()
    expect(M._onlyImmunities("You are immune to lethargy and 5% faster.")).toBeFalse()          -- a number
    expect(M._onlyImmunities("You are immune to lethargy and regenerate faster.")).toBeFalse()  -- an effect word
  end)
end)
