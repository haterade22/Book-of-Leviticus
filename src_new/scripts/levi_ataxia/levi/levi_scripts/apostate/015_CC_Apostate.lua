--[[mudlet
type: script
name: CC_Apostate
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- APOSTATE
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[mudlet
type: script
name: CC_Apostate
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- APOSTATE
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[mudlet
type: script
name: CC_Apostate
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- APOSTATE
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--------------------------------------------------------------------------------
-- CC_Apostate: Unified Apostate Offensive System (V3 Integration)
--
-- Replaces old files 001-014 with a single namespace-based system.
-- Backward-compat wrappers, daemon utilities, and nightmare tracking below.
-- Integrates with Affliction Tracker V3 (probability-based), V2, or V1.
--
-- Kill Routes (6 modes):
--   1. True Lock  - DEADEYES curse delivery building toward truelock
--   2. Mental     - Flood goldenseal+lobelia (IMP→STU→DIZ→VER) then lock
--   3. Group      - Pure lock pieces, no hinder, no probability gates
--   4. Corrupt    - Stack afflictions then demon corrupt for damage/catharsis
--   5. Vivisect   - the lock curses; the finish (trample or shrivel, then vivisect) goes in every mode at the truelock
--   6. Sleep      - Build asthma + impatience + hypersomnia -> sleep curse
--
-- DEADEYES delivers 2 curses per action (2.30 s of balance BASE, 2.0 s ours: kb/mechanics/balance-and-queueing.md).
-- Curses are selected independently via a dual-slot system:
--
--   Curse 1 (primary) - Truelock chain with asthma-conditional branching:
--     No asthma: clumsiness(33%) -> weariness(33%) -> asthma
--     With asthma(50%+): manaleech -> impatience -> sicken (slickness)
--     -> anorexia -> weariness -> class lock aff -> voyria (fallback)
--     Once asthma lands, clumsiness is skipped — lock speed over hinder.
--     Clumsy+weariness are both kelp-cured: forces 2 kelp eats before asthma.
--
--   Curse 2 (secondary) - Paralysis-first, then fill missing lock pieces:
--     paralysis -> asthma -> manaleech (gated by asthma) -> impatience
--     -> sicken (slickness) -> anorexia -> weariness -> class lock aff -> voyria
--
-- Manaleech is smoke-cured: only delivered behind asthma.
-- Sicken delivers slickness when manaleech is present on the target.
-- Asthma blocks smoke cures, protecting manaleech and slickness once applied.
--
-- Lock progression: softlock (asthma+anorexia+slickness) -> hardlock (+impatience)
--   -> truelock (+paralysis) -> class lock aff for kill
--
-- Corrupt damage: physical affs x7 + mental affs x8 + smoke affs x9,
-- weighted by V3 probability when available.
--------------------------------------------------------------------------------

apostate = apostate or {}
-- How much "no smoke within 2.5 s after a manaleech" raises asthma's weight (a likelihood ratio): see the
-- asthma evidence (apostate.armAsthmaEvidence) below. UNVERIFIED, OURS n=11.
apostate.NO_SMOKE_ASTHMA_LR = 1.2
apostate.NO_SMOKE_ASTHMA_CEILING = 0.8   -- the most this sign alone can make asthma (a cap, not measured)

--------------------------------------------------------------------------------
-- STATE & CONFIG
--------------------------------------------------------------------------------

apostate.state = {
  mode = "lock",            -- "lock", "corrupt", "vivisect", "sleep", "group", "mental"
  lastCorruptTime = 0,      -- corrupt cooldown tracking
  -- The daegger flag is the GLOBAL `daeggerhere` (apostate.daeggerHere): the triggers write it.
  freshblood = false,       -- fresh blood available for bloodpact
  fiendthing = "nightmare", -- preferred lesser daemon
  wantDisloyalty = false,   -- disfigure toggle
  disfigureSent = false,    -- disfigure spam protection (once per asthma round)
  disfigureTrigger = nil,   -- one-shot tempTrigger ID for disfigure on deadeyes text
  pendingDisfigure = false, -- flag: disfigure should fire with next deadeyes
  -- (the asthma evidence timer is ataxiaTemp.apoAsthmaTimer: apostate.armAsthmaEvidence)
  baalzadeenSummonedAt = nil, -- when our Baalzadeen summon ran (apostate.summonPending)
  partyrelay = true,        -- relay to party
}

apostate.config = {
  corruptThreshold = 0.7,   -- V3 probability threshold for corrupt damage calc
  lockThreshold = 0.3,      -- V3 threshold for "has affliction" in lock decisions
  catharsisThreshold = 50,  -- mana % for catharsis execute
  sapThreshold = 60,        -- mana % for sap consideration
  debugEcho = false,        -- echo debug info
}

-- Internal: current curse selections
apostate.curses = {}

-- What the adaptive rules of this round read and did (phase 3), for the decision log's pick: reset at each dispatch.
apostate.state.adapt = {}
function apostate.adapt(fmt, ...)
  local ok, text = pcall(string.format, fmt, ...)
  local list = apostate.state.adapt or {}
  apostate.state.adapt = list
  if ok and #list < 6 then list[#list + 1] = text end
end

--------------------------------------------------------------------------------
-- THE DECISION LOG (misc_scripts/034_Decision_Log.lua; docs/plans/decision-log.md, Stage 4b).
-- Each round says, in the `pvp` frame the attack key opened (or one dispatch opens when none is
-- open: a rebound-hold replay, a corrupt/catharsis trigger), what it chose and why: the kill
-- stage, the two DEADEYES curses with the afflictions read, each finisher and curse it looked at
-- and refused, and every guard return as a hold.
-- THE INVARIANT: nothing here changes a return value, a send or a state (V3 included): it only
-- reads (hasAff, getAffProb, getLocks are pure reads of the V3 cache). Nothing is formatted
-- while the log is off or no frame is open (whyLive), and each record body runs in pcall.
-- The curse refusals are buffered and written at the pick, after the finisher skips, so that a
-- curse refused by one slot and chosen by the other is not shown as refused, and the 16-skip
-- cap of a frame drops curse detail before it drops a finisher's reason.
--------------------------------------------------------------------------------
local why = { route = nil, act = nil, buf = {}, n = 0 }

local function whyLive()
  local W = ataxiaWhy
  return W ~= nil and W.live ~= nil and W.live() == true
end

-- A round not started by a key: open a `pvp` frame when the log is on and none is open.
local function whyOpenBody()
  local W = ataxiaWhy
  if not W.on() then return end
  local w = W.state()
  if w and w.frames and w.frames.pvp ~= nil then return end
  W.open("pvp", { press = "other", via = "apostate.dispatch" })
end
local function whyOpen()
  local W = ataxiaWhy
  if W and W.on and W.state and W.open then pcall(whyOpenBody) end
end

-- "apostate.dispatch (zz, mode lock)": the key comes from the frame the alias opened.
local function whyHead()
  local W = ataxiaWhy
  local w = W.state and W.state()
  local f = w and w.frames and w.frames.pvp
  local key = (f and f.facts and f.facts.press) or "other"
  return string.format("apostate.dispatch (%s, mode %s)", tostring(key), tostring(apostate.state.mode))
end

local function whyPct(aff)
  return math.floor((apostate.getAffProb(aff) or 0) * 100 + 0.5)
end

local function holdBody(fmt, ...)
  ataxiaWhy.hold("%s: " .. fmt, whyHead(), ...)
end
-- A guard return that sends nothing.
local function aHold(fmt, ...)
  if not whyLive() then return end
  pcall(holdBody, fmt, ...)
end

-- A curse looked at and refused, buffered until the pick (slot "1" or "2").
local function cSkipBody(slot, name, fmt, ...)
  local n = why.n + 1
  why.n = n
  why.buf[2 * n - 1] = name
  why.buf[2 * n] = slot .. ": " .. string.format(fmt, ...)
end
local function cSkip(slot, name, fmt, ...)
  if not whyLive() then return end
  pcall(cSkipBody, slot, name, fmt, ...)
end
-- Refused: the target has the affliction (haveAff's 30%), or (slot 2) it is curse 1.
local function cHas(slot, curse, aff, c1)
  if not whyLive() then return end
  if slot == "2" and c1 == curse then
    cSkip(slot, curse, "it is curse 1")
  else
    cSkip(slot, curse, "the target has %s (%d%%)", aff, whyPct(aff))
  end
end
-- The class lock affliction was refused: none for this class, or the target has it.
local function cLock(slot, affName, curse, c1)
  if not whyLive() then return end
  if not affName then
    cSkip(slot, "class lock", "%s", apostate.state.lockWhy or "no class lock affliction for this target")
  elseif slot == "2" and c1 == curse then
    cSkip(slot, tostring(curse), "the class lock affliction is curse 1")
  else
    cSkip(slot, tostring(curse), "the class lock affliction %s is up (%d%%)", affName, whyPct(affName))
  end
end
-- Refused with one affliction's probability in the reason (read only while recording).
local function cAt(slot, name, fmt, aff)
  if not whyLive() then return end
  cSkip(slot, name, fmt, whyPct(aff))
end
-- The curse route of this round (selectCurses), with the lock stage read from V3.
local function routeBody(kind, locks, lockAff)
  local stage = string.format("soft %d%% hard %d%% true %d%%", math.floor((locks.softlock or 0) * 100 + 0.5),
    math.floor((locks.hardlock or 0) * 100 + 0.5), math.floor((locks.truelock or 0) * 100 + 0.5))
  local r
  if kind == "curseward" then
    r = "curseward is up: breach it first"
  elseif kind == "classlock" then
    r = string.format("truelock: the class lock affliction %s is missing", tostring(lockAff))
  elseif kind == "group" then
    r = "group: lock pieces only, no hinder"
  elseif kind == "sleep" then
    r = "sleep: hypersomnia on him, two sleeps strip insomnia and sleep him (the finisher)"
  elseif kind == "sure" then
    r = "every lock piece is believed, but some are in doubt: the doubtful pieces again, then the kill"
  elseif kind == "fork" then
    r = string.format("fork: the MENTAL route (%s); %d of stupidity/dizziness/vertigo%s", tostring(apostate.state.routeWhy),
      apostate.mentalStackCount(), apostate.mentalReady() and ": flood done, lock curses" or ": flooding")
  elseif kind == "mental" then
    local certain = isAffCertainV3 and isAffCertainV3("impatience") and "certain" or "not certain"
    r = string.format("mental: impatience %s, %d of stupidity/dizziness/vertigo%s", certain,
      apostate.mentalStackCount(), apostate.mentalReady() and ": flood done, lock curses" or ": flooding")
  else
    local a = whyPct("asthma")
    r = string.format("%s: asthma %d%% (%s)", apostate.state.mode == "lock" and "lock" or
      ("mode " .. tostring(apostate.state.mode) .. " uses the lock curses"), a,
      apostate.getAffProb("asthma") >= 0.33 and "the lock pieces" or "below 33: the kelp stack first")
  end
  if kind ~= "classlock" and (locks.truelock or 0) >= 0.7 then
    r = r .. ", truelock but no class lock affliction is missing"
  end
  why.route = r .. "; " .. stage
end
local function noteRoute(kind, locks, lockAff)
  if not whyLive() then return end
  pcall(routeBody, kind, locks, lockAff)
end

--------------------------------------------------------------------------------
-- V3 ROUTING HELPERS (Blademaster pattern)
--------------------------------------------------------------------------------

-- Check if target has an affliction (V3 is always on, routes through global haveAff)
function apostate.hasAff(aff)
  return haveAff(aff)
end

-- Get affliction probability (0.0-1.0).
function apostate.getAffProb(aff)
  return getAffProbabilityV3 and getAffProbabilityV3(aff) or 0
end

-- Check which tracking system is active
function apostate.getTrackingSystem()
  return "V3"
end

-- Get lock status with probabilities
function apostate.getLocks()
  if affConfigV3 and affConfigV3.enabled and getLockStatusV3 then
    return getLockStatusV3()
  end
  -- Fallback: boolean-based lock detection
  local hasAll = function(affs)
    for _, aff in ipairs(affs) do
      if not apostate.hasAff(aff) then return 0 end
    end
    return 1.0
  end
  return {
    softlock = hasAll({"anorexia", "asthma", "slickness"}),
    hardlock = hasAll({"anorexia", "asthma", "slickness", "impatience"}),
    truelock = hasAll({"anorexia", "asthma", "slickness", "impatience", "paralysis"}),
  }
end

--------------------------------------------------------------------------------
-- CORRUPT DAMAGE CALCULATOR (V3-aware)
--------------------------------------------------------------------------------

function apostate.corruptDmg()
  local physAffs = {
    "clumsiness", "paralysis", "asthma", "sensitivity",
    "nausea", "stupidity", "impatience",
  }
  local mentalAffs = {
    "vertigo", "agoraphobia", "dizziness", "claustrophobia",
    "paranoia", "dementia", "masochism", "recklessness",
    "epilepsy", "confusion", "anorexia", "addiction", "weariness",
  }
  local smokeAffs = {"manaleech", "healthleech"}

  local total = 0
  for _, aff in ipairs(physAffs) do
    total = total + (apostate.getAffProb(aff) * 7)
  end
  for _, aff in ipairs(mentalAffs) do
    total = total + (apostate.getAffProb(aff) * 8)
  end
  for _, aff in ipairs(smokeAffs) do
    total = total + (apostate.getAffProb(aff) * 9)
  end
  return total
end

--------------------------------------------------------------------------------
-- DUAL-SLOT CURSE PRIORITY ENGINE
--
-- DEADEYES takes 2 curses. Each slot has its own independent priority chain.
-- selectCurses() orchestrates both and handles overrides (curseward, truelock).
--
-- Curse 1 (selectPrimaryCurse): Truelock chain, asthma-conditional
--   No asthma: clumsiness(33%) -> asthma
--   With asthma: manaleech -> impatience -> sicken -> anorexia
--   -> class lock aff -> voyria (fallback)
--
-- Curse 2 (selectSecondaryCurse): Paralysis-first, then fill lock pieces
--   paralysis -> asthma -> manaleech(gated) -> impatience -> sicken -> anorexia
--   -> class lock aff -> voyria (fallback)
--
-- Curse 2 never duplicates curse 1 (c1 passed as parameter to avoid overlap).
-- Manaleech is smoke-cured: only delivered behind asthma.
-- Sicken delivers slickness when manaleech is present on target.
--------------------------------------------------------------------------------

-- Filler afflictions shared by both curse slots
apostate.fillers = {
  {aff = "stupidity",      curse = "stupid"},
  {aff = "dizziness",      curse = "dizzy"},
  {aff = "weariness",      curse = "weariness"},
  {aff = "nausea",         curse = "vomiting"},
  {aff = "confusion",      curse = "confusion"},
  {aff = "addiction",       curse = "addiction"},
  {aff = "epilepsy",       curse = "epilepsy"},
  {aff = "dementia",       curse = "dementia"},
  {aff = "vertigo",        curse = "vertigo"},
  {aff = "recklessness",   curse = "reckless"},
  {aff = "masochism",      curse = "masochism"},
  {aff = "agoraphobia",    curse = "agoraphobia"},
  {aff = "claustrophobia", curse = "claustrophobia"},
  {aff = "paranoia",       curse = "paranoia"},
}

-- Evileye curse name conversion for getLockingAffliction() mismatches
local EVILEYE_CURSE_MAP = {
  paralyse = "paralysis",     -- Jester, Occultist, Shaman, Underworld
}

local function toEvileyeCurse(curse)
  return EVILEYE_CURSE_MAP[curse] or curse
end

-- The evileye curse words (kb/raw/abadmin/evileye_*.txt, records 80-113 and 2940). A class lock affliction outside them
-- cannot be stared: getLockingAffliction (src_new/scripts/_groups.yaml:322) names haemophilia for a Magi and a Sylvan,
-- and that DEADEYES was refused (phase 1, .claude/classes/apostate.md, "Where the records contradict our code").
apostate.EVILEYES = {
  addiction = true, agoraphobia = true, amnesia = true, anorexia = true, asthma = true, bleed = true, blind = true,
  breach = true, claustrophobia = true, clumsy = true, confusion = true, cowardice = true, deaf = true, dementia = true,
  dizzy = true, epilepsy = true, fear = true, impatience = true, manaleech = true, masochism = true, paralysis = true,
  paranoia = true, peace = true, plague = true, reckless = true, sensitivity = true, sicken = true, sleep = true,
  stupid = true, vertigo = true, vomiting = true, weariness = true,
}

-- The affliction a curse word gives, where the two differ (trigger 462 maps them the same way). Unlisted: the same word.
apostate.CURSE_AFF = { clumsy = "clumsiness", plague = "voyria", stupid = "stupidity", dizzy = "dizziness",
  vomiting = "nausea", reckless = "recklessness", breach = "curseward" }

-- The class lock affliction and its curse word, or nil when there is none or it is no evileye (the reason is
-- apostate.state.lockWhy, read by the decision log). The lock chains then go on to voyria.
function apostate.classLock()
  apostate.state.lockWhy = nil
  if not getLockingAffliction then return nil, nil end
  local name, curse = getLockingAffliction("name"), toEvileyeCurse(getLockingAffliction())
  if not name or not curse then return nil, nil end
  if not apostate.EVILEYES[curse] then
    apostate.state.lockWhy = string.format("the class lock %s is no evileye (records 80-113): voyria instead", tostring(curse))
    return nil, nil
  end
  return name, curse
end

-- Curse 1: Truelock priority chain (V3-aware gating)
-- Without asthma: clumsiness(33%) → weariness(33%) → asthma (kelp stack: both must stick before asthma)
-- With asthma(33%+): manaleech + disfigure → impatience → slickness → anorexia → weariness → class lock → voyria
-- Manaleech at 33% asthma = early pressure: if they smoke, asthma collapses to 0%.
-- If they don't smoke, asthma is confirmed and manaleech sticks.
-- Once asthma lands, skip clumsiness entirely and push lock pieces ASAP.
function apostate.selectPrimaryCurse()
  local asthmaProb = apostate.getAffProb("asthma")

  if asthmaProb >= 0.33 then
    -- The asthma check (phase 3): no smoke after manaleech and DISFIGURE = asthma stuck: slickness next.
    local res, rwhy = apostate.probeResult()
    if res == "stuck" and apostate.hasAff("manaleech") and not apostate.hasAff("slickness") then
      apostate.adapt("asthma check: %s: asthma stuck, slickness next", rwhy)
      return "sicken"
    end
    -- Asthma likely → push manaleech + disfigure (probes asthma: smoke = no asthma, no smoke = a little more likely)
    -- Skip clumsiness: lock speed > hinder pressure
    if not apostate.hasAff("manaleech") then
      local shielded, swhy = apostate.asthmaShielded(true)
      if shielded then
        if swhy:find("MODEL", 1, true) then apostate.adapt("manaleech: %s", swhy) end
        return "manaleech"
      end
      cSkip("1", "manaleech", "%s", swhy)
    else
      cHas("1", "manaleech", "manaleech")
    end
    if not apostate.hasAff("impatience") then return "impatience" end
    cHas("1", "impatience", "impatience")

    -- Slickness via sicken (delivers slickness when manaleech present)
    if apostate.hasAff("impatience") and not apostate.hasAff("slickness") then
      return "sicken"
    end
    cHas("1", "sicken", "slickness")

    -- Anorexia only after slickness (no point blocking eating if they can still apply)
    if apostate.hasAff("slickness") and not apostate.hasAff("anorexia") then
      return "anorexia"
    end
    if whyLive() and not apostate.hasAff("slickness") then
      cAt("1", "anorexia", "slickness is not up (%d%%): no anorexia before it", "slickness")
    else
      cHas("1", "anorexia", "anorexia")
    end

    -- Weariness (truelock piece)
    if not apostate.hasAff("weariness") then return "weariness" end
    cHas("1", "weariness", "weariness")
  else
    -- No asthma: build kelp stack (clumsy+weariness) then push asthma
    -- Both are kelp-cured — delivering both forces target to eat kelp twice before asthma.
    -- Only advance to asthma once BOTH are at 33%+.
    -- Against a class whose class cure takes asthma (FITNESS), weariness goes FIRST: it shuts FITNESS (the maintainer,
    -- 2026-12-16, "weariness before asthma"; the simulator: without it the Runewarden fell from 10% to 1%). Not while
    -- his FITNESS is spent (its line seen within the cooldown: canTargetPassiveV3, 007).
    if apostate.fitnessClass() and apostate.getAffProb("weariness") < 0.33 and apostate.fitnessReady() then
      return "weariness"
    end
    -- The asthma check (phase 3): he smoked after manaleech and DISFIGURE, so asthma was cured: give it again at once.
    local res, rwhy = apostate.probeResult()
    if res == "cured" then
      apostate.adapt("asthma check: %s: asthma was cured, give it again", rwhy)
      return "asthma"
    end
    if apostate.getAffProb("clumsiness") < 0.33 then return "clumsy" end
    cAt("1", "clumsy", "clumsiness is at %d%% (the kelp stack wants 33)", "clumsiness")
    if apostate.getAffProb("weariness") < 0.33 then return "weariness" end
    cAt("1", "weariness", "weariness is at %d%% (the kelp stack wants 33)", "weariness")
    return "asthma"
  end

  -- Class lock affliction (recklessness, voyria, etc.)
  if getLockingAffliction then
    local lockAffName, lockAffCurse = apostate.classLock()
    if lockAffName and not apostate.hasAff(lockAffName) then
      return lockAffCurse
    end
    cLock("1", lockAffName, lockAffCurse)
  end

  -- Voyria fallback (a passive cure takes it first: the syphon every 12 s, Dagaz every 15 s; still pressure)
  return "plague"
end

-- PAIR ACROSS HERBS (the maintainer, 2026-12-17; kb/mechanics/foundations.md "Pair across herbs"). One eat takes ONE held
-- affliction of the eaten herb at random (kb/CONFLICTS.md #107), so the two curses never hold a lock piece and another
-- affliction of its herb, in either slot: `clumsy asthma` left one kelp eat to choose which stays ("asthma and
-- clumsiness, they eat kelp, 50/50 to move onto the next logic"), and `asthma weariness` is his 2026-11-08 objection. Two
-- of one herb with no lock piece are a buffer and may go (stupid + dizzy in the mental flood); against a FITNESS class
-- weariness is a lock piece and asthma + weariness the sanctioned pair; paralysis is never moved
-- (affliction_tracking_core/007 ataxia_herbPairOk). The refused step says so in the decision log and the chain goes on.
-- apostate.config.pairHerbs = false gives the old chains.
local function curseAffOf(curse)
  if curse == "sicken" then return apostate.hasAff("manaleech") and "slickness" or "manaleech" end
  return apostate.CURSE_AFF[curse] or curse
end
function apostate.pairOk(slot, c1, curse)
  if apostate.config.pairHerbs == false or not ataxia_herbPairOk or not c1 then return true end
  -- Against a FITNESS class asthma may go beside weariness (ataxia_herbPairOk's "fitness": weariness shuts FITNESS,
  -- asthma's other cure); the simulation lost Blademaster kills without it (apostate_sim.py fork_pair, MODEL).
  -- The strict rule (no stack around a lock piece; weariness a lock piece on a FITNESS class): the Apostate simulator lost
  -- nothing with it (apostate_sim.py fork_pair, MODEL; .claude/classes/apostate.md, "Pair across herbs").
  local fit = apostate.fitnessClass()
  local ok, why2 = ataxia_herbPairOk(curseAffOf(c1), curseAffOf(curse), { fitness = fit, wearinessLock = fit })
  if not ok then cSkip(slot, curse, "pair across herbs: %s beside curse 1 %s, one eat takes one of the two", why2, c1) end
  return ok
end
local pairOk = apostate.pairOk

-- Curse 2: Paralysis-first, then fill missing lock pieces
-- Manaleech gated behind asthma (smoke-cured without it)
-- When c1 is anorexia, pair with sicken while slickness is uncertain.
function apostate.selectSecondaryCurse(c1)
  -- Anorexia + sicken pairing: SICKEN gives manaleech, or slickness while manaleech is on, and never paralysis
  -- (kb/raw/abadmin/evileye_sicken_102.txt:7-9). So it pairs with anorexia while slickness is not certain.
  if c1 == "anorexia" then
    if apostate.getAffProb("slickness") < 1.0 then return "sicken" end
    cSkip("2", "sicken", "no pairing with anorexia: slickness is certain (SICKEN never gives paralysis)")
  end

  -- 1. Paralysis: always first
  if not apostate.hasAff("paralysis") and c1 ~= "paralysis" then
    return "paralysis"
  end
  cHas("2", "paralysis", "paralysis", c1)

  -- 2. Fill missing lock pieces (skipping c1, and a piece of curse 1's herb: pairOk)
  -- Asthma first (blocks smoking, protects manaleech)
  if not apostate.hasAff("asthma") and c1 ~= "asthma" then
    if pairOk("2", c1, "asthma") then return "asthma" end
  else
    cHas("2", "asthma", "asthma", c1)
  end

  -- Manaleech at 50%+ asthma (smoke-cured without it; also probes asthma certainty)
  if apostate.getAffProb("asthma") >= 0.33 and not apostate.hasAff("manaleech") and c1 ~= "manaleech" then
    return "manaleech"
  end
  if whyLive() and c1 ~= "manaleech" and apostate.getAffProb("asthma") < 0.33 then
    cAt("2", "manaleech", "asthma is at %d%%: manaleech is smoked off below 33", "asthma")
  else
    cHas("2", "manaleech", "manaleech", c1)
  end

  if not apostate.hasAff("impatience") and c1 ~= "impatience" then
    if pairOk("2", c1, "impatience") then return "impatience" end
  else
    cHas("2", "impatience", "impatience", c1)
  end

  -- Slickness via sicken (gated by impatience + asthma 50%+)
  if apostate.hasAff("impatience") and apostate.getAffProb("asthma") >= 0.33
     and not apostate.hasAff("slickness") and c1 ~= "sicken" then
    return "sicken"
  end
  if whyLive() and c1 ~= "sicken" and not apostate.hasAff("impatience") then
    cAt("2", "sicken", "impatience is not up (%d%%)", "impatience")
  elseif whyLive() and c1 ~= "sicken" and apostate.getAffProb("asthma") < 0.33 then
    cAt("2", "sicken", "asthma is at %d%% (wants 33)", "asthma")
  else
    cHas("2", "sicken", "slickness", c1)
  end

  -- Anorexia only after slickness (no point blocking eating if they can still apply)
  -- Also allow when c1=sicken since sicken delivers slickness this round
  if (apostate.hasAff("slickness") or c1 == "sicken") and not apostate.hasAff("anorexia") and c1 ~= "anorexia" then
    return "anorexia"
  end
  if whyLive() and c1 ~= "anorexia" and not apostate.hasAff("anorexia") then
    cAt("2", "anorexia", "slickness is not up (%d%%) and curse 1 is not sicken", "slickness")
  else
    cHas("2", "anorexia", "anorexia", c1)
  end

  -- Weariness (truelock piece)
  if not apostate.hasAff("weariness") and c1 ~= "weariness" then
    if pairOk("2", c1, "weariness") then return "weariness" end
  else
    cHas("2", "weariness", "weariness", c1)
  end

  -- 3. Class lock affliction
  if getLockingAffliction then
    local lockAffName, lockAffCurse = apostate.classLock()
    if lockAffName and not apostate.hasAff(lockAffName) and c1 ~= lockAffCurse then
      if pairOk("2", c1, lockAffCurse) then return lockAffCurse end
    else
      cLock("2", lockAffName, lockAffCurse, c1)
    end
  end

  -- 4. Voyria fallback
  if c1 ~= "plague" then return "plague" end
  cSkip("2", "plague", "it is curse 1")
  return "paralysis"
end

--------------------------------------------------------------------------------
-- GROUP MODE CURSE SELECTION
-- Pure lock pieces, no hinder (clumsiness/weariness), no probability gates.
-- Curse 1: impatience → asthma → manaleech → slickness(sicken) → anorexia → class lock → voyria
-- Curse 2: paralysis → fill missing lock pieces in same order
--------------------------------------------------------------------------------

function apostate.selectPrimaryCurseGroup()
  if not apostate.hasAff("impatience") then return "impatience" end
  cHas("1", "impatience", "impatience")
  if not apostate.hasAff("asthma") then return "asthma" end
  cHas("1", "asthma", "asthma")
  if not apostate.hasAff("manaleech") then return "manaleech" end
  cHas("1", "manaleech", "manaleech")
  if not apostate.hasAff("slickness") then return "sicken" end
  cHas("1", "sicken", "slickness")
  if not apostate.hasAff("anorexia") then return "anorexia" end
  cHas("1", "anorexia", "anorexia")

  -- Class lock affliction
  if getLockingAffliction then
    local lockAffName, lockAffCurse = apostate.classLock()
    if lockAffName and not apostate.hasAff(lockAffName) then
      return lockAffCurse
    end
    cLock("1", lockAffName, lockAffCurse)
  end

  return "plague"
end

function apostate.selectSecondaryCurseGroup(c1)
  -- Anorexia + sicken pairing (as lock mode): SICKEN never gives paralysis (record 102)
  if c1 == "anorexia" then
    if apostate.getAffProb("slickness") < 1.0 then return "sicken" end
    cSkip("2", "sicken", "no pairing with anorexia: slickness is certain (SICKEN never gives paralysis)")
  end

  -- 1. Paralysis: always first
  if not apostate.hasAff("paralysis") and c1 ~= "paralysis" then
    return "paralysis"
  end
  cHas("2", "paralysis", "paralysis", c1)

  -- 2. Fill missing lock pieces (skipping c1, and a piece of curse 1's herb: pairOk)
  local function fill(aff, curse)
    if not apostate.hasAff(aff) and c1 ~= curse then return pairOk("2", c1, curse) end
    cHas("2", curse, aff, c1)
    return false
  end
  if fill("impatience", "impatience") then return "impatience" end
  if fill("asthma", "asthma") then return "asthma" end
  if fill("manaleech", "manaleech") then return "manaleech" end
  if fill("slickness", "sicken") then return "sicken" end
  if fill("anorexia", "anorexia") then return "anorexia" end

  -- Class lock affliction
  if getLockingAffliction then
    local lockAffName, lockAffCurse = apostate.classLock()
    if lockAffName and not apostate.hasAff(lockAffName) and c1 ~= lockAffCurse then
      if pairOk("2", c1, lockAffCurse) then return lockAffCurse end
    else
      cLock("2", lockAffName, lockAffCurse, c1)
    end
  end

  if c1 ~= "plague" then return "plague" end
  cSkip("2", "plague", "it is curse 1")
  return "paralysis"
end

--------------------------------------------------------------------------------
-- MENTAL MODE CURSE SELECTION
-- Flood goldenseal+lobelia with mental affs. Once impatience + 2 other
-- mentals are stuck, transition to lock mode curse selectors for physical lock.
--
-- Curse 1: impatience → stupid → dizzy → vertigo → (lock selectors)
-- Curse 2: paralysis (blocks tree) → fill mental pieces → (lock selectors)
-- All delivery thresholds at 25% (deliver once, move on to flood cures).
-- Transition gate (mentalReady): impatience(100%) + 2 of {stupidity, dizziness, vertigo}(25%) → lock
--------------------------------------------------------------------------------

-- Count how many mental stack affs are stuck (excludes impatience -- that's the gate)
function apostate.mentalStackCount()
  local count = 0
  local mentals = {"stupidity", "dizziness", "vertigo"}
  for _, aff in ipairs(mentals) do
    if apostate.hasAff(aff) then count = count + 1 end
  end
  return count
end

-- Check if mental mode should transition to lock curse selectors
-- Requires impatience CONFIRMED (every branch holds it) + 2 of {stupidity, dizziness, vertigo} at 25%+
-- Confirmed is isAffCertainV3 (007), not a probability >= 1.0: the cache sums the branches, and a
-- renormalised split can leave a certain impatience a few ulps under 1, which held us in mental
-- mode.
function apostate.mentalReady()
  if not (isAffCertainV3 and isAffCertainV3("impatience")) then return false end
  return apostate.mentalStackCount() >= 2
end

function apostate.selectPrimaryCurseMental()
  -- If mental stack is ready, transition to lock selectors
  if apostate.mentalReady() then
    return apostate.selectPrimaryCurse()
  end

  -- Mental stack priority: impatience → stupid → dizzy → vertigo
  -- All at 25% delivery threshold — deliver each once then move on.
  -- The 100% impatience gate is in mentalReady() (transition to lock), not here.
  if apostate.getAffProb("impatience") < 0.25 then return "impatience" end
  cAt("1", "impatience", "delivered: impatience at %d%% (the flood sends each mental once, at 25)", "impatience")
  if apostate.getAffProb("stupidity") < 0.25 then return "stupid" end
  cAt("1", "stupid", "delivered: stupidity at %d%%", "stupidity")
  if apostate.getAffProb("dizziness") < 0.25 then return "dizzy" end
  cAt("1", "dizzy", "delivered: dizziness at %d%%", "dizziness")
  if apostate.getAffProb("vertigo") < 0.25 then return "vertigo" end
  cAt("1", "vertigo", "delivered: vertigo at %d%%", "vertigo")

  -- All mentals stuck but transition not met — fill with lock
  return apostate.selectPrimaryCurse()
end

function apostate.selectSecondaryCurseMental(c1)
  -- If mental stack is ready, transition to lock selectors
  if apostate.mentalReady() then
    return apostate.selectSecondaryCurse(c1)
  end

  -- Always paralysis (blocks tree, which would randomly cure a mental)
  if not apostate.hasAff("paralysis") and c1 ~= "paralysis" then
    return "paralysis"
  end
  cHas("2", "paralysis", "paralysis", c1)

  -- Paralysis stuck — fill missing mental pieces (skipping c1)
  -- All at 25% delivery threshold (same as primary -- flood cures, don't loop)
  -- Impatience and a goldenseal mental (stupid, dizzy) in one DEADEYES is the coin toss (pairOk), either way round; stupid
  -- beside dizzy is the flood's deliberate buffer and stays.
  local function mental(curse, aff)
    if c1 == curse then cSkip("2", curse, "it is curse 1") return false end
    if apostate.getAffProb(aff) < 0.25 then return pairOk("2", c1, curse) end
    cAt("2", curse, "delivered: " .. aff .. " at %d%%", aff)
    return false
  end
  if mental("impatience", "impatience") then return "impatience" end
  if mental("stupid", "stupidity") then return "stupid" end
  if mental("dizzy", "dizziness") then return "dizzy" end
  if mental("vertigo", "vertigo") then return "vertigo" end

  -- All mentals stuck — fill with lock secondary
  return apostate.selectSecondaryCurse(c1)
end

-- THE DOUBTFUL PIECES (2026-12-18). Every truelock piece is believed (30%) but the lock as a whole is under 70%, so no
-- finisher may go; the chains above skip a piece at 30% and sent voyria until the tracker changed its mind. Here the
-- least certain piece goes again (its stare line makes it certain), paralysis keeps the second place. The simulator: the
-- time from the first truelock to the death fell from 28 s to 10 s (apostate_sim.py fin_fast against fin_sure, MODEL).
-- Solo only: beside allies it gained nothing. Returns { curse 1, curse 2 } or nil.
apostate.LOCK_SURE = 0.7   -- the bar of the kill checks (truelock 70%)
-- Certain is isAffCertainV3 (007: every branch holds it), never a probability of 1: a sum of branches can stay a few ulps
-- under 1, and a certain piece was cursed again as "in doubt".
local function certain(aff)
  if isAffCertainV3 then return isAffCertainV3(aff) == true end
  return apostate.getAffProb(aff) >= 1
end
function apostate.surePair(locks)
  if (locks.truelock or 0) >= apostate.LOCK_SURE then return nil end
  local doubt = {}
  for i, x in ipairs({ { "asthma", "asthma" }, { "impatience", "impatience" }, { "anorexia", "anorexia" },
                       { "slickness", "sicken" } }) do
    if not apostate.hasAff(x[1]) then return nil end
    local p = apostate.getAffProb(x[1])
    if not certain(x[1]) and (x[2] ~= "sicken" or apostate.hasAff("manaleech")) then
      doubt[#doubt + 1] = { curse = x[2], p = p, i = i }
    end
  end
  if not apostate.hasAff("paralysis") then return nil end
  local para = apostate.getAffProb("paralysis")
  table.sort(doubt, function(a, b) if a.p ~= b.p then return a.p < b.p end return a.i < b.i end)
  if not doubt[1] then
    if certain("paralysis") then return nil end
    local c1 = apostate.selectPrimaryCurse()
    return { c1 ~= "paralysis" and c1 or "plague", "paralysis" }   -- never one curse twice
  end
  local c1, d2 = doubt[1].curse, doubt[2]
  if para >= apostate.LOCK_SURE and d2 and d2.p < apostate.LOCK_SURE and apostate.pairOk("2", c1, d2.curse) then
    return { c1, d2.curse }
  end
  return { c1, "paralysis" }
end

-- Main curse selection. Returns table of 2 curse names for DEADEYES.
-- Routes to lock, group, or mental mode based on apostate.state.mode.
function apostate.selectCurses()
  local locks = apostate.getLocks()
  local mode = apostate.state.mode
  -- Phase 3: the route of this round (lock mode: LOCK or MENTAL; every other mode: lock), from the game lines' stamps.
  local route, rwhy = apostate.route()
  apostate.state.route, apostate.state.routeWhy = route, rwhy

  -- Secondary selector for the current mode
  local secondaryFn = apostate.selectSecondaryCurse
  if mode == "group" then secondaryFn = apostate.selectSecondaryCurseGroup
  elseif mode == "mental" then secondaryFn = apostate.selectSecondaryCurseMental end

  -- Curseward: must breach first (all modes)
  if apostate.hasAff("curseward") then
    noteRoute("curseward", locks)
    return {"breach", secondaryFn("breach")}
  end

  -- The sleep finisher (all modes): two sleeps in one DEADEYES strip insomnia and sleep a hypersomniac
  local sleepOk, sleepWhy = apostate.sleepWanted(locks)
  apostate.state.sleepWhy = sleepWhy
  if sleepOk then
    noteRoute("sleep", locks)
    return {"sleep", "sleep"}
  end

  -- Truelock completion: push class-specific lock affliction (all modes)
  if locks.truelock >= 0.7 then
    if getLockingAffliction then
      local lockAffName, lockAffCurse = apostate.classLock()
      if lockAffName and not apostate.hasAff(lockAffName) then
        noteRoute("classlock", locks, lockAffName)
        return {lockAffCurse, secondaryFn(lockAffCurse)}
      end
    end
  end

  -- The doubtful lock pieces again (solo): the tracker must be sure of the lock before a finisher goes
  if mode ~= "group" then
    local sure = apostate.surePair(locks)
    if sure then
      noteRoute("sure", locks)
      return sure
    end
  end

  -- Group mode: pure lock pieces, no hinder
  if mode == "group" then
    noteRoute("group", locks)
    local c1 = apostate.selectPrimaryCurseGroup()
    local c2 = apostate.selectSecondaryCurseGroup(c1)
    return {c1, c2}
  end

  -- Mental mode: stack goldenseal/lobelia affs then transition to lock
  if mode == "mental" then
    noteRoute("mental", locks)
    local c1 = apostate.selectPrimaryCurseMental()
    local c2 = apostate.selectSecondaryCurseMental(c1)
    return {c1, c2}
  end

  -- Lock mode (default): truelock chain with hinder setup. Phase 3: the route may fork to the mental selectors
  -- (apostate.route: his cured asthmas send it there, his goldenseal eat brings it back).
  if route == "mental" then
    noteRoute("fork", locks)
    local c1 = apostate.selectPrimaryCurseMental()
    local c2 = apostate.selectSecondaryCurseMental(c1)
    return {c1, c2}
  end
  noteRoute("lock", locks)
  local c1 = apostate.selectPrimaryCurse()
  local c2 = apostate.selectSecondaryCurse(c1)
  local why13
  c1, c2, why13 = apostate.paraSlot(c1, c2)
  if why13 then apostate.adapt("%s", why13) end
  return {c1, c2}
end

-- Convenience accessors
function apostate.getCurse1()
  return apostate.curses[1] or "clumsy"
end

function apostate.getCurse2()
  return apostate.curses[2] or "paralysis"
end

--------------------------------------------------------------------------------
-- PHASE 2 OF THE ADAPTIVE OFFENSE (2026-12-17). The design, the simulation and the records behind each rule:
-- .claude/classes/apostate.md, "Adaptive offense". Every state below comes from a game line or has a bound.
--------------------------------------------------------------------------------

local function now() return getEpoch() end

-- The classes whose class cure takes asthma: FITNESS (kb/afflictions/class-cures.md, "Active cures"; kb/sim/rules.json
-- class.fitness). Weariness shuts it.
apostate.FITNESS_CLASSES = { infernal = true, paladin = true, runewarden = true, monk = true, shikudo = true, tekura = true,
  blademaster = true, druid = true, sentinel = true }   -- shikudo, tekura: the Monk specs (the pair review, 2026-12-17)

function apostate.fitnessClass()
  local c = ataxia_targetClass and ataxia_targetClass() or ""
  return apostate.FITNESS_CLASSES[c] == true
end

-- His FITNESS is ready unless its line was seen within the cooldown (passive_active/007 starts passive_fitness).
function apostate.fitnessReady()
  if canTargetPassiveV3 then return canTargetPassiveV3("passive_fitness") end
  return true
end

-- Does he cure a before b? The live opponent model (ataxiaOpponent, ataxia/014; .claude/projects/opponent-model/README.md,
-- "The live layer") while it is CONFIDENT, else our package's priorities (ataxia_defaultCuringPrios: lower is cured
-- first). Phase 3 (2026-12-18) moved this off the older vote set (ataxiaTemp.opponentVotes, written by V3's
-- ataxia_cureOrderObserve, now deleted): that set shared a vote among the candidates of one herb, which the game's random
-- draw inside a herb does not allow (kb/CONFLICTS.md #107), it had no confidence gate (two votes moved a pair) and it
-- was lost at each restart. The model is the same rule with the draw rule, the gate and a saved record. The second value
-- is the source for the decision log ("source MODEL conf 0.70" or "package priorities").
local function modelRank(a, b)
  local O = ataxiaOpponent
  if not (O and O.confident and O.rank) or type(target) ~= "string" then return nil end
  local okc, ok, conf = pcall(O.confident, target)
  if not (okc and ok) then return nil end
  local okr, ra = pcall(O.rank, target, a)
  local oks, rb = pcall(O.rank, target, b)
  if not (okr and oks and ra and rb) then return nil end
  return ra, rb, conf
end

function apostate.curedBefore(a, b)
  local ra, rb, conf = modelRank(a, b)
  if ra then
    return ra < rb, string.format("source MODEL conf %.2f: %s rank %d, %s rank %d", conf or 0, a, ra, b, rb)
  end
  local prios = ataxia_defaultCuringPrios and ataxia_defaultCuringPrios() or {}
  local pa, pb = tonumber(prios[a]), tonumber(prios[b])
  if pa and pb then return pa < pb, "package priorities" end
  return true, "no order known"
end

-- A smoke curse (manaleech, SICKEN) lives only while asthma does. Asthma lives through his next eat when he holds an
-- affliction he cures before asthma, or paralysis lands with it and he cures paralysis first (his learned order; the
-- simulator: an asthma-first curer smokes every manaleech off).
function apostate.asthmaShielded(paralysisInRound)
  local para, how = apostate.curedBefore("paralysis", "asthma")
  if paralysisInRound and para and not apostate.hasAff("paralysis") then
    return true, "paralysis lands too and he cures it before asthma (" .. how .. ")"
  end
  for _, a in ipairs({ "paralysis", "impatience", "anorexia", "slickness", "stupidity", "weariness" }) do
    if a ~= "asthma" and apostate.hasAff(a) then
      local before, bhow = apostate.curedBefore(a, "asthma")
      if before then return true, a .. " is on and he cures it before asthma (" .. bhow .. ")" end
    end
  end
  return false, "asthma is not shielded: he would eat it next (" .. how .. ")"
end

-- The mana of our target from a FRESH CONTEMPLATE (645 writes ataxiaTemp.manaReading), or nil.
apostate.MANA_FRESH = 10
function apostate.targetMana()
  local r = ataxiaTemp and ataxiaTemp.manaReading
  if type(r) ~= "table" or type(target) ~= "string" or r.who ~= target:lower() or not r.at then return nil end
  if now() - r.at > apostate.MANA_FRESH then return nil end
  return r.pct
end
-- CONTEMPLATE rides a round whenever no fresh reading is there (the review of 2026-12-17: "due" means no reading under
-- MANA_FRESH, never "sent lately": a round that a later press replaced never ran its CONTEMPLATE).
function apostate.contemplateDue()
  return apostate.targetMana() == nil
end

-- The daegger: ONE source of truth, the global `daeggerhere` that triggers apostate/009, 010, 011, 016 and 020 write
-- from the game's lines. Before 2026-12-17 the finishers read a state field that nothing wrote, so ELIMINATE and the
-- puncture never went, and every prone round summoned a daegger.
function apostate.daeggerHere()
  return daeggerhere == true
end

-- Our own class, from the game (GMCP): the sleep and wake lines run for every class, and only an Apostate acts on them.
local function weAreApostate()
  local c = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  return type(c) == "string" and c:lower() == "apostate"
end

-- RAW ROUND DELIVERY (`aconfig rounds raw`, or any press while the basher is on: ataxia_roundMode, ataxia/003). Then
-- only the attack goes in the round's queue entry, so a step whose setup must run first in the same round (the
-- puncture's ENVENOM, the opener's CARVE, ELIMINATE's daegger wield) is not sent; said once a session.
local function rawRounds()
  return ataxia_roundMode ~= nil and ataxia_roundMode() ~= "alias"
end
local function rawRefusal(what)
  ataxiaTemp = ataxiaTemp or {}
  if not ataxiaTemp.apoRawSaid and ataxiaEcho then
    ataxiaTemp.apoRawSaid = true
    ataxiaEcho("[Apostate] Raw round delivery (aconfig rounds raw, or the basher on): " .. what .. " needs its setup in"
      .. " the same round, so the opener, ELIMINATE and the puncture are not sent. aconfig rounds alias brings them back.")
  end
  return "raw round delivery"
end

-- Does the game hold our queued round now? The free and freestand queues wait while we are paralysed, stunned or bound,
-- off balance or equilibrium, and (freestand) not standing (kb/raw/help/4.6.1_queueing.txt:68-72).
-- Prone holds a freestand round only: a round that starts with `stand` goes on the free queue (the round shim), which
-- does not wait for standing (HELP 4.6.1:71).
local function queueHeld(key)
  local a = ataxia and ataxia.afflictions or {}
  local v = ataxia and ataxia.vitals or {}
  local proneHolds = a.prone and not (type(key) == "string" and key:find("^stand;"))
  return a.paralysis or a.stun or a.webbed or a.entangled or a.bound or a.transfixation or proneHolds
    or v.bal == false or v.eq == false
end

-- The player's settings, saved with ataxia.settings (`apoconfig`, alias apostate/015): the sleep finisher is OFF by
-- default (its premise is contradicted by its own source log: the hypersomniac Claes woke 4 ms after the sleep,
-- kb/raw/logs/2026-11-01_claes_runewarden-vs-apostate_loss_LcJC-rJ5.txt:938-940; live checks 283-285 measure it); the
-- opener is ON by default. apostate.config.opener = false still turns the opener off (a test switch).
-- Phase 3 (2026-12-18, .claude/classes/apostate.md "Phase 3"): `check` the asthma check (ON), `fork` the LOCK/MENTAL
-- loop (board question ach-12, the maintainer's answer), `paraslot` paralysis leaves its second slot when the opponent
-- model is confident (ach-13, "Absolutely!"; OFF: it lost kill share in the model), `hunt` DAEGGER HUNT on entering
-- the MENTAL route (OFF: live check 554).
apostate.SETTING_DEFAULTS = { sleep = false, opener = true, check = true, fork = true, paraslot = false, hunt = false }
function apostate.setting(key)
  local s = ataxia and ataxia.settings and ataxia.settings.apostate
  local v = nil
  if type(s) == "table" then v = s[key] end
  if v == nil then return apostate.SETTING_DEFAULTS[key] == true end
  return v == true
end

-- Per-target state, keyed by the target's lower-case name, and cleared on his death line
-- (trigger 401, apostate.forget). `fresh` builds a new entry.
local function perTarget(key, fresh)
  ataxiaTemp = ataxiaTemp or {}
  local who = type(target) == "string" and target:lower() or ""
  local map = ataxiaTemp[key]
  if type(map) ~= "table" or map.who ~= nil then
    map = {}
    ataxiaTemp[key] = map
  end
  if not map[who] then map[who] = fresh() end
  return map[who]
end

function apostate.forget(name)
  if type(name) ~= "string" or type(ataxiaTemp) ~= "table" then return end
  local who = name:lower()
  for _, key in ipairs({ "apoSleep", "apoElim", "apoVenom", "apoProbe", "apoRoute", "apoFinish" }) do
    if type(ataxiaTemp[key]) == "table" then ataxiaTemp[key][who] = nil end
  end
  -- A SHRIVEL or a strip of ours that still waits for its answer was about the life that ended.
  for _, key in ipairs({ "apoShrivel", "apoStrip" }) do
    local S = ataxiaTemp[key]
    if type(S) == "table" and type(S.who) == "string" and S.who:lower() == who then ataxiaTemp[key] = nil end
  end
end

-- Who else is in the room besides our target (ataxia.playersHere).
local function othersHere()
  local n = 0
  for _, name in ipairs((ataxia and ataxia.playersHere) or {}) do
    if type(name) == "string" and (type(target) ~= "string" or name:lower() ~= target:lower()) then n = n + 1 end
  end
  return n
end

--------------------------------------------------------------------------------
-- PHASE 3 (2026-12-18): THE ASTHMA CHECK AND THE LOCK/MENTAL LOOP. The maintainer (2026-12-17, MAINTAINER):
--   "If they smoke, asthma cured, if they didnt, sicken for gecko"; "if they are curing out of asthma [and] manaleech
--   then we can fork to mentals for corruption and once they eat goldenseal we can stack for lock again".
-- Design, simulation (tools/sim/apostate/apostate_sim.py forks shipped, probe_only, loop_only, fork) and the live checks
-- (550-559): .claude/classes/apostate.md, "Phase 3". Every state below moves on a game line; every result has a life.
--------------------------------------------------------------------------------

-- THE ASTHMA CHECK. DISFIGURE rides the round that curses manaleech while asthma is believed (two smokeable afflictions:
-- disloyalty and manaleech, kb/sim/rules.json cure.disloyalty and cure.manaleech; DISFIGURE cannot go BEFORE the
-- DEADEYES in one round: DEADEYES needs equilibrium up, kb/mechanics/balance-and-queueing.md:188-191, and DISFIGURE spends
-- it, record 140). The watch starts on OUR manaleech landing line (trigger 462 -> apostate.armAsthmaEvidence) and lasts
-- his smoke clock (ataxiaOpponent.clock smoke, his median gap between smokes while he had something to smoke) plus
-- PROBE_MARGIN, between PROBE_MIN and PROBE_MAX, or PROBE_DEFAULT with fewer than 3 smokes seen. His smoke line in it
-- (V3's pipe balance, started by onSmokeCureV3) = "cured": asthma was gone, give it again at once. No smoke = "stuck":
-- slickness next (SICKEN with manaleech on gives slickness, record 102:7-9). A result lives PROBE_LIFE seconds.
apostate.PROBE_DEFAULT = 2.5   -- s: the window of the old asthma evidence (OURS n=11, see armAsthmaEvidence)
apostate.PROBE_MARGIN = 0.5    -- s past his smoke clock (MODEL CHOICE: the SSC delay, kb/sim/rules.json ssc.delay.gain)
apostate.PROBE_MIN = 1.5
apostate.PROBE_MAX = 4.0
apostate.PROBE_LIFE = 6        -- s a result steers the curses (about three rounds of ours; MODEL CHOICE)

function apostate.probeState()
  return perTarget("apoProbe", function() return { losses = 0 } end)
end

-- The watch window for the target, and where it came from.
function apostate.probeWindow()
  local O = ataxiaOpponent
  local ok, c = false, nil
  if O and O.clock and type(target) == "string" then ok, c = pcall(O.clock, target, "smoke") end
  if ok and type(c) == "number" then
    local w = math.max(apostate.PROBE_MIN, math.min(apostate.PROBE_MAX, c + apostate.PROBE_MARGIN))
    return w, string.format("his smoke clock %.2f s (MODEL) + %.1f", c, apostate.PROBE_MARGIN)
  end
  return apostate.PROBE_DEFAULT, "no smoke clock of his yet (3 smokes needed): the default"
end

-- The time of his last smoke line, from V3's pipe balance (onSmokeCureV3 starts it: cureBalancesV3.pipe is when it comes
-- back, cureBalanceTimingsV3.pipe its length), or nil.
local function lastSmokeAt()
  local pipe = cureBalancesV3 and cureBalanceTimingsV3 and cureBalancesV3.pipe
  if type(pipe) ~= "number" then return nil end
  return pipe - (cureBalanceTimingsV3.pipe or 0)
end

-- The watch ends: record the result (the timer of armAsthmaEvidence calls this; a test calls it directly).
function apostate.probeEnd(P, landedAt, window, how)
  local smoke = lastSmokeAt()
  local cured = smoke ~= nil and smoke >= landedAt
  P.watchAt = nil
  P.result, P.resultAt = cured and "cured" or "stuck", now()
  P.why = string.format("%s in %.1f s after manaleech and DISFIGURE (%s)", cured and "he smoked" or "no smoke",
    window, how)
  if cured then P.losses = (P.losses or 0) + 1 end
  return P.result
end

-- The fresh result ("cured" | "stuck") and its reason, or nil.
function apostate.probeResult()
  if not apostate.setting("check") then return nil end
  local P = apostate.probeState()
  if P.result and P.resultAt and now() - P.resultAt <= apostate.PROBE_LIFE then return P.result, P.why end
  return nil
end

-- THE ROUTE (lock mode only, `apoconfig fork`). LOCK while asthma sticks; after FORK_LOSSES cured asthmas (the check saw
-- his smoke) the MENTAL route: 015's mental selectors (impatience, stupidity, dizziness, vertigo, then the lock pieces)
-- feed DEMON CORRUPT (needCorrupt; it scales with every affliction he holds, record 224) and the nightmare adds dementia
-- (record 212). His goldenseal eat (V3 onHerbCureV3 stamps ataxiaTemp.tarLastEat) after the MENTAL route began sends it
-- back to LOCK. MENTAL_MAX bounds a MENTAL route with no goldenseal eat. A new fight (no stare of ours on him for
-- FIGHT_GAP) starts at LOCK. No stall trigger: 25 s with no hardlock (board question ach-12) lost kill share in the model.
apostate.FORK_LOSSES = 2       -- MODEL CHOICE (the maintainer gave no number); swept 1-3 in the sim (fork_losses)
apostate.MENTAL_MAX = 30       -- s (MODEL CHOICE): a bound, not a tuned value
apostate.FIGHT_GAP = 60        -- s with no stare line of ours on him: a new fight

function apostate.routeState()
  return perTarget("apoRoute", function() return { route = "lock" } end)
end

-- Our stare line at our target (trigger 462): the route's clock runs on fights, not on key presses.
function apostate.noteStare()
  local R, t = apostate.routeState(), now()
  if R.lastStare and t - R.lastStare > apostate.FIGHT_GAP then
    R.route, R.since, R.why = "lock", nil, nil
    apostate.probeState().losses = 0
    -- The finishers' misses were of the last fight (apostate.finishState): every route is open again.
    local F = apostate.finishState()
    F.shrivel, F.trample, F.vivisect, F.trampleAt, F.vivisectAt = 0, 0, 0, nil, nil
    F.strips, F.stripFrom, F.stripOffAt = 0, nil, nil
  end
  R.lastStare = t
end

local function switchRoute(R, to, why)
  R.route, R.since, R.why, R.hunted = to, now(), why, nil
  apostate.probeState().losses = 0
  if ataxiaEcho then ataxiaEcho("[Apostate] Route " .. to:upper() .. ": " .. why .. ".") end
end

-- The route of this round and why. Evaluated at the dispatch from the stamps the game lines left.
function apostate.route()
  if apostate.state.mode ~= "lock" then return "lock", "mode " .. tostring(apostate.state.mode) end
  if not apostate.setting("fork") then return "lock", "the fork is off (apoconfig fork)" end
  local R = apostate.routeState()
  if R.route == "lock" then
    local losses = apostate.probeState().losses or 0
    if losses >= apostate.FORK_LOSSES then
      switchRoute(R, "mental", string.format("he cured asthma %d times (the asthma check saw his smoke): mentals for CORRUPT",
        losses))
    end
  else
    -- Any of his last eats since the route began (ataxiaTemp.tarEats, V3 007): a goldenseal eat that another herb followed
    -- before this dispatch still counts (review 2026-12-17: only the last herb was kept).
    local who = type(target) == "string" and target:lower() or ""
    local ateGold = false
    local list = ataxiaTemp and ataxiaTemp.tarEats
    if type(list) ~= "table" and ataxiaTemp and ataxiaTemp.tarLastEat then list = { ataxiaTemp.tarLastEat } end
    for _, E in ipairs(type(list) == "table" and list or {}) do
      if type(E) == "table" and E.who == who and E.herb == "goldenseal" and E.at and R.since and E.at > R.since then
        ateGold = true
      end
    end
    if ateGold then
      switchRoute(R, "lock", "he ate goldenseal: stack for the lock again")
    elseif R.since and now() - R.since >= apostate.MENTAL_MAX then
      switchRoute(R, "lock", string.format("no goldenseal eat in %d s of the MENTAL route", apostate.MENTAL_MAX))
    end
  end
  return R.route, R.why or "asthma sticks"
end

-- ach-13 (the maintainer: "Absolutely!"): paralysis may leave its second slot while the opponent model is confident.
-- The rule built: paralysis goes FIRST when he cures it before curse 1's affliction (it soaks his eat), and the lock
-- piece takes the safe second slot (our clumsiness fails only the first curse, 25 of 25, ANOTHER PLAYER). OFF by default
-- (`apoconfig paraslot on`): the model lost kill share with it (MODEL, 2026-12-18, .claude/classes/apostate.md "Phase 3").
function apostate.paraSlot(c1, c2)
  if c2 ~= "paralysis" or c1 == "paralysis" or not apostate.setting("paraslot") then return c1, c2, nil end
  local aff = apostate.CURSE_AFF[c1] or c1
  if c1 == "sicken" then aff = apostate.hasAff("manaleech") and "slickness" or "manaleech" end
  local ra, rb, conf = modelRank("paralysis", aff)
  if not ra then return c1, c2, nil end
  if ra < rb then
    return "paralysis", c1, string.format("source MODEL conf %.2f: he cures paralysis (rank %d) before %s (rank %d): "
      .. "paralysis first, %s in the safe slot", conf or 0, ra, aff, rb, c1)
  end
  return c1, c2, string.format("source MODEL conf %.2f: he cures %s (rank %d) before paralysis (rank %d): paralysis keeps "
    .. "the safe slot", conf or 0, aff, rb, ra)
end

-- The curse word whose stare line fires DISFIGURE in this round, or nil. With the asthma check (lock mode): the round
-- that gives manaleech (MANALEECH, or SICKEN while manaleech is not on: record 102) while asthma is believed and
-- disloyalty is not; never on the MENTAL route. Else the old rule: the asthma round, in lock and mental mode.
function apostate.disfigureCue(c1, c2)
  local mode = apostate.state.mode
  if apostate.setting("check") and mode == "lock" then
    if apostate.state.route == "mental" then return nil end
    if apostate.getAffProb("asthma") < 0.33 or apostate.hasAff("disloyalty") then return nil end
    if c1 == "manaleech" or c2 == "manaleech" then return "manaleech" end
    if (c1 == "sicken" or c2 == "sicken") and not apostate.hasAff("manaleech") then return "sicken" end
    return nil
  end
  if (mode == "lock" or mode == "mental") and (c1 == "asthma" or c2 == "asthma") then return "asthma" end
  return nil
end

-- DAEGGER HUNT rides once per MENTAL route (`apoconfig hunt`, OFF by default: whether HUNT needs DAEGGER LEVITATE first,
-- record 161's other syntax, is live check 554). Charged on the run line (apostate.queueRan).
function apostate.huntDue()
  if not apostate.setting("hunt") or apostate.state.mode ~= "lock" or apostate.state.route ~= "mental" then return false end
  return not apostate.routeState().hunted and apostate.daeggerHere()
end

-- THE SLEEP FINISHER, OFF by default (`apoconfig sleep on`). Two sleeps in ONE DEADEYES strip insomnia and sleep him
-- (Claes log Lc 925-937), and the server wakes a sleeper at once (ours: 0.04-0.13 s, kb/defences/README.md). The idea
-- was that a hypersomniac stays asleep; Claes woke 4 ms after the sleep (Lc 938-940), so the premise is a CONFLICT until
-- live checks 283-285. Solo, then two TRAMPLEs and VIVISECT; never in a group, and never while another player is in
-- the room (TRAMPLE crushes anyone prone there, record 1531). Bounds: SLEEP_TRIES pair rounds RUN with no sleep line,
-- or a self-wake within SLEEP_HOLD of the sleep line, end the route for this target with one echo; a sleep belief lasts
-- SLEEP_CAP at most; TRAMPLES tramples and one VIVISECT a sleep. Every counter moves on the game's run line.
apostate.SLEEP_TRIES = 2
apostate.SLEEP_HOLD = 1.0
apostate.SLEEP_CAP = 12
apostate.TRAMPLES = 2

function apostate.sleepState()
  return perTarget("apoSleep", function() return { tries = 0, tramples = 0 } end)
end

function apostate.asleep()
  local S = apostate.sleepState()
  return S.sleptAt ~= nil and S.wokeAt == nil and now() - S.sleptAt < apostate.SLEEP_CAP
end

local function sleepOff(S, why)
  S.ok, S.why = false, why
  if weAreApostate() and ataxiaEcho then
    ataxiaEcho("[Apostate] " .. why .. ": the sleep route is off for " .. tostring(target) .. ".")
  end
end

-- The record's syntax for this curse is STARE <target> SLEEP (record 110, live AB 2026-12-17); whether DEADEYES takes
-- `sleep` is live check 283. When a two-sleep DEADEYES RAN and brought no sleep stare line (trigger apostate/018) and no
-- sleep line within SLEEP_LINE_WAIT, the route switches to STARE <target> SLEEP, once, with one echo.
apostate.SLEEP_LINE_WAIT = 3

local function forTarget(name)
  return type(name) == "string" and type(target) == "string" and name:lower() == target:lower()
end

-- The sleep line (trigger apostate/027): only after OUR sleep round ran (someone else's sleep is not ours to count).
-- A real sleep line also proves the curse was taken, so a pending STARE switch is cancelled.
function apostate.noteSleep(name)
  if not weAreApostate() or not forTarget(name) then return end
  local S = apostate.sleepState()
  if not S.pairRanAt or now() - S.pairRanAt > apostate.SLEEP_LINE_WAIT then
    -- No run line (queue alerts off): a PENDING sleep round sent within SLEEP_LINE_WAIT is ours; commit it now.
    local P = ataxiaTemp and ataxiaTemp.apoPending or {}
    local hit
    for i, e in ipairs(P) do
      if e.sleep and now() - (e.lastSent or e.sent or 0) <= apostate.SLEEP_LINE_WAIT then hit = i end
    end
    if not hit then return end
    local e = table.remove(P, hit)
    for _, c in ipairs(e.charges) do pcall(c, "sleep line") end
  end
  S.sleptAt, S.wokeAt, S.tramples, S.vivisected, S.tries, S.stareSeen = now(), nil, 0, false, 0, true
end

-- The wake lines (passive_active/021). Only the self-wake ("opens his eyes and yawns mightily") judges SLEEP_HOLD; a
-- wake by a blow ("wakes up with a gasp of pain") ends the sleep and judges nothing.
function apostate.noteWake(name, line)
  if not weAreApostate() or not forTarget(name) then return end
  local S = apostate.sleepState()
  if not S.sleptAt or S.wokeAt then return end
  S.wokeAt = now()
  if type(line) ~= "string" or not line:find("yawns mightily", 1, true) then return end
  local held = S.wokeAt - S.sleptAt
  if held < apostate.SLEEP_HOLD then
    if S.ok ~= false then sleepOff(S, string.format("he woke %.2f s after the sleep line, so sleep does not hold him", held)) end
  else
    S.ok = true
  end
end

-- The sleep stare line (trigger apostate/018, "Summoning up the curse of sleep, you stare at X"): DEADEYES took `sleep`.
function apostate.noteSleepStare(name)
  if not weAreApostate() or not forTarget(name) then return end
  apostate.sleepState().stareSeen = true
end

-- Is the two-sleep round due? true, or false and the reason.
function apostate.sleepWanted(locks)
  if not apostate.setting("sleep") then return false, "the sleep finisher is off (apoconfig sleep on)" end
  local S = apostate.sleepState()
  if S.ok == false then return false, S.why end
  if apostate.asleep() then return false, "he sleeps" end
  if S.form ~= "stare" and S.pairAt and not S.stareSeen and now() - S.pairAt >= apostate.SLEEP_LINE_WAIT then
    S.form, S.tries = "stare", 0
    if ataxiaEcho then
      ataxiaEcho("[Apostate] DEADEYES with sleep brought no sleep stare line: STARE " .. tostring(target) .. " SLEEP from now on.")
    end
  end
  -- One STARE strips insomnia and the next sleeps him, so the stare form gets two rounds for each pair.
  local tries = apostate.SLEEP_TRIES * (S.form == "stare" and 2 or 1)
  if (S.tries or 0) >= tries then
    sleepOff(S, string.format("%d sleep rounds and no sleep line", S.tries))
    return false, S.why
  end
  if not apostate.hasAff("hypersomnia") then return false, "no hypersomnia on him (the nightmare gives it)" end
  if apostate.state.mode == "sleep" then
    if apostate.hasAff("asthma") and apostate.hasAff("impatience") then return true end
    return false, "sleep mode wants asthma and impatience on him first"
  end
  if (locks.truelock or 0) >= 0.7 then return true end
  return false, string.format("truelock %d%% (the sleep wants 70)", math.floor((locks.truelock or 0) * 100 + 0.5))
end

-- DAEGGER ELIMINATE (record 204; live AB 2026-12-17): "if you are not knocked over, paralysed, or webbed, you will
-- penetrate any defences they have set up, and plunge your daegger into your target's heart ... severing it". No health
-- or affliction condition is stated: an instakill that WE can be stopped from doing while we close in. So it goes only
-- when he cannot prone, paralyse or web us: he sleeps, or he is paralysed for certain and truelocked (70%); and not
-- while we are prone, paralysed or webbed. ELIMINATE_TRIES a target, each said once; after each RAN, the dispatcher
-- holds ELIMINATE_HOLD seconds (one echo) so that no round of ours replaces it while it closes in.
apostate.ELIMINATE_TRIES = 2
apostate.ELIMINATE_HOLD = 4

function apostate.eliminateState()
  return perTarget("apoElim", function() return { n = 0 } end)
end

function apostate.needEliminate()
  if apostate.config.eliminate == false then return false, "ELIMINATE is off (apostate.config.eliminate)" end
  local E = apostate.eliminateState()
  if E.n >= apostate.ELIMINATE_TRIES then return false, string.format("%d ELIMINATE tries on him already", E.n) end
  local me = ataxia and ataxia.afflictions or {}
  if me.prone or me.paralysis or me.webbed or me.stun or me.entangled or me.bound or me.transfixation then
    return false, "we are prone, paralysed, stunned or bound"
  end
  local tl = apostate.getLocks().truelock or 0
  local why
  if apostate.asleep() then why = "he sleeps"
  elseif apostate.getAffProb("paralysis") >= 0.99 and tl >= 0.7 then
    local ready, lwhy = apostate.lockReady()
    if not ready then return false, lwhy end
    why = "he is paralysed and truelocked"
  end
  if why then
    if rawRounds() then return false, rawRefusal("ELIMINATE (its daegger wield)") end
    -- Last, so that the third value says: everything else is right, and the daegger is worth its summon (buildPreAttack).
    if not apostate.daeggerHere() then return false, "no daegger here", true end
    return true, why
  end
  return false, string.format("he can still prone, paralyse or web us (paralysis %d%%, truelock %d%%)",
    math.floor(apostate.getAffProb("paralysis") * 100 + 0.5), math.floor(tl * 100 + 0.5))
end

-- TRAMPLE is the mount's: on foot the game refuses it, and the two refused ones then opened the VIVISECT on a target with
-- whole limbs (until v4.7.747). With TRAMPLE off the sleep path breaks no limb, so its VIVISECT wants four limbs out.
function apostate.needSleepTrample()
  if apostate.state.mode == "group" or apostate.config.trample == false then return false end
  if not (ataxiaBasher_isMounted and ataxiaBasher_isMounted()) then return false end
  if othersHere() > 0 then return false end
  return apostate.asleep() and (apostate.sleepState().tramples or 0) < apostate.TRAMPLES
end

function apostate.needSleepVivisect()
  if apostate.state.mode == "group" then return false end
  local S = apostate.sleepState()
  return apostate.asleep() and not S.vivisected
    and ((S.tramples or 0) >= apostate.TRAMPLES or (apostate.config.trample == false and apostate.limbsOut() == 4))
end

-- THE OPENER (`apoconfig opener on|off`, ON by default): CARVE PENTAGRAM (record 165: 1.00 s of balance, one a room,
-- our own blood), then SUMMON <our daemon> (record 212: 4.00 s of equilibrium). The summon needs the pentagram: against
-- Arcturus it was refused 3 of 3 ("That creature requires the presence of a pentagram to be summoned from Hell.").
-- It goes after the kill checks. Bounds, per room: OPENER_TRIES opener rounds RUN, and OPENER_REFUSALS refusal lines
-- (trigger apostate/026), each said once.
apostate.OPENER_TRIES = 2
apostate.OPENER_REFUSALS = 2

local function roomNum()
  return gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num
end

function apostate.openerState()
  ataxiaTemp = ataxiaTemp or {}
  local O, room = ataxiaTemp.apoOpener, roomNum()
  if type(O) ~= "table" or O.room ~= room then
    O = { room = room, tries = 0, refusals = 0 }
    ataxiaTemp.apoOpener = O
  end
  return O
end

function apostate.openerRefused()
  if not weAreApostate() then return end
  local O = apostate.openerState()
  O.refusals = O.refusals + 1
  if O.refusals >= apostate.OPENER_REFUSALS and not O.said then
    O.said = true
    if ataxiaEcho then
      ataxiaEcho("[Apostate] The daemon summon was refused " .. O.refusals .. " times in this room (no pentagram): no more tries here.")
    end
  end
end

-- The opener round (pieces joined by `;`), or nil and the reason.
function apostate.opener()
  local st = apostate.state
  if apostate.config.opener == false or not apostate.setting("opener") then return nil, "the opener is off (apoconfig opener on)" end
  if st.mode == "corrupt" then return nil, "corrupt mode has no opener" end
  local want = st.fiendthing or "nightmare"
  if type(ataxia) ~= "table" or type(ataxia.denizensHere) ~= "table" then return nil, "the room's denizen list is not known" end
  local here = demon()
  if here == want then return nil, "the " .. want .. " is here" end
  local pentagram = apopentagram()
  -- Another daemon in OUR pentagram: the round's swap handles it. With no pentagram the opener carves anyway, so a
  -- failed swap cannot stall it.
  if here ~= "" and here ~= false and pentagram then
    return nil, "another daemon (" .. tostring(here) .. ") is in the pentagram: the round's swap handles it"
  end
  local O = apostate.openerState()
  if O.refusals >= apostate.OPENER_REFUSALS then
    return nil, string.format("the summon was refused %d times in this room", O.refusals)
  end
  if O.tries >= apostate.OPENER_TRIES then
    if not O.triesSaid then
      O.triesSaid = true
      if ataxiaEcho then
        ataxiaEcho("[Apostate] " .. O.tries .. " opener rounds ran in this room and no " .. want .. ": no more here.")
      end
    end
    return nil, string.format("%d opener rounds in this room and no %s yet", O.tries, want)
  end
  if rawRounds() then return nil, rawRefusal("the opener (its CARVE PENTAGRAM)") end
  local pieces = {}
  if not pentagram then
    if not apostate.daeggerHere() then pieces[#pieces + 1] = "summon daegger" end
    pieces[#pieces + 1] = "wield daegger shield"
    pieces[#pieces + 1] = "carve pentagram"
  end
  pieces[#pieces + 1] = "summon " .. want
  return table.concat(pieces, ";")
end

-- The pickups combatQueue puts first are no part of a duel round: the round is ONE queue entry (the round shim,
-- ataxia_roundDeliver, ataxia/003), as the Bard's (bard.roundPrefix). The rest of combatQueue (stand, parry) stays.
-- It splits on the configured separator, as bard.roundPrefix does, and joins with `;`.
apostate.PICKUPS = { ["g body"] = true, ["g gold"] = true }
function apostate.roundPrefix()
  local pre = combatQueue and combatQueue() or ""
  local sep = (ataxia and ataxia.settings and ataxia.settings.separator) or ";"
  if type(sep) ~= "string" or sep == "" then sep = ";" end
  local esc = sep:gsub("%p", "%%%0")
  local out = {}
  for piece in (pre .. sep):gmatch("(.-)" .. esc) do
    local x = piece:match("^%s*(.-)%s*$")
    if x ~= "" and not apostate.PICKUPS[x:lower()] then out[#out + 1] = x end
  end
  if #out == 0 then return "" end
  return table.concat(out, ";") .. ";"
end

-- THE VENOM GAP (the maintainer, 2026-12-17: a weapon venom only for an affliction no class ability of ours gives).
-- Evileye gives all five truelock pieces and every class lock but haemophilia (notechis: no weapon takes it,
-- .claude/classes/serpent.md:1060). The one gap is the Shaman's class cure DAINA, shut by selarnia
-- (kb/afflictions/class-cures.md:49), a weapon venom (.claude/databases/venoms.yaml: selarnia, weapon: true). It goes by
-- DAEGGER PUNCTURE (record 202: 2.15 s of balance, bypasses rebounding; ENVENOM DAEGGER, record 164), near the lock
-- only. Bounded: VENOM_TRIES punctures RUN a target, one every VENOM_GAP seconds (no selarnia line of ours is captured).
apostate.VENOM_GAPS = { shaman = "selarnia" }
apostate.VENOM_TRIES = 3
apostate.VENOM_GAP = 10

function apostate.venomState()
  return perTarget("apoVenom", function() return { n = 0, at = -99 } end)
end

function apostate.venomGap()
  local venom = apostate.VENOM_GAPS[ataxia_targetClass and ataxia_targetClass() or ""]
  if not venom then return nil, "no class blocker that only a weapon venom gives" end
  if apostate.config.venomGap == false then return nil, "the venom gap is off (apostate.config.venomGap)" end
  if apostate.hasAff(venom) then return nil, venom .. " is on him" end
  if (apostate.getLocks().truelock or 0) < 0.7 then return nil, "the lock is not near (truelock under 70%)" end
  local G = apostate.venomState()
  if G.n >= apostate.VENOM_TRIES then return nil, string.format("%d punctures with %s already", G.n, venom) end
  if now() - G.at < apostate.VENOM_GAP then return nil, "a puncture went less than " .. apostate.VENOM_GAP .. " s ago" end
  if rawRounds() then return nil, rawRefusal("the puncture (its ENVENOM)") end
  if not apostate.daeggerHere() then return nil, "no daegger here", true end   -- as in needEliminate
  return venom
end

-- THE RUN LINE CHARGES (the review of 2026-12-17; the trap sheet's "Stamp on the confirmation line" and "Round history
-- moves when the GAME RUNS the round"). A counter moves when the game RUNS our queued round ("[System]: Running queued
-- <queue> command: <what>", trigger clean-up/001 -> apostate.queueRan), never on the key press: the maintainer holds
-- the key (1,202 rounds in 532 s). ataxiaTemp.apoPending (session state, never saved) holds the queued entries, each
-- { key, charges, at }; a later round replaces the round entry. The model: shikudoLock.onQueueRan (shikudo/007).
-- THE LAPSE (the trap sheet's "three separate facts": confirmation, lapse, refusal; "a guarded start needs a guarded
-- stop"). The run line is the confirmation. When it never comes (queue alerts off: CONFIG SHOWQUEUEALERTS ON|OFF,
-- kb/raw/help/4.6.1_queueing.txt:20; or a wording we do not read: live check 287), a pending charge older than LAPSE_S
-- is committed anyway, once, and the player is told once per target. LAPSE_S is a MODEL CHOICE: about 3 s for the
-- round to reach the game and run, plus our longest round (DEADEYES 2.0 s of balance, a 4.00 s equilibrium summon
-- x0.85 = 3.4 s), rounded to 6 s. A held key does not over-count: one pending entry per round body, and a newer
-- identical round keeps the older entry's time instead of adding one.
apostate.LAPSE_S = 6
-- The longest a pending entry waits, however often a held queue restarted its clock: our own round takes balance or
-- equilibrium again 0-2 ms after each recovery, so with the key held the queue is "held" at nearly every press (the
-- review of 8b3878c4b, F1: 30 s gave no ELIMINATE count and 70 puncture rounds). MODEL CHOICE: 3 x LAPSE_S.
apostate.LAPSE_MAX = 3 * apostate.LAPSE_S

-- A held queue (queueHeld) restarts every entry's clock: the game still holds the round (the review of b0f917a5, F1).
-- A committed entry leaves a tombstone: the late run line of the same body within LAPSE_S commits nothing (F2).
function apostate.lapse()
  local P = ataxiaTemp and ataxiaTemp.apoPending
  if type(P) ~= "table" then return 0 end
  if not weAreApostate() then
    ataxiaTemp.apoPending = {}
    return 0
  end
  local n = 0
  for i = #P, 1, -1 do
    local e = P[i]
    if queueHeld(e.key) then e.at = now() end
    if (e.at and now() - e.at >= apostate.LAPSE_S) or (e.sent and now() - e.sent >= apostate.LAPSE_MAX) then
      table.remove(P, i)
      for _, c in ipairs(e.charges) do pcall(c, "lapse") end
      ataxiaTemp.apoTomb = { key = e.key, at = now() }
      n = n + 1
      ataxiaTemp = ataxiaTemp or {}
      ataxiaTemp.apoLapseSaid = ataxiaTemp.apoLapseSaid or {}
      local who = type(e.who) == "string" and e.who:lower() or ""
      if not ataxiaTemp.apoLapseSaid[who] then
        ataxiaTemp.apoLapseSaid[who] = true
        if ataxiaEcho then
          ataxiaEcho("[Apostate] No run line came for a queued round, so its counters moved after " .. apostate.LAPSE_S
            .. " s. Turn the game's queue lines on: CONFIG SHOWQUEUEALERTS ON.")
        end
      end
    end
  end
  return n
end

-- The run line commits the entry whose body it names EXACTLY (a bare STAND is not our `stand;...` round, F6). A run line
-- of a body the lapse already committed, within LAPSE_S, commits nothing, and the identical entry queued since is
-- dropped with it (F2).
function apostate.queueRan(ran)
  local P = ataxiaTemp and ataxiaTemp.apoPending
  if type(P) ~= "table" or type(ran) ~= "string" then return false end
  if not weAreApostate() then
    ataxiaTemp.apoPending = {}
    return false
  end
  apostate.shrivelNextRun()   -- a new run line: the SHRIVEL before it has had its answer
  if ataxia_roundRan then ran = ataxia_roundRan(ran) end
  local key = ran:lower():match("^%s*(.-)%s*$")
  if key == "" then return false end
  local T = ataxiaTemp.apoTomb
  if type(T) == "table" and T.key == key and now() - T.at <= apostate.LAPSE_S then
    ataxiaTemp.apoTomb = nil
    for i = #P, 1, -1 do if P[i].key == key then table.remove(P, i) end end
    return true
  end
  for i, e in ipairs(P) do
    if e.key == key then
      table.remove(P, i)
      for _, c in ipairs(e.charges) do pcall(c, "ran") end
      if ataxia_roundSlow and ataxia_roundSlow() then ataxiaTemp.apoSlowRanAt = now() end   -- waited(): it acts later
      return true
    end
  end
  return false
end

-- A queue clear line (clean-up/001). Our own `queue addclearfull` answers with one; a clear we did not send (a `cq all`
-- elsewhere, the game) emptied the queue, so every pending entry goes, uncharged. Ours: a clearing line that the send
-- wrapper REALLY sent waits for its line in 003's own list (ataxiaTemp.roundRepeat.clears, stamped by
-- ataxia_roundRepeat; a repeat-skipped press stamps nothing). This only reads the list: 003's
-- ataxia_attackQueueCleared, called after this by the same trigger, takes the entry off.
apostate.CLEAR_WAIT = 3
function apostate.queueCleared()
  local r = ataxiaTemp and ataxiaTemp.roundRepeat
  local C = r and r.clears or {}
  for _, at in ipairs(C) do
    if now() - at <= apostate.CLEAR_WAIT then return false end
  end
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.apoPending = {}
  return true
end

-- A refusal line of ELIMINATE (trigger apostate/020: "Your daegger is not in your grasp."): its hold ends (F8).
function apostate.eliminateRefused()
  if not weAreApostate() then return end
  apostate.eliminateState().holdUntil = nil
end

-- A guard that sends nothing says why once, until a round goes out (the Magi review: no silent hold).
local function holdSay(reason)
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaTemp.apoHoldSaid == reason then return end
  ataxiaTemp.apoHoldSaid = reason
  if ataxiaEcho then ataxiaEcho("[Apostate] No round: " .. reason .. ".") end
end

--------------------------------------------------------------------------------
-- KILL CONDITION CHECKERS
--------------------------------------------------------------------------------

-- The limbs he cannot use, from the tracker. V3 holds a limb as yes or no (its simple list, 007: 1 or 0, never between),
-- so LOCK_SURE and the old 30% read the same today; the higher bar stands for a tracker that would give a share.
local LIMB_WORDS = { { "brokenleftleg", "left leg" }, { "brokenrightleg", "right leg" }, { "brokenleftarm", "left arm" },
  { "brokenrightarm", "right arm" } }
function apostate.limbsOut()
  local n = 0
  for _, l in ipairs(LIMB_WORDS) do
    if apostate.getAffProb(l[1]) >= apostate.LOCK_SURE then n = n + 1 end
  end
  return n
end
function apostate.needVivisect()
  return apostate.limbsOut() == 4
end

-- CATHARSIS reads a FRESH CONTEMPLATE only (record 226: "less than half mana"). Before 2026-12-17 it read the global
-- `pm`, which a CONTEMPLATE behind the `;` chain rarely renewed (2 "Equilibrium used: 0.85s." in 159 rounds against
-- Arcturus): a reading minutes old could fire it, or a low one hold it back.
function apostate.needCatharsis()
  local m = apostate.targetMana()
  return m ~= nil and m < apostate.config.catharsisThreshold
end

-- His health (%) from a FRESH ASSESS of THIS target (trigger 698 and the party's calls stamp the name and the time, 016).
-- Until 2026-12-18 the last reading counted whoever it was of and however old: a low reading of the last target fired
-- CORRUPT on a new one, which lifts our curses.
apostate.ASSESS_FRESH = 10
function apostate.targetHealth()
  local t = ataxiaTemp
  if type(t) ~= "table" or type(t.lastAssess) ~= "number" or type(target) ~= "string" then return nil end
  if type(t.lastAssessWho) ~= "string" or t.lastAssessWho:lower() ~= target:lower() then return nil end
  if type(t.lastAssessAt) ~= "number" or now() - t.lastAssessAt > apostate.ASSESS_FRESH then return nil end
  return t.lastAssess
end

-- DEMON CORRUPT lifts every curse our evileye laid (record 224), so it is an execute that kills, or (solo only) the
-- old mana setup for CATHARSIS. In a group it is the execute only: the group's lock pieces are ours too.
function apostate.needCorrupt()
  -- Health-based kill: corrupt damage >= assessed health
  local hp = apostate.targetHealth()
  if hp and hp <= apostate.corruptDmg() then return true end
  if apostate.state.mode == "group" then return false end
  -- Mana-based setup: corrupt will push mana into catharsis range
  local m = apostate.targetMana()
  if m and (m - apostate.corruptDmg() <= 15) and
     not apostate.hasAff("anorexia") and not apostate.hasAff("slickness") then
    return true
  end
  return false
end

--------------------------------------------------------------------------------
-- THE FINISH (2026-12-18). The maintainer: "there are faster ways to kill them after locking them"; "Apostate can also
-- vivisect and corrupt as kills too". Until then only ELIMINATE, CORRUPT or CATHARSIS could end a lock, and a locked
-- target got voyria for ever. apostate.kills() lists every kill with: allowed or not, why, and the seconds from this round
-- to the death; apostate.chooseKill() takes the fastest. The table, its sources and the simulation:
-- .claude/classes/apostate.md, "The finish".
--   vivisect   four limbs out (record 157; Pharaus: four BROKEN limbs, Claes log Lc 1050-1060): now.
--   catharsis  under half mana (record 226), a fresh CONTEMPLATE, our Baalzadeen here: now.
--   corrupt    our damage estimate at or above his fresh ASSESS, our Baalzadeen here: now (the estimate is UNVERIFIED).
--   trample    then vivisect: 3.7 s a trample (ANOTHER PLAYER, two players); a paralysed target counts as prone (Tabethys,
--              3 of 3; record 1472 lists paralysed under prone); all four limbs at once 3 of 4 times, three the other time.
--              Mounted, solo, nobody else in the room (record 1531: it crushes anyone prone).
--   shrivel    then vivisect: 1.79 s a limb OURS (record 129: 2.10 s BASE of equilibrium, 300 mana, no prone condition).
--              Mending is shut by slickness, RESTORE and the tree by paralysis. One target only, so a group may use it.
--   eliminate  record 204 names no time and no log shows one: it goes when no kill with a known time may.
-- The timed kills wait for the class blocker (classLock: his class cure would undo the lock meanwhile) and for a due
-- puncture. Bounds, per target: MISSES SHRIVELs that spent no equilibrium, tramples with no limb line or refused VIVISECTs
-- end that route, said once. BEHEAD (Weaponry, record 1472) is slower (10 s, ANOTHER PLAYER) and needs a sword: not here.
--------------------------------------------------------------------------------
apostate.SHRIVEL_S = 1.79
apostate.TRAMPLE_S = 3.7
apostate.TRAMPLE_ALL = 0.75   -- the share of the captured tramples that took all four limbs (3 of 4)
apostate.FINISH_MISSES = 2
apostate.ANSWER_S = 1.0       -- the game answers a command that ran within this (the cost line comes in the same packet)
apostate.LIMB_MANA = 300      -- one SHRIVEL, one VIVISECT (records 129, 157)
-- Under retardation a command acts about 1.05 s after its run line (OURS, inferred from a log), so its answer may come that
-- much later. 1.2 s is the round shim's own gap between two slowed commands (ataxia/003, ROUND_SLOW_GAP).
apostate.SLOW_S = 1.2
apostate.PACKET_S = 0.1       -- lines and GMCP of one packet come within this (MODEL CHOICE)

-- Did the run at `at` go out slowed? queueRan stamps apoSlowRanAt after the charges, so it is never before `at`.
local function ranSlow(at)
  local slow = ataxiaTemp and ataxiaTemp.apoSlowRanAt
  return slow ~= nil and slow >= at
end
-- Is the answer to what ran at `at` overdue? The one wait of every finisher and of the strip.
local function waited(at)
  return now() - at > apostate.ANSWER_S + (ranSlow(at) and apostate.SLOW_S or 0)
end

function apostate.finishState()
  return perTarget("apoFinish", function() return { shrivel = 0, trample = 0, vivisect = 0 } end)
end

local function missed(F, kind, who, text)
  F[kind] = F[kind] + 1
  if F[kind] == apostate.FINISH_MISSES and ataxiaEcho then
    ataxiaEcho("[Apostate] " .. text .. " " .. F[kind] .. " times: that kill is off for " .. tostring(who) .. ".")
  end
end

-- A block line of ours on him since `at` (a shield, a ward: 017, "A blocked attack"): the finisher is neither landed nor
-- refused. It marks no limb, forgets none and counts no miss; the line gives him the shield, so DEMON STRIP is next.
local function blocked(who, at)
  return ataxia_blockedSince ~= nil and ataxia_blockedSince(who, at) ~= nil
end

-- Is he out of our room (GMCP Room.Players)? Then a finisher that brought nothing is no miss: he left.
local function gone(who)
  local here = ataxia and ataxia.playersHere
  if type(here) ~= "table" or type(who) ~= "string" then return false end
  for _, name in ipairs(here) do
    if type(name) == "string" and name:lower() == who:lower() then return false end
  end
  return true
end

-- The SHRIVEL that ran took the limb. Three signs, and the first one ends the wait, so one SHRIVEL counts once:
--   its own line, "You touch Ulvin's left leg, and it shrivels away." (trigger various_salve_lines/003, which marks the limb
--   that the line names; the pattern is ours, no capture is known: live check 691);
--   the game's cost line ("Equilibrium used: 1.79s.", trigger curing_bals/014), only with CONFIG SEEBALANCES, which is
--   off by default;
--   GMCP Char.Vitals with eq "0" inside the wait (`waited`) after the run line (apostate.onVitals stamps it when it comes: a round later
--   the equilibrium can be back, 1.79 s OURS, and Rain makes it shorter).
-- GMCP can reach us before the text of its packet (kb/mechanics/balance-and-queueing.md, "A tumble's landing"). So the
-- vitals only leave a mark, and the mark is judged at the next vitals or round, when a block line of that packet has been
-- read; and the vitals of the SHRIVEL's own packet can come before its run line: eq was "0" at the run line and no vitals
-- in ANSWER_S said otherwise (a refused SHRIVEL leaves equilibrium up, and the game says so). The same order for the NEXT
-- round: its vitals come before its run line, so a loss under PACKET_S old at a run line is that round's, not the
-- SHRIVEL's (until the re-review of 2026-12-18 a refused SHRIVEL and then a CONTEMPLATE gave a limb).
local function shrivelTook(S)
  ataxiaTemp.apoShrivel = nil
  apostate.finishState().shrivel = 0
  tarAffed(S.aff)
  return true
end
function apostate.shrivelLine(name)
  if not weAreApostate() or not forTarget(name) then return false end
  local F = apostate.finishState()
  F.shrivel, F.shrivelLineAt = 0, now()
  ataxiaTemp.apoShrivel = nil
  return true
end
function apostate.costLine(which, seconds)
  local S = ataxiaTemp and ataxiaTemp.apoShrivel
  local secs = tonumber(seconds)
  if not S or which ~= "Equilibrium" or not secs then return false end
  if waited(S.at) or not forTarget(S.who) or secs < 1.3 or secs > 2.2 then return false end
  if blocked(S.who, S.at) then ataxiaTemp.apoShrivel = nil return false end
  return shrivelTook(S)
end
-- The judgement: the limb, a miss (it ran and the equilibrium stayed: a refusal), or neither (a block line, another target,
-- he left).
function apostate.shrivelAnswer()
  local S = ataxiaTemp and ataxiaTemp.apoShrivel
  if not S then return end
  ataxiaTemp.apoShrivel = nil
  if not forTarget(S.who) or blocked(S.who, S.at) then return end
  if S.eqDown or (S.eqOutAtRun and not S.eqUp) then return shrivelTook(S) end
  if gone(S.who) then return end
  missed(apostate.finishState(), "shrivel", S.who, "SHRIVEL ran and spent no equilibrium")
end
-- A run line of ours after it (apostate.queueRan). A slowed SHRIVEL that has not acted yet is left alone: another queue's
-- command, or the same round again, which cancels it.
function apostate.shrivelNextRun()
  local S = ataxiaTemp and ataxiaTemp.apoShrivel
  if not S then return end
  if S.eqDown and now() - S.eqDownAt < apostate.PACKET_S and now() - S.at >= apostate.PACKET_S then
    S.eqDown, S.eqDownAt = nil, nil
  end
  if not S.eqDown and ranSlow(S.at) and now() - S.at < apostate.ANSWER_S then return end
  apostate.shrivelAnswer()
end
local function eqOut()
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  return v ~= nil and v.eq == "0"
end
-- Every gmcp.Char.Vitals (the handler at the end of this block): nothing to do without a SHRIVEL that waits.
function apostate.onVitals()
  local S = ataxiaTemp and ataxiaTemp.apoShrivel
  if not S then return end
  if S.eqDown then
    if now() - S.eqDownAt >= apostate.PACKET_S then apostate.shrivelAnswer() end   -- else its packet's text is still to come
    return
  end
  if waited(S.at) then return apostate.shrivelAnswer() end
  if eqOut() then S.eqDown, S.eqDownAt = true, now() else S.eqUp = true end
end

-- He left our room (gmcp.Room.RemovePlayer), or we left his (gmcp.Room.Players without him): what ran inside the wait has
-- no answer to give, so it is no miss and no limb is forgotten. An older mark is judged at the next round as before.
function apostate.targetLeft(event)
  if event == "gmcp.Room.RemovePlayer" then
    if not forTarget(gmcp and gmcp.Room and gmcp.Room.RemovePlayer) then return end
  else
    for _, p in pairs(gmcp and gmcp.Room and gmcp.Room.Players or {}) do
      if type(p) == "table" and forTarget(p.name) then return end
    end
  end
  local F = apostate.finishState()
  local function fresh(at) return at ~= nil and not waited(at) end
  if fresh(F.trampleAt) then F.trampleAt = nil end
  if fresh(F.vivisectAt) then F.vivisectAt = nil end
  local S = ataxiaTemp.apoShrivel
  if S and fresh(S.at) and forTarget(S.who) and not S.eqDown then ataxiaTemp.apoShrivel = nil end
end

-- The handlers' ids are on ataxiaTemp, so a reload replaces them.
ataxiaTemp = ataxiaTemp or {}
if type(ataxiaTemp.apoFinishH) == "table" and killAnonymousEventHandler then
  for _, id in ipairs(ataxiaTemp.apoFinishH) do pcall(killAnonymousEventHandler, id) end
end
if registerAnonymousEventHandler then
  ataxiaTemp.apoFinishH = {
    registerAnonymousEventHandler("gmcp.Char.Vitals", function() apostate.onVitals() end),
    registerAnonymousEventHandler("gmcp.Room.RemovePlayer", function(event) apostate.targetLeft(event) end),
    registerAnonymousEventHandler("gmcp.Room.Players", function(event) apostate.targetLeft(event) end),
  }
end

-- Our trample (trigger apostate/028) and each limb it takes (apostate/029): within ANSWER_S of our own whip line only,
-- also under retardation: the whip line comes when the trample acts, and the limb lines are in its packet.
function apostate.noteWhip()
  if not weAreApostate() then return end
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.apoWhipAt = now()
end
function apostate.noteTrampleLimb(side, part, name)
  local at = ataxiaTemp and ataxiaTemp.apoWhipAt
  if not at or now() - at > apostate.ANSWER_S or not forTarget(name) then return false end
  local F = apostate.finishState()
  F.trample, F.trampleAt, F.limbAt = 0, nil, now()
  tarAffed("broken" .. side .. part)
  return true
end

-- What a finisher that ran left behind, read at the next round: no answer inside the wait is a miss. A VIVISECT that
-- leaves him alive had fewer than four limbs (the victim sees "his hand stops short of it"): the limbs are forgotten.
local function trampleFailed(F, who, at)
  if not blocked(who, at) and not gone(who) then missed(F, "trample", who, "TRAMPLE broke no limb") end
end
local function vivisectFailed(F, who, at)
  if blocked(who, at) or gone(who) then return end
  if forTarget(who) then
    for _, l in ipairs(LIMB_WORDS) do erAff(l[1]) end
  end
  missed(F, "vivisect", who, "VIVISECT did not kill")
end
-- THE LAPSE of a finisher (LAPSE_S after the send, no run line): the answer is long past, so no stamp is set that a round
-- later would read as "no answer" (until v4.7.747 a TRAMPLE that had broken its limbs counted a miss this way). What came
-- since the SEND decides at once: its own line = landed; a block = nothing; neither = a miss, so the route keeps its bound
-- when no run line ever comes.
local function finishLapsed(kind, F, who, sentAt)
  if kind == "vivisect" then vivisectFailed(F, who, sentAt)
  elseif kind == "trample" then
    if not (F.limbAt and F.limbAt >= sentAt) then trampleFailed(F, who, sentAt) end
  elseif not (F.shrivelLineAt and F.shrivelLineAt >= sentAt) and not blocked(who, sentAt) and not gone(who) then
    missed(F, "shrivel", who, "SHRIVEL was not confirmed")
  end
end
function apostate.finishAnswers()
  local S, F = ataxiaTemp and ataxiaTemp.apoShrivel, apostate.finishState()
  if S and (S.eqDown or waited(S.at)) then apostate.shrivelAnswer() end
  if F.trampleAt and waited(F.trampleAt) then
    local at = F.trampleAt
    F.trampleAt = nil
    trampleFailed(F, target, at)
  end
  if F.vivisectAt and waited(F.vivisectAt) then
    local at = F.vivisectAt
    F.vivisectAt = nil
    vivisectFailed(F, target, at)
  end
  apostate.stripAnswer()
end

-- A summon of ours ran and the Baalzadeen may still be on the way. Until v4.7.747 this was a flag that only two game
-- lines cleared: a summon that brought nothing latched it for the session, and CATHARSIS, CORRUPT and DEMON STRIP never
-- went again. SUMMON_WAIT: the summon is 2.00 s of equilibrium BASE (record 166); 5 s is a MODEL CHOICE.
apostate.SUMMON_WAIT = 5
function apostate.summonPending()
  local at = apostate.state.baalzadeenSummonedAt
  return at ~= nil and now() - at < apostate.SUMMON_WAIT
end

-- Why our Baalzadeen cannot act now, or nil. "Your Baalzadeen lacks the power to do your bidding." (trigger apostate/019)
-- stops CATHARSIS, CORRUPT and DEMON STRIP for NO_POWER_S. No record says how fast its power comes back: 20 s is a MODEL
-- CHOICE, and one refused round is the price of a try that comes too early.
apostate.NO_POWER_S = 20
function apostate.noPower()
  if not weAreApostate() then return end
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.apoNoPowerAt = now()
  local F = apostate.finishState()
  F.strips, F.stripFrom = 0, nil   -- a refused strip proves nothing about his shield
  if ataxiaEcho then
    ataxiaEcho("[Apostate] The Baalzadeen lacks the power: no CATHARSIS, CORRUPT or DEMON STRIP for " .. apostate.NO_POWER_S .. " s.")
  end
end
local function demonOff()
  if type(ataxia) == "table" and type(ataxia.denizensHere) == "table" and not baalzadeen() then
    return "our Baalzadeen is not here"
  end
  local at = ataxiaTemp and ataxiaTemp.apoNoPowerAt
  if at and now() - at < apostate.NO_POWER_S then return "our Baalzadeen lacks the power" end
  return nil
end

-- May a timed kill start: the truelock at 70%, the class blocker on him, no puncture due. False and the reason.
function apostate.lockReady()
  local tl = apostate.getLocks().truelock or 0
  if tl < apostate.LOCK_SURE then
    return false, string.format("truelock %d%% (wants 70)", math.floor(tl * 100 + 0.5))
  end
  local name = apostate.classLock()
  if name and name ~= "voyria" and not apostate.hasAff(name) then return false, "the class blocker " .. name .. " first" end
  local venom = apostate.venomGap()
  if venom then return false, "the class blocker " .. venom .. " first (a puncture is due)" end
  return true, "truelocked"
end

-- DEMON STRIP (trigger apostate/030). "You bid your Baalzadeen to strip a defence from Ulvin." names the target and not the
-- defence; the next line does ("His shield defence is stripped."), and names nobody. So the first stamps OUR target and
-- the second, within STRIP_S, takes the shield off. Until v4.7.747 nothing did, and DEMON STRIP went without end.
apostate.STRIP_S = 1
function apostate.noteStrip(name)
  if not weAreApostate() then return end
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.apoStrip = forTarget(name) and { who = name, at = now() } or nil
end
function apostate.noteShieldStripped()
  local S = ataxiaTemp and ataxiaTemp.apoStrip
  if not S then return false, "no DEMON STRIP of ours on our target before this line" end
  ataxiaTemp.apoStrip = nil
  if now() - S.at > apostate.STRIP_S or not forTarget(S.who) then return false, "the strip was too long ago, or the target changed" end
  local F = apostate.finishState()
  F.strips, F.stripFrom, F.stripOffAt, F.strippedAt = 0, nil, nil, now()
  erAff("shield")
  return true
end
-- The strip's bound (2026-12-18): STRIP_TRIES strips that ran, with no "shield defence is stripped" and no new block line of
-- his shield, mean that the belief is wrong (he lost it unseen). It is dropped, once and said; a shield that is there after
-- all gives itself back with the next block line (triggers 167 and 275). Then the strip does not work on him, so it pauses for
-- NO_POWER_S and the round is curses; without the pause two strips, a blocked SHRIVEL and the shield again went round for
-- ever. A shield that a block line named between the strips keeps the belief, and pauses the strip too.
apostate.STRIP_TRIES = 2
function apostate.stripAnswer()
  local F = apostate.finishState()
  if not apostate.hasAff("shield") then F.strips, F.stripFrom = 0, nil return end
  if (F.strips or 0) < apostate.STRIP_TRIES or not waited(F.stripAt) then return end
  local kind = ataxia_blockedSince and ataxia_blockedSince(target, F.stripFrom)
  F.strips, F.stripFrom, F.stripOffAt = 0, nil, now()
  if kind == "shield" then return end
  erAff("shield")
  if ataxiaEcho then
    ataxiaEcho("[Apostate] " .. apostate.STRIP_TRIES .. " DEMON STRIPs took no shield off " .. tostring(target)
      .. " and no attack hit one: he has no shield.")
  end
end

-- TRAMPLE: a sleeper (the sleep finisher's own two), or a truelocked target.
local function trampleCheck(n)
  local F, S = apostate.finishState(), apostate.sleepState()
  if apostate.needSleepTrample() then
    return true, apostate.TRAMPLE_S * (apostate.TRAMPLES - (S.tramples or 0)), "he sleeps"
  end
  local ready, lwhy = apostate.lockReady()
  local no
  if apostate.config.trample == false then no = "TRAMPLE is off (apostate.config.trample)"
  elseif apostate.state.mode == "group" then no = "no trample in a group"
  elseif n == 4 then no = "his limbs are out"
  elseif F.vivisect >= apostate.FINISH_MISSES then no = "VIVISECT did not kill him " .. F.vivisect .. " times"
  elseif F.trample >= apostate.FINISH_MISSES then no = "it broke no limb " .. F.trample .. " times"
  elseif not (ataxiaBasher_isMounted and ataxiaBasher_isMounted()) then no = "we are not known to be mounted"
  elseif othersHere() > 0 then no = "another player is here (it crushes anyone prone)"
  elseif not ready then no = lwhy end
  if no then
    return false, nil, string.format("%s; asleep %s, %d of %d tramples this sleep", no, tostring(apostate.asleep()),
      S.tramples or 0, apostate.TRAMPLES)
  end
  -- One trample took all four limbs 3 of 4 times, else three: with a limb out already one is enough.
  local casts = n > 0 and 1 or (2 - apostate.TRAMPLE_ALL)
  return true, apostate.TRAMPLE_S * casts, string.format("%s, %d of 4 limbs out", lwhy, n)
end

local function shrivelCheck(n)
  local F = apostate.finishState()
  local ready, lwhy = apostate.lockReady()
  local mp = tonumber(ataxia and ataxia.vitals and ataxia.vitals.mp)
  local plan = apostate.LIMB_MANA * (4 - n + 1)   -- every SHRIVEL still to come, and the VIVISECT
  local no
  if apostate.config.shrivel == false then no = "SHRIVEL is off (apostate.config.shrivel)"
  elseif n == 4 then no = "his limbs are out"
  elseif F.vivisect >= apostate.FINISH_MISSES then no = "VIVISECT did not kill him " .. F.vivisect .. " times"
  elseif F.shrivel >= apostate.FINISH_MISSES then no = "SHRIVEL was not confirmed " .. F.shrivel .. " times"
  elseif mp and mp < plan then no = string.format("our mana is %d (%d SHRIVELs and the VIVISECT cost %d)", mp, 4 - n, plan)
  elseif not ready then no = lwhy end
  if no then return false, nil, string.format("%s; %d of 4 limbs out", no, n) end
  return true, apostate.SHRIVEL_S * (4 - n), string.format("%s, %d of 4 limbs out", lwhy, n)
end

-- Every kill: { name, ok, secs (to the death; nil = not known), why }, in a fixed order that breaks a tie.
function apostate.kills()
  local out = {}
  local function add(name, ok, secs, kwhy) out[#out + 1] = { name = name, ok = ok and true or false, secs = secs, why = kwhy } end
  local n, F, S = apostate.limbsOut(), apostate.finishState(), apostate.sleepState()
  -- A VIVISECT that our mana does not pay for is refused, and a refused one forgets the four limbs: it waits (record 157).
  local mp = tonumber(ataxia and ataxia.vitals and ataxia.vitals.mp)
  local poor = mp ~= nil and mp < apostate.LIMB_MANA
  add("vivisect", not poor and (apostate.needSleepVivisect() or (n == 4 and F.vivisect < apostate.FINISH_MISSES)), 0,
    string.format("%d of 4 limbs broken; asleep %s, %d of %d tramples, vivisected %s, refused %d%s", n,
      tostring(apostate.asleep()), S.tramples or 0, apostate.TRAMPLES, tostring(S.vivisected == true), F.vivisect,
      poor and string.format("; our mana is %d (it costs %d)", mp, apostate.LIMB_MANA) or ""))
  local m, away = apostate.targetMana(), demonOff()
  add("catharsis", apostate.needCatharsis() and not away, 0,
    string.format("target mana %s (catharsis below %d; a CONTEMPLATE under %d s old counts)%s",
      m and string.format("%.0f%%", m) or "not read", apostate.config.catharsisThreshold, apostate.MANA_FRESH,
      away and "; " .. away or ""))
  local dmg, hp = apostate.corruptDmg(), apostate.targetHealth()
  add("corrupt", apostate.needCorrupt() and not away, 0,
    string.format("corrupt damage %.0f vs assessed health %s; mana after it %s (wants 15 or less, with no anorexia or slickness)%s",
      dmg, tostring(hp or "none fresh"), m and string.format("%.0f%%", m - dmg) or "not read",
      away and "; " .. away or ""))
  local ok, secs, kwhy = trampleCheck(n)
  add("trample", ok, secs, kwhy)
  ok, secs, kwhy = shrivelCheck(n)
  add("shrivel", ok, secs, kwhy)
  -- A magic shield stops these (it does not stop CORRUPT's curse or ELIMINATE, "any defences", record 204): DEMON STRIP
  -- goes first, and with no Baalzadeen to strip it, or while the strip pauses (apostate.stripAnswer), the kill may not go.
  if apostate.hasAff("shield") then
    local noStrip = away and away .. " to strip it"
    if not noStrip and F.stripOffAt and now() - F.stripOffAt < apostate.NO_POWER_S then
      noStrip = apostate.STRIP_TRIES .. " DEMON STRIPs took nothing off him"
    end
    for _, k in ipairs(out) do
      if k.ok and k.name ~= "corrupt" then
        if noStrip then k.ok, k.why = false, "his shield is up and " .. noStrip .. "; " .. k.why
        else k.strip, k.secs = true, k.secs + 1.53 end
      end
    end
  end
  ok, kwhy = apostate.needEliminate()
  add("eliminate", ok, nil, kwhy)
  return out
end

-- The fastest kill allowed now and the runner-up (or nil, nil), then the whole list. When the fastest one waits for DEMON
-- STRIP, an allowed ELIMINATE goes before it: "you will penetrate any defences they have set up" (record 204). Its tries
-- and its hold bound it, then the strip goes.
function apostate.chooseKill()
  local list, best, second = apostate.kills(), nil, nil
  local function before(a, b) return b == nil or (a.secs or math.huge) < (b.secs or math.huge) end
  for _, k in ipairs(list) do
    if k.ok then
      if before(k, best) then best, second = k, best
      elseif before(k, second) then second = k end
    end
  end
  if best and best.strip then
    for _, k in ipairs(list) do
      if k.ok and k.name == "eliminate" then best, second = k, best end
    end
  end
  return best, second, list
end

function apostate.nextShrivelLimb()
  for _, l in ipairs(LIMB_WORDS) do
    if apostate.getAffProb(l[1]) < apostate.LOCK_SURE then return l[2], l[1] end
  end
end

function apostate.needSap()
  local m = apostate.targetMana()
  return m ~= nil and m <= apostate.config.sapThreshold and m > apostate.config.catharsisThreshold
end

--------------------------------------------------------------------------------
-- PRE/POST ATTACK BUILDERS
-- Pre: bloodpact setup, daegger summon for ELIMINATE and the puncture
-- Post: bloodworm summon, daemon resummon, disfigure for disloyalty
--------------------------------------------------------------------------------

-- The daegger in hand: SUMMON DAEGGER costs 300 mana and equilibrium (record 159), so it goes only when none is here.
local function daeggerInHand()
  return (apostate.daeggerHere() and "" or "summon daegger;") .. "wield daegger shield;"
end

function apostate.buildPreAttack()
  local state = apostate.state

  -- Bloodpact if fresh blood and no pentagram
  if state.freshblood and apopentagram and not apopentagram() then
    return daeggerInHand() .. "demon bloodpact " .. target ..
           " for " .. state.fiendthing .. ";order " .. state.fiendthing .. " kill " .. target .. ";"
  end

  -- The daegger, when the attack that uses it is due but for it: ELIMINATE or the puncture. Until 2026-12-18 it was summoned
  -- for any prone target and below the CATHARSIS mana, and neither uses it (CATHARSIS is the daemon's, record 226): 300 of
  -- our mana and the equilibrium that the DEADEYES behind it waits for.
  local _, _, forEliminate = apostate.needEliminate()
  local _, _, forPuncture = apostate.venomGap()
  if forEliminate or forPuncture then return daeggerInHand() end

  return nil
end

function apostate.buildPostAttack()
  local state = apostate.state
  local c1 = apostate.getCurse1()
  local c2 = apostate.getCurse2()

  -- Summon bloodworms if fresh blood available
  if bloodworm and not bloodworm() and state.freshblood then
    return ";summon bloodworms"
  end

  -- Dispel wrong daemon and resummon correct one
  -- "" is no daemon in sight: another player's pentagram, or ours between two summons (then the opener summons).
  -- What DISPEL PENTAGRAM removes (the daemon in it, or the pentagram itself) is a live check (docs/live-checks.md):
  -- if it is the pentagram, the summon after it is refused, and the refusal line (trigger apostate/026) counts here,
  -- so after apostate.OPENER_REFUSALS refusals in one room this swap is not sent again.
  local here = demon and demon() or ""
  if here ~= "" and here ~= state.fiendthing and apopentagram and apopentagram()
     and apostate.openerState().refusals < apostate.OPENER_REFUSALS then
    return ";" .. daeggerInHand() .. "dispel pentagram;summon " .. state.fiendthing
  end

  -- Disfigure for disloyalty
  if state.wantDisloyalty and apostate.hasAff("asthma") and not apostate.hasAff("disloyalty") then
    return ";disfigure " .. target
  end

  return nil
end

--------------------------------------------------------------------------------
-- UNIFIED ATTACK BUILDER
-- The fastest kill allowed now (apostate.chooseKill; DEMON STRIP first when his shield stops it), else the puncture, else
-- DEADEYES (default curse delivery)
--------------------------------------------------------------------------------

function apostate.buildAttack()
  local atk = apostate.roundPrefix()
  local c1 = apostate.getCurse1()
  local c2 = apostate.getCurse2()

  -- Pre/post attack commands
  local preCmd = apostate.buildPreAttack()
  local postCmd = apostate.buildPostAttack()

  -- The kill of this round. apostate.state.core is the attack alone (the raw-mode round). A kill round carries nothing
  -- that spends the equilibrium or the balance it needs: no daegger summon, no daemon swap, no Baalzadeen summon (dispatch).
  local kill, second = apostate.chooseKill()
  why.kill, why.second = kill, second
  local act = kill and (kill.strip and "demon strip" or kill.name)
  local foot = (ataxiaTemp and ataxiaTemp.mounted == false) and "" or "dismount;"
  if act then why.act, preCmd, postCmd = act, nil, nil end
  if act == "vivisect" then
    apostate.state.core = "vivisect " .. target
    atk = atk .. "wield shield;" .. foot .. "vivisect " .. target .. ";assess " .. target

  elseif act == "eliminate" then
    apostate.state.core = "daegger eliminate " .. target
    atk = atk .. "wield daegger shield;daegger eliminate " .. target

  elseif act == "trample" then
    apostate.state.core = "trample"
    atk = atk .. "wield shield;trample;assess " .. target

  elseif act == "shrivel" then
    local limb = apostate.nextShrivelLimb()
    apostate.state.core = "shrivel " .. limb .. " " .. target
    atk = atk .. "wield shield;" .. foot .. apostate.state.core

  elseif act == "corrupt" then
    apostate.state.core = "demon corrupt " .. target .. " paralysis"
    atk = atk .. "wield shield;demon corrupt " .. target .. " paralysis;assess " .. target

  elseif act then   -- demon strip, catharsis
    apostate.state.core = act:find("^demon ") and (act .. " " .. target) or ("demon " .. act .. " " .. target)
    atk = atk .. "wield shield;" .. apostate.state.core .. ";assess " .. target

  elseif apostate.venomGap() then
    local venom = apostate.venomGap()
    why.act = "puncture"
    apostate.state.core = "daegger puncture " .. target
    atk = atk .. "wield daegger shield;envenom daegger with " .. venom .. ";daegger puncture " .. target

  else
    -- Default: DEADEYES curse delivery
    why.act = "deadeyes"
    apostate.state.core = "deadeyes " .. target .. " " .. c1 .. " " .. c2
    if c1 == "sleep" and c2 == "sleep" and apostate.sleepState().form == "stare" then
      apostate.state.core = "stare " .. target .. " sleep"
    end
    atk = atk .. "wield shield;" .. apostate.state.core

    -- DISFIGURE (equilibrium) fires on our stare line of this round (a one-shot trigger armed in dispatch): it cannot go
    -- before the DEADEYES, which needs equilibrium up. Phase 3 (the asthma check, `apoconfig check`): on the round that
    -- curses manaleech while asthma is believed; else (check off, or mode mental) on the asthma round as before. Once per
    -- asthma (apostate.disfigureCue).
    local cue = apostate.disfigureCue(c1, c2)
    if cue and not apostate.state.disfigureSent then
      apostate.state.pendingDisfigure = cue
      apostate.state.disfigureSent = true
      apostate.state.disfigureFor, apostate.state.disfigureWord = target, apostate.disfigureWords(cue)   -- the armed trigger waits for these (dispatch)
    end

    atk = atk .. ";assess " .. target

    -- CONTEMPLATE only when no fresh reading is there (apostate.contemplateDue): every round it spent 0.85 s of
    -- equilibrium that the next DEADEYES waits for.
    apostate.state.huntRider = nil
    if not postCmd and apostate.contemplateDue() then
      atk = atk .. ";contemplate " .. target
    elseif not postCmd and apostate.huntDue() then
      -- DAEGGER HUNT (record 161: 4.00 s of equilibrium) once per MENTAL route, last: it spends the equilibrium that
      -- ASSESS and CONTEMPLATE would need. `apoconfig hunt` (OFF until live check 554).
      atk = atk .. ";daegger hunt " .. target
      apostate.state.huntRider = true
    end
  end

  return preCmd, atk, postCmd
end

--------------------------------------------------------------------------------
-- MAIN DISPATCH
-- Entry point called by all backward-compat wrappers and aliases.
-- Validates target, selects curses, builds attack, ensures baalzadeen, sends.
--------------------------------------------------------------------------------

--------------------------------------------------------------------------------
-- THE DECISION LOG: the round's record (see the block after `apostate.curses`).
-- The finishers in buildAttack's order; `killWhy` reads each one's condition the way its
-- need* check does, so the same text is a skip (not due) or the pick's reason (due).
--------------------------------------------------------------------------------
local KILL_LADDER = { "vivisect", "eliminate", "demon strip", "trample", "catharsis", "corrupt", "puncture", "shrivel",
  "opener", "deadeyes" }
local CURSE_AFF = apostate.CURSE_AFF

-- "7.2 s to the kill", "kills now" or "no time known".
local function secsText(k)
  if not k.secs then return "no time known" end
  return k.secs == 0 and "kills now" or string.format("%.1f s to the kill", k.secs)
end

local function killWhy(stage)
  if stage == "opener" then
    return tostring(apostate.state.openerWhy or "the opener ran")
  elseif stage == "demon strip" then
    return string.format("shield %s, no kill that it stops is due", apostate.hasAff("shield") and "up" or "down")
  elseif stage == "puncture" then
    local v, why2 = apostate.venomGap()
    return v and ("a " .. v .. " puncture is due") or tostring(why2)
  end
  for _, k in ipairs(apostate.kills()) do
    if k.name == stage then return (k.ok and "allowed, " .. secsText(k) .. ": " or "") .. tostring(k.why) end
  end
  return ""
end

local function curseWhy(c)
  if c == "sicken" then
    return string.format("sicken (manaleech %d%%, slickness %d%%)", whyPct("manaleech"), whyPct("slickness"))
  end
  local aff = CURSE_AFF[c] or c
  return string.format("%s (%s %d%%)", tostring(c), tostring(aff), whyPct(aff))
end

-- The finishers above the pick, the riders (`+name`: they ride), then the buffered curse
-- refusals (a curse that one slot chose is left out).
local function writeSkips(act, preCmd, postCmd, summoned, armed)
  local W = ataxiaWhy
  for _, stage in ipairs(KILL_LADDER) do
    if stage == act then break end
    W.skip(stage, "%s", killWhy(stage))
  end
  if preCmd then
    if preCmd:find("bloodpact", 1, true) then
      W.skip("+bloodpact", "fresh blood and no pentagram: pact for %s", tostring(apostate.state.fiendthing))
    else
      W.skip("+daegger", "ELIMINATE or the puncture is due, and no daegger here")
    end
  end
  if postCmd then
    if postCmd:find("bloodworms", 1, true) then W.skip("+bloodworms", "fresh blood")
    elseif postCmd:find("dispel pentagram", 1, true) then
      W.skip("+resummon", "the pentagram holds another daemon: %s wanted", tostring(apostate.state.fiendthing))
    elseif postCmd:find("disfigure", 1, true) then W.skip("+disfigure", "disloyalty wanted and asthma up") end
  end
  if summoned then W.skip("+baalzadeen", "no Baalzadeen: summon sent (the next one waits " .. apostate.SUMMON_WAIT .. " s)") end
  if armed then
    W.skip("+disfigure probe", "DISFIGURE fires on our curse of %s line%s", tostring(armed),
      armed == "asthma" and "" or " (the asthma check: two smokeables, then watch for his smoke)")
  end
  if act ~= "deadeyes" then return end
  -- A curse both slots refused is one skip: "1: ..., 2: ..." (the frame keeps one reason per name).
  local c1, c2 = apostate.curses[1], apostate.curses[2]
  local order, text = {}, {}
  for i = 1, why.n do
    local name = why.buf[2 * i - 1]
    if name ~= c1 and name ~= c2 then
      if text[name] then text[name] = text[name] .. ", " .. why.buf[2 * i]
      else order[#order + 1] = name; text[name] = why.buf[2 * i] end
    end
  end
  for _, name in ipairs(order) do W.skip(name, "%s", text[name]) end
end

local function pickBody(preCmd, postCmd, summoned, armed)
  local W = ataxiaWhy
  local act = why.act or "?"
  writeSkips(act, preCmd, postCmd, summoned, armed)
  if act == "deadeyes" then
    local c1, c2 = apostate.curses[1], apostate.curses[2]
    -- The stuck list (v4.7.700): the [APO] line now prints only when the pair changes, so the record keeps it.
    local adapt = apostate.state.adapt or {}
    W.pick("deadeyes " .. tostring(c1) .. " " .. tostring(c2), "%s: %s; curse 1 %s, curse 2 %s; stuck: %s%s", whyHead(),
      tostring(why.route), curseWhy(c1), curseWhy(c2), apostate.stuckText(),
      #adapt > 0 and ("; adapt: " .. table.concat(adapt, "; ")) or "")
  elseif why.kill then
    local k, r = why.kill, why.second
    W.pick(act, "%s: %s%s, %s; next best %s; stuck: %s", whyHead(),
      k.strip and ("his shield stops " .. k.name .. ": strip it; ") or "", tostring(k.why), secsText(k),
      r and (r.name .. " (" .. secsText(r) .. ")") or "none allowed", apostate.stuckText())
  else
    W.pick(act, "%s: %s; stuck: %s", whyHead(), killWhy(act), apostate.stuckText())
  end
end

-- The rebound hold: our rebounding is down and returns soon; against a physical class the
-- round waits for it (reboundHold.fire replays this dispatcher, which opens its own frame).
local function reboundWhy()
  local rh = reboundHold
  local lost = rh and rh.state and rh.state.reboundLostAt
  local rec = rh and rh.config and rh.config.REBOUND_RECOVERY
  if lost and rec and getEpoch then
    return string.format("rebound hold: our rebounding returns in about %.1f s, the round replays then",
      rec - (getEpoch() - lost))
  end
  return "rebound hold: the round waits for our rebounding and replays then"
end
local function reboundBody() holdBody("%s", reboundWhy()) end

-- Called by trigger 462 (NEW_DEADEYES) on the LANDING line of a manaleech, not on our send.
-- Asthma evidence: a smoke-curable affliction (manaleech) landed and the target did not smoke within
-- 2.5 s. That makes asthma a little more likely; it does NOT make it certain (2026-12-16). Until then
-- this collapsed asthma to certain, on the SEND, and after a smoke (which had proved asthma absent) it put
-- asthma back into every branch as a "contradiction". In our own fight logs the target did not smoke within
-- 2.5 s of a smoke-curable landing in 9 of 11 cases where V3 held asthma absent (OURS, n=11, replayed
-- through the tracker: tools/v3_replay_accuracy.py's driver), so the sign is weak: likelihood ratio
-- about 1 / 0.82 = 1.2 (apostate.NO_SMOKE_ASTHMA_LR). UNVERIFIED: a small sample, and his reasons not to
-- smoke (pipe balance, priority) are not separated. A smoke since the landing settles it instead.
-- The cap: ONE step per landing (a new landing replaces a pending step), and never above
-- apostate.NO_SMOKE_ASTHMA_CEILING (0.8) on this sign alone. A target change kills the pending step.
function apostate.armAsthmaEvidence()
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaTemp.apoAsthmaTimer then
    killTimer(ataxiaTemp.apoAsthmaTimer)
    ataxiaTemp.apoAsthmaTimer = nil
  end
  local asthmaProb = apostate.getAffProb("asthma")
  local weigh = asthmaProb > 0 and asthmaProb < apostate.NO_SMOKE_ASTHMA_CEILING
  -- Phase 3, the asthma check (`apoconfig check`): the watch runs whenever asthma is believed (33% or more), over his
  -- smoke clock (apostate.probeWindow); its end records "cured" or "stuck" (apostate.probeEnd).
  local check = apostate.setting("check") and asthmaProb >= 0.33
  if not weigh and not check then return end
  local window, how = apostate.PROBE_DEFAULT, "the default"
  local P
  if check then
    window, how = apostate.probeWindow()
    P = apostate.probeState()
    P.watchAt = getEpoch()
  end
  local landedAt, on = getEpoch(), target
  ataxiaTemp.apoAsthmaTimer = tempTimer(window, function()
    ataxiaTemp.apoAsthmaTimer = nil
    if target ~= on then return end
    if P then apostate.probeEnd(P, landedAt, window, how) end
    -- He smoked since the landing: the smoke proved asthma absent (onSmokeCureV3), nothing to weigh.
    local pipe = cureBalancesV3 and cureBalanceTimingsV3 and cureBalancesV3.pipe
    if pipe and pipe - (cureBalanceTimingsV3.pipe or 0) >= landedAt then return end
    local p, ceil = apostate.getAffProb("asthma"), apostate.NO_SMOKE_ASTHMA_CEILING
    if not (p > 0 and p < ceil) then return end
    -- The ratio that would take p exactly to the ceiling: p r / (p r + 1 - p) = ceil.
    local r = math.min(apostate.NO_SMOKE_ASTHMA_LR, ceil * (1 - p) / (p * (1 - ceil)))
    if weighAffV3 and weighAffV3("asthma", r) then
      apostate.debugEcho(true)
      cecho(string.format("\n<yellow>[APO]<reset> V3: asthma a little more likely (no smoke in %.1f s)\n", window))
    end
  end)
end

-- A target change ends the pending step (it was about the old target). The id is on ataxiaTemp, so a
-- reload of this script replaces the handler instead of adding a second one.
ataxiaTemp = ataxiaTemp or {}
-- The pending step's timer id is on ataxiaTemp too (apoAsthmaTimer), so a reload kills it instead of losing it.
if ataxiaTemp.apoAsthmaTimer then killTimer(ataxiaTemp.apoAsthmaTimer); ataxiaTemp.apoAsthmaTimer = nil end
if ataxiaTemp.apoAsthmaTargetH and killAnonymousEventHandler then
  pcall(killAnonymousEventHandler, ataxiaTemp.apoAsthmaTargetH)
end
if registerAnonymousEventHandler then
  ataxiaTemp.apoAsthmaTargetH = registerAnonymousEventHandler("changed target", function()
    if ataxiaTemp and ataxiaTemp.apoAsthmaTimer then
      killTimer(ataxiaTemp.apoAsthmaTimer)
      ataxiaTemp.apoAsthmaTimer = nil
    end
  end)
end

-- ONE queue entry: the round shim (ataxia_roundDeliver, ataxia/003) turns this line into one server alias, so every
-- piece runs when the entry fires. An alias holds ROUND_MAX characters (ataxia/003 ROUND_MAX_TEXT); a longer round
-- drops its riders (ASSESS, CONTEMPLATE, the bloodworms, DISFIGURE) until it fits, and else sends the attack alone: it
-- never falls back to the split delivery. With `aconfig rounds raw` (or the basher on) Mudlet would split the chain, so
-- the attack alone goes in the round's queue entry and the Baalzadeen summon and CONTEMPLATE go as their own `queue add
-- eq` lines (each once until its run line). `charges` move when the game runs the entry (apostate.queueRan).
apostate.ROUND_MAX = 138
local RIDERS = { "^daegger hunt ", "^assess ", "^contemplate ", "^parry ", "^summon bloodworms", "^disfigure " }

local function pieces(round)
  local out = {}
  for x in (round .. ";"):gmatch("(.-);") do
    x = x:match("^%s*(.-)%s*$")
    if x ~= "" then out[#out + 1] = x end
  end
  return out
end

function apostate.fitRound(round, core)
  local t = pieces(round)
  for _, pat in ipairs(RIDERS) do
    if #table.concat(t, "/") <= apostate.ROUND_MAX then break end
    for i = #t, 1, -1 do
      if t[i]:lower():find(pat) then table.remove(t, i) end
    end
  end
  if #table.concat(t, "/") > apostate.ROUND_MAX then
    -- Last resort: the attack alone, with `stand` before it when the round had one (a freestand entry waits for us
    -- to be upright, HELP 4.6.1).
    for _, x in ipairs(t) do
      if x:lower() == "stand" then return "stand;" .. core end
    end
    return core
  end
  return table.concat(t, ";")
end

-- The pending round entry: an identical round (the held key) keeps the older entry and its time; another round replaces
-- it (the game's queue lost the older one too). Every entry carries its send time for the lapse.
-- Each entry: `sent` (its first send, never reset: LAPSE_MAX), `at` (restarted while the queue is held: LAPSE_S),
-- `lastSent` (the latest send of the same body that REALLY left Mudlet: the sleep line's window). An identical round
-- keeps the entry.
local function pendRound(key, charges, really)
  local P = ataxiaTemp and ataxiaTemp.apoPending
  for i = #P, 1, -1 do
    if P[i].round then
      if P[i].key == key then
        if really then P[i].lastSent = now() end
        return
      end
      table.remove(P, i)
    end
  end
  P[#P + 1] = { key = key, charges = charges, round = true, at = now(), sent = now(), lastSent = now(), who = target,
    sleep = charges.sleep }
end

-- Did the line leave Mudlet? The send wrapper (misc_scripts/031) counts each line it really sends in
-- ataxiaTemp.sendSerial; it drops a repeated round. With no wrapper loaded, Mudlet's own send drops nothing.
local function sendReally(line)
  ataxiaTemp = ataxiaTemp or {}
  local before = ataxiaTemp.sendSerial or 0
  send(line)
  if not ataxia_sendWrapped then return true end
  return (ataxiaTemp.sendSerial or 0) ~= before
end

function apostate.sendRound(round, core, charges, riders)
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.apoPending = ataxiaTemp.apoPending or {}
  local P = ataxiaTemp and ataxiaTemp.apoPending
  if ataxia_roundMode and ataxia_roundMode() ~= "alias" and core then
    -- VIVISECT and SHRIVEL are refused from a mount (buildAttack puts `dismount` before them), and the core is the attack
    -- alone: in raw delivery the DISMOUNT is its own queue entry before it (2026-12-18; it was dropped).
    local really
    if ataxiaTemp.mounted == true and (core:find("^vivisect ") or core:find("^shrivel ")) then
      really = sendReally("queue addclearfull freestand dismount")
      if really then send("queue add freestand " .. core) end   -- with this line in between, no repeat of the first one is skipped
    else
      really = sendReally("queue addclearfull freestand " .. core)
    end
    -- The round's ADDCLEARFULL wiped the riders queued before it: their entries go, uncharged, and so does their busy
    -- state (the review of ad36ddb11, F4). A repeat-skipped round wiped nothing.
    if really then
      for i = #P, 1, -1 do if not P[i].round then table.remove(P, i) end end
    end
    pendRound(core:lower(), charges or {}, really)
    for _, r in ipairs(riders or {}) do
      local busy = false
      for _, e in ipairs(P) do
        if e.key == r.cmd:lower() and now() - (e.sent or 0) < apostate.MANA_FRESH then busy = true end
      end
      if not busy then
        for i = #P, 1, -1 do if P[i].key == r.cmd:lower() then table.remove(P, i) end end
        send("queue add eq " .. r.cmd)
        P[#P + 1] = { key = r.cmd:lower(), charges = r.charges or {}, at = now(), sent = now(), lastSent = now(),
          who = target }
      end
    end
    return
  end
  local fitted = apostate.fitRound(round, core or round)
  local all = { sleep = charges and charges.sleep }
  for _, c in ipairs(charges or {}) do all[#all + 1] = c end
  for _, r in ipairs(riders or {}) do
    if fitted:lower():find(r.cmd:lower(), 1, true) then
      for _, c in ipairs(r.charges or {}) do all[#all + 1] = c end
    end
  end
  if type(ataxiaTemp.roundSend) == "table" then ataxiaTemp.roundSend.lastDelivered = nil end
  local really = sendReally("queue addclearfull freestand " .. fitted)
  -- RETARDATION: the shim sends ONE command of the round (003, roundSlowPick), and the run line names that one, so the
  -- entry's key is what it delivered: until v4.7.747 it was the whole body, and no counter moved on a slowed run line. Inside
  -- the slow gap nothing left (""): the entry before it still waits. A STAND before the attack charges nothing.
  if ataxia_roundSlow and ataxia_roundSlow() then
    local went = ataxiaTemp.roundSend and ataxiaTemp.roundSend.lastDelivered
    if went == "" or (went == nil and not really) then return end
    if went ~= nil then
      went = went:lower()
      local one = { sleep = went == core:lower() and charges and charges.sleep or nil }
      if charges and charges.piece then one[1] = function() charges.piece(went) end   -- the opener's, whichever piece went
      elseif went == core:lower() then for _, c in ipairs(charges or {}) do one[#one + 1] = c end end
      for _, r in ipairs(riders or {}) do
        if went == r.cmd:lower() then for _, c in ipairs(r.charges or {}) do one[#one + 1] = c end end
      end
      return pendRound(went, one, really)
    end
  end
  -- The send wrapper runs ataxia_traitFilter BEFORE the round shim (031), so the alias, and the run line that names it,
  -- hold the filtered body (ASSESS or CONTEMPLATE left out without their trait): key on that (the review of ad36ddb11,
  -- F1).
  local body = fitted
  if ataxia_traitFilter then
    local filtered = ataxia_traitFilter(fitted)
    if type(filtered) == "string" and filtered ~= "" then body = filtered end
  end
  pendRound(body:lower(), all, really)
end

-- The word of our stare line that a cue waits for. The asthma check goes with MANALEECH or SICKEN, whichever the state asks for, and
-- a press whose round is dropped leaves the round before it in the game's queue: one trigger reads both words.
function apostate.disfigureWords(cue)
  if cue == "manaleech" or cue == "sicken" then return "(?:manaleech|sicken)" end
  return cue and (type(cue) == "string" and cue or "asthma") or nil
end

function apostate.dispatch()
  -- A queued round whose run line never came moves its counters now (the lapse, above).
  apostate.lapse()
  -- The decision log: a `pvp` frame for a round no key opened; this round's notes start empty.
  whyOpen()
  if whyLive() then why.n, why.route, why.act = 0, nil, nil end
  apostate.state.adapt = {}

  -- Ensure target exists and is in room
  if not target then aHold("no target set"); holdSay("no target set") return end
  if ataxia and ataxia.playersHere and not table.contains(ataxia.playersHere, target) then
    aHold("the target %s is not in the room", tostring(target))
    holdSay(tostring(target) .. " is not in the room")
    return
  end

  -- Don't act under aeon
  if ataxia and ataxia.afflictions and ataxia.afflictions.aeon then
    aHold("we have aeon: no attack")
    holdSay("we have aeon")
    return
  end

  -- Rebound hold gate
  if reboundHold and reboundHold.gate(apostate.dispatch) then
    if whyLive() then pcall(reboundBody) end
    return
  end

  -- Initialize pm if not set
  if not pm then pm = 100 end

  -- DAEGGER ELIMINATE closes in: no round of ours replaces it for ELIMINATE_HOLD seconds (bounded, said once).
  local E = apostate.eliminateState()
  if E.holdUntil and now() < E.holdUntil then
    aHold("DAEGGER ELIMINATE closes in: no round until %.1f s from now", E.holdUntil - now())
    holdSay("DAEGGER ELIMINATE closes in (at most " .. apostate.ELIMINATE_HOLD .. " s)")
    return
  end

  -- What the last finisher left: a limb, or a miss (apostate.finishAnswers)
  apostate.finishAnswers()

  -- Select curses based on current mode and target state
  apostate.curses = apostate.selectCurses()

  -- Reset the DISFIGURE latch (once per asthma) and kill a stale one-shot trigger when this round has no cue. With the
  -- asthma check the latch lives while asthma is believed: a new asthma gets a new check.
  local cueNow = apostate.disfigureCue(apostate.curses[1], apostate.curses[2])
  local probing = apostate.setting("check") and apostate.state.mode == "lock"
  if probing and apostate.getAffProb("asthma") < 0.33 or not probing and not cueNow then
    apostate.state.disfigureSent = false
  end
  -- The latch and the armed trigger belong to one target and one curse (2026-12-22): a new target needs its own DISFIGURE. A cue
  -- that is still pending never got its trigger (the opener went out in its place), so this round picks its cue again.
  if apostate.state.disfigureFor ~= target or apostate.state.pendingDisfigure then
    apostate.state.disfigureSent, apostate.state.pendingDisfigure = false, false
  end
  if apostate.state.disfigureTrigger and (apostate.state.disfigureFor ~= target or apostate.state.disfigureWord ~= apostate.disfigureWords(cueNow)) then
    killTrigger(apostate.state.disfigureTrigger)
    apostate.state.disfigureTrigger = nil
    -- It was armed and never fired (a fired one clears itself): the DISFIGURE was not sent, so its latch opens again
    -- (review 2026-12-17: after a curseward it stayed set and the asthma never got its DISFIGURE).
    apostate.state.disfigureSent = false
  end

  -- Debug echo: curses being sent + stuck afflictions
  apostate.debugEcho()

  -- Build the attack
  local preCmd, atkCmd, postCmd = apostate.buildAttack()

  -- The opener goes after the kill checks: a finisher that is due goes first (the review of 2026-12-17).
  if why.act == "deadeyes" then
    local opener, openerWhy = apostate.opener()
    apostate.state.openerWhy = openerWhy
    if opener then
      local O = apostate.openerState()
      why.act = "opener"
      apostate.state.core = "summon " .. tostring(apostate.state.fiendthing or "nightmare")
      ataxiaTemp = ataxiaTemp or {}
      ataxiaTemp.apoHoldSaid = nil
      -- A slowed round sends one command of the opener. Each has its own count and the highest one is the tries: the daegger,
      -- the carve and the summon are one opener round, not three. A run under ANSWER_S after the last one cancelled it.
      local function piece(cmd)
        O.ran = O.ran or {}
        local r = O.ran[cmd] or { n = 0 }
        O.ran[cmd] = r
        if not r.at or now() - r.at >= apostate.ANSWER_S then r.n = r.n + 1 end
        r.at = now()
        O.tries = math.max(O.tries, r.n)
      end
      apostate.sendRound(opener, apostate.state.core, { function() O.tries = O.tries + 1 end, piece = piece })
      if whyLive() then
        pcall(function()
          ataxiaWhy.pick("opener", "%s: %s (opener round %d of %d in this room)", whyHead(), opener, O.tries + 1,
            apostate.OPENER_TRIES)
        end)
      end
      return
    end
  else
    apostate.state.openerWhy = "a finisher is due first"
  end

  -- The counters of this round, charged when the game runs it (apostate.queueRan). Each table is the target's own.
  local charges = {}
  local who, sentAt = target, now()   -- an identical round keeps the first one's entry, so `sentAt` is the first send
  if why.act == "eliminate" then
    local E2 = apostate.eliminateState()
    charges[#charges + 1] = function(how)
      E2.n = E2.n + 1
      if how ~= "lapse" then E2.holdUntil = now() + apostate.ELIMINATE_HOLD end
      if ataxiaEcho then
        ataxiaEcho(string.format("[Apostate] DAEGGER ELIMINATE on %s, try %d of %d.", tostring(who), E2.n,
          apostate.ELIMINATE_TRIES))
      end
    end
  elseif why.act == "trample" then
    local S, F = apostate.sleepState(), apostate.finishState()
    -- The FIRST run that has no answer yet keeps its time: a held key ran the round again and again, each run renewed the
    -- stamp, and ANSWER_S never passed (the review of 2026-12-18). He left before it ran: no answer is due.
    charges[#charges + 1] = function(how)
      S.tramples = (S.tramples or 0) + 1
      if how == "lapse" then finishLapsed("trample", F, who, sentAt)
      elseif not gone(who) then F.trampleAt = F.trampleAt or now() end
    end
  elseif why.act == "vivisect" then
    local S, F, slept = apostate.sleepState(), apostate.finishState(), apostate.asleep()
    charges[#charges + 1] = function(how)
      if slept then S.vivisected = true end
      if how == "lapse" then finishLapsed("vivisect", F, who, sentAt)
      elseif not gone(who) then F.vivisectAt = F.vivisectAt or now() end   -- as the trample's
    end
  elseif why.act == "demon strip" then
    local F = apostate.finishState()
    charges[#charges + 1] = function(how)
      if how == "lapse" and F.strippedAt and F.strippedAt >= sentAt then return end
      -- The wait is for the STRIP_TRIES-th strip: a held key ran a refused one again and again and renewed it (121 in 30 s).
      if (F.strips or 0) < apostate.STRIP_TRIES then F.stripAt = now() end
      F.strips = (F.strips or 0) + 1
      F.stripFrom = F.stripFrom or (how == "lapse" and sentAt or now())
    end
  elseif why.act == "shrivel" then
    local _, aff = apostate.nextShrivelLimb()
    local F = apostate.finishState()
    charges[#charges + 1] = function(how)
      if how == "lapse" then return finishLapsed("shrivel", F, who, sentAt) end   -- no run line: no equilibrium loss can name it
      ataxiaTemp.apoShrivel = { who = who, aff = aff, at = now(), eqOutAtRun = eqOut() }
    end
  elseif why.act == "puncture" then
    local G = apostate.venomState()
    charges[#charges + 1] = function() G.n, G.at = G.n + 1, now() end
  elseif why.act == "deadeyes" and apostate.curses[1] == "sleep" and apostate.curses[2] == "sleep" then
    -- Only a round that SENT the sleep pair (or its STARE) counts a sleep try.
    local S = apostate.sleepState()
    charges.sleep = true
    charges[#charges + 1] = function()
      S.tries = (S.tries or 0) + 1
      S.pairRanAt = now()
      if S.form ~= "stare" and not S.pairAt then S.pairAt = now() end
    end
  end

  -- Ensure Baalzadeen is present (one summon every SUMMON_WAIT seconds at most). It goes INTO the round: a separate
  -- `queue prepend` line was wiped by the round's own `queue addclearfull` right after it.
  -- The summon's time is stamped on its run line, never on the press.
  local whySummoned = false
  local summonCmd = ""
  local riders = {}
  -- Not in a kill round: the summon spends the equilibrium that SHRIVEL, VIVISECT and ELIMINATE need.
  if baalzadeen and not baalzadeen() and not apostate.summonPending() and not why.kill then
    summonCmd = "summon baalzadeen;"
    whySummoned = true
    riders[#riders + 1] = { cmd = "summon baalzadeen", charges = { function() apostate.state.baalzadeenSummonedAt = now() end } }
  end
  if why.act == "deadeyes" and apostate.contemplateDue() then
    riders[#riders + 1] = { cmd = "contemplate " .. target, charges = {} }
  end
  -- DAEGGER HUNT is a rider (review 2026-12-17): its `hunted` mark moves with the command, on the alias path only when the
  -- fitted round still holds it (apostate.fitRound drops it first when the round is long), on raw delivery with its own
  -- queue entry's run line. It used to be charged with the round, so a dropped hunt (raw, over-length, or a slowed round
  -- that sends the DEADEYES alone) was marked done and the route never hunted.
  if why.act == "deadeyes" and apostate.state.huntRider then
    local R = apostate.routeState()
    local slowed = ataxia and ataxia.retardation and retardDropDetectionTimer ~= nil
    riders[#riders + 1] = { cmd = "daegger hunt " .. target,
      charges = slowed and {} or { function() R.hunted = true end } }
  end

  -- No paralysis guard (2026-12-17): the round waits in the freestand queue, which waits for paralysis itself (HELP
  -- 4.6.1), and fires 0-2 ms after the cure. The old guard built the round and dropped it until the next key press.

  -- Assemble and send
  local fullCmd = ""
  if preCmd and postCmd then
    fullCmd = preCmd .. atkCmd .. postCmd
  elseif postCmd then
    fullCmd = atkCmd .. postCmd
  elseif preCmd then
    fullCmd = preCmd .. atkCmd
  else
    fullCmd = atkCmd
  end

  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.apoHoldSaid = nil
  apostate.sendRound(summonCmd .. fullCmd, apostate.state.core, charges, riders)
  local whyArmed = apostate.state.pendingDisfigure

  -- Disfigure via one-shot trigger: fires when deadeyes curse text appears
  -- Can't use queue (auto-queue fires deadeyes first, consuming balance)
  if apostate.state.pendingDisfigure then
    -- Kill stale trigger from previous dispatch
    if apostate.state.disfigureTrigger then
      killTrigger(apostate.state.disfigureTrigger)
      apostate.state.disfigureTrigger = nil
    end
    local tgt = target  -- capture for closure
    -- Our own stare line at our target only (trigger 462's line): "Summoning up the curse of <cue>, you stare at <tgt>".
    apostate.state.disfigureTrigger = tempRegexTrigger("curse of " .. apostate.disfigureWords(apostate.state.pendingDisfigure) .. ", you stare at " .. tgt, function()
      send("disfigure " .. tgt)
      killTrigger(apostate.state.disfigureTrigger)
      apostate.state.disfigureTrigger = nil
    end)
    apostate.state.pendingDisfigure = false
  end

  -- The asthma evidence is armed on the manaleech LANDING line (trigger 462), not here on the send.

  -- The decision log: the pick, with the finishers, riders and curses it looked at.
  if whyLive() then pcall(pickBody, preCmd, postCmd, whySummoned, whyArmed) end
end

--------------------------------------------------------------------------------
-- DEBUG / STATUS
--------------------------------------------------------------------------------

-- The lock afflictions our tracker holds on the target: "clumsiness, asthma" or "none".
local STUCK_AFFS = { "clumsiness", "asthma", "manaleech", "impatience", "slickness", "anorexia", "paralysis" }
function apostate.stuckText()
  local stuck = {}
  for _, aff in ipairs(STUCK_AFFS) do
    if apostate.hasAff(aff) then stuck[#stuck + 1] = aff end
  end
  return #stuck > 0 and table.concat(stuck, ", ") or "none"
end

-- THE [APO] LINE (v4.7.700; the maintainer, 2026-12-16: "We are also a little bit spamming when I spam the buttons").
-- It printed on every dispatch: 1,812 lines in the 532 s of <profile>/fightlogs/2026-12-16_085948_Arcturus.log. Now it prints when the curse
-- pair changes, or on every press with `aconfig pvp echo full` (ataxia.settings.pvpEcho), or when `force` (the asthma
-- confirmation). The stuck list is a fact of each round, so the decision log keeps it in the pick (pickBody).
-- The last pair shown is ataxiaTemp.echoSeen["apostate:curses"] (ataxia_echoOnChange, ataxia/003).
function apostate.debugEcho(force)
  local c1 = apostate.curses and apostate.curses[1] or "?"
  local c2 = apostate.curses and apostate.curses[2] or "?"
  local pair = c1 .. "+" .. c2
  ataxiaTemp = ataxiaTemp or {}
  local function say()
    cecho("\n<yellow>[APO]<reset> Curses: <green>" .. c1 .. "<reset> + <green>" .. c2 ..
      "<reset> | Stuck(<cyan>" .. apostate.getTrackingSystem() .. "<reset>): <red>" .. apostate.stuckText() .. "<reset>\n")
  end
  -- The shared helper (ataxia/003): keyed on the pair alone, so a new stuck list does not print it again.
  if ataxia_echoOnChange then ataxia_echoOnChange("apostate:curses", pair, say, force) else say() end
end

function apostate.status()
  local sys = apostate.getTrackingSystem()
  local locks = apostate.getLocks()
  local dmg = apostate.corruptDmg()
  echo("\n=== Apostate Offense Status ===\n")
  echo("  Mode: " .. apostate.state.mode .. "\n")
  echo("  Tracking: " .. sys .. "\n")
  echo("  Corrupt Dmg: " .. string.format("%.1f", dmg) .. "\n")
  echo("  Softlock: " .. string.format("%.0f%%", locks.softlock * 100) .. "\n")
  echo("  Hardlock: " .. string.format("%.0f%%", locks.hardlock * 100) .. "\n")
  echo("  Truelock: " .. string.format("%.0f%%", locks.truelock * 100) .. "\n")

  if apostate.curses and #apostate.curses >= 2 then
    echo("  Curses: " .. apostate.curses[1] .. " + " .. apostate.curses[2] .. "\n")
  end

  echo("  Daemon: " .. apostate.state.fiendthing .. "\n")

  if pm then
    echo("  Target Mana: " .. pm .. "%\n")
  end
  if ataxiaTemp and ataxiaTemp.lastAssess then
    echo("  Last Assess: " .. ataxiaTemp.lastAssess .. "\n")
  end
  echo("================================\n")
end

--------------------------------------------------------------------------------
-- MODE SETTERS (for aliases)
--------------------------------------------------------------------------------

function apostate.setMode(mode)
  apostate.state.mode = mode
  -- Kill stale disfigure trigger on mode change (and open its latch: an unfired trigger sent nothing)
  if apostate.state.disfigureTrigger then
    killTrigger(apostate.state.disfigureTrigger)
    apostate.state.disfigureTrigger = nil
    apostate.state.disfigureSent = false
  end
  -- Only a change is said (v4.7.700): each zz / xx / sr press sets its mode, 1,780 lines in that fight.
  -- `aconfig pvp echo full` says it on every press. The last mode said is ataxiaTemp.echoSeen["apostate:mode"].
  local function say() if ataxiaEcho then ataxiaEcho("[Apostate] Mode set to: " .. mode) end end
  if ataxia_echoOnChange then ataxia_echoOnChange("apostate:mode", mode, say) else say() end
end

--------------------------------------------------------------------------------
-- BACKWARD COMPATIBILITY WRAPPERS
-- Old function names route to the apostate namespace system above.
--------------------------------------------------------------------------------

function leviclumsapo()
  apostate.state.mode = "lock"
  apostate.dispatch()
end

function leviweariapo()
  apostate.state.mode = "lock"
  apostate.dispatch()
end

function levisleepapo()
  apostate.state.mode = "sleep"
  apostate.dispatch()
end

function apostate_lock()
  apostate.state.mode = "lock"
  apostate.dispatch()
end

function apostate_lockattack()
  apostate.dispatch()
end

function apostate_lockImpale()
  apostate.state.mode = "lock"
  apostate.dispatch()
end

function apostate_sleepattack()
  apostate.state.mode = "sleep"
  apostate.dispatch()
end

function apostate_clumsy()
  apostate.state.mode = "lock"
  apostate.dispatch()
end

function apostate_vivisect()
  apostate.state.mode = "vivisect"
  apostate.dispatch()
end

function apostate_weari()
  apostate.state.mode = "lock"
  apostate.dispatch()
end

function apostate_mental()
  apostate.setMode("mental")
  apostate.dispatch()
end

function apostate_kelp()
  apostate.state.mode = "lock"
  apostate.dispatch()
end

function apostate_group()
  apostate.state.mode = "group"
  apostate.dispatch()
end

function apostate_clumsyillusion()
  apostate.state.mode = "lock"
  apostate.dispatch()
end

-- Legacy corruptDmg wrapper
function corruptDmg()
  return apostate.corruptDmg()
end

function corruptKill()
  local hp = apostate.targetHealth()
  if hp and hp <= apostate.corruptDmg() then
    apostate.state.mode = "corrupt"
    apostate.dispatch()
  end
end

function cathCorrupt()
  if pm and pm - apostate.corruptDmg() <= 20 then
    apostate.state.mode = "corrupt"
    apostate.dispatch()
  end
end

--------------------------------------------------------------------------------
-- DAEMON UTILITY FUNCTIONS (used by CC_Apostate and triggers)
--------------------------------------------------------------------------------

function bloodworm()
  if not ataxia or not ataxia.denizensHere then return false end
  for _, name in pairs(ataxia.denizensHere) do
    if name:lower():find("bloodworm") then return true end
  end
  return false
end

function baalzadeen()
  if ataxia and ataxia.denizensHere then
    for _, name in pairs(ataxia.denizensHere) do
      if name:lower():find("baalzadeen") then
        return true
      end
    end
  end
  return false
end

function apopentagram()
  if type(zgui) ~= "table" or not zgui.roomItemList then
    return false
  end
  if table.contains(zgui.roomItemList, "a floating silver pentagram") then
    return true
  else
    return false
  end
end

function demon()
  if not ataxia or not ataxia.denizensHere then return false end
  for _, name in pairs(ataxia.denizensHere) do
    local ln = name:lower()
    if ln:find("daemonite") then return "daemonite"
    elseif ln:find("nightmare") then return "nightmare"
    elseif ln:find("razor fiend") then return "fiend"
    end
  end
  return ""
end

function daemonite()
  if not ataxia or not ataxia.denizensHere then return false end
  for _, name in pairs(ataxia.denizensHere) do
    if name:lower():find("daemonite") then return true end
  end
  return false
end

function fiend()
  if not ataxia or not ataxia.denizensHere then return false end
  for _, name in pairs(ataxia.denizensHere) do
    if name:lower():find("razor fiend") then return true end
  end
  return false
end

--------------------------------------------------------------------------------
-- NIGHTMARE TRACKING (timer-based affliction prediction)
--------------------------------------------------------------------------------

function nightmare()
  if gmcp.Char.Status.class == "Apostate" and demon() == "nightmare" then
    maretick = tempTimer(6.5, [[maretick = false; maretick = true]])
    nightmareaff = tempTimer(8.5, [[nightmareaff = false; nightmareaff = true]])

    if nightmareaff and haveAff("dementia") and haveAff("hypersomnia") then
      (ataxiaOpponent and ataxiaOpponent.tarAffedGuess or tarAffed)("hellsight")   -- a timer's guess, not a landing: the opponent model ignores it
    elseif nightmareaff and haveAff("hypersomnia") and not haveAff("dementia") then
      (ataxiaOpponent and ataxiaOpponent.tarAffedGuess or tarAffed)("dementia")
    end
  end
end
