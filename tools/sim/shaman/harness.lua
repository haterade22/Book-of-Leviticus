--- harness.lua -- runs the REAL Shaman offense (shaman/028_Shaman_Offense.lua) as a picker for tools/sim/shaman/shaman_sim.py.
-- The simulator loads, in one Lua 5.1 runtime (lupa): src_new/tests/mock_mudlet.lua, the 028 file, then this file.
-- Each round it calls SIM.pick(snap): this file writes the state 028 reads, then calls shamanOffense.computeStrategy()
-- and shamanOffense.buildAttack(), the two calls of shamanOffense.dispatch (028 SECTION 9) that decide the round, and
-- returns the command string. sendAttack (the queue, the echo) is not called: the simulator parses the command.
--
-- What 028 reads, and where this harness puts it:
--   haveAffV3 / haveAff / affConfigV3.enabled         shamanOffense.hasAff (SECTION 3)
--   tAffs.bleed, tAffs.curseward                      coagulationReady, the damage strategy, the curseward check
--   ataxiaTemp.canJinx / relapse / bloodlet / coagulate   the jinx gate and the three invoke cooldown flags (true = on cooldown)
--   curseCharge                                       the swiftcurse gates
--   tBals.tree                                        the relapse gate (tree balance up = relapse skipped)
--   shaman.spiritisbound(name)                        every invoke gate
--   getLockingAffliction(type)                        the class blocker: a curse word, or with "name" the affliction
--   getTzantzaAffs()                                  the tzantza strategy (the real list of ataxia/001:81-92)
--   target                                            the doll and every command
-- Perfect tracking: a probability is 0 or 1 (what the victim really has).
--
-- FORKS: SIM.patch(name) replaces 028 functions AFTER the file loaded, so the base is always the shipped file. Each patch
-- is the smallest change that expresses the candidate; it copies the shipped logic and changes one thing (said beside it).

SIM = SIM or {}
SIM.TARGET = "Victim"
SIM.affs = {}
SIM.bound = { marak = true, teraile = true, aspar = true, syvis = true, maligus = true }
SIM.lockName, SIM.lockWord = "weariness", "weariness"
SIM.coagGate = 200      -- 028 coagulationReady: tAffs.bleed >= 200 (the shipped gate; fork c120 lowers it)
SIM.adaptive = false

affConfigV3 = { enabled = true }
haveAffV3 = function(aff) return SIM.affs[aff] == true end
haveAff = haveAffV3
getAffProbabilityV3 = function(aff) return SIM.affs[aff] and 1 or 0 end
shaman = shaman or {}
shaman.spiritisbound = function(name) return SIM.bound[name] == true end
getLockingAffliction = function(kind)
  if kind == "name" then return SIM.lockName end
  return SIM.lockWord
end
-- The real list (ataxia/ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua:81-92).
local TZANTZA = { "agoraphobia", "amnesia", "claustrophobia", "confusion", "dementia", "dizziness", "epilepsy", "impatience",
  "masochism", "paranoia", "recklessness", "stupidity", "vertigo", "addiction" }
getTzantzaAffs = function()
  local c = 0
  for _, a in ipairs(TZANTZA) do if haveAff(a) then c = c + 1 end end
  return c
end
ataxiaWhy = nil        -- the decision log stays off (028 whyLive)
combatQueue = nil
partyrelay = nil
cecho = function() end
echo = function() end
send = function() end

function SIM.start(mode)
  target = SIM.TARGET
  ataxia = ataxia or {}
  ataxia.afflictions = {}
  ataxiaTemp = {}
  tAffs = { bleed = 0 }
  tBals = {}
  curseCharge = 0
  local st = shamanOffense.state
  st.mode = mode
  st.strategy = mode
  st.dollTarget = nil
  st.relapseTarget = nil
  st.swiftFired = false
  st.jinxUsedThisCycle = false
  st.spiritWarningShown = true
  SIM.adaptive = (mode == "adaptive")
  if SIM.adaptive then st.mode = "lock" end
end

function SIM.sync(snap)
  SIM.affs = {}
  tAffs = { bleed = snap.bleed or 0 }
  for aff, on in pairs(snap.affs) do
    if on then SIM.affs[aff] = true; tAffs[aff] = true end
  end
  ataxiaTemp.canJinx = snap.canJinx and true or false
  ataxiaTemp.relapse = snap.relapseCD and true or false
  ataxiaTemp.bloodlet = snap.bloodletCD and true or false
  ataxiaTemp.coagulate = snap.coagCD and true or false
  curseCharge = snap.charge or 0
  tBals = { tree = snap.tree and true or false }
  SIM.lockName, SIM.lockWord = snap.lockName, snap.lockWord
end

-- ------------------------------------------------------------------------------------------------------------------
-- The adaptive fork (c): each round the mode whose kill condition is closest (MODEL distance, in rounds).
--   lock:    each missing truelock piece and the blocker is one round; slickness, which only coagulation gives, adds the
--            rounds to make the target bleed to the gate (bloodlet first without haemophilia, then teraile's bleed on
--            each curse, SIM.bleedPerRound) unless coagulation can fire now.
--   tzantza: the tzantza afflictions missing to six, then the execute round; a jinx gives two (counted as 0.5 a piece).
-- ------------------------------------------------------------------------------------------------------------------
SIM.bleedPerRound = 40
local TRUELOCK = { "paralysis", "asthma", "anorexia", "slickness", "impatience" }
function SIM.distances()
  local lock = 0
  for _, a in ipairs(TRUELOCK) do if not haveAff(a) then lock = lock + 1 end end
  if SIM.lockName and not haveAff(SIM.lockName) then lock = lock + 1 end
  if not haveAff("slickness") then
    local bleed = tAffs.bleed or 0
    if not (bleed >= SIM.coagGate and not ataxiaTemp.coagulate and haveAff("haemophilia")) then
      local extra = 0
      if not haveAff("haemophilia") then extra = extra + 1 end
      extra = extra + math.max(0, math.ceil((SIM.coagGate - bleed) / SIM.bleedPerRound))
      lock = lock + extra
    end
  end
  local tz = math.max(0, 6 - getTzantzaAffs()) * (SIM.tzPer or 0.5) + 1
  return lock, tz
end

function SIM.pick(snap)
  SIM.sync(snap)
  if SIM.adaptive then
    local lock, tz = SIM.distances()
    shamanOffense.state.mode = (tz < lock) and "tzantza" or "lock"
  end
  shamanOffense.computeStrategy()
  local atk = shamanOffense.buildAttack()
  return atk or "", shamanOffense.state.strategy
end

-- ------------------------------------------------------------------------------------------------------------------
-- The patches. Each copies the shipped function and changes what its comment says.
-- ------------------------------------------------------------------------------------------------------------------
local function coagReady()   -- 028 coagulationReady, with the gate as a variable (fork c120)
  return haveAff("haemophilia") and ataxiaTemp and not ataxiaTemp.coagulate
     and shaman.spiritisbound("aspar") and (tAffs.bleed or 0) >= SIM.coagGate
end

local PATCH = {}

-- c120: the coagulation gate at 120 (the game accepted 120 in Mystor's log) instead of 200, in every invoke choice.
PATCH.c120 = function() SIM.coagGate = 120; PATCH._invokes(SIM.slickOn == true) end

-- slick: while slickness is missing, coagulation (when ready) and then bloodlet go BEFORE soulrend, and the breach +
-- soulrend burst waits; with slickness up the shipped order. (The shipped order puts soulrend first once manaleech or
-- confusion is up: selectInvoke, selectBleedInvoke; and canBreachRend before them at the lock and bleed slots.)
PATCH.slick = function() SIM.slickOn = true; PATCH._invokes(true) end

PATCH._invokes = function(slickFirst)
  local base = function(primaryAff, bleedMode)
    local needSlick = slickFirst and not haveAff("slickness")
    if not needSlick and shamanOffense.canSoulrend() then return "invoke soulrend" end
    if coagReady() then return "invoke coagulation " .. shamanOffense.selectCoagulationAff(primaryAff) end
    if ataxiaTemp and not ataxiaTemp.bloodlet and shaman.spiritisbound("teraile") then
      return "invoke bloodlet " .. target
    end
    if needSlick and shamanOffense.canSoulrend() then return "invoke soulrend" end
    return nil
  end
  shamanOffense.selectInvoke = function(primaryAff) return base(primaryAff, false) end
  shamanOffense.selectBleedInvoke = function(primaryAff) return base(primaryAff, true) end
  local prio = function(primaryAff)
    if shamanOffense.canSoulrend() and shamanOffense.holdsDollOfTarget() then return "invoke soulrend" end
    if coagReady() then return "invoke coagulation " .. shamanOffense.selectCoagulationAff(primaryAff) end
    return nil
  end
  shamanOffense.selectPriorityInvoke = prio
  if slickFirst then
    local orig = SIM.origCanBreachRend or shamanOffense.canBreachRend
    SIM.origCanBreachRend = orig
    shamanOffense.canBreachRend = function()
      if not haveAff("slickness") then return false end
      return orig()
    end
  end
end

-- fixclass: computeStrategy asks hasAff of the blocker's AFFLICTION (getLockingAffliction("name")), not of its curse
-- word: the shipped code passes the word ("plague", "stupid", "reckless", "paralyse"), which no affliction is named, so
-- against those classes a truelock never reaches "finish". Only that line changes.
PATCH.fixclass = function()
  shamanOffense.computeStrategy = function()
    local mode = shamanOffense.state.mode
    local soft, hard, truelock = shamanOffense.checkLock()
    local classAff = getLockingAffliction and getLockingAffliction("name") or nil
    if mode == "group" or mode == "lock" or mode == "bleed" then
      if truelock then
        if classAff and not shamanOffense.hasAff(classAff) then
          shamanOffense.state.strategy = "classlock"
        else
          shamanOffense.state.strategy = "finish"
        end
      else
        shamanOffense.state.strategy = (mode == "group") and "group" or mode
      end
    elseif mode == "damage" then
      shamanOffense.state.strategy = "damage"
    elseif mode == "tzantza" then
      shamanOffense.state.strategy = (getTzantzaAffs() >= 6) and "tzantza_execute" or "tzantza_build"
    end
  end
end

-- weave: the solo modes (lock, bleed, damage, tzantza) weave a bare SWIFTCURSE when the charge is 1 or less and no jinx
-- is charged, as the group strategy's step 4 does (028 buildAttack, "PRIORITY 4: SWIFTCURSE RECHARGE"). Shipped, no solo
-- branch ever weaves one, so a solo fight never has a swiftcurse charge (028 dispatch: curseCharge or 0).
PATCH.weave = function()
  local orig = shamanOffense.buildAttack
  shamanOffense.buildAttack = function()
    local st = shamanOffense.state
    local s = st.strategy
    if s ~= "group" and s ~= "finish" and st.dollTarget == target and (curseCharge or 0) <= 1
       and not (ataxiaTemp and ataxiaTemp.canJinx) and not shamanOffense.hasAff("curseward") then
      return "swiftcurse"
    end
    return orig()
  end
end

function SIM.patch(name)
  local fn = PATCH[name]
  if not fn then error("unknown patch " .. tostring(name)) end
  fn()
end

-- tzper1: the adaptive fork counts each missing tzantza affliction as one round (no jinx pairing): a variant of the distance.
PATCH.tzper1 = function() SIM.tzPer = 1.0 end

-- swiftlock (the wave B2 review's re-run at swift_all_curses = 0): in lock and bleed, every round with a charge left
-- takes the swiftcurse step (028 PRIORITY 3 without its once-a-cycle rule); relapse and a charged jinx still go first.
PATCH.swiftlock = function()
  local orig = shamanOffense.buildAttack
  shamanOffense.buildAttack = function()
    local st = shamanOffense.state
    if (st.strategy == "lock" or st.strategy == "bleed") and (curseCharge or 0) > 1 then
      st.jinxUsedThisCycle, st.swiftFired = true, false
    end
    return orig()
  end
end

-- seal (the wave B2 review's re-run): Agathon's seal in Mystor's log (kb/combat/fights/2026-10-11_mystor_shikudo-vs-shaman_loss_t54WWU6b.md
-- :128, ANOTHER PLAYER): with asthma and impatience up and coagulation ready, `curse <t> anorexia invoke coagulation
-- slickness` gives both pieces the anorexia gate waits for, in one round.
PATCH.seal = function()
  local function wrap(name)
    local orig = shamanOffense[name]
    shamanOffense[name] = function(...)
      if haveAff("asthma") and haveAff("impatience") and not haveAff("slickness") and not haveAff("anorexia")
         and coagReady() then
        return "anorexia", nil, "anorexia"
      end
      return orig(...)
    end
  end
  wrap("selectLockCurses")
  wrap("selectBleedCurses")
end
-- noslick: SLICK_FIRST off (the shipped order of soulrend before the bleed path).
PATCH.noslick = function() shamanOffense.SLICK_FIRST = false end
-- noseal: the seal off (028 SEAL), the ablation of the shipped lock (test_shaman_sim.py).
PATCH.noseal = function() shamanOffense.SEAL = false end
