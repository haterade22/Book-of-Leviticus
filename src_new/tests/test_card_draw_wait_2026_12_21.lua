-- A CARD IS DRAWN ONCE (v4.7.789, the review). The round sent a pending draw again at each prompt: four sends in 0.41 s at 11:48:38,
-- and Xylthus paid two charges in 0.15 s at 11:47:51 (OURS, kb/raw/live/2026-12-21_splendour-cards-mantle.txt). The real round of
-- basher/001 and the real card layer of basher/010. One shared Lua state: every global is restored at the end.

local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()
  local mock = require("mock_mudlet")
  local clock = 1000
  getEpoch = function() return clock end
  ataxiaEcho = function() end
  get_Battlerage = function() end
  ataxia_saveSettings = function() end
  ataxia_paused = function() return false end
  tAttack = function() return "bash 1" end
  ataxia = { settings = { separator = ";" }, vitals = {}, afflictions = {}, defences = {} }
  ataxiaBasher, ataxiaTemp, ataxiaTables, battleRage_Timers = {}, {}, {}, {}
  target = 345609
  gmcp = { Room = { Info = { area = "", num = 5 } }, Char = { Status = { class = "Runewarden", level = "80 " } }, IRE = { Target = { Info = {} } } }
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/basher/001_Bashing_Functions.lua")
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/basher/010_Mnemosyne_Legend_Deck.lua")
  ataxiaBasher_bashingFuncs = setmetatable({}, { __index = function() return "tAttack" end })
  ataxia_loadCureRound, ataxiaBoonUse, ataxia_escapeOwnsEq, ataxiaBasher_dsAlert, mnemBravado = nil, nil, nil, nil, nil
  ataxiaBasher_considerRecon, ataxiaBasher_deathStare = nil, nil -- a file before this one can have left them

  local pulling, bleed, holds
  local XYLTHUS = "queue addclearfull freestand ldeck draw xylthus 345609"
  local MATIC = "queue addclearfull freestand ldeck draw matic"
  local ATTACK = "queue addclearfull freestand stand;bash 1"

  local function reset(charged)
    mock.reset()
    clock, target, pulling, bleed, holds = clock + 1000, 345609, false, nil, {}
    ataxia.vitals = { bal = true, eq = true, mp = 5000, hpp = 100, rage = 0 }
    ataxia.afflictions, ataxia.defences = {}, {}
    ataxiaTemp = { class = "Runewarden", ldeckListAt = clock }
    ataxiaBasher.enabled, ataxiaBasher.inMnemosyne, ataxiaBasher.wandReflection = true, true, nil
    ataxiaBasher.mnemLdeck.enabled = true
    ataxiaBasher_rageAfford = function() return true end
    ataxia.mnemosyne = { run = {}, _denizenCount = function() return charged == "Matic" and 4 or 1 end,
      swarm = { pullHitPending = function() return pulling end, bleedStandWhy = function() return bleed end } }
    ldm = { deck = { [charged] = { charges = 3, max_charges = 3 } }, save = function() end, state = {} }
    ldm.getCharges = function(k) return ldm.deck[k] and ldm.deck[k].charges or 0 end
    ataxiaWhy = setmetatable({ hold = function(f, ...) holds[#holds + 1] = select("#", ...) > 0 and string.format(f, ...) or f end },
      { __index = function() return function() end end })
  end
  local function round()
    mock.sent_commands = {}
    ataxiaBasher_assembleAttack()
    return table.concat(mock.sent_commands, ";")
  end

  describe("a pending draw waits for its answer", function()
    it("the prompts of 11:48:38 (0, 0.411, 0.412, 0.413 s): one send, and the holds say why", function()
      reset("Xylthus")
      expect(round()).toBe(XYLTHUS)
      for _, dt in ipairs({ 0.411, 0.001, 0.001 }) do clock = clock + dt; expect(round()).toBe("") end
      expect(#holds).toBe(3)
      expect(holds[1]).toBe("the draw of Xylthus was sent 0.4 s ago: its answer comes first")
    end)
    it("the answer ends the hold at once: the attack goes 0.2 s after the draw", function()
      reset("Matic")
      expect(round()).toBe(MATIC)
      clock = clock + 0.2
      ataxiaBasher_mnemLdeckConfirm("Matic")
      expect(round()).toBe(ATTACK)
    end)
    it("a refusal ends it too", function()
      reset("Xylthus")
      round(); clock = clock + 0.2
      ataxiaBasher_mnemLdeckRejected("Xylthus")
      expect(round()).toBe(ATTACK)
    end)
    it("no answer: held for 1 s, sent again, held again; the attack at 4 s (the clock ends it)", function()
      reset("Matic")
      expect(round()).toBe(MATIC)
      clock = clock + 0.99; expect(round()).toBe("")
      clock = clock + 0.02; expect(round()).toBe(MATIC)
      clock = clock + 0.5; expect(round()).toBe("")
      clock = clock + 2.6; expect(round()).toBe(ATTACK)
    end)
    it("a draw on the free queue (webbed) is not sent again by the first free round", function()
      reset("Morimbuul")
      ataxia.afflictions.webbed = true
      expect(round()).toBe("queue add free ldeck draw morimbuul")
      ataxia.afflictions.webbed = nil
      clock = clock + 0.3
      expect(round()).toBe("")
      clock = clock + 0.8
      expect(round()).toBe("queue addclearfull freestand ldeck draw morimbuul")
    end)
    it("Matic drawn at the door: no round wipes it in its first second", function()
      reset("Matic")
      ataxiaTemp.ldeckListed = { Matic = true }
      expect(ataxiaBasher_ldeckBeforeDoor(4)).toBe(true)
      clock = clock + 0.5
      expect(round()).toBe("")
    end)
    it("a draw that waits unsent holds nothing", function()
      reset("Matic")
      ataxia.afflictions.prone = true -- the rider gate is shut
      expect(round()).toBe(ATTACK)
      clock = clock + 0.2
      expect(round()).toBe(ATTACK)
    end)
  end)

  describe("the hold stands below every rescue", function()
    it("a pull's hit goes, with its step out", function()
      reset("Matic")
      round(); clock = clock + 0.2
      pulling = true
      ataxia_escapeOwnsEq = function() return true, "a pull", "pull" end
      expect(round()).toBe(ATTACK)
      ataxia_escapeOwnsEq = nil
    end)
    it("a card for a target that is gone holds nothing", function()
      reset("Xylthus")
      round(); clock = clock + 0.2
      target = 99
      expect(round()).toBe(ATTACK)
    end)
    it("the wand of reflection goes", function()
      reset("Matic")
      round(); clock = clock + 0.2
      ataxiaBasher.wandReflection, ataxia.vitals.hpp = true, 5
      expect(round()).toBe("cq all;point wand at me")
    end)
    it("the flee, the danger level's wait and an escape are decided before it", function()
      reset("Matic")
      round(); clock = clock + 0.2
      local fled = 0
      ataxiaBasher_executeFlee = function() fled = fled + 1 end
      ataxiaBasher_dangerLevel = function() return "flee", "test" end
      ataxiaBasher_attack()
      expect(fled).toBe(1)
      ataxiaBasher_dangerLevel = function() return "attack" end
      ataxiaBasher_checkPlayerFlee = function() return false end
      ataxia_escapeOwnsEq = function() return true, "a tumble is in flight", "tumble" end
      holds = {}
      ataxiaBasher_attack()
      expect(holds[1]).toBe("the escape owns the equilibrium: a tumble is in flight")
      ataxia_escapeOwnsEq = nil
    end)
    it("the danger level's shield (a last stand) goes", function()
      reset("Matic")
      round(); clock = clock + 0.2
      local shields = 0
      ataxiaBasher_dangerLevel = function() return "shield", "test" end
      ataxiaBasher_bravado, ataxiaBasher_tattoosDead = function() return false end, function() return false end
      ataxiaBasher_queueShield = function() shields = shields + 1; return true, "test" end
      ataxiaBasher_attack()
      expect(shields).toBe(1)
    end)
    it("while the bleed stand holds, its rescue card is drawn once too", function()
      reset("Maran")
      ataxia.vitals.hpp, bleed = 15, "the bleed stand"
      expect(round()).toBe("queue addclearfull freestand ldeck draw maran")
      clock = clock + 0.3
      expect(round()).toBe("")
      expect(holds[#holds]).toBe("the bleed stand")
    end)
    -- Review of v4.7.794: any pending draw held the rescue back, and Maran came 1.2 s later at 15% health.
    it("a Matic on its way does not hold back Maran in the bleed stand", function()
      reset("Matic")
      expect(round()).toBe(MATIC)
      ldm.deck.Maran = { charges = 3, max_charges = 3 }
      ataxia.vitals.hpp, bleed = 15, "the bleed stand"
      clock = clock + 0.3
      expect(round()).toBe("queue addclearfull freestand ldeck draw maran")
    end)
    it("the last denizen's 5% does not stop a Matic for the new target (conserveAt)", function()
      reset("Matic")
      local saved = ataxiaBasher.mnemLdeck.conserveAt
      ataxiaBasher.mnemLdeck.conserveAt = 25
      gmcp.IRE.Target.Info = { id = "345609", hpperc = "5%" }
      local own = round()
      gmcp.IRE.Target.Info.id = "111"
      local dead = round()
      gmcp.IRE.Target.Info, ataxiaBasher.mnemLdeck.conserveAt = {}, saved
      expect(own).toBe(ATTACK)
      expect(dead).toBe(MATIC)
    end)
  end)
end)

for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
