-- test_basher_replay_2026_12_22.lua -- one-shot pieces are replayed before their lockout holds them (v4.7.809)
--
-- A basher round is rebuilt about each 0.5 s and sent as `queue addclearfull ...`. A piece that was
-- refused off balance is held by the game, and the next rebuild deletes it unless it carries the piece
-- again. Each class below: two builds 0.5 s apart off balance both carry the piece; after its landing,
-- its defence or its window they do not, and the old lockout still counts from the first try.
--
-- Loads the real basher/002. Files share ONE Lua state: every global touched is restored at the end.

require("mock_mudlet")

local NAMES = { "target", "ataxia", "ataxiaBasher", "ataxiaTemp", "ataxiaTables", "gmcp", "getEpoch", "shaman",
  "blademaster", "curseCharge", "swiftcursing", "tempTimer", "ataxiaWhy",
  "ataxiaBasher_towerBoon", "ataxiaBasher_boonWhy", "ataxiaBasher_brHold", "ataxiaBasher_brCommit",
  "ataxiaBasher_brBlocked", "ataxiaBasher_assembleBattlerage", "ataxiaBasher_classRiderHeld",
  "ataxiaBasher_shinNow", "ataxiaBasher_infoHp", "ataxiaBasher_safeHp", "ataxiaBasher_safeHpp",
  "ataxiaBasher_bmAugmentWatch", "ataxia_numbCooling", "ataxiaBasher_targetHpPct",
  "psionRoth", "psionRazorClarity", "psionBloodletter", "psionPanoply", "psionProphet", "psionEarthquake",
  "psionPsiwave", "infNecroticAura", "mnemApostatic", "mnemDivineThunder", "mnemIcyHeart",
  "mnemSenselessFlurry", "mnemThriceCursed", "dwFlashforward" }
local saved = {}
for _, n in ipairs(NAMES) do saved[n] = _G[n] end

local ok, err = pcall(function()
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/basher/002_Class_Bashing.lua")

  local realPsionBr = ataxiaBasher_psionBattlerage
  local clock, held = 700000, nil
  getEpoch = function() return clock end
  ataxiaWhy = nil
  ataxiaBasher_towerBoon = function(flag) return flag and true or false end
  ataxiaBasher_boonWhy = function(_, why) return why end
  ataxiaBasher_brHold = function() return false end
  ataxiaBasher_brCommit = function(x) return x or "" end
  ataxiaBasher_brBlocked = function() return false end
  ataxiaBasher_assembleBattlerage = function() return "" end
  ataxiaBasher_classRiderHeld = function() return held end
  ataxiaBasher_infoHp = function() return 100 end
  ataxiaBasher_safeHp, ataxiaBasher_safeHpp, ataxiaBasher_targetHpPct = nil, nil, nil
  ataxiaBasher_bmAugmentWatch, ataxia_numbCooling = nil, nil
  ataxiaBasher_psionBattlerage = function() return "" end

  local function has(cmd, s) return cmd ~= nil and cmd:find(s, 1, true) ~= nil end
  local function vit(bal, eq)
    gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = bal and "1" or "0", eq and "1" or "0"
  end

  local function reset()
    clock, held, target = clock + 1000, nil, 7
    ataxia = { settings = { separator = ";", sipping = {} }, defences = { secondskin = true, psitranscend = true },
      vitals = { hp = 1000, maxhp = 1000, hpp = 100, rage = 0, mp = 3000, form = "Rain" },
      mnemosyne = { _denizenCount = function() return 1 end } }
    ataxiaBasher = { shielded = false, enabled = true, battlerage = { Shaman = { raze = "RAZE" }, Blademaster = { raze = "RAZE" } } }
    ataxiaTemp = {}
    ataxiaTables = { depthswalker = { age = 100 } }
    gmcp = { Room = { Info = { num = 1, area = "" } }, IRE = { Target = { Info = {} } },
      Char = { Status = { class = "Psion" }, Vitals = {} } }
    shaman = { spiritlore = { bashType = "swiftcurse" }, spiritisbound = function() return false end }
    curseCharge, swiftcursing = 1, false
    psionRoth, psionRazorClarity, psionBloodletter, psionPanoply = nil, nil, nil, nil
    psionProphet, psionEarthquake, psionPsiwave, infNecroticAura = nil, nil, nil, nil
    mnemApostatic, mnemDivineThunder, mnemIcyHeart = nil, nil, nil
    mnemSenselessFlurry, mnemThriceCursed, dwFlashforward = nil, nil, nil
    ataxiaBasher_shinNow = function() return 40 end
  end

  -- One row for each replayed piece. `spends` is the channel that shows the landing.
  local PIECES = {
    { name = "enact wrath", hold = 120, window = 4, spends = "eq",
      arm = function() ataxia.vitals.hpp = 40 end,
      over = function() ataxia.vitals.hpp = 60 end, overName = "health back over the line",
      build = function() return ataxiaBasher_psionBashing() end },
    { name = "psi transcend", hold = 10, window = 4, spends = "eq",
      arm = function() ataxia.defences.psitranscend = nil end,
      over = function() ataxia.defences.psitranscend = true end,
      build = function() return ataxiaBasher_psionBashing() end },
    { name = "weave secondskin", hold = 10, window = 4, spends = "bal",
      arm = function() ataxia.defences.secondskin = nil end,
      over = function() ataxia.defences.secondskin = true end,
      build = function() return ataxiaBasher_psionBashing() end },
    { name = "enact clarity", hold = 12, window = 3, spends = "eq",
      arm = function() psionRazorClarity = true end,
      over = function() ataxia.defences.clarity = true end,
      build = function() return ataxiaBasher_psionBashing() end },
    { name = "enact rupture", hold = 4, window = 3, spends = "eq",
      arm = function() psionBloodletter = true end,
      over = function() ataxiaBasher_psionRuptureSeen(true) end, overName = "its own line",
      build = function() return ataxiaBasher_psionBashing() end },
    { name = "swiftcurse", hold = 3, window = 3, spends = "eq",
      arm = function() end,
      over = function() curseCharge, swiftcursing = 10, false end, overName = "its own line",
      gone = function(cmd) return cmd == "" or has(cmd, "swiftcurse 7 bleed") end,
      build = function() return ataxiaBasher_shamanBashing() end },
    { name = "deathaura", hold = 10, window = 4, spends = "eq",
      arm = function() infNecroticAura = true end,
      over = function() ataxia.defences.deathaura = true end,
      build = function() return ataxiaBasher_infDeathaura(";") end },
    { name = "fling priestess at 7", hold = 20, window = 3, spends = "bal",
      arm = function() mnemApostatic, ataxiaBasher.jesterPriestess = true, true end,
      build = function() return ataxiaBasher_jesterPriestess() end },
    { name = "shin thunderstorm", hold = 4, window = 3, spends = "eq",
      arm = function() mnemDivineThunder = true; ataxia.mnemosyne._denizenCount = function() return 3 end end,
      over = function() clock = clock + 0.1; ataxiaBasher_bmThunderstormConfirm() end, overName = "its own line",
      build = function() return ataxiaBasher_bmShinStorm(";") end },
    { name = "shin blizzard", hold = 4, window = 3, spends = "eq",
      arm = function() mnemIcyHeart = true; ataxia.mnemosyne._denizenCount = function() return 3 end end,
      over = function() ataxiaBasher_shinNow = function() return 10 end end, overName = "the shin spent",
      build = function() return ataxiaBasher_bmShinStorm(";") end },
    { name = "numb", hold = 5, window = 4, spends = "eq",
      arm = function() mnemSenselessFlurry = true end,
      over = function() ataxia.defences.numbness = true end,
      build = function() return ataxiaBasher_senselessFlurryNumb() end },
    { name = "chrono blur", hold = 8, window = 4, spends = "eq",
      arm = function() dwFlashforward = true end,
      over = function() ataxia.defences.blur = true end,
      build = function() return ataxiaBasher_dwFlashforward(";") end },
  }

  for _, p in ipairs(PIECES) do
    local function carries() -- as assembleAttack does it: the build, then the note
      local cmd = p.build()
      ataxiaBasher_piecesNoteBuilt()
      if p.gone then return not p.gone(cmd) end
      return has(cmd, p.name)
    end
    -- `spent` = the channel that the piece spends is down; the other one is the one that refuses.
    local function other() if p.spends == "eq" then vit(false, true) else vit(true, false) end end
    local function spent() if p.spends == "eq" then vit(true, false) else vit(false, true) end end
    local function fresh() reset(); p.arm() end

    describe("replay: " .. p.name, function()
      it("two builds 0.5 s apart off balance both carry it", function()
        fresh(); vit(false, false)
        expect(carries()).toBeTrue()
        clock = clock + 0.5
        expect(carries()).toBeTrue()
        fresh(); other() -- only the other balance is down
        expect(carries()).toBeTrue()
        clock = clock + 0.5
        expect(carries()).toBeTrue()
      end)

      it("it ran (what it spends was up and fell): not again inside its lockout", function()
        fresh(); vit(false, false)
        carries()
        clock = clock + 0.5; vit(true, true)
        expect(carries()).toBeTrue()
        clock = clock + 0.5; spent()
        expect(carries()).toBeFalse()
        clock = clock + 0.5; vit(true, true)
        expect(carries()).toBeFalse()
      end)

      if p.over then
        it((p.overName or "its defence") .. " ends the replay", function()
          fresh(); vit(false, false)
          carries()
          clock = clock + 0.5
          p.over()
          expect(carries()).toBeFalse()
        end)
      end

      it("the window ends it, and the lockout counts from the first try", function()
        fresh(); vit(false, false)
        carries()
        local first = clock
        clock = first + p.window - 0.1
        expect(carries()).toBeTrue()
        if p.hold > p.window then
          clock = first + p.window
          expect(carries()).toBeFalse()
          clock = first + p.hold - 0.1
          expect(carries()).toBeFalse()
        end
        clock = first + p.hold
        expect(carries()).toBeTrue()
      end)

      it("with our balances unknown it is held as before", function()
        fresh()
        expect(carries()).toBeTrue()
        clock = clock + 0.5
        expect(carries()).toBeFalse()
      end)
    end)
  end

  describe("replay: what rides with the piece", function()
    it("a replayed wrath still takes the round's equilibrium: no second rider joins it", function()
      reset(); vit(false, true)
      ataxia.vitals.hpp, psionRazorClarity, ataxia.defences.psitranscend = 40, true, nil
      for _ = 1, 3 do
        local cmd = ataxiaBasher_psionBashing()
        expect(has(cmd, "enact wrath;")).toBeTrue()
        expect(has(cmd, "psi transcend")).toBeFalse()
        expect(has(cmd, "enact clarity")).toBeFalse()
        clock = clock + 0.5
      end
    end)

    it("an escape that owns the equilibrium still holds a replay", function()
      reset(); vit(false, true); ataxia.vitals.hpp = 40
      expect(has(ataxiaBasher_psionBashing(), "enact wrath")).toBeTrue()
      clock, held = clock + 0.5, "an escape"
      expect(has(ataxiaBasher_psionBashing(), "enact wrath")).toBeFalse()
    end)

    it("the secondskin replaces the swing in the replay too", function()
      reset(); vit(false, true); ataxia.defences.secondskin = nil
      ataxiaBasher_psionBashing(); clock = clock + 0.5
      expect(ataxiaBasher_psionBashing()).toBe("weave secondskin")
    end)

    it("the swiftcurse replay is the same command, and one that landed leaves the round empty", function()
      reset(); vit(false, false)
      local a = ataxiaBasher_shamanBashing()
      clock = clock + 0.5
      expect(ataxiaBasher_shamanBashing()).toBe(a)
      expect(a).toBe("stand;wield shield;swiftcurse")
      vit(true, true); clock = clock + 0.5
      expect(ataxiaBasher_shamanBashing()).toBe(a)
      vit(true, false); clock = clock + 0.5
      expect(ataxiaBasher_shamanBashing()).toBe("")
    end)

    it("a blur whose age was paid is not cast again, even before its defence shows", function()
      reset(); vit(true, true); dwFlashforward = true
      expect(ataxiaBasher_dwFlashforward(";")).toBe("chrono blur;")
      clock, ataxiaTables.depthswalker.age = clock + 0.5, 280
      expect(ataxiaBasher_dwFlashforward(";")).toBe("")
    end)

    it("a blur whose age faded in the meantime is still sent again", function()
      reset(); vit(false, true); dwFlashforward, ataxiaTables.depthswalker.age = true, 200
      expect(ataxiaBasher_dwFlashforward(";")).toBe("chrono blur;")
      for _ = 1, 2 do
        clock, ataxiaTables.depthswalker.age = clock + 0.5, ataxiaTables.depthswalker.age - 75
        expect(ataxiaBasher_dwFlashforward(";")).toBe("chrono blur;")
      end
    end)

    local function psionRound()
      local cmd = ataxiaBasher_psionBashing()
      ataxiaBasher_piecesNoteBuilt()
      return cmd
    end
    local function wrathIn() return has(psionRound(), "enact wrath;") end
    it("another round took its place and spent the equilibrium: the wrath is due again", function()
      reset(); vit(false, true); ataxia.vitals.hpp = 40
      expect(wrathIn()).toBeTrue()
      ataxiaBasher_piecesNoteSent("queue addclearfull freestand restore", "the restore round")
      clock = clock + 0.5; vit(true, false)
      expect(wrathIn()).toBeTrue()
      clock = clock + 5; vit(true, true)
      ataxiaBasher_piecesNoteSent("queue addclearfull freestand restore", "the restore round") -- past its window: nothing is known
      expect(wrathIn()).toBeFalse()
    end)
    it("a line that deletes nothing held, and our own attack round, leave the try as it is", function()
      for _, l in ipairs({ { "queue addclear freestand touch shield", "the shield" }, { "queue addclearfull freestand stand", "the attack round" } }) do
        reset(); vit(false, true); ataxia.vitals.hpp = 40
        expect(wrathIn()).toBeTrue()
        ataxiaBasher_piecesNoteSent(l[1], l[2])
        clock = clock + 0.5; vit(true, false)
        expect(wrathIn()).toBeFalse()
      end
    end)
    it("left out AFTER it ran, or before its answer came: not due again", function()
      reset(); vit(false, true); ataxia.vitals.hpp = 40
      wrathIn(); clock = clock + 0.5; vit(true, false)
      ataxiaBasher_piecesNoteSent("cq all", "the flee")
      expect(wrathIn()).toBeFalse()
      reset(); vit(true, true); ataxia.vitals.hpp = 40
      wrathIn(); clock = clock + 0.1
      ataxiaBasher_piecesNoteSent("cq all", "the flee")
      clock = clock + 0.4; vit(true, false)
      expect(wrathIn()).toBeFalse()
    end)
    it("a higher rider takes the equilibrium: the keeper below it is due again", function()
      reset(); vit(false, true); psionRazorClarity, psionBloodletter = true, true
      ataxiaBasher_psionRuptureSeen(true)
      expect(has(psionRound(), "enact clarity;")).toBeTrue()
      clock = clock + 0.5; ataxiaBasher_psionRuptureSeen(false)
      expect(has(psionRound(), "enact rupture;")).toBeTrue()
      clock = clock + 0.5; vit(true, false); ataxiaBasher_psionRuptureSeen(true)
      expect(has(psionRound(), "enact clarity;")).toBeTrue()
      reset(); vit(false, true); ataxia.defences.psitranscend = nil
      expect(has(psionRound(), "psi transcend;")).toBeTrue()
      clock, ataxia.vitals.hpp = clock + 0.5, 40
      expect(has(psionRound(), "psi transcend;")).toBeFalse() -- the wrath's round
      clock, ataxia.vitals.hpp = clock + 0.5, 100; vit(true, false)
      expect(has(psionRound(), "psi transcend;")).toBeTrue()
    end)
    it("built with both balances up and refused: not sent again after 1 s, and the next rider goes", function()
      reset(); vit(true, true); ataxia.vitals.hpp, ataxia.defences.psitranscend = 40, nil
      expect(wrathIn()).toBeTrue()
      clock = clock + 0.5; vit(false, true) -- the weave behind it ran
      expect(wrathIn()).toBeTrue()
      clock = clock + 0.5
      local cmd = psionRound()
      expect(has(cmd, "enact wrath")).toBeFalse()
      expect(has(cmd, "psi transcend;")).toBeTrue()
      reset(); vit(true, true); ataxia.vitals.hpp, ataxia.afflictions = 40, { prone = true } -- the game holds it: no answer yet
      wrathIn(); clock = clock + 1.5
      expect(wrathIn()).toBeTrue()
    end)

    it("health over the line for a moment: the wrath that this round deleted is due again", function()
      reset(); vit(false, true); ataxia.vitals.hpp = 48
      expect(wrathIn()).toBeTrue()
      clock, ataxia.vitals.hpp = clock + 0.5, 60
      expect(wrathIn()).toBeFalse()
      clock, ataxia.vitals.hpp = clock + 5.5, 30; vit(true, true)
      expect(wrathIn()).toBeTrue()
    end)
    it("a priestess card built off balance is never due again before its cooldown; one seen unspent is", function()
      local function card() local cmd = ataxiaBasher_jesterPriestess(); ataxiaBasher_piecesNoteBuilt(); return cmd end
      reset(); vit(false, true); mnemApostatic, ataxiaBasher.jesterPriestess = true, true
      expect(card()).toBe("fling priestess at 7")
      clock = clock + 1.4 -- it ran at 0.6 and no build saw it
      ataxiaBasher_piecesNoteSent("cq all", "the flee")
      clock = clock + 2
      expect(card()).toBe("")
      reset(); vit(true, false); mnemApostatic, ataxiaBasher.jesterPriestess = true, true
      card(); ataxiaBasher_piecesNoteSent("cq all", "the flee")
      clock = clock + 2
      expect(card()).toBe("fling priestess at 7")
    end)
    it("a blur that was paid is not cast again after a `cq all` either", function()
      reset(); vit(true, false); dwFlashforward = true
      ataxiaBasher_dwFlashforward(";"); ataxiaBasher_piecesNoteBuilt()
      clock, ataxiaTables.depthswalker.age = clock + 0.6, 280
      ataxiaBasher_piecesNoteSent("cq all", "the flee")
      expect(ataxiaBasher_dwFlashforward(";")).toBe("")
    end)

    it("the shin augment runs off balance, so it is still sent once", function()
      reset(); vit(false, false)
      local realBoon = bmBladedReflexes
      bmBladedReflexes = true
      local okA, errA = pcall(function()
        expect(has(ataxiaBasher_blademasterBashing(), "shin augment 20")).toBeTrue()
        clock = clock + 0.5
        expect(has(ataxiaBasher_blademasterBashing(), "shin augment")).toBeFalse()
      end)
      bmBladedReflexes = realBoon
      if not okA then error(errA, 0) end
    end)
  end)

  ataxiaBasher_psionBattlerage = realPsionBr
end)

for _, n in ipairs(NAMES) do _G[n] = saved[n] end
if not ok then error(err, 0) end
