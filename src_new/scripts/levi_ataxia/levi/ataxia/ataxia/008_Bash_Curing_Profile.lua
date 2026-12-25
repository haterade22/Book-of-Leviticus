--[[mudlet
type: script
name: Bash Curing Profile
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- System-related
- Curing Stuff
- Priority-related
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- PvE BASHING CURING PROFILE
--
-- ataxia_defaultCuringPrios() (001) is tuned entirely for PvP: the lock-core affs sit
-- at the top because a player is trying to stack asthma/anorexia/slickness/paralysis/
-- impatience on us. In PvE nothing is locking us, and that table answers a threat that
-- is not present using exactly the resources needed for the one that is.
--
-- The 2026-07-31 earth-wyrm death log made the cost measurable. Two facts drive
-- everything below:
--
--   1. (REFUTED 2026-11-07, kb/CONFLICTS.md Resolved, was #11: potash/moss has its own clock.) Seven eats in the
--      final 13 seconds; exactly ONE was potash. Cuprum for paranoia (x3), plumbum for
--      shyness, argentum and calamine for other mental spray. "You may eat another bit
--      of irid moss or potash." printed at 07:45:36 and the next potash went down at
--      07:45:46 -- ten seconds of heal balance spent on afflictions that do nothing to
--      a basher, while HP fell 44% -> 25%.
--
--   2. MENDING AND RESTORATION SHARE THE SALVE BALANCE with crackedribs et al.
--      crackedribs is prio 9, brokenrightarm is 10, so at 07:45:43 the salve went to the
--      torso while `ra1` was still broken. Cracked ribs are a damage modifier; a broken
--      arm REFUSES the entire SnB attack -- four rounds were sent and refused outright
--      at 07:45:38-40 ("You cannot do that because both of your arms must be whole...").
--
-- So the PvE ordering is close to the inverse of the PvP one:
--   * limbs first  -- they gate our offence (arms) and every escape (legs);
--   * then whatever blocks a cure CHANNEL we depend on (anorexia -> eating -> potash;
--     slickness -> salves -> mending; paralysis -> tree);
--   * then the real damage math (recklessness, sensitivity, clumsiness, healthleech);
--   * salve competitors parked at 20 so they can never outbid a limb;
--   * the junk mental spray parked at 25 so it can never outbid a potash.
--
-- MECHANISM: a server-side curingset. `curing priority <aff> <n>` writes to whichever
-- set is ACTIVE, and Achaea stores priorities per set -- so the whole profile swap is
-- one `curingset switch`. Pushing ~55 priority commands through the 4/sec throttle in
-- 002 would take ~15 seconds each way, which is useless as a combat profile switch.
--
-- Because priority writes hit the ACTIVE set, anything that writes priorities while
-- `bash` is selected would silently corrupt it. ataxia_bashProfileActive() exists for
-- exactly that: ataxia_sendDefaultPrios, ataxia_setAffPrio/restorePrio, the Algedonic
-- swap layer and classDetect's own curingset switching all consult it. `curing prioaff`
-- is a TEMPORARY prioritisation and does not write stored priorities, so SLC's
-- defensive reactions are unaffected.

ataxia = ataxia or {}
ataxiaBashProfile = ataxiaBashProfile or {}  -- event-handler registry (reload-safe)

-- Priority at or above this is "parked": SSC will not spend a contested balance on it.
-- Guards elsewhere use this to tell a parked affliction from a real one -- notably the
-- Mnemosyne recovery hover, which only lands when we are affliction-free and would
-- otherwise float to its cap waiting on a paranoia nobody is curing.
ataxiaBashProfile.PARKED = 20

-- ONE-SHOT MIGRATION of a saved install (2026-12-16, audit achaea-bash-curing-audit). The priorities of the bash set live on
-- the SERVER, written once by the install, so changing the table below reaches new installs only. `s.prioRev` is the saved
-- marker; each revision names the affs whose values moved. ataxia_bashProfileOn runs it (the reader, after the save is
-- merged, never at load): it sends the new values in the same send as the switch, then stamps the marker.
-- rev 1: shivering, frozen, confusion, flushings, pyramides, rebbies.
-- rev 2 (v4.7.775): the broken arms 4 -> 5 and the damaged and mangled arms 5 -> 6, so the broken legs (4) come first.
-- rev 3 (v4.7.787): hypochondria 6 -> 3, shadowmadness and depression 25 -> 3, right below paralysis (2). Paralysis is written too: the
--   maintainer's server set held it at 3, not at the 2 of the table (CURING PRIORITY LIST, 2026-12-21).
-- rev 4 (v4.7.830): the fractures in the maintainer's order: skull 20, cracked ribs 21, tendons and wrists 22 (all stay parked).
ataxiaBashProfile.PRIO_REV = 4
ataxiaBashProfile.MIGRATE = {
  [1] = { "confusion", "flushings", "frozen", "pyramides", "rebbies", "shivering" },
  [2] = { "brokenleftarm", "brokenrightarm", "damagedleftarm", "damagedrightarm", "mangledleftarm", "mangledrightarm" },
  [3] = { "depression", "hypochondria", "paralysis", "shadowmadness" },
  [4] = { "crackedribs", "skullfractures", "torntendons", "wristfractures" },
}
-- The affs (name -> value) that bring a bash set of revision `from` up to date; empty when it is current.
function ataxia_bashMigrationWant(from)
  from = tonumber(from) or 0
  local delta = ataxia_bashCuringPrios()
  local out = {}
  for rev = from + 1, ataxiaBashProfile.PRIO_REV do
    for _, aff in ipairs(ataxiaBashProfile.MIGRATE[rev] or {}) do out[aff] = delta[aff] end
  end
  return out
end
-- The commands for it (a list).
function ataxia_bashMigrationCmds(from)
  local out = ataxia_bashMigrationWant(from)
  if next(out) == nil then return {} end
  return ataxia_prioMassCommands(out)
end

-- THE WRITES FOLLOW THE GAME'S ANSWER, AND SO DOES THE MARKER (review 2026-12-16, M1). Trigger 719's line carries no set name,
-- and `s.active` is ours: it is true before the `curingset switch` is answered. So the six writes go out only after
-- `curingset list` shows the bash set as "(current)" (the list format is captured, 009; the SWITCH's own answer line is not
-- captured: UNVERIFIED, live check 251). A refused switch (the set is gone, the cap) writes nothing. Trigger 719 then answers each
-- written line ("You have set the 'x' affliction to the n priority.", through ataxia_bashSetConfirmed) while the set is active;
-- when every wanted name has been answered with its value, the marker is set. Else it stays, the next activation of the set
-- tries again, and one line says why this one did not finish.
-- The state is on ataxiaTemp (not saved): { want = {aff = value}, done = false }.
local MIG_WAIT = 20 -- s
function ataxia_bashMigrationCheck(only)
  local m = ataxiaTemp and ataxiaTemp.bashMig
  if not m or m.done or (only and only ~= m) then return end
  local left = {}
  for aff in pairs(m.want) do left[#left + 1] = aff end
  if #left == 0 then return end
  table.sort(left)
  ataxiaTemp.bashMig = nil
  ataxia_bashMigrationWarn("the game did not confirm " .. table.concat(left, ", ") .. " (a refused write)")
end
-- One line per session says why a migration did not finish; the marker stays unset, the next activation tries again.
function ataxia_bashMigrationWarn(why)
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaTemp.bashMigWarned then return end
  ataxiaTemp.bashMigWarned = true
  if ataxiaEcho then ataxiaEcho("Bash curing set: " .. why .. "; trying again the next time the set is switched on.") end
end
local function bashMigrationConfirmed(s, aff, num)
  local m = ataxiaTemp and ataxiaTemp.bashMig
  if not (m and s and s.active and not s.away and type(aff) == "string") then return end
  aff = (aff:lower():gsub("%s*%((%d+)%)", "%1"))
  if m.want[aff] == nil or tonumber(num) ~= m.want[aff] then return end
  m.want[aff] = nil
  if next(m.want) == nil then
    m.done = true
    s.prioRev = ataxiaBashProfile.PRIO_REV
    ataxiaTemp.bashMig = nil
    if ataxia_saveSettings then ataxia_saveSettings() end
    if ataxiaEcho then ataxiaEcho("Bash curing set brought up to revision " .. ataxiaBashProfile.PRIO_REV .. " (the game confirmed every line).") end
  end
end

function ataxia_bashCuringSettings()
  ataxia.settings = ataxia.settings or {}
  ataxia.settings.bashcuring = ataxia.settings.bashcuring or {}
  local s = ataxia.settings.bashcuring
  if s.enabled == nil then s.enabled = true end
  if s.installed == nil then s.installed = false end
  s.setname = s.setname or "bash"
  s.restoreTo = s.restoreTo or "normal"
  return s
end

-- DELTA table -- only affs whose PvE priority differs from ataxia_defaultCuringPrios().
-- Install clones the PvP set first, so anything absent here keeps its PvP value.
-- Every key must exist in the default table and no value may equal the default: a no-op
-- delta is a mistake, not a decision. Both are asserted in test_bash_curing_profile.lua.
function ataxia_bashCuringPrios()
  return {
    -----------------------------------------------------------
    -- 2-3: blocks a cure CHANNEL we depend on
    -----------------------------------------------------------
    ["paralysis"] = 2,        -- (3) Blocks tree, the main PvE heal. Also parks the basher in dangerLevel "wait".
    ["anorexia"] = 3,         -- (4) Blocks eating -> blocks potash/moss -> blocks our health.
    -- slickness stays at 3: it blocks salves, i.e. it blocks mending. Already correct.
    -- THE THREE THAT MAKE MORE AFFLICTIONS (the maintainer, 2026-12-21: "hypocondria, Shadow Madness, Depression need to be cured or
    -- else we keep gettin afflictions (prioritized right below paralysis)"). Hypochondria gives us others, shadowmadness "periodically
    -- afflict[s] the affected person with various madnesses", depression turns each symptom of a phobia or madness into health and mana
    -- damage (AFFLICTION SHOW). Meldscorned gives all three with each denizen attack. Two of them stood parked at 25 until v4.7.787.
    ["hypochondria"] = 3,     -- (5) Argentum.
    ["shadowmadness"] = 3,    -- (6) Plumbum.
    ["depression"] = 3,       -- (6) Plumbum.

    -----------------------------------------------------------
    -- 4-6: LIMBS. Arms gate every weapon attack AND rifting; legs gate stand,
    -- tumble, leap, fly -- i.e. every rung of the escape ladder. Kept SYMMETRIC:
    -- the PvP table has damagedleftarm at 11 and damagedrightarm at 13 for no
    -- reason, and restoration always heals the LEFT limb of a pair first.
    -----------------------------------------------------------
    -- Legs above arms (v4.7.775, the wade death of 2026-12-19 16:46, OURS): at a tie SSC mended the arm first, and a
    -- broken leg refuses STAND ("Both of your legs must be free and unhindered to do that.", kb/afflictions/limb-damage.md),
    -- so we lay prone 2.2 s (OURS) and every attack drew "You must be standing first." Prone, no shield goes up either.
    ["brokenleftleg"] = 4,    -- (7)  Mending.
    ["brokenrightleg"] = 4,   -- (7)  Mending.
    ["brokenleftarm"] = 5,    -- (10) Mending.
    ["brokenrightarm"] = 5,   -- (10) Mending.
    ["damagedleftarm"] = 6,   -- (11) Restoration.
    ["damagedrightarm"] = 6,  -- (13) Restoration.
    ["damagedleftleg"] = 5,   -- (8)  Restoration.
    ["damagedrightleg"] = 5,  -- (8)  Restoration.
    ["mangledleftarm"] = 6,   -- (14) Mending.
    ["mangledrightarm"] = 6,  -- (14) Mending.
    ["mangledleftleg"] = 5,   -- (8)  Mending.
    ["mangledrightleg"] = 5,  -- (8)  Mending.
    ["damagedhead"] = 6,      -- (12) Restoration.
    ["mangledhead"] = 6,      -- (8)  Mending.

    -----------------------------------------------------------
    -- 6: the real PvE damage math -- these change how fast we die
    -----------------------------------------------------------
    ["recklessness"] = 6,     -- (8) +50% damage taken.
    ["sensitivity"] = 6,      -- (7) Damage amplifier.
    ["clumsiness"] = 6,       -- (7) 25% of our attacks miss, and 33% of battlerage abilities fail with their rage and cooldown spent (Changes 427).
    ["healthleech"] = 6,      -- (9) Ticking damage.

    -----------------------------------------------------------
    -- 7-12: still cured, but never ahead of a limb (see the audit note below)
    -----------------------------------------------------------
    -- Audit 2026-12-16 (achaea-bash-curing-audit, findings 2-4; every count is OURS, UNCHECKED):
    ["confusion"] = 7,        -- (8) Audit f3: 87 raw landings, 8 of 44 deaths. The game's text: "Confusion extends your equilibrium recovery rates by 100%" (kb/afflictions/database.md:278, kb/raw/live/affliction_show/confusion.txt). Was 12 on a wrong reason ("costs the odd round").
    ["shivering"] = 8,        -- (15) Audit f2: 55 raw / 901 wide landings, p90 7.47 s, 12 of 44 deaths; it loses equilibrium now and then. OURS, UNCHECKED.
    ["frozen"] = 8,           -- (15) Audit f2: same rank as shivering (slower movement is the escape). OURS, UNCHECKED.
    ["flushings"] = 12,       -- (5)  Audit f4: Pestilence plague, 243 eats on the five plagues in 5.71 h; PvE harm low. OURS, UNCHECKED.
    ["pyramides"] = 12,       -- (6)  Audit f4: same (salve on the torso gives sensitivity, WIKI kb/classes/pariah.md:123). OURS, UNCHECKED.
    ["rebbies"] = 9,          -- (7)  Audit f4: same (+10% bleeding, cured after paralysis). OURS, UNCHECKED.
    -- Kept (audit f5): sandfever 4 (celerity, escape) and mycalium 5 (balance loss) are the PvP defaults: no delta entry.

    -----------------------------------------------------------
    -- 20: SALVE COMPETITORS. Every one of these is a mending/restoration NOT
    -- applied to a limb. This band is the direct fix for the 07:45:43 cracked-ribs
    -- application that beat a broken right arm.
    -----------------------------------------------------------
    -- The four fractures are cured by APPLY HEALTH (the elixir), not a salve (AFFLICTION SHOW,
    -- 2026-10-11): one stack per application, and SSC applies health for them only above 70% HP.
    -- So they do not take a salve from a limb; they most likely share the elixir balance with
    -- health SIPS (UNCONFIRMED). Parked all the same; with Death's Demise the Mnemosyne sweep cures them in the cleared room
    -- before it moves on (mnemosyne/008 M._fractureHold, v4.7.449).
    -- THE ORDER IN A WADE (the maintainer, 2026-12-23: "skull fractures are prioritized highest and then cracked ribs, the other ones are
    -- just annoying"). When the elixir goes to a fracture and when to our health: ataxia/016_Fracture_Cure, by our health and the damage we take.
    ["skullfractures"] = 20,  -- (8)
    ["crackedribs"] = 21,     -- (9)
    ["torntendons"] = 22,     -- (10)
    ["wristfractures"] = 22,  -- (11)
    ["concussion"] = 20,      -- (12)
    ["mildtrauma"] = 20,      -- (17)
    ["serioustrauma"] = 20,   -- (17)
    ["scalded"] = 20,         -- (16)

    -----------------------------------------------------------
    -- 25: THE MINERAL-BALANCE THIEVES. This is the earth wyrm's actual kit, and
    -- the reason the log shows one potash to six junk cures. None of these affect
    -- a basher; every one of them costs a heal.
    -----------------------------------------------------------
    ["paranoia"] = 25,        -- (10) cuprum x3 in the death log
    ["shyness"] = 25,         -- (12) plumbum
    ["masochism"] = 25,       -- (8)
    ["claustrophobia"] = 25,  -- (16)
    ["agoraphobia"] = 25,     -- (16)
    ["loneliness"] = 25,      -- (16)
    ["dementia"] = 25,        -- (10)
    ["hallucinations"] = 25,  -- (9)
    ["hypersomnia"] = 25,     -- (9)
    ["stupidity"] = 25,       -- (8)
    ["dizziness"] = 25,       -- (9)
    ["vertigo"] = 25,         -- (9)
    ["lethargy"] = 25,        -- (11)
    ["addiction"] = 25,       -- (9)
    ["tenderskin"] = 25,      -- (11)
    ["spiritburn"] = 25,      -- (11)
    ["hellsight"] = 25,       -- (12)
    ["manaleech"] = 25,       -- (13)
    ["deadening"] = 25,       -- (14)
    ["disloyalty"] = 25,      -- (15)
    ["tension"] = 25,         -- (16)
    ["whisperingmadness"] = 25, -- (11)
    ["dissonance"] = 25,      -- (14)
    ["generosity"] = 25,      -- (16)
    ["justice"] = 25,         -- (16)
    ["lovers"] = 25,          -- (14)
    ["retribution"] = 25,     -- (6)
    ["horror"] = 25,          -- (9) The base: stacks 1 to 3.
    ["horror4"] = 25,         -- (6) No denizen has CATASTROPHE.
    ["horror5"] = 25,         -- (5)
    ["temperedmelancholic"] = 25, -- (14)
    ["temperedcholeric"] = 25,    -- (14)
    ["temperedsanguine"] = 25,    -- (14)
    ["temperedphlegmatic"] = 25,  -- (14)

    -----------------------------------------------------------
    -- PvP KILL-CONDITION ESCALATION, FLATTENED BACK TO THE BASE.
    -- The PvP table escalates the burn stack (burning4 = 5, burning5 = 2) because a broken
    -- head plus burning 5 IS the Paladin's DAMNATION. A denizen cannot perform Damnation, so
    -- in PvE a 5-stack burn is only a DoT -- and at 2 it would outbid every limb (4-6) AND
    -- anorexia for the salve balance, which is the exact crackedribs-beats-broken-arm failure
    -- this whole profile exists to fix. Denizen fire and the Mnemosyne Ablaze affix make it a
    -- live case, not a hypothetical.
    -- pyre is Paladin-only and cannot occur in PvE at all, so its escalation is left alone
    -- rather than spending an install command on an entry nothing can trigger.
    -----------------------------------------------------------
    ["burning4"] = 9,         -- (5) back to the base.
    ["burning5"] = 9,         -- (2) back to the base.

    -----------------------------------------------------------
    -- DELIBERATELY UNCHANGED (recorded so a future reader does not "fix" them):
    --   aeon, prone, sleeping, disrupted, hypothermia, heartseed, voyria, peace and
    --     the whole writhe band -- they stop us acting at all;
    --   slickness (3) -- blocks salves, i.e. blocks mending;
    --   asthma, weariness -- the Seasone phial truelock in Mnemosyne is asthma +
    --     anorexia, and the counter in mnemosyne/004 re-touches tree only while both
    --     persist; demoting asthma would lengthen that lock;
    --   nausea -- blocks parry, and the SLC bashing parry mode depends on it;
    --   epilepsy -- seizures lose balance;
    --   burning (base 9) / pyre / scytherus / crushedthroat / itching / fear -- ticking
    --     damage or forced actions. The burn ESCALATION is NOT unchanged -- see the flatten
    --     above; only the base is;
    --   guilt -- gotAff() sends `curing focus off` for it;
    --   blindness/deafness/insomnia (26) -- SSC-ignored by design, kept as defences.
    -----------------------------------------------------------
  }
end

function ataxia_bashProfileActive()
  local s = ataxia.settings and ataxia.settings.bashcuring
  return (s and s.active) == true
end

-- Which curingset are we on right now, as far as anything in this package knows?
-- classDetect owns the only other switcher, so its tracked value is the best source.
local function currentSet()
  -- The game's word first: a switch that we did not send, or a class set that it refused (002).
  local typed = ataxiaPrioSets and ataxiaPrioSets.typed
  if typed and typed ~= tostring(ataxia_bashCuringSettings().setname or "bash"):lower() then return typed end
  local cd = classDetect and classDetect.state and classDetect.state.currentCuringset
  if type(cd) == "string" and cd ~= "" then return cd end
  local s = ataxia_bashCuringSettings()
  return s.restoreTo or "normal"
end

-- One-time server-side setup. Clones the PvP set so unlisted affs keep their values,
-- then writes only the deltas, as multi-set commands one a second like
-- ataxia_sendDefaultPrios (001) -- the server rejects more than 5 commands a second.
-- The switch BACK is scheduled after the last batch: a priority written after we have
-- already left the set would land in the wrong one.
-- WHAT TO DO GIVEN A PARSED CURINGSET LIST. Pure, so the decision is unit-testable without
-- a live game: returns "proceed" (the set exists, switch to it and write), "create" (it does
-- not exist and there is room), or "abort" with a reason.
--
-- The `unknown` case matters as much as the other two: if we could not read the list at all
-- we must NOT fall through to "create". That is precisely the assumption that made the old
-- install dangerous.
function ataxia_bashInstallDecide(cs, setname)
  if type(cs) ~= "table" or not cs.set then
    return "abort", "could not read CURINGSET LIST -- refusing to write priorities blind"
  end
  if (cs.set[setname] or 0) > 1 then
    return "abort", "'" .. setname .. "' is listed " .. cs.set[setname] ..
      " times; switching to it is ambiguous. Delete the extras first."
  end
  if (cs.set[setname] or 0) == 1 then return "proceed" end
  local used, allowed = tonumber(cs.used), tonumber(cs.allowed)
  if used and allowed and used >= allowed then
    return "abort", "no free curing set slots (" .. used .. "/" .. allowed ..
      "). Delete one, or CURINGSET EXPAND, then run this again."
  end
  return "create"
end

-- THE PRIORITY WRITES ONLY EVER RUN ONCE WE ARE PROVABLY ON THE TARGET SET.
--
-- The old version sent `curingset new` / `curingset switch` and immediately started timing
-- out ~55 `curing priority` commands on the assumption both had worked. Both fail when the
-- account is at its curing-set cap (live capture: "a total of 22 of your allowed 22"), and a
-- failed switch leaves the PVP set active -- so those 55 writes landed in it and rewrote the
-- user's real curing priorities, while `installed = true` was set regardless. This path also
-- calls send() directly, bypassing ataxia_sendCuringPriority's guard, so nothing else caught
-- it either.
local function bashInstallWrite(s, from)
  local prios = ataxia_bashCuringPrios()
  local entries = 0
  for _ in pairs(prios) do entries = entries + 1 end

  -- The state still names the set we came from, but these confirmations belong to the bash set.
  -- ataxia_prioTuned must not take them for that set's own values. It lasts the whole install: the
  -- first batch at 1.5 s, one batch a second, and a reply's worth of lag.
  if ataxiaPrioSets then
    ataxiaPrioSets.quietUntil = getEpoch() + 1.5 + #ataxia_prioMassCommands(prios) + 3
  end

  if ataxia_expectSwitch then ataxia_expectSwitch(s.setname) end
  send("curingset switch " .. s.setname)
  send("curingset clone " .. from)
  s.swaps = {} -- the clone writes every priority of the set: no swap of ours is left on it
  s.clonedFrom = from -- review L9: whose values the bash set holds outside the delta (ataxia_bashSetOwn)

  -- Multi-set commands, one a second (v4.7.403, Announce #5450): five single writes per burst
  -- sat exactly at the 5-a-second limit, so any other priority write tipped it over and the
  -- server dropped writes silently. Raw send() on purpose: these writes MUST land in the bash
  -- set, and the throttle's bash-set guard exists to stop exactly that.
  local delay = 1.5
  for _, cmd in ipairs(ataxia_prioMassCommands(prios)) do
    tempTimer(delay, function() send(cmd) end)
    delay = delay + 1.0
  end

  tempTimer(delay, function()
    -- Deliberately NOT marked (v4.7.709): trigger 815 then re-applies our defence list in the set we return to.
    send("curingset switch " .. from)
    s.installed = true
    s.prioRev = ataxiaBashProfile.PRIO_REV -- a fresh install writes today's table: no migration
    s.active = false
    if ataxiaEcho then
      ataxiaEcho("Bash curing profile '" .. s.setname .. "' installed (" .. entries ..
        " priorities, cloned from '" .. from .. "'). Auto-switching is " ..
        (s.enabled and "ON" or "OFF") .. ".")
    end
    if ataxia_saveSettings then ataxia_saveSettings() end
  end)

  if ataxiaEcho then
    ataxiaEcho("Installing bash curing profile -- takes about " .. math.ceil(delay) .. "s. Do not bash until it finishes.")
  end
end

function ataxia_bashProfileInstall()
  local s = ataxia_bashCuringSettings()
  if not ataxia_curingsetRefresh then
    if ataxiaEcho then ataxiaEcho("<red>Curingset state module missing<reset> -- cannot verify safely.") end
    return
  end
  if ataxiaEcho then ataxiaEcho("Checking CURINGSET LIST before writing anything...") end
  ataxia_curingsetRefresh(function(cs)
    local what, why = ataxia_bashInstallDecide(cs, s.setname)
    if what == "abort" then
      if ataxiaEcho then
        ataxiaEcho("<red>Bash curing install ABORTED<reset> -- " .. tostring(why))
        ataxiaEcho("Nothing was written. <DimGrey>(aconfig bashcuring status, or `curingsets` for the full picture.)")
      end
      return
    end
    -- `from` is read from the GAME's own "(current)" marker when we have it: classDetect's
    -- tracked value is a guess about a switch it may only have attempted.
    local from = (cs and cs.current) or currentSet()
    s.restoreTo = from
    if what == "create" then
      send("curingset new " .. s.setname)
      -- VERIFY, do not assume. One more list read costs a second and is the whole difference
      -- between installing a profile and overwriting the user's PvP priorities.
      ataxia_curingsetRefresh(function(cs2)
        if not (cs2 and (cs2.set[s.setname] or 0) == 1) then
          if ataxiaEcho then
            ataxiaEcho("<red>Bash curing install ABORTED<reset> -- '" .. s.setname ..
              "' did not appear after CURINGSET NEW. Nothing was written.")
          end
          return
        end
        bashInstallWrite(s, from)
      end)
      return
    end
    bashInstallWrite(s, from)
  end)
end

-- ---------------------------------------------------------------------------
-- A SWAP ON THE BASH SET (2026-12-15, the Tenderised Flesh death, mnemosyne/024_Tender_Salve)
-- ---------------------------------------------------------------------------
-- The guard above drops every stored write on this set, because a restore used to put the PvP value into it.
-- A swap that a tower rule needs DURING the wade (the set is held for the whole wade) has only this set to
-- land on. These four functions are that one door. The value to put back is THIS set's own (the delta here,
-- else the table in 001 that the install cloned; a stack level with no entry takes its family's base, as SSC
-- does), never a value read from another set.
--   * `s.swaps` = { [name] = value written }, saved with `ataxia` ON PURPOSE: the server keeps the swap over a
--     restart of Mudlet. A name leaves it when the game confirms the set's own value (trigger 719,
--     ataxia_bashSetConfirmed): a restore that was lost keeps the name.
--   * A write goes now or not at all (ataxia_sendCuringPriority, `bashSwap`): never queued, so it can never land
--     after the switch off this set. The caller tries again on a later prompt.
--   * Leaving the set puts the names back IN THE SAME SEND, before the switch (ataxia_bashProfileOff and the
--     classDetect switch in 002). Coming back puts back what a lost restore left (ataxia_bashProfileOn).
-- WHOSE VALUES OUTSIDE THE DELTA (review L9). The install clones the set we stood on (`from`, the game's "(current)" marker):
-- normally `normal`, whose values are the table in 001 (the curing sync, 010, keeps it so). Cloned from a class set, the bash
-- set holds THAT set's values: the baseline 002 read of it, when it has one; else the name has no known value, and no swap
-- of it goes out. An install before this field (no `clonedFrom`) is taken to be from `normal`, the only set the install
-- guide names.
function ataxia_bashSetOwn(aff)
  if type(aff) ~= "string" then return nil end
  aff = aff:lower()
  local delta = ataxia_bashCuringPrios()
  local default = (ataxia_defaultCuringPrios and ataxia_defaultCuringPrios()) or {}
  local s = ataxia.settings and ataxia.settings.bashcuring
  local from = s and s.clonedFrom
  if type(from) == "string" and from ~= "" and from:lower() ~= "normal" then
    local base = ataxiaPrioSets and ataxiaPrioSets.baseline and ataxiaPrioSets.baseline[from:lower()]
    default = type(base) == "table" and base or {}
  end
  local v = delta[aff] or default[aff]
  if v then return v end
  local base = aff:match("^(%a+)%d+$")
  if not base then return nil end
  return delta[base] or default[base]
end

-- The multi-set command that puts every name of `names` (default: all of s.swaps) back to its own value, or nil.
-- Sorted, so a family's base goes before its levels.
function ataxia_bashSetRestoreCmd(names)
  local s = ataxia_bashCuringSettings()
  s.swaps = s.swaps or {}
  local list = {}
  for _, n in ipairs(names or {}) do list[#list + 1] = n:lower() end
  if not names then for n in pairs(s.swaps) do list[#list + 1] = n end end
  table.sort(list)
  local pairsOut = {}
  for _, n in ipairs(list) do
    local own = ataxia_bashSetOwn(n)
    if own then pairsOut[#pairsOut + 1] = n .. " " .. own end
  end
  if #pairsOut == 0 then return nil end
  return "curing priority " .. table.concat(pairsOut, " ")
end

-- Write `value` for each of `names` on the bash set. Returns true, or nil and why not.
function ataxia_bashSetSwap(names, value)
  local s = ataxia_bashCuringSettings()
  if not s.active then return nil, "the bash set is not active" end
  if s.away then return nil, "the server is on the " .. tostring(s.away) .. " set (a class switch while bashing)" end
  if type(names) ~= "table" or #names == 0 or not tonumber(value) then return nil, "nothing to write" end
  local parts = {}
  for _, n in ipairs(names) do
    if not ataxia_bashSetOwn(n) then return nil, n .. " has no value of its own on the bash set to come back to" end
    parts[#parts + 1] = n:lower() .. " " .. tostring(value)
  end
  if not ataxia_sendCuringPriority then return nil, "no priority writer" end
  if not ataxia_sendCuringPriority("curing priority " .. table.concat(parts, " "), false, true) then
    return nil, "the priority throttle is full this second"
  end
  s.swaps = s.swaps or {}
  for _, n in ipairs(names) do s.swaps[n:lower()] = tonumber(value) end
  return true
end

-- Put `names` back to the bash set's own values. Returns true, or nil and why not.
function ataxia_bashSetRestore(names)
  local s = ataxia_bashCuringSettings()
  if not s.active then return nil, "the bash set is not active" end
  if s.away then return nil, "the server is on the " .. tostring(s.away) .. " set (a class switch while bashing)" end
  local cmd = ataxia_bashSetRestoreCmd(names)
  if not cmd then return nil, "no value of the bash set's own to write" end
  if not ataxia_sendCuringPriority then return nil, "no priority writer" end
  if not ataxia_sendCuringPriority(cmd, false, true) then return nil, "the priority throttle is full this second" end
  return true
end

-- Trigger 719: "You have set the '<name>' affliction to the <n> priority." The game's line ends a swap.
function ataxia_bashSetConfirmed(aff, num)
  local s = ataxia.settings and ataxia.settings.bashcuring
  bashMigrationConfirmed(s, aff, num)
  if not (s and type(s.swaps) == "table" and type(aff) == "string") then return end
  aff = aff:lower():gsub("%s*%((%d+)%)", "%1") -- the game says "burning(4)" (kb/raw/live/2026-12-15_curing-priority-stacked-name.txt); a space form is only a guard (review L8)
  if s.swaps[aff] ~= nil and tonumber(num) == ataxia_bashSetOwn(aff) then s.swaps[aff] = nil end
end

-- The names whose swap the game has not yet confirmed back, sorted.
function ataxia_bashSetSwapped()
  local s = ataxia.settings and ataxia.settings.bashcuring
  local out = {}
  for n in pairs((s and s.swaps) or {}) do out[#out + 1] = n end
  table.sort(out)
  return out
end

-- ARMING (fourth review of v4.7.706, the coordinator's decision). The bash set is armed by `basher enabled`,
-- `mnemosyne entered` and, since then, every wade-progress line (`mnemosyne confirmed`: wade start, wade status, the
-- boon screen, SURVEY), never by the end of a fight: classDetect's "fight over" (its 30 s timer, a room change, the
-- attacker leaving) also fires while a kiting invader is still on us. And never while a player attacker was seen in
-- the last ataxia_BASH_ARM_QUIET s (classDetect.attackerRecent): a set armed in a fight was never released, his next
-- blow only refreshed classDetect's timer. A profile that is `away` (the server on another set) is armed again the
-- same way. Each arm, and the first refusal of a fight, writes one decision-log row.
ataxia_BASH_ARM_QUIET = 60

function ataxia_bashProfileOn()
  local s = ataxia_bashCuringSettings()
  if not s.enabled or not s.installed then return end
  if s.active and not s.away then return end
  local recent, age = classDetect and classDetect.attackerRecent and classDetect.attackerRecent(ataxia_BASH_ARM_QUIET)
  if recent then
    ataxiaTemp = ataxiaTemp or {}
    if not ataxiaTemp.bashArmHeld and ataxia_decision then
      ataxia_decision("curing", "hold", string.format("bash set not armed: a player attacked us %.0f s ago (under %d s)",
        tonumber(age) or 0, ataxia_BASH_ARM_QUIET))
    end
    ataxiaTemp.bashArmHeld = true
    return
  end
  if ataxiaTemp then ataxiaTemp.bashArmHeld = nil end
  s.setUnknown = nil -- the switch below settles an unknown set (ataxia_bashSwitchSilent)
  -- Remember where we came from BEFORE switching, or the restore goes to a stale set.
  s.restoreTo = currentSet()
  if s.restoreTo == s.setname then s.restoreTo = "normal" end
  -- Nobody struck us for 60 s (above), so the class set of the man classDetect tracks is not worth keeping: he may be gone when
  -- the hunt ends, and nothing would end his set then. If he is still tracked, releaseTo finds his set by itself. The same for
  -- the set we stayed on when the 0.5 s delay dropped his switch (switchDropped): it is the set of the man before him.
  local cd = classDetect and classDetect.state
  local his = cd and cd.attackerClass and (classDetect.curingsetMap or {})[cd.attackerClass]
  if cd and (s.restoreTo == his or s.restoreTo == cd.switchDropped) then s.restoreTo = "normal" end
  -- Do not switch to a set we have positive evidence does not exist (v4.7.247). `nil` means
  -- we have never read a list and is deliberately allowed through -- refusing on "unknown"
  -- would disable the profile for anyone who has not run `curingsets` yet.
  if ataxia_curingsetHas and ataxia_curingsetHas(s.setname) == false then
    if ataxiaEcho then
      ataxiaEcho("<red>Curing set '" .. s.setname .. "' does not exist<reset> -- PvE curing profile NOT applied. "
        .. "<DimGrey>(aconfig bashcuring install makes it)")
    end
    s.active = false
    return
  end
  s.active = true
  -- Stops a default-table send still on its timers (ataxia_sendDefaultPrios).
  ataxiaPrioGen = (ataxiaPrioGen or 0) + 1
  -- A swap whose restore the game never confirmed (a restart in the middle of a wade) is still on the set: it goes
  -- back in the same send, after the switch. A rule that still needs it writes it again (mnemosyne/024_Tender_Salve).
  s.away = nil
  local back = ataxia_bashSetRestoreCmd()
  if ataxia_expectSwitch then ataxia_expectSwitch(s.setname) end
  send("curingset switch " .. s.setname .. (back and (";" .. back) or ""))
  -- A saved install older than PRIO_REV: write the moved values now, while the bash set is the one the server is on.
  -- The marker is stamped by the game's answers (bashMigrationConfirmed), not here.
  local mig = ataxia_bashMigrationCmds(s.prioRev)
  if #mig > 0 then
    ataxiaTemp = ataxiaTemp or {}
    ataxiaTemp.bashMigTok = (ataxiaTemp.bashMigTok or 0) + 1
    local tok = ataxiaTemp.bashMigTok
    local function go(cs)
      -- A later switch, or a later activation, has made this answer old.
      if tok ~= ataxiaTemp.bashMigTok or not (s.active and not s.away) then return end
      if not (cs and cs.current == s.setname) then
        ataxia_bashMigrationWarn("the game does not show '" .. s.setname .. "' as the current set (" ..
          (cs and ("it shows '" .. tostring(cs.current) .. "'") or "no answer") .. "); nothing was written")
        return
      end
      local m = { want = ataxia_bashMigrationWant(s.prioRev) }
      ataxiaTemp.bashMig = m
      if ataxiaPrioSets then ataxiaPrioSets.quietUntil = math.max(tonumber(ataxiaPrioSets.quietUntil) or 0, getEpoch() + 3 + #mig) end
      for _, cmd in ipairs(mig) do send(cmd) end
      if tempTimer then tempTimer(MIG_WAIT, function() ataxia_bashMigrationCheck(m) end) end
    end
    if ataxia_curingsetRefresh then
      ataxia_curingsetRefresh(go, true)
    else
      ataxia_bashMigrationWarn("no way to read the current set; nothing was written")
    end
  end
  -- The bash set is a clone, so it carries the defence list of whichever set it was cloned from.
  -- Written as for a running basher: the tower arms the profile before the basher starts.
  if ataxia_reapplyDefencePriorities then ataxia_reapplyDefencePriorities(true) end
  if ataxiaEcho then ataxiaEcho("Curing -> <green>" .. s.setname .. "<reset> (PvE: limbs first, mental spray parked).") end
  if ataxia_decision then ataxia_decision("curing", "arm " .. s.setname, "PvE, and no player attacker for "
    .. ataxia_BASH_ARM_QUIET .. " s") end
end

-- `why` "attack": deffing/008 ataxia_pveAttacked. Whatever the reason, a single attacker that classDetect knows
-- (classDetect.state.attackerClass, set before its switch returned for the bash set) decides the set we go to: his
-- class set, not the set of before the hunt (third review of v4.7.706: the first hit outside the tower stopped the
-- basher, this went back to the old set, and later hits only refreshed classDetect's timer).
local function releaseTo(s, why, who, cls)
  local cd = classDetect
  local st = cd and cd.state
  if not cls and st and st.attackerName and (type(who) ~= "string" or who:lower() == st.attackerName:lower()) then
    cls = st.attackerClass
  end
  local set
  if cls and cd and cd.setForHit then
    set = cd.setForHit(cls)
  elseif why == "attack" then
    set = "normal" -- a player hit us with a line that names no class (032): normal, whole list
  end
  -- His class set only when the game's list says it exists (fourth review of v4.7.706): else normal, whole list.
  if set and set ~= "normal" and not (ataxia_curingsetHas and ataxia_curingsetHas(set) == true) then set = "normal" end
  if set then return set, true end
  return s.restoreTo or "normal", false
end

-- THE RELEASE IS CONFIRMED ON THE GAME'S LINE (fifth review of v4.7.706). "You will now cure using the <set> set."
-- answers every switch (trigger 815; OURS: bash in the wade records of 2026-12-15/16, normal in
-- kb/raw/live/survey_silence_death_2026-12-03.txt:81, sentinel and normal in
-- kb/raw/logs/2026-08-19_leviticus_blademaster-vs-sentinel_loss_Sentinel.txt:1108 and :1395). No refusal line is known
-- (UNVERIFIED). So: no answer naming the set in ataxia_BASH_SWITCH_WAIT s, one more send; silence again, the set is
-- UNKNOWN (bashcuring.setUnknown), never "still bash": a missed line must not keep the six down in a PvP fight. Unknown
-- reads as not in force (deffing/008 ataxia_pveListOn: the whole list, the keepers raise). The next 815 line, or the
-- next safe arm (ataxia_bashProfileOn), settles it.
ataxia_BASH_SWITCH_WAIT = 3

local function watchSwitch(w)
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaTemp.bashSwitchTimer then pcall(killTimer, ataxiaTemp.bashSwitchTimer) end
  ataxiaTemp.bashSwitch = w
  ataxiaTemp.bashSwitchTimer = tempTimer(ataxia_BASH_SWITCH_WAIT, function()
    ataxiaTemp.bashSwitchTimer = nil
    ataxia_bashSwitchSilent()
  end)
end

-- Trigger 815: "You will now cure using the <name> set." Any such line settles an unknown set. True when it answers
-- the release we wait for.
function ataxia_bashSwitchSeen(name)
  ataxiaTemp = ataxiaTemp or {}
  local s = ataxia_bashCuringSettings()
  if s.setUnknown then
    s.setUnknown = nil
    local onBash = tostring(name or ""):lower() == tostring(s.setname):lower()
    s.active, s.away = onBash, nil
    if classDetect and classDetect.state and not onBash then classDetect.state.currentCuringset = tostring(name):lower() end
    if ataxia_decision then ataxia_decision("curing", "settle " .. tostring(name), "the game names the set in force") end
  end
  local w = ataxiaTemp.bashSwitch
  if not w or tostring(name or ""):lower() ~= tostring(w.to):lower() then return false end
  if ataxiaTemp.bashSwitchTimer then pcall(killTimer, ataxiaTemp.bashSwitchTimer) end
  ataxiaTemp.bashSwitch, ataxiaTemp.bashSwitchTimer = nil, nil
  return true
end

function ataxia_bashSwitchSilent()
  ataxiaTemp = ataxiaTemp or {}
  local w = ataxiaTemp.bashSwitch
  if not w then return false end
  if (w.tries or 1) < 2 then
    w.tries = (w.tries or 1) + 1
    if ataxia_expectSwitch then ataxia_expectSwitch(w.to) end
    send("curingset switch " .. w.to, false)
    watchSwitch(w)
    return "retry"
  end
  ataxiaTemp.bashSwitch = nil
  local s = ataxia_bashCuringSettings()
  s.active, s.away, s.setUnknown = false, nil, true
  local why = "the game did not answer `curingset switch " .. w.to .. "` twice: the curing set is unknown, so every "
    .. "defence is kept until a switch line or the next safe arm"
  if ataxiaEcho then ataxiaEcho("<red>Curing set switch not confirmed<reset> -- " .. why .. ".") end
  if ataxia_decision then ataxia_decision("curing", "hold", why) end
  return "unknown"
end

function ataxia_bashProfileOff(why, who, cls)
  local s = ataxia_bashCuringSettings()
  if not s.active then return end
  s.active = false
  if ataxiaTemp then ataxiaTemp.bashMig = nil; ataxiaTemp.bashMigTok = (ataxiaTemp.bashMigTok or 0) + 1 end -- answers from now on come from the set we return to
  local away = s.away
  s.away = nil
  -- Our swaps go back first, in the same send, while the bash set is still the one they land in.
  local back = (not away) and ataxia_bashSetRestoreCmd() or nil -- after a class switch they went back then (002)
  -- Review H2 (2026-12-15): the game's answers to `back` come after the switch, from the set we return to; on a class set
  -- 002 ataxia_prioTuned would take them for that set's own values. The quiet window keeps them out of its baseline.
  if back and ataxiaPrioSets then
    ataxiaPrioSets.quietUntil = math.max(tonumber(ataxiaPrioSets.quietUntil) or 0, getEpoch() + 3)
  end
  local to, forAttacker = releaseTo(s, why, who, cls)
  local fromSet = classDetect and classDetect.state and classDetect.state.currentCuringset
  if ataxia_expectSwitch then ataxia_expectSwitch(to) end
  send((back and (back .. ";") or "") .. "curingset switch " .. to)
  watchSwitch({ to = to, tries = 1, from = fromSet })
  -- The cache of priorities names the set of before the hunt. Another set (the attacker's) must be read: marked
  -- unknown, ataxia_prioBashReleased resets the cache, names the set for classDetect and reads it.
  if forAttacker and ataxiaPrioSets and classDetect and classDetect.state and classDetect.state.currentCuringset ~= to then
    ataxiaPrioSets.unknown = true
  end
  -- A login during the hunt left the set unknown, and this send names it.
  if ataxia_prioBashReleased then ataxia_prioBashReleased(to) end
  if classDetect and classDetect.state then classDetect.state.currentCuringset = to end
  -- v4.7.520: `normal` still held a Serpent defence list after a Blademaster wade, and SSC sent
  -- lipread, weaving and scales on every prompt. The set we return to gets our list, written as
  -- for a stopped basher: "mnemosyne left" can release the profile while the basher still runs.
  if ataxia_reapplyDefencePriorities then ataxia_reapplyDefencePriorities(false) end
  if ataxiaEcho then
    ataxiaEcho("Curing -> <green>" .. to .. "<reset> (" .. (forAttacker and "the attacker's class set" or "PvP priorities restored") .. ").")
  end
  if ataxia_decision then
    ataxia_decision("curing", "release " .. to, forAttacker and ("a player attacks us: " .. (to == "normal"
      and "normal (no class known, two attackers, or no such set)" or "his class set") .. ", with the whole defence list")
      or ("the hunt is over" .. (why and (" (" .. tostring(why) .. ")") or "")))
  end
end

-- INSIDE THE TOWER THE PROFILE IS HELD FOR THE WHOLE WADE, not for as long as the basher
-- happens to be enabled.
--
-- "basher disabled" is a poor proxy for "the fight is over" in Mnemosyne. It fires from at
-- least three places mid-wade, all of them while we are still standing in a hostile ripple:
--   * DEATH -- ataxiaBasher_onDeath (genrunning/001:162) raises it, and the tower death trigger
--     drives _exploreStop which raises it AGAIN. Neither clears inMnemosyne. The 2026-07-31
--     death log shows exactly this: `DEATH DETECTED! Basher disabled` with the wade still live.
--   * the explorer stopping (`mnem explore off`, patrol cap, a stall) -- we are still inside.
--   * an areaoff / manual toggle between ripples.
-- Flipping back to the PvP table at any of those moments is the worst possible timing: it is
-- precisely when we are about to re-engage at low HP with limbs broken.
--
-- So the tower owns the profile: it arms on entry (whatever the basher is doing) and releases
-- only on the confirmed exit -- the game's own line on WADE LEAVE, SURVEY naming a real place, the
-- SURVEY timeout, or the wade's own run-end. All four funnel through ataxiaBasher_mnemLeft, which raises "mnemosyne left".
--
-- Deliberately a separate handler rather than a check inside ataxia_bashProfileOff: an explicit
-- `aconfig bashcuring off` and the ataxia_sendDefaultPrios bail-out must still work in the
-- tower. Only the EVENT is suppressed, never the function.
function ataxia_bashProfileOnBasherDisabled()
  if ataxiaBasher and ataxiaBasher.inMnemosyne then
    local s = ataxia_bashCuringSettings()
    if s.active and ataxiaEcho then
      ataxiaEcho("Still in Mnemosyne -- <green>holding the bash curing set<reset> through the basher stop.")
    end
    return
  end
  ataxia_bashProfileOff()
end

function ataxia_bashProfileStatus()
  local s = ataxia_bashCuringSettings()
  if not ataxiaEcho then return end
  ataxiaEcho("Bash curing profile:")
  cecho("\n  <NavajoWhite>set name:   <white>" .. s.setname)
  cecho("\n  <NavajoWhite>installed:  " .. (s.installed and "<green>yes" or "<red>no  <DimGrey>(run: aconfig bashcuring install)"))
  cecho("\n  <NavajoWhite>auto-swap:  " .. (s.enabled and "<green>on" or "<red>off"))
  cecho("\n  <NavajoWhite>active now: " .. (s.active and "<green>yes" or "<DimGrey>no"))
  cecho("\n  <NavajoWhite>restore to: <white>" .. tostring(s.restoreTo))
  -- "installed" only ever meant "we ran the installer", which was true even when every
  -- command in it failed. Show what the GAME says instead.
  local has = ataxia_curingsetHas and ataxia_curingsetHas(s.setname)
  if has == nil then
    cecho("\n  <NavajoWhite>exists:     <DimGrey>unknown <DimGrey>(run: curingsets)")
  else
    cecho("\n  <NavajoWhite>exists:     " .. (has and "<green>yes" or "<red>NO -- the profile cannot switch to it"))
  end
  local free = ataxia_curingsetFree and ataxia_curingsetFree()
  if free ~= nil then
    cecho("\n  <NavajoWhite>free slots: " .. (free > 0 and ("<green>" .. free) or "<red>0 (full)"))
  end
  cecho("\n")
end

function ataxia_bashProfileShow()
  local deltas = ataxia_bashCuringPrios()
  local defaults = ataxia_defaultCuringPrios and ataxia_defaultCuringPrios() or {}
  local rows = {}
  for aff, val in pairs(deltas) do rows[#rows + 1] = {aff = aff, bash = val, pvp = defaults[aff]} end
  table.sort(rows, function(a, b)
    if a.bash ~= b.bash then return a.bash < b.bash end
    return a.aff < b.aff
  end)
  if not ataxiaEcho then return end
  ataxiaEcho("Bash curing deltas (" .. #rows .. " afflictions) -- <DimGrey>pvp <white>-> <green>bash<reset>:")
  for _, r in ipairs(rows) do
    cecho("\n  <NavajoWhite>" .. r.aff .. string.rep(" ", math.max(1, 22 - #r.aff)) ..
      "<DimGrey>" .. tostring(r.pvp) .. " <white>-> " ..
      (r.bash >= ataxiaBashProfile.PARKED and "<red>" or "<green>") .. r.bash)
  end
  cecho("\n")
end

function ataxia_bashProfileToggle(onoff)
  local s = ataxia_bashCuringSettings()
  s.enabled = (onoff == "on")
  if not s.enabled and s.active then ataxia_bashProfileOff() end
  if ataxiaEcho then
    ataxiaEcho("Bash curing auto-switching " .. (s.enabled and "<green>ON" or "<red>OFF") .. "<reset>.")
  end
  if ataxia_saveSettings then ataxia_saveSettings() end
end

-- Registered at FILE LOAD with kill-before-register: a SYSUPDATE reload does not
-- re-run levilogin(), and a stacked handler would send the switch twice.
local function _reg(event, fnName)
  if ataxiaBashProfile[event] then pcall(killAnonymousEventHandler, ataxiaBashProfile[event]) end
  ataxiaBashProfile[event] = registerAnonymousEventHandler(event, fnName)
end
_reg("basher enabled", "ataxia_bashProfileOn")
_reg("basher disabled", "ataxia_bashProfileOnBasherDisabled")
-- Mnemosyne brackets the profile independently of the basher (see the handler above).
-- "mnemosyne entered" is raised by ataxiaBasher_mnemHere off any of its four truth sources
-- (wade start, wade status, boon screen, SURVEY), so it also self-heals a reconnect mid-climb;
-- "mnemosyne left" by ataxiaBasher_mnemLeft off all four exits. Both are telemetry-
-- independent -- they ride ataxiaBasher.inMnemosyne, never M.run.active, which is permanently
-- false when REST reporting is off.
_reg("mnemosyne entered", "ataxia_bashProfileOn")
-- Every wade-progress line: the safe moment to arm again after a fight (see ARMING above).
_reg("mnemosyne confirmed", "ataxia_bashProfileOn")
_reg("mnemosyne left", "ataxia_bashProfileOff")
