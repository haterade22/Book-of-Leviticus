--[[mudlet
type: script
name: Psion Group Lock
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- Psion
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- THE PSION ON THE GROUP TRUELOCK ENGINE (wave B3, 2026-12-17; .claude/classes/psion.md, "Kill routes (all)" and "Group
-- round (`sr`)"). R1 of docs/plans/all-classes-adaptive.md: in a group, truelock first, damage second. A Psion round has
-- THREE slots, each with its own pieces:
--   weave    one Weaving attack a round (2.20-2.30 s of balance): OVERHAND impatience on a prone or stupid target
--            (weaving_overhand_2361; on a standing one it knocks him down with stupidity first), DEATHBLOW asthma and
--            bleeding (2371), EXSANGUINATE anorexia on a target that bleeds enough (2703), PUNCTURE weariness (2367),
--            BACKHAND stupidity (2373)
--   prepare  the preparation the weave carries (weaving_prepare_2365, free, kept until changed): DISRUPTION paralysis,
--            VAPOURS asthma, LACERATION haemophilia
--   psionic  the free psionic at full transcendence (psionics_transcend_2723): COMBUSTION bloodfire on a bleeding target
--            (2724), which stops every salve as slickness does (the engine's G.STANDS_IN)
-- psionGroupLock.spec() hands the engine (ataxia/012, ataxiaGroupLock) the entries it can give NOW; psionGroupLock.assign
-- puts the picks in the slots. The class keeps its shield, rebounding and reflection handling, its finishers (EXCISE,
-- DECONSTRUCT) and its damage ladder (psion/002).
--
-- GROUP_SPEC is a plain literal: tools/sim/group/group_sim.py reads it (LIVE_SPECS), so the simulator runs what ships.
-- cost: BASE seconds of the weave that carries the piece (the records above); a preparation or a psionic rides on it.

psionGroupLock = psionGroupLock or {}

psionGroupLock.GROUP_SPEC = {
  class = "Psion", slots = 2,
  onDamage = "its finishers, then the old ladder (overhand, deathblow)",
  pieces = {
    impatience = { cmd = "overhand", slot = "weave", clock = "bal", cost = 2.2 },
    paralysis = { cmd = "disruption", slot = "prepare", clock = "bal", cost = 2.2 },
    asthma = { cmd = "vapours", slot = "prepare", alt = "deathblow", clock = "bal", cost = 2.2 },
    slickness = { cmd = "combustion", slot = "psionic", clock = "eq", cost = 2.3 },
    anorexia = { cmd = "exsanguinate", slot = "weave", clock = "bal", cost = 2.3 },
    weariness = { cmd = "puncture", slot = "weave", clock = "bal", cost = 2.3 },
    stupidity = { cmd = "backhand", slot = "weave", clock = "bal", cost = 2.3 },
    haemophilia = { cmd = "laceration", slot = "prepare", clock = "bal", cost = 2.2 },
  },
}


local function has(aff)
  if psion and psion.hasAff then return psion.hasAff(aff) == true end
  return haveAff and haveAff(aff) == true or false
end

local function copy(t)
  local o = {}
  for k, v in pairs(t) do o[k] = (type(v) == "table") and copy(v) or v end
  return o
end

--- Does the target bleed enough for EXSANGUINATE's anorexia and COMBUSTION? The ONE rule that trigger 524 uses too
--- (ataxia/001 psion_bleedsEnough: held bloodfire, or a fresh estimate; the review of wave B3, F1 and F3). Returns
--- ok, why.
function psionGroupLock.bleeds()
  if psion_bleedsEnough then return psion_bleedsEnough() end
  return has("bloodfire"), "no shared bleeding rule loaded (ataxia/001)"
end

-- A first step charged under its own key (the review of wave B3, F4): the key, and the afflictions whose landing shows
-- the step landed. OVERHAND on a standing target knocks him down with stupidity (2361).
psionGroupLock.SETUP_LANDS = { impatience = { "prone", "stupidity" } }

local function setupResting(aff)
  local st = ataxiaTemp and ataxiaTemp.groupLock
  local r = st and st.resting and st.resting["setup:" .. aff]
  local t = getEpoch and getEpoch() or 0
  return type(r) == "table" and r.target == target and t < (r.untilAt or 0)
end

--- The spec for this press: GROUP_SPEC with what the board allows now. `full`: full transcendence.
function psionGroupLock.spec(full)
  local spec = copy(psionGroupLock.GROUP_SPEC)
  local P = spec.pieces
  local bleeds, bleedWhy = psionGroupLock.bleeds()
  -- Impatience: OVERHAND gives it on a prone or stupid target, or a broken head (2361). On a standing one the first
  -- overhand knocks him down with stupidity: a first step, the whole chain its cost.
  if not (has("prone") or has("stupidity") or has("damagedhead") or has("mangledhead")) then
    P.impatience.setup = true
    P.impatience.cost = 4.4
    P.impatience.why = "OVERHAND on a standing target knocks him down with stupidity; the next gives impatience"
    if setupResting("impatience") then
      P.impatience.needs = function() return false, "the first OVERHAND went out " .. tostring(ataxiaGroupLock and ataxiaGroupLock.REPEAT_LIMIT) .. " times and no prone or stupidity line came: resting" end
    end
  end
  -- Anorexia: EXSANGUINATE on a target that bleeds enough; else DEATHBLOW first (asthma and bleeding, more when prone).
  if not bleeds then
    P.anorexia = { cmd = "deathblow", slot = "weave", clock = "bal", cost = 4.5, setup = true, covers = { "asthma" },
                   why = "EXSANGUINATE needs a target that bleeds enough (" .. tostring(bleedWhy) .. "): DEATHBLOW first" }
    -- (No resting branch: DEATHBLOW covers asthma, so it is charged under asthma, never under "setup:anorexia".)
  end
  -- Slickness by bloodfire: COMBUSTION at full transcendence on a target that bleeds enough. (A paid COMBUSTION costs
  -- 3.00 s of equilibrium, and every weave needs equilibrium: it would hold the next weave.)
  if not full then
    P.slickness.needs = function() return false, "COMBUSTION waits for full transcendence (the free psionic)" end
  elseif not bleeds then
    P.slickness.needs = function() return false, "COMBUSTION needs a target that bleeds enough" end
  end
  return spec
end

--- The picks in the three slots: { weave, prepare, psionic, charges = { slot = { aff, ... } }, why = { slot = text } }.
--- A pick for a slot that is taken goes to the next; asthma's VAPOURS has DEATHBLOW for the weave slot. A first step
--- (setup) charges only what it gives now (its covers), never the piece it leads to.
function psionGroupLock.assign(plan, full)
  local r = { charges = { weave = {}, prepare = {}, psionic = {} }, why = {} }
  if type(plan) ~= "table" or plan.prefer == "damage" then return r end
  local function charge(slot, p)
    for _, a in ipairs(p.covers or { p.aff }) do
      r.charges[slot][#r.charges[slot] + 1] = a
    end
    -- A first step that gives no piece now is charged under its own key, so it rests like a piece (F4).
    if (p.entry or {}).setup and #(p.covers or {}) == 0 then
      r.charges[slot][#r.charges[slot] + 1] = { key = "setup:" .. p.aff, land = psionGroupLock.SETUP_LANDS[p.aff] or {} }
    end
  end
  for _, p in ipairs(plan.picks or {}) do
    local e = p.entry or {}
    if e.slot == "weave" and not r.weave then
      r.weave, r.why.weave = e.cmd, p.aff .. ": " .. tostring(p.why)
      charge("weave", p)
    elseif e.slot == "prepare" and not r.prepare then
      r.prepare, r.why.prepare = e.cmd, p.aff .. ": " .. tostring(p.why)
      charge("prepare", p)
    elseif e.slot == "prepare" and e.alt and not r.weave then
      r.weave, r.why.weave = e.alt, p.aff .. " by " .. e.alt .. " (the preparation is taken): " .. tostring(p.why)
      charge("weave", p)
    elseif e.slot == "psionic" and full and not r.psionic then
      r.psionic, r.why.psionic = e.cmd, p.aff .. " (bloodfire): " .. tostring(p.why)
      charge("psionic", p)
    end
  end
  return r
end

--- The engine's round for this press, or nil with no engine. Never charges: the charge is psionGroupLock.ran.
function psionGroupLock.round(full)
  local G = ataxiaGroupLock
  if not (G and G.pick) then return nil end
  local spec = psionGroupLock.spec(full)
  local ok, plan = pcall(G.pick, spec)
  if not ok or type(plan) ~= "table" then
    if ataxiaEcho then ataxiaEcho("Psion group lock: the engine failed (" .. tostring(plan) .. "): the old ladder.") end
    return nil
  end
  local r = psionGroupLock.assign(plan, full)
  r.plan, r.spec = plan, spec
  return r
end

-- ---------------------------------------------------------------------------------------------
-- THE CHARGE (build rule 1 of the class wave): the engine's pieces count when the GAME RUNS the round's weave, never on
-- the key press (the maintainer holds the key; each press's `queue addclearfull` replaces the round before it). The
-- round's parts are separate `free` entries (psion/002 sends), so the weave runs as its own line: "[System]: Running
-- queued free command: WEAVE OVERHAND BOB" (the form of kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:1825). The
-- preparation and the free psionic run before it in the same round and ride on it, so all of the round's pieces are
-- charged on the weave's line. `expect` records the weave of the round just sent; a newer round replaces it; `ran` is
-- called by trigger clean-up/001 and charges only on the target the round was sent at.
-- ---------------------------------------------------------------------------------------------
function psionGroupLock.expect(main, charges)
  ataxiaTemp = ataxiaTemp or {}
  if type(main) ~= "string" or main == "" or type(charges) ~= "table" or #charges == 0 then
    ataxiaTemp.psionGroupPending = nil
    return
  end
  ataxiaTemp.psionGroupPending = { main = main:lower():match("^%s*(.-)%s*$"), charges = charges,
                                   target = tostring(target):lower() }
end

function psionGroupLock.ran(cmd)
  local T = ataxiaTemp
  local P = T and T.psionGroupPending
  if not P or type(cmd) ~= "string" then return false end
  local low = cmd:lower():match("^%s*(.-)%s*$")
  if low ~= P.main then return false end
  T.psionGroupPending = nil
  if P.target ~= tostring(target):lower() then return false end
  if not (ataxiaGroupLock and ataxiaGroupLock.charge) then return false end
  for _, c in ipairs(P.charges) do
    if type(c) == "table" then ataxiaGroupLock.charge(c.key, c.land) else ataxiaGroupLock.charge(c) end
  end
  return true
end

--- A queue clear (trigger clean-up/001), or a solo round sent (psion/001): the group round's weave will not run, so its
--- pieces are never charged by a later weave line (the review of wave B3, F9).
function psionGroupLock.cleared()
  if ataxiaTemp then ataxiaTemp.psionGroupPending = nil end
end

--- A queue clear LINE (trigger clean-up/001). Our own `queue addclearfull` answers with one about 60 ms later, before the
--- weave's run line: that one is not a lapse (the B3 integration review, H1). A clear with no clearing send of ours
--- in the last 3 s is foreign and wipes the pending charge.
psionGroupLock.CLEAR_WAIT = 3
function psionGroupLock.queueCleared()
  if ataxia_ownClearRecent and ataxia_ownClearRecent(psionGroupLock.CLEAR_WAIT) then return false end
  psionGroupLock.cleared()
  return true
end

--- `lua psionGroupLock.status()`: the engine's view and pick for our spec now (charges nothing).
function psionGroupLock.status()
  if not (ataxiaGroupLock and ataxiaGroupLock.status) then return nil end
  local full = psion and psion.fullTranscendence and psion.fullTranscendence() or false
  return ataxiaGroupLock.status(psionGroupLock.spec(full))
end
