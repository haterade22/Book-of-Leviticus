--[[mudlet
type: script
name: Affix Registry
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    ============================================================================
    THE AFFIX REGISTRY  (v4.7.511)
    ============================================================================

    User, 2026-11-21, with Ricketts, Splinterbark and Suffering of Abbadon on the wade status:
    "What happened to us planning for the ongoing effects (affixes?) of the wading?"

    There was no plan. Since v4.7.288 an affix got code only after it hurt us, one trigger at a
    time, and nothing said which affixes of THIS run had a response and which had none. Worse,
    the run's affix list (`M.history.affixes`) was written only with telemetry on
    (`onEffectsHeader` returned on `not M._inRun()`), so `M.hasAffix` was always false for a
    player without a tracker token -- the Prey and Sanguine Restoration checks never ran.

    This file holds:
      * `ataxiaTemp.mnemAffixes` -- this RIPPLE's affixes, { [name] = description }, written from
        the "Ongoing effects:" block with telemetry on or off. Each ripple has its own (how many: M.affixCountAt), so
        `M.affixesOver` (004) clears them when the ripple number changes, and at run start and run end
        (until v4.7.597 only the run cleared them: an old Prey refused every retreat of the wade).
      * `M.AFFIX_REGISTRY` -- one row per affix: what our code does about it (`does`), and the
        flags other code reads (`spawnsOnKill`, `spawnName`). A row's text is a claim about OUR code, so each
        names the file that does it.
      * `M.onAffixesSeen(list)` -- records the ripple's affixes and says ONE line per affix and run:
        what we do about it, or "no response" with the game's sentence. An affix with no row is
        visible the first ripple it appears, not after the death it causes.
      * `M.runHasAffix(name)` -- exact name, this ripple, telemetry-independent.
      * `M._spawnHold()` -- the explorer's post-clear hold for the spawn-on-kill affixes.
      * `M.spawnHere()` / `M.spawnAffixOf(name)` -- the spawn of a row with `spawnName` in this room, which
        the basher's target choice (genrunning/002 search_targets) attacks before a normal denizen.
      * `M.runAffixPermanentAffs()` -- "permanent <affliction>" in this ripple's affix sentences
        (Tenderised Flesh, Outcast), and the `wholeRipple` rows, read by `M.runPermanentAffs` (004).
]]--

ataxia = ataxia or {}
ataxia.mnemosyne = ataxia.mnemosyne or {}
local M = ataxia.mnemosyne

-- THE EFFECTS PANEL'S WORDS (the maintainer, 2026-12-15: "I want to make this more concise and bottom line up front"). { what it does to us,
-- what LEVI does about it }, each at most 34 characters: what hurts comes first, and no game sentence. An effect with no row here shows the
-- game's own sentence (Season 3 will bring new ones). A damage cut has no row: the panel works out our loss from the mix of our damage.
-- The second text is a claim about OUR code, as `does` is: change both.
M.AFFIX_BRIEF = {
  ["Agoraphobic"] = { "lightning can strike when hit" },
  ["Airborne"] = { "denizens can fly", "we stay on the ground" },
  ["Alchemical"] = { "hits temper your humours" },
  ["Apathetic"] = { "no rage attacks, crit damage -33%" },     -- Season 3 (OURS, 2026-12-21); it was "damage dealt by 20%"
  ["Blazing"] = { "fire burns you every 5 s", "we may still fly up to heal" },
  ["Bravado"] = { "reckless, shields are useless", "hit and run from 2 denizens" },     -- ripples 65+ (Season 3)
  ["Claustrophobic"] = { "hits can give a concussion" },
  ["Crushing"] = { "hits cause fractures, 4 s apart" },     -- an internal cooldown of 4 s (Season 3, classleads 179 #23, BASE)
  ["Deathbound"] = { "a kill can call assassins", "we kill them first" },
  ["Deathmarked"] = { "a kill can call an assassin", "we kill it first" },
  ["Deluge"] = { "underwater, no flying", "we escape on foot" },
  ["Dreambound"] = { "a kill can call a nightmare", "we kill it first" },
  ["Dreamcursed"] = { "a kill can call a nightmare", "we kill it first" },
  ["Endless Wrath"] = { "hurt denizens enrage" },
  ["Famine"] = { "healing -20%, hunger", "we eat on kills" },
  ["Feeble Spirit"] = { "diminished, physical damage +40%" },     -- the game's sentence (OURS, 2026-12-21, ripple 51)
  ["Haemophiliac"] = { "each kill makes you bleed", "we clot, go on at 90% health" },
  ["Heretical"] = { "a priest kills us under half mana", "we kill him first, keep mana up" },
  ["Iconoclast"] = { "a priest kills us under half mana", "we kill him first, keep mana up" },     -- ripple 100+
  ["Iceblood"] = { "hits freeze you" },
  ["Impasse"] = { "denizens block the exits" },
  ["Khentimen's Enmity"] = { "hits add plagues" },
  ["Last Word"] = { "denizens explode on death", "we go on at 90% health" },
  ["Meldscorned"] = { "hits add shadow afflictions" },
  ["Mindworm"] = { "hits add mental afflictions" },
  ["Mysterious"] = { "denizens all look alike" },
  ["Necromantic"] = { "the dead can rise again", "we look for them" },
  ["Outcast"] = { "disloyalty that stays" },
  ["Prey"] = { "denizens chase if you flee", "no retreat without Roll Hide" },
  ["Ricketts"] = { "attacking breaks 1 limb", "curing mends it" },     -- 1 limb a time, was 2 (Season 3, classleads 179 #24, BASE)
  ["Rimewrought"] = { "tattoos are dead", "tree curing is off" },
  ["Sanctioned Wade"] = { "font weaken every 30 s" },
  ["Sanguine Restoration"] = { "blood pools heal denizens" },
  ["Splinterbark"] = { "the tree tattoo hurts you", "tree curing is off" },     -- REMOVED in Season 3 (classleads 179 #18); the row reads Season 2 logs
  ["Suffering of Abbadon"] = { "a kill can wall or grab you", "we go on at 90% health" },
  ["Tenderised Flesh"] = { "every salve costs 5.6% health", "burning is left on (a 10 s tick)" },
  ["Terraforming"] = { "random environments" },
  ["Thunderous"] = { "a kill can call a Stormshaper", "we kill it first" },
  ["Torrential"] = { "underwater, hits stop breathing" },
  ["Tundral"] = { "ice: walking can slip", "we tumble, no icewalls" },
  -- Season 3 (classleads 179 #20, BASE): no longer lowers poison resistance; it widens the pool of afflictions that loki procs give.
  ["Venomous"] = { "hits add more kinds of venom" },
  ["Volcanic"] = { "fire burns every 5 s, falls hurt" },     -- Season 3, ripples 50+ (OURS, 2026-12-22)
  -- Season 3 (classleads 179 #25-26, BASE): ripples 80+; mobs crit for at most double damage and our resistance to damage is -25%
  -- (it was a permanent sensitivity). The name is NOT "Prey" (trackers, `M.AFFIX_REGISTRY.Prey`).
  ["Prey on the Weak"] = { "crits up to 2x, our resist -25%" },
}

-- ---------------------------------------------------------------------------
-- The registry. `does` = what our code does about the affix, with the file that does it.
-- Keep a row honest: if a handler is removed, remove or change its row.
-- `wholeRipple` (2026-12-21) = { aff, says }: an affliction that the affix keeps on us from GO! to the end of the ripple, in words that
-- M._permanentAffsFrom (004) does not read. It counts only for THIS affix name and only while the affix's own sentence holds `says`
-- (lower case), so no other affix and no boon can match, and a new text of the game falls back to the old wait. Evidence, OURS (the
-- raw wade record of 2026-12-21): each came once, with GO!, and left once, with the last kill of the ripple.
--   Apathetic      indifference  372 s (ripple 50): DIAGNOSE showed it 23 times, 3 TREE and 3 FOCUS did not take it, and the server's curing
--                                sent no cuprum for it; in the same wade (ripple 36, no Apathetic) it did, and the cuprum cured it.
--   Rimewrought    icefisted     580 s (ripple 52); AFFLICTION SHOW: 15 seconds, "Cure(s): Time".
--   Feeble Spirit  diminished     92 s (ripple 51): "You are permanently diminished ..."; `diminished` is in no list of 004.
-- This changes no priority of the server's curing: hypochondria, shadowmadness and depression are cured, and waited for, as before.
-- ---------------------------------------------------------------------------
M.AFFIX_REGISTRY = {
  -- REMOVED from the game in Season 3 (classleads 179 (2026-12-19) #18, BASE). The row, trigger 017 and 004 onSplinterbarkSeen stay on purpose:
  -- Season 2 logs and `M.history` name it, the handler fires only on the old status line (so it is idle now), and the tree guard it
  -- sets (`M._treeCuringOff`) is shared with Rimewrought. Nothing here adds a Splinterbark response for a new run.
  ["Splinterbark"] = { removedSeason = 3, does = "curing tree off for the ripple (004 onSplinterbarkSeen, trigger 017); removed from the game in Season 3, kept for old logs" },
  ["Rimewrought"] = { wholeRipple = { aff = "icefisted", says = "perpetual ice" },
    does = "tattoos treated as dead, tree curing and tattoo keep-up off (004, trigger 096); icefisted stays all ripple, so no recovery waits for it" },
  ["Apathetic"] = { wholeRipple = { aff = "indifference", says = "plagued with indifference" },
    does = "indifference stays all ripple, so it is not counted for cures and no recovery waits for it (017 wholeRipple)" },
  ["Famine"] = { does = "food top-up on a kill: a corpse while Obligate Carnivore is held, never the horn; carried food, then the horn, without the boon (022 ataxia_hornSatiate, throttled); and a STAT hunger check every 40 s of damage taken in the tower (022 ataxia_famineHungerCheck, via basher/018); the sip clocks of the hit and run and the kite wait 1.25 x (022 ataxia_famineHealStretch); sips and potash count 0.8 (basher/018) (004 onFamineSeen, trigger 097)" },
  ["Haemophiliac"] = { does = "explorer waits for the bleed to clot, 90% HP and 95% mana after a room (008, trigger 029)" },
  ["Last Word"] = { does = "explorer waits for 90% HP after a room (008, triggers 056, 117); escape lines keep one explosion in reserve at 2+ denizens (009, trigger 118)" },
  ["Bravado"] = { since = 65, does = "shields and barriers counted as useless; hit-and-run at 2 denizens (004, trigger 059)" },
  ["Deluge"] = { does = "no flying: the escape ladder stays on the ground (004, trigger 037; 009 S._canFly)" },
  ["Torrential"] = { does = "no flying (rooms are underwater): the escape ladder stays on the ground (009 S._canFly; the refusal line \"You cannot fly while under water.\", trigger 153, sets the Deluge flag as a backstop)" },
  ["Airborne"] = { does = "no flying: every denizen can follow; kite and escape use ground routes (009 S._canFly)" },
  ["Tundral"] = { does = "every room is icy: no icewall, and each tactical move tumbles from the first one (009 S._icyHere)" },
  ["Prey"] = { does = "no ground retreat unless Roll Hide, Terror of the Skies or Maklak's Promise cancels it (009 S._retreatBlock)" },
  ["Sanguine Restoration"] = { does = "Monk battlerage uses Inhibit to stop the pool heal (basher/001); other classes: none" },
  ["Necromantic"] = { does = "a rising thrall makes the explorer re-read the room (trigger 060)" },
  -- "All <type> damage you deal is reduced by N%": trigger 053 records the cut (M.damageNulled).
  ["Fireproof"] = { does = "damage cut recorded (trigger 053)" },
  ["Iceproof"] = { does = "damage cut recorded (trigger 053)" },
  ["Grounded"] = { does = "damage cut recorded (trigger 053)" },
  ["Snakeblood"] = { does = "damage cut recorded (trigger 053)" },
  ["Expansive Lungs"] = { does = "damage cut recorded (trigger 053)" },
  ["Blank Mind"] = { does = "damage cut recorded (trigger 053)" },
  ["Null Magic"] = { does = "damage cut recorded (trigger 053)" },
  ["Steel Skin"] = { does = "damage cut recorded (trigger 053)" },
  -- Ricketts: the live buffer of 2026-11-23 (Monk, kb/raw/live/2026-11-23_ricketts-arm-breaks.txt)
  -- shows both arms break, the swing refused ("You cannot do that because both of your arms must
  -- be whole and unbound."), trigger 344 saying so, and a kick-and-uppercut round 0.4 s later
  -- with one arm still broken. So the existing arm handling is the response. Which event makes
  -- the break (our attack or theirs) is not clear from that log.
  -- Season 3 (classleads 179 #24, BASE): one limb a proc, not two. Successive procs can still leave both arms broken, so the handler stays.
  ["Ricketts"] = { does = "SSC mends the breaks; a refused swing with both arms broken is handled (trigger 344)" },
  -- Season 3 (classleads 179 #14-16, #25-26, 2026-12-19, BASE): the post names these and the ripple they start at, nothing else about the
  -- effect. `since` is the ripple floor; `effect` is not a response of ours (it is not `does`). Where it says so, no game line is captured: capture
  -- the WADE STATUS sentence and its proc lines (docs/live-checks.md), then write the row.
  -- Volcanic: "All rooms are on fire and falling prone will deal damage to you." (OURS, 2026-12-22, ripples 54 and 63): the line and the 5 s of Blazing,
  -- about 6% of our live maximum health a tick (72 ticks). What a fall costs is not measured, so nothing here acts on it.
  ["Blazing"] = { does = "the fire does not stop the low-health hover, but no fly-kite starts over it (009 S._canHover, S._overFire); its fire tick counts when we judge the way back into a room we fled, and a tumble that we take back (009 S._infernoTick)" },
  ["Volcanic"] = { since = 50, does = "its fire tick counts when we judge the way back into a room we fled, and a tumble that we take back (009 S._infernoTick); a fall is not priced" },
  ["Feeble Spirit"] = { since = 50, wholeRipple = { aff = "diminished", says = "permanently diminished" },
    does = "its 40% is in the damage that we expect of a room (basher/020, 021); diminished stays all ripple, so it is not counted for cures and no recovery waits for it (017 wholeRipple)" },
  ["Suppression"] = { since = 80, effect = "unknown (classleads 179; capture the game's line)" },
  -- The game writes the name in two ways (kb/raw/announcements/old_changes_2026.txt:743 and :937, BASE), and we have not met it: a row for each.
  ["Exsanguinate"] = { since = 150, effect = "makes us bleed up to a part of our maximum health; clot costs no willpower (Changes 408; capture the game's line)" },
  ["Exsanguinated"] = { since = 150, effect = "makes us bleed up to a part of our maximum health; clot costs no willpower (Changes 408; capture the game's line)" },
  -- Not "Prey" (trackers): before Season 3 (kb/raw/announcements/old_changes_2026.txt:845): crits AND a permanent sensitivity, ripples 100+. Season 3: 80+, crits for
  -- up to double damage, our damage resistance -25%, no permanent sensitivity (classleads 179 #25-26). Its critical hits are in no number of ours: how often they come is not known.
  ["Prey on the Weak"] = { since = 80, does = "a quarter more damage of every resisted type is in the damage that we expect of a room (basher/020, 021); its critical hits are not", effect = "mobs crit for up to double damage; our resistance to damage -25% (classleads 179; the game's line is not captured)" },
  -- Permanent afflictions from the affix sentence: not counted for the class cure, the blackout
  -- tree or the recovery wait (004 M.runPermanentAffs, v4.7.511).
  ["Tenderised Flesh"] = { does = "permanent tenderskin and sensitivity not counted for cures (004 runPermanentAffs); every salve costs about 5.6% of our health, so burning is left on until its ticks cost more than one salve, and never cured below the escape line (024_Tender_Salve)" },
  ["Outcast"] = { does = "permanent disloyalty not counted for cures (004 runPermanentAffs)" },
  -- A kill can bring a new enemy. The explorer waits for 90% HP after a room (M._spawnHold), so
  -- the spawn, or the next room, does not meet a half-spent health pool.
  -- `spawnName` (2026-12-11): the spawn's room name, part of the lower-case name. While one is in the room the
  -- basher attacks it before any normal denizen (M.spawnHere, genrunning/002 search_targets), explorer on or off:
  -- each normal kill can make another. Dreambound's spawn is "a manifested nightmare" (OURS, CONFIRMED: "A twisted
  -- nightmare forms in the wake of fresh death" after 6 of 6 normal kills and 0 of 8 nightmare kills, death record
  -- 2026-12-11_144044). Dreamcursed's "nightmarish spirits" are taken to be the same denizen (INFERRED: the same
  -- words as Dreambound's sentence, kb/raw/live/2026-11-23_mnemosyne-affix-library.txt:16-17).
  -- The three others (v4.7.846): each of their 66 spawns came within 4 s of a normal kill, none after a spawn's (OURS, raw records of 2026-12-21
  -- to -23: 35 assassins, 26 priests, 5 Stormshapers in 152 normal kills). Deathbound: INFERRED, its sentence names the assassins of Deathmarked
  -- (the same file, :13-14). "elite" keeps a normal Quisalis assassin out. Thunderous starts at ripple 70 (old_classleads_2026.txt:243).
  ["Dreambound"] = { spawnsOnKill = true, spawnName = "manifested nightmare",
    does = "a manifested nightmare is attacked before normal denizens (017 M.spawnHere); explorer waits for 90% HP after a room (017 M._spawnHold)" },
  ["Dreamcursed"] = { spawnsOnKill = true, spawnName = "manifested nightmare",
    does = "a manifested nightmare is attacked before normal denizens (017 M.spawnHere); explorer waits for 90% HP after a room (017 M._spawnHold)" },
  ["Deathmarked"] = { spawnsOnKill = true, spawnName = "elite quisalis assassin",
    does = "an elite Quisalis assassin is attacked before normal denizens (017 M.spawnHere); explorer waits for 90% HP after a room (017 M._spawnHold)" },
  ["Deathbound"] = { spawnsOnKill = true, spawnName = "elite quisalis assassin",
    does = "an elite Quisalis assassin is attacked before normal denizens (017 M.spawnHere); explorer waits for 90% HP after a room (017 M._spawnHold)" },
  -- Under half mana his blow kills at any health (OURS, two deaths of 2026-12-24): 032_Priest_Mana. Iconoclast replaces Heretical at ripple 100
  -- (old_changes_2026.txt:729, :745 "the priests being spawned"); its sentence is not captured.
  ["Heretical"] = { spawnsOnKill = true, spawnName = "corrupted priest",
    does = "a corrupted priest is attacked before normal denizens (017 M.spawnHere); mana is kept over half, under it he kills at once (032); explorer waits for 90% HP and 60% mana after a room (017 M._spawnHold)" },
  ["Iconoclast"] = { since = 100, spawnsOnKill = true, spawnName = "corrupted priest",
    does = "a corrupted priest is attacked before normal denizens (017 M.spawnHere); mana is kept over half, under it he kills at once (032); explorer waits for 90% HP and 60% mana after a room (017 M._spawnHold)" },
  ["Thunderous"] = { since = 70, spawnsOnKill = true, spawnName = "armoured stormshaper",
    does = "an armoured Stormshaper is attacked before normal denizens (017 M.spawnHere); explorer waits for 90% HP after a room (017 M._spawnHold)" },
  -- A thornwall stops no move and cuts for about 5% of our health; gravehands stop a move at about 4 of 10
  -- tries and take 1.0s of balance, and the same step goes out again (trigger 125, 008 M.onGraveGrab,
  -- v4.7.593; kb/mechanics/mnemosyne-affixes.md).
  ["Suffering of Abbadon"] = { spawnsOnKill = true, does = "explorer waits for 90% HP after a room (017 M._spawnHold); a move that gravehands stop goes out again at once" },
}

local SPAWN_HOLD_HP = 90 -- the Last Word / Haemophiliac figure (user, 2026-08-02)

local function inTower()
  return ataxiaBasher ~= nil and ataxiaBasher.inMnemosyne == true
end

local function runSet()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.mnemAffixes = ataxiaTemp.mnemAffixes or {}
  return ataxiaTemp.mnemAffixes
end

-- A new ripple, run start and the confirmed run end (M.affixesOver, 004). A resume clears too: the next WADE
-- STATUS re-reads them. `runOver` also forgets which affixes were announced (one line for each in a run).
function M.affixReset(runOver)
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.mnemAffixes, ataxiaTemp.mnemAffixCountSaid = {}, nil
  if runOver or not ataxiaTemp.mnemAffixSaid then ataxiaTemp.mnemAffixSaid = {} end
  ataxiaTemp.mnemAffixGen = (tonumber(ataxiaTemp.mnemAffixGen) or 0) + 1
  if M.explore then M.explore._spawnWait = nil end
end

-- How many affixes a ripple has: 1 from ripple 5, 2 from 10, 3 from 15 (HELP 14.12; OURS: all 753 ripples with a written list, to ripple 76), 4 from 100,
-- 5 from 200, 6 from 300 (BASE, Changes 398, 409 and 434: we have not been there).
function M.affixCountAt(ripple)
  local r, n = tonumber(ripple) or 0, 0
  for _, from in ipairs({ 5, 10, 15, 100, 200, 300 }) do if r >= from then n = n + 1 end end
  return n
end

-- list: { { name, description }, ... } from the "Ongoing effects:" block.
function M.onAffixesSeen(list)
  if type(list) ~= "table" then return end
  local set = runSet()
  -- Another count than the ripple has: a row was missed (its handling is off), or the rule is wrong. Said once in a ripple.
  local ripple = tonumber((M.map and M.map._ripple) or (M.run and M.run.ripple))
  if ripple and #list > 0 and #list ~= M.affixCountAt(ripple) and ataxiaTemp.mnemAffixCountSaid ~= ripple then
    ataxiaTemp.mnemAffixCountSaid = ripple
    if not (M._quiet and M._quiet()) and M.echo then
      M.echo("<yellow>WADE STATUS shows " .. #list .. " ongoing effect(s), and ripple " .. ripple .. " should have " .. M.affixCountAt(ripple)
        .. ": one was missed, or the game changed the rule.")
    end
  end
  for _, a in ipairs(list) do
    local name = type(a) == "table" and a.name
    if type(name) == "string" and name ~= "" and set[name] == nil then
      set[name] = a.description or ""
      ataxiaTemp.mnemAffixGen = (tonumber(ataxiaTemp.mnemAffixGen) or 0) + 1
      ataxiaTemp.mnemAffixSaid = ataxiaTemp.mnemAffixSaid or {}
      if not ataxiaTemp.mnemAffixSaid[name] and not (M._quiet and M._quiet()) and M.echo then
        ataxiaTemp.mnemAffixSaid[name] = true
        local row = M.AFFIX_REGISTRY[name]
        if row and row.does then
          M.echo("Affix <cyan>" .. name .. "<reset>: " .. row.does)
        else
          M.echo("Affix <cyan>" .. name .. "<reset>: <red>no response in our code<reset> -- "
            .. ((a.description and a.description ~= "") and a.description or "(no description)")
            .. ((row and row.effect) and (" [" .. row.effect .. "]") or ""))
        end
      end
    end
  end
  if M.bonuses and M.bonuses.refresh then pcall(M.bonuses.refresh) end -- its first section is this list
end

-- Is `name` (exact, any case) one of this RIPPLE's affixes? Only the set: the history holds every affix of the
-- run and no ripple number. After a restart of Mudlet the set is empty until the next WADE STATUS, and "not
-- known" is the better answer there: an affix of an old ripple is wrong in most ripples.
function M.runHasAffix(name)
  if type(name) ~= "string" or name == "" then return false end
  local want = name:lower()
  for n in pairs(runSet()) do
    if n:lower() == want then return true end
  end
  return false
end

-- The spawn-on-kill affix of this ripple, or nil.
function M.runSpawnAffix()
  for n in pairs(runSet()) do
    local row = M.AFFIX_REGISTRY[n]
    if row and row.spawnsOnKill then return n end
  end
  return nil
end

-- THE SPAWN FIRST (2026-12-11). Is `name` the spawn of one of this ripple's affixes? Returns the affix, or nil.
function M.spawnAffixOf(name)
  if type(name) ~= "string" or name == "" or not inTower() then return nil end
  local low = name:lower()
  local affixes = {}
  for n in pairs(runSet()) do affixes[#affixes + 1] = n end
  table.sort(affixes)
  for _, n in ipairs(affixes) do
    local row = M.AFFIX_REGISTRY[n]
    if row and row.spawnName and low:find(row.spawnName, 1, true) then return n end
  end
  return nil
end

-- Can the kill of this denizen call an enemy that no line of ours counts (S._hitRunSlain, 009)? The affix, or nil. About 4 normal kills in 10 do, the kill of a
-- spawn never did (0 of 102; kb/mechanics/mnemosyne-affixes.md). The nightmare is not one of them: S.onSpawnFormed counts it.
-- Suffering of Abbadon calls no denizen (no spawnName). Affixes not read yet, after a restart of Mudlet in a ripple that has some: it may be one of them.
function M.killCallsUncounted(name)
  if not inTower() or M.spawnAffixOf(name) then return nil end
  local first
  if next(runSet()) == nil and M.affixCountAt((M.run and tonumber(M.run.ripple)) or 0) > 0 then return "an affix not read yet" end
  for n in pairs(runSet()) do
    local row = M.AFFIX_REGISTRY[n]
    if row and row.spawnsOnKill and row.spawnName and row.spawnName ~= "manifested nightmare" and (not first or n < first) then first = n end
  end
  return first
end

-- The spawn in this room that the basher attacks before a normal denizen: id, name, affix; or nil. The lowest id
-- when there are two (pairs() has no order; the older spawn). Our own denizens never count. Fourth: all of them by id, as
-- candidates for basher/023 ({ id, name, affix, rank }), which takes the most wounded one (genrunning/002 spawnFirst).
function M.spawnHere()
  if not inTower() then return nil end
  local dz = ataxia and ataxia.denizensHere
  if type(dz) ~= "table" then return nil end
  local all = {}
  for id, name in pairs(dz) do
    local affix, n = M.spawnAffixOf(name), tonumber(id)
    if affix and n and not (ataxiaBasher_isOwnDenizen and ataxiaBasher_isOwnDenizen(name)) then
      all[#all + 1] = { id = n, name = name, affix = affix, rank = affix .. "'s spawn" }
    end
  end
  if not all[1] then return nil end
  table.sort(all, function(a, b) return a.id < b.id end)
  return all[1].id, all[1].name, all[1].affix, all
end

-- TRUE while the explorer should wait after a cleared room: a spawn-on-kill affix is up and HP
-- is below SPAWN_HOLD_HP. Second return: the affix name, for the echo.
-- The health clause is the explorer's (008 M._hpHoldWaits): the hidden-health bar
-- (ataxia_hiddenHealBar, 018) and its time bound, so this hold cannot wait without end while our
-- health is hidden (2026-12-04 review). The explorer is the only caller and loads first; without it
-- (a unit test of this file alone) the bar alone applies.
function M._spawnHold()
  if not inTower() then return false end
  local name = M.runSpawnAffix()
  if not name then return false end
  if M._hpHoldWaits then
    if M._hpHoldWaits(SPAWN_HOLD_HP) then return true, name end
    if M.priest and M.priest.waits then -- a corrupted priest kills at once under half mana (032): third and fourth, our mana and the bar
      local waits, mana, bar = M.priest.waits()
      if waits then return true, name, mana, bar end
    end
    return false, name
  end
  local hp = ((ataxiaBasher_safeHpp and ataxiaBasher_safeHpp()) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hpp)) or 100 -- the estimate while health is hidden (basher/018)
  local need = (ataxia_hiddenHealBar and ataxia_hiddenHealBar(SPAWN_HOLD_HP)) or SPAWN_HOLD_HP
  return hp < need, name
end

-- { [affliction] = <affix> } for "permanent <affliction>" in this ripple's affix sentences, and for the `wholeRipple` rows.
function M.runAffixPermanentAffs()
  local out = {}
  if not M._permanentAffsFrom then return out end
  local names = {}
  for n in pairs(runSet()) do names[#names + 1] = n end
  table.sort(names)
  for _, n in ipairs(names) do
    local text = runSet()[n]
    for _, aff in ipairs(M._permanentAffsFrom(text)) do out[aff] = out[aff] or n end
    local w = M.AFFIX_REGISTRY[n] and M.AFFIX_REGISTRY[n].wholeRipple
    if w and type(text) == "string" and text:lower():find(w.says, 1, true) then out[w.aff] = out[w.aff] or n end
  end
  return out
end

-- `mnem affixes`: this ripple's affixes, each with our response or "no response".
function M.reportAffixRegistry()
  local set = runSet()
  local names = {}
  for n in pairs(set) do names[#names + 1] = n end
  table.sort(names)
  M.echo("<gold>This ripple's affixes (" .. #names .. "):")
  if #names == 0 then
    return cecho("\n  <grey>(none seen yet -- they are read from WADE STATUS after each GO!)")
  end
  for _, n in ipairs(names) do
    local row = M.AFFIX_REGISTRY[n]
    cecho("\n  <cyan>" .. n .. "<reset>: "
      .. ((row and row.does) and ("<green>" .. row.does) or "<red>no response in our code"))
    if set[n] ~= "" then cecho("\n      <grey>" .. set[n]) end
  end
end
