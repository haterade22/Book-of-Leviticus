-- Our own attacks in a group fight (v4.7.826): misc_scripts/059, triggers highlighting/086 to 089, and the Runewarden round that
-- queues ahead of the balance (dwc_runie/007, 009). The lines are OURS, 2026-12-22_175548_Minkai.log.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local oldContains = table.contains
local ok, err = pcall(function()
  local ROOT = "src_new/scripts/levi_ataxia/levi/"
  local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/highlighting/"
  local TL = dofile("src_new/tests/trigger_lib.lua")
  local sent, holds, echoes, affs, now, timers, colours, blocked, deleted
  local SWORD = "Valafar, a crimson-tinged hellforged longsword"

  local function reset()
    sent, holds, echoes, affs, now, timers, colours, blocked, deleted = {}, {}, {}, {}, 1000, {}, {}, {}, 0
    getEpoch = function() return now end
    target, tdeliverance, engaged, falconattack, partyrelay, tAffs, lb = "Bob", nil, true, true, false, {}, {}
    ataxia = { settings = { separator = ";", weapons = {}, use = {} }, playersHere = { "Bob", "Ada" }, afflictions = {},
      vitals = { knight = "Sword and Shield", class = 0, hpp = 90 } }
    ataxiaTemp = { rwsnb = { untargeted = "Bob" } }
    ataxiaBasher = { enabled = false }
    gmcp = { Char = { Status = { class = "Runewarden" }, Vitals = { bal = "1", eq = "1" } } }
    envenomList, envenomListTwo = {}, {}
    affConfigV3 = { enabled = true }
    haveAffV3 = function(a) return affs[a] == true end
    haveAff = haveAffV3
    tarAffed = function(a) affs[a] = true end
    erAff = function(a) affs[a] = nil end
    isTargeted = function(w) return w == target end
    venom_to_aff = function(v) return ({ kalmia = "asthma", gecko = "slickness" })[v] end
    ataxia_attackBlocked = function(who, kind) blocked[#blocked + 1] = who .. ":" .. kind end
    ataxia_partyCallAllowed = function() return true end
    send = function(s) sent[#sent + 1] = s end
    leviEcho = function(tag, s) echoes[#echoes + 1] = "[" .. tag .. "] " .. s:gsub("<[%w_]+>", "") end
    ataxiaEcho = function(s) echoes[#echoes + 1] = s end
    leviHighlight = function(f) colours[#colours + 1] = f return true end
    deleteLine = function() deleted = deleted + 1 end
    tempTimer = function(_, fn) timers[#timers + 1] = fn return #timers end
    combatQueue = function() return "" end
    reboundHold, ataxia_proneShieldHolding, ataxia_proneShieldHeldSay, ataxia_sendWrapped = nil, nil, nil, nil
    attemptedLockBreak, ataxia_needLockBreak, ataxia_needPreLockCure = nil, nil, nil
    ataxiaWhy = {
      on = function() return true end, live = function() return true end, open = function() end,
      state = function() return { stack = { "pvp" }, frames = { pvp = {} } } end,
      hold = function(fmt, ...) holds[#holds + 1] = string.format(fmt, ...) end, skip = function() end, pick = function() end,
    }
    table.contains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
    rw2h, rwsnb, ownAttack, rwQueueAhead = nil, nil, nil, nil
    dofile(ROOT .. "ataxia/misc_scripts/022_User_Config.lua")
    dofile(ROOT .. "ataxia/class_things/008_Bisect_Threshold.lua")
    dofile(ROOT .. "levi_scripts/rw_2h/001_RW_2H_Logic.lua")
    dofile(ROOT .. "levi_scripts/dwc/003_Runewarden_Group_Lock.lua")
    dofile(ROOT .. "levi_scripts/dwc_runie/007_Runewarden_Dual_Cutting_Group.lua")
    dofile(ROOT .. "levi_scripts/dwc_runie/008_Runewarden_SnB_Decision.lua")
    dofile(ROOT .. "levi_scripts/dwc_runie/009_Runewarden_Group_Lock.lua")
    dofile(ROOT .. "ataxia/misc_scripts/059_Own_Attack_Result.lua")
    ataxia_recoveryLeft = nil
  end
  local FILES = { "086_Our_Knight_Hits.lua", "087_Attack_Evaded.lua", "088_Attack_Stopped.lua", "089_Target_Switch_Chatter.lua" }
  -- A game line through the four real triggers. Returns how many matched.
  local function game(text)
    local n = 0
    for _, f in ipairs(FILES) do
      local m = TL.captures(TL.patterns(TRIG .. f), text)
      if m then n = n + 1; line, matches = text, m; dofile(TRIG .. f) end
    end
    return n
  end
  local function settle() local t = timers; timers = {}; for _, fn in ipairs(t) do fn() end end
  local function rub(v) ataxiaTemp.rubbedVenom = { venom = v, at = now } end
  local function press() sent = {}; return rwsnbGroup_dispatch() end
  local function off(left) gmcp.Char.Vitals.bal = "0"; ataxia_recoveryLeft = function() return left end end
  local function has(part) return table.concat(sent, " | "):find(part, 1, true) ~= nil end

  describe("ownAttack: one result echo a round", function()
    it("both halves land: the piece and what it gives", function()
      reset(); rub("kalmia")
      expect(game("You slice into Bob with " .. SWORD .. ".")).toBe(1)
      game("You quickly lunge to the side, bringing your shield around to smash into the spine of Bob.")
      expect(#echoes).toBe(0); settle()
      expect(#echoes).toBe(1); expect(echoes[1]).toBe("[fight] Bob: HIT slice asthma, smash mid paralysis")
      expect(table.concat(colours, ",")).toBe("landed,landed")
    end)
    it("both halves evaded: nothing landed, ours is loud, the engine hears it", function()
      reset()
      game("Bob slips into the darkness, evading your attack."); game("Bob slips into the darkness, evading your attack."); settle()
      expect(echoes[1]).toBe("[fight] Bob: EVADED x2 -- nothing landed"); expect(#echoes).toBe(1)
      expect(colours[1]).toBe("loud"); expect(blocked[1]).toBe("Bob:evade")
    end)
    it("the slice lands and the shield half is evaded: the slice's venom is not called blocked", function()
      reset(); rub("kalmia")
      game("You slice into Bob with " .. SWORD .. "."); game("Bob slips into the darkness, evading your attack."); settle()
      expect(echoes[1]).toBe("[fight] Bob: HIT slice asthma | EVADED"); expect(#blocked).toBe(0)
      now = now + 2; game("Bob slips into the darkness, evading your attack."); expect(#blocked).toBe(1)
    end)
    it("an ally's attack is quiet, and no result of ours", function()
      reset(); game("Bob slips into the darkness, evading the attack of Ada."); settle()
      expect(colours[1]).toBe("quiet"); expect(#echoes).toBe(0); expect(#blocked).toBe(0)
    end)
    it("every line of the shield attacks, the razes and the runes is a hit", function()
      for _, c in ipairs({
        { "You slice into the left leg of Bob with a scimitar.", "slice" },
        { "You raze Bob's aura of rebounding with a scimitar.", "razed the rebounding" },
        { "You raze Bob's magical shield with a scimitar.", "razed the shield" },
        { "Planting your feet, you drive the edge of your shield with vicious precision into the throat of Bob.", "drive asthma" },
        { "You duck low and smash your shield into the knees of Bob, causing them to buckle underneath faer.", "trip prone" },
        { "You smash the edge of a shield into the kneecaps of Bob, causing him to stumble.", "smash low clumsiness" },
        { "You swing your shield around, smashing the temple of Bob with a backhanded blow.", "smash high" },
        { "You pivot rapidly and bring your shield around to batter the head of Bob.", "club" },
        { "You draw a shield back, then lunge forward with a savage strike to the ribs of Bob.", "shieldstrike mid sensitivity" },
        { "You lunge downward, slamming the edge of a shield into the shins of Bob.", "shieldstrike low prone" },
        { "You lash out at Bob as she turns to flee.", "engage strike" },
        { "As Bob turns away from you, you draw upon the power of isaz and deliver a vicious blow with your runeblade, sending her staggering.", "isaz strike" },
      }) do
        reset(); expect(game(c[1])).toBe(1); settle()
        expect(echoes[1]).toBe("[fight] Bob: HIT " .. c[2]); expect(colours[1]).toBe("landed")
      end
    end)
    it("already sprawled: the trip was wasted, and the tracker learns prone", function()
      reset(); game("Bob is already sprawled upon the ground."); settle()
      expect(affs.prone).toBeTrue(); expect(echoes[1]).toBe("[fight] Bob: ALREADY PRONE (no trip)")
      reset(); game("Ada is already sprawled upon the ground."); expect(affs.prone).toBeNil()
    end)
    it("Divine Grace and the olive branch: a word and what it means", function()
      reset(); game("Bob walks in Divine Grace. You may not harm her."); settle()
      expect(echoes[1]).toBe("[fight] Bob: DIVINE GRACE -- cannot be harmed yet: another target")
      reset(); game("Bob raises an olive branch into the air, a bubble of uttermost serenity surrounding him.")
      expect(echoes[1]).toBe("[fight] Bob: OLIVE BRANCH -- our damage does nothing for a while; afflictions still land.")
      reset(); game("Ada raises an olive branch into the air, a bubble of uttermost serenity surrounding her."); expect(#echoes).toBe(0)
    end)
    it("the crowd hint: six evades on two people, once in 300 s; one person alone gives none", function()
      reset()
      for _ = 1, 8 do game("Bob slips into the darkness, evading the attack of Ada.") end
      expect(#echoes).toBe(0)
      game("Cid slips into the darkness, evading the attack of Ada."); expect(#echoes).toBe(1)
      expect(echoes[1]:find("ATTACKS ARE EVADED HERE", 1, true) ~= nil).toBeTrue()
      for _ = 1, 8 do game("Cid slips into the darkness, evading the attack of Ada.") end
      expect(#echoes).toBe(1)
    end)
    it("levi attackmark off: no echo; the hunt: no echo", function()
      reset(); ataxia.settings.attackmark = false; game("You slice into Bob with " .. SWORD .. "."); settle(); expect(#echoes).toBe(0)
      reset(); ataxiaBasher.enabled = true; game("You slice into Bob with " .. SWORD .. "."); settle(); expect(#echoes).toBe(0)
      game("Bob slips into the darkness, evading your attack."); expect(#blocked).toBe(0)
    end)
  end)

  describe("ownAttack: the target is not here", function()
    local GONE = "You cannot see that being here."
    it("the answer to our round holds the next ones for 1.5 s and says it once", function()
      reset(); press(); expect(has("combination Bob")).toBeTrue()
      rwGroupLock.ran("COMBINATION BOB SLICE KALMIA SMASH MID"); game(GONE); game(GONE)
      expect(#echoes >= 1).toBeTrue()
      local n = 0; for _, e in ipairs(echoes) do if e:find("NOT HERE", 1, true) then n = n + 1 end end
      expect(n).toBe(1)
      now = now + 0.6; expect(press()).toBeFalse(); expect(#sent).toBe(0)
      now = now + 1; expect(press()).toBeTrue()
      rwGroupLock.ran("COMBINATION BOB SLICE KALMIA SMASH MID"); echoes = {}; game(GONE)
      expect(ownAttack.goneHolds() ~= nil).toBeTrue()
      for _, e in ipairs(echoes) do expect(e:find("NOT HERE", 1, true)).toBeNil() end
    end)
    it("the line as the answer to another command changes nothing", function()
      reset(); game(GONE); press(); expect(has("combination Bob")).toBeTrue()
      reset(); press(); rwGroupLock.ran("COMBINATION BOB SLICE KALMIA SMASH MID"); now = now + 0.7
      game("You detect nothing here by that name."); expect(ownAttack.goneHolds()).toBeNil()
    end)
    it("a round that was answered: the line belongs to another command", function()
      for _, l in ipairs({ "You slice into Bob with " .. SWORD .. ".", "Bob slips into the darkness, evading your attack.",
        "Bob is already sprawled upon the ground.", "Bob walks in Divine Grace. You may not harm her." }) do
        reset(); press(); rwGroupLock.ran("COMBINATION BOB SLICE KALMIA SMASH MID"); game(l); game(GONE); expect(ownAttack.goneHolds()).toBeNil()
      end
    end)
    it("a new target goes at once, and a hit ends the hold", function()
      reset(); press(); rwGroupLock.ran("COMBINATION BOB SLICE KALMIA SMASH MID"); game("Nothing can be seen here by that name.")
      expect(ownAttack.goneHolds() ~= nil).toBeTrue()
      target = "Ada"; expect(ownAttack.goneHolds()).toBeNil(); target = "Bob"
      game("Bob slips into the darkness, evading your attack."); expect(ownAttack.goneHolds()).toBeNil()
      reset(); press(); rwGroupLock.ran("COMBINATION BOB SLICE KALMIA SMASH MID"); game("Nothing can be seen here by that name.")
      game("You slice into Bob with " .. SWORD .. "."); expect(ownAttack.goneHolds()).toBeNil()
    end)
  end)

  describe("the round queued ahead of the balance", function()
    it("a press in the last 0.4 s queues the round; ENGAGE and ASSESS wait for the run line", function()
      reset(); engaged = false; off(0.3); expect(press()).toBeTrue()
      expect(sent[1]:find("queue addclearfull free ", 1, true)).toBe(1); expect(has("combination Bob slice kalmia smash mid")).toBeTrue()
      expect(has("engage")).toBeFalse(); expect(has("assess")).toBeFalse()
      sent = {}; rwGroupLock.ran("WIPE LONGSWORD"); expect(#sent).toBe(0)
      rwGroupLock.ran("COMBINATION BOB SLICE KALMIA SMASH MID")
      expect(table.concat(sent, "|")).toBe("engage Bob|assess Bob")
      sent = {}; rwGroupLock.ran("COMBINATION BOB SLICE KALMIA SMASH MID"); expect(#sent).toBe(0)
    end)
    it("no second round while it waits, also in the moment of the recovery; a lost one goes again", function()
      reset(); off(0.4); press(); now = now + 0.2; expect(press()).toBeFalse()
      gmcp.Char.Vitals.bal = "1"; now = now + 0.6; expect(press()).toBeFalse() -- 0.8 s old, 0.4 s after the recovery
      now = now + 0.2; expect(press()).toBeTrue()
    end)
    it("with balance the raw commands go at once, as before", function()
      reset(); press(); expect(sent[#sent]).toBe("assess Bob")
      sent = {}; rwGroupLock.ran("COMBINATION BOB SLICE KALMIA SMASH MID"); expect(#sent).toBe(0)
    end)
    it("too early, or an unknown recovery: held", function()
      reset(); off(0.41); expect(press()).toBeFalse(); expect(#sent).toBe(0)
      reset(); off(nil); expect(press()).toBeFalse()
      reset(); off(0.3); rwQueueAhead = 0; expect(press()).toBeFalse()
    end)
    it("not ahead: full ferocity, a broken leg, a blade in them, a bisect, our paralysis, a lock breaker that waits", function()
      reset(); off(0.3); ataxia.vitals.class = 4; expect(press()).toBeFalse()
      reset(); off(0.3); rw2h.legBroken = function() return true end; expect(press()).toBeFalse()
      reset(); off(0.3); affs.impaled = true; expect(press()).toBeFalse()
      reset(); off(0.3); ataxiaTemp.lastAssess, ataxiaTemp.lastAssessAt, ataxiaTemp.lastAssessWho = 10, now, "Bob"; expect(press()).toBeFalse()
      reset(); off(0.3); ataxia.afflictions.paralysis = true; expect(press()).toBeFalse()
      reset(); off(0.3); ataxia_needLockBreak = function() return true end; expect(press()).toBeFalse()
      expect(#sent).toBe(0)
      ataxiaTemp.activeCureUsed = true; expect(press()).toBeTrue()
    end)
    it("a target change drops what waited for the run line", function()
      reset(); engaged = false; off(0.3); press(); target = "Ada"; rwGroup_onTargetChanged(); sent = {}
      rwGroupLock.ran("COMBINATION BOB SLICE KALMIA SMASH MID"); expect(#sent).toBe(0)
      reset(); engaged = false; off(0.3); press(); target = "Ada"; rwGroup_onTargetChanged(); target = "Bob"; rwGroup_onTargetChanged()
      sent = {}; rwGroupLock.ran("COMBINATION BOB SLICE KALMIA SMASH MID"); expect(#sent).toBe(0)
    end)
    it("his shield goes up while the round waits: the next press replaces it with the raze", function()
      reset(); off(0.4); press(); affs.asthma = true; rwGroup_onTargetAfflicted({ "asthma" }); now = now + 0.1; expect(press()).toBeFalse()
      affs.shield = true; rwGroup_onTargetAfflicted({ "shield" }); expect(press()).toBeTrue()
      expect(has("queue addclearfull free ")).toBeTrue(); expect(has("combination Bob raze ")).toBeTrue()
    end)
    it("a STAND or a PARRY in front of the round: not ahead, because the round's clear would wipe it; with balance both go", function()
      reset(); combatQueue = function() return "stand;parry left leg;" end
      off(0.3); expect(press()).toBeFalse(); expect(#sent).toBe(0)
      expect(holds[#holds]:find("stand;parry left leg; goes with the balance", 1, true) ~= nil).toBeTrue()
      gmcp.Char.Vitals.bal = "1"; expect(press()).toBeTrue(); expect(sent[1]).toBe("stand;parry left leg"); expect(has("combination Bob")).toBeTrue()
    end)
    it("a command of his that waits for the balance: not ahead", function()
      reset(); local other = "tumble north"; ataxia_queueHoldsOther = function() return other end
      off(0.3); expect(press()).toBeFalse(); expect(#sent).toBe(0)
      other = nil; expect(press()).toBeTrue()
      ataxia_queueHoldsOther = nil
    end)
    it("a round that is replaced did not ENGAGE and did not end the limb target: the next one does", function()
      reset(); engaged = false; ataxiaTemp.rwsnb = {}; off(0.4); press(); expect(has("target nothing")).toBeTrue()
      expect(ataxiaTemp.rwsnb.engage ~= nil).toBeTrue()
      affs.shield = true; rwGroup_onTargetAfflicted({ "shield" }); expect(press()).toBeTrue(); expect(has("target nothing")).toBeTrue()
      sent = {}; rwGroupLock.ran("COMBINATION BOB RAZE SMASH MID"); expect(has("engage Bob")).toBeTrue()
      -- What an earlier round did stays done.
      reset(); engaged = false; local at = { who = "Bob", at = now }; ataxiaTemp.rwsnb.engage = at; off(0.4); press()
      rwGroup_onTargetAfflicted({ "shield" }); expect(ataxiaTemp.rwsnb.engage).toBe(at); expect(ataxiaTemp.rwsnb.untargeted).toBe("Bob")
    end)
    it("a lock breaker takes the balance from the waiting round; with none waiting nothing is cleared", function()
      reset(); expect(rwGroup_yieldAhead()).toBeFalse(); expect(#sent).toBe(0)
      press(); sent = {}; expect(rwGroup_yieldAhead()).toBeFalse(); expect(#sent).toBe(0)
      reset(); off(0.3); press(); sent = {}
      expect(rwGroup_yieldAhead()).toBeTrue(); expect(table.concat(sent, "|")).toBe("clearqueue free")
      expect(ataxiaTemp.rwRound).toBeNil(); expect(ataxiaTemp.rwInFlight).toBeNil()
    end)
    it("an old record, or the leave key: the lock breaker clears nothing, and the record goes", function()
      reset(); off(0.3); press(); sent = {}; now = now + 0.9
      expect(rwGroup_yieldAhead()).toBeFalse(); expect(#sent).toBe(0); expect(ataxiaTemp.rwRound).toBeNil()
      reset(); off(0.3); press(); sent = {}; ataxia_leaving = function() return true end
      expect(rwGroup_yieldAhead()).toBeFalse(); expect(#sent).toBe(0); expect(ataxiaTemp.rwRound).toBeNil()
      ataxia_leaving = nil
    end)
    it("Dual Cutting queues ahead too", function()
      reset(); ataxia.vitals.knight = "Dual Cutting"; off(0.3); sent = {}; expect(rwdwcGroup_dispatch()).toBeTrue(); expect(has("dsl Bob")).toBeTrue()
    end)
  end)

  describe("the chatter of a target switch", function()
    it("the answers that say nothing go, and the target line stays once", function()
      reset(); ownAttack.switched("Bob")
      game("Bob is not currently an ally."); game("Bob is already an enemy."); expect(deleted).toBe(2)
      game("Your target is now: Bob (an adventurer)"); expect(deleted).toBe(2)
      game("Your target is now: Bob (an adventurer)"); expect(deleted).toBe(3)
    end)
    it("another name, or a second later: shown", function()
      reset(); ownAttack.switched("Bob"); game("Ada is already an enemy."); expect(deleted).toBe(0)
      now = now + 1.1; game("Bob is already an enemy."); expect(deleted).toBe(0)
      reset(); ataxiaBasher.enabled = true; ownAttack.switched("Bob"); game("Bob is already an enemy."); expect(deleted).toBe(0)
    end)
  end)

  describe("the brazier alias", function()
    it("not at someone who stands here", function()
      reset(); dofile("src_new/aliases/levi_ataxia/for_levi/levi_062424/024_BRAZIER.lua"); expect(#sent).toBe(0); expect(#echoes).toBe(1)
      now = now + 1; dofile("src_new/aliases/levi_ataxia/for_levi/levi_062424/024_BRAZIER.lua"); expect(sent[1]).toBe("clearqueue all;touch brazier Bob"); sent = {}
      now = now + 1; dofile("src_new/aliases/levi_ataxia/for_levi/levi_062424/024_BRAZIER.lua"); expect(#sent).toBe(0)
      target = "Cid"; dofile("src_new/aliases/levi_ataxia/for_levi/levi_062424/024_BRAZIER.lua"); expect(sent[1]).toBe("clearqueue all;touch brazier Cid")
    end)
  end)
end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = oldContains
if not ok then error("test_own_attack_result.lua stopped early: " .. tostring(err)) end
