-- test_mantle_fitness_2026_12_21.lua -- v4.7.789, two asks of the maintainer (2026-12-21):
--   the mantle of the Hunter's Avatar "should be highlighted and tracked and timed to identify the cooldown" (trigger 158,
--   mnemosyne/004 M.onMantle, M.mantleNext);
--   Splendour and Miracle work through the class cure, and FITNESS cures only asthma, which Oxygenated ends (014 M._fitnessPair).
-- The REAL trigger, parsers and advisor run. The game line: kb/raw/live/2026-12-21_splendour-cards-mantle.txt.
local before = {}
for k, v in pairs(_G) do before[k] = v end

local TL = dofile("src_new/tests/trigger_lib.lua")
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/158_Mantle_Flares.lua"
local MANTLE = "Your mantle of power flares about you, annihilating the impurities of form."

local clock, said, lit = 70000, {}, {}
getEpoch = function() return clock end
cecho = function(t) said[#said + 1] = tostring(t) end
ataxiaEcho = cecho
send = function() end
leviHighlight = function(f) lit[#lit + 1] = f end
gmcp = { Char = { Status = { class = "Runewarden" }, Vitals = {} }, Room = { Info = { num = 1 } } }
ataxia = { settings = { separator = ";" }, vitals = { hpp = 100 }, afflictions = {}, defences = {} }
ataxiaBasher = { inMnemosyne = true }
ataxiaTemp = { class = "Runewarden" }
affed = function(a) return ataxia.afflictions[a] == true end

local ok, err = pcall(function()
  for _, p in ipairs({ "can(x)/003_Lock_breakers.lua", "mnemosyne/004_Parsers.lua", "mnemosyne/010_Boon_Seed.lua", "mnemosyne/014_Boon_Advisor.lua" }) do
    dofile(SCR .. p)
  end
  local M = ataxia.mnemosyne

  describe("the mantle of the Hunter's Avatar", function()
    local function flare()
      expect(TL.anyMatches(TL.patterns(TRIG), MANTLE)).toBeTrue()
      said, line, matches = {}, MANTLE, { MANTLE }
      dofile(TRIG)
      return table.concat(said)
    end
    it("the real line is marked as a cure and counted, and the beat is 16 s", function()
      lit = {}
      ataxiaTemp.mnemMantle = nil
      expect(M.mantleNext()).toBeNil()
      expect(flare():find("[cure 1, next beat in 16 s]", 1, true) ~= nil).toBeTrue()
      expect(lit[1]).toBe("good")
      clock = clock + 16
      expect(flare():find("[cure 2, next beat in 16 s]", 1, true) ~= nil).toBeTrue()
    end)
    it("a beat with nothing to cure is silent: the time still runs from the last flare", function()
      clock = clock + 5
      expect(M.mantleNext()).toBe(11)
      clock = clock + 16
      expect(M.mantleNext()).toBe(11)
    end)
    it("the run's end forgets it", function()
      M.clearBoonFlags()
      expect(M.mantleNext()).toBeNil()
    end)
  end)

  -- Both hidden lists were asked at the same ripple line, and each reads rows and answers a pager (the review of v4.7.789).
  describe("a ripple line asks ELIXSUM and LDECK LIST one after the other", function()
    it("one goes at once, the other 3 s later", function()
      local realSend, realTimer, realTrig, realKill = send, tempTimer, tempRegexTrigger, killTimer
      local asked, timers = {}, {}
      send = function(c) if c == "elixsum" or c == "ldeck list" then asked[#asked + 1] = c end end
      tempTimer = function(s, f) timers[#timers + 1] = { at = clock + (tonumber(s) or 0), f = f }; return #timers end
      killTimer = function(id) if timers[id] then timers[id].f = nil end return true end
      tempRegexTrigger = function() return 1 end
      ldm = { deck = { Matic = { charges = 0, max_charges = 3 } }, state = {} }
      ldm.quiet = function() return ldm.state.quietAt ~= nil and clock - ldm.state.quietAt < 10 end
      ataxiaTemp.cureAsk, ataxiaTemp.supplies = nil, nil
      dofile(SCR .. "basher/010_Mnemosyne_Legend_Deck.lua")
      dofile(SCR .. "mnemosyne/025_Supplies.lua")
      dofile(SCR .. "mnemosyne/029_Cure_Watch.lua")
      ataxiaBasher.mnemLdeck.enabled = true
      M.run = { active = false }
      M._climbOpen = function() return { paused = true } end -- a stilled climb: M.onRipple ends below the two askers
      M.onRipple("7")
      expect(table.concat(asked, "|")).toBe("elixsum")
      expect(type(ataxiaTemp.cureAsk)).toBe("table")
      ataxiaTemp.cureAsk = nil -- its answer is in
      clock = clock + 3
      for i = 1, #timers do
        local t = timers[i]
        if t.f and t.at <= clock then local f = t.f; t.f = nil; f() end
      end
      expect(table.concat(asked, "|")).toBe("elixsum|ldeck list")
      -- and the other way round: the deck's list is on its way when the ripple line comes
      ataxiaTemp.cureAskAt, ataxiaTemp.cureAsk, asked = nil, nil, {}
      M.onRipple("8")
      expect(#asked).toBe(0)
      ldm.state.quietAt = nil
      clock = clock + 4
      for i = 1, #timers do
        local t = timers[i]
        if t.f and t.at <= clock then local f = t.f; t.f = nil; f() end
      end
      expect(table.concat(asked, "|")).toBe("elixsum")
      send, tempTimer, tempRegexTrigger, killTimer = realSend, realTimer, realTrig, realKill
    end)
  end)

  describe("the FITNESS pair on the boon screen", function()
    local function row(name, held, class)
      ataxiaTemp.class = class or "Runewarden"
      return M.scoreBoon(name, { held = held, immune = {}, class = "runewarden", run = {} }, M.BOON_WEIGHTS)
    end
    local WHY = "FITNESS cures only asthma, and Oxygenated makes us immune to it"
    it("Splendour or Miracle with Oxygenated held does nothing for a FITNESS class", function()
      expect(row("Splendour", { Oxygenated = true }).redundant).toBe(WHY)
      expect(row("Miracle", { Oxygenated = true }).redundant).toBe(WHY)
    end)
    it("Oxygenated with one of them held says what it ends, and stays a boon of its own", function()
      local r = row("Oxygenated", { Splendour = true })
      expect(table.concat(r.flags, "|"):find("it ends our FITNESS, and Splendour with it", 1, true) ~= nil).toBeTrue()
      expect(r.redundant).toBeNil()
    end)
    it("nothing without the other boon, and nothing for a class whose cure is not FITNESS", function()
      expect(row("Splendour", {}).redundant).toBeNil()
      expect(row("Splendour", { Oxygenated = true }, "Serpent").redundant).toBeNil()
      expect(M._fitnessPair("Oxygenated", {})).toBeNil()
    end)
  end)

  describe("the rarities by the game's own list (2026-12-21)", function()
    for name, want in pairs({ ["Lady Luck's Legacy"] = "legendary", ["Mana Powered"] = "legendary", ["Homebound"] = "uncommon", ["Splendour"] = "rare", ["Luck of Spades"] = "rare" }) do
      it(name .. " is " .. want, function()
        local r = M.BOON_SEED[name] or (M.BOON_COMBO_RECIPES or {})[name]
        expect(r and r.rarity).toBe(want)
      end)
    end
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
