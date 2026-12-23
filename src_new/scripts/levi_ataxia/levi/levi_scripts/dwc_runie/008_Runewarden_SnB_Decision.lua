--[[mudlet
type: script
name: Runewarden Sword and Shield Decision
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- RuneWarden
- DWC RUNIE
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- WHAT THE SWORD AND SHIELD RUNEWARDEN DOES ON `sr` (v4.7.688). The press, the guards, the queue and the decision log are the
-- shared path in 007 (rwsnbGroup_dispatch); this file only decides. Evidence and what is UNVERIFIED: .claude/classes/runewarden.md,
-- "Sword and Shield group round". In short:
--   impaled                -> DISEMBOWEL
--   health 20% or less     -> BISECT (fresh reading of this target, no shield, the hugalaz rune not refused)
--   shield or rebounding   -> COMBINATION raze + the shield attack. At full ferocity SHIELDSTRIKE DEFENCES takes one first: with
--                             both up the raze takes the other, with one up the slice and its venom land instead of the raze
--   prone on a broken leg  -> IMPALE, CLUB (the club's stun holds them until our balance is back for DISEMBOWEL)
--   else                   -> COMBINATION slice <venom> + the shield attack, and a SHIELDSTRIKE at full ferocity
-- The shield attack: paralysis first (smash mid), then drive (asthma), trip, smash low (clumsiness), smash high. On a broken leg
-- the trip comes first: they cannot stand up, and the next press impales.
rwsnb = rwsnb or {}

rwsnb.config = rwsnb.config or {}
for k, v in pairs({
  ferocityFull = 4,     -- four blocks on a Runewarden's own client (kb/raw/logs/2026-10-11_runewarden-snb-vs-shikudo_defender.txt:35)
  falcon = true,        -- FALCON SLAY before the attack until the game answers it (009, falconWaits)
  dedicationHp = 50,    -- DEDICATION costs health (how much is not captured): not below this
}) do
  if rwsnb.config[k] == nil then rwsnb.config[k] = v end
end

-- First one the target lacks. Asthma keeps slickness on, slickness blocks salves, anorexia stops eating AND drinking
-- (kb/afflictions/database.md): no health sip under the group's damage. Then sensitivity: more damage from everybody.
local VENOMS = {
  { "kalmia", "asthma" }, { "gecko", "slickness" }, { "slike", "anorexia" }, { "prefarar", "sensitivity" },
  { "xentio", "clumsiness" }, { "vernalius", "weariness" }, { "euphorbia", "nausea" },
}

local ENGAGE_RETRY = 2                                    -- s: no answer (trigger 137) in that time, the ENGAGE goes again
local DEFENCES_OFF = 10                                   -- s: after one, the raze
local BISECT_READ, BISECT_GAP, BISECT_OFF = 2.5, 0.5, 10 -- s: see rwsnb.bisectHeld and rwsnb.bisectRefused

local function state()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.rwsnb = ataxiaTemp.rwsnb or {}
  return ataxiaTemp.rwsnb
end

--------------------------------------------------------------------------------
-- The decision
--------------------------------------------------------------------------------

function rwsnb.ferocityFull()
  return (tonumber(ataxia.vitals and ataxia.vitals.class) or 0) >= rwsnb.config.ferocityFull
end

-- A BISECT that the game refuses must not repeat. The rune's refusal has its own line (trigger 381 ->
-- ataxiaTemp.rwHugalaz, basher/002, "THE HUGALAZ RUNE"). For a refusal that we do not know: a bisect that ran took balance, and
-- the game's "Balance used" row sets ataxiaTemp.recovery.bal (ataxia/014) to a time after our send. No such row: it did not
-- run, whatever the time between the presses. The next round that is no bisect settles it (b.ran, in onSent), because the row
-- of THAT round would count as the bisect's. After two that did not run, none on this target for BISECT_OFF s.
local function bisectRan(b)
  if b.ran ~= nil then return b.ran end
  local rec = ataxiaTemp.recovery and tonumber(ataxiaTemp.recovery.bal)
  return rec ~= nil and rec > b.at
end

local function noteBisect()
  local s, now = state(), getEpoch()
  local b = s.bisect
  if not (b and b.who == target and now - b.at < BISECT_OFF) or bisectRan(b) then
    s.bisect = { who = target, at = now, n = 1 }
  elseif now - b.at >= BISECT_GAP then -- closer presses are one try: the balance line is still on its way
    b.at, b.n, b.ran = now, b.n + 1, nil
  end
end

function rwsnb.bisectRefused()
  local b = state().bisect
  return b ~= nil and b.who == target and b.n >= 2 and getEpoch() - b.at < BISECT_OFF and not bisectRan(b)
end

-- nil = BISECT now, else the reason why not. `low` is true when only we are in the way of a kill.
function rwsnb.bisectHeld(shield)
  local at = ataxia_bisectThreshold and ataxia_bisectThreshold(target) or 34 -- 20 + the lightning share (class_things/008)
  if not rw2h.healthKnown() then
    return "no fresh health reading of this target (ASSESS or a party call; the last one is of " .. tostring(ataxiaTemp.lastAssessWho) .. ")"
  end
  if ataxiaTemp.lastAssess > at then
    local _, why = "", ""
    if ataxia_bisectThreshold then _, why = ataxia_bisectThreshold(target) end
    return "health " .. ataxiaTemp.lastAssess .. "% is over " .. at .. "% (" .. why .. ")"
  end
  local b = state().bisect
  if b and b.who == target and getEpoch() - b.at > BISECT_READ and ataxiaTemp.lastAssessAt <= b.at then
    return "no health reading since our last bisect"
  end
  if shield then return "a magical shield blocks it" end
  if ataxiaBasher_rwHugalazHolds and ataxiaBasher_rwHugalazHolds() then return "the hugalaz rune is not on the blade: SKETCH HUGALAZ ON LONGSWORD after the fight", true end
  if rwsnb.bisectRefused() then return "the last two did not run: none on this target for " .. BISECT_OFF .. " s", true end
  return nil
end

-- Some classes are immune to clumsiness (the maintainer's list, ataxia/007_Pariah_things).
local function wantClumsy()
  return not rw2h.hasAff("clumsiness") and (not ataxia_wantClumsiness or ataxia_wantClumsiness())
end

-- The shield half of the combination, the same for `slice` and `raze`. `low`: a SHIELDSTRIKE LOW of this round puts them down.
local function shieldAttack(low)
  local has = rw2h.hasAff
  local stands = not low and not has("prone")
  if stands and rw2h.legBroken() then return "trip", "prone" end
  if not has("paralysis") then return "smash mid", "paralysis" end
  if not has("asthma") then return "drive", "asthma" end
  if stands then return "trip", "prone" end
  if wantClumsy() then return "smash low", "clumsiness" end
  return "smash high", "mental affliction"
end

-- `given`: afflictions that another piece of this round gives.
-- THE GROUP TRUELOCK ENGINE (wave B2, 2026-12-17): the slice's venom is the engine's first pick for our piece table
-- (009, rwGroupLock.SNB_SPEC), with the shield attack's affliction excluded: a missing truelock piece, a live universal
-- route, the target's class blocker. No pick (nothing left that we give, the truelock unreachable, no engine): the list
-- below. The third value is true for an engine pick: the round charges it on the game's run line (009, rwGroupLock.ran).
local function venom(given)
  if rwGroupLock and rwGroupLock.venoms and rwGroupLock.SNB_SPEC then
    local ex = {}
    for aff in pairs(given) do ex[#ex + 1] = aff end
    local picks = rwGroupLock.venoms(rwGroupLock.SNB_SPEC, 1, ex)
    if picks[1] then return picks[1].venom, picks[1].aff, true end
  end
  for _, v in ipairs(VENOMS) do
    if not given[v[2]] and not rw2h.hasAff(v[2]) and (v[2] ~= "clumsiness" or wantClumsy()) then return v[1], v[2] end
  end
  return "curare", "paralysis"
end

-- parts = our queue entries, in order. raw = sent after them, when the attack has taken our balance:
--   SHIELDSTRIKE LOW costs balance when it goes BEFORE an attack and none after one (old_classleads_2022.txt:254), and as a
--   queue entry behind the combination it would wait for the next balance. CLUB follows its IMPALE the same way.
-- `spent`: DEDICATION takes half of the ferocity in this round, so no SHIELDSTRIKE rides it.
local function choose(spent)
  local t, has = target, rw2h.hasAff
  local sword = ataxia.getWeapon("longsword")
  local r = { parts = { "wield left " .. sword, "wield right shield" }, raw = {}, first = {}, second = {}, skips = {} }
  local function add(cmd) r.parts[#r.parts + 1] = cmd end
  local function raw(cmd) r.raw[#r.raw + 1] = cmd end
  local shield = has("shield") or (tAffs and tAffs.shield) or false
  local reb = has("rebounding") or (tAffs and tAffs.rebounding) or false
  local full = not spent and rwsnb.ferocityFull()

  if has("impaled") then
    r.parts = { "disembowel " .. t } -- no WIELD: the sword is in them, and the game refuses other work with it (trigger 552)
    r.rung, r.reason = "disembowel", "the target is on our blade"
    return r
  end
  local held, low = rwsnb.bisectHeld(shield)
  if not held then
    add("bisect " .. t .. " curare") -- paralysis if they live (Crixos, ours/2026-11-11_102108_Mizik.log:4593-4594)
    local _, why = "", ""
    if ataxia_bisectThreshold then _, why = ataxia_bisectThreshold(target) end
    r.rung, r.reason, r.bisect = "bisect", "health " .. ataxiaTemp.lastAssess .. "%, " .. string.format("%.1f", getEpoch() - ataxiaTemp.lastAssessAt) .. " s old; " .. why, true
    return r
  end
  r.skips[1] = { "bisect", held }
  if low then r.warn = "<orange>BISECT held at " .. ataxiaTemp.lastAssess .. "%: " .. held end

  -- A sword hit with no limb in it goes at the limb of the last TARGET <limb> (old_classleads_2020.txt:300), where it can be parried.
  local s = state()
  if s.untargeted ~= t then add("target nothing"); r.untargeted = t end
  add("wipe " .. sword)
  if shield or reb then
    local attack, gives = shieldAttack()
    -- One SHIELDSTRIKE DEFENCES that left a defence up (a miss, or a line that we do not read): the raze, not the strike again.
    local d = s.defences
    if d and d.who == t and getEpoch() - d.at < DEFENCES_OFF then full = false end
    r.defences = full or nil
    if full then add("shieldstrike " .. t .. " defences") end
    if full and not (shield and reb) then
      -- Seen: Crixos, ours/2026-11-11_102108_Mizik.log:7777-7780, the shield gone, then slice and smash on the same millisecond.
      local v, aff, engine = venom({ [gives] = true })
      add("combination " .. t .. " slice " .. v .. " " .. attack)
      r.first = { v }
      r.main, r.charges = r.parts[#r.parts], engine and { aff } or {}
      r.rung, r.reason = "defences", "ferocity full: shieldstrike takes the " .. (shield and "shield" or "rebounding") .. "; " .. attack .. " for " .. gives .. ", " .. v .. " for " .. aff
      return r
    end
    add("combination " .. t .. " raze " .. attack)
    r.rung = "raze"
    r.reason = (shield and "shield" or "") .. (shield and reb and " and " or "") .. (reb and "rebounding" or "") .. " up; " .. attack .. " for " .. gives
    return r
  end
  if has("prone") and rw2h.legBroken() then
    r.parts[#r.parts] = "impale " .. t -- no venom on this one: nothing to wipe
    raw("club " .. t)
    r.rung, r.reason = "impale", "prone on a broken leg: the blade and the club hold them for DISEMBOWEL"
    return r
  end

  local strike
  if full then
    if rw2h.legBroken() then strike = "low"          -- not prone here (the rung above): down now, IMPALE next
    elseif not has("sensitivity") then strike = "mid"
    elseif not has("prone") then strike = "low"
    else strike = "high" end
    if strike ~= "low" then add("shieldstrike " .. t .. " " .. strike) end
  end
  local attack, gives = shieldAttack(strike == "low")
  local v, aff, engine = venom({ [gives] = true, sensitivity = strike == "mid" or nil })
  add("combination " .. t .. " slice " .. v .. " " .. attack)
  r.first = { v }
  r.main, r.charges = r.parts[#r.parts], engine and { aff } or {}
  if strike == "low" then raw("shieldstrike " .. t .. " low") end
  r.rung = "combination"
  r.reason = attack .. " for " .. gives .. ", " .. v .. " for " .. aff .. (strike and ", ferocity full: shieldstrike " .. strike or "")
  return r
end

-- The round for 007. `spent` as above.
function rwsnb.decide(spent)
  local r = choose(spent)
  if r.rung ~= "impale" and r.rung ~= "disembowel" and r.rung ~= "bisect" then
    r.skips[#r.skips + 1] = { "impale", "needs the target prone (" .. tostring(rw2h.hasAff("prone") or false) .. ") on a broken leg ("
      .. tostring(rw2h.legBroken() or false) .. "), no shield or rebounding" }
  end
  if not rwsnb.ferocityFull() then
    r.skips[#r.skips + 1] = { "shieldstrike", "ferocity " .. tostring(ataxia.vitals.class) .. " of " .. rwsnb.config.ferocityFull }
  end
  -- FALCON SLAY is a queue entry right before the main attack: it needs balance and costs none (009, rwGroupLock.falconWaits).
  -- Not in a round that kills (BISECT, DISEMBOWEL).
  if rwsnb.config.falcon and not falconattack and not r.bisect and r.rung ~= "disembowel" then
    local waits = rwGroupLock and rwGroupLock.falconWaits and rwGroupLock.falconWaits()
    if waits then
      r.skips[#r.skips + 1] = { "falcon slay", string.format("ours ran %.1f s ago with no answer (trigger 301): is the falcon here?", waits) }
    else
      table.insert(r.parts, #r.parts, "falcon slay " .. target)
    end
  end
  -- A rider and the reading of the next BISECT, both raw. ENGAGE costs OUR Infernal 1.70 s of equilibrium (kb/mechanics/clocks.md),
  -- less than the combination's balance (1.8 to 2.2 s, other knights), and runs beside it: no round waits for it. It goes until the
  -- game's line (trigger 137), once in ENGAGE_RETRY s on one target: a second one waited in the equilibrium queue and
  -- held the combination for 1.59 s (OURS, 2026-12-21_135420_Titonus.log 14:00:31.764 to 34.730). ASSESS leaves only with the trait that makes it free (misc_scripts/031, the send filter).
  local eng = state().engage
  if not engaged and not r.bisect and not (eng and eng.who == target and getEpoch() - eng.at < ENGAGE_RETRY) then
    r.raw[#r.raw + 1], r.engage = "engage " .. target, true
  end
  r.raw[#r.raw + 1] = "assess " .. target
  -- After the sends (007).
  r.onSent = function()
    local b = state().bisect
    if r.bisect then noteBisect() elseif b and b.ran == nil then b.ran = bisectRan(b) end
    if r.defences then state().defences = { who = target, at = getEpoch() } end
    if r.engage then state().engage = { who = target, at = getEpoch() } end
    if r.untargeted then state().untargeted = r.untargeted end
  end
  return r
end

-- We are paralysed and no weapon attack runs. DEDICATION fights through it at full ferocity (kb/raw/abadmin/
-- weaponmastery_dedication_2090.txt) for some health and half the ferocity, so that round has no SHIELDSTRIKE. The `free` queue
-- waits for the paralysis, hence a queue type with its flags except that one (HELP 4.6.1). nil and the reason: the round holds.
function rwsnb.throughParalysis()
  local hpp = tonumber(ataxia.vitals.hpp) or 0
  if rwsnb.ferocityFull() and hpp >= rwsnb.config.dedicationHp then return "eb!w!t" end
  return nil, "DEDICATION needs full ferocity (" .. tostring(ataxia.vitals.class) .. " of " .. rwsnb.config.ferocityFull .. ") and "
    .. rwsnb.config.dedicationHp .. "% health (" .. hpp .. "%)"
end

-- The venom of the slice that lands now (triggers snb/001, 006, 011, 012, 013), or nil. THE GAME SAYS IT: "You rub some
-- kalmia on <blade>." comes 1 ms before "You slice into X" (OURS, 2026-12-21_135420_Titonus.log 14:00:37.006). Trigger 633
-- keeps it. envenomList is what we SENT last, and a round sent after the one that runs had replaced it with gecko: the
-- tracker and the party call said slickness. No rub line in RUB_AGE s: the list, as before. Each is used once.
local RUB_AGE = 0.1
function rwsnb.sliceVenom()
  local rub = ataxiaTemp and ataxiaTemp.rubbedVenom
  if rub then ataxiaTemp.rubbedVenom = nil end
  local age = rub and getEpoch() - rub.at
  local v = age and age >= 0 and age < RUB_AGE and rub.venom or (envenomList and envenomList[1])
  if v and envenomList and envenomList[1] == v then table.remove(envenomList, 1) end
  return v
end
