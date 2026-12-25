--[[mudlet
type: script
name: Bashing Functions
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Basher
- Bashing
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[mudlet
type: script
name: Bashing Functions
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Basher
- Bashing
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- unnamed > For Levi > Levi_062424 > leviticus > LeviAtaxia > Ataxia-DownloadThis > Basher > Bashing > Bashing Functions

-- Load-time (reload-safe) inits for combat globals that are otherwise created ONLY inside
-- levilogin() (login/001). A package reinstall/reload (e.g. SYSUPDATE) does NOT re-fire the
-- "logged in" event, so these stay nil, and always-live code -- prompt triggers, gmcp.Char.Vitals
-- handlers, the attack loop -- then indexes/arith them and crashes. Each is idempotent (`or`), so a
-- live value is preserved mid-session (cooldowns/counts not wiped) and only a genuine nil is
-- seeded. This file loads at package load, before any trigger fires. Same pattern as bashStats
-- (basher/003). Confirmed sinks:
--   battleRage_Timers.small/large/special  -- every battlerage rotation (crashed live, v4.7.87)
--   tBals.tree/plant/focus/timers          -- prompt @tarbals tag (012), focus-knock.
--                                             FULL shape required -- tBals.timers is indexed. (Note:
--                                             Magi's Bloodboil gate uses ataxiaTemp.usedTree, NOT tBals.)
--   shape (Earth Lord)                     -- 121_SHAPE_PLUS does `shape = shape + 1` unguarded
battleRage_Timers = battleRage_Timers or {}

-- ---------------------------------------------------------------------------
-- GEAR BATTLERAGE COOLDOWN REDUCTION (v4.7.229)
-- ---------------------------------------------------------------------------
-- User: "now I am wearing the actual gear for 40 BR at 23 percent damage bonus."
--
-- Every battlerage cooldown in this system is a hardcoded tempTimer at the ability's BASE
-- duration -- moulinet 17s, the large slot 24s, specials 32-46s, culling blade 24s, cyclone
-- 23s. Gear that reduces battlerage cooldowns does not change any of them, so at 40% we hold
-- moulinet for 17s when the game frees it at ~10.2s: seven seconds of dead air per cycle,
-- every cycle, for the entire run.
--
-- The game DOES tell us ("You can use Moulinet again.") but that line only clears the OWNED
-- rotations and culling blade -- the shared small/large/special timers have no name mapping,
-- so for Bard the line is parsed and then dropped. Scaling the timers fixes every ability at
-- once, including the ones whose ready line we cannot match.
--
-- Set from the gear audit: `bashset brcd 40`. Zero (the default) leaves every existing
-- duration exactly as it was, so this cannot change behaviour for anyone who has not measured
-- their own reduction.
--
-- CLAMPED to 90%: a mis-typed 400 would otherwise produce a negative delay, and tempTimer with
-- a negative delay is not a fast cooldown, it is an undefined one.
function ataxiaBasher_brCd(base)
  base = tonumber(base) or 0
  local pct = tonumber(ataxiaBasher and ataxiaBasher.brCooldownPct) or 0
  if pct <= 0 then return base end
  if pct > 90 then pct = 90 end
  local scaled = base * (1 - pct / 100)
  -- Never below a floor: the server is the real gate, and a client timer that expires long
  -- before the ability is usable just spams refusals.
  if scaled < 1 then scaled = 1 end
  return scaled
end
-- Arm a slot's cooldown timer (triggers 330-333). The old timer dies with its handle: left running, it clears the NEW
-- cooldown when it fires, and the game refuses the ability that the rotation then picks (2026-12-21, the Culling blade).
function ataxiaBasher_brArm(slot, seconds)
  if battleRage_Timers[slot] then pcall(killTimer, battleRage_Timers[slot]) end
  battleRage_Timers[slot] = tempTimer(seconds, function() battleRage_Timers[slot] = nil end)
end
tBals = tBals or {tree = true, focus = true, plant = true, salve = true, timers = {}, passive = true}
shape = shape or 0

-- One-release scrub of the transient keys that used to live on the SERIALIZED `ataxia`
-- table (v4.7.194). Both were set true on use and cleared only by a tempTimer, which does
-- not survive a relog or SYSUPDATE reload -- so a save taken mid-cooldown reloaded with the
-- emergency permanently suppressed. They are no longer read (see ataxiaBasher_assembleAttack,
-- which now uses ataxiaTemp.wandReflectAt / ataxiaTemp.maranAt timestamps); this clears the
-- stale values already sitting in people's save files so nothing inspects them and believes
-- the wand or the barrier is still on cooldown.
if ataxia then
  ataxia.wandReflectionActive, ataxia.wandReflectionCooldown = nil, nil
  ataxia.maranCooldown = nil
end

-- Dispatch table: initialized once at script load time instead of every attack
ataxiaBasher_bashingFuncs = {
  --Elementals
  ["Air Elemental"] = "ataxiaBasher_aEleBashing",
  ["Fire Elemental"] = "ataxiaBasher_fEleBashing",
  ["Water Elemental"] = "ataxiaBasher_wEleBashing",
  ["Earth Elemental"] = "ataxiaBasher_eEleBashing",
  --Dragons
  ["Blue Dragon"] = "ataxiaBasher_dragonBashing",
  ["Black Dragon"] = "ataxiaBasher_dragonBashing",
  ["Green Dragon"] = "ataxiaBasher_dragonBashing",
  ["Golden Dragon"] = "ataxiaBasher_dragonBashing",
  ["Red Dragon"] = "ataxiaBasher_dragonBashing",
  ["Silver Dragon"] = "ataxiaBasher_dragonBashing",
  --Standard Classes
  Alchemist = "ataxiaBasher_alchemistBashing",
  Apostate = "ataxiaBasher_apostateBashing",
  Bard = "ataxiaBasher_bardBashing",
  Blademaster = "ataxiaBasher_blademasterBashing",
  Depthswalker = "ataxiaBasher_depthswalkerBashing",
  Infernal = "ataxiaBasher_infernalBashing",
  Jester = "ataxiaBasher_jesterBashing",
  Magi = "ataxiaBasher_magiBashing",
  Monk = "ataxiaBasher_monkBashing2",
  Occultist = "ataxiaBasher_occultistBashing",
  Paladin = "ataxiaBasher_paladinBashing",
  Pariah = "ataxiaBasher_pariahBashing",
  Priest = "ataxiaBasher_priestBashing",
  Psion = "ataxiaBasher_psionBashing",
  Runewarden = "ataxiaBasher_runewardenBashing",
  Sentinel = "ataxiaBasher_sentinelBashing",
  Serpent = "ataxiaBasher_serpentBashing",
  Shaman = "ataxiaBasher_shamanBashing",
  Sylvan = "ataxiaBasher_sylvanBashing",
  Unnamable = "ataxiaBasher_knightBashing",
}

-- The decision log (misc_scripts/034): a hold or a pick with its reason, for the `basher` frame that
-- ataxiaBasher_attack opens. A no-op when the log is off; it returns nothing, so `return why(...)`
-- returns what a bare `return` did.
local function whyHold(reason, ...)
  local W = ataxiaWhy
  if W then W.hold(reason, ...) end
  -- The bash alias (ataxia/003) names the cycle's hold when it writes its no-op body. Only while it is
  -- in use: with the flag off there is no state.
  local bs = ataxiaTemp and ataxiaTemp.bashSend
  if bs then
    local ok, s = pcall(string.format, tostring(reason), ...)
    bs.lastHold = ok and s or tostring(reason)
  end
end
local function whyPick(name, reason, ...)
  local W = ataxiaWhy
  if W then W.pick(name, reason, ...) end
end
local function whySkip(name, reason, ...)
  local W = ataxiaWhy
  if W then W.skip(name, reason, ...) end
end
-- True while the log records into an open frame: build a reason only then.
local function whyLive()
  local W = ataxiaWhy
  return (W and W.live and W.live()) and true or false
end
-- A reason for a query's second return value (ataxiaBasher_dangerLevel): formatted only while a
-- frame is open, so a query asked with the log off builds no string. Off, it is the bare pattern.
local function whyText(pattern, ...)
  if not whyLive() then return pattern end
  local ok, s = pcall(string.format, pattern, ...)
  return ok and s or pattern
end
-- One frame-free record (ataxia_decision): a choice that is not the round's own, such as the flee's
-- route or a last stand starting. Formatted only while the log is on. Changes no state.
local function whyDecide(sys, action, reason, ...)
  local W = ataxiaWhy
  if not (ataxia_decision and W and W.on and W.on()) then return end
  if select("#", ...) > 0 then
    local ok, s = pcall(string.format, tostring(reason), ...)
    reason = ok and s or reason
  end
  ataxia_decision(sys, action, reason)
end

-- DOES A COMPOSE KEEP THE ROUND BACK (2026-12-24, the readiness check of a Bard's wade)? This hold stands above the danger level, so for its 3 s
-- the last stand's shield, the wand of reflection and the cards did not go: driven at 20% and 8% health, with no way out, the round sent nothing. (Never
-- seen live: the lowest health of 83 such holds with denizens here was 74%, OURS, UNCHECKED.) So the hold ends when the danger level would act
-- (ataxiaBasher_bardDanger) or when an escape owns the equilibrium (ataxia_escapeOwnsEq, mnemosyne/009), and the song leaves the queue in the same
-- moment (ataxiaBasher_bardSongDrop, basher/002). It stays owed. Neither waits for a round: under a bind none goes, and the song ran at the cure.
ataxiaBasher_BARD_HOLD_LOW = 50

-- Why no song now, or nil: a rule of ataxiaBasher_dangerLevel would act. That function itself starts a stand or a disengage, so it is no question to ask
-- here; these are its lines. The flee's and the shield's are settings. A last stand can start above 50% (Echo of Nemuritoaure, a saved `escapeAt`, a
-- high `panicHp`), but only with a denizen here and no way out: the raw panic floor alone is no danger, or a Bard with less health than that never sings.
function ataxiaBasher_bardDanger()
  ataxiaBasher_initThresholds()
  local hpp = tonumber(ataxiaBasher_safeHpp())
  if hpp and hpp > 0 then
    local M = ataxia.mnemosyne
    local low = hpp <= math.max(ataxiaBasher_BARD_HOLD_LOW, tonumber(ataxiaBasher.fleeThresholdPct) or 0)
      or hpp <= (tonumber(ataxiaBasher.shieldThresholdPct) or 0) and ataxiaBasher_canShield() and not ataxia.defences.shield
      or M and M._denizenCount and M._denizenCount() > 0
        and (ataxiaBasher_lastStandLive() or ataxiaBasher_lastStandWanted(hpp))
    if low then return "our health is " .. math.floor(hpp) .. "%" end
  end
  if ataxiaBasher_isDamageRateExtreme() then return "extreme incoming damage" end
  return nil
end

function ataxiaBasher_bardComposeHolds()
  local T = ataxiaTemp
  if not (T and (T.bardComposeHold or T.bardSongQueuedAt)) then return false end
  local why = ataxiaBasher_bardDanger()
  if not why and ataxia_escapeOwnsEq then
    local ok, owns, ownWhy = pcall(ataxia_escapeOwnsEq)
    why = ok and owns and tostring(ownWhy)
  end
  if not why then return T.bardComposeHold and true or false end
  local held = T.bardComposeHold
  local dropped = ataxiaBasher_bardSongDrop and ataxiaBasher_bardSongDrop()
  T.bardComposeHold = nil
  if ataxiaBasher_bardComposeFree then ataxiaBasher_bardComposeFree() end
  -- No frame is open when tryAttack asks (genrunning/004), so not whySkip.
  if held or dropped then whyDecide("basher.BardSong", held and "hold ended" or "song dropped", "%s", why) end
  return false
end

local function attackRound()
  -- Swarm-tactics hold (mnemosyne/009): a pull chain ("<attack>;<backdir>") is queued
  -- server-side and ANY attack's `queue addclearfull` would wipe it before balance. The
  -- gate lives HERE (not only in tryAttack) because several triggers call this function
  -- directly -- stun-gone (723), the blackout balance branches (006/007), the manual bash
  -- key, the shikudo-error retry -- and every caller must respect the hold.
  if ataxiaTemp.swarmHold then return whyHold("swarm hold: a pull chain is queued") end

  -- Bard compose in flight (v4.7.232): an attack here re-wields the SHIELD and pulls the lyre
  -- out from under the compose, which then fails with "How are you going to perform a song
  -- without your instrument wielded?". Gated in the same place as swarmHold because several
  -- triggers call this function directly. Self-clearing (timer + the performance-duration
  -- line), so it can only ever cost a few seconds of swinging. An emergency ends it.
  if ataxiaBasher_bardComposeHolds() then return whyHold("bard compose hold: a compose is in flight") end

  -- Full phial lock (v4.7.235): tree and shield are queued and every attack sends
  -- `queue addclearfull`, which would clear them exactly as it cleared the escape in the
  -- Seasone death log. Bounded by a timer, so at worst it costs a few seconds of swinging --
  -- and swinging is not what was going to save us at IMP SLI AST ANO.
  if ataxiaTemp.phialHold then return whyHold("phial hold: the tree and the shield are queued") end

  -- Extispicy dissect queued (class_things/005): an attack's addclearfull would wipe it.
  if ataxiaTemp.dissectHold then return whyHold("dissect hold: an extispicy dissect is queued") end

  -- ESCAPE MODE (v4.7.243). User: "We should've stopped attacking here and put a priority on
  -- leaving the room." In the death log we swung at 1024 HP of an ~18,700 pool while the escape
  -- machinery was still trying to get us out -- and every attack sends `queue addclearfull`,
  -- which clears the FULL queue and can throw the escape away with it. While we are leaving,
  -- the round is worth more spent leaving. Cleared when the room actually changes, on reset, or
  -- at S.ESCAPE_MODE_MAX, so it cannot mute the basher indefinitely.
  if ataxiaTemp.escapeMode then return whyHold("escape mode: leaving the room outranks the attack") end

  -- THE MAGI KITE'S STEP (v4.7.530, mnemosyne/018). While the kite's step out of the fight room, or
  -- back into it, waits in the free queue for equilibrium, an attack's `queue addclearfull` would
  -- delete it. The kite owns the stamp and clears it when it is back in its cast phase or stops;
  -- the age test is the backstop, so a lost kite cannot mute the basher for longer than that.
  if ataxiaTemp.magiKiteHold then
    local age = ((getEpoch and getEpoch()) or 0) - (tonumber(ataxiaTemp.magiKiteHold) or 0)
    if age >= 0 and age < 15 then return whyHold("the Magi kite's step waits in the queue") end
    ataxiaTemp.magiKiteHold = nil
  end

  -- Determine danger level (flee/shield/attack/wait) — single check, no redundant logic.
  -- The query's second value is its reason (Stage 2 of the decision log); it is recorded here, at
  -- the consumer, never inside the query (the Depthswalker keeper asks it too).
  local danger, dangerWhy = ataxiaBasher_dangerLevel()

  if danger == "flee" then
    whyPick("flee", "the danger level says flee: %s", tostring(dangerWhy))
    ataxiaBasher_executeFlee()
    return
  end

  if danger == "wait" then return whyHold("the danger level says wait: %s", tostring(dangerWhy)) end

  -- Player flee check (per-area configurable)
  -- (It records its own pick, with the player's name.)
  if ataxiaBasher_checkPlayerFlee() then return end

  -- NOTHING SPENDS THE EQUILIBRIUM WHILE AN ESCAPE WAITS (2026-11-30, the Dyissan death). The one
  -- predicate (mnemosyne/009 ataxia_escapeOwnsEq), asked for the escapes already under way only: a
  -- tumble in flight, a retreat queued, a last-stand shield waiting (escape mode and the swarm hold
  -- returned above). A pull's own hit is let through (it carries the step out), and so is the last
  -- stand's own shield. Dying fast and the panic floor are not waited on here: the danger level acted
  -- on them (S.panicFirst, the disengage), and a round held for an escape that never starts would be
  -- the "each defers to the other" silence. Below the danger level, so the flee, the shield and the
  -- panic still decide first; above the diagnose, the shield, the class cure and the round.
  if ataxia_escapeOwnsEq then
    local okE, owns, ownWhy, kind = pcall(ataxia_escapeOwnsEq, true)
    if okE and owns and kind ~= "pull" and not (kind == "stand" and danger == "shield") then
      return whyHold("the escape owns the equilibrium: %s", tostring(ownWhy))
    end
  end

  -- BLIND WITHOUT MINDSEYE: see first (v4.7.576, deffing/007 ataxia_mindseyeRound). Below the flee, the
  -- shield's danger level and the escapes; above the diagnose and the round.
  if ataxia_mindseyeRound and danger == "attack" then
    local see = ataxia_mindseyeRound()
    if see == "send" then
      local sepM = (ataxia.settings and ataxia.settings.separator) or ";"
      whyPick("mindseye", "blind with no mindseye: we cannot see the room")
      local seeLine = "queue addclearfull freestand stand" .. sepM .. "touch mindseye" .. sepM .. "ql"
      send(seeLine, false)
      ataxiaBasher_diagnoseNoteSent(seeLine, "the mindseye round")
      return
    elseif see == "hold" then
      return whyHold("the mindseye touch waits for equilibrium")
    end
  end

  -- Under BRAVADO a shield does nothing (v4.7.206), so spending the action on one is strictly
  -- worse than swinging: it costs a round AND leaves us believing we are covered. Fall
  -- through to the attack -- clearing the room is the only mitigation the affix leaves us.
  if danger == "shield" and not ataxiaBasher_bravado() and not ataxiaBasher_tattoosDead()
      and not ataxiaBasher_recklessRage() then
    -- v4.7.490: a last stand first clears the queue, so a bite or a swing the server already holds
    -- cannot run before the shield and drop it (never in lava: onLava's queued escape lives there).
    -- v4.7.521: one helper sends it, and when prone it queues the stand after the `cq all`.
    local flush = ataxiaTemp.lastStandFlush
    ataxiaTemp.lastStandFlush = nil
    local okShield, whyShield = ataxiaBasher_queueShield(flush)
    if okShield then return whyPick("shield", "the danger level says shield: %s (%s)", tostring(dangerWhy), tostring(whyShield)) end
    if ataxiaWhy then ataxiaWhy.skip("shield", "refused: %s", tostring(whyShield)) end
    -- Prone on a bad leg: no shield can rise (the stand is refused). Say so and fall through to the
    -- attack, as under Bravado. A last stand never gets here in that state (ataxiaBasher_lastStand
    -- ends or refuses it first); this is the spike guard's one-cycle shield.
    ataxiaBasher_shieldRefusedSay(whyShield)
  elseif danger == "shield" and whyLive() then
    whySkip("shield", "the danger level says shield (%s), but %s", tostring(dangerWhy),
      ataxiaBasher_bravado() and "Bravado: a shield does nothing"
        or ataxiaBasher_tattoosDead() and ataxiaBasher_tattoosWhy()
        or "Reckless Rage: a shield does nothing")
  end

  -- v4.7.524: a prone shield waits in the queue behind a stand (ataxiaBasher_queueShield). The send
  -- wrapper would drop this round anyway; returning here also keeps the round's own bookkeeping (rage
  -- replays, stamps) from recording a send that never happened. After the flee and shield arms, so
  -- neither is held.
  if ataxia_proneShieldHolding and ataxia_proneShieldHolding() then
    if ataxia_proneShieldHeldSay then ataxia_proneShieldHeldSay("the basher's attack round") end
    return whyHold("prone-shield hold: a stand and a shield wait in the queue")
  end

  -- THE PLAYER'S ESCAPE WAITS TO LEAVE (2026-12-04 review; mnemosyne/009 ataxia_playerOutWaits): pressed
  -- while bound, a last stand's shield queued, a Seclusion fling in flight or the phial tree queued. It
  -- holds the ATTACKS only, here: below the danger level's flee, its shield and the last stand's re-send,
  -- which go on. It used escape mode (the hold at the top), which held those too -- a stand's shield sent
  -- once and never again for the order's 10 s -- and stamped the dying-fast memory (S._leftAt) for an
  -- escape that had not started.
  if ataxia_playerOutWaits then
    local okW, outWait = pcall(ataxia_playerOutWaits)
    if okW and outWait then return whyHold("the player's ESCAPE waits to leave: %s", tostring(outWait)) end
  end

  -- THE ROUND'S DIAGNOSE, at two or more hidden afflictions. BELOW THE SHIELD (2026-12-03, the review
  -- record docs/reviews/review-refresh-2026-12-03.md): it stood above it, so on the first round of a
  -- last stand it went out instead of `touch shield`; the stand then waited LAST_STAND_RESEND (3 s)
  -- with no shield queued, and a later `queue addclear freestand diagnose` replaces a queued freestand
  -- `touch shield` (ADDCLEAR empties its own queue, kb/mechanics/balance-and-queueing.md). It also
  -- asks the FULL predicate, as every other DIAGNOSE does (004 confirmedUnknownAff, trigger 348,
  -- S._diagnose), through trigger 348's rule (ataxiaBasher_queueOwnedWhy): the escape check above is
  -- `activeOnly`, which lets a pull's hit and DYING FAST or the panic floor through to the round, but a
  -- DIAGNOSE is optional and spends the equilibrium the escape needs. Held, it is skipped with its
  -- reason and the round goes on; the count stays, so it asks on the first round after the escape.
  -- 2026-12-04: it also asks only when its answer can change a decision, at most once per
  -- ataxiaBasher_DIAG_GAP s, and the ordinary rounds after it HOLD until the answer, so that their
  -- `queue addclearfull` does not delete it (ataxiaBasher_diagnoseAsk and the facts above it). The hold
  -- is in ataxiaBasher_assembleAttack, below the rescues, and a pull's hit is never held
  -- (ataxiaBasher_diagnoseRoundHold, review 2026-12-04): it stood here and held both.
  if (tonumber(ataxia.afflictions.unknown) or 0) >= 2 then
    -- THE DEATH ROOM'S HOLD COMES FIRST (review 2026-12-14, mnemosyne/023): the DIAGNOSE spends what the player needs to leave,
    -- and its wait came on top of the hold. Held, or in the round in which the hold ends: no DIAGNOSE. The hold itself is
    -- in ataxiaBasher_assembleAttack, with the rescues.
    local roomHold, roomOver
    if ataxia_deathRoomHold then
      local okD, held, over = pcall(ataxia_deathRoomHold)
      if okD then roomHold, roomOver = held, over end
    end
    local diagWhy, diagNot
    if roomHold or roomOver then diagNot = roomHold or "the death room's hold is over: the attack goes first"
    else diagWhy, diagNot = ataxiaBasher_diagnoseAsk("freestand") end
    if diagWhy then
      whyPick("diagnose", "%s hidden afflictions: %s", tostring(ataxia.afflictions.unknown), diagWhy)
      send("queue addclear freestand diagnose", false)
      ataxiaBasher_diagnoseSent("freestand")
      return
    end
    whySkip("diagnose", "%s", tostring(diagNot))
  end

  -- BEFORE THE FIRST SWING OF A VISIT (v4.7.848, mnemosyne/009 S.firstLook): a pull or a hit and run that this room calls for starts here, so that
  -- this round carries its step out. When the step goes without a hit, there is no round.
  local SWL = danger == "attack" and ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if SWL and SWL.firstLook then
    local okL, errL = pcall(SWL.firstLook)
    if not okL then whySkip("the first look", "error: %s", tostring(errL)) end
    if ataxiaTemp.swarmHold or ataxiaTemp.escapeMode then return whyHold("the swarm leaves without a hit") end
  end

  -- danger == "attack"
  local class = gmcp.Char.Status.class:title():gsub(" Lady", ""):gsub(" Lord", "")

  -- If shielded, wait until HP recovers before dropping shield to attack
  -- Standing/leg checks removed: server-side "freestand stand" handles this in PvE.
  if ataxia.defences.shield then
    -- In no-flee areas (e.g. Mnemosyne) keep attacking through the shield instead
    -- of waiting for HP recovery — the shield drops on the next attack.
    -- v4.7.486: except during a last stand, which holds until health is back.
    local canAttackShielded = (ataxiaBasher_safeHpp() or 0) >= 70 -- minus the numbness debt (v4.7.512)
      or (ataxiaBasher_isNoFleeArea() and not ataxiaBasher_lastStandHolding())
    if canAttackShielded and ataxiaBasher_bashingFuncs[class] then
      ataxiaBasher_assembleAttack()
    elseif not canAttackShielded and ataxiaWhy and ataxiaWhy.live() then
      whyHold("our shield is up: no attack until health is 70%% (now %s%%)", tostring(ataxiaBasher_safeHpp()))
    end
  elseif ataxiaBasher_bashingFuncs[class] then
    ataxiaBasher_assembleAttack()
  elseif not ataxiaBasher_bashingFuncs[class] then
    whyHold("no bashing round for the class %s", class)
    ataxiaEcho(class.." isn't supported yet, sorry!")
  end
end

-- The basher's round. A `basher` frame of the decision log (misc_scripts/034) is open while it runs:
-- the holds and picks above, the class round's ladder (basher/002), and what the send wrapper let out
-- (misc_scripts/031). Closed here, so a send of a later handler in the same pass is not counted.
function ataxiaBasher_attack()
  local W = ataxiaWhy
  if W then W.open("basher") end
  -- The bash alias (ataxia/003, stage A): a cycle that sent no attack round writes its no-op body, so an
  -- entry still queued runs nothing. nil with the flag off: the raw path is as before.
  local cycle = ataxiaBasher_bashCycle and ataxiaBasher_bashCycle()
  attackRound()
  if cycle then ataxiaBasher_bashCommit(cycle) end
  if W then W.close("basher") end
end

-- BRAVADO affix (Mnemosyne, v4.7.206): "You are perpetually reckless and unable to benefit
-- from shields, prismatic barriers, or blood barriers."
--
-- Three of the basher's defensive answers become NO-OPS under this affix, and that is worse
-- than losing them -- the code goes on spending actions and charges on them and goes on
-- believing it is protected:
--   * `touch shield`      the danger-level "shield" response and the escape ladder's fallback
--   * Maran               the emergency 5000hp PRISMATIC barrier (both the out-of-tower draw
--                         and the Mnemosyne card) -- and its charges regenerate ONE PER HOUR
--   * `activate bloodshield`  the Blood Maiden cloak's BLOOD barrier
--
-- The user's summary is the right mental model: "we will never know our health pool". With
-- every mitigation off, the number on the prompt is all there is -- no shield to absorb the
-- spike, no barrier to eat the burst. Hence their rule to hit-and-run a ripple earlier
-- (2 denizens, not 3): the swarm tactics become the ONLY mitigation left.
-- An affix flag lives until the next ripple number or run start (mnemosyne/004 affixesOver), so it
-- outlives a pause, a SURVEY leave or a death outside. Code outside the tower reads these flags only
-- through the helpers below, which ask it first; the flag still holds when the climb resumes (v4.7.607
-- review findings). Raw reads are allowed only in tower code: test_hidden_health_2026_12_04.lua scans.
local function affixInTower(flag)
  return flag == true and ataxiaBasher ~= nil and ataxiaBasher.inMnemosyne == true
end

function ataxiaBasher_bravado()
  return affixInTower(mnemBravado)
end

-- SHADOW TEMPO (Mnemosyne boon): the back position's bonus is doubled. The flag alone, in the tower.
function ataxiaBasher_shadowTempo()
  return affixInTower(mnemShadowTempo)
end

-- RIMEWROUGHT (v4.7.333): "Perpetual ice coats your body, rendering tattoos ineffective". Same
-- reading as `ataxiaBasher_bravado` above -- a `touch shield` that cannot work is worse than
-- doing nothing, because it costs the action AND leaves us believing we are covered.
-- ICEFISTED (the maintainer, 2026-12-19, a death: "Anything that has us touching a tattoo needs to be paused until icefist
-- is gone and then put back up."). "This layer of frost prevents you from touching your tattoos", 15 s BASE, expires with "The
-- rime of ice covering your body cracks and falls away in glassy shards." (kb/afflictions/database.md, icefisted). The
-- tracker's affliction is the authority; the refusal line ("The thick rime of ice covering your skin prevents your tattoos
-- from activating.", trigger 827) stamps ataxiaTemp.icefistedAt as a backstop, and the expire line clears it.
ataxiaBasher_ICEFIST_SECONDS = 15
function ataxiaBasher_icefisted()
  if ataxia and ataxia.afflictions and ataxia.afflictions.icefisted then return true end
  local at = ataxiaTemp and tonumber(ataxiaTemp.icefistedAt)
  if not at then return false end
  local age = ((getEpoch and getEpoch()) or os.time()) - at
  return age >= 0 and age < ataxiaBasher_ICEFIST_SECONDS
end

-- True while no tattoo can work: Rimewrought in the tower, or icefisted anywhere. Every tattoo touch gates on this; the
-- keepers and rounds check it each time, so the touches come back by themselves when it ends.
function ataxiaBasher_tattoosDead()
  return affixInTower(mnemRimewrought) or ataxiaBasher_icefisted()
end

function ataxiaBasher_tattoosWhy()
  if ataxiaBasher_icefisted() then return "icefisted: no tattoo works until the rime falls away" end
  return "Rimewrought: the tattoos do nothing"
end

-- The tattoos we touch (HELP TATTOOS). A command of several parts (";" or our separator) keeps every part that is not a
-- touch of one of them; nil when nothing is left.
local TATTOOS = { shield = true, tree = true, mindseye = true, cloak = true, moss = true, megalith = true, prism = true,
  flame = true, feather = true, boar = true, crystal = true, web = true, hammer = true, tentacle = true, starburst = true,
  ox = true, chameleon = true, bell = true, moon = true, owl = true, firefly = true }
function ataxia_tattooFilter(cmd)
  if type(cmd) ~= "string" or not (ataxiaBasher_tattoosDead and ataxiaBasher_tattoosDead()) then return cmd end
  local sep = (ataxia and ataxia.settings and ataxia.settings.separator) or ";"
  local keep = {}
  for part in (cmd .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do
    local low = part:lower()
    local name = low:match("touch (%a+)")
    if not (name and TATTOOS[name]) then keep[#keep + 1] = part end
  end
  if #keep == 0 then return nil end
  return table.concat(keep, sep)
end

-- send() for a command that may touch a tattoo: the touches are dropped while ataxiaBasher_tattoosDead(), with a reason.
function ataxia_sendTattoo(cmd, echo)
  local left = ataxia_tattooFilter(cmd)
  if left ~= cmd and leviDebug and ataxiaBasher_tattoosWhy then leviDebug("def", "tattoo touch held: " .. ataxiaBasher_tattoosWhy()) end
  -- Mudlet refuses a nil second argument ("bad argument #2 type (showOnScreen as boolean is optional, got nil!)"). From v4.7.773 to v4.7.845 every
  -- touch that went through here died with that error, and with it the rest of the handler that asked for it (OURS: 3 rows of 2026-12-22 and 23).
  if left and echo == nil then send(left) elseif left then send(left, echo) end
  return left
end

-- RECKLESS RAGE (Mnemosyne boon, the seed text in mnemosyne/010): "you can no longer benefit from
-- shields, prismatic barriers, or blood barriers". The same reading as Bravado: a shield stand or a
-- bloodshield under it only spends the action. True when this run's claims hold it, in the tower
-- (the 2026-12-07 ripple 40 death: a 6.8 s shield-safe stand, no shield, left at 26% and died).
function ataxiaBasher_recklessRage()
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne == true) then return false end
  local M = ataxia and ataxia.mnemosyne
  if not (M and type(M._claimedBoons) == "function") then return false end
  local ok, list = pcall(M._claimedBoons)
  if not ok or type(list) ~= "table" then return false end
  for _, b in ipairs(list) do
    if b.name == "Reckless Rage" then return true end
  end
  return false
end

-- ============================================================================
-- TOUCH SHIELD NEEDS US STANDING (v4.7.521)
-- ============================================================================
-- Live probe, OURS, 2026-11-24 (kb/raw/live/shield-touch-prone_2026-11-24.txt): sitting, a
-- `queue addclear freestand touch shield` entry is HELD and does not run; a `free` entry runs and is
-- refused "You must be standing first."; after "You stand up." the held freestand entry runs on the
-- same tick and the shield forms. So `freestand` is the right queue, and something must stand us.
-- The prone handler (ataxia/004_Aff_gains_losses.lua) queues ONE `queue prepend eqbal stand` when
-- prone lands, but the last stand's `cq all` deletes it, and the shield then waited for a stand
-- that never came: two tries, the stand gave up, seconds lost at critical health.
--
-- With a damaged, broken or mangled leg the STAND itself is refused ("Both of your legs must be
-- free and unhindered to do that.", kb/afflictions/limb-damage.md, "Moving on bad legs"), so prone
-- on a bad leg means no shield at all: the answer is the retreat (the swarm tumbles, v4.7.513).

local function shieldAffOn(k)
  local v = ataxia and ataxia.afflictions and ataxia.afflictions[k]
  if v == nil or v == false then return false end
  if type(v) == "number" then return v > 0 end
  return true
end

local function shieldLegOut()
  -- The swarm's reader is the one the tumble decision uses (mnemosyne/009, S._oneLegOut); the
  -- local read below is the same three keys per side, for when the swarm script is not loaded.
  local S = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if S and type(S._oneLegOut) == "function" then
    local ok, out = pcall(S._oneLegOut)
    if ok then return out == true end
  end
  for _, side in ipairs({ "left", "right" }) do
    for _, kind in ipairs({ "broken", "damaged", "mangled" }) do
      if shieldAffOn(kind .. side .. "leg") then return true end
    end
  end
  return false
end

-- Prone on a bad leg: the reason no shield can go up, or nil.
function ataxiaBasher_proneNoShield()
  if not shieldAffOn("prone") then return nil end
  if not shieldLegOut() then return nil end
  return "prone on a bad leg: the stand is refused, so no shield"
end

-- THE ONE SEND OF A BASHER SHIELD. `flush` sends `cq all` first (never in lava: onLava's queued
-- escape lives in the queue). Then the shield as a `freestand` entry, and, when prone, a separate
-- `queue prepend eqbal stand` AFTER the `cq all`, so the clear cannot delete it. Two entries, never
-- a `;` chain (Mudlet splits it) and never a shared `lv*` alias (a later press rewrites the alias
-- before the entry runs). Returns true and what it sent, or false and why nothing was sent.
function ataxiaBasher_queueShield(flush)
  local why = ataxiaBasher_proneNoShield()
  if why then return false, why end
  if flush then
    local mnem = ataxia.mnemosyne
    if not (mnem and mnem.roomLava and mnem.roomLava()) then
      send("cq all")
      ataxiaBasher_diagnoseNoteSent("cq all", "the shield's flush")
    end
  end
  -- A Bard's song that still waits in `free` would take its 2.12 s of equilibrium before the shield (basher/002).
  if ataxiaBasher_bardSongDrop then ataxiaBasher_bardSongDrop() end
  -- The bash alias (ataxia/003): a queued `lvbash` waits in `free`, which this line does not clear, and its
  -- attack would drop the shield. Its no-op body goes first. With the flag off this returns at once.
  if ataxiaBasher_bashIdle then ataxiaBasher_bashIdle("a shield is queued") end
  if ataxiaBasher_tattoosDead() then return false, ataxiaBasher_tattoosWhy() end
  send("queue addclear freestand touch shield")
  -- It replaces the freestand queue, a round's queued DIAGNOSE with it (2026-12-04 review).
  ataxiaBasher_diagnoseNoteSent("queue addclear freestand touch shield", "the shield")
  -- Stamped for ataxiaBasher_queueOwnedWhy (2026-12-04): a STANDING shield waits in the freestand queue
  -- for the equilibrium too, and a `cq all` or a `queue addclear freestand` from a DIAGNOSE sender
  -- deleted it. The prone case has its own hold just below; the stamp covers both.
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.shieldQueuedAt = (getEpoch and getEpoch()) or os.time()
  if shieldAffOn("prone") then
    send("queue prepend eqbal stand")
    -- v4.7.524: the next attack round's `queue addclearfull` would delete both entries, so hold the
    -- rounds until the shield is up (ataxia/003, ataxia_proneShieldHoldStart; the send wrapper gates).
    if ataxia_proneShieldHoldStart then ataxia_proneShieldHoldStart("prone: a stand is queued ahead of the shield") end
    return true, "prone: a stand is queued ahead of the shield"
  end
  return true, "the shield is queued"
end

-- Throttled echo for a refused shield (this runs on the attack path, every prompt). Global: the
-- attack function above this point calls it.
function ataxiaBasher_shieldRefusedSay(why)
  ataxiaTemp = ataxiaTemp or {}
  whyDecide("danger", "hold", "no shield: %s", tostring(why))
  local nowT = (getEpoch and getEpoch()) or 0
  if why ~= ataxiaTemp.shieldRefusedWhy or (nowT - (tonumber(ataxiaTemp.shieldRefusedAt) or 0)) >= 5 then
    ataxiaTemp.shieldRefusedWhy, ataxiaTemp.shieldRefusedAt = why, nowT
    ataxiaEcho("NO SHIELD: " .. tostring(why) .. ".")
  end
end

-- CONTROL-FIRST DENIZENS (v4.7.198, user-directed: "a manifested nightmare -- when facing
-- this denizen we need to use as many battlerages that slow their attacks down as possible").
--
-- Some denizens hit hard enough or fast enough that a battlerage spent on ITS balance is
-- worth more than the same rage spent on our damage. The rotations already know which of
-- their abilities do that -- `ataxiaBasher_BR_AFFS` calls the family `role = "safe"`
-- (aeon, stun, weakness, amnesia, clumsy) -- so this list is only the trigger for
-- REORDERING what already exists, never a new ability.
--
-- Matched by case-insensitive SUBSTRING against the mob's descriptive name, the same rule
-- `bash mine` uses -- so "manifested nightmare" covers "a manifested nightmare". That cuts
-- both ways (see `bash notmine`), so keep entries specific: a bare noun would sweep in half
-- the bestiary.
-- Seeded ONCE in 002_Check_For_Any_Missing_Variables (guarded by `controlMobsSeeded`),
-- not defaulted here: a saved list takes the place of a default list (001 `replaceList`),
-- so a default list here would never bring a new entry to an old save.
ataxiaBasher.controlMobs = ataxiaBasher.controlMobs or {}

-- Is the denizen we are fighting one of them?
--
-- Reads `secondTarget` (the descriptive name) rather than `target` (the numeric id), and
-- requires the numeric id anyway so the whole layer is inert in PvP -- the same numId guard
-- the denizen-state layer uses.
function ataxiaBasher_controlFirst()
  if type(target) ~= "number" then return false end
  local nm = secondTarget
  if type(nm) ~= "string" or nm == "" then return false end
  nm = nm:lower()
  for _, key in ipairs(ataxiaBasher.controlMobs or {}) do
    if type(key) == "string" and key ~= "" and nm:find(key:lower(), 1, true) then return true end
  end
  return false
end

-- A denizen's shield just came down -- our raze landed, something else razed it, or it
-- simply expired ("The magical shield surrounding <mob> fades away."). Trigger 335 owns
-- every one of those lines and clears `ataxiaBasher.shielded`; this is the other half.
--
-- CLEARING THE FLAG IS NOT ENOUGH (user report, 2026-08-02: "we tend to waste razing a lot
-- when their shield is down" -- "the problem is an already queued raze"). The flag only
-- decides what the NEXT rebuild looks like. The raze we already sent is sitting in the
-- SERVER-SIDE queue waiting on balance, and it will execute into a shield that is no longer
-- there: a wasted swing, and for the rage-raze classes 17+ rage with it.
--
-- The basher's rebuild is prompt-driven, so between the shield-down line and the next prompt
-- that stale raze has a whole balance window in which to fire. The only thing that can pull
-- it back is another `queue addclearfull`, which REPLACES the queue outright -- so we send a
-- fresh round immediately instead of waiting for the prompt.
--
-- Routed through ataxiaBasher_attack rather than assembleAttack directly, because that is
-- where the safety gates live: swarm hold, danger level (flee/wait/shield) and the
-- player-flee check. A shield dropping in the middle of a swarm pull or a flee must NOT
-- yank us back into attacking. Note that `danger == "wait"` deliberately leaves the stale
-- raze queued -- we are not acting at all in that state, so there is nothing better to put
-- in its place.
--
-- Throttled to one re-send per second: trigger 335 carries ~25 patterns and a single shield
-- can produce more than one of them in a round (our raze landing AND the fade line).
function ataxiaBasher_shieldDropped()
  ataxiaTemp = ataxiaTemp or {}

  -- 336 arms an expiry timer to un-stick `shielded` if we never see the shield go down --
  -- and we just did. Left armed it is worse than redundant: 336 OVERWRITES `removeShield`
  -- on the next shield WITHOUT killing the old one, so this timer would outlive its shield
  -- and clear the flag in the middle of a LATER one.
  if removeShield then
    pcall(killTimer, removeShield)
    removeShield = nil
  end

  if type(target) ~= "number" then return end          -- PvE only; a player's shield is not ours
  if not (ataxiaBasher and ataxiaBasher.enabled) then return end
  if ataxiaBasher.paused then return end
  if ataxiaTemp.swarmHold then return end              -- a pull chain is queued; do not wipe it

  local nowT = (getEpoch and getEpoch()) or 0
  if nowT - (tonumber(ataxiaTemp.shieldReattackAt) or -1e9) < SHIELD_RESEND_GAP then return end
  ataxiaTemp.shieldReattackAt = nowT

  if ataxiaBasher_attack then ataxiaBasher_attack() end
end

-- THE THROTTLE WAS AN EQUALITY TEST (v4.7.469). Both functions compared `getEpoch()` stamps with
-- `==`, but Mudlet's getEpoch() has milliseconds, so two calls almost never match and nothing was
-- throttled. A window is the only throttle a fractional clock can give.
SHIELD_RESEND_GAP = SHIELD_RESEND_GAP or 1

-- A denizen's shield just went UP (v4.7.431, user: "when bashing and this happens, it should
-- prompt us to refresh our attack function, as currently we then hit shield"). The mirror of
-- ataxiaBasher_shieldDropped: trigger 336 sets `ataxiaBasher.shielded`, but that only shapes the
-- NEXT rebuild -- the plain swing already in the server queue hits the shield. Re-send now, so
-- `queue addclearfull` replaces it with the raze round. Same gates and the same 1/sec throttle
-- (its own stamp, so a raise and a drop in one second do not swallow each other).
--
-- ONLY FOR A NEW SHIELD (v4.7.469). 336 also matches every REBOUND line, and called this on each
-- one. A Two Handed Runewarden's log: one shield, then about 200 rebounds in 3 seconds -- each
-- rebound re-sent the round, each re-send was answered by another rebound, about one network
-- round trip apart, and the broken throttle above stopped none of them. A rebound off a shield we
-- already know about brings nothing new: the round already carries the raze. 336 now calls this
-- only when `shielded` goes from false to true.
function ataxiaBasher_shieldRaised()
  ataxiaTemp = ataxiaTemp or {}
  if type(target) ~= "number" then return end
  if not (ataxiaBasher and ataxiaBasher.enabled) then return end
  if ataxiaBasher.paused then return end
  if ataxiaTemp.swarmHold then return end
  local nowT = (getEpoch and getEpoch()) or 0
  if nowT - (tonumber(ataxiaTemp.shieldRaiseAt) or -1e9) < SHIELD_RESEND_GAP then return end
  ataxiaTemp.shieldRaiseAt = nowT
  if ataxiaBasher_attack then ataxiaBasher_attack() end
end

-- ============================================================================
-- Damage tracking for extreme damage rate detection
-- ============================================================================
ataxiaBasher_dmgSamples = ataxiaBasher_dmgSamples or {}
ataxiaBasher_dmgWindowSec = 5
-- Shortest span the incoming-damage rate is willing to be measured over. Below this we are
-- looking at a burst, not a rate, and dividing by the real (tiny) span extrapolates it wildly.
ataxiaBasher_dmgMinSpan = 3

function ataxiaBasher_recordDamage(amount)
  if not ataxiaBasher.enabled then return end
  if amount <= 0 then return end
  table.insert(ataxiaBasher_dmgSamples, {getEpoch(), amount})
  local cutoff = getEpoch() - ataxiaBasher_dmgWindowSec
  while #ataxiaBasher_dmgSamples > 0 and ataxiaBasher_dmgSamples[1][1] < cutoff do
    table.remove(ataxiaBasher_dmgSamples, 1)
  end
end

-- TRUE incoming damage, from `Health lost: N (type).` via bashStats_recordIncoming (v4.7.243).
-- Kept in its own window rather than merged into ataxiaBasher_dmgSamples: the two feeds measure
-- different things (gross damage vs net HP delta) and merging them would double-count every hit
-- that appears in both.
ataxiaBasher_incSamples = ataxiaBasher_incSamples or {}

-- "You splash into boiling lava!" (trigger mnemosyne/064): the next `Health lost:` line is the lava's own tick.
function ataxiaBasher_noteLavaSplash()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.lavaSplashAt = getEpoch()
end

-- `dtype` (2026-12-14): the damage type of a `Health lost:` line, lower case; nil from a caller that has no
-- line (the numb debt, the hidden-health estimate). A sample is a LAVA TICK (third field true) only when it is
-- the FIRST typed line after the splash line, within 1 s, and its type is "unblockable":
--   You splash into boiling lava!
--   Health lost: 4646 (unblockable).                      (seen live 2026-12-14)
-- Any typed line spends the splash, so a denizen's hit between the two leaves the tick an ordinary sample.
-- The tick's size is kept for the ripple (ataxiaTemp.lavaTickSeen; the lava crossing's gate reads it, 008):
-- the LARGEST seen, so an unblockable hit of a denizen that took the splash's place cannot make it smaller.
function ataxiaBasher_recordIncoming(amount, dtype)
  amount = tonumber(amount) or 0
  if amount <= 0 then return end
  local nowT = getEpoch()
  local lava = false
  if dtype ~= nil then
    ataxiaTemp = ataxiaTemp or {}
    local splashAt = tonumber(ataxiaTemp.lavaSplashAt)
    ataxiaTemp.lavaSplashAt = nil
    if splashAt and dtype == "unblockable" and (nowT - splashAt) >= 0 and (nowT - splashAt) <= 1 then
      lava = true
      local seen = tonumber(ataxiaTemp.lavaTickSeen)
      if not seen or amount > seen then ataxiaTemp.lavaTickSeen = amount end
    end
  end
  if not (ataxiaBasher and ataxiaBasher.enabled) then return end
  table.insert(ataxiaBasher_incSamples, {nowT, amount, lava})
  -- The same hit, grouped into attacks per room (v4.7.514, ataxiaBasher_noteAttackHit below).
  if ataxiaBasher_noteAttackHit then ataxiaBasher_noteAttackHit(amount, nowT) end
  local cutoff = nowT - ataxiaBasher_dmgWindowSec
  while #ataxiaBasher_incSamples > 0 and ataxiaBasher_incSamples[1][1] < cutoff do
    table.remove(ataxiaBasher_incSamples, 1)
  end
end

local function windowSum(samples, cutoff)
  local total, oldest = 0, nil
  for _, s in ipairs(samples) do
    if s[1] >= cutoff then
      total = total + s[2]
      if not oldest or s[1] < oldest then oldest = s[1] end
    end
  end
  return total, oldest
end

-- THE HEALTH THE SAFETIES READ (v4.7.512). While numbness is up our health does not move and
-- every hit is owed (basher/016_Numb_Debt.lua): the safeties below read health MINUS that debt,
-- so they act before the game collects it. With no debt both are the plain readings. 0 and nil
-- keep their meaning ("unknown"), which is why the two fall back and never invent a value.
-- `kind` = "health" (v4.7.819): the health itself, for a rule that HEALS it. Without it the reading is our life: under Font of Creation the
-- lower of health and mana (basher/016 ataxia_manaIsLife), which is what an escape needs and what a heal of health must not read.
function ataxiaBasher_safeHp(kind)
  if ataxia_effHp then return ataxia_effHp(kind) end
  return tonumber(ataxia.vitals and ataxia.vitals.hp)
end

function ataxiaBasher_safeHpp(kind)
  if ataxia_effHpp then return ataxia_effHpp(kind) end
  return tonumber(ataxia.vitals and ataxia.vitals.hpp)
end

-- Incoming HP per second over the last ataxiaBasher_dmgWindowSec, from whichever feed reports
-- MORE. The gross feed is the honest one, but it only exists where the game prints the
-- damage-type line; the net-delta feed is the floor that keeps the watchdog working elsewhere.
-- Divided by the ELAPSED span, not the nominal window: a fight three seconds old must read as
-- its real rate rather than three fifths of it -- being late is the failure mode we are fixing.
function ataxiaBasher_incomingRate()
  local nowT = getEpoch()
  local cutoff = nowT - ataxiaBasher_dmgWindowSec
  local gross, gOld = windowSum(ataxiaBasher_incSamples, cutoff)
  local net, nOld = windowSum(ataxiaBasher_dmgSamples, cutoff)
  local total, oldest = gross, gOld
  if net > total then total, oldest = net, nOld end
  if total <= 0 or not oldest then return 0 end
  -- DIVIDE BY A REAL MEASUREMENT WINDOW, NOT BY HOW CLOSE THE HITS HAPPENED TO LAND
  -- (corrected v4.7.253).
  --
  -- v4.7.243 clamped this to a MINIMUM of one second, reasoning that a fight three seconds old
  -- should read at its true rate rather than three fifths of it. That is right for a sustained
  -- fight and badly wrong for a burst: three blows inside 0.3s divided by a 1s floor reports
  -- THREE TIMES the sustained rate, and in a crowded room every round looks like that.
  --
  -- The live log is the result -- "DYING FAST -- 83% and ~5.7s to live" while at 83% health,
  -- fired on essentially every prompt, with the escape ladder thrashing between rooms at
  -- 60-83% HP instead of fighting. The alarm that was built to fire eleven thousand HP earlier
  -- than we died had become one that never stopped firing, which is the same thing as no alarm.
  --
  -- A rate needs TIME. Clamping the divisor UP to a minimum window damps a burst into its
  -- honest contribution instead of extrapolating it: 2,000 damage in 0.2s becomes ~667/s
  -- rather than 2,000/s, while a genuinely sustained 2,150/s still reports 2,150/s because its
  -- samples really do span the window. The original death still trips this comfortably.
  local span = nowT - oldest
  local minSpan = tonumber(ataxiaBasher_dmgMinSpan) or 3
  local measured = span
  if span < minSpan then span = minSpan end
  return total / span, measured -- 2026-12-14: how long the samples really span (S.transfixAlarm)
end

-- WHAT THE RATE IS MADE OF (2026-12-14, review of S.transfixAlarm, mnemosyne/009). The rate divides by the time since the
-- oldest sample, so one burst of 5900 and then nothing reads as "a rate over 3 s" 3 s later, and a 10-point tick
-- followed by one hit of 5200 does at once. Returns, for the feed the rate uses: the number of attacks in the window (samples within
-- 0.25 s of the attack's FIRST sample are one: measured from the last one, hits every 0.2 s chained into a single attack
-- for as long as they came), the seconds from the first to the last, the share of the total of the biggest one, and
-- the seconds since the last hit. Nil when there is no sample.
function ataxiaBasher_damageShape()
  local nowT = getEpoch()
  local cutoff = nowT - ataxiaBasher_dmgWindowSec
  local gross, net = windowSum(ataxiaBasher_incSamples, cutoff), windowSum(ataxiaBasher_dmgSamples, cutoff)
  local total = math.max(gross, net)
  if total <= 0 then return nil end
  local n, first, last, began, sum, big = 0, nil, nil, nil, 0, 0
  for _, s in ipairs(net > gross and ataxiaBasher_dmgSamples or ataxiaBasher_incSamples) do
    if s[1] >= cutoff then
      if began and (s[1] - began) <= 0.25 then sum = sum + s[2] else n, sum, began = n + 1, s[2], s[1] end
      first, last = first or s[1], s[1]
      if sum > big then big = sum end
    end
  end
  return n, last - first, big / total, nowT - last
end

-- ---------------------------------------------------------------------------
-- THE DANGER ALARM (rewritten v4.7.243)
-- ---------------------------------------------------------------------------
-- The old test was `net HP delta over 5s >= maxhp * 0.6`. Three separate reasons it could not
-- fire in the fight that killed us (caves beneath Kuthalebak, ~2,150 HP/s against an ~18,700
-- pool): healing subtracted from the samples, the bar was an absolute fraction of a large pool,
-- and it was only ever evaluated INSIDE ataxiaBasher_attack after the holds -- so it went quiet
-- exactly while we were escaping.
--
-- Judge TIME TO DEATH instead. `hp / incoming-per-second` is the only figure that means the
-- same thing at every pool size, and against 2,150 HP/s it crosses a 6-second floor while we
-- still have ~13,000 HP -- i.e. near full health, which is where the user wanted the alarm.
-- The old absolute test is kept as an OR so this can only ever be MORE sensitive than before.
-- IS THE WHOLE RATE OUR OWN LAVA TICK? (2026-12-14, kb/raw/live/explorer_lava_manual_2026-12-14.txt, 09:09:48.)
-- One lava tick of 4646 read as 1549 a second (the 3 s minimum span), which at 65% is 5.6 s to live: "DYING
-- FAST" in the clean room after the lava, and the ladder sent us back east into the lava. The lava is behind
-- us and nothing here deals that damage. NARROW on purpose; TRUE only when ALL of these hold:
--   1. the window holds exactly ONE `Health lost:` sample and it is the tick of a splash
--      (ataxiaBasher_recordIncoming). Two splashes in 5 s are 9292 of 13277 (09:09:55 and 09:09:56): that is
--      dying fast, and the alarm stands (review of 4f795175);
--   2. every drop of our health in the window (the vitals feed, which has no type) lies within 1 s of that
--      tick, and together they are no more than it. A later drop that no line explains (a bleed) is not the
--      lava's, also when a heal on the splash prompt made the first drop smaller (review of 4f795175);
--   3. our health now is above the escape line + one more tick of that size. Under it the alarm stands.
-- Anything not known (the escape line, our health) is "no": the alarm is as before. Returns true, the tick and its time.
function ataxiaBasher_lavaOnlyRate()
  local cutoff = getEpoch() - ataxiaBasher_dmgWindowSec
  local n, tick, tickAt = 0, 0, nil
  for _, s in ipairs(ataxiaBasher_incSamples) do
    if s[1] >= cutoff then
      if s[3] ~= true then return false end
      n, tick, tickAt = n + 1, s[2], s[1]
    end
  end
  if n ~= 1 then return false end
  local near = 0
  for _, s in ipairs(ataxiaBasher_dmgSamples) do
    if s[1] >= cutoff then
      if math.abs(s[1] - tickAt) > 1 then return false end
      near = near + s[2]
    end
  end
  if near > tick then return false end
  local SW = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
  local esc = SW and SW.escapeLine and tonumber(SW.escapeLine())
  local hp = tonumber(ataxiaBasher_safeHp())
  local max = tonumber(ataxia and ataxia.vitals and ataxia.vitals.maxhp)
  if not (esc and hp and hp > 0 and max and max > 0) then return false end
  if hp <= max * esc / 100 + tick then return false end
  return true, tick, tickAt
end

-- DOES THE RATE HOLD ANYTHING BUT ONE LAVA TICK? (2026-12-21, mnemosyne/009 S._noteRate.) Asked at the moment of the alarm, when the
-- vitals can be here and the splash's text not yet: so a drop of the last second may be the lava's, and every older drop, every typed hit
-- that is not a splash's tick, and a second tick are not. True: this alarm is real, whatever the window says later.
-- `since`: only what came from that time on (the arrival in a lava room: S.lavaStepOwns).
function ataxiaBasher_rateHasOther(since)
  local nowT = getEpoch()
  local cutoff, tickAt = math.max(nowT - ataxiaBasher_dmgWindowSec, tonumber(since) or 0), nil
  for _, s in ipairs(ataxiaBasher_incSamples) do
    if s[1] >= cutoff then
      if s[3] ~= true or tickAt then return true end
      tickAt = s[1]
    end
  end
  for _, s in ipairs(ataxiaBasher_dmgSamples) do
    if s[1] >= cutoff and math.abs(s[1] - (tickAt or nowT)) > 1 then return true end
  end
  return false
end

function ataxiaBasher_isDamageRateExtreme()
  if ataxiaBasher_lavaOnlyRate() then return false end -- our own lava tick is no rate (above)
  local rate, span = ataxiaBasher_incomingRate()
  if rate > 0 then
    local hp = ataxiaBasher_safeHp() or 0
    local ttl = tonumber(ataxiaBasher.dangerTTL) or 6
    if hp > 0 and (hp / rate) <= ttl then return true end
    -- Under Echo of Nemuritoaure the floor is 35%, not 0 (2026-12-14, mnemosyne/009 S.transfixAlarm). Here, the one
    -- owner of the alarm, so this handler's round, the swarm's and the hit and run agree on the same prompt.
    local SW = ataxia.mnemosyne and ataxia.mnemosyne.swarm
    if SW and SW.transfixAlarm and SW.transfixAlarm(hp, rate, span) then return true end
  end
  if #ataxiaBasher_dmgSamples < 2 then return false end
  local cutoff = getEpoch() - ataxiaBasher_dmgWindowSec
  local totalDmg = windowSum(ataxiaBasher_dmgSamples, cutoff)
  local threshold = (ataxia.vitals.maxhp or 5000) * 0.6
  return totalDmg >= threshold
end

-- Seconds of life left at the current incoming rate, or nil when nothing is hitting us.
-- Display/diagnostic use; the alarm above does its own arithmetic.
function ataxiaBasher_secondsToLive()
  local rate = ataxiaBasher_incomingRate()
  if rate <= 0 then return nil end
  local hp = ataxiaBasher_safeHp() or 0
  if hp <= 0 then return nil end
  return hp / rate
end

-- ============================================================================
-- Layered defense: percentage-based thresholds (backward-compatible)
-- ============================================================================
function ataxiaBasher_initThresholds()
  if not ataxiaBasher.fleeThresholdPct then
    if ataxiaBasher.fleeThreshold and ataxiaBasher.fleeThreshold > 100
       and ataxia.vitals.maxhp and ataxia.vitals.maxhp > 0 then
      ataxiaBasher.fleeThresholdPct = math.floor((ataxiaBasher.fleeThreshold / ataxia.vitals.maxhp) * 100)
    else
      ataxiaBasher.fleeThresholdPct = 25
    end
  end
  if not ataxiaBasher.shieldThresholdPct then ataxiaBasher.shieldThresholdPct = 40 end
  -- Seconds of projected life below which the damage watchdog trips (v4.7.243).
  if not ataxiaBasher.dangerTTL then ataxiaBasher.dangerTTL = 6 end
  if not ataxiaBasher.fleeRecoveryPct then ataxiaBasher.fleeRecoveryPct = 70 end
  if not ataxiaBasher.bloodMaidenBosses then
    ataxiaBasher.bloodMaidenBosses = {
      ["Rhuzios, the Mummy Lord"] = true,
      ["Underlord Seroth"] = true,
      ["Underlord Dreyvos"] = true,
    }
  end
  if not ataxiaBasher.safeRooms then
    ataxiaBasher.safeRooms = {
      ["The Alcazar"] = { room = 53454, recoveryPct = 100 },
    }
  end
end

-- `bash threshold <hp>` and `levi setup basher flee <hp>`. The code reads the PERCENTAGE. The health
-- number was read once, to make the first percentage, so a later change of the number did nothing at all
-- (v4.7.568). Both commands come here now and set the two together. Returns the percentage, or nil when
-- our maximum health is not known yet (then the number waits for ataxiaBasher_initThresholds).
function ataxiaBasher_setFleeHp(hp)
  hp = tonumber(hp)
  if not hp or hp <= 0 then return nil end
  ataxiaBasher.fleeThreshold = hp
  local max = tonumber(ataxia.vitals and ataxia.vitals.maxhp) or 0
  ataxiaBasher.fleeThresholdPct = max > 0 and math.max(1, math.min(95, math.floor(hp / max * 100))) or nil
  return ataxiaBasher.fleeThresholdPct
end

-- Returns: "attack", "shield", "flee", or "wait", and the reason (Stage 2 of the decision log,
-- docs/plans/decision-log.md). A QUERY: it records nothing; its consumer (attackRound) records the
-- reason. The reason is formatted only while a decision-log frame is open (whyText). Lua drops a
-- second return in `local x = f()` and in any argument but the last, so callers are unchanged.
function ataxiaBasher_dangerLevel()
  if ataxiaTemp.bashFlee then return "wait", "a flee is under way (waiting for 100% health)" end

  -- Health minus the numbness debt (v4.7.512). 0 is still "unknown": the debt never makes a 0.
  local hpp = ataxiaBasher_safeHpp() or 0
  if hpp == 0 then return "wait", "health unknown (0 on the prompt)" end
  local debtNote = (ataxia_numbDebtNote and ataxia_numbDebtNote()) or ""

  if ataxia.afflictions.aeon or ataxia.afflictions.paralysis or ataxia.afflictions.peace then
    return "wait", (ataxia.afflictions.aeon and "afflicted: aeon") or (ataxia.afflictions.paralysis and "afflicted: paralysis")
      or "afflicted: peace"
  end

  ataxiaBasher_initThresholds()

  -- A ROOM OF SHIELD-SAFE DENIZENS (v4.7.519): shield and hold instead of leaving, in every area.
  -- Before both flee arms, so neither the disengage nor `executeFlee` runs while such a stand holds.
  ataxiaBasher_noteShieldState()
  local safeStand = ataxiaBasher_safeStand(hpp)
  if safeStand then
    return safeStand, safeStand == "shield" and "a shield-safe stand: the shield is sent again"
      or "a shield-safe stand holds (every denizen here only hit the shield)"
  end

  -- THE MAGI REFLECTION STAND (basher/017, user 2026-11-28): one denizen hitting too hard -> cast
  -- reflection at me and heal, ahead of the flee, the swarm's disengage and the kite. It yields on
  -- its own (floor, a lethal hit) only to a path that can act (2026-11-30), or hands the room to the
  -- Magi kite when one more blow is too many, and then this function runs on as before.
  if ataxiaBasher_magiReflectHolds then
    local okR, holds = pcall(ataxiaBasher_magiReflectHolds, hpp)
    if okR and holds then return "attack", "the Magi reflection stand holds the room" end
  end

  local attackWhy = "no danger rule applies" -- the reason of the "attack" at the end (a local only)
  if ataxiaBasher_isNoFleeArea(gmcp.Room.Info.area) then
    -- No-flee area (World Tree, Mnemosyne): never run from the AREA -- but leaving the ROOM is
    -- both possible and the whole point of the swarm ladder.
    --
    -- THE MISSING BRANCH (v4.7.243): `hpp <= fleePct` lived only in the else-arm below, so at 5%
    -- HP in the tower this function returned "attack". That is how we came to swing Valafar at
    -- 1024 HP of an ~18,700 pool. Ask the swarm to leave the room; only if it actually can do we
    -- spend the round on that. A refusal (no validated route back) means fighting in place is
    -- genuinely the best available answer, and muting the basher there would be lethal -- so we
    -- deliberately fall through to the shield/attack tail rather than returning "wait".
    -- THE MAGI KITE (v4.7.530, mnemosyne/018): a Magi in the tower below the escape line casts,
    -- steps out and comes back instead of the disengage and the last stand. While it runs, the round
    -- is its hit; its moves are held by ataxiaTemp.magiKiteHold above. It answers false, with its
    -- reason said by the kite, in every other case, and the branch below runs unchanged.
    local K = ataxia.mnemosyne and ataxia.mnemosyne.magiKite
    if K and K.owns then
      local okK, owns = pcall(K.owns, hpp)
      if okK and owns then
        -- K.owns takes the kite's look first: a move it queued just now must not meet an attack's
        -- `queue addclearfull` on this very round (2026-11-30).
        if ataxiaTemp.magiKiteHold then return "wait", "the Magi kite's move waits in the queue" end
        return "attack", "the Magi kite owns the round"
      end
    end
    local fleePct = ataxiaBasher.fleeThresholdPct or 25
    local spiking = ataxiaBasher_isDamageRateExtreme()
    local noWay = "no swarm tactics loaded"
    local SW = ataxia.mnemosyne and ataxia.mnemosyne.swarm
    -- HIT AND RUN TAKES A DYING-FAST ALARM IN ITS ROOM (2026-12-01, mnemosyne/009 S.hitRunOwnsAlarm).
    -- At wade 30+, in a room where one attack took 4000 or more, one such attack trips the damage
    -- watchdog by itself. Above the escape line and the panic floor the swarm steps out with no hit,
    -- heals once next door and comes back (user: "Time for one sip and go back in"), instead of the
    -- disengage's 85%-and-cured recovery below. Ahead of the shed: the cycle's step out is the Roll
    -- Hide tumble when the boon is up. When the cycle cannot act it says why and this runs on as before.
    -- THE ONE EXPECTED TICK OF A PLANNED LAVA ROOM (v4.7.808, mnemosyne/009 S.lavaStepOwns): the way out is chosen and goes at the splash. No shed,
    -- no disengage, no shield, and no attack whose queue would wipe the move.
    if SW and SW.lavaStepOwns and hpp > fleePct and (spiking or (SW.dyingFastRecent and SW.dyingFastRecent())) then
      local okL, owns, fwd = pcall(SW.lavaStepOwns, hpp)
      if okL and owns then
        whyDecide("danger", "lava step", "%s%%: the one tick of the lava room we cross; out by %s", tostring(hpp), tostring(fwd))
        return "wait", whyText("the lava crossing goes on (out by %s)", tostring(fwd))
      end
    end
    if SW and SW.hitRunOwnsAlarm and hpp > fleePct
       and (spiking or (SW.dyingFastRecent and SW.dyingFastRecent())) then
      local okH, owns, hwhy = pcall(SW.hitRunOwnsAlarm, hpp)
      if okH and owns then
        whyDecide("danger", "hit and run", "%s%%: %s", tostring(hpp), tostring(hwhy))
        return "wait", whyText("the hit and run steps out first (%s)", tostring(hwhy))
      end
    end
    -- ONE OWNER AT THE PANIC (2026-11-30, the Dyissan death). This handler runs BEFORE the swarm's
    -- own vitals handler, and an attack round queued with equilibrium up runs at once. At the panic
    -- floor, or dying fast, a ready Roll Hide / Terror shed goes now (S.panicFirst, the swarm's own
    -- _maybePanic) and this round waits; no last stand starts behind it. When the shed is not ready,
    -- the disengage and the last stand below decide as before, and a stand that starts then owns the
    -- moment: the panic refuses while it holds (S.panicTumbleReady).
    if SW and SW.panicFirst then
      local okP, shed, shedWhy = pcall(SW.panicFirst, hpp)
      if okP and shed then
        whyDecide("danger", "panic first", "%s%%: %s -- no last stand and no attack", tostring(hpp), tostring(shedWhy))
        return "wait", whyText("the panic tumble owns the moment (%s)", tostring(shedWhy))
      end
    end
    -- DYING FAST OUTLIVES ONE HEAL (2026-11-30): within the swarm's dying-fast memory the disengage
    -- is still asked, so a heal bounce does not hand the round to an attack that takes the equilibrium.
    local dyingRecent, dyingAgo = false, nil
    if SW and SW.dyingFastRecent then
      local okD, r, ago = pcall(SW.dyingFastRecent)
      if okD and r then dyingRecent, dyingAgo = true, ago end
    end
    if hpp <= fleePct or spiking or dyingRecent then
      local S = SW
      if S and S.disengage then
        local ok, why = false, nil
        local cause = spiking and "incoming damage" or (hpp <= fleePct and ("HP " .. hpp .. "%"))
          or string.format("dying fast %.1fs ago", tonumber(dyingAgo) or 0)
        pcall(function() ok, why = S.disengage(cause .. debtNote) end)
        if ok then return "wait", whyText("the swarm disengages (%s)", tostring(why or "no reason given")) end
        -- SAY WHY (v4.7.513, "Silent gates"). The Seasone death (2026-11-23) printed "no way out"
        -- while the real reason was "the explorer is off". Throttled: this runs on every attack.
        noWay = why or "the swarm refused with no reason"
        -- THE KITE BEFORE "CANNOT LEAVE" (2026-11-30, the Tsol'dasi death). The disengage refused
        -- (there: "the explorer is off") and the round went to 11 staffcasts from 39% to 13%. A Magi
        -- kite needs no explorer: this danger stands in for its health line, and if it can act it owns
        -- the round. When it cannot, its reason joins the line (only a reason that is news: not
        -- "not a Magi").
        local kiteNote = ""
        if K and K.tryStart then
          -- opts.spike (death 2026-12-07_100338): a spike at or above the kite's end line keeps the cast (K.wanted).
          local okT, started = pcall(K.tryStart, hpp, cause .. ", and the swarm cannot leave (" .. noWay .. ")",
            spiking and { spike = true } or nil)
          if okT and started then
            if ataxiaTemp.magiKiteHold then
              return "wait", whyText("the Magi kite leaves first: %s and the swarm cannot leave (%s)", cause, noWay)
            end
            return "attack", whyText("the Magi kite owns the round: %s and the swarm cannot leave (%s)", cause, noWay)
          end
          local kw = ataxiaTemp.magiKiteWhyNot
          local cls = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
          if kw and type(cls) == "string" and cls:lower():find("magi", 1, true) == 1 then
            kiteNote = "; no kite: " .. tostring(kw)
          end
        end
        local nowT = (getEpoch and getEpoch()) or 0
        if noWay ~= ataxiaTemp.disengageNoWhy
            or (nowT - (tonumber(ataxiaTemp.disengageNoAt) or 0)) >= 5 then
          ataxiaTemp.disengageNoWhy, ataxiaTemp.disengageNoAt = noWay, nowT
          ataxiaEcho("DANGER: cannot leave this room -- " .. noWay .. kiteNote .. "." .. debtNote)
        end
      end
      attackWhy = whyText("a no-flee area, %s, and no way out (%s): fighting on",
        spiking and "extreme incoming damage" or ("health " .. tostring(hpp) .. "%"), noWay)
    end
    -- THE SWARM'S LADDER BEFORE OUR SWING (mnemosyne/009 S.ladderFirst): where its low-health rule has just opened the way out.
    if SW and SW.ladderFirst then
      local okF, first = pcall(SW.ladderFirst)
      if okF and first then return "wait", "the swarm's escape ladder goes first" end
    end
    -- THE LAST STAND (v4.7.486): no way out and one or two rounds from death -- shield and heal.
    local stand = ataxiaBasher_lastStand(hpp) -- v4.7.490: "shield", "wait" or nil
    if stand then
      return stand, stand == "shield"
        and whyText("the last stand: no way out (%s) at %s%%, shielding", noWay, tostring(hpp))
        or whyText("the last stand holds until %s%%", tostring(tonumber(ataxiaBasher.lastStandRelease) or 70))
    end
    -- Shield as a one-cycle guard on a spike. `canShield()` used to gate the ALARM itself, which
    -- made this branch unreachable in every real tower fight: it returns false whenever a room
    -- denizen is on the area target list, i.e. the normal case. It now gates only the shielding.
    if spiking then
      if ataxiaBasher_canShield and ataxiaBasher_canShield() and not ataxia.defences.shield then
        ataxiaEcho("DANGER: Extreme incoming damage in no-flee area! Shielding." .. debtNote)
        return "shield", "extreme incoming damage in a no-flee area"
      end
      -- Throttled: this is evaluated on the attack path, so an unthrottled echo prints for
      -- every round of a fight we have already decided to stand and fight (v4.7.253).
      local nowT = (getEpoch and getEpoch()) or 0
      if (nowT - (tonumber(ataxiaTemp.dangerEchoAt) or 0)) >= 5 then
        ataxiaTemp.dangerEchoAt = nowT
        -- v4.7.514 (the oryx death): with the weapon refused for both arms, "fighting on" was false.
        local armsOut = ataxiaBasher_weaponRefused and ataxiaBasher_weaponRefused()
        local doing = armsOut and "both arms out -- the weapon attack is refused, only battlerage and pet ride"
          or "fighting on"
        ataxiaEcho("DANGER: Extreme incoming damage in no-flee area -- not leaving (" .. noWay .. "), " .. doing .. "." .. debtNote)
      end
    end
  else
    local fleePct = ataxiaBasher.fleeThresholdPct or 25
    if hpp <= fleePct then return "flee", whyText("health %s%% at or under the flee line %s%%", tostring(hpp), tostring(fleePct)) end

    if ataxiaBasher_isDamageRateExtreme() then
      ataxiaEcho("DANGER: Extreme incoming damage rate detected! Fleeing." .. debtNote)
      return "flee", "extreme incoming damage rate"
    end
  end

  local shieldPct = ataxiaBasher.shieldThresholdPct or 40
  if hpp <= shieldPct and ataxiaBasher_canShield and ataxiaBasher_canShield() and not ataxia.defences.shield then
    return "shield", whyText("health %s%% at or under the shield line %s%%", tostring(hpp), tostring(shieldPct))
  end

  return "attack", attackWhy
end

-- ============================================================================
-- THE LAST STAND (v4.7.486)
-- ============================================================================
-- From a death (2026-11-10, tash'la warrior + interceptor, run 223): the Prey affix made every
-- denizen follow our one retreat, the retreat back was refused (85% and cured), and from 28% down
-- to 15% the only action left was another attack. `ataxiaBasher_canShield()` says no whenever a
-- target-list denizen is here and `noShieldBreak` does not name it -- in the tower, that is every
-- fight -- so the shield never went up. Sips and moss healed about 1,000 HP/s against 2,000 in;
-- a shield stops the 2,000. The last round was 4,592 into 4,592 health.
--
-- So: in a no-flee area, with no retreat the swarm can take, at critical health, shield even with
-- denizens here, and HOLD the attacks (an attack drops the shield) until health is back at
-- `lastStandRelease` (70%) or `LAST_STAND_MAX` seconds pass. A denizen that breaks the shield is
-- learned by name (`ataxiaBasher_onShieldLine`, trigger "Shield Broken By Denizen") and never
-- trusted with a last stand again; the denizen still had to spend a round to do it.
--
-- Critical = HP% at or below the swarm's `escapeAt` (35), or raw HP at or below its `panicHp`
-- (3000) -- the same two lines the escape ladder uses, so the shield goes up where the retreat
-- would have gone. `bash laststand off` turns it off.
local LAST_STAND_MAX = 30      -- seconds a last stand may hold the attacks
local LAST_STAND_RESEND = 3    -- seconds before a `touch shield` that did not take is sent again
local LAST_STAND_TRIES = 2     -- sends before a shield that never rises is given up (v4.7.490)
local LAST_STAND_COOLDOWN = 10 -- seconds after a stand gives up, or its shield breaks, before another

local function lastStandNow() return (getEpoch and getEpoch()) or os.time() end

-- A STAND STARTS A SAFE BAND UNDER ITS RELEASE (v4.7.663; review of v4.7.662). A stand starts at the escape line and
-- lets go at `lastStandRelease` (70) with no cooldown. The escape line can come close to the release: while health
-- is hidden it is at least 50, and Last Word adds one explosion (16 points at 13,000 health): 66, and more with a
-- bigger explosion. At or near the release the stand ended and started again on every prompt (`cq all` and
-- `touch shield` each time), and one sip crosses a band of a few points. So the START uses the line capped at
-- release - LAST_STAND_BAND. Only the start: the escape line itself (the ladder, the kite, the hit and run, the
-- tincture) keeps its full reserve, and the raw-health panic floor below is not capped.
local LAST_STAND_BAND = 15

function ataxiaBasher_lastStandCritical(hpp, forStart)
  local S = ataxia.mnemosyne and ataxia.mnemosyne.swarm
  local cfg = (S and S._cfg and S._cfg()) or {}
  local pct = (S and S.escapeLine and S.escapeLine()) or tonumber(cfg.escapeAt) or 35
  if forStart then pct = math.min(pct, (tonumber(ataxiaBasher.lastStandRelease) or 70) - LAST_STAND_BAND) end
  if (tonumber(hpp) or 100) <= pct then return true end
  local floor = (S and S.panicFloor and S.panicFloor()) or tonumber(cfg.panicHp) or 0
  local raw = ataxiaBasher_safeHp() -- minus the numbness debt (v4.7.512)
  return floor > 0 and raw ~= nil and raw > 0 and raw <= floor
end

-- Denizens that every player's copy knows as shield breakers (part of the lower-case name). Both
-- firestorm elementals broke the last stand's shield about 1 s after it rose (v4.7.587,
-- kb/raw/live/firestorm_elemental_deaths_2026-12-03.txt); each cost 3.12 s of equilibrium.
-- The three below touched a hammer tattoo at our shield: "A massive, translucent hammer rises out of a shade of nature's tattoo
-- and smashes your magical shield." (OURS: shade of nature 2026-12-11 09:51:18.388, 0.79 s after the last stand's shield rose, and
-- the stand held our attacks from 16.28 to 19.79; lich 2026-12-07 09:50:30.290 and 09:52:46.254; dream horror 2026-12-03 19:41:51.158).
-- Two more, each with its raw line: a robed dwarf (kb/raw/live/2026-12-15_tenderised_flesh_salve_death.txt 11:56:22.862) and a
-- hideous claw fiend (wades-raw 2026-12-21_094634 part 2, 11:23:37.201; its sentence "rises out of a hideous claw fiend's
-- tattoo and smashes your magical shield"). Two spawns of an affix (mnemosyne/017): an armoured Stormshaper (4 such lines, wades-raw
-- 2026-12-22_154314) and an elite Quisalis assassin (2, 2026-12-22_090406). Learned in the maintainer's save but with no raw line found: greater earth elemental,
-- unbound magma elemental, tash'la warrior, delosian guard (kb/mechanics/denizen-chase.md); those stay learned, not built in.
local SHIELD_BREAKERS = { "firestorm elemental", "shade of nature", "lich of nemuritoaure", "dream horror", "robed dwarf", "hideous claw fiend",
  "armoured stormshaper", "elite quisalis assassin" }

-- Does this denizen break shields: built in, or learned (saved)?
function ataxiaBasher_breaksShields(name)
  if type(name) ~= "string" then return false end
  local low = name:lower()
  for _, part in ipairs(SHIELD_BREAKERS) do
    if low:find(part, 1, true) then return true end
  end
  local known = ataxiaBasher.shieldBreakers
  return type(known) == "table" and known[low] ~= nil
end

-- DENIZENS WHOSE HITS PASS THE SHIELD, BY NAME (2026-12-11). A manifested nightmare's hits land through our tattoo
-- shield with no shield-break line (kb/mechanics/mnemosyne-affixes.md, "The manifested nightmare": the death of
-- 2026-11-20, kb/raw/logs/2026-11-20_mnemosyne-nightmare-death.txt). Learning it from two hits each time
-- (ataxiaBasher_lastStandHit) cost us again on 2026-12-11 (death record 2026-12-11_144044): the stand held our
-- attacks 14:39:02.9-09.7 while the nightmare sat at 62%, and spent two `touch shield` (2.29 s of equilibrium each).
-- A room with one of these is a shield-pass room from the start (ataxiaBasher_shieldPassHere): no stand, no
-- `touch shield`, and a running stand ends when one comes in (ataxiaBasher_lastStandHolding).
local SHIELD_PASSERS = { "manifested nightmare" }

-- Does this denizen's hit pass our shield (by name)?
function ataxiaBasher_passesShield(name)
  if type(name) ~= "string" then return false end
  local low = name:lower()
  for _, part in ipairs(SHIELD_PASSERS) do
    if low:find(part, 1, true) then return true end
  end
  return false
end

-- A denizen in the room whose hits pass our shield, or nil.
function ataxiaBasher_shieldPasserHere()
  if type(ataxia.denizensHere) ~= "table" then return nil end
  for _, name in pairs(ataxia.denizensHere) do
    if ataxiaBasher_passesShield(name) then return name end
  end
  return nil
end

-- A denizen in the room that breaks our shield.
function ataxiaBasher_shieldBreakerHere()
  if type(ataxia.denizensHere) ~= "table" then return nil end
  for _, name in pairs(ataxia.denizensHere) do
    if ataxiaBasher_breaksShields(name) then return name end
  end
  return nil
end

-- Can the swarm still take us out of this room? Then the retreat comes first.
local function lastStandRetreatOpen()
  local S = ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if not (S and S._enabled and S._enabled()) then return false end
  if S.state == "recovering" or (S.moveLocked and S.moveLocked()) then return true end
  local ok, ready = pcall(function() return S._escapeRouteReady and S._escapeRouteReady() end)
  return ok and ready == true
end

-- COULD A LAST STAND PROTECT US IN THIS ROOM NOW? (2026-12-14, review of mnemosyne/009 S._fledRefuses, which keeps us here
-- only for a stand.) Nil when it could, or when one is already on; else the reason not. The gates of
-- ataxiaBasher_lastStandWanted below without "can the swarm leave": that is the question its caller is answering, and asking
-- it here would be a loop. A gate added there is added here (test_escape_timing_2026_12_14.lua runs both on each). Side-effect-free,
-- except that ataxiaBasher_shieldPassHere forgets the room of an old pass.
function ataxiaBasher_lastStandCannot(hpp)
  if ataxiaBasher_lastStandLive() then return nil end
  if ataxiaBasher.lastStand == false then return "the last stand is off (bash laststand on)" end
  if not ataxiaBasher_isNoFleeArea() then return "not a no-flee area" end
  if ataxiaBasher_bravado() then return "Bravado: no shield" end
  if ataxiaBasher_tattoosDead() then return ataxiaBasher_tattoosWhy() end
  if ataxiaBasher_recklessRage() then return "Reckless Rage: no shield" end
  if ataxia.defences and ataxia.defences.shield then return "the shield is up with no stand on" end
  if not ataxiaBasher_lastStandCritical(hpp, true) then return "health is above the line where a stand starts" end
  local breaker = ataxiaBasher_shieldBreakerHere()
  if breaker then return breaker .. " breaks shields" end
  local pass, passer = ataxiaBasher_shieldPassHere()
  if pass then return passer and (passer .. ": its hits pass the shield") or "hits passed our shield in this room" end
  local cool = tonumber(ataxiaTemp and ataxiaTemp.lastStandCoolUntil)
  if cool and lastStandNow() < cool then return "a stand gave up, and the next one waits" end
  return ataxiaBasher_proneNoShield()
end

-- Should a NEW last stand start? Side-effect-free.
function ataxiaBasher_lastStandWanted(hpp)
  if ataxiaBasher.lastStand == false then return false end
  if not ataxiaBasher_isNoFleeArea() then return false end
  if ataxiaBasher_bravado() or ataxiaBasher_tattoosDead() or ataxiaBasher_recklessRage() then return false end
  if ataxia.defences and ataxia.defences.shield then return false end
  if not ataxiaBasher_lastStandCritical(hpp, true) then return false end -- true: the start's band under the release
  local breaker = ataxiaBasher_shieldBreakerHere()
  if breaker then return false, breaker .. " breaks shields" end
  local passer = ataxiaBasher_shieldPasserHere() -- 2026-12-11: known by name
  if passer then return false, passer .. ": its hits pass the shield" end
  if ataxiaBasher_shieldPassHere() then return false end -- 2026-11-20: hits came through it here
  if lastStandRetreatOpen() then return false end
  local cool = tonumber(ataxiaTemp and ataxiaTemp.lastStandCoolUntil)
  if cool and lastStandNow() < cool then return false end
  -- v4.7.521: last, so its reason is said only when a stand would otherwise start.
  local legs = ataxiaBasher_proneNoShield()
  if legs then return false, legs end
  return true
end

local function lastStandClear()
  ataxiaTemp.lastStandAt, ataxiaTemp.lastStandSentAt = nil, nil
  ataxiaTemp.lastStandSends, ataxiaTemp.lastStandUp = nil, nil
  ataxiaTemp.lastStandUpAt, ataxiaTemp.lastStandPassHits = nil, nil
  ataxiaTemp.lastStandBlockedAt, ataxiaTemp.lastStandBlockedRoom = nil, nil -- v4.7.514
  ataxiaTemp.lastStandBlockedBy, ataxiaTemp.lastStandBlockSaid = nil, nil
  ataxiaTemp.lastStandSafe, ataxiaTemp.lastStandSafeSaid = nil, nil -- v4.7.519
end

local function lastStandEnd(why, cool)
  lastStandClear()
  ataxiaTemp.lastStandCoolUntil = cool and (lastStandNow() + LAST_STAND_COOLDOWN) or nil
  ataxiaEcho("LAST STAND over (" .. why .. ") -- attacking.")
  whyDecide("danger", "last stand over", "%s%s", tostring(why), cool and ("; no new stand for " .. LAST_STAND_COOLDOWN .. " s") or "")
end

-- A DEATH ENDS THE STAND (2026-12-04). Only a basher round called lastStandEnd, and the death path turns
-- the basher off, so the fields stayed until the age bound (30 s, 120 s in a shield-safe room) and every
-- DIAGNOSE sender held for a stand that was over. Called by ataxiaBasher_onDeath (genrunning/001) on a
-- real death. No "attacking" echo: we are dead. Returns true when a stand was on.
function ataxiaBasher_lastStandForget(why)
  ataxiaTemp = ataxiaTemp or {}
  local was = ataxiaTemp.lastStandAt ~= nil
  lastStandClear()
  ataxiaTemp.shieldQueuedAt = nil
  ataxiaTemp.lastStandCoolUntil = nil
  if was then whyDecide("danger", "last stand over", "%s", tostring(why or "forgotten")) end
  return was
end

-- Is a last stand still on? Ends it at the release health, at LAST_STAND_MAX, or when a shield we
-- SAW go up is down again (broken). A shield that never went up is the caller's business
-- (ataxiaBasher_lastStand counts the tries), because until it rises the stand must keep holding.
function ataxiaBasher_lastStandHolding()
  ataxiaTemp = ataxiaTemp or {}
  local at = tonumber(ataxiaTemp.lastStandAt)
  if not at then return false end
  local nowT = lastStandNow()
  -- The same reading that started the stand (v4.7.512): a stand started on health minus the
  -- numbness debt and released on plain health would start and end on every round.
  local hpp = ataxiaBasher_safeHpp() or 0
  local release = tonumber(ataxiaBasher.lastStandRelease) or 70
  local shielded = ataxia.defences and ataxia.defences.shield
  if shielded then
    ataxiaTemp.lastStandUp = true
    ataxiaTemp.lastStandUpAt = ataxiaTemp.lastStandUpAt or nowT -- first seen up (see lastStandHit)
  end
  -- A DENIZEN WHOSE HITS PASS THE SHIELD IS HERE (2026-12-11): a manifested nightmare came in, or a kill made one,
  -- during the stand. The stand would hold our attacks behind a shield that cannot stop it, so it ends now, with
  -- the cooldown -- unless the shield blocked another denizen in this room in the last 10 s (the per-attacker
  -- rule of v4.7.514, as in ataxiaBasher_lastStandHit).
  local passer = ataxiaBasher_shieldPasserHere()
  if passer and not ataxiaBasher_shieldBlockedHere() then
    lastStandEnd(passer .. ": its hits pass the shield; no shield in this room", true)
    return false
  end
  -- IN A SHIELD-SAFE ROOM THE STAND HOLDS TO THE RECOVERY GATE (v4.7.519). The log of 2026-11-24:
  -- a savage boar and a fearsome lion hit only the shield for 6 s, the stand let go at 72%, and
  -- our attack dropped the shield. While every denizen here is shield-safe and no hit passed the
  -- shield in this stand, the release is the explorer's return gate (85% and cured), the cap is
  -- SHIELD_SAFE.STAND_MAX, and a broken shield still ends it. Otherwise the old rules below.
  local safe, safeWhy = ataxiaBasher_standSafeHold()
  if not safe and ataxiaTemp.lastStandSafe then
    -- The stand that REPLACED a retreat: an unsafe denizen came in (or a hit passed). Hand the
    -- round back to the ladder if it can leave; else this is an ordinary last stand from now on.
    ataxiaTemp.lastStandSafe = nil
    if not ataxiaBasher_isNoFleeArea() or lastStandRetreatOpen() then
      lastStandEnd(tostring(safeWhy) .. " -- back to the escape ladder")
      return false
    end
  end
  if safe then
    local ready, gate = ataxiaBasher_shieldSafeRecovered()
    local cap = tonumber(ataxiaBasher_SHIELD_SAFE.STAND_MAX) or LAST_STAND_MAX
    if ready then
      lastStandEnd("recovered in a shield-safe room: " .. gate)
    elseif (nowT - at) >= cap or (nowT - at) < 0 then
      lastStandEnd("held " .. cap .. "s in a shield-safe room")
    elseif ataxiaTemp.lastStandUp and not shielded then
      lastStandEnd("the shield is down", true)
    else
      if hpp >= release and not ataxiaTemp.lastStandSafeSaid then
        ataxiaTemp.lastStandSafeSaid = true
        ataxiaEcho("LAST STAND holds past " .. release .. "%: every denizen here is shield-safe ("
          .. tostring(safeWhy) .. ") -- attacks held until " .. gate .. ".")
      end
      return true
    end
    return false
  end
  if hpp >= release then
    lastStandEnd("health back to " .. hpp .. "%")
  elseif (nowT - at) >= LAST_STAND_MAX or (nowT - at) < 0 then
    lastStandEnd("held " .. LAST_STAND_MAX .. "s")
  elseif ataxiaTemp.lastStandUp and not shielded then
    lastStandEnd("the shield is down", true)
  else
    return true
  end
  return false
end

-- THE LAST STAND DECIDES THE ROUND (v4.7.490). Returns "shield" (send `touch shield`), "wait"
-- (build no attack round), or nil (no last stand: carry on).
--
-- From a death (2026-11-11, two errant frost elementals): v4.7.486 sent the shield and then, for
-- the 3 s resend window, answered "no last stand" -- so the danger check fell through to "attack",
-- and every attack sends `queue addclearfull`, which deleted the queued `touch shield`. The stand
-- printed, the shield never went up, and we bit and culled for 5 s until a 750 vapour killed us.
-- From the first send until the stand ends, nothing else may queue a round.
function ataxiaBasher_lastStand(hpp)
  ataxiaTemp = ataxiaTemp or {}
  local nowT = lastStandNow()
  if ataxiaTemp.lastStandAt and ataxiaBasher_lastStandHolding() then
    if ataxia.defences and ataxia.defences.shield then return "wait" end
    -- PRONE ON A BAD LEG WITH NO SHIELD UP (v4.7.521): the stand is refused, so the resend cannot
    -- work and the resend window would hold the attacks for nothing. End the stand (no cooldown:
    -- once a leg mends or we are up, a new stand may start at once) so the danger check and the
    -- swarm's ladder can move us -- the tumble needs no legs (v4.7.513). A shield that is already
    -- up is kept: being knocked down does not drop it, so that stand holds.
    local legs = ataxiaBasher_proneNoShield()
    if legs then
      lastStandEnd(legs)
      return nil
    end
    local since = nowT - (tonumber(ataxiaTemp.lastStandSentAt) or 0)
    if since >= 0 and since < LAST_STAND_RESEND then return "wait" end
    if (ataxiaTemp.lastStandSends or 0) >= LAST_STAND_TRIES then
      lastStandEnd("the shield did not go up after " .. LAST_STAND_TRIES .. " tries", true)
      return nil
    end
    ataxiaTemp.lastStandSentAt = nowT
    ataxiaTemp.lastStandSends = (ataxiaTemp.lastStandSends or 0) + 1
    ataxiaTemp.lastStandFlush = true
    whyDecide("danger", "last stand: shield again", "the shield is not up after %s s (try %s of %s)",
      tostring(LAST_STAND_RESEND), tostring(ataxiaTemp.lastStandSends), tostring(LAST_STAND_TRIES))
    return "shield"
  end
  local wanted, notWhy = ataxiaBasher_lastStandWanted(hpp)
  if not wanted then
    if notWhy then ataxiaBasher_shieldRefusedSay("no last stand -- " .. notWhy) end
    return nil
  end
  ataxiaTemp.lastStandAt, ataxiaTemp.lastStandSentAt = nowT, nowT
  ataxiaTemp.lastStandSends, ataxiaTemp.lastStandUp = 1, nil
  ataxiaTemp.lastStandBlockedAt, ataxiaTemp.lastStandBlockSaid = nil, nil -- v4.7.514: this stand's own
  ataxiaTemp.lastStandFlush = true
  -- A raised escape line says why (2026-12-11: Echo of Nemuritoaure, mnemosyne/009 S.escapeLineWhy).
  local S = ataxia.mnemosyne and ataxia.mnemosyne.swarm
  local lineWhy = S and S.escapeLineWhy and S.escapeLineWhy()
  ataxiaEcho("LAST STAND: " .. tostring(hpp) .. "% and no way out -- shielding, attacks held until "
    .. (tonumber(ataxiaBasher.lastStandRelease) or 70) .. "%" .. (lineWhy and (" (" .. lineWhy .. ")") or "") .. ".")
  whyDecide("danger", "last stand", "%s%% and no way out: shield, attacks held until %s%%%s", tostring(hpp),
    tostring(tonumber(ataxiaBasher.lastStandRelease) or 70), lineWhy and ("; " .. lineWhy) or "")
  return "shield"
end

-- WHY NO `cq all` AND NO DIAGNOSE MAY GO OUT NOW, or nil. The one rule of every automatic DIAGNOSE the
-- basher owns (trigger 348, ataxiaBasher_onConcentrateLine below; the round's DIAGNOSE in attackRound, ataxiaBasher_cqDiagnose for the
-- fire elemental triggers): the full escape predicate (ataxia_escapeOwnsEq, mnemosyne/009: a DIAGNOSE
-- spends the equilibrium the escape waits for), then the queued commands a `cq all` or an ADDCLEAR of
-- their queue would delete. NOT side-effect-free; each write is an owner's own bound: the prone-shield
-- check ends a hold that is over (ataxia_proneShieldHolding, ataxia/003: that is how its deadline works,
-- with its reason), ataxiaBasher_lastStandLive drops a stale shield-pass marker, and an erroring escape
-- check writes its run counters (`escapeErrSince`, `escapeErrLast`, `escapeErrSaid`; one echo when the
-- bound has passed).
--
-- A STAND IS A HOLD ONLY WHILE IT IS LIVE (2026-12-03): only lastStandEnd clears `lastStandAt`, and it
-- runs only in a basher round. After a death or with the basher off the field stays, and the callers
-- that are not basher rounds (the fire triggers, the auto-follow, 004's DIAGNOSE, which now asks
-- ataxiaBasher_queueOwnedWhy and so this reader) held for nothing.
-- ataxiaBasher_lastStandLive asks the round's own bounds without ending anything.
function ataxiaBasher_lastStandLive()
  local T = ataxiaTemp
  local at = T and tonumber(T.lastStandAt)
  if not at then return false end
  -- No test of ataxiaBasher.enabled: the bash key (keys/.../001_Bash.lua) runs the round with the autobasher
  -- off, and its stand must keep the hold. The age alone bounds a stand that no round ended (a death).
  local cap = LAST_STAND_MAX
  -- A stand in a shield-safe room has its own cap (lastStandHolding takes it from the flag or from
  -- ataxiaBasher_standSafeHold: an ordinary stand in a room where every denizen is shield-safe). The
  -- reader only reads (its one write drops a stale shieldPassRoom marker, which the round does too).
  local safeStand = T.lastStandSafe
  if not safeStand and ataxiaBasher_standSafeHold then
    local okS, s = pcall(ataxiaBasher_standSafeHold)
    safeStand = okS and s == true
  end
  if safeStand then
    cap = tonumber(ataxiaBasher_SHIELD_SAFE and ataxiaBasher_SHIELD_SAFE.STAND_MAX) or LAST_STAND_MAX
  end
  local age = lastStandNow() - at
  return age >= 0 and age < cap
end

ataxiaBasher_ESCAPE_ERROR_HOLD = 30  -- seconds an erroring escape check holds, then the sender goes
ataxiaBasher_ESCAPE_ERROR_GAP = 30   -- seconds between two errors that still count as one run of errors
ataxiaBasher_SHIELD_QUEUED_HOLD = 4  -- seconds a standing queued shield holds (it waits for equilibrium)
-- `attacksOnly`: the caller knows that the swarm hold only keeps attacks off, with nothing of ours in the queue
-- (mnemosyne/009 S._recoverHoldOnly, 2026-12-23). Every other reason still holds.
function ataxiaBasher_queueOwnedWhy(attacksOnly)
  ataxiaTemp = ataxiaTemp or {}
  local T = ataxiaTemp
  local nowT = (getEpoch and getEpoch()) or os.time()
  local standLive = ataxiaBasher_lastStandLive()
  if ataxia_escapeOwnsEq then
    local okE, owns, ownWhy, kind = pcall(ataxia_escapeOwnsEq)
    if not okE then
      -- An error is no answer: hold, and say why (a silent fail-open sent the `cq all`). BOUNDED
      -- (2026-12-04): an escape in flight lasts seconds, but a code fault errors on every call, and
      -- the hold had no end. After ataxiaBasher_ESCAPE_ERROR_HOLD s of errors in a row, one echo,
      -- and the senders go again until the check answers.
      -- In a row: an old first error with a long gap after it is a new run (one error at t=0 and the next
      -- at t=100, in a real escape, failed open at once). The gap is as long as the bound: with a shorter
      -- one, a fault that errors on every call and calls 6 s apart started a new run each time, and the
      -- hold had no end again (second review, 2026-12-04). Once the bound has passed (said), the run
      -- stays over until the check answers.
      if not T.escapeErrSaid and (not T.escapeErrLast or nowT - T.escapeErrLast > ataxiaBasher_ESCAPE_ERROR_GAP) then
        T.escapeErrSince, T.escapeErrSaid = nowT, nil
      end
      T.escapeErrLast = nowT
      if nowT - T.escapeErrSince < ataxiaBasher_ESCAPE_ERROR_HOLD then
        return "the escape check failed: " .. tostring(owns)
      end
      if not T.escapeErrSaid then
        T.escapeErrSaid = true
        ataxiaEcho("The escape check fails for " .. ataxiaBasher_ESCAPE_ERROR_HOLD
          .. " s (" .. tostring(owns) .. "): DIAGNOSE and cq all are no longer held by it.")
      end
      owns = nil
    else
      T.escapeErrSince, T.escapeErrSaid, T.escapeErrLast = nil, nil, nil
    end
    -- A "stand" answer from a stand that is not live is the stale field, not a queued shield.
    if owns and not (kind == "stand" and not standLive) then
      return "the escape owns the equilibrium: " .. tostring(ownWhy)
    end
  end
  -- PRONE: a freestand `stand` and `touch shield` wait in the queue (ataxia/003, the SLC auto-shield or
  -- the spike guard). A `cq all` deletes both, and the rounds then wait up to the hold's 9 s with no shield.
  if ataxia_proneShieldHolding and ataxia_proneShieldHolding() then
    return "a stand and a shield wait in the queue (prone-shield hold)"
  end
  local shielded = ataxia.defences and ataxia.defences.shield
  if standLive and not shielded then
    return "a last stand's shield is queued" -- the same as the predicate's "stand", without the swarm
  end
  local qAt = tonumber(T.shieldQueuedAt)
  if qAt and not shielded and nowT - qAt >= 0 and nowT - qAt < ataxiaBasher_SHIELD_QUEUED_HOLD then
    return "a shield is queued"
  end
  if T.swarmHold and not attacksOnly then return "a pull chain is queued"
  elseif T.phialHold then return "the phial tree and shield are queued"
  elseif T.dissectHold then return "a dissect is queued"
  elseif T.magiKiteHold then return "the Magi kite's step is queued"
  elseif T.bardComposeHold then return "a compose is in flight"
  end
  -- The Magi kite's cast phase (review 2026-12-04): its one cast waits in the queue for the equilibrium,
  -- and a `cq all` (a DIAGNOSE from the scald trigger, unknown_checks/005) deletes it.
  local K = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.magiKite
  if K and K.castReady then
    local okK, ready = pcall(K.castReady)
    if okK and ready then return "the Magi kite's one cast is due in the fight room" end
  end
  return nil
end

-- THE BASHING DIAGNOSE AT TWO OR MORE HIDDEN AFFLICTIONS (2026-12-04): the round's (attackRound) and 004's
-- (confirmedUnknownAff). Facts, from the Magi's decision logs and death records of 2026-12-03:
--   * 294 round DIAGNOSE picks that day, a median 3.46 s apart; only 17 (6%) were followed by a class cure
--     within 6 s. 190 picks came with equilibrium down and 19 prone, and 284 had a round with
--     `queue addclearfull` within 3 s (median 0.54 s). That round deleted the queued DIAGNOSE before it could
--     run (a `freestand` entry waits for balance, equilibrium and standing, kb/mechanics/balance-and-queueing.md),
--     so no answer came, `ataxia.afflictions.unknown` was never reset (only afflictionList, 004, resets it:
--     the game answers a DIAGNOSE with a full Char.Afflictions.List), and the round asked again after 3 s.
--     Of 205 picks within 15 s of the one before, the hidden count rose in 110, stayed in 76, fell in 19.
--     In the death records of that day, 22 of 37 picks had no "You are:" answer within 3.5 s.
--   * Server-side curing cures a hidden affliction BY NAME (a gmcp Remove with no Add before it, 2026-12-16), but
--     nothing read that until 2026-12-16, so the count only went up until an answer came. Since then the Remove
--     lowers it and the answer's text sets it (ataxia/022_Hidden_Afflictions.lua). The swarm's holds ask through
--     their own rule (mnemosyne/009 S._askHidden) when the hidden count is their only hold.
-- So: (1) ask only when the answer can change a decision (ataxiaBasher_diagnoseWorth); (2) at most one
-- DIAGNOSE per ataxiaBasher_DIAG_GAP s; (3) after a send, the round HOLDS (ataxiaBasher_diagnoseWaiting) until
-- the answer or ataxiaBasher_DIAG_WAIT_MAX s, so its own `queue addclearfull` cannot delete the DIAGNOSE (the
-- dispatcher-hold rule, .claude/AGENTS.md "Anything queued that is NOT an attack must hold the dispatcher").
-- The gap: one DIAGNOSE costs 0.70 to 0.85 s of equilibrium (OURS), a Magi cast 2.1 to 2.8 s (OURS, the same
-- records). At one per 8 s it takes at most about a tenth of our equilibrium, not the quarter it took at
-- 3.46 s; 8 s is also the swarm recovery's own re-ask (mnemosyne/009 S.RECOVER_DIAG). The wait: a queued
-- DIAGNOSE runs when equilibrium is back (at most 2.8 s, OURS) and the answer came 0.14 to 0.71 s after the
-- run in those records; 4 s covers both.
ataxiaBasher_DIAG_GAP = 8
ataxiaBasher_DIAG_WAIT_MAX = 4

local function diagNow() return (getEpoch and getEpoch()) or os.time() end
local function diagAff(k)
  local a = ataxia and ataxia.afflictions
  local v = a and a[k]
  if v == nil or v == false then return false end
  if type(v) == "number" then return v > 0 end
  return true
end

-- The decision that a DIAGNOSE answer can change, or nil and why none can. `hidden` is the hidden count.
-- Two decisions read afflictions that a hidden venom can be:
--   1. THE CLASS CURE (can(x)/003 ataxia_loadCureCommand, bashing only, v4.7.484): it fires at
--      ataxia_loadCureMin() afflictions a random cure can take, counted from the KNOWN ones. A DIAGNOSE helps
--      only when the cure can be used now, the known count is under the line, and known + hidden reaches it.
--   2. THE LOCK (can(x)/003 ataxia_lockStage / ataxia_lockComponents): asthma, slickness and anorexia are
--      venoms. With one or two known, one hidden venom can raise the stage: stage 1 (PRE-LOCK 2/3) starts the
--      lock retreat (mnemosyne/009 S._maybeLockRetreat) and the pre-lock cure order (ataxia_preLockEscalate),
--      stage 2 the lock break. With none known, two hidden would both have to be lock venoms.
-- Not here, and why: the recovery's wait (009 S._blockingAffs reads the hidden count) runs only while the
-- swarm recovers, and S._diagnose asks for itself then (S._askHidden when the hidden count is its only hold, the
-- third decision a DIAGNOSE can change, 2026-12-16, with the U-turn escapes and going back in); the escapes (009 S._legsOut, S._bound, S._armsOut)
-- read limb breaks, webs and binds, which come with their own lines, or the game's refusal line.
function ataxiaBasher_diagnoseWorth(hidden)
  hidden = tonumber(hidden) or tonumber(ataxia and ataxia.afflictions and ataxia.afflictions.unknown) or 0
  local cureWhy
  local min = (ataxia_loadCureMin and ataxia_loadCureMin()) or 3
  local known = (ataxia_randomCurableCount and ataxia_randomCurableCount()) or 0
  local okA, can = false, false
  if ataxia_canActive then okA, can = pcall(ataxia_canActive) end
  if not (okA and can) then
    cureWhy = "no class cure can be used now"
  elseif known >= min then
    cureWhy = string.format("the class cure is due on %d known afflictions already", known)
  elseif known + hidden < min then
    cureWhy = string.format("%d known + %d hidden stay under the class cure's %d", known, hidden, min)
  else
    return string.format("the class cure: %d known + %d hidden can reach %d", known, hidden, min)
  end
  local comps = 0
  if ataxia_lockComponents then
    local okL, c = pcall(ataxia_lockComponents)
    if okL and type(c) == "table" then comps = #c end
  end
  if comps >= 1 and comps <= 2 then
    return string.format("the lock: %d of asthma, slickness and anorexia known, and a hidden venom can be the next", comps)
  end
  local lockWhy = comps == 0 and "no lock affliction known" or "all three lock afflictions are known"
  return nil, cureWhy .. "; " .. lockWhy
end

-- Why a bashing DIAGNOSE may go now (the decision it serves), or nil and why not (nil, nil below two hidden:
-- nothing is wanted). `queueType` is the queue it goes into: a `freestand` one waits while we are prone, and
-- the round that would stand us is held behind it.
function ataxiaBasher_diagnoseAsk(queueType)
  local hidden = tonumber(ataxia and ataxia.afflictions and ataxia.afflictions.unknown) or 0
  if hidden < 2 then return nil, nil end
  ataxiaTemp = ataxiaTemp or {}
  local held = ataxiaBasher_queueOwnedWhy()
  if held then return nil, string.format("%d hidden afflictions, but %s", hidden, held) end
  local nowT = diagNow()
  local at = tonumber(ataxiaTemp.diagAskedAt)
  if at and nowT - at >= 0 and nowT - at < ataxiaBasher_DIAG_GAP then
    return nil, string.format("%d hidden afflictions, but a DIAGNOSE went out %.1f s ago (one per %d s)",
      hidden, nowT - at, ataxiaBasher_DIAG_GAP)
  end
  local worth, whyNot = ataxiaBasher_diagnoseWorth(hidden)
  if not worth then
    return nil, string.format("%d hidden afflictions, but no answer can change a decision: %s", hidden, tostring(whyNot))
  end
  if queueType == "freestand" and diagAff("prone") then
    return nil, string.format("%d hidden afflictions, but prone: a freestand DIAGNOSE waits until we stand (the round stands us first)", hidden)
  end
  return worth
end

-- A bashing DIAGNOSE went into the queue: stamp the gap and hold the round for its answer. `queueType` is
-- the queue it went into: "freestand" from the round; nil is 004 confirmedUnknownAff's `queue add free
-- diagnose`, so nil means "free". The queue decides which ADDCLEAR deletes it (ataxiaBasher_diagnoseNoteSent).
function ataxiaBasher_diagnoseSent(queueType)
  ataxiaTemp = ataxiaTemp or {}
  local nowT = diagNow()
  ataxiaTemp.diagAskedAt = nowT
  ataxiaTemp.diagWaitUntil = nowT + ataxiaBasher_DIAG_WAIT_MAX
  ataxiaTemp.diagQueue = queueType or "free"
end

-- The answer came (004 afflictionList: the game's full Char.Afflictions.List): the round goes on.
function ataxiaBasher_diagnoseAnswered()
  if ataxiaTemp then ataxiaTemp.diagWaitUntil, ataxiaTemp.diagQueue = nil, nil end
end

-- THE WAIT ENDS WHEN ITS DIAGNOSE IS DELETED (2026-12-04 review). A queued DIAGNOSE that a later line
-- deletes never answers, and the rounds waited the whole ataxiaBasher_DIAG_WAIT_MAX for nothing. A line
-- deletes it when it is `cq all` / `clearqueue all`, a `queue addclearfull`, or a `queue addclear <q>` or `clearqueue <q>` of
-- the DIAGNOSE's own queue (ADDCLEAR empties only its own queue, kb/mechanics/balance-and-queueing.md;
-- `queue addclear eq ...` leaves a `free` or `freestand` DIAGNOSE alone). Pure.
function ataxiaBasher_diagnoseLineDeletes(line, q)
  if type(line) ~= "string" then return false end
  local low = line:lower()
  if low:find("^%s*cq%s+all") or low:find("^%s*clearqueue%s+all") then return true end
  local full = low:match("^%s*queue%s+addclearfull(.?)")
  if full and (full == "" or full:find("%s")) then return true end
  local aq = low:match("^%s*queue%s+addclear%s+(%a+)") or low:match("^%s*clearqueue%s+(%a+)") or low:match("^%s*cq%s+(%a+)")
  return aq ~= nil and aq == (q or "free")
end

-- Ends the wait, with one record (who deleted it, or why it is over). True when a wait was on.
function ataxiaBasher_diagnoseEnd(why)
  local T = ataxiaTemp
  if not (T and T.diagWaitUntil) then return false end
  T.diagWaitUntil, T.diagQueue = nil, nil
  whyDecide("diagnose", "hold", "the DIAGNOSE wait ends: %s -- the rounds go on", tostring(why))
  return true
end

-- Every sender of a line that can delete a queued DIAGNOSE calls this after its send (basher/001 and
-- mnemosyne/009: the round, the shield, the mindseye, the rescues, the flee, the swarm's moves, its
-- reset and its escapes). The senders in other files that do not, and the bound that covers them, are
-- in .claude/projects/basher/README.md, "The bashing DIAGNOSE". True when it ended the wait.
function ataxiaBasher_diagnoseNoteSent(line, who)
  -- A Songstep dance queued by the game is deleted by the same lines (basher/002, 2026-12-15).
  if ataxiaBasher_bardDanceNoteSent then pcall(ataxiaBasher_bardDanceNoteSent, line, who) end
  -- So is a one-shot piece of the class's round that the game holds (basher/002 pieceDue, v4.7.809).
  if ataxiaBasher_piecesNoteSent then pcall(ataxiaBasher_piecesNoteSent, line, who) end
  local T = ataxiaTemp
  if not (T and T.diagWaitUntil) then return false end
  if not ataxiaBasher_diagnoseLineDeletes(line, T.diagQueue) then return false end
  return ataxiaBasher_diagnoseEnd(string.format("%s deleted the queued DIAGNOSE (%s)", tostring(who or "a send"), line))
end

-- Why the round waits for a queued DIAGNOSE, or nil. At the bound the wait ends with one record.
function ataxiaBasher_diagnoseWaiting()
  local T = ataxiaTemp
  local u = tonumber(T and T.diagWaitUntil)
  if not u then return nil end
  local nowT = diagNow()
  if nowT < u and nowT >= u - ataxiaBasher_DIAG_WAIT_MAX then
    -- The reason is true on both paths (2026-12-07 review, CM3). The bash alias (ataxia/003) deletes nothing with
    -- its `queue add`, but whether a `free` entry runs before the `freestand` DIAGNOSE is owed game line 4.
    local alias = ataxiaBasher_bashMode and ataxiaBasher_bashMode() == "alias"
    return string.format("a queued DIAGNOSE waits for its answer (%.1f s left): %s", u - nowT,
      alias and "on the alias path whether our free entry runs before it is owed (game line 4)"
        or "a round's addclearfull would delete it")
  end
  T.diagWaitUntil, T.diagQueue = nil, nil
  whyDecide("diagnose", "hold", "no answer to the DIAGNOSE in %d s: the rounds go on", ataxiaBasher_DIAG_WAIT_MAX)
  return nil
end

-- THE WAIT HOLDS ONLY AN ORDINARY ROUND (2026-12-04 review). Asked by ataxiaBasher_assembleAttack BELOW its
-- rescues (the wand of reflection, Maran, the Magi reflection stand), which go whatever the wait says, and
-- never for a round that carries a pull's hit (mnemosyne/009 S.pullHitPending): that round is the pull's,
-- the hit and run's first hit, and its step out rides it. The pull's arm gives up after 2.5 s
-- (PULL_ARM_TIMEOUT, 009) and steps out with no hit, so a 4 s hold turned every pull started inside the
-- wait into a plain step out. Those rounds delete the DIAGNOSE, and their send ends the wait
-- (ataxiaBasher_diagnoseNoteSent). The escapes are not rounds: the swarm sends them, and a DIAGNOSE wait
-- never holds them. The reason an ordinary round waits, or nil.
function ataxiaBasher_diagnoseRoundHold()
  local SW = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if SW and SW.pullHitPending then
    local okP, pull = pcall(SW.pullHitPending)
    if okP and pull then return nil end
  end
  return ataxiaBasher_diagnoseWaiting()
end

-- `cq all` + DIAGNOSE from a trigger (the greater fire elemental's scald and ablaze lines, unknown_checks
-- 005 and 006). They sent the `diag` alias (`cq all;diagnose`) with no look at the queue: in the tower a
-- scald deleted a queued last-stand shield or escape exactly as trigger 348 did in the Tsol'dasi death.
-- Held by ataxiaBasher_queueOwnedWhy, with a decision row and a throttled echo. Returns true when it sent,
-- else false and the reason.
local CQ_DIAGNOSE_SAY_GAP = 5 -- seconds between two echoes of the same hold
function ataxiaBasher_cqDiagnose(source)
  ataxiaTemp = ataxiaTemp or {}
  local T = ataxiaTemp
  local held = ataxiaBasher_queueOwnedWhy()
  if not held then
    send("cq all") -- two sends: a `;` chain is split by Mudlet anyway (trap sheet)
    ataxiaBasher_diagnoseNoteSent("cq all", tostring(source))
    send("diagnose")
    if ataxia_decision then ataxia_decision("diagnose", "sent", tostring(source) .. ": cq all, then DIAGNOSE") end
    return true
  end
  local why = tostring(source) .. ": no cq all and no DIAGNOSE: " .. held
  if ataxia_decision then ataxia_decision("diagnose", "hold", why) end
  local nowT = (getEpoch and getEpoch()) or os.time()
  -- Throttled on the held REASON, not the source: the scald and the ablaze line name themselves
  -- differently, and one hold is one echo per CQ_DIAGNOSE_SAY_GAP whichever line asked.
  if T.cqDiagnoseSaid ~= held or (nowT - (tonumber(T.cqDiagnoseSaidAt) or 0)) >= CQ_DIAGNOSE_SAY_GAP then
    T.cqDiagnoseSaid, T.cqDiagnoseSaidAt = held, nowT
    -- After the trigger pass: the asking line can be deleted in the same pass (trigger 348 deletes its
    -- own line, and the gag Denizen Clean-up 2 deletes the scald and ablaze lines since v4.7.608), and
    -- an echo made during the pass goes with it. Same reason as proneHoldSay (003).
    local text = "DIAGNOSE held -- " .. why .. "."
    if tempTimer then
      tempTimer(0, function() if ataxiaEcho then ataxiaEcho(text) end end)
    elseif ataxiaEcho then
      ataxiaEcho(text)
    end
  end
  return false, held
end

-- "You are already concentrating on regaining equilibrium." (trigger 348, Basher Lines). The game's
-- answer when SSC sends CONCENTRATE (the cure of disrupted) while we already are concentrating: SSC
-- believes we are disrupted. The trigger hides the line and, while bashing, sent `cq all;diagnose`
-- (since the import of 2026-01-30; the commit says no more): the DIAGNOSE corrects SSC's belief, and
-- the `cq all` lets it run first. Kept for that case (YOUR choice, 2026-11-30: the reason is not
-- written anywhere and only the live game can show that a narrower clear works).
--
-- THE TSOL'DASI DEATH (2026-11-30 11:12, kb/raw/live/tsoldasi_mystic_death_2026-11-30.txt). Blackout
-- went, 004_Aff_gains_losses sent `curing predict disrupted` (equilibrium was down), SSC concentrated,
-- and this line came twice, 0.3 and 1.1 s after the last stand queued `touch shield` at 13%: each
-- `cq all` deleted the queued shield, and each DIAGNOSE spent 0.78 s (OURS) of the equilibrium the
-- shield waited for. Slain 1.5 s later, the shield never up.
-- Now: NOTHING while an escape, a tumble, a retreat or a last stand's shield owns the equilibrium
-- (ataxia_escapeOwnsEq, mnemosyne/009), or while a queue hold of the round guards a queued command
-- (the pull chain, the phial tree and shield, the dissect, the kite's step, a compose). Either way
-- one decision row and one echo (throttled: the line can come every half second). Returns what it
-- did: "sent" or "held", and the reason.
local CONCENTRATE_SAY_GAP = 5 -- seconds between two echoes of the same outcome
function ataxiaBasher_onConcentrateLine()
  if not (ataxiaBasher and ataxiaBasher.enabled) then return nil, "the basher is off" end
  ataxiaTemp = ataxiaTemp or {}
  local T = ataxiaTemp
  local held = ataxiaBasher_queueOwnedWhy()
  -- The equilibrium watch's own CONCENTRATE met one already running (2026-12-07, ataxia/014): SSC's belief
  -- is not wrong then, and a `cq all` would wipe the queued step or attack for nothing.
  if not held and ataxia_eqWatchSentRecently and ataxia_eqWatchSentRecently(3) then
    held = "the equilibrium watch sent that CONCENTRATE, SSC has nothing to correct"
  end
  local outcome = held and "held" or "sent"
  if not held then
    send("cq all") -- two sends: a `;` chain is split by Mudlet anyway (trap sheet)
    ataxiaBasher_diagnoseNoteSent("cq all", "the concentrate line (trigger 348)")
    send("diagnose")
  end
  local why = held and ("no cq all and no DIAGNOSE: " .. held)
    or "SSC concentrates while we already are: cq all, then DIAGNOSE corrects its belief"
  if ataxia_decision then ataxia_decision("concentrate", outcome, why) end
  local nowT = (getEpoch and getEpoch()) or os.time()
  if T.concentrateSaid ~= why or (nowT - (tonumber(T.concentrateSaidAt) or 0)) >= CONCENTRATE_SAY_GAP then
    T.concentrateSaid, T.concentrateSaidAt = why, nowT
    -- After the pass: the trigger deleted its own line (the "echo in a deleted line's pass" pitfall).
    local msg = "\n<yellow>[CONCENTRATE]<reset> " .. why .. "."
    if tempTimer then tempTimer(0, function() cecho(msg) end) else cecho(msg) end
  end
  return outcome, why
end

-- A line that names our magical shield. If it starts with the name of a denizen in the room, that
-- denizen broke it: remember the name. Our own actions ("Your movement causes...", "Your action
-- causes..."), a hit that rebounds off it, and players (not in denizensHere) are ignored.
-- Sample: "A small brown lemming rips apart your magical shield defence with its claws."
-- The name can also stand inside the line (v4.7.587), then only with a word that says it broke:
--   "Your shield breaks into shimmering shards as a scorching-hot gale blows out of an unbound firestorm elemental."
--   "Spinning violently, an errant firestorm elemental crashes into you, exploding your magical shield in a burst of"
--   "A massive, translucent hammer rises out of a shade of nature's tattoo and smashes your magical shield." (2026-12-14)
-- The last one as the whole phrase: "smash" alone also stands in knights' blows ("swings her shield around, smashing your temple").
local SHIELD_BROKE_WORDS = { "explod", "shatter", "shards", "breaks", "smashes your magical shield" }
function ataxiaBasher_onShieldLine(text)
  if type(text) ~= "string" or text == "" then return end
  if text:find("rebounds off", 1, true) then return end
  if text:find("^You") and not text:find("^Your shield breaks") then return end
  if type(ataxia.denizensHere) ~= "table" then return end
  local low = text:lower()
  local broke = false
  for _, w in ipairs(SHIELD_BROKE_WORDS) do broke = broke or low:find(w, 1, true) ~= nil end
  local best
  for _, name in pairs(ataxia.denizensHere) do
    if type(name) == "string" and name ~= "" then
      local n = name:lower()
      local named = low:sub(1, #n) == n or (broke and low:find(n, 1, true) ~= nil)
      if named and (not best or #n > #best) then best = n end
    end
  end
  if not best then return end
  -- v4.7.519: the shield record too, so the denizen is never shield-safe (defined below).
  if ataxiaBasher_noteShieldBroke then ataxiaBasher_noteShieldBroke(best, "a shield-break line") end
  ataxiaBasher.shieldBreakers = ataxiaBasher.shieldBreakers or {}
  local first = ataxiaBasher.shieldBreakers[best] == nil
  ataxiaBasher.shieldBreakers[best] = os.time()
  if first then
    ataxiaEcho("Learned: " .. best .. " breaks shields -- no last stand against it ('bash laststand forget "
      .. best .. "' to undo).")
  end
end

-- ============================================================================
-- HITS THROUGH THE SHIELD END THE STAND (2026-11-20, manifested nightmare)
-- ============================================================================
-- The shield rose and the nightmare kept landing: psychic 3413, cutting 1001, cold 2925/2755/2805,
-- psychic 1659 (the kill), each with its `Health lost:` line and no shield-break line at all, so
-- `ataxiaBasher_onShieldLine` learned nothing and the shield read "up" to the end. The stand then
-- held every attack waiting for 70% that ~1,390 HP/s in against ~920 healed could never give, with
-- the nightmare at 37%. A `Health lost` of a blockable type while the shield is up means the
-- shield is not stopping this denizen: after SHIELD_PASS_HITS of them the stand ends (with the
-- cooldown) and the ROOM is remembered, so no new stand and no other `touch shield` is spent here.
-- `unblockable` (our own retching, Health lost: 2086) and `raw` (bleeding) never count: a shield
-- does not stop those from anyone. A hit within SHIELD_SETTLE of first seeing the shield up does
-- not count either: it can be the same packet as the shield line, landed before it rose.
local SHIELD_PASS_HITS = 2
local SHIELD_SETTLE = 0.5
local SHIELD_NEVER_STOPS = { unblockable = true, raw = true }
local SHIELD_BLOCK_WINDOW = 10 -- seconds a blocked attack keeps the shield "useful here" (v4.7.514)

local function roomNum()
  local info = gmcp and gmcp.Room and gmcp.Room.Info
  return info and info.num
end

-- Is this the room where hits passed our shield? Session memory (ataxiaTemp), forgotten when we
-- are in another room or the basher is off -- the read clears it, so a stale entry cannot linger.
-- 2026-12-11: also TRUE (second value: its name) while a denizen whose hits pass the shield by name
-- is here (ataxiaBasher_shieldPasserHere), so every reader -- the last stand, ataxiaBasher_canShield
-- (the danger level's shield), the shield-safe stand and the swarm's bound -- agrees from the start.
function ataxiaBasher_shieldPassHere()
  ataxiaTemp = ataxiaTemp or {}
  local room = ataxiaTemp.shieldPassRoom
  if room ~= nil then
    if not (ataxiaBasher and ataxiaBasher.enabled) or roomNum() ~= room then
      ataxiaTemp.shieldPassRoom = nil
    else
      return true
    end
  end
  local passer = ataxiaBasher_shieldPasserHere()
  if passer then return true, passer end
  return false
end

-- Did our shield block a denizen's attack in this room within SHIELD_BLOCK_WINDOW (v4.7.514), and is that
-- denizen still here? Stamped only during a running stand (ataxiaBasher_onShieldBlocked). Second value: the
-- seconds since the block. THE BLOCKED DENIZEN MUST STILL BE HERE (review of v4.7.662): when it died (a kill
-- that makes a nightmare) or left, the shield blocks nothing in the room, and the stand held our attacks up to
-- 10 s against a lone nightmare. A blocker whose name was not read counts as any denizen here that is not a
-- shield-passer (ataxiaBasher_passesShield).
function ataxiaBasher_shieldBlockedHere()
  local bAt = tonumber(ataxiaTemp and ataxiaTemp.lastStandBlockedAt)
  if not bAt then return false end
  local since = lastStandNow() - bAt
  if not (since >= 0 and since < SHIELD_BLOCK_WINDOW and ataxiaTemp.lastStandBlockedRoom == roomNum()) then
    return false
  end
  local by = ataxiaTemp.lastStandBlockedBy
  local byKey = (type(by) == "string" and by ~= "" and ataxiaBasher_mobKey) and ataxiaBasher_mobKey(by) or nil
  for _, name in pairs(ataxia.denizensHere or {}) do
    if type(name) == "string" and not ataxiaBasher_passesShield(name)
      and (byKey == nil or ataxiaBasher_mobKey(name) == byKey) then
      return true, since
    end
  end
  return false
end

-- Called by trigger "Health Lost By Type" for every `Health lost: N (type).` line. Returns a reason
-- string for every outcome (no silent gates); "ended" when it ended the stand.
function ataxiaBasher_lastStandHit(amount, dtype)
  ataxiaTemp = ataxiaTemp or {}
  if not tonumber(ataxiaTemp.lastStandAt) then return "no last stand" end
  if not (ataxia.defences and ataxia.defences.shield) then return "our shield is not up" end
  local kind = tostring(dtype or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if SHIELD_NEVER_STOPS[kind] then return "a shield never stops " .. kind .. " damage" end
  local nowT = lastStandNow()
  local upAt = tonumber(ataxiaTemp.lastStandUpAt)
  if not upAt then
    ataxiaTemp.lastStandUpAt = nowT
    return "the shield was only now seen up"
  end
  if (nowT - upAt) < SHIELD_SETTLE then return "inside the settle window of the shield" end
  ataxiaTemp.lastStandPassHits = (ataxiaTemp.lastStandPassHits or 0) + 1
  -- v4.7.519: a stand that REPLACED a retreat (a shield-safe room) ends on the first hit through
  -- the shield when the ladder can still leave; the room is barred like any shield-pass room.
  if ataxiaTemp.lastStandSafe then
    ataxiaTemp.lastStandSafe = nil
    if not ataxiaBasher_isNoFleeArea() or lastStandRetreatOpen() then
      ataxiaTemp.shieldPassRoom = roomNum()
      lastStandEnd("a " .. kind .. " hit passed the shield in a shield-safe room -- back to the escape ladder", true)
      return "ended"
    end
  end
  if ataxiaTemp.lastStandPassHits < SHIELD_PASS_HITS then
    return "hit " .. ataxiaTemp.lastStandPassHits .. " of " .. SHIELD_PASS_HITS .. " through the shield"
  end
  -- THE SHIELD IS PER MOB (v4.7.514). The oryx death (2026-11-24): an ochre-necked oryx's charge
  -- passed the shield (1020 + 1207 physical cutting), while the diamond-back rattlesnake in the same
  -- room "hurls itself against your shield in a futile attempt to harm you." Two pass hits ended
  -- the stand, our next attack dropped the shield, and the rattlesnake's trips then landed 1586,
  -- 1254 and 1406. A shield that blocked an attack in this room within SHIELD_BLOCK_WINDOW is still
  -- doing work, so pass hits do not end the stand (the cap, the release health and a broken shield
  -- still do). Stamped by ataxiaBasher_onShieldBlocked (trigger "Shield Blocked By Denizen").
  -- v4.7.662 review: one reader, which also needs the blocked denizen still in the room.
  local blocked, bSince = ataxiaBasher_shieldBlockedHere()
  if blocked then
    local why = kind .. " hits pass the shield, but it blocked "
      .. tostring(ataxiaTemp.lastStandBlockedBy or "a denizen") .. " here "
      .. string.format("%.1f", bSince) .. "s ago -- the stand holds"
    if not ataxiaTemp.lastStandBlockSaid then
      ataxiaTemp.lastStandBlockSaid = true
      ataxiaEcho("LAST STAND holds: " .. why .. ".")
    end
    return why
  end
  ataxiaTemp.shieldPassRoom = roomNum()
  lastStandEnd(kind .. " hits pass the shield; no shield in this room", true)
  return "ended"
end

-- Leaving the room forgets it at once (the read above is the backstop). Killed on reload.
if ataxiaTemp and ataxiaTemp.shieldPassRoomHandler and killAnonymousEventHandler then
  pcall(killAnonymousEventHandler, ataxiaTemp.shieldPassRoomHandler)
end
if registerAnonymousEventHandler then
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.shieldPassRoomHandler = registerAnonymousEventHandler("gmcp.Room.Info", function()
    if ataxiaTemp.shieldPassRoom ~= nil and roomNum() ~= ataxiaTemp.shieldPassRoom then
      ataxiaTemp.shieldPassRoom = nil
    end
  end)
end

-- A DENIZEN'S ATTACK THAT OUR SHIELD STOPPED (v4.7.514). Called by trigger "Shield Blocked By
-- Denizen" on "<denizen> hurls itself against your shield in a futile attempt to harm you." (the
-- line follows `touch shield` in kb/raw/logs/2026-08-19_leviticus_blademaster-vs-sentinel_loss_Sentinel.txt).
-- Since v4.7.519 every such line is learned into the saved shield record first (the line itself
-- proves the shield up and this denizen stopped), stand or not. Only a running last stand with the
-- shield up stamps the room for ataxiaBasher_lastStandHit. Returns a reason for every outcome.
function ataxiaBasher_onShieldBlocked(who)
  ataxiaTemp = ataxiaTemp or {}
  local learned = ataxiaBasher_noteShieldBlock(who)
  ataxiaTemp.shieldUpSeenAt = ataxiaTemp.shieldUpSeenAt or lastStandNow()
  if not tonumber(ataxiaTemp.lastStandAt) then return "no last stand (" .. learned .. ")" end
  if not (ataxia.defences and ataxia.defences.shield) then return "our shield is not up (" .. learned .. ")" end
  ataxiaTemp.lastStandBlockedAt = lastStandNow()
  ataxiaTemp.lastStandBlockedRoom = roomNum()
  ataxiaTemp.lastStandBlockedBy = (type(who) == "string" and who ~= "") and who:lower() or nil
  return "blocked"
end

-- ============================================================================
-- SHIELD-SAFE DENIZENS (v4.7.519)
-- ============================================================================
-- The maintainer (2026-11-24): "there are some mobs who cannot break shields... this has to be
-- tracked so we know when to touch shield instead of running". The log
-- (kb/raw/live/mnemosyne-shield-safe-mobs_2026-11-24.txt): a savage boar and a fearsome lion hurled
-- themselves against our shield for 6 s and did nothing; the stand let go at 72% and our attack
-- dropped the shield.
--
-- THE RECORD, saved with ataxiaBasher: ataxiaBasher.shieldRecord[key] = { blocked = n, broke = n }.
-- `key` is ataxiaBasher_mobKey(name): lower case, trimmed, one leading "a ", "an " or "the " cut,
-- so the trigger's "A savage boar" and the room list's "a savage boar" are one key. A missing table
-- or entry reads as zero, so the new key needs no migration.
--   blocked  +1 per "<denizen> hurls itself against your shield" (trigger 030, ataxiaBasher_onShieldBlocked)
--   broke    +1 per shield-break line naming it (trigger 029, ataxiaBasher_onShieldLine), or per
--            blockable `Health lost:` with our shield up that can be laid on it (ataxiaBasher_shieldHit)
-- SHIELD-SAFE: blocked >= MIN_BLOCKED and broke <= MAX_BROKE, and not on the old shieldBreakers list.
ataxiaBasher_SHIELD_SAFE = {
  MIN_BLOCKED = 2,  -- blocked attacks before a denizen is trusted
  MAX_BROKE = 0,    -- one proven hit through the shield and it is never safe
  STAND_MAX = 120,  -- seconds a stand in a shield-safe room may hold (LAST_STAND_MAX is 30)
  RECOVER_PCT = 85, -- the release health when the swarm is not loaded (its returnAt otherwise)
  LOOK_BACK = 4,    -- buffer lines read back from a `Health lost:` line to find its attack line
}
local SHIELD_SAFE = ataxiaBasher_SHIELD_SAFE

function ataxiaBasher_mobKey(name)
  if type(name) ~= "string" then return nil end
  local k = name:lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("%.$", "")
  k = k:gsub("^an? ", "", 1):gsub("^the ", "", 1)
  if k == "" then return nil end
  return k
end

local function shieldRec(key)
  if type(ataxiaBasher.shieldRecord) ~= "table" then ataxiaBasher.shieldRecord = {} end
  local r = ataxiaBasher.shieldRecord[key]
  if type(r) ~= "table" then r = {}; ataxiaBasher.shieldRecord[key] = r end
  r.blocked, r.broke = tonumber(r.blocked) or 0, tonumber(r.broke) or 0
  return r
end

-- Is this denizen shield-safe? true and a note, or false and the reason.
function ataxiaBasher_shieldSafe(name)
  local key = ataxiaBasher_mobKey(name)
  if not key then return false, "a denizen with no name" end
  if ataxiaBasher_breaksShields(name) then return false, key .. " breaks shields" end
  for b in pairs(type(ataxiaBasher.shieldBreakers) == "table" and ataxiaBasher.shieldBreakers or {}) do
    if ataxiaBasher_mobKey(b) == key then return false, key .. " broke the shield before" end
  end
  local r = type(ataxiaBasher.shieldRecord) == "table" and ataxiaBasher.shieldRecord[key]
  local blocked = (type(r) == "table" and tonumber(r.blocked)) or 0
  local broke = (type(r) == "table" and tonumber(r.broke)) or 0
  if broke > SHIELD_SAFE.MAX_BROKE then return false, key .. " hurt us through the shield (" .. broke .. "x)" end
  if blocked < SHIELD_SAFE.MIN_BLOCKED then
    return false, key .. " is not known shield-safe (" .. blocked .. " of " .. SHIELD_SAFE.MIN_BLOCKED .. " blocks seen)"
  end
  return true, key
end

local function isOwn(name)
  local ok, r = pcall(ataxiaBasher_isOwnDenizen, name)
  return ok and r == true
end

-- The hostile denizens here, one entry per key: { key = , tail = last word }.
local function denizenKeysHere()
  local out, seen = {}, {}
  local dz = ataxia and ataxia.denizensHere
  if type(dz) ~= "table" then return out end
  for _, name in pairs(dz) do
    local key = type(name) == "string" and not isOwn(name) and ataxiaBasher_mobKey(name)
    if key and not seen[key] then
      seen[key] = true
      out[#out + 1] = { key = key, tail = key:match("(%a+)$") }
    end
  end
  table.sort(out, function(a, b) return a.key < b.key end)
  return out
end

-- Is EVERY hostile denizen here shield-safe? true and their names, or false and the reason.
function ataxiaBasher_shieldSafeRoom()
  local here = denizenKeysHere()
  if #here == 0 then return false, "no denizen here" end
  if ataxiaBasher_shieldPassHere() then return false, "hits passed the shield in this room" end
  local names = {}
  for _, d in ipairs(here) do
    local ok, why = ataxiaBasher_shieldSafe(d.key)
    if not ok then return false, why end
    names[#names + 1] = d.key
  end
  return true, table.concat(names, ", ")
end

-- Does the running stand hold to the recovery gate? Not after a hit passed the shield in it.
function ataxiaBasher_standSafeHold()
  if (tonumber(ataxiaTemp and ataxiaTemp.lastStandPassHits) or 0) > 0 then
    return false, "a hit passed the shield in this stand"
  end
  return ataxiaBasher_shieldSafeRoom()
end

-- The recovery gate of a shield-safe stand: the swarm's bleed-free fit gate (S._fitToEscape: returnAt,
-- 85, and cured) when the swarm is loaded, else RECOVER_PCT. Returns ready, and the gate in words.
-- Not S._mayReturn (2026-12-11): a stand is mid-fight, and that gate runs the bleed hold's stall watch.
function ataxiaBasher_shieldSafeRecovered()
  local S = ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if S and S._fitToEscape and S._cfg then
    local okC, cfg = pcall(S._cfg)
    local pct = tonumber(okC and type(cfg) == "table" and cfg.returnAt) or 85
    local ok, r = pcall(S._fitToEscape)
    if ok then return r == true, pct .. "% and cured" end
  end
  local pct = tonumber(SHIELD_SAFE.RECOVER_PCT) or 85
  return (ataxiaBasher_safeHpp() or 0) >= pct, pct .. "%"
end

function ataxiaBasher_noteShieldBlock(who)
  local key = ataxiaBasher_mobKey(who)
  if not key then return "no denizen name" end
  local was = ataxiaBasher_shieldSafe(key)
  local r = shieldRec(key)
  r.blocked = r.blocked + 1
  if not was and ataxiaBasher_shieldSafe(key) then
    ataxiaEcho("Learned: " .. key .. " cannot break the shield (" .. r.blocked
      .. " blocked, none through) -- a room of such denizens gets the shield instead of a retreat.")
  end
  return key .. " blocked " .. r.blocked .. "x"
end

function ataxiaBasher_noteShieldBroke(who, how)
  local key = ataxiaBasher_mobKey(who)
  if not key then return "no denizen name" end
  local r = shieldRec(key)
  r.broke = r.broke + 1
  if r.broke == 1 then
    ataxiaEcho("Learned: " .. key .. " hurts us through the shield (" .. tostring(how or "?")
      .. ") -- never shield-safe ('bash laststand forget " .. key .. "' to undo).")
  end
  return key .. " broke " .. r.broke .. "x"
end

-- When was our shield first seen up? Stamped on each danger check and by the block line; cleared
-- when it reads down. A hit inside SHIELD_SETTLE of that stamp can share the packet of the shield.
function ataxiaBasher_noteShieldState()
  ataxiaTemp = ataxiaTemp or {}
  if ataxia.defences and ataxia.defences.shield then
    ataxiaTemp.shieldUpSeenAt = ataxiaTemp.shieldUpSeenAt or lastStandNow()
  else
    ataxiaTemp.shieldUpSeenAt = nil
  end
end

-- The nearest line above the current one that is not a `Health lost:` line (one attack can print
-- two of them) and not blank: the attack line. nil when the buffer cannot be read.
local function attackLineBefore()
  if not (getLines and getLineNumber) then return nil end
  local okN, n = pcall(getLineNumber)
  n = okN and tonumber(n)
  if not n then return nil end
  local from = math.max(0, n - (tonumber(SHIELD_SAFE.LOOK_BACK) or 4))
  local ok, lines = pcall(getLines, from, n)
  if not ok or type(lines) ~= "table" then return nil end
  for i = #lines, 1, -1 do
    local t = lines[i]
    if type(t) == "string" and t:find("%S") and not t:find("^%s*Health lost:") then return t end
  end
  return nil
end

ataxiaBasher_attackLineBefore = attackLineBefore -- the wade log reads it too (mnemosyne/020)

local function namesIn(text, d)
  if text:find(d.key, 1, true) then return true end
  local tail = d.tail
  if not tail or #tail < 4 then return false end
  return text:find("%f[%a]" .. tail .. "%f[%A]") ~= nil
end

-- Who landed this hit? The attack line before it names exactly one denizen of the room (its whole
-- name, or the last word of it: "The nightmare convulses..."), or the room holds one denizen.
-- Anything else lays it on no one, and says so: blaming every denizen in the room would mark a
-- denizen the shield stopped (the oryx death: the rattlesnake was blocked while the oryx passed).
function ataxiaBasher_shieldHitWho(prev)
  local here = denizenKeysHere()
  if #here == 0 then return nil, "no denizen in the room" end
  local text = prev
  if text == nil then text = attackLineBefore() end
  if type(text) == "string" and text ~= "" then
    local low, found = text:lower(), {}
    for _, d in ipairs(here) do
      if namesIn(low, d) then found[#found + 1] = d.key end
    end
    if #found == 1 then return found[1], "its line came before the hit" end
    if #found > 1 then return nil, "the line before the hit names " .. #found .. " denizens" end
  end
  if #here == 1 then return here[1].key, "the only denizen in the room" end
  return nil, #here .. " denizens here and the line before the hit names none of them"
end

-- Called by trigger "Health Lost By Type" for every `Health lost: N (type).` line, stand or not.
-- A blockable hit with our shield up and settled is a hit THROUGH the shield: lay it on a denizen
-- (ataxiaBasher_shieldHitWho) as `broke`. Returns a reason for every outcome. `prev` is for tests.
function ataxiaBasher_shieldHit(amount, dtype, prev)
  ataxiaTemp = ataxiaTemp or {}
  if not (ataxiaBasher and ataxiaBasher.enabled) then return "the basher is off" end
  if not (ataxia.defences and ataxia.defences.shield) then
    ataxiaTemp.shieldUpSeenAt = nil
    return "our shield is not up"
  end
  if (tonumber(amount) or 0) <= 0 then return "no damage" end
  local kind = tostring(dtype or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if SHIELD_NEVER_STOPS[kind] then return "a shield never stops " .. kind .. " damage" end
  local nowT = lastStandNow()
  local upAt = tonumber(ataxiaTemp.shieldUpSeenAt)
  if not upAt or nowT < upAt then
    ataxiaTemp.shieldUpSeenAt = nowT
    return "the shield was only now seen up"
  end
  if (nowT - upAt) < SHIELD_SETTLE then return "inside the settle window of the shield" end
  local who, how = ataxiaBasher_shieldHitWho(prev)
  if not who then return "a hit through the shield laid on no one: " .. how end
  return ataxiaBasher_noteShieldBroke(who, kind .. " hit through the shield, " .. how)
end

-- THE SHIELD INSTEAD OF THE RETREAT. Start a last stand that REPLACES a retreat: every denizen
-- here is shield-safe and the shield can go up. Called by the escape ladder (mnemosyne/009,
-- S.onVitals) and by ataxiaBasher_safeStand (the basher's danger check). Sends `cq all` (not in
-- lava) and `touch shield` itself, because the ladder's caller builds no round. Returns true and
-- what it did, or false and why not; the caller's retreat runs unchanged on false.
function ataxiaBasher_safeStandBegin(hpp, cause)
  ataxiaTemp = ataxiaTemp or {}
  -- A CORRUPTED PRIEST AND OUR MANA NEAR HALF (v4.7.849): his next blow kills at any health, and whether a shield stops it is not known (live check 914).
  -- So no stand takes the place of the step out.
  local P = ataxia.mnemosyne and ataxia.mnemosyne.priest
  if P and P.near and (P.near() or (P.kills())) then
    local why = "a corrupted priest is here and our mana is near half: a shield is not proved to stop his prayer"
    if tonumber(ataxiaTemp.lastStandAt) and ataxiaTemp.lastStandSafe then lastStandEnd(why) end
    return false, why
  end
  if tonumber(ataxiaTemp.lastStandAt) then
    if ataxiaTemp.lastStandSafe or ataxiaBasher_standSafeHold() then
      -- v4.7.521: a stand whose shield is not up, while we lie on a bad leg, can never raise it.
      -- End it, so this caller (the swarm's ladder) tumbles out instead of trusting it.
      local legs = not (ataxia.defences and ataxia.defences.shield) and ataxiaBasher_proneNoShield()
      if legs then
        lastStandEnd(legs .. " -- back to the escape ladder")
        return false, legs
      end
      return true, "the last stand in this shield-safe room holds"
    end
    return false, "an ordinary last stand is on"
  end
  if not (ataxiaBasher and ataxiaBasher.enabled) then return false, "the basher is off" end
  if ataxiaBasher.lastStand == false then return false, "the last stand is off (bash laststand on)" end
  if ataxiaBasher_bravado() then return false, "Bravado: a shield does nothing" end
  if ataxiaBasher_tattoosDead() then return false, ataxiaBasher_tattoosWhy() end
  if ataxiaBasher_recklessRage() then return false, "Reckless Rage: a shield does nothing" end
  local legs = ataxiaBasher_proneNoShield() -- v4.7.521
  if legs then return false, legs end
  local aff = ataxia.afflictions or {}
  if aff.paralysis or aff.aeon then return false, "paralysed or in aeon: no tattoo now" end
  local nowT = lastStandNow()
  local cool = tonumber(ataxiaTemp.lastStandCoolUntil)
  if cool and nowT < cool then return false, "a last stand gave up " .. string.format("%.1f", LAST_STAND_COOLDOWN - (cool - nowT)) .. "s ago" end
  local S = ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if S and (S.state == "recovering" or (S.moveLocked and S.moveLocked())
      or (S._escapeOwns and S._escapeOwns())) then
    return false, "a retreat is already under way"
  end
  local safe, names = ataxiaBasher_shieldSafeRoom()
  if not safe then return false, names end
  ataxiaTemp.lastStandAt, ataxiaTemp.lastStandSentAt = nowT, nowT
  ataxiaTemp.lastStandSends, ataxiaTemp.lastStandUp = 1, nil
  ataxiaTemp.lastStandUpAt, ataxiaTemp.lastStandPassHits = nil, nil
  ataxiaTemp.lastStandBlockedAt, ataxiaTemp.lastStandBlockSaid = nil, nil
  ataxiaTemp.lastStandSafe, ataxiaTemp.lastStandSafeSaid = true, nil
  ataxiaTemp.lastStandFlush = nil
  local _, gate = ataxiaBasher_shieldSafeRecovered()
  if not (ataxia.defences and ataxia.defences.shield) then
    ataxiaBasher_queueShield(true) -- `cq all` (not in lava), the shield, and a stand when prone
  end
  ataxiaEcho("SHIELD-SAFE ROOM: " .. tostring(cause or ("HP " .. tostring(hpp) .. "%")) .. " -- " .. names
    .. " never got through the shield; shielding instead of leaving, attacks held until " .. gate .. ".")
  whyDecide("danger", "shield-safe stand", "%s: %s never got through the shield; shield instead of a retreat, attacks held until %s",
    tostring(cause or ("HP " .. tostring(hpp) .. "%")), tostring(names), tostring(gate))
  return true, "every denizen here is shield-safe (" .. names .. ") -- shielding instead"
end

-- The basher's danger check asks this first (dangerLevel). A stand that replaced a retreat, or any
-- stand in a shield-safe room, decides the round (ataxiaBasher_lastStand). With no stand, where the
-- danger check would leave (HP at fleeThresholdPct, or the damage watchdog), a shield-safe room
-- starts one. Returns "shield", "wait" or nil (carry on with the old checks).
function ataxiaBasher_safeStand(hpp)
  ataxiaTemp = ataxiaTemp or {}
  local P = ataxia.mnemosyne and ataxia.mnemosyne.priest
  if P and P.near and (P.near() or (P.kills())) then ataxiaBasher_safeStandBegin(hpp) return nil end -- it refuses, and ends one that holds
  if tonumber(ataxiaTemp.lastStandAt) then
    if ataxiaTemp.lastStandSafe or ataxiaBasher_standSafeHold() then return ataxiaBasher_lastStand(hpp) end
    return nil
  end
  local fleePct = tonumber(ataxiaBasher.fleeThresholdPct) or 25
  local spiking = ataxiaBasher_isDamageRateExtreme and ataxiaBasher_isDamageRateExtreme()
  if not ((tonumber(hpp) or 100) <= fleePct or spiking) then return nil end
  local Sw = ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if Sw and Sw._bleedLeave and Sw._bleedLeave() then return nil end -- bleeding hits through a shield: the swarm decides (009)
  local ok = ataxiaBasher_safeStandBegin(hpp, (spiking and "incoming damage" or ("HP " .. tostring(hpp) .. "%")))
  if ok then return "wait" end -- the shield is sent; build no round
  return nil
end

-- ============================================================================
-- THE BIGGEST SINGLE ATTACK IN THIS ROOM (v4.7.514, the oryx death 2026-11-24)
-- ============================================================================
-- One attack of an ochre-necked oryx printed two `Health lost:` lines, 1328 (physical cutting) and
-- 2879 (unblockable): 4207 into 4207 health, and we were slain. Its first charge, 16 s earlier, was
-- 1020 + 2502 = 3522, and for most of the 12 s between them our health was below that. The rate
-- watchdog averages over 3-5 s and so cannot say "the next hit kills us". This record can: every
-- `Health lost:` line (ataxiaBasher_recordIncoming) joins the attack before it when it lands within
-- ATTACK_GAP of it in the same room (the lines of one attack arrive in one packet), else starts a
-- new one. Two denizens that hit in the same packet read as one attack: that errs toward leaving.
-- Session state on ataxiaTemp; attacks older than ATTACK_MEMORY are dropped.
local ATTACK_GAP = 0.25
local ATTACK_MEMORY = 60

function ataxiaBasher_noteAttackHit(amount, nowT)
  amount = tonumber(amount) or 0
  if amount <= 0 then return end
  ataxiaTemp = ataxiaTemp or {}
  nowT = tonumber(nowT) or lastStandNow()
  local list = ataxiaTemp.attackHits
  if type(list) ~= "table" then list = {}; ataxiaTemp.attackHits = list end
  local room = roomNum()
  local last = list[#list]
  local gap = last and (nowT - last.last)
  if last and last.room == room and gap >= 0 and gap <= ATTACK_GAP then
    last.sum, last.last = last.sum + amount, nowT
  else
    list[#list + 1] = { at = nowT, last = nowT, sum = amount, room = room }
  end
  while #list > 0 and (nowT - list[1].last) > ATTACK_MEMORY do table.remove(list, 1) end
end

-- The biggest attack taken in THIS room in the last `window` seconds: its size and age, or nil and
-- the reason there is none.
-- `anyRoom` (v4.7.530): the biggest hit in any room, for the Magi kite, which asks from the room it
-- stepped into whether going back into the fight room is one hit from death.
function ataxiaBasher_biggestHitHere(window, anyRoom)
  ataxiaTemp = ataxiaTemp or {}
  local list = ataxiaTemp.attackHits
  if type(list) ~= "table" or #list == 0 then return nil, "no hit recorded" end
  window = tonumber(window) or 30
  local nowT, room = lastStandNow(), roomNum()
  local best, age
  for _, h in ipairs(list) do
    local since = nowT - h.last
    if (anyRoom or h.room == room) and since >= 0 and since < window and (not best or h.sum > best) then
      best, age = h.sum, since
    end
  end
  if not best then return nil, "no hit in " .. (anyRoom and "any room" or "this room") .. " in " .. window .. "s" end
  return best, age
end

-- The same record for ONE room we are not in (2026-12-14, mnemosyne/009 S._fledDeadly: is the room we fled safe to go
-- back into?). `room` is the game's room id. Its biggest attack and age, or nil and why there is none.
function ataxiaBasher_biggestHitIn(room, window)
  local list = ataxiaTemp and ataxiaTemp.attackHits
  if room == nil or type(list) ~= "table" then return nil, "no hit recorded" end
  window = tonumber(window) or 30
  local nowT, best, age = lastStandNow(), nil, nil
  for _, h in ipairs(list) do
    local since = nowT - h.last
    if h.room == room and since >= 0 and since < window and (not best or h.sum > best) then best, age = h.sum, since end
  end
  if not best then return nil, "no hit in that room in " .. window .. "s" end
  return best, age
end

-- HOW CLOSE IS THE NEXT BLOW TO KILLING US? (2026-11-30, the Tsol'dasi death,
-- kb/raw/live/tsoldasi_mystic_death_2026-11-30.txt.) One reader for the Magi reflection stand
-- (basher/017) and the Magi kite (mnemosyne/018). Returns the kind, the biggest hit, our health and
-- its age:
--   "lethal"   the biggest attack of the window is at least our health: the next one kills.
--   "exposed"  two of them are at least our health: one blow taken now leaves the next one lethal.
--              Why two: an attack under the reflection stand leaves the reflection down for the
--              attack's equilibrium and the recast (1.56 s + 2.34 s OURS) and the mystic struck every
--              2.5-3 s (OURS), so one blow lands unshielded; the one after it must not kill.
--   nil        neither (or no hit recorded, or health unknown).
-- Health is minus the numbness debt (ataxiaBasher_safeHp). `anyRoom` as ataxiaBasher_biggestHitHere.
function ataxiaBasher_blowMargin(window, anyRoom)
  local big, age = ataxiaBasher_biggestHitHere(tonumber(window) or 30, anyRoom)
  if not big then return nil end
  local hp = ataxiaBasher_safeHp()
  if not hp or hp <= 0 then return nil end
  if big >= hp then return "lethal", big, hp, age end
  if big * 2 >= hp then return "exposed", big, hp, age end
  return nil, big, hp, age
end

-- OUR WEAPON ATTACK IS REFUSED (v4.7.514). Trigger "Broken Arms" stamps ataxiaTemp.armsRefusedAt on
-- the game's refusal ("You cannot do that because both of your arms must be whole and unbound.").
-- That line is the authority that our round cannot land; ataxia_selfArmsOut (self_limb_tracking/002)
-- says the arms are still out now. A class with an arm-free attack (Psion's Psionics, Pariah's
-- VIRULENCE) never sends the refused swing, so it never gets the line and is not counted here.
-- Returns true, or false and the reason.
local WEAPON_REFUSED_MEMORY = 10
function ataxiaBasher_weaponRefused()
  local at = tonumber(ataxiaTemp and ataxiaTemp.armsRefusedAt)
  if not at then return false, "no weapon refusal seen" end
  local since = lastStandNow() - at
  if since < 0 or since >= WEAPON_REFUSED_MEMORY then
    return false, "the last weapon refusal is " .. string.format("%.1f", since) .. "s old"
  end
  if not ataxia_selfArmsOut then return false, "no arm reader loaded" end
  if not ataxia_selfArmsOut() then return false, "an arm is usable again" end
  return true
end

-- BOTH ARMS OUT: ONE ATTACK EACH 2 s (v4.7.793; the log of 2026-12-21, 236 refusals "both of your arms must be whole and unbound"
-- in 43 episodes, up to 5.9 a second). The refused round was rebuilt at every recovery and sent whole: the gold ("open pack",
-- "put gold in pack", "close pack") and the swing each need the arms, so a round gave 4 refusals. While the game's line is live
-- (ataxiaTemp.armsRefusedAt within ARMS_REFUSAL_LIVE s) and the arms are out, the gold is left in the hand and the weapon
-- attack goes once each ARMS_SEND_GAP s: the line then renews itself, so RESTORE (mnemosyne/024, ataxiaBasher_weaponRefused:
-- a refusal within 10 s) still sees it. The free battlerage and the pet order go on every round (ataxiaBasher_armsFreeRound).
-- WHOSE REFUSAL (the review): the gold's own refusal says nothing about an attack that needs no arm (Psion, Pariah), so a line within
-- ARMS_GOLD_ANSWER s of a round that carried the gold holds nothing; the next round goes without the gold, and its refusal is the attack's.
local ARMS_REFUSAL_LIVE, ARMS_SEND_GAP, ARMS_GOLD_ANSWER = 3, 2, 0.5
function ataxiaBasher_armsRefusing()
  local at = tonumber(ataxiaTemp and ataxiaTemp.armsRefusedAt)
  if not at then return false end
  local since = lastStandNow() - at
  if since < 0 or since >= ARMS_REFUSAL_LIVE then return false end
  return (ataxia_selfArmsOut and ataxia_selfArmsOut()) and true or false
end

-- Asked once for each round that would send an arm attack. false: send it (and it stamps that it did, while the line is live).
-- true and the reason: it was sent less than ARMS_SEND_GAP s ago, send only what needs no arm.
function ataxiaBasher_armsThrottle()
  if not ataxiaBasher_armsRefusing() then return false end
  local nowT = lastStandNow()
  local afterGold = tonumber(ataxiaTemp.armsRefusedAt) - (tonumber(ataxiaTemp.armsGoldAt) or -math.huge)
  if afterGold >= 0 and afterGold <= ARMS_GOLD_ANSWER then return false end
  -- A pull's step out rides this round: held, it would leave us in the crowd (the review).
  local SW = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if SW and SW.pullHitPending and SW.pullHitPending() then return false end
  -- The refusal itself says the swing went out just before it: with no stamp of ours (the first round) it counts as the last send.
  local last = math.max(tonumber(ataxiaTemp.armsSentAt) or -math.huge, tonumber(ataxiaTemp.armsRefusedAt) or -math.huge)
  if last > -math.huge and nowT - last >= 0 and nowT - last < ARMS_SEND_GAP then
    return true, string.format("both arms out, the weapon attack was refused %.1fs ago: one attack each %ds (last sent %.1fs ago)",
      nowT - tonumber(ataxiaTemp.armsRefusedAt), ARMS_SEND_GAP, nowT - last)
  end
  ataxiaTemp.armsSentAt = nowT
  return false
end

-- Returns the safe room config for the current area, or nil if none configured
function ataxiaBasher_getAreaSafeRoom(area)
  area = area or (gmcp.Room.Info and gmcp.Room.Info.area)
  if not area or not ataxiaBasher.safeRooms then return nil end
  return ataxiaBasher.safeRooms[area]
end

-- Areas where fleeing is impossible: the World Tree, and the Mnemosyne tower climb,
-- which is an unmapped instance (gmcp.Room.Info.area is "") flagged via its SURVEY
-- line — see the 351_Mnemosyne_Survey trigger and ataxia_Room_Update() for set/clear.
function ataxiaBasher_isNoFleeArea(area)
  area = area or (gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.area) or ""
  if area == "the Fathomless Expanse of the World Tree" then return true end
  if ataxiaBasher.inMnemosyne then return true end
  return false
end

-- ── Mnemosyne presence: verified by SURVEY, never inferred from the area ─────────
-- A non-empty gmcp area is only a HINT that we left the tower, never proof. DEMENTIA
-- hallucinates a real environment/area while we are still inside it, and clearing the flag
-- there drops no-flee mid-climb -- a death in an instance you cannot flee. Conversely the
-- flag is serialized with ataxiaBasher, so it can also be stale-ON in the real world after a
-- logout mid-climb, which suppresses fleeing where we DO want it.
--
-- SURVEY settles both: it costs nothing and still reports the truth while demented --
--   You have no idea where you are.              <- the dementia tell
--   Your environment conforms to that of Forest. <- the lie
--   You are in wading the Mnemosyne.             <- the truth (trigger 351 matches this)
-- So on a suspicious area we ASK rather than believe, and only clear if nothing confirms.
-- Mirrors the proven onRunEndMaybe/onRunEnd confirmation window in the mnemosyne module.
function ataxiaBasher_mnemLeftMaybe()
  if not ataxiaBasher.inMnemosyne then return end
  if ataxiaTemp.mnemLeftTimer then return end -- already asking; don't spam SURVEY
  -- Marks that WE asked, so the survey-reply triggers (351/352) only act on our own answer
  -- and can't be fooled by unrelated "You are in ..." text.
  ataxiaTemp.mnemSurveyPending = true
  ataxiaTemp.mnemSurveyStunned = (ataxia.afflictions and ataxia.afflictions.stun) and true or nil
  send("survey", false)
  ataxiaTemp.mnemLeftTimer = tempTimer(2, [[ ataxiaBasher_mnemLeftConfirm() ]])
end

-- SURVEY named a REAL location (trigger 352): that is the only thing that takes us out of the
-- Mnemosyne. The area can never do it -- the permanent-dementia boon fakes gmcp.Room.Info
-- wholesale (area/num/exits/desc all a plausible real room), so SURVEY is the sole authority.
-- Does a SURVEY reply mean we are still in the tower? (v4.7.260)
--
-- The tower answers "You are in wading the Mnemosyne." -- but "Ruins of Seleucar West of River
-- Mnemosyne" is a REAL area, the riverbank you wade in from, and its name contains the same
-- word. Testing for the bare word pinned ataxiaBasher.inMnemosyne ON for as long as you stood
-- on that bank: 351 fired and killed the "assume we left" timer, 352 refused to clear, and
-- every exit from the flag was closed at once.
--
-- Lives here rather than inside the trigger so there is ONE owner and it can be tested -- the
-- first version of this fix put the check in the trigger, where a unit test calling
-- mnemLeftFor directly sailed straight past it and a deliberate break went unnoticed.
--
-- Plain find (4th arg true): an area name is not a Lua pattern and must not be treated as one.
function ataxiaBasher_mnemSurveySaysTower(where)
  return type(where) == "string" and where:find("wading the Mnemosyne", 1, true) ~= nil
end

function ataxiaBasher_mnemLeftFor(where)
  -- Belt as well as braces: the trigger already declines to call us for a tower reply, but a
  -- real area that merely CONTAINS "Mnemosyne" must never be read as the tower by any path.
  if ataxiaBasher_mnemSurveySaysTower(where) then return end
  -- ...and our DIAGNOSE answer "You are in perfect health." is no place (the Runewarden records of 2026-12-15, 10:24:32 and
  -- 11:27:47; the basher sends DIAGNOSE in the tower). Trigger 352 matches only "You are in the <Name>." since 2026-12-16.
  if type(where) ~= "string" or where:lower():find("health", 1, true) then return end
  if not ataxiaTemp.mnemSurveyPending then return end -- not our survey; ignore
  ataxiaBasher_mnemStillHere() -- close the window; we have a definitive answer
  ataxiaTemp.mnemSurveyPending = nil
  ataxiaBasher_mnemLeft("SURVEY: " .. tostring(where))
end

-- "The Mnemosyne relinquishes memory's grip upon you." (trigger mnemosyne/163): the game says itself that we are out, before the first
-- prompt outside. The SURVEY answer came 0.07 s after it (OURS, 2026-12-22 10:32:51), and in that time the basher still believed
-- that the denizens of the real room were the tower's.
function ataxiaBasher_mnemReleased()
  if not (ataxiaBasher.inMnemosyne or ataxiaTemp.mnemLeaveGuess) then
    -- Our flag said "outside" already. The game's line outranks it: we left the tower only now, so a basher that is on fought there.
    if ataxiaBasher.enabled then send("cq all", false) end
    ataxiaBasher_mnemLeftStop()
    return
  end
  ataxiaBasher_mnemStillHere() -- closes the SURVEY window: this is the answer
  ataxiaTemp.mnemSurveyPending = nil
  ataxiaBasher_mnemLeft("the Mnemosyne let us go")
end

-- Fallback only: the SURVEY answer never arrived (gagged, swallowed, lost). Trigger 352 is the
-- normal way out. Without this a missed reply would strand the flag ON in the real world.
--
-- Silence is not an answer (kb/raw/live/survey_silence_death_2026-12-03.txt, ripple 41): a stun fell
-- into the window of one SURVEY, no reply came, and this cleared no-flee mid-fight -- the target list
-- moved to the fake area and we stood 45 s without attacking until we died. So a silent window asks
-- AGAIN, up to three windows, and a window that opened or closed while we were stunned is not counted.
function ataxiaBasher_mnemLeftConfirm()
  ataxiaTemp.mnemLeftTimer = nil
  ataxiaTemp.mnemSurveyPending = nil
  if not ataxiaBasher.inMnemosyne then ataxiaTemp.mnemSurveyTries = nil; return end
  local stunned = ataxiaTemp.mnemSurveyStunned or (ataxia.afflictions and ataxia.afflictions.stun)
  ataxiaTemp.mnemSurveyStunned = nil
  if not stunned then ataxiaTemp.mnemSurveyTries = (ataxiaTemp.mnemSurveyTries or 0) + 1 end
  if (ataxiaTemp.mnemSurveyTries or 0) < 3 then
    ataxiaEcho("No SURVEY reply" .. (stunned and " (stunned)" or "") .. " -- asking again ("
      .. tostring(ataxiaTemp.mnemSurveyTries or 0) .. "/3 silent).")
    ataxiaBasher_mnemLeftMaybe()
    return
  end
  ataxiaTemp.mnemSurveyTries = nil
  ataxiaBasher_mnemLeft("no SURVEY reply")
end

-- The single way OUT of the tower. There are four callers -- the game's own line on WADE LEAVE (ataxiaBasher_mnemReleased),
-- SURVEY named a real place, the SURVEY reply never came, and the confirmed wade-end (mnemosyne/004
-- onRunEnd) -- and before this existed each cleared the flag itself, so anything wanting to react to "we left" had
-- three places to hook and no transition guard. Mirrors ataxiaBasher_mnemHere.
--
-- The event is what lets a subsystem hold a tower-only mode for the WHOLE wade rather than for
-- as long as the basher happens to be enabled. That distinction is not cosmetic: a death raises
-- "basher disabled" (twice, via onDeath and the explorer's stop) while we are still standing in
-- a hostile ripple, so anything keyed only to the basher flips back to its out-of-tower profile
-- at the worst possible moment. See ataxia/ataxia/008_Bash_Curing_Profile.lua.
function ataxiaBasher_mnemLeft(why)
  ataxiaTemp.mnemSurveyTries = nil
  local guessed = why == "no SURVEY reply"
  if not ataxiaBasher.inMnemosyne then
    -- Out already on a guess: a sure answer (a SURVEY that names a real place, the confirmed end) settles it now.
    if not guessed and ataxiaTemp.mnemLeaveGuess then
      if ataxiaBasher.enabled then send("cq all", false) end
      ataxiaBasher_mnemOutside(why)
      ataxiaBasher_mnemLeftStop()
    end
    return
  end
  ataxiaBasher.inMnemosyne = false
  -- What still waits in the queue was meant for the tower. Before the event: its handlers may queue things of their own.
  if not guessed and ataxiaBasher.enabled then send("cq all", false) end
  if guessed then
    -- A GUESS (the reviews of 2026-12-16): three silent SURVEY windows also come inside, under a stun (ripple 41,
    -- kb/raw/live/survey_silence_death_2026-12-03.txt:77). No-flee goes, as before, but every boon stays ON
    -- (misc_scripts/005 ataxiaBasher_towerBoon), and SURVEY is asked again (ataxiaBasher_mnemReask) until it answers.
    ataxiaTemp.mnemLeaveGuess, ataxiaTemp.mnemReaskTries, ataxiaTemp.mnemReaskHaltWhy = getEpoch(), 0, nil
    if ataxia_decision then
      ataxia_decision("tower", "hold", "three SURVEY windows had no answer: no-flee off, the boons stay on until SURVEY answers")
    end
    ataxiaBasher_mnemReaskArm()
  else
    ataxiaBasher_mnemOutside(why)
  end
  -- A run that only we track is not active outside: the ripple map and the boons we "hold" read it, and the end
  -- of the run can have passed unseen. With reporting on the tracker owns the flag. The next ripple line or
  -- boon screen inside sets it again (v4.7.568).
  local M = ataxia.mnemosyne
  if M and M.run and M._auto and not M._auto() then M.run.active = false end
  ataxiaEcho("Left Mnemosyne (" .. tostring(why) .. ") -- no-flee mode OFF.")
  raiseEvent("mnemosyne left", tostring(why))   -- "wade ended" is sure; the SURVEY reasons can be wrong (026 W.onLeft)
  if not guessed then ataxiaBasher_mnemLeftStop() end
end

-- OUT OF THE TOWER THE BASHER GOES OFF (v4.7.817; the maintainer, 2026-12-22: "when we leave wade we also need go switch to pvp and turn
-- off basher so we dont kill pets, etc outside of wades"). The explorer's stop puts the basher back as it found it, so one that was on
-- before the sweep stayed on outside: 12 s on 2026-12-22, until he pressed the key, and at the tower's exit it had learned nine pets
-- and mounts of other players as targets. "basher disabled" brings the PvP armour, defences and parry. Not on a guessed leave (no
-- SURVEY reply): that one can come inside a fight. After the event, so that the explorer's restore does not turn it on again. The target stays (many attack commands
-- fail with none, tools/check_bodies.py): with the basher off nothing attacks it.
function ataxiaBasher_mnemLeftStop()
  if not ataxiaBasher.enabled then return false end
  if ataxiaBasher_areaoff then ataxiaBasher_areaoff() else ataxiaBasher.enabled = false; raiseEvent("basher disabled") end
  return true
end

-- We are SURE that we are outside (misc_scripts/005). Every boon flag goes (mnemosyne/004 M.clearTowerFlags, 2026-12-16): a
-- boon works only in the tower, and the basher reads the flags in any room. Called before the "mnemosyne left" event, so no
-- handler of it sees a boon, and also later, when a SURVEY settles a guessed leave (then OUR FURY goes off too). The re-latch
-- may ask again: the next wade line, ripple or sweep asks `boon claimed` (008 M._relatchBoons).
function ataxiaBasher_mnemOutside(why)
  ataxiaTemp.mnemOutside = true
  ataxiaTemp.mnemLeaveGuess, ataxiaTemp.mnemReaskTries = nil, nil
  ataxiaBasher_mnemReaskStop()
  if ataxia_mossLines then pcall(ataxia_mossLines) end -- misc_scripts/004: the potash line of the tower goes back
  local M = ataxia.mnemosyne
  if M and M._resumeOff then M._resumeOff() end -- mnemosyne/007: out again before a ripple line, the climb is still stilled
  if M and M.clearTowerFlags then
    local okC, errC = pcall(M.clearTowerFlags, why)
    if not okC and leviEcho then
      leviEcho("mnem", "<indian_red>The boons of the climb were not cleared<reset> on the way out: " .. tostring(errC))
    elseif not okC then
      ataxiaEcho("The boons of the climb were not cleared on the way out: " .. tostring(errC))
    end
  end
  ataxiaTemp.mnemBoonsRelatched, ataxiaTemp.mnemVisitRipple = nil, nil
end

-- The slow re-ask after a guessed leave: one SURVEY every ataxiaBasher_MNEM_REASK s, marked as ours (trigger 351
-- answers "inside", 352 a real place), each one a decision-log row. It stops at the answer (ataxiaBasher_mnemHere or ataxiaBasher_mnemOutside).
ataxiaBasher_MNEM_REASK, ataxiaBasher_MNEM_REASK_WINDOW, ataxiaBasher_MNEM_REASK_MAX = 15, 2, 20 -- 20 tries: 5 minutes
ataxiaBasher_MNEM_REASK_WAIT = 1800 -- the longest a halt (dead, link down) may wait before the loop gives up
-- Arms the NEXT tick only: an open answer window stays open (the review of 0b9b3b5f: killing it here closed every window at once).
function ataxiaBasher_mnemReaskArm()
  if ataxiaTemp.mnemReaskTimer then pcall(killTimer, ataxiaTemp.mnemReaskTimer) end
  ataxiaTemp.mnemReaskTimer = tempTimer(ataxiaBasher_MNEM_REASK, function() ataxiaBasher_mnemReask() end)
end

function ataxiaBasher_mnemReaskStop()
  if ataxiaTemp.mnemReaskTimer then pcall(killTimer, ataxiaTemp.mnemReaskTimer) end
  if ataxiaTemp.mnemReaskWindow then pcall(killTimer, ataxiaTemp.mnemReaskWindow) end
  ataxiaTemp.mnemReaskTimer, ataxiaTemp.mnemReaskWindow = nil, nil
end

-- Why the re-ask must not ask NOW (the reviews of b803be25 and 0b9b3b5f), or nil. A halt skips the tick and waits: it does
-- not end the loop, because nothing else would ask again outside (the tower's own lines settle it only inside). A basher that
-- is off is no halt: a guessed leave turns the explorer's basher off (008 M._exploreStop), and SURVEY costs nothing.
local function reaskHalt()
  if (tonumber(ataxia and ataxia.vitals and ataxia.vitals.hp) or 1) <= 0 then return "we are dead" end
  if ataxiaPrioSets and ataxiaPrioSets.offline then return "the link is down" end
  return nil
end

function ataxiaBasher_mnemReask()
  ataxiaTemp.mnemReaskTimer = nil
  if not ataxiaTemp.mnemLeaveGuess then return end
  local halt = reaskHalt()
  if halt then
    local waited = getEpoch() - (tonumber(ataxiaTemp.mnemLeaveGuess) or getEpoch())
    if waited > ataxiaBasher_MNEM_REASK_WAIT then
      local said = string.format("The tower state is unknown: SURVEY could not be asked for %.0f minutes (%s). The boons stay as they are.",
        waited / 60, halt)
      if leviEcho then leviEcho("mnem", said) else ataxiaEcho(said) end
      if ataxia_decision then ataxia_decision("tower", "hold", said) end
      return
    end
    if ataxiaTemp.mnemReaskHaltWhy ~= halt and ataxia_decision then  -- one row per reason, not one per tick
      ataxia_decision("tower", "hold", "the leave is a guess; SURVEY waits: " .. halt .. "; the boons stay as they are")
    end
    ataxiaTemp.mnemReaskHaltWhy = halt
    ataxiaBasher_mnemReaskArm()
    return
  end
  ataxiaTemp.mnemReaskHaltWhy = nil
  ataxiaTemp.mnemReaskTries = (ataxiaTemp.mnemReaskTries or 0) + 1
  if ataxiaTemp.mnemReaskTries > ataxiaBasher_MNEM_REASK_MAX then
    local said = "The tower state is unknown: SURVEY gave no answer " .. ataxiaBasher_MNEM_REASK_MAX
      .. " times. The boons stay as they are."
    if leviEcho then leviEcho("mnem", said) else ataxiaEcho(said) end
    if ataxia_decision then ataxia_decision("tower", "hold", said) end
    return
  end
  -- Our SURVEY: its window closes after ataxiaBasher_MNEM_REASK_WINDOW s, like ataxiaBasher_mnemLeftMaybe's, so no later
  -- "You are in ..." line counts as its answer.
  ataxiaTemp.mnemSurveyPending = true
  send("survey", false)
  if ataxiaTemp.mnemReaskWindow then pcall(killTimer, ataxiaTemp.mnemReaskWindow) end
  ataxiaTemp.mnemReaskWindow = tempTimer(ataxiaBasher_MNEM_REASK_WINDOW, function()
    ataxiaTemp.mnemReaskWindow, ataxiaTemp.mnemSurveyPending = nil, nil
  end)
  if ataxia_decision then
    ataxia_decision("tower", "hold", string.format("the leave is a guess (%.0f s ago): SURVEY asked again (%d of %d), the boons stay on",
      getEpoch() - (tonumber(ataxiaTemp.mnemLeaveGuess) or getEpoch()), ataxiaTemp.mnemReaskTries, ataxiaBasher_MNEM_REASK_MAX))
  end
  ataxiaBasher_mnemReaskArm()
end

-- A reload of the package: the old loop's timer goes, and a guess that still stands gets a new one.
if ataxiaTemp and (ataxiaTemp.mnemReaskTimer or ataxiaTemp.mnemReaskWindow) then
  local guess = ataxiaTemp.mnemLeaveGuess
  ataxiaBasher_mnemReaskStop()
  ataxiaTemp.mnemSurveyPending = nil
  if guess then ataxiaBasher_mnemReaskArm() end
end

-- May a BOONS row arm its boon's flag? Only in the tower (review of 2026-12-16): a boon works only there, and the
-- generic row trigger (mnemosyne/013) has asked this since v4.7.351, while 42 hand-written row triggers armed theirs in any
-- room. Each of them asks here first (the gate: test_bard_songstep_2026_12_15.lua). Outside, the row arms nothing, and the
-- decision log says so. Whether the game answers BOON CLAIMED outside the tower at all is not known (docs/live-checks.md).
function ataxiaBasher_boonRowHere(name)
  -- Inside, or out only on a guess (ataxiaBasher_mnemLeft): the boons hold there too.
  if ataxiaBasher and (ataxiaBasher.inMnemosyne == true or (ataxiaTemp and ataxiaTemp.mnemLeaveGuess)) then return true end
  if ataxia_decision then
    ataxia_decision("boon latch", "skip", tostring(name) .. ": a BOONS row outside the tower arms nothing (the boon works only in the tower)")
  end
  return false
end

-- The key a room's denizens are filed under in ataxiaBasher.targetList (auto-learn) and looked
-- up by (search_targets, the list aliases). Normally just the gmcp area -- but the Mnemosyne is
-- an unmapped instance whose real area is "", and the boon "Creville's Legacy" (attack 20%
-- faster, INCURABLE dementia) makes gmcp report a hallucinated REAL area for the whole climb
-- (observed: "the Northern Ithmia"). Keying off that would both scatter tower denizens into a
-- genuine hunting list (persisted to disk) AND make target lookup miss the tower's own list --
-- i.e. the basher finds nothing to attack. Pin it to "" while inside: the key the tower has
-- always used, so existing lists keep working. inMnemosyne is owned by the wade lifecycle.
function ataxiaBasher_areaKey()
  if ataxiaBasher.inMnemosyne then return "" end
  return (gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.area) or ""
end

-- Any UNAMBIGUOUS Mnemosyne marker proves we are inside, whatever gmcp claims: the wade-start
-- line, the wade-status ("You wade N ripples deep..."), the boon screen ("...flickers of power
-- that may aide you..."), or SURVEY. Creville's Legacy (incurable dementia) fakes the room
-- wholesale -- it rewrote the boon-screen room to "Tangled forest" -- but it cannot fake these
-- lines away, so each is a truth source. Asserting from all of them also self-heals a missed
-- run-start (e.g. reconnecting mid-run), which otherwise left the flag off for the whole climb.
function ataxiaBasher_mnemHere(why)
  ataxiaBasher_mnemStillHere() -- an authoritative "yes" closes any pending "did we leave?" ask
  -- ...and settles a guessed leave, and ends any belief that we are outside (misc_scripts/005).
  ataxiaTemp.mnemOutside, ataxiaTemp.mnemLeaveGuess, ataxiaTemp.mnemReaskTries = nil, nil, nil
  ataxiaBasher_mnemReaskStop()
  raiseEvent("mnemosyne confirmed", tostring(why))   -- at every such line, also when the flag is up already (026, LIMBO)
  if ataxiaBasher.inMnemosyne then return end
  ataxiaBasher.inMnemosyne = true
  ataxiaEcho("Mnemosyne confirmed (" .. tostring(why) .. ") -- no-flee mode ON (shield, don't flee).")
  raiseEvent("mnemosyne entered", tostring(why))
end

-- SURVEY named the Mnemosyne (trigger 351): we are still inside, whatever the area claims.
-- Also the "answer received" path -- closes the window and consumes the pending ask.
function ataxiaBasher_mnemStillHere()
  ataxiaTemp.mnemSurveyPending = nil
  if ataxiaTemp.mnemReaskWindow then pcall(killTimer, ataxiaTemp.mnemReaskWindow); ataxiaTemp.mnemReaskWindow = nil end
  ataxiaTemp.mnemSurveyTries = nil
  ataxiaTemp.mnemSurveyStunned = nil
  if ataxiaTemp.mnemLeftTimer then
    killTimer(ataxiaTemp.mnemLeftTimer)
    ataxiaTemp.mnemLeftTimer = nil
  end
end

-- "Our" denizens -- pets/allies/summons (falcons, Baalzadeen, etc.) that share the
-- room's denizen list but must never be auto-learned or targeted. Matched by
-- case-insensitive substring so "falcon" covers "a razor-beaked falcon" and any
-- variant. Managed via the `bash mine` alias; seeded in the missing-variables init.
-- Note: unlike ataxiaBasher.mobIgnore this does NOT skip the room — we still bash
-- everything else present.
--
-- THE SUBSTRING MATCH CUTS BOTH WAYS (v4.7.169, user report). "a slope-backed hyena"
-- is a real, killable denizen, and it contains the pet keyword "hyena" -- so it was
-- silently protected from targeting AND purged from the learned target list.
--
-- (CORRECTED v4.7.170: v4.7.169 called this a hard stall. It is not -- the explorer's `_roomHasDenizens` and `_denizenCount` (008_Explorer:97,108) BOTH filter own
-- denizens, so a room holding ONLY the shadowed mob reads as CLEAR and the sweep walks out
-- of it -- leaving a live, aggressive denizen behind us that follows and keeps hitting while
-- we navigate.
-- That is arguably worse than stalling, because it is silent.)
--
-- `ataxiaBasher.notOwnDenizens` is the escape hatch and it WINS: any denizen whose
-- name matches an entry here is a legitimate target no matter which pet keyword it
-- also happens to contain. Managed via `bash notmine`.
-- CLASS PETS (v4.7.379, user: "when I am serpent - a death adder is our mount and shouldnt be
-- targeted"). Creatures that are OURS only while we play that class: the Serpent's death adder is
-- the creature the Serpent offense already orders ("order adder kill <target>", serpent/002). Keyed
-- by class so a wild death adder met on any other class is still a target -- the reason the plain
-- keyword list (which applies to every class) is the wrong home for it. `bash notmine` exceptions
-- still win, and `bash mine` lists these for the current class.
ataxiaBasher_CLASS_PETS = {
  Serpent = { "death adder" },
}

function ataxiaBasher_classPets()
  local c = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  return (c and ataxiaBasher_CLASS_PETS[c]) or {}
end

function ataxiaBasher_isOwnDenizen(name)
  if type(name) ~= "string" then return false end
  local lname = name:lower()
  -- Exceptions first: a real denizen that merely shares a pet's word.
  for _, ex in pairs(ataxiaBasher.notOwnDenizens or {}) do
    if type(ex) == "string" and ex ~= "" and lname:find(ex:lower(), 1, true) then
      return false
    end
  end
  for _, kw in ipairs(ataxiaBasher_classPets()) do
    if lname:find(kw, 1, true) then return true end
  end
  if not ataxiaBasher.ownDenizens then return false end
  for _, kw in pairs(ataxiaBasher.ownDenizens) do
    if type(kw) == "string" and kw ~= "" and lname:find(kw:lower(), 1, true) then
      return true
    end
  end
  return false
end

-- WHAT THE PLAYER TOOK OFF STAYS OFF (2026-12-24). `bash room`, [R] took a denizen off the list of this area, and the
-- learning wrote it back when the next one stood there: a new player could not get rid of a shopkeeper. Now [R] notes the
-- name for that area (ataxiaBasher.keptOff, saved), and the two writers of the list that act by themselves ask here: the
-- learning (update_stuff/003) and a kill (trigger 340). `bash add` takes the note away. A save without the table is as before.
-- Not under the key "" (the Mnemosyne): a ripple ends only when every denizen is dead.
function ataxiaBasher_keptOff(name)
  local all = type(ataxiaBasher.keptOff) == "table" and ataxiaBasher.keptOff or {}
  local area = ataxiaBasher_areaKey()
  if area == "" or type(name) ~= "string" or type(all[area]) ~= "table" then return false end
  return all[area][name:lower()] == true
end

--- Note it (`off` true) or take the note away. Returns true when it stays off from now on.
function ataxiaBasher_setKeptOff(name, off)
  local area = ataxiaBasher_areaKey()
  if area == "" or type(name) ~= "string" then return false end
  if type(ataxiaBasher.keptOff) ~= "table" then ataxiaBasher.keptOff = {} end
  local all = ataxiaBasher.keptOff
  if type(all[area]) ~= "table" then all[area] = {} end
  all[area][name:lower()] = off and true or nil
  if next(all[area]) == nil then all[area] = nil end
  return off and true or false
end

--- [R] ends the fight with it too (review, 2026-12-24). The target in hand stays the target as long as it stands in the room
-- (search_targets, genrunning/002), on the list or not: the hunt went on at the shopkeeper that the player had just taken off,
-- and again on the way back through the room. Its name comes from the room, else from the note of the last choice.
-- The list of the area attacks (stormhammerTargets) is built anew, also when another one is the target: it named the denizen until
-- the room changed. And the `cq all` asks first who owns the queue, like the DIAGNOSE: in a flee our shield waits there.
function ataxiaBasher_letGo(name)
  if ataxiaBasher_invalidateStormhammer then ataxiaBasher_invalidateStormhammer() end
  local low = tostring(name):lower()
  local function isIt(id, noted)
    id = tonumber(id)
    if not id then return false end
    for i, mob in pairs(ataxia.denizensHere or {}) do
      if tonumber(i) == id then return tostring(mob):lower() == low end
    end
    return type(noted) == "string" and noted:lower() == low
  end
  if isIt(ataxiaTemp.retarget, ataxiaTemp.retargetsecond) then -- the shield swap would bring it back
    if ataxiaTemp.mobshieldtimer then killTimer(ataxiaTemp.mobshieldtimer); ataxiaTemp.mobshieldtimer = nil end
    ataxiaTemp.retarget, ataxiaTemp.retargetsecond = nil, nil
  end
  if not isIt(target, secondTarget) then return false end
  target, found_target = nil, false
  ataxiaTemp.targetLetGo = true -- ataxiaBasher_assembleAttack: no class round without a target
  if ataxiaBasher.enabled and not ataxiaTemp.bashFlee and not ataxiaBasher_queueOwnedWhy() then
    send("cq all") -- the round that waits for our balance
    ataxiaBasher_diagnoseNoteSent("cq all", "[R] in bash room")
  end
  return true
end

-- Remove any already-learned target-list entries (across every area) that match an
-- own-denizen keyword. Returns the count removed. The non-numeric "keyword" key on
-- each area list is skipped by the numeric loop.
function ataxiaBasher_purgeOwnFromTargets()
  local removed = 0
  if type(ataxiaBasher.targetList) ~= "table" then return 0 end
  for _, list in pairs(ataxiaBasher.targetList) do
    if type(list) == "table" then
      for i = #list, 1, -1 do
        if ataxiaBasher_isOwnDenizen(list[i]) then
          table.remove(list, i)
          removed = removed + 1
        end
      end
    end
  end
  return removed
end

function ataxiaBasher_addOwnDenizen(kw)
  kw = tostring(kw or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if kw == "" then return end
  ataxiaBasher.ownDenizens = ataxiaBasher.ownDenizens or {}
  if table.contains(ataxiaBasher.ownDenizens, kw) then
    ataxiaEcho("'" .. kw .. "' is already on your own-denizen list.")
    return
  end
  table.insert(ataxiaBasher.ownDenizens, kw)
  local purged = ataxiaBasher_purgeOwnFromTargets()
  ataxiaEcho("Added '" .. kw .. "' to your own denizens -- it won't be auto-added or targeted."
    .. (purged > 0 and (" Removed " .. purged .. " existing match(es) from target lists.") or ""))
  ataxia_saveSettings(false)
end

-- Add a real denizen that a pet keyword would otherwise shadow. Auto-learn re-adds it
-- to the area target list on the next sighting, so no un-purge is needed here.
-- `bash control add/rem <name>` -- see ataxiaBasher_controlFirst.
function ataxiaBasher_addControlMob(name)
  name = tostring(name or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if name == "" then return false end
  ataxiaBasher.controlMobs = ataxiaBasher.controlMobs or {}
  if table.contains(ataxiaBasher.controlMobs, name) then
    ataxiaEcho("'" .. name .. "' already gets control-first battlerage.")
    return false
  end
  table.insert(ataxiaBasher.controlMobs, name)
  ataxiaEcho("'" .. name .. "' -- battlerage will go on SLOWING it (aeon/stun/weakness) "
    .. "before damage.")
  ataxia_saveSettings(false)
  return true
end

function ataxiaBasher_removeControlMob(name)
  name = tostring(name or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  ataxiaBasher.controlMobs = ataxiaBasher.controlMobs or {}
  for i, nm in ipairs(ataxiaBasher.controlMobs) do
    if nm == name then
      table.remove(ataxiaBasher.controlMobs, i)
      ataxiaEcho("'" .. name .. "' -- back to the normal damage-first rotation.")
      ataxia_saveSettings(false)
      return true
    end
  end
  ataxiaEcho("'" .. name .. "' was not on the control-first list.")
  return false
end

function ataxiaBasher_addNotOwnDenizen(name)
  name = tostring(name or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if name == "" then return false end
  ataxiaBasher.notOwnDenizens = ataxiaBasher.notOwnDenizens or {}
  if table.contains(ataxiaBasher.notOwnDenizens, name) then
    ataxiaEcho("'" .. name .. "' is already exempt -- it is treated as a real target.")
    return false
  end
  table.insert(ataxiaBasher.notOwnDenizens, name)
  ataxiaEcho("'" .. name .. "' is a REAL denizen -- it will be targeted even though it "
    .. "matches one of your pet keywords.")
  ataxia_saveSettings(false)
  return true
end

function ataxiaBasher_removeNotOwnDenizen(name)
  name = tostring(name or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local list = ataxiaBasher.notOwnDenizens or {}
  for i = #list, 1, -1 do
    if list[i] == name then
      table.remove(list, i)
      ataxiaEcho("'" .. name .. "' is no longer exempt.")
      ataxia_saveSettings(false)
      return true
    end
  end
  ataxiaEcho("'" .. name .. "' is not on the exemption list.")
  return false
end

function ataxiaBasher_removeOwnDenizen(kw)
  kw = tostring(kw or ""):lower()
  ataxiaBasher.ownDenizens = ataxiaBasher.ownDenizens or {}
  for i, v in ipairs(ataxiaBasher.ownDenizens) do
    if v:lower() == kw then
      table.remove(ataxiaBasher.ownDenizens, i)
      ataxiaEcho("Removed '" .. v .. "' from your own denizens.")
      ataxia_saveSettings(false)
      return
    end
  end
  ataxiaEcho("'" .. kw .. "' is not on your own-denizen list.")
end

-- ============================================================================
-- Flee execution with movement validation
-- ============================================================================
function ataxiaBasher_executeFlee()
  ataxiaTemp.bashFlee = true
  ataxiaBasher.paused = true
  ataxiaTemp.fleeOriginRoom = tonumber(gmcp.Room.Info.num)
  ataxiaBasher_startFleeTimer()
  send("cq all")
  ataxiaBasher_diagnoseNoteSent("cq all", "the flee")
  ataxiagui_updateVitals()

  local cantMove = ataxia.afflictions.paralysis
    or ataxia.afflictions.entangled
    or ataxia.afflictions.webbed
    or ataxia.afflictions.impaled
    or ataxia.afflictions.transfixation
    or ataxia.afflictions.stun

  if cantMove then
    -- Under Rimewrought the shield tattoo is inert (v4.7.333), so there is nothing to send: say
    -- what is actually happening rather than claiming a shield we will not get.
    if ataxiaBasher_tattoosDead() then
      ataxiaEcho("FLEE: Can't move (afflicted) and tattoos are dead (Rimewrought) -- waiting for cures.")
      whyDecide("danger", "flee: wait for cures", "cannot move (afflicted) and the tattoos are dead (Rimewrought)")
    else
      -- v4.7.521: through the helper, so a prone body is stood first (a plain send is refused,
      -- "You must be standing first."). `cq all` went above; the stand is queued after it.
      local okShield, whyShield = ataxiaBasher_queueShield(false)
      if okShield then
        ataxiaEcho("FLEE: Can't move (afflicted). Shielding and waiting for cures.")
        whyDecide("danger", "flee: shield and wait", "cannot move (afflicted): shield, wait for cures")
      else
        ataxiaEcho("FLEE: Can't move (afflicted), and no shield: " .. tostring(whyShield) .. ". Waiting for cures.")
        whyDecide("danger", "flee: wait for cures", "cannot move (afflicted), and no shield: %s", tostring(whyShield))
      end
    end
    return
  end

  if mmp.paused then mmp.pause("off") end

  local safeConfig = ataxiaBasher_getAreaSafeRoom()
  -- `goto` is an alias of the mapper package. Without it the word went to the game and we stayed in the fight.
  if safeConfig and safeConfig.room and not (ataxia_noMapper and ataxia_noMapper()) then
    ataxiaEcho("FLEE: HP critical! Retreating to area safe room (v" .. safeConfig.room .. ").")
    whyDecide("danger", "flee: safe room", "the area has a safe room, v%s", tostring(safeConfig.room))
    expandAlias("goto " .. safeConfig.room)
  elseif mmp.previousroom then
    ataxiaEcho("FLEE: HP critical! Retreating to previous room.")
    whyDecide("danger", "flee: previous room", "no safe room for this area; back to v%s", tostring(mmp.previousroom))
    expandAlias("goto " .. mmp.previousroom)
  else
    local exits = gmcp.Room.Info and gmcp.Room.Info.exits
    if exits then
      for dir, _ in pairs(exits) do
        ataxiaEcho("FLEE: No previous room. Fleeing " .. dir .. ".")
        whyDecide("danger", "flee: any exit", "no safe room and no previous room; the first exit, %s", tostring(dir))
        send(dir)
        return
      end
    end
    if ataxiaBasher_tattoosDead() then
      ataxiaEcho("FLEE: No escape route, and tattoos are dead (Rimewrought) -- nothing to shield with.")
      whyDecide("danger", "flee: nothing", "no escape route, and the tattoos are dead (Rimewrought)")
    else
      local okShield, whyShield = ataxiaBasher_queueShield(false) -- v4.7.521: stands us when prone
      if okShield then
        ataxiaEcho("FLEE: No escape route. Shielding.")
        whyDecide("danger", "flee: shield", "no escape route (no safe room, no previous room, no exit)")
      else
        ataxiaEcho("FLEE: No escape route, and no shield: " .. tostring(whyShield) .. ".")
        whyDecide("danger", "flee: nothing", "no escape route, and no shield: %s", tostring(whyShield))
      end
    end
  end
end

-- ============================================================================
-- Flee recovery check (called from prompt handler)
-- ============================================================================
function ataxiaBasher_checkFleeRecovery()
  if ataxiaTemp.bashFlee ~= true then return end

  ataxiaBasher_initThresholds()

  -- Wait for 100% HP before returning to the combat room
  local recoveryPct = 100

  local fleeHpp = ataxiaBasher_safeHpp() or 0 -- minus the numbness debt (v4.7.512)
  if fleeHpp < recoveryPct then
    whyDecide("danger", "hold", "fled: the basher waits for %s%% health (now %s%%)", tostring(recoveryPct), tostring(fleeHpp))
  end
  if fleeHpp >= recoveryPct then
    ataxiaTemp.bashFlee = false
    ataxiaBasher.paused = false
    if ataxiaTemp.fleeCircuitBreaker then
      killTimer(ataxiaTemp.fleeCircuitBreaker)
      ataxiaTemp.fleeCircuitBreaker = nil
    end

    -- Navigate back to the room we fled from
    if ataxiaTemp.fleeOriginRoom and ataxia_noMapper and ataxia_noMapper()
       and ataxiaTemp.fleeOriginRoom ~= tonumber(gmcp.Room.Info.num) then
      -- Without the mapper `goto` went to the game, and the basher waited 15 s for an arrival.
      ataxiaTemp.fleeOriginRoom = nil
      ataxiaTemp.fleeReturning = nil
      ataxiaEcho("HP recovered to 100%. The basher goes on here. Without the mapper it cannot walk back: walk yourself.")
      whyDecide("danger", "resume after flee", "health back to 100%%; no mapper, so no walk back")
      search_targets()
    elseif ataxiaTemp.fleeOriginRoom
       and ataxiaTemp.fleeOriginRoom ~= tonumber(gmcp.Room.Info.num) then
      ataxiaEcho("HP recovered to 100%. Returning to room v" .. ataxiaTemp.fleeOriginRoom .. ".")
      whyDecide("danger", "return after flee", "health back to 100%%: back to the room we fled, v%s", tostring(ataxiaTemp.fleeOriginRoom))
      ataxiaTemp.fleeReturning = true
      if mmp.paused then mmp.pause("off") end
      expandAlias("goto " .. ataxiaTemp.fleeOriginRoom)
      -- Safety timeout for return navigation
      ataxiaTemp.fleeReturnTimer = tempTimer(15, function()
        if ataxiaTemp.fleeReturning then
          ataxiaEcho("Return to flee room timed out. Resuming normal bashing.")
          ataxiaTemp.fleeOriginRoom = nil
          ataxiaTemp.fleeReturning = nil
          ataxiaTemp.fleeReturnTimer = nil
          search_targets()
        end
      end)
    else
      -- Already in the origin room or no origin saved
      ataxiaTemp.fleeOriginRoom = nil
      ataxiaTemp.fleeReturning = nil
      ataxiaEcho("HP recovered to 100%. Resuming bashing.")
      whyDecide("danger", "resume after flee", "health back to 100%%, in the room we fled (or no room was kept)")
      search_targets()
    end
    ataxiagui_updateVitals()
  end
end

-- ============================================================================
-- Player flee check (per-area configurable)
-- ============================================================================
function ataxiaBasher_checkPlayerFlee()
  if not ataxiaBasher.fleeFromPlayers then return false end
  if not ataxiaBasher.fleeFromPlayers[gmcp.Room.Info.area] then return false end
  if type(ataxia.playersHere) ~= "table" then return false end

  for _, player in pairs(ataxia.playersHere) do
    if table.contains(ataxiaBasher.fleeFromPlayers[gmcp.Room.Info.area], player) then
      ataxiaBasher_areaoff()
      ataxiaBasher.paused = true
      expandAlias("mstop")
      send("cq all")
      ataxiaBasher_diagnoseNoteSent("cq all", "the player flee")
      -- inert under Rimewrought; v4.7.521: the helper stands us first when prone
      if not ataxiaBasher_tattoosDead() then
        local okShield, whyShield = ataxiaBasher_queueShield(false)
        if not okShield then ataxiaEcho("No shield: " .. tostring(whyShield) .. ".") end
      end
      ataxiaEcho("Hostile player detected: " .. player .. "! Fleeing and disabling basher.")
      whyPick("player flee", "%s is here, on the flee list of %s: basher off, shield", tostring(player),
        tostring(gmcp.Room.Info.area))
      return true
    end
  end
  return false
end

-- Which affliction (or the flee) closes the attack gate of ataxiaBasher_assembleAttack. The SAME
-- list, in the same order, as that gate's condition; read only to name the reason (decision log).
local ATTACK_GATE_AFFS = { "paralysis", "aeon", "peace", "transfixation", "webbed", "impaled", "constricted",
  "deepsleep", "entangled", "unconsciousness", "snared" }
local function attackGate()
  if ataxiaTemp and ataxiaTemp.bashFlee then return "a flee is under way" end
  local a = ataxia and ataxia.afflictions or {}
  for _, k in ipairs(ATTACK_GATE_AFFS) do
    if a[k] then return k end
  end
  return "unknown"
end

-- ---------------------------------------------------------------------------------------------
-- THE BLOODSHIELD (Blood Maiden cloak, any class: `bmc`). REUSABLE WHILE WE KILL (v4.7.815; the maintainer, 2026-12-22: "This is an
-- amazing thing we should use more the bloodshield"). Until then we read the cloak as ONE charge for five kills, so 728 kills of two wades
-- gave 3 raises. OURS, kb/raw/live/2026-12-22_bloodshield_reusable.txt: with a full cloak it rose at each of 8 tries, 18 to 101 s apart,
-- once with no kill between. The "grows hot" line comes when the blood goes from empty to full (5 kills); a raise takes no blood; three
-- minutes with no kill empty the cloak (TALISMAN INFO).
-- IT BLOCKS ONE ATTACK, AND OUR OWN ATTACKS DO NOT END IT (13 of 13 raises ended on a denizen's attack, after up to 30 hits of ours): never
-- hold our attack for it. It goes with us from room to room (69 s through five rooms).
-- SENDERS: the basher's round (below), the Magi reflection stand's hold (basher/017), the hit and run's way back in (mnemosyne/009), and the
-- quiet moments: before the sweep's step through a new door, and in the waits (ataxiaBasher_bloodshieldQuiet).
--
-- IT COSTS EQUILIBRIUM (OURS, 2026-12-01, kb/raw/live/bloodshield_eq_2026-12-01.txt):
--   A crimson shield springs into existence around you, encasing your entire body.
--   Equilibrium used: 0.78s.
-- So nothing that needs equilibrium may come after it in the same send. A balance attack needs it too:
-- after our `touch tentacle` took the equilibrium, `wield` and the balance `combo` behind it drew "You
-- must regain equilibrium first." and were held (kb/raw/logs/ours/2026-11-03_081009_Froedine.log:406-411),
-- and a move draws "You are recovering equilibrium and cannot move yet."
-- (kb/raw/live/mnemosyne-frost-elemental-laststand_2026-11-11.txt:125). Before v4.7.550 the shield rode
-- FIRST in the round, the reflection cast and the hit and run's alias, so each of those waited 0.78 s
-- behind it (refused, then held by the game) or was wiped with the held command by the next round.
-- The rule since: the bloodshield goes ALONE, as its own queued round, or as its own send before an
-- entry that waits for equilibrium anyway (the hit and run's `free` entry). Never in front of a command.
--
-- THE RAISE LINE CONFIRMS IT, NOT THE SEND (trigger highlighting/038 calls ataxiaBasher_bloodshieldRaised). Every rebuild of the round
-- replays the same line until that line comes (the REPLAY rule, .claude/AGENTS.md "`queue addclearfull` decides between a HOLD and a
-- REPLAY"). Bound: BLOODSHIELD_CONFIRM s of sends with no raise line, then no send for BLOODSHIELD_REST s.
-- Session state (ataxiaTemp): bloodshieldReady (the cloak is full), bloodshieldKills, bloodshieldKillAt, bloodshieldUp, bloodshieldRaisedAt,
-- bloodshieldSentAt, bloodshieldLastSentAt, bloodshieldRestUntil.
-- ---------------------------------------------------------------------------------------------
local BLOODSHIELD_CONFIRM = 8
local BLOODSHIELD_RUN_GAP = 3
local BLOODSHIELD_REST = 60
local BLOODSHIELD_FILL = 5     -- kills that fill an empty cloak (TALISMAN INFO; OURS: the hot line at exactly the 5th)
local BLOODSHIELD_DRAIN = 175  -- s with no kill: empty at 180 (TALISMAN INFO)
-- IN A FIGHT each raise puts our attack 0.71 s later (OURS), and it blocks one attack. Against one or two denizens that is a gain at each
-- round; in a crowd the next attack comes within a second, so there only now and then. Seconds between two raises:
local BLOODSHIELD_GAP_FEW, BLOODSHIELD_GAP_CROWD = 3, 10
local BLOODSHIELD_LOW = 60     -- % health: under it, against one or two denizens, the round raises it too
local BLOODSHIELD_FINISH = 20  -- % health of the target: under it our next hit is worth more than a block
local BLOODSHIELD_ROUND = "queue addclearfull freestand activate bloodshield"

local function bsNow() return (getEpoch and getEpoch()) or 0 end

-- A kill of ours (trigger 340): it keeps the blood, and the fifth with no gap fills the cloak (the hot line can be missed: a restart).
function ataxiaBasher_bloodshieldKill()
  ataxiaTemp = ataxiaTemp or {}
  local T, t = ataxiaTemp, bsNow()
  local last = tonumber(T.bloodshieldKillAt)
  if last and t - last >= BLOODSHIELD_DRAIN then T.bloodshieldReady, T.bloodshieldKills = nil, 0 end
  T.bloodshieldKills = (tonumber(T.bloodshieldKills) or 0) + 1
  T.bloodshieldKillAt = t
  if T.bloodshieldKills >= BLOODSHIELD_FILL then T.bloodshieldReady = true end
end

-- "A cloak of the Blood Maiden seems to grow hot against your skin." (trigger 769): full, whatever we counted.
function ataxiaBasher_bloodshieldHot()
  ataxiaTemp = ataxiaTemp or {}
  local T = ataxiaTemp
  T.bloodshieldReady, T.bloodshieldKills, T.bloodshieldKillAt = true, BLOODSHIELD_FILL, bsNow()
  T.bloodshieldRestUntil = nil
end

-- The kills in the cloak and whether it is full, for a window: a pure read, with the drain.
function ataxiaBasher_bloodshieldKillsNow()
  local T = ataxiaTemp or {}
  local at = tonumber(T.bloodshieldKillAt)
  if at and bsNow() - at >= BLOODSHIELD_DRAIN then return 0, false end
  return tonumber(T.bloodshieldKills) or 0, T.bloodshieldReady == true
end

-- Is one up? The raise and the "winks out" line say so; GMCP's defence list (`bloodshield`) corrects a line that never reached us.
function ataxiaBasher_bloodshieldIsUp()
  local T = ataxiaTemp or {}
  local def = ataxia and ataxia.defences and ataxia.defences.bloodshield
  if def then return true end
  if not T.bloodshieldUp then return false end
  local at = tonumber(T.bloodshieldRaisedAt)
  if at and bsNow() - at > 2 then T.bloodshieldUp = nil; return false end -- up for 2 s and GMCP has none: it is gone
  return true
end

-- May a bloodshield go now? true, or false and why not. Changes state only to rest after BLOODSHIELD_CONFIRM s of sends with no raise.
function ataxiaBasher_bloodshieldReady()
  ataxiaTemp = ataxiaTemp or {}
  local T, nowT = ataxiaTemp, bsNow()
  if not (ataxiaBasher and ataxiaBasher.bloodMaiden) then return false, "the Blood Maiden cloak is off (bmc)" end
  if ataxiaBasher_bloodshieldIsUp() then return false, "a bloodshield is already up (it blocks the next attack)" end
  local killAt = tonumber(T.bloodshieldKillAt)
  if T.bloodshieldReady and killAt and nowT - killAt >= BLOODSHIELD_DRAIN then
    T.bloodshieldReady, T.bloodshieldKills = nil, 0
  end
  if not T.bloodshieldReady then return false, "the cloak is empty (five kills fill it, three minutes without one empty it)" end
  local rest = tonumber(T.bloodshieldRestUntil)
  if rest and nowT < rest and rest - nowT <= BLOODSHIELD_REST then return false, "it did not rise a moment ago: resting" end
  T.bloodshieldRestUntil = nil
  local sentAt = tonumber(T.bloodshieldSentAt)
  -- A run of sends ends when none came for BLOODSHIELD_RUN_GAP s (a later round wiped the queued one): the next send starts a new clock.
  local lastAt = tonumber(T.bloodshieldLastSentAt)
  if sentAt and (not lastAt or nowT - lastAt >= BLOODSHIELD_RUN_GAP) then
    T.bloodshieldSentAt, sentAt = nil, nil
  end
  if sentAt and nowT - sentAt >= BLOODSHIELD_CONFIRM then
    T.bloodshieldSentAt, T.bloodshieldLastSentAt = nil, nil
    T.bloodshieldRestUntil = nowT + BLOODSHIELD_REST
    if ataxiaEcho then
      ataxiaEcho("<firebrick>BLOODSHIELD<reset> sent for " .. BLOODSHIELD_CONFIRM
        .. " s and never rose -- no more for " .. BLOODSHIELD_REST .. " s.")
    end
    return false, "sent for " .. BLOODSHIELD_CONFIRM .. " s with no raise line: resting " .. BLOODSHIELD_REST .. " s"
  end
  if ataxiaBasher_bravado and ataxiaBasher_bravado() then return false, "Bravado: a blood barrier does nothing" end
  if ataxiaBasher_recklessRage and ataxiaBasher_recklessRage() then return false, "Reckless Rage: a blood barrier does nothing" end
  if ataxia and ataxia.afflictions and ataxia.afflictions.prone then
    return false, "prone (the cloak can refuse, or eat the blood, prone)"
  end
  return true
end

-- A send went (the round's, the stand's or the hit and run's). The first send of a run starts the
-- BLOODSHIELD_CONFIRM clock; the charge stays until the raise line.
function ataxiaBasher_bloodshieldSent()
  ataxiaTemp = ataxiaTemp or {}
  local nowT = (getEpoch and getEpoch()) or 0
  if not tonumber(ataxiaTemp.bloodshieldSentAt) then ataxiaTemp.bloodshieldSentAt = nowT end
  ataxiaTemp.bloodshieldLastSentAt = nowT
end

-- "You have not shed enough blood to activate your cloak's power." (trigger 840): empty, whatever we counted. Five kills fill it again.
function ataxiaBasher_bloodshieldRefused()
  ataxiaTemp = ataxiaTemp or {}
  local T = ataxiaTemp
  T.bloodshieldReady, T.bloodshieldKills = nil, 0
  T.bloodshieldSentAt, T.bloodshieldLastSentAt = nil, nil
end

-- The raise line (trigger highlighting/038): the shield is up. It took no blood, and it proves that the cloak is full.
function ataxiaBasher_bloodshieldRaised()
  ataxiaTemp = ataxiaTemp or {}
  local T, t = ataxiaTemp, bsNow()
  T.bloodshieldUp, T.bloodshieldRaisedAt = true, t
  local killAt = tonumber(T.bloodshieldKillAt)
  if not killAt or t - killAt >= BLOODSHIELD_DRAIN then killAt = t end -- a kill that we did not count kept it full
  T.bloodshieldReady, T.bloodshieldKillAt = true, killAt
  T.bloodshieldSentAt, T.bloodshieldLastSentAt, T.bloodshieldRestUntil = nil, nil, nil
end

-- DID IT STOP THE ATTACK THAT ENDED IT? (v4.7.833.) Some attacks go through it: of 5 raised against Chief Inspector Wavel one stopped a blow, three
-- fell with his glyph's full damage and one with an affix's tick; a corrupted priest's mace went through 19 times (OURS, 2026-12-21 to -23). Told only
-- with ONE denizen here, or we do not know whose attack it was. Trigger highlighting/039 (the shield is gone; `Health lost:` of the same attack came
-- just before) and trigger 041 (the attack fell on the reflection; it comes just after). Returns true when the damage came through.
local BLOODSHIELD_SAME, BLOODSHIELD_PASSED = 0.1, 2
local function bsLone()
  local only, n = nil, 0
  for id, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    if type(name) == "string" and not (ataxiaBasher_isOwnDenizen and ataxiaBasher_isOwnDenizen(name)) and not (ataxiaBasher_isMount and ataxiaBasher_isMount(id)) then only, n = name:lower(), n + 1 end
  end
  return n == 1 and only or nil
end
local function bsRipple()
  local M = ataxia and ataxia.mnemosyne
  return M and M.run and tonumber(M.run.ripple) or 0
end
local function bsRecord(name)
  local all, ripple = ataxiaTemp.bloodshieldVs, bsRipple()
  if type(all) ~= "table" or all.ripple ~= ripple then all = { ripple = ripple }; ataxiaTemp.bloodshieldVs = all end -- each ripple starts again
  all[name] = all[name] or { passed = 0, stopped = 0 }
  return all[name]
end
function ataxiaBasher_bloodshieldLost()
  ataxiaTemp = ataxiaTemp or {}
  local T, t, name = ataxiaTemp, bsNow(), bsLone()
  T.bloodshieldUp, T.bloodshieldLostTo = nil, nil
  local hits = type(T.mnemRoomHits) == "table" and T.mnemRoomHits or {}
  local h = hits[#hits]
  local passed = h ~= nil and t - (tonumber(h.t) or 0) >= 0 and t - (tonumber(h.t) or 0) <= BLOODSHIELD_SAME
  if not name then return false end
  if passed and not h.named then return false end -- a tick of an affix ended it: no news of him
  local r = bsRecord(name)
  if passed then r.passed = r.passed + 1 else r.stopped = r.stopped + 1 end
  T.bloodshieldLostTo = { name = name, at = t, passed = passed }
  return passed
end
function ataxiaBasher_bloodshieldStopped()
  local l = ataxiaTemp and ataxiaTemp.bloodshieldLostTo
  if not (l and l.passed and bsNow() - l.at <= BLOODSHIELD_SAME) then return end
  l.passed = false
  local r = bsRecord(l.name)
  r.passed, r.stopped = r.passed - 1, r.stopped + 1
end
-- Why no more shields against the one denizen here, or nil.
function ataxiaBasher_bloodshieldUseless()
  local name = bsLone()
  local all = ataxiaTemp and ataxiaTemp.bloodshieldVs
  local r = name and type(all) == "table" and all.ripple == bsRipple() and all[name]
  if r and r.passed >= BLOODSHIELD_PASSED and r.passed > r.stopped then
    return string.format("%s's attacks go through it (%d of %d)", name, r.passed, r.passed + r.stopped)
  end
end

-- A round went out without the shield: a queued one is wiped, so a later send starts a new clock.
function ataxiaBasher_bloodshieldNotSent()
  if ataxiaTemp then ataxiaTemp.bloodshieldSentAt = nil end
end

-- THE SHIELD'S OWN ROUND: `queue addclearfull freestand activate bloodshield`, nothing after it. The
-- server runs it when we have balance and equilibrium, standing and free; the next round's attack then
-- waits for the equilibrium it took (0.78 s OURS). Not while the attack gate is closed (the queue would
-- wait out the binding while the confirm clock runs) and not while an escape owns the equilibrium
-- (v4.7.543: a pull's step out rides the next round's hit; the shield must not delay it). The caller
-- has checked ataxiaBasher_bloodshieldReady and the reason it is wanted. True, or false and why not.
function ataxiaBasher_bloodshieldRound(why)
  if ataxiaTemp and ataxiaTemp.bashFlee then return false, "a flee is under way" end
  local a = (ataxia and ataxia.afflictions) or {}
  for _, k in ipairs(ATTACK_GATE_AFFS) do
    if a[k] then return false, k .. " (the queue could not run it)" end
  end
  if ataxia_escapeOwnsEq then
    local okE, owns, ownWhy = pcall(ataxia_escapeOwnsEq, true)
    if okE and owns then return false, "the escape owns the equilibrium: " .. tostring(ownWhy) end
  end
  send(BLOODSHIELD_ROUND)
  ataxiaBasher_diagnoseNoteSent(BLOODSHIELD_ROUND, "the bloodshield round")
  ataxiaBasher_bloodshieldSent()
  whyPick("bloodshield", "alone: it costs equilibrium, 0.71 to 0.78 s OURS, and the attack waits for it: %s", tostring(why))
  return true
end

-- The denizens here that are not ours (a falcon, a totem spirit).
local function strangersHere()
  local n = 0
  for _, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    if not (ataxiaBasher_isOwnDenizen and ataxiaBasher_isOwnDenizen(name)) then n = n + 1 end
  end
  return n
end

-- IN A QUIET MOMENT (v4.7.815): nobody here, balance and equilibrium up, so the 0.71 s delay only our next step, and the first attack of the
-- next room is blocked. Sent by itself: a step sent after it goes to the `free` queue, which waits for the equilibrium. `site` is for the
-- decision log, `sys` its system. `ask` (v4.7.831, 008 M._shieldDefers): would it go once the equilibrium is back? Nothing is sent or
-- noted then. True, or false and why not.
function ataxiaBasher_bloodshieldQuiet(site, sys, ask)
  local ok, why = ataxiaBasher_bloodshieldReady()
  if not ok then return false, why end
  if ataxia.settings and ataxia.settings.paused then return false, "the system is paused" end
  local lastAt = tonumber(ataxiaTemp.bloodshieldLastSentAt)
  if lastAt and bsNow() - lastAt < 1.4 then return false, "sent a moment ago" end
  if strangersHere() > 0 then return false, "a denizen is here: the round decides" end
  local vit = gmcp and gmcp.Char and gmcp.Char.Vitals
  if not (vit and tostring(vit.bal) == "1" and (ask or tostring(vit.eq) == "1")) then return false, "balance or equilibrium is down" end
  if ataxiaTemp.bashFlee then return false, "a flee is under way" end
  for _, k in ipairs(ATTACK_GATE_AFFS) do
    if ataxia.afflictions[k] then return false, k end
  end
  if ataxia.afflictions.retardation or ataxia.retardation then return false, "retardation: one command at a time" end
  local M = ataxia.mnemosyne
  local S = M and M.swarm
  if S and S.moveLocked and S.moveLocked() then return false, "a tumble: anything sent stops it" end
  if M and M.roomLava and M.roomLava() then return false, "the lava burns us" end
  local K = M and M.magiKite
  if K and K.active and K.active() then return false, "the Magi kite owns the equilibrium" end
  if ataxia_escapeOwnsEq then
    local okE, owns, ownWhy = pcall(ataxia_escapeOwnsEq, true)
    if okE and owns then return false, "the escape owns the equilibrium: " .. tostring(ownWhy) end
  end
  if ask then return true end
  send("activate bloodshield", false)
  ataxiaBasher_bloodshieldSent()
  if ataxia_decision then ataxia_decision(sys or "basher", "bloodshield", "it blocks the next attack: " .. tostring(site)) end
  return true
end

-- Why this round raises it, or nil; and why a wanted one waits. `n` denizens here, `targets` of them on the hunting list, `boss`, `big` (the
-- big blow of ataxiaBasher_bloodshieldWanted).
function ataxiaBasher_bloodshieldFight(n, targets, boss, big)
  -- "blows": it stops a blow, so low mana by a corrupted priest's affix raises none (basher/016).
  local v = (ataxiaBasher_safeHpp and ataxiaBasher_safeHpp("blows")) or (ataxia.vitals and tonumber(ataxia.vitals.hpp)) or 0
  local few = n <= 2
  local why = boss and "a boss is here" or (targets >= 4 and (targets .. " target denizens")) or big or nil
  if not why and few and targets > 0 and v > 0 and v < BLOODSHIELD_LOW then
    local mob = ataxiaBasher_infoHp and tonumber(ataxiaBasher_infoHp())
    if not (mob and mob > 0 and mob <= BLOODSHIELD_FINISH) then
      why = string.format("%d%% health against %d", math.floor(v), n)
    end
  end
  if not why then return nil end
  local useless = ataxiaBasher_bloodshieldUseless() -- v4.7.833
  if useless then return nil, tostring(why) .. ", but " .. useless end
  local at, gap = tonumber(ataxiaTemp.bloodshieldRaisedAt), few and BLOODSHIELD_GAP_FEW or BLOODSHIELD_GAP_CROWD
  local age = at and bsNow() - at
  if age and age >= 0 and age < gap then
    return nil, string.format("%s, but the last one rose %.1f s ago (one each %d s with %d here)", tostring(why), age, gap, n)
  end
  return tostring(why)
end

-- ---------------------------------------------------------------------------------------------
-- A RIDER IS NOT FREE: IT GOES ALONE (v4.7.553, the maintainer: "yes fix the riders too").
--
-- The legend deck card, Death Stare, the belch and the soulstorm rode IN FRONT of the class swing on
-- the note "3s of eq rides free beside every balance swing". No order makes an equilibrium action free
-- (kb/mechanics/balance-and-queueing.md, "An equilibrium rider is not free"):
--   * eq first: after `touch tentacle` ("Equilibrium used: 2.14s."), the balance `combo` behind it drew
--     "You must regain equilibrium first." and was held until the equilibrium came back
--     (kb/raw/logs/ours/2026-11-03_081009_Froedine.log:406-411, run at :520-523, 2.04 s later);
--   * balance first: after a combo, `mind crush` drew "You must regain balance first." and was held
--     2.06 s (kb/raw/logs/ours/2026-11-02_122916_Antoninus.log:2531-2532, run at :2715).
-- So the swing waits for the rider's equilibrium either way, and a card draw costs BALANCE (a whole
-- swing: "Balance used: 2.6s.", ANOTHER PLAYER, kb/raw/logs/2026-11-01_unknown_earthlord-vs-
-- blademaster_loss_OwkA-G99.txt:16-21). A rider in front of the swing only hid that wait, and the
-- server could not hold it: our `;` chain goes out as raw commands (the separator is split by the
-- client), so a rider picked off balance was refused, then wiped by the next 0.3 s rebuild.
--
-- Each one now pays its cost openly, as the round, when its value beats the swing time it takes:
--   card        balance (a swing). Every pick is a user rule (basher/010: Maran at 20%, Seasone at 35%,
--               Morimbuul while bound, Matic in a crowd, Covenant/Xylthus for a battlerage). Kept.
--   death stare 3.00 s eq BASE (2.55 OURS x0.85): kills one non-boss denizen outright. Kept.
--   belch       4.00 s eq BASE (3.40 OURS): a room hit on 2+ denizens (the user's log: three dead in one
--               belch). Kept.
--   soulstorm   eq "greatly reduced" against a denizen (ABADMIN 142; size not captured): +10% damage on
--               that soul for its life, once per denizen. The user asked for it ("We should use this
--               once"); kept, and it is the cheapest of the four.
--   deepfreeze  (2026-12-01, the Infernal's Winter's Heart cast) 4.00 s eq BASE (3.40 OURS): a cold hit
--               on every denizen at 2+. It left the Infernal round, where it had no cooldown of its own
--               (basher/002 ataxiaBasher_deepfreezeRider: the landing, the bound and the gap).
-- ONE per round, in that order; the swing follows when the rider has run. The round is one queued
-- command (`queue addclearfull freestand <rider>`, no `;`), so the server holds it until balance and
-- equilibrium are back, and each rider replays it until its own line lands (the REPLAY rule) or its
-- bound passes. Not while a flee runs, the attack gate is shut, we are prone (a freestand entry waits
-- and nothing would stand us) or an escape owns the equilibrium (v4.7.543: a pull's step out rides the
-- next swing). True, or false and why not.
local RIDER_ROUND = "queue addclearfull freestand "

-- `asHit` (v4.7.848): the rider would BE the pull's hit (ataxiaBasher_pullHitRider below), so the pull does not shut the gate.
function ataxiaBasher_riderGate(asHit)
  if ataxiaTemp and ataxiaTemp.bashFlee then return false, "a flee is under way" end
  local a = (ataxia and ataxia.afflictions) or {}
  for _, k in ipairs(ATTACK_GATE_AFFS) do
    if a[k] then return false, k .. " (the queue could not run it)" end
  end
  if a.prone then return false, "prone: a freestand entry would wait and nothing would stand us" end
  if ataxia_escapeOwnsEq then
    local okE, owns, ownWhy, kind = pcall(ataxia_escapeOwnsEq, true)
    if okE and owns and not (asHit and kind == "pull") then return false, "the escape owns the equilibrium: " .. tostring(ownWhy) end
  end
  return true
end

-- A CLASS RIDER WAITS FOR A PULL'S STEP OUT (2026-12-01). The riders inside a class's round
-- (basher/002: deathaura, fury, quash, Kai Choke, Spirit Rend, NUMB, the Blademaster storm and
-- augment, chrono blur, the joke, the lightwall, the Psion keepers, the runes and the wrack)
-- go in front of the swing, and each costs its equilibrium (or balance) before the
-- swing, and so before the step out that rides it (swarm.decorate, mnemosyne/009). While an escape
-- owns the equilibrium (the same question ataxiaBasher_riderGate asks, `ataxia_escapeOwnsEq(true)`;
-- v4.7.543: nothing spends eq while an escape waits) every such rider stands down and the swing goes
-- alone. The reason, or nil. Side-effect free; a broken predicate holds nothing.
function ataxiaBasher_classRiderHeld()
  if not ataxia_escapeOwnsEq then return nil end
  local okE, owns, ownWhy = pcall(ataxia_escapeOwnsEq, true)
  if okE and owns then return "the escape owns the equilibrium: " .. tostring(ownWhy) end
  return nil
end

-- The rider command as one queued line: the separator and the spaces the rider functions append go.
local function riderBare(cmd, sp)
  local s = tostring(cmd or "")
  sp = sp or ";"
  while true do
    local t = s:gsub("%s+$", "")
    if sp ~= "" and t:sub(-#sp) == sp then t = t:sub(1, -#sp - 1) end
    t = t:gsub(";%s*$", "")
    if t == s then break end
    s = t
  end
  return s
end

function ataxiaBasher_riderRound(name, cmd, cost, why)
  local sp = (ataxia and ataxia.settings and ataxia.settings.separator) or ";"
  local bare = riderBare(cmd, sp)
  if bare == "" then return false, "no command" end
  local ok, no = ataxiaBasher_riderGate()
  if not ok then return false, no end
  send(RIDER_ROUND .. bare)
  ataxiaBasher_diagnoseNoteSent(RIDER_ROUND .. bare, "the " .. tostring(name) .. " round")
  whyPick(name, "its own round, at %s; the swing waits for it: %s", tostring(cost), tostring(why))
  return true
end

-- A PULL'S HIT MAY BE THE BLOW THAT KILLS (v4.7.848, its review). From v4.7.848 a pull starts before the first round of a visit, and the gate above
-- refuses every rider while a pull's hit is the next round. So a crowd that is pulled at each visit never got Death Stare, which the maintainer wants
-- there "immediately" (the same from ripple 20 on since the count rule of 2026-12-14). Three of the riders are blows on a room: they go as the hit
-- itself, in the class swing's place, and the step out rides them as it rides the swing (mnemosyne/009 S.decorate).
--   death stare  2.55 s OURS: under the bite's 2.8 s, and one of them is gone for good. Always.
--   belch, deepfreeze  3.40 s OURS: a hit on all of them, when those seconds leave us above the escape line (S.hitMayCost).
-- Only with balance and equilibrium up: this line goes raw behind `stand`, as the swing does, and a rider picked off balance is refused. The card,
-- Nicator, the soulstorm and the bloodshield do not hit the room and wait for the next round without a pull, next door or later.
-- The command and its name, or nil. Asking stamps the pick, so it is asked only when it goes.
function ataxiaBasher_pullHitRider(sp, class)
  local M = ataxia and ataxia.mnemosyne
  local S = M and M.swarm
  if not (S and S.pullHitPending and S.pullHitPending()) then return nil end
  if not ataxiaBasher_riderGate(true) or (M._balEqUp and not M._balEqUp()) then return nil end
  local function ask(fn, ...)
    if not fn then return nil end
    local ok, res = pcall(fn, ...)
    local bare = ok and riderBare(res, sp) or ""
    return bare ~= "" and bare or nil
  end
  local cmd = ask(ataxiaBasher_deathStare, sp)
  if cmd then return cmd, "death stare" end
  if not (S.hitMayCost and S.hitMayCost(3.4)) then return nil end
  cmd = not ataxiaBasher_areaHeld() and not (ataxiaBasher_ownGasHere and ataxiaBasher_ownGasHere()) and ask(ataxiaBasher_deadBreathBelch, sp)
  if cmd then
    if ataxiaBasher_belchLaid then ataxiaBasher_belchLaid() end
    return cmd, "belch"
  end
  cmd = ask(ataxiaBasher_deepfreezeRider, sp, class)
  if cmd then -- nobody asks again in this room, so its landing is not seen: the swing's turn (DEEPFREEZE_GAP) starts now
    ataxiaTemp.deepfreezePendingAt, ataxiaTemp.deepfreezeGapAt = nil, (getEpoch and getEpoch()) or os.time()
    return cmd, "deepfreeze"
  end
  return nil
end

-- THE NICATOR CARD (the `nicator` toggle, configs/003). A card draw costs BALANCE, a whole swing (above).
-- Until v4.7.553 it rode in front of every round until the Nicator defence showed (trigger 357), so the
-- swing behind it was refused each time. Now it is a rider round: replayed for NICATOR_HOLD s until the
-- defence shows, then not tried again for NICATOR_RETRY s, so a deck with no charge left cannot hold
-- the swing back for good. The command, or nil.
local NICATOR_HOLD = 4
local NICATOR_RETRY = 30
function ataxiaBasher_nicatorPick()
  if not (ataxiaBasher and ataxiaBasher.nicator) then return nil end
  if haveDef and haveDef("nicatorlegend") then
    if ataxiaTemp then ataxiaTemp.nicatorAt = nil end
    return nil
  end
  ataxiaTemp = ataxiaTemp or {}
  local nowT = (getEpoch and getEpoch()) or 0
  local at = tonumber(ataxiaTemp.nicatorAt)
  if at and (nowT - at) < NICATOR_HOLD then return "legenddeck draw nicator" end
  if at and (nowT - at) < NICATOR_RETRY then return nil end
  ataxiaTemp.nicatorAt = nowT
  return "legenddeck draw nicator"
end

-- IS THE NEXT BLOW BIG? (2026-12-01, user: "Try reflections and stand, but if we are taking too much
-- damage (they attack faster than our reflections) you can also try activate bloodshield (any class
-- it is a talisman we have)".) Why, or nil:
--   a hit-and-run room: one attack here in the last 30 s took the bar (mnemosyne/009 S._hitRunApplies:
--     from the wade, `swarm.hitRunHit`, 4000);
--   a Magi reflection stand the denizens outpace (basher/017 ataxiaBasher_magiReflectOutpaced: two
--     attacks landed since the last reflection rose). While a reflection stands, the gap before it
--     (ataxiaBasher_magiReflectLastGap): the reflection goes first, and the shield is raised in its
--     hold, where our equilibrium idles, so the next gap has a second block (v4.7.550).
function ataxiaBasher_bloodshieldWanted()
  if ataxiaBasher_magiReflectActive and ataxiaBasher_magiReflectActive() then
    if ataxiaBasher_magiReflectPhase and ataxiaBasher_magiReflectPhase() == "up" then
      return ataxiaBasher_magiReflectLastGap and ataxiaBasher_magiReflectLastGap() or nil
    end
    local out = ataxiaBasher_magiReflectOutpaced and ataxiaBasher_magiReflectOutpaced()
    if out then return out end
  end
  local S = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if S and S._hitRunApplies and ataxiaBasher.inMnemosyne then
    local ok, applies, big, bar, bwhy = pcall(S._hitRunApplies)
    if ok and applies == true then
      if bwhy then return tostring(bwhy) end
      return "a big blow: one attack here took " .. tostring(big) .. " (the hit-and-run bar " .. tostring(bar) .. ")"
    end
  end
  return nil
end

-- The rescues that go while the death room or the bleed stand holds our attack. True when one was sent.
local DEATH_ROOM_CARDS = { Maran = true, Morimbuul = true } -- no other card: each draw costs the balance we keep for the way out
local function deathRoomRescue(sp)
  -- A rescue card is on its way: the caller holds. Any other card does not stop a rescue (review: Maran came 1.2 s later behind a Matic).
  local out = ataxiaBasher_mnemLdeckAwait and ataxiaBasher_mnemLdeckAwait() and ataxiaTemp.mnemLdeckPending
  if out and DEATH_ROOM_CARDS[out.key] then return false end
  if ataxiaBasher_bloodshieldReady() and ataxiaBasher_bloodshieldRound("the room of our death, full of denizens") then return true end
  if not ataxiaBasher_mnemLdeck then return false end
  local ok, card = pcall(ataxiaBasher_mnemLdeck, sp, DEATH_ROOM_CARDS)
  if not ok or type(card) ~= "string" or card == "" then return false end
  if ataxiaBasher_riderRound("card", card, "a card draw costs balance, 2.6 s ANOTHER PLAYER", "a rescue while our attack is held") then
    if ataxiaBasher_mnemLdeckSent then ataxiaBasher_mnemLdeckSent() end
    return true
  end
  -- Bound: the freestand queue cannot run it; the free queue can, as in the ordinary round below.
  local free = ataxiaBasher_mnemLdeckFree and ataxiaBasher_mnemLdeckFree()
  if free then send("queue add free " .. free) end
  return free ~= nil
end

-- THE HUNTER'S AVATAR (Season 3, shrine to Lupus, v4.7.760; the maintainer 2026-12-19: "We need to add these abilities, when
-- we are this avatar to all bashing immediately so I can use it now."). The boon text (kb/raw/live/
-- 2026-12-19_lupus_shrine_lycanthropy.txt): CLAW denizens, "significant" cutting damage, each use speeds up the other
-- lycanthropy abilities for 10 s, stacking up to five; FRENZY hits every denizen here, once every 30 s; DEVOUR, "a large
-- amount", slays below 10% and restores 10% health, willpower and endurance. This round REPLACES the class's attack for any
-- class, with the class's battlerage in front. MEASURED (v4.7.761, OURS, the wade record of 2026-12-19, damage per second
-- of balance): flick 3510/s (425 uses), CLAW 9338/s (4, one 49134 crit), DEVOUR 2688/s (18), FRENZY 61118 in one use.
-- The order (user; v4.7.809): free attacks (battlerage, falcon, hyena); DEVOUR to finish (the target at LYC_SLAY % or less); a Runewarden's BISECT when it kills; FRENZY whenever it is off its 30 s (DEVOUR slays when the bite brings it below 10%, and
-- only a slain denizen heals us, 10%; to heal at any health of the target was wrong until v4.7.789); else CLAW (the maintainer, 2026-12-21: "We should also use claw as it
-- reduces the cool downs of the other Lupus abilities which is more DPS overall due to speed. Implement that please.").
-- MEASURED that day (OURS, a Runewarden wade; kb/mechanics/mnemosyne-boons.md, "The Hunter's Avatar"): five claws bring the
-- balance of FRENZY and DEVOUR from 1.8 s to 1.3 s and CLAW's own from 1.2 s to 0.9 s, and CLAW did 17946/s against 13920/s of
-- the class. FRENZY's 30 s stay 30 s. The pick by the last 20 uses (v4.7.774) is gone: it said 6726/s for the same CLAW.
-- nil hands the round to the class. It does that for a denizen's shield (the class's raze; no round of the Avatar breaks one) and for
-- the Runewarden's Stormcleaver execute (review of v4.7.781: with CLAW in every round both were gone).
-- LYC_SLAY (the maintainer, 2026-12-21: DEVOUR "should be used before bisect because it heals us"; "Bisect at 11 to 20 percent if we cannot
-- devour"): at 15% or less DEVOUR goes before BISECT and before FRENZY, for every class. MEASURED (OURS, the wade of 2026-12-21, the health BEFORE
-- the bite): from 11% to 15% DEVOUR killed 18 of 19 in 1.8 s (1.3 s after claws), BISECT 24 of 27 in 2.4 s; and only DEVOUR heals. A bite with no
-- critical took 4 to 11 points: from 16% only 19 of 31 bites would end below 10%, so from there BISECT is first. Until v4.7.809 this was 10: the
-- count behind it read the health AFTER the bite (the game sends the new health above the text of the attack), so a bite that failed at 25% was
-- counted as one that failed at 16%.
local LYC_FRENZY_CD, LYC_SLAY = 30, 15
-- THE GAME'S LINES SAY WHEN FRENZY IS SPENT AND READY (v4.7.783): its own line starts the 30 s (trigger 824), "Your lycanthropic
-- fury builds once more" ends them (trigger mnemosyne/156). Building the round starts nothing: a round is replaced before it runs,
-- and in 10 of 33 cases (OURS, 2026-12-21) FRENZY then waited 30 s more. LYC_FRENZY_ASK: FRENZY rounds built for this long with no
-- line mean that the game refuses it (a restart of Mudlet in its 30 s): then the 30 s count from here and CLAW goes on.
-- A gap of LYC_FRENZY_GAP s between two built rounds starts that count again.
local LYC_FRENZY_ASK, LYC_FRENZY_GAP = 6, 3

-- NO AREA ATTACK UNDER HAEMOPHILIAC (2026-12-21, from a death; user: "We try not to use AOE attacks as it will destroy our
-- health"). Each kill there makes us bleed for about 4,100 (OURS, median of 49 kills, 15% of our maximum), and the whole
-- sum hits us every 5.5 s, through a shield too. An area attack brings all of them near death together, so the kills come
-- in one row. With two or more denizens here the Culling Blade (ataxiaBasher_cullAfford), FRENZY, the sowulu nails, BELCH and the knights' ARC wait;
-- one denizen gets them as before. NOT covered: the area spells of the Magi and other classes, and the boons that hit by themselves.
-- AND NONE WHILE IRONBEARD IS OUR GUEST (2026-12-24, `ataxiaTemp.giftGiver`, update_stuff/003). OURS, 2026-12-23 16:13:44: 0.5 s after his gift our
-- lightwall burned the whole room, him too, and he struck us for 18 s: 5,897 health and nine times on the ground. He goes by himself 20 s after he came.
-- Returns true and why; the Serpent's lightwall asks for the guest itself (basher/002).
function ataxiaBasher_areaHeld()
  if ataxiaTemp and ataxiaTemp.giftGiver then return true, "Ironbeard is our guest: an attack on the whole room makes him strike us" end
  if not (mnemHaemophiliac == true and ataxiaBasher and ataxiaBasher.inMnemosyne == true) then return false end
  local M = ataxia and ataxia.mnemosyne
  if ((M and M._denizenCount and tonumber(M._denizenCount())) or 0) < 2 then return false end
  return true, "Haemophiliac: each kill makes us bleed, no area attack at 2 or more"
end
function ataxiaBasher_frenzyUsed()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.lycFrenzyAt, ataxiaTemp.lycFrenzyAsk = getEpoch(), nil
end
function ataxiaBasher_frenzyReady()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.lycFrenzyAt, ataxiaTemp.lycFrenzyAsk = nil, nil
end
-- THE GAME REFUSES IT (v4.7.823, trigger mnemosyne/166): FRENZY is spent, and we did not see its line (blackout hides it). The 30 s count from
-- here, and the ready line ends them earlier. Without this the next rounds asked for FRENZY again and again, and a refused one leaves nothing in
-- the queue for the balance to come back to: 29 refusals in 3 blackouts of the wades of 2026-12-22, the last 8 from 7 to 5 s before our last death.
function ataxiaBasher_frenzyRefused()
  ataxiaTemp = ataxiaTemp or {}
  local at = tonumber(ataxiaTemp.lycFrenzyAt)
  if at and getEpoch() - at < LYC_FRENZY_CD then return false, "we know that it is spent" end
  ataxiaBasher_frenzyUsed()
  return true
end
-- These four have their battlerage, with the Culling Blade, in their class round; `assembleBattlerage` has only a poor copy of it.
local LYC_OWN_BR = { Runewarden = "ataxiaBasher_rwBattlerage", Psion = "ataxiaBasher_psionBattlerage", Depthswalker = "ataxiaBasher_dwBattlerage",
  ["Golden Dragon"] = "ataxiaBasher_goldenDragonBattlerage" } -- the aeon/amnesia control rotation; assembleBattlerage has none (T16)
local LYC_FURY = { Runewarden = true, Infernal = true, Paladin = true, Unnamable = true }

-- A PET THAT IS NOT THERE (2026-12-24). A Runewarden without a falcon, or an Infernal without a hyena, sent the order in every round of
-- every hunt: only the game's answer (triggers 367, 369, 370) starts the cooldown, and none came. So: asked for PET_DEAF s without a
-- break (no gap over PET_BREAK s) in PET_ASKS rounds or more, and never answered, the order stays out for PET_OUT s, and we say so once
-- until the pet answers. An answer comes within the first round, so a living pet never gets here; the whistle of a recall ends it at
-- once (ataxiaBasher_petWhistled, basher/005). Ask only for a round that carries the order: each call counts as one.
local PET_DEAF, PET_ASKS, PET_BREAK, PET_OUT = 30, 12, 5, 300
function ataxiaBasher_petAsk(pet)
	ataxiaTemp = ataxiaTemp or {}
	ataxiaTemp.petAsk = type(ataxiaTemp.petAsk) == "table" and ataxiaTemp.petAsk or {}
	local ready = pet == "hyena" and ataxiaBasher.hyenaMaulReady or pet == "falcon" and ataxiaBasher.falconRakeReady
	local told = type(ataxiaTemp.petDeafSaid) == "table" and ataxiaTemp.petDeafSaid or {}
	ataxiaTemp.petDeafSaid = told
	if not ready then ataxiaTemp.petAsk[pet], told[pet] = nil, nil; return false, "on its cooldown" end -- she answered
	if ataxiaTemp.petStray then ataxiaTemp.petAsk[pet] = nil; return true end -- "too far away": she lives, and her recall is owed (below)
	local now = getEpoch()
	local a = ataxiaTemp.petAsk[pet]
	if a and a.out then
		if now >= a.out - PET_OUT and now < a.out then
			local why = "no answer from the " .. pet .. " for " .. PET_DEAF .. " s: asked again in " .. math.ceil(a.out - now) .. " s"
			if ataxiaWhy then ataxiaWhy.skip(pet == "hyena" and "hyena maul" or "falcon rake", why) end
			return false, why
		end
		a = nil
	end
	if not a or now - a.last > PET_BREAK or now < a.last then a = { first = now, n = 0 } end
	a.last, a.n = now, a.n + 1
	if now - a.first >= PET_DEAF and a.n >= PET_ASKS then
		a = { out = now + PET_OUT }
		if not told[pet] then
			told[pet] = true
			ataxiaEcho("Your " .. pet .. " did not answer for " .. PET_DEAF .. " s, so I leave the order out of the rounds and ask again every "
				.. math.floor(PET_OUT / 60) .. " minutes.")
		end
	end
	ataxiaTemp.petAsk[pet] = a
	return not a.out
end

-- What goes in front of the Avatar's attack. Only once it is sure that the Avatar's round goes: a pick spends its cooldown.
local function lycRiders(class, sp, noArms)
  -- No arms (ataxiaBasher_armsFreeRound): the battlerage, the pet order and the arm-free riders below only; the fury, the runes and the claw need the arms.
  local fury = noArms and "" or (LYC_FURY[class] and ataxiaBasher_infFury and not ataxiaBasher_classRiderHeld() and ataxiaBasher_infFury(sp) or "")
  -- THE PET ORDER IS FREE (2026-12-21, user: "Free Attacks > Killing Attacks (Bisect) > Lupus Attacks > Runie normal attacks"): it
  -- needs balance and takes none, once every 30 s (OURS that day: 100 FALCON RAKEs, median 2,215 damage). Only the class
  -- round sent it, so it was missing from each round of the Avatar.
  local pet = ""
  if class == "Runewarden" and ataxiaBasher_petAsk("falcon") then pet = "falcon rake " .. target .. sp
  elseif class == "Infernal" and ataxiaBasher_petAsk("hyena") then pet = "hyena maul " .. target .. sp end
  -- THE OTHER FREE RIDERS OF THE CLASS ROUNDS (T16, 2026-12-21; the table is in .claude/projects/basher/README.md). Each is free of
  -- balance and equilibrium and needs no arm (ABADMIN, kb/raw/abadmin/: Requires arms 0), so each goes even with no arms:
  --   Blademaster SHIN PHOENIX (shindo_phoenix_321: no cooldown line, shin only): the reset at low health, the class round's own gate.
  --   Monk TRANSMUTE (kaido_transmute_893: needs balance, takes none): the class round's own rule. In a fight the next round always waits in the
  --   queue, so the order beside it (basher/002 ataxiaBasher_monkTransmuteNow) never has its turn.
  --   Psion PSI FORESIGHT (psionics_foresight_2726: "Pre checks: equilibrium", no cost; the class round sends it the same way).
  --   Depthswalker's Terminus keepers (terminus_trusad_2431, _mainaas_2447: word balance only). They share that word balance with
  --   the class's battlerage, so the battlerage is asked with `wordUsed` once a keeper goes, as in the class round.
  local heal, fore, keeper = "", "", ""
  if class == "Blademaster" and ataxiaBasher_bmPhoenixDue then
    local due, hpp = ataxiaBasher_bmPhoenixDue()
    if due then
      heal = "shin phoenix" .. sp
      if ataxia_fullHealSent then ataxia_fullHealSent() end
      ataxiaBasher_bmPhoenixSay(hpp)
    end
  end
  if class == "Monk" and ataxiaBasher_monkTransmute then
    local mana = ataxiaBasher_monkTransmute()
    if mana then heal = "transmute " .. mana .. sp end
  end
  if class == "Psion" and ataxiaBasher_psionForesight then fore = ataxiaBasher_psionForesight(sp) or "" end
  if class == "Depthswalker" and ataxiaBasher_dwKeeper then keeper = ataxiaBasher_dwKeeper(sp) or "" end
  local own = _G[LYC_OWN_BR[class] or ""]
  local brage = own and ataxiaBasher_brCommit(own(sp, keeper ~= "")) or not own and ataxiaBasher_assembleBattlerage and ataxiaBasher_assembleBattlerage() or ""
  -- THE GROUND RUNES STAY IN THE KIT (2026-12-21, user: "we have hammer and nail, so we can use runewarden to sketch sowulu and use
  -- lupus attacks to hit others ... we should still be using everything in our kit"): uruz heals us from three denizens on, and
  -- with Hammer and Nail each CLAW and each denizen that FRENZY hits throws a nail at another one.
  local runes = ""
  if class == "Runewarden" and not noArms and not ataxiaBasher_classRiderHeld() then
    runes = (ataxiaBasher_rwUruz and ataxiaBasher_rwUruz(sp) or "") .. (ataxiaBasher_rwDagaz and ataxiaBasher_rwDagaz(sp) or "")
      .. (ataxiaBasher_rwSowulu and ataxiaBasher_rwSowulu(sp) or "")
  end
  -- THE BARD'S SHIELD (2026-12-24): a song needs the lyre in the hand of the shield, and only his class round wielded the shield again.
  -- Under the claws that round comes with a denizen's shield only, so he stood in the wade with a lyre and no Shield of Absorption.
  local hands = class == "Bard" and not noArms and ("wield right rapier" .. sp .. "wield left shield" .. sp) or ""
  return hands .. heal .. fore .. fury .. runes .. keeper .. brage .. pet
end

-- The round of a class while both arms are out and an attack went less than 2 s ago: the free battlerage and the pet order
-- (the class's own, or the shared assembleBattlerage), "" when it has none. The caller holds on "".
function ataxiaBasher_armsFreeRound(class, sp)
  return lycRiders(class, sp, true)
end

-- THE HEALTH OF OUR TARGET as the game last said it, 0 to 100, or nil (v4.7.794). The game's Target.Info names a denizen, and after a kill it still
-- names the DEAD one until the new one's row comes: median 0.15 s, and 42 rounds of one wade (OURS, 2026-12-21) went out in that gap, so
-- "at 7%" sent a finishing blow at a denizen with full health. Another id than ours, "-1" and no row are all unknown.
function ataxiaBasher_infoHp()
  local info = gmcp and gmcp.IRE and gmcp.IRE.Target and gmcp.IRE.Target.Info
  if type(info) ~= "table" then return nil end
  local id, ours = tonumber(info.id), tonumber(target)
  if id and ours and id ~= ours then return nil end
  local hp = tonumber((tostring(info.hpperc or ""):gsub("%%", "")))
  return hp and hp >= 0 and hp or nil
end

function ataxiaBasher_lycanRound(sp)
  local claws, fury, fangs = ataxiaBasher_towerBoon(mnemLycClaws), ataxiaBasher_towerBoon(mnemLycFury),
    ataxiaBasher_towerBoon(mnemLycFangs)
  if not (claws or fury or fangs) then return nil end
  if not target or target == "" then return nil end
  if ataxiaBasher.shielded then
    whyPick("class", "the Hunter's Avatar: a denizen shield is up, the class breaks it")
    return nil
  end
  ataxiaTemp = ataxiaTemp or {}
  local class = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  if class == "Runewarden" and ataxiaBasher_rwBladeOut then ataxiaBasher_rwBladeOut() end -- the wield; CLAW needs no blade
  local nowT = (getEpoch and getEpoch()) or os.time()
  local mobhp = ataxiaBasher_infoHp()
  if fangs and mobhp and mobhp <= LYC_SLAY then -- 0% is a denizen under 1%
    whyPick("devour", "the Hunter's Avatar: DEVOUR finishes at %d%% or less (target %s%%) and heals us 10%%", LYC_SLAY, tostring(mobhp))
    return lycRiders(class, sp) .. "devour " .. target
  end
  -- HAWKSTEP UNDER THE CLAWS (2026-12-24): one balance, then 25% less damage for as long as we hold it. Only the class round asked for a dance, so with
  -- the claws none came: 827 rounds of the Avatar in the wade of 2026-12-19 (OURS), up to ripple 53, and five deaths with no Hawkstep.
  -- Hawkstep only: what Harrying and Wavedance do for a CLAW is not known (UNVERIFIED). The rounds then wait for it (ataxiaBasher_bardDanceWaiting).
  if class == "Bard" and ataxiaBasher_bardDance then
    local dance = ataxiaBasher_bardDance(sp, "hawkstep")
    if dance ~= "" then
      whyPick("dance", "the Hunter's Avatar: Songstep's dance replaces the claw; %s", tostring(ataxiaTemp.bardDanceWhy or dance))
      return lycRiders(class, sp) .. dance:sub(1, #dance - #sp)
    end
  end
  if class == "Runewarden" and mobhp and mobhp > 0 and mobhp <= (tonumber(ataxiaBasher.bisectExecuteAt) or 20)
    and ataxiaBasher_towerBoon(mnemStormcleaver)
    and not (ataxiaTemp.giftGiver and ataxiaBasher_towerBoon(mnemThunderclap)) -- the class has no BISECT then (ataxiaBasher_rwBisect)
    and not (ataxiaBasher_rwBladeOut and ataxiaBasher_rwBladeOut())
    and not (ataxiaTemp.rwHugalaz and ataxiaTemp.rwHugalaz.off and ataxiaBasher_rwHugalazHolds()) then -- no rune and no more tries: the class has no BISECT either
    whyPick("class", "the Hunter's Avatar: the target is at %s%%, BISECT kills it (Stormcleaver)", mobhp)
    return nil
  end
  if fury and not ataxiaBasher_areaHeld() and nowT - (tonumber(ataxiaTemp.lycFrenzyAt) or -math.huge) >= LYC_FRENZY_CD then
    local ask = ataxiaTemp.lycFrenzyAsk
    if not ask or nowT - ask.last > LYC_FRENZY_GAP then ask = { first = nowT }; ataxiaTemp.lycFrenzyAsk = ask end
    ask.last = nowT
    if nowT - ask.first <= LYC_FRENZY_ASK then
      whyPick("frenzy", "the Hunter's Avatar: FRENZY is off its 30 s (61118 in one use, OURS)")
      return lycRiders(class, sp) .. "frenzy"
    end
    ataxiaBasher_frenzyUsed()
  end
  if claws then
    whyPick("claw", "the Hunter's Avatar: CLAW, each one speeds up FRENZY, DEVOUR and the next CLAW for 10 s")
    return lycRiders(class, sp) .. "claw " .. target
  end
  return nil
end

-- THE WAND'S WAIT AND THE MAGI KITE (v4.7.860). The kite steps out on a cast line, and the wait for 70% health holds every cast: so it leaves now, while
-- the reflections stand. True: the step is queued, and the wait has done its work (kept, it held the cast of the next visit too). With no way out the
-- kite ends and the wait stays: an attack of ours destroys all reflections (HELP 19.10.3).
local function wandKiteOut()
  local K = ataxia.mnemosyne and ataxia.mnemosyne.magiKite
  if not (K and K.castReady and K.castReady()) then return false end
  local ok, left = pcall(K.leaveNow, nil, "the wand is pointed: out while its reflections stand")
  return ok and left and true or false
end
function ataxiaBasher_assembleAttack()
  -- Both emergency branches below now keep their transient state here rather than on the
  -- serialized `ataxia` table, and both run before the first pre-existing unguarded read
  -- (`ataxiaTemp.goldInRoom`), so the guard is hoisted to the top of the round.
  ataxiaTemp = ataxiaTemp or {}
  -- The wand and Maran read the health the safeties read (basher/016, /018): the estimate while
  -- recklessness hides our health (2026-12-04), minus a numbness debt. 0 still means unknown.
  -- "blows": both stop blows, so low mana by a corrupted priest's affix does not spend the wand's hour at full health (v4.7.849).
  local hpNow = ataxiaBasher_safeHpp("blows") or tonumber(ataxia.vitals.hpp) or 0
  -- Wand of Reflection emergency check (requires toggle + wand ID)
  if ataxiaBasher.wandReflection then
    if not ataxia.wandReflectionThreshold then ataxia.wandReflectionThreshold = 10 end
    if not ataxia.wandReflectionRecovery then ataxia.wandReflectionRecovery = 70 end
    local wandId = ataxiaBasher.wandId or "wand"

    -- The ACTIVE latch and the cooldown are transient and live on ataxiaTemp (v4.7.194).
    -- They used to sit on `ataxia`, which is serialized wholesale and deepMerged back with
    -- an unconditional `dst[k] = v` -- while the tempTimer that clears them does not
    -- survive a relog or SYSUPDATE reload. A save taken inside the hour-long cooldown
    -- therefore reloaded with `wandReflectionCooldown = true` and nothing alive to reset
    -- it, permanently disabling the emergency wand; an hour is long enough that being
    -- interrupted mid-cooldown is the NORMAL case, not the edge one. (The `wandreflect off`
    -- alias nils both by hand, which is the tell that this was already being worked around.)
    -- Config -- threshold, recovery, wandId -- correctly stays on the saved namespace.
    local wandReady = ((getEpoch and getEpoch() or 0) - (tonumber(ataxiaTemp.wandReflectAt) or -math.huge)) >= 3600
    if ataxiaTemp.wandReflectActive then
      -- Currently waiting to recover HP
      if hpNow >= ataxia.wandReflectionRecovery then
        ataxiaTemp.wandReflectActive = nil
        ataxiaEcho("HP recovered to " .. ataxia.wandReflectionRecovery .. "%, resuming attacks.")
      else
        -- Keep waiting, don't attack
        if wandKiteOut() then ataxiaTemp.wandReflectActive = nil end -- a kite that starts during the wait
        return whyHold("wand of reflection: attacks held until %s%% health (now %s%%)",
          tostring(ataxia.wandReflectionRecovery), tostring(hpNow))
      end
    elseif hpNow < ataxia.wandReflectionThreshold
       and hpNow ~= 0
       and wandReady then
      -- Off balance or equilibrium the kite's step goes first: its own `cq all` behind the point would delete a point that the game holds.
      -- (Whether POINT needs a balance is not captured.)
      local vit = gmcp and gmcp.Char and gmcp.Char.Vitals or {}
      local left = (tostring(vit.bal) == "0" or tostring(vit.eq) == "0") and wandKiteOut()
      send((left and "" or "cq all;") .. "point " .. wandId .. " at me")
      if not left then ataxiaBasher_diagnoseNoteSent("cq all", "the wand of reflection") end
      ataxiaTemp.wandReflectActive = true
      ataxiaTemp.wandReflectAt = (getEpoch and getEpoch()) or 0 -- 1 hour cooldown (wand is hourly)
      ataxiaEcho("EMERGENCY: HP below 10%! Using wand of reflection, pausing until 70% HP.")
      whyPick("wand of reflection", "health %s%% under %s%%, the wand is off its hour", tostring(hpNow),
        tostring(ataxia.wandReflectionThreshold))
      if left or wandKiteOut() then ataxiaTemp.wandReflectActive = nil end
      return  -- Skip attack this cycle
    end
  end

  -- Maran emergency barrier check (OUT-OF-TOWER path only).
  -- In Mnemosyne the card layer in basher/010 owns Maran along with five other
  -- cards, and rides the assembled round instead of returning and forfeiting a
  -- whole attack cycle -- running both would double-draw a 2-charge card.
  local mnemCards = ataxiaBasher.inMnemosyne
    and ataxiaBasher.mnemLdeck and ataxiaBasher.mnemLdeck.enabled
  if not ataxia.maranThreshold then ataxia.maranThreshold = 25 end
  -- Cooldown on ataxiaTemp as a timestamp, same reason as the wand above (v4.7.194):
  -- `ataxia.maranCooldown = true` was serialized, and the tempTimer that clears it is not,
  -- so a save inside the 65s window reloaded with the emergency barrier permanently
  -- suppressed. `ataxia.maranThreshold` is config and correctly stays where it is.
  -- Any confirmed Maran draw stamps it too (basher/010 ataxiaBasher_mnemLdeckConfirm, 2026-12-07): the
  -- area card rules' Maran, a hand draw.
  local maranReady = ((getEpoch and getEpoch() or 0) - (tonumber(ataxiaTemp.maranAt) or -math.huge)) >= 65
  -- BRAVADO kills prismatic barriers (v4.7.206), and Maran charges regenerate ONE PER HOUR --
  -- so drawing one under the affix spends an hour of regeneration on nothing at all.
  -- The Reckless Rage boon names prismatic barriers too (v4.7.635).
  if ataxiaBasher_bravado() or ataxiaBasher_recklessRage() then maranReady = false end
  -- NO CHARGE COUNT HERE. The old count table said 3 at every login and nothing wrote to it, so this never
  -- asked one. The count of the deck manager (ldm) does not grow back by the hour, so an old 0 would keep the
  -- emergency barrier off. An empty card costs one round in 65 s.
  -- A deck that does not hold her (2026-12-24, basher/010 ataxiaBasher_holdsMaran): the round goes on.
  if not mnemCards
     and hpNow < ataxia.maranThreshold
     and hpNow ~= 0
     and maranReady
     and (not ataxiaBasher_holdsMaran or ataxiaBasher_holdsMaran()) then
    send("cq all;ldeck draw maran")
    ataxiaBasher_diagnoseNoteSent("cq all", "the Maran barrier")
    ataxiaTemp.maranAt = (getEpoch and getEpoch()) or 0 -- 65s cooldown (barrier lasts 60s)
    whyPick("maran", "health %s%% under %s%%: the prismatic barrier", tostring(hpNow),
      tostring(ataxia.maranThreshold))
    return  -- Skip normal attack this cycle
  end

  -- THE MAGI REFLECTION STAND (basher/017): while none stands the round is the reflection ALONE, and
  -- while one stands nothing goes out. Any attack of ours ends our reflection, battlerage included
  -- (our Stormbolt winked it out, kb/raw/live/reflection_attack_2026-11-28.txt), so no battlerage rides.
  -- "attack" (a blow took it) falls through to the class's normal round: one attack, then cast again.
  if ataxiaBasher_magiReflectRound then
    local okR, act, what = pcall(ataxiaBasher_magiReflectRound)
    -- THE HOT SPRINGS HEAL IN THE HOLD (2026-11-29). While a reflection stands no attack goes out and
    -- our equilibrium idles, so bloodboil (a self spell, ataxiaBasher_magiHotSpringsCast) takes it
    -- when the heal is worth a cast. UNCONFIRMED: whether our own self cast ends our reflection. The
    -- captured loss came from our ATTACK (kb/raw/live/reflection_attack_2026-11-28.txt). If it does,
    -- the wink-out line (trigger 026) or gmcp's Remove moves the stand to "hit" as for a blow: one
    -- attack, then a new reflection; the stand goes on, at the cost of one reflection.
    if okR and act == "hold" and ataxiaBasher_magiReflectPhase and ataxiaBasher_magiReflectPhase() == "up" then
      -- THE BLOODSHIELD IN THE HOLD (v4.7.550). The gap before this reflection was outpaced (two attacks
      -- landed past the stand): the reflection went first, and now, while it stands and our equilibrium
      -- idles, the shield is raised (its own round; 0.78 s of equilibrium OURS). The next gap -- our one
      -- attack and the recast -- then has a second block. Before the Hot Springs heal: a
      -- short cast, and the heal takes the next idle equilibrium. The same UNCONFIRMED as the heal below:
      -- whether our own activation ends our reflection (if it does, the stand moves to "hit").
      local gapWhy = ataxiaBasher_bloodshieldWanted and ataxiaBasher_bloodshieldWanted() or nil
      if gapWhy then
        local okS, noWhy = ataxiaBasher_bloodshieldReady()
        if okS then
          local went, notWhy = ataxiaBasher_bloodshieldRound("the reflection stand's hold: " .. tostring(gapWhy))
          if went then return end
          if whyLive() then whySkip("bloodshield", "%s, but %s", tostring(gapWhy), tostring(notWhy)) end
        elseif whyLive() then
          whySkip("bloodshield", "%s, but %s", tostring(gapWhy), tostring(noWhy))
        end
      end
      local okB, cast, boilWhy = pcall(ataxiaBasher_magiHotSpringsCast, "the reflection stand's hold")
      if okB and cast then
        return whyPick("bloodboil", "the reflection stand holds the attacks; the Hot Springs heal: %s", tostring(boilWhy))
      end
      if okB and whyLive() then whySkip("bloodboil", "%s", tostring(boilWhy)) end
    end
    if okR and act == "hold" then return whyHold("the reflection stand: %s", tostring(what)) end
    if okR and act == "cast" then
      whyPick("reflection", "the reflection stand: no reflection stands, cast one")
      -- The reflection is a Magi cast too: the wield rule (basher/002 ataxiaBasher_magiWield) rides it.
      local wieldC = ataxiaBasher_magiWield and ataxiaBasher_magiWield(ataxia.settings.separator) or ""
      -- THE BLOODSHIELD NEVER RIDES THE CAST (v4.7.550). It costs equilibrium (0.78 s OURS), so in
      -- front of the cast it held the reflection back by that much. The reflection goes first; when this
      -- gap was outpaced, the shield follows in the reflection's hold (above), with idle equilibrium.
      if whyLive() then
        local outWhy = ataxiaBasher_magiReflectOutpaced and ataxiaBasher_magiReflectOutpaced()
        if outWhy then whySkip("bloodshield", "%s: the reflection goes first, the shield in its hold", tostring(outWhy)) end
      end
      ataxiaBasher_bloodshieldNotSent()
      local castLine = "queue addclearfull freestand stand" .. ataxia.settings.separator .. wieldC .. what
      send(castLine)
      ataxiaBasher_diagnoseNoteSent(castLine, "the Magi reflection cast")
      return
    end
  end

  -- THE DEATH ROOM (death 2026-12-14 10:39:43; mnemosyne/023): back by hand, with the explorer off, in the room that killed us.
  -- The first attack waits once, at most 3 s. HERE: below the flee, the shield and the escapes (ataxiaBasher_attack) and the
  -- wand, the Maran barrier and the reflection above. The two rescues that the ordinary round carries further down, the
  -- bloodshield and the card layer's Maran (and Morimbuul, which frees us), go in the hold (review 2026-12-14: the hold stood in
  -- ataxiaBasher_attack and stopped them all). Above the diagnose wait, which would add its 4 s to ours; the round in which
  -- the hold ends (`roomOver`) does not wait for a DIAGNOSE either. Every caller of the round comes by here.
  local roomOver = false
  if ataxia_deathRoomHold then
    local okD, deathRoom, over = pcall(ataxia_deathRoomHold)
    if okD and deathRoom then
      if deathRoomRescue(ataxia.settings.separator) then return end
      return whyHold("%s", deathRoom)
    end
    roomOver = okD and over == true
  end
  -- THE BLEED STAND (mnemosyne/009 S._bleedStand): each kill makes us bleed more. HERE for the same reason as the death room (review
  -- of v4.7.786: in ataxiaBasher_attack it stopped the last stand and the shield too, at 9% health).
  local Sw = ataxia.mnemosyne and ataxia.mnemosyne.swarm
  local bleedWhy = Sw and Sw.bleedStandWhy and Sw.bleedStandWhy()
  if bleedWhy then
    if deathRoomRescue(ataxia.settings.separator) then return end
    return whyHold("%s", bleedWhy)
  end
  -- THE TARGET WAS LET GO (v4.7.860): [R] in `bash room` leaves `target` nil. The prompt's own dispatch stops there; the Bash key and the end of a
  -- stun come straight here, and the class round then joined a string with nil: a Lua error, and nothing was sent. HERE for the same reason as the
  -- two above: the first cut stood in ataxiaBasher_attack and held the rescues too (33 old tests).
  if target == nil and ataxiaTemp.targetLetGo then
    if deathRoomRescue(ataxia.settings.separator) then return end
    local t = (getEpoch and getEpoch()) or 0
    if t - (tonumber(ataxiaTemp.noTargetSaidAt) or -10) >= 5 then
      ataxiaTemp.noTargetSaidAt = t
      ataxiaEcho("<grey>no attack: we have no target.")
    end
    return whyHold("no target")
  end

  -- THE DIAGNOSE WAIT HOLDS ONLY AN ORDINARY ATTACK (2026-12-04). It stood in ataxiaBasher_attack above
  -- every arm of the round, so a 4 s wait held the escapes, the last stand, a pull's hit (its arm lives
  -- 2.5 s: mnemosyne/009 PULL_ARM_TIMEOUT, so a pull begun in the wait stepped out without a swing), and
  -- the rescues above (wand, Maran, the reflection). Now it sits here, below every rescue, and
  -- ataxiaBasher_diagnoseRoundHold lets a pull's hit through. Each rescue that deletes the queued
  -- DIAGNOSE ends the wait (ataxiaBasher_diagnoseNoteSent), so the wait never outlives its DIAGNOSE.
  local diagHold = not roomOver and ataxiaBasher_diagnoseRoundHold()
  if diagHold then return whyHold("%s", diagHold) end
  -- A CARD DRAW IS ON ITS WAY (basher/010, v4.7.789): 1 s at most, 0.01 to 0.46 s with an answer. Below the flee, the shield, the escapes, the wand and Maran.
  -- The bloodshield, the class cure and RESTORE of the ordinary round come after it: their `addclearfull` would delete the draw.
  local drawWhy = ataxiaBasher_mnemLdeckAwait and ataxiaBasher_mnemLdeckAwait()
  if drawWhy then return whyHold("%s", drawWhy) end

	get_Battlerage()
	local command = ""
  local class = gmcp.Char.Status.class:title():gsub(" Lady", ""):gsub(" Lord", "")
	local sp = ataxia.settings.separator
	local goldPack = ataxia_goldPack()
	-- The gold needs the arms as much as the swing: three of the four refusals of a round (2026-12-21). Left in the hand
	-- while the game's refusal line is live; the pack goes on when an arm is back.
	local armsRefusing = ataxiaBasher_armsRefusing and ataxiaBasher_armsRefusing()
	if armsRefusing and (ataxiaTemp.goldInRoom or ataxiaTemp.goldinhand) then
		whySkip("gold", "both arms out (the game refused the arms %.1fs ago): the gold stays in the hand", lastStandNow() - tonumber(ataxiaTemp.armsRefusedAt))
	elseif ataxiaTemp.goldInRoom then
    command = command.."get gold"..sp.."open "..goldPack..sp.."put gold in "..goldPack..sp.."close "..goldPack..sp
    ataxiaTemp.armsGoldAt = lastStandNow() -- ataxiaBasher_armsThrottle
  elseif ataxiaTemp.goldinhand then
    command = command.."open "..goldPack..sp.."put gold in "..goldPack..sp.."close "..goldPack..sp
    ataxiaTemp.armsGoldAt = lastStandNow()
  end
	-- The Nicator card (`nicator` toggle) no longer rides here: it is a rider round (v4.7.553,
	-- ataxiaBasher_nicatorPick).

  -- THE BLOODSHIELD IN A FIGHT: the model, the cloak's text and the prices stand at "THE BLOODSHIELD" above.
  -- Not under Bravado: it kills blood barriers (v4.7.206).
  --
  -- ITS OWN ROUND (v4.7.550). ACTIVATE BLOODSHIELD costs equilibrium (0.78 s OURS,
  -- kb/raw/live/bloodshield_eq_2026-12-01.txt), so the attack that rode behind it was refused and held
  -- (or wiped with the held command by the next rebuild). Now the round is the shield alone
  -- (ataxiaBasher_bloodshieldRound), replayed until its raise line, and the next round's attack waits
  -- for the equilibrium. The riders (gold, the card) go with that next round.
  local shieldReady, shieldNo = ataxiaBasher_bloodshieldReady()
  if not shieldReady and ataxiaBasher.bloodMaiden and ataxiaTemp.bloodshieldReady and whyLive() then
    whySkip("bloodshield", "the cloak is full, but %s", tostring(shieldNo))
  end
  if shieldReady then
    -- areaKey(), not gmcp's area: under the incurable-dementia boon gmcp names a hallucinated
    -- real area, so this would read that area's list (or nil) instead of the tower's, never
    -- match a tower denizen, and leave targetCount at 0 -- bloodshield would never fire in
    -- Mnemosyne. areaKey never returns nil, so the `area and` guard is gone with it.
    local area = ataxiaBasher_areaKey()
    local targets = ataxiaBasher.targetList[area]
    local targetCount = 0
    local hasBoss = false
    local bosses = ataxiaBasher.bloodMaidenBosses or {}
    for _, name in pairs(ataxia.denizensHere) do
      if targets then
        for mobKey, mobVal in pairs(targets) do
          local mobName = type(mobKey) == "number" and mobVal or mobKey
          if type(mobName) == "string" and mobName ~= "keyword" and name:lower() == mobName:lower() then
            targetCount = targetCount + 1
            break
          end
        end
      end
      if bosses[name] then hasBoss = true end
    end
    -- One raise, one blocked attack, 0.71 s of ours (ataxiaBasher_bloodshieldFight has the prices).
    -- (Never prone: the cloak refuses under an aggression aura, or eats the blood for nothing;
    -- ataxiaBasher_bloodshieldReady says no.)
    -- 2026-12-01: also when the next blow is big (a hit-and-run room, or a Magi reflection stand the
    -- denizens outpace): ataxiaBasher_bloodshieldWanted.
    local bigWhy = ataxiaBasher_bloodshieldWanted and ataxiaBasher_bloodshieldWanted() or nil
    local why, waits = ataxiaBasher_bloodshieldFight(strangersHere(), targetCount, hasBoss, bigWhy)
    if why then
      local went, notWhy = ataxiaBasher_bloodshieldRound(why)
      if went then return end
      if whyLive() then whySkip("bloodshield", "%s, but %s", why, tostring(notWhy)) end
    elseif whyLive() then
      whySkip("bloodshield", "%s", waits or "for a boss, 4+ target denizens, a big blow, or low health against one or two")
    end
  end
  -- This round goes without the shield: its `queue addclearfull` wipes a queued one.
  ataxiaBasher_bloodshieldNotSent()

  -- Mnemosyne legend deck (basher/010): a state-driven card draw riding the round.
  -- Computed BEFORE the attack gate on purpose -- Morimbuul answers exactly the
  -- bindings that gate closes, so a gated round still has to be able to send it.
  local ldeckCmd = ""
  if ataxiaBasher_mnemLdeck then
    local ok, res = pcall(ataxiaBasher_mnemLdeck, sp)
    if ok and type(res) == "string" then ldeckCmd = res end
  end

  if not ataxiaTemp.bashFlee and not ataxia.afflictions.paralysis and not ataxia.afflictions.aeon and not ataxia.afflictions.peace and not ataxia.afflictions.transfixation and not ataxia.afflictions.webbed and not ataxia.afflictions.impaled and not ataxia.afflictions.constricted and not ataxia.afflictions.deepsleep and not ataxia.afflictions.entangled and not ataxia.afflictions.unconsciousness and not ataxia.afflictions.snared then
    -- BROKEN LIMBS THAT NO SALVE MENDS (mnemosyne/024 "Broken limbs", 2026-12-21): with both arms out no attack lands and no mineral is eaten,
    -- so RESTORE goes ahead of every rider and of the attack. `eqbal`, not `freestand`: on a broken leg we cannot stand.
    if ataxiaBoonUse and ataxiaBoonUse.limbRound then
      local okL, limb, limbCost, limbWhy = pcall(ataxiaBoonUse.limbRound)
      if okL and limb then
        local line = "queue addclearfull eqbal " .. limb.command
        send(line)
        ataxiaBasher_diagnoseNoteSent(line, "the broken limbs round")
        whyPick(limb.command, "its own round, at %s: %s", tostring(limbCost), tostring(limbWhy))
        ataxiaBoonUse.roundSent(limb)
        return
      elseif not okL then
        whySkip("broken limbs", "error: %s", tostring(limb))
      end
    end
    -- THE RIDERS GO ALONE (v4.7.553; ataxiaBasher_riderRound above): one per round, in the order
    -- card, Nicator, (the class cure), area card, Death Stare, belch, soulstorm, deepfreeze (2026-12-01), each its own
    -- queued command. The card goes before the class cure, as it ran before it when it rode that round. While the rider gate is shut (prone, an
    -- escape owns the equilibrium) none goes, and a pick waits in its own replay for the next round.
    local riderOk, riderNo = ataxiaBasher_riderGate()
    if ldeckCmd ~= "" then
      if riderOk then
        local went = ataxiaBasher_riderRound("card", ldeckCmd, "a card draw costs balance, 2.6 s ANOTHER PLAYER",
          "the legend deck's pick")
        if went then
          if ataxiaBasher_mnemLdeckSent then ataxiaBasher_mnemLdeckSent() end
          return
        end
      elseif whyLive() then
        whySkip("card", "the pick waits: %s", tostring(riderNo))
      end
    end
    if riderOk then
      local nic = ataxiaBasher_nicatorPick()
      if nic and ataxiaBasher_riderRound("nicator", nic, "a card draw costs balance, 2.6 s ANOTHER PLAYER",
        "the nicator toggle is on and the Nicator defence is down") then return end
      -- THE HORN OF THE HUNT (basher/019, 2026-12-07, the maintainer's rule of 2026-12-01): BLOW HORN AT <type>
      -- on a boss or a dangerous mob while we lead a group, off its hour. ONE direct send with balance and
      -- equilibrium up, stamped at the send (review of 2026-12-07, M3: no replay); this round's swing follows.
      if ataxiaBasher_hornPick then
        local okH, horn = pcall(ataxiaBasher_hornPick)
        if okH and horn then
          whyPick("horn", "sent once: %s (a boss or a dangerous mob, and we lead a group)", tostring(horn))
        end
      end
    end
    -- CLASS CURE AT 3 AFFLICTIONS (v4.7.484, can(x)/003). It takes the whole round, and the command
    -- stays the same on each re-queue until the game's use line ends it. The swarm decorator is
    -- not called, so a pending pull stays for the next round, which has the swing it needs.
    if ataxia_loadCureRound then
      local okCure, cureCmd, cureWhy = pcall(ataxia_loadCureRound)
      if okCure and type(cureCmd) == "string" and cureCmd ~= "" then
        local nCure = ataxia_randomCurableCount and ataxia_randomCurableCount() or 0
        local why = nCure .. " curable afflictions"
        if ataxia_loadCureMin and nCure < ataxia_loadCureMin() then why = ataxia_loadCureReason() end -- Splendour's heal
        whyPick("class cure", "%s: %s takes the round", why, cureCmd)
        send("queue addclearfull freestand stand"..sp..command..cureCmd)
        ataxiaBasher_diagnoseNoteSent("queue addclearfull freestand stand", "the class cure round")
        return
      end
      if okCure and cureWhy then whySkip("class cure", "%s", tostring(cureWhy)) end
    end
    -- THE BOON'S OWN COMMAND (mnemosyne/024, 2026-12-15): Robust Restoration's RESTORE, when the heal is more than the room takes in its
    -- equilibrium. A rider round like the others: below the class cure, which takes a sure affliction at 3 or more.
    if ataxiaBoonUse and ataxiaBoonUse.answerOpen() then
      return whyHold("%s ran: its answer comes first (0.5 s at most)", tostring(ataxiaBoonUse.answerOpen()))
    end
    if riderOk and ataxiaBoonUse then
      local okU, rule, useCost, useWhy = pcall(ataxiaBoonUse.round)
      if okU and rule and ataxiaBasher_riderRound(rule.command, rule.command, useCost, rule.boon .. ": " .. tostring(useWhy)) then
        ataxiaBoonUse.roundSent(rule)
        return
      elseif not okU then
        whySkip("boon use", "error: %s", tostring(rule))
      end
    end
    -- A SONGSTEP DANCE ON ITS WAY (basher/002, 2026-12-15): the round that sent it put `dance <name>` in the game's
    -- balance queue, and this round's `queue addclearfull` would wipe it (41 of 139 sends in the wade of
    -- 2026-12-15). No round goes until it lands or its bound passes; prone releases it (the round's stand goes).
    -- BELOW the emergency layer (the review of 2026-12-15): the card (Maran at 20%), Nicator, the horn, the class cure
    -- and the boon's heal go first, and their send drops the dance with no backoff (ataxiaBasher_bardDanceNoteSent).
    -- A round that carries a swarm pull's hit goes too, as through the DIAGNOSE wait (ataxiaBasher_diagnoseRoundHold).
    if ataxiaBasher_bardDanceWaiting then
      local SWd = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
      local okP, pull = false, nil
      if SWd and SWd.pullHitPending then okP, pull = pcall(SWd.pullHitPending) end
      local okD, dName, dAge = pcall(ataxiaBasher_bardDanceWaiting)
      if okD and dName and not (okP and pull) then
        return whyHold("the dance %s was sent %.1f s ago and has not landed: no round may wipe it", tostring(dName), tonumber(dAge) or 0)
      elseif okD and dName and whyLive() then
        whySkip("dance", "the round carries a swarm pull's hit: it goes, and the queued %s goes with it", tostring(dName))
      elseif okD and dAge and whyLive() then
        whySkip("dance", "%s", tostring(dAge))
      end
    end
    -- Each rider below is asked only while the gate is open: asking stamps its pick (Death Stare
    -- counts a try), and a pick that cannot go would spend that for nothing.
    if riderOk then
      -- THE AREA CARD RULES (genrunning/002 ataxiaBasher.ldeckRules, 2026-12-07): Maran and Matic in a room
      -- of mhun keepers. They went out as `queue add free` and this round's addclearfull deleted them;
      -- now each is a rider round, replayed until the card's line, our balance's fall or 4 s
      -- (ataxiaBasher_preCombatCardPick). AFTER the class cure (review of 2026-12-07, R1): the pick starts
      -- its 4 s hold when it is asked, like Death Stare's try, so it is asked only when it can go, and an
      -- owed cure never waits behind a card the player may not have. The Mnemosyne card and Nicator above
      -- are the player's own picks; these rules are a default of every install.
      if ataxiaBasher_preCombatCardPick then
        local okP, pc = pcall(ataxiaBasher_preCombatCardPick)
        if okP and pc and ataxiaBasher_riderRound("area card", pc, "a card draw costs balance, 2.6 s ANOTHER PLAYER",
          "the area's card rule for this room (ataxiaBasher.ldeckRules)") then return end
      end
      -- Death Stare (v4.7.306): a guaranteed kill of one non-boss denizen, once per ripple. Its own
      -- round, replayed for DEATH_STARE_HOLD s on the same target until the kill line.
      if ataxiaBasher_deathStare then
        local ok, res = pcall(ataxiaBasher_deathStare, sp)
        if ok and type(res) == "string" and res ~= "" then
          if ataxiaBasher_riderRound("death stare", res, "3.00 s eq BASE, 2.55 s OURS",
            "one non-boss denizen dies outright") then return end
        end
      end
      -- DEAD BREATH (v4.7.337): BELCH is a ROOM attack on EQUILIBRIUM; the boon makes it hit every
      -- denizen (user log: 2121 + 15372 + 18000 asphyxiation, three dead in one belch). Gated on 2+
      -- denizens, where a room attack earns its mana and the 3.40 s the swing waits for it.
      if ataxiaBasher_deadBreathBelch and not ataxiaBasher_areaHeld() then
        local okB, resB = pcall(ataxiaBasher_deadBreathBelch, sp)
        if okB and type(resB) == "string" and resB ~= "" then
          if ataxiaBasher_riderRound("belch", resB, "4.00 s eq BASE, 3.40 s OURS",
            "a room hit on every denizen here") then return end
        end
      end
      -- DEATHTEMPEST (v4.7.338): SOULSTORM profanes a denizen's soul -- a DEBUFF worth exactly one
      -- cast per mob (+10% from our necromancy, evileye and weaponmastery), tracked by target id and
      -- confirmed by the game's line. The belch does not hold it back (v4.7.343, user: "belch doesnt
      -- matter ... They are two seperate attacks"): it takes the round after the belch's.
      -- Not before the Magi kite's one cast (v4.7.860): it neither kills nor heals, and the step out waits for that cast.
      local K = ataxia.mnemosyne and ataxia.mnemosyne.magiKite
      if ataxiaBasher_deathtempestStorm and not (K and K.castReady and K.castReady()) then
        local okS, resS = pcall(ataxiaBasher_deathtempestStorm, sp)
        if okS and type(resS) == "string" and resS ~= "" then
          if ataxiaBasher_riderRound("soulstorm", resS, "eq 'greatly reduced' against a denizen, size not captured",
            "this soul is not profaned yet") then return end
        end
      end
      -- WINTER'S HEART DEEPFREEZE, the Infernal's (2026-12-01; basher/002 ataxiaBasher_deepfreezeRider).
      -- It rode in front of every Infernal swing with no cooldown of its own, so in a crowd it could
      -- hold the swing back at each recovery. Now its own round: replayed until our equilibrium falls
      -- (the landing) or 4 s pass, then held 6 s so the swing has the next recovery. Magi casts it as
      -- its round in basher/002 and is refused here.
      if ataxiaBasher_deepfreezeRider then
        local okF, resF = pcall(ataxiaBasher_deepfreezeRider, sp, class)
        if okF and type(resF) == "string" and resF ~= "" then
          if ataxiaBasher_riderRound("deepfreeze", resF, "4.00 s eq BASE, 3.40 s OURS",
            "Winter's Heart: a cold hit on every denizen here") then return end
        end
      end
    elseif whyLive() then
      whySkip("riders", "no rider round: %s", tostring(riderNo))
    end
    local hitCmd, hitName -- the pull's hit is a blow on the room (ataxiaBasher_pullHitRider)
    if not riderOk and not armsRefusing then hitCmd, hitName = ataxiaBasher_pullHitRider(sp, class) end
    -- Resistance recon: a direct send, never in the chain (CONSIDER is balanceless and would execute
    -- on every rebuild); it stands down while Death Stare is held.
    if ataxiaBasher_considerRecon then pcall(ataxiaBasher_considerRecon) end
    local classCmd
    local armsHeld, armsWhy = false, nil
    if armsRefusing and ataxiaBasher_armsThrottle then armsHeld, armsWhy = ataxiaBasher_armsThrottle() end
    if armsHeld then
      classCmd = ataxiaBasher_armsFreeRound(class, sp)
      if classCmd == "" then return whyHold("%s", armsWhy) end
      if ataxiaBasher_piecesNoteSent then ataxiaBasher_piecesNoteSent() end
      whyPick("arms out", "%s: only the free orders go", armsWhy)
    elseif hitCmd then
      classCmd = hitCmd
      if ataxiaBasher_piecesNoteSent then ataxiaBasher_piecesNoteSent() end
      whyPick(hitName, "the pull's hit, in the swing's place")
    else
      classCmd = ataxiaBasher_lycanRound(sp)
      if classCmd then
        if ataxiaBasher_piecesNoteSent then ataxiaBasher_piecesNoteSent() end
      else
        classCmd = _G[ataxiaBasher_bashingFuncs[class]]()
        if ataxiaBasher_piecesNoteBuilt then ataxiaBasher_piecesNoteBuilt() end
      end
    end
    command = command..classCmd
    -- Mnemosyne swarm tactics (mnemosyne/009): one-shot decorators ride the assembled
    -- chain (e.g. the pull appends ";<backdir>" so the swing and the step out are ONE
    -- queued line). Consumption also arms the swarmHold gate -- see S.decorate.
    -- The class's own part goes too (2026-12-01): a hit and run keeps it for its way back in.
    local swarm = ataxia.mnemosyne and ataxia.mnemosyne.swarm
    if swarm and swarm.decorate then
      local ok, decorated = pcall(swarm.decorate, command, sp, not hitCmd and classCmd or nil) -- a way back in repeats a swing, never the one kill
      if ok and type(decorated) == "string" then
        if decorated ~= command then whySkip("+swarm pull", "the swarm's pull rides the swing: %s", decorated:sub(#command + 1)) end
        command = decorated
      end
    end
    -- THE BASH ALIAS (ataxia/003, stage A, off by default): `setalias lvbash` when the round changed and
    -- `queue add free lvbash` when none waits. `queue add` deletes no queued DIAGNOSE, so the note gets
    -- the line that went out. With the flag off, or a round that cannot be an alias, the raw line as before.
    local viaAlias, aliasLine = false, nil
    if ataxiaBasher_bashRound then viaAlias, aliasLine = ataxiaBasher_bashRound(command, "the attack round") end
    if viaAlias then
      ataxiaBasher_diagnoseNoteSent(aliasLine, "the attack round")
    else
      send("queue addclearfull freestand stand"..sp..command)
      ataxiaBasher_diagnoseNoteSent("queue addclearfull freestand stand", "the attack round")
    end

  elseif ldeckCmd ~= "" and ataxiaBasher_mnemLdeckFree then
    -- Gated (webbed/entangled/aeon/...): no attack goes out, but a card draw is
    -- free and Morimbuul is what BREAKS this gate. Send it alone on the free
    -- queue -- once per pick (the helper de-dupes; `queue add free` accumulates).
    if whyLive() then whyHold("gated: %s (only the card goes, on the free queue)", attackGate()) end
    local bare = ataxiaBasher_mnemLdeckFree()
    if bare then send("queue add free "..bare) end
  elseif whyLive() then
    -- THE SILENT GATE (Stage 2 of the decision log): this round sent nothing and said nothing.
    whyHold("gated: %s", attackGate())
  end

end


-- IS THE CURRENT TARGET THIS RIPPLE'S BOSS? The Objective line names the boss ("defeat Seasone
-- the Industrious"); the mob's short description is worded differently, so match on the boss's
-- first word of 4 letters or more -- the rule the legend deck's Xylthus guard and `_fledLineNames`
-- already use. Global so more than one consumer can share it (v4.7.306). Until 2026-12-15 it took the
-- FIRST word and gave up when that was short: "the Imp Lord" and "Dr. Kortoxian" (the wade of 2026-12-15,
-- ripples 15 and 20) were never the boss, so the Bard danced no Wavedance and Death Stare could aim at them.
function ataxiaBasher_targetIsBoss()
  local M = ataxia and ataxia.mnemosyne
  local boss = M and M.run and M.run.boss
  if type(boss) ~= "string" or boss == "" then return false end
  local nm = secondTarget
  if type(nm) ~= "string" or nm == "" then return false end
  local first
  for w in boss:lower():gmatch("%a+") do
    if #w >= 4 then first = w; break end
  end
  if not first then return false end
  return nm:lower():find(first, 1, true) ~= nil
end

-- DEATH STARE (Mnemosyne boon, v4.7.306, user-directed): "CONSIDER now costs 3 seconds of
-- equilibrium and instantly kills any non-boss denizen target. This can only be used once per
-- ripple." User: "use this when there are two or more in a room to immediately CONSIDER TARGET
-- ... at least once per ripple wave."
--
-- ITS OWN ROUND (v4.7.553). It rode in front of the swing until then, on the note "3s of eq rides
-- free beside every balance swing". It does not: the swing waits for its equilibrium (2.55 s OURS)
-- in either order (ataxiaBasher_riderRound). A guaranteed kill is worth that wait, so it is the
-- round, sent alone; the swing follows on the next target. For Magi it displaces one cast, as before.
--
-- CROWD FIRST, THEN THE RIPPLE FALLBACK. At 2+ denizens it fires at once (one instant kill is
-- worth most in a crowd, and the user's rule). Alone, it holds -- but a charge that expires with
-- the ripple must not go unused, so after `ataxiaBasher.deathStareAfter` seconds into the ripple
-- (default 90) it fires on whatever non-boss target is in front of us.
--
-- ONCE PER RIPPLE, COUNTED FROM THE KILL, NOT THE SEND. The confirm line -- "<mob> freezes for a
-- moment before dying. Instantly." (trigger mnemosyne/086, captured live 2026-09-15) -- marks the
-- charge spent. A send the server ate (stupidity) therefore RETRIES after DEATH_STARE_RETRY
-- rather than forfeiting the ripple's one kill, bounded at DEATH_STARE_MAX_TRIES so a missed line
-- cannot cost an eq spend every few seconds all ripple. The replay across the 0.3s re-queue loop
-- (DEATH_STARE_HOLD) is bound to the TARGET it was sent for: if the target changes mid-hold the
-- replay stops rather than considering a second mob.
--
-- THE RIPPLE KEY IS THE MAP'S, not telemetry's. `M.run.ripple` is stamped behind the `_auto()`
-- gate and never moves with reporting off; `MAP._ripple` is stamped by `M.onRipple` first and
-- unconditionally. Never on a boss: the boon says non-boss, and a wasted consider on the boss is
-- a lost ripple. Never on a shielded target (break it first, every rider's rule).
local DEATH_STARE_HOLD = 4
local DEATH_STARE_RETRY = 8
local DEATH_STARE_MAX_TRIES = 3

function ataxiaBasher_deathStareRipple()
  local M = ataxia and ataxia.mnemosyne
  local MAP = M and M.map
  local r = MAP and MAP._ripple
  if r == nil then r = M and M.run and M.run.ripple end
  return tonumber(r) or 0
end

function ataxiaBasher_deathStare(sp)
  if not ataxiaBasher_towerBoon(mnemDeathStare) then return "" end
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return "" end
  if type(target) ~= "number" then return "" end
  if ataxiaBasher.shielded then return "" end
  if ataxiaBasher_targetIsBoss() then return "" end
  ataxiaTemp = ataxiaTemp or {}
  local nowT = (getEpoch and getEpoch()) or os.time()
  local rip = ataxiaBasher_deathStareRipple()
  if ataxiaTemp.deathStareRipple ~= rip then
    ataxiaTemp.deathStareRipple, ataxiaTemp.deathStareRippleAt = rip, nowT
    ataxiaTemp.deathStareUsed, ataxiaTemp.deathStareTries = nil, 0
    ataxiaTemp.deathStarePendingAt, ataxiaTemp.deathStarePendingTarget = nil, nil
  end
  if ataxiaTemp.deathStareUsed then return "" end
  sp = sp or ((ataxia.settings and ataxia.settings.separator) or ";")
  local cmd = "consider "..target..sp

  local pend = tonumber(ataxiaTemp.deathStarePendingAt)
  if pend then
    local since = nowT - pend
    if since < DEATH_STARE_HOLD then
      if ataxiaTemp.deathStarePendingTarget == target then return cmd end
      return "" -- target changed mid-hold: never consider a second mob on one charge
    end
    if since < DEATH_STARE_RETRY then return "" end -- waiting on the confirm line
  end
  if (tonumber(ataxiaTemp.deathStareTries) or 0) >= DEATH_STARE_MAX_TRIES then return "" end

  local M = ataxia.mnemosyne
  local n = (M and M._denizenCount and M._denizenCount()) or 0
  local elapsed = nowT - (tonumber(ataxiaTemp.deathStareRippleAt) or nowT)
  if n < 2 and elapsed < (tonumber(ataxiaBasher.deathStareAfter) or 90) then return "" end

  ataxiaTemp.deathStarePendingAt, ataxiaTemp.deathStarePendingTarget = nowT, target
  ataxiaTemp.deathStareTries = (tonumber(ataxiaTemp.deathStareTries) or 0) + 1
  return cmd
end

-- The kill line (mnemosyne/086). Self-proving -- it only prints with the boon -- so it also
-- (re)latches the flag. Spends the ripple's charge and releases the replay.
function ataxiaBasher_deathStareConfirm()
  mnemDeathStare = true
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.deathStareUsed = true
  ataxiaTemp.deathStarePendingAt, ataxiaTemp.deathStarePendingTarget = nil, nil
end

-- ---------------------------------------------------------------------------------------------
-- DENIZEN RESISTANCE DATABASE (v4.7.306, user-directed). CONSIDER prints, per denizen:
--
--   A stout footsoldier exudes an aura of overwhelming power.
--   Sentience governs this creature's actions.
--   He has 86% health remaining.
--   a stout footsoldier has a significant resistance against physical cutting damage.
--   a stout footsoldier has a significant resistance against physical blunt damage.
--
-- User: "I also didnt know consider showed what they are strong against ... We need to probably
-- make a database of this and consider any mob not in the database."
--
-- `ataxiaBasher.denizenResist[key]` = { resist = { [type] = qualifier }, weak = {...}, aura =
-- "...", seenAt = epoch }. On `ataxiaBasher` because it is KNOWLEDGE, meant to persist across
-- sessions like the target lists -- a mob's resistances do not change between logins. Keyed by
-- the short description lowercased with the leading article stripped, so the Capitalised aura
-- line, the lowercase resistance rows and gmcp's item name ("a stout footsoldier") all land on
-- one row. Trigger 771 parses the lines; nothing CONSUMES the rows yet -- a per-mob damage-type
-- router (the Blademaster infuse element, Bard flick vs punctuate) is the obvious next step, and
-- it wants a database before it wants a rule.
--
-- AUTO-CONSIDER, once per NAME, ever. `ataxiaBasher_considerRecon` sends a plain `consider
-- <target>` for a mob whose name is not in the database -- DIRECTLY, never in the addclearfull
-- chain, because CONSIDER costs nothing and a balanceless command in that chain executes on every
-- 0.3s rebuild (the shin augment lesson, v4.7.270). The row is created ON THE ATTEMPT, so a mob
-- whose consider prints nothing we parse is still never asked twice; `bash resist forget <name>`
-- re-opens one. NEVER while Death Stare is held: with that boon CONSIDER is a 3s-eq instant kill
-- that can be used once per ripple, and the kill's own output feeds the database anyway.
--
-- THE RESISTANCE ROWS ARE THE CONTENDERSGLASS'S (HELP 19.24.12: "CONSIDER will now tell you if the denizen in question has any
-- resistances"), and since Changes 467 (2026-12-18) the glass "shows the exact resistance of the denizen in question as well as several
-- common denizen behaviours". So: a qualifier may be a number ("35%"), a whole block is read
-- after its strength line (ataxiaBasher_considerBlock), a sentence we do not know is kept in `ataxiaBasher.considerSamples`
-- (`bash resist lines`), and each name whose row is older than the change is asked ONCE more (`rev`).
-- THE EXACT NUMBERS ARE A TABLE (captured 2026-12-21, OURS, 16 blocks; read since v4.7.808), after the behaviours and the health line:
--   Resistance              Value
--   -------------------------------------------------------------------------------
--   Physical cutting:         66%
--   Cold:                     66%
--   -------------------------------------------------------------------------------
-- How it prints a weakness is not seen: a negative number is stored as one.
ataxiaBasher = ataxiaBasher or {}
ataxiaBasher.denizenResist = ataxiaBasher.denizenResist or {}
local CONSIDER_REV = 5     -- raise it when the game changes what CONSIDER prints, or when we read a new line of it (5: "It can fly.", read since v4.7.824,
                           -- 2026-12-22: who was asked from 2026-12-18 to then was never asked again, and 9 of our 35 fliers were known)
local RESIST_MIN = 10      -- %: ASSUMED. Below it a resistance does not change our attack; the old rows had no number at all
local SAMPLES_MAX = 40
local BLOCK_LINES = 30     -- 8 behaviours seen, the health line, the table's 3 lines of frame and one line for each type

function ataxiaBasher_resistKey(name)
  if type(name) ~= "string" then return nil end
  local k = name:lower():gsub("^%s+", ""):gsub("%s+$", "")
  k = k:gsub("^an? ", ""):gsub("^the ", "")
  if k == "" then return nil end
  return k
end

-- In a ripple where the affix makes EVERY denizen fly (Airborne) or track us (Prey) the answer about that says nothing of the kind.
local function rippleHas(affix)
  local M = ataxia and ataxia.mnemosyne
  return ataxiaBasher.inMnemosyne and M ~= nil and M.runHasAffix ~= nil and M.runHasAffix(affix) and true or false
end
local function airborne() return rippleHas("Airborne") end
local function prey() return rippleHas("Prey") end

local function resistRow(name)
  local key = ataxiaBasher_resistKey(name)
  if not key then return nil end
  ataxiaBasher.denizenResist = ataxiaBasher.denizenResist or {}
  local row = ataxiaBasher.denizenResist[key]
  if not row then
    row = { resist = {}, weak = {} }
    ataxiaBasher.denizenResist[key] = row
  end
  row.resist, row.weak = row.resist or {}, row.weak or {}
  row.seenAt = (getEpoch and getEpoch()) or os.time()
  if not airborne() and not prey() then row.rev = CONSIDER_REV end -- there the question stays open: it is asked once more in another ripple
  return row, key
end

-- "35%" -> 35, "-20%" -> -20; a word ("significant") -> nil.
local function pctOf(qualifier)
  return type(qualifier) == "string" and tonumber(qualifier:match("^(%-?%d+%.?%d*)%%$")) or nil
end

-- One exact number: every older row of that type goes, zero is no resistance, and a negative one is a weakness.
local function storePct(row, dtype, n)
  for _, field in ipairs({ "resist", "weak" }) do
    for t in pairs(row[field]) do -- "cutting" replaces "physical cutting" too: resistLookup takes them for one type
      if t:find(dtype, 1, true) or dtype:find(t, 1, true) then row[field][t] = nil end
    end
  end
  if n > 0 then row.resist[dtype] = string.format("%g%%", n)
  elseif n < 0 then row.weak[dtype] = string.format("%g%%", -n) end
end

function ataxiaBasher_considerResist(name, qualifier, dtype)
  local row = resistRow(name)
  if not row or type(dtype) ~= "string" or dtype:find("[%d%%]") then return false end
  local n = pctOf(qualifier)
  if n then storePct(row, dtype:lower(), n) return true end
  row.resist[dtype:lower()] = (type(qualifier) == "string" and qualifier:lower()) or "significant"
  return true
end

-- Wording never seen; kept symmetrical with the resistance row so a weakness line, whatever it
-- turns out to say, has somewhere to land once its trigger is written.
function ataxiaBasher_considerWeakness(name, qualifier, dtype)
  local row = resistRow(name)
  if not row or type(dtype) ~= "string" or dtype:find("[%d%%]") then return false end
  local n = pctOf(qualifier)
  if n then storePct(row, dtype:lower(), -math.abs(n)) return true end
  row.weak[dtype:lower()] = (type(qualifier) == "string" and qualifier:lower()) or "significant"
  return true
end

function ataxiaBasher_considerAura(name, aura)
  local row = resistRow(name)
  if not row then return false end
  if type(aura) == "string" and aura ~= "" then row.aura = aura:lower() end
  return true
end

-- The damage types in a sentence, longest name first ("physical cutting" before "cutting").
local CONSIDER_TYPES = { "physical cutting", "physical blunt", "cutting", "blunt", "asphyxiation", "electricity", "electric", "psychic",
  "poison", "shadow", "magic", "fire", "cold" }

-- The text in lower case without the denizen's own name: "a weakened fire elemental" says nothing about weakness or fire.
local function withoutName(name, text)
  local low, key = text:lower(), ataxiaBasher_resistKey(name)
  if not key then return low end
  local s, e = low:find(key, 1, true)
  return s and (low:sub(1, s - 1) .. "<mob>" .. low:sub(e + 1)) or low
end

-- The one damage type in `part`; nil when it names none or more than one.
local function onlyType(part)
  local found, n = nil, 0
  for _, t in ipairs(CONSIDER_TYPES) do
    local hits
    part, hits = part:gsub(t, "#") -- plain words: no pattern characters in them
    if hits > 0 then found, n = t, n + hits end
  end
  return n == 1 and found or nil
end

-- "35% resistance against physical cutting damage and 20% against fire", or "cutting 35%, fire 20%": one type for each number, all after
-- their numbers or all before them. The wording is not captured, so ALL of it must fit or NOTHING is stored: a sentence that speaks of
-- resistance and of weakness, or a number with no type or two types, only becomes a sample. Returns how many numbers were stored.
function ataxiaBasher_considerExact(name, text)
  if type(text) ~= "string" then return 0 end
  local low = withoutName(name, text)
  local weak = (low:find("weak", 1, true) or low:find("vulnerab", 1, true)) and true or false
  local resist = low:find("resist", 1, true) and true or false
  if weak == resist then return 0 end
  local nums, parts, at = {}, {}, 1
  while true do
    local s, e, num = low:find("(%-?%d+%.?%d*)%%", at)
    if not s then break end
    parts[#parts + 1], nums[#nums + 1] = low:sub(at, s - 1), num
    at = e + 1
  end
  if #nums == 0 then return 0 end
  parts[#parts + 1] = low:sub(at)
  local anyType = function(part)
    for _, t in ipairs(CONSIDER_TYPES) do if part:find(t, 1, true) then return true end end
    return false
  end
  local before, after = anyType(parts[1]), anyType(parts[#parts])
  if before == after then return 0 end
  local types = {}
  for i = 1, #nums do
    types[i] = onlyType(parts[before and i or i + 1])
    if not types[i] then return 0 end
  end
  local add = weak and ataxiaBasher_considerWeakness or ataxiaBasher_considerResist
  for i, num in ipairs(nums) do add(name, num .. "%", types[i]) end
  return #nums
end

-- Trigger 771 reads "<mob> has a <word or number> resistance against <type> damage." itself.
local function readBy771(text)
  for _, word in ipairs({ "resistance", "weakness" }) do
    for _, prep in ipairs({ "against", "to" }) do
      local dtype = text:match("^.- has .-" .. word .. " " .. prep .. " (.+) damage%.$")
      if dtype and not dtype:find("[%d%%]") and not dtype:find(" damage", 1, true) then return true end
    end
  end
  return false
end

-- THE TWO BEHAVIOURS THAT DECIDE A STEP OUT (2026-12-21): the denizen follows who flees, and it stands in the door. Kept on the kind's
-- row as `tracks` / `blocks`; mnemosyne/009 S.chases reads `tracks` below our own record, `blocks` is only listed (`mnem swarm chases`).
-- Only ever set, never cleared: a CONSIDER without the line proves nothing (no contendersglass, or asked before Changes 467).
-- The others (v4.7.824; the maintainer, 2026-12-22: "we should account for its strengths and weaknesses and what it ca do") are shown in the
-- Room window (mnemosyne/031 P.traits). CAPTURED, OURS: kb/mechanics/denizen-behaviours.md.
-- Under the affix Airborne ("All denizens gain the ability to fly") "It can fly." says nothing of the kind: not kept (v4.7.830; the field was
-- `flies` before, and its only three marks on the maintainer's profile came from one Airborne ripple, so the old field is not read).
local CONSIDER_BEHAVIOURS = { ["^%a+ will track foes who flee%.$"] = "tracks", ["^%a+ will block those who attempt to flee%.$"] = "blocks",
  ["^%a+ can fly%.$"] = "flyer", ["^%a+ will enrage at low health%.$"] = "enrages", ["^%a+ cannot be dealt a critical strike%.$"] = "nocrit",
  ["^%a+ is hardened against critical strikes%.$"] = "hardcrit", ["^%a+ will heal its wounds in the heat of battle%.$"] = "heals" }
-- "A giant honey bee flies up to your level from below." (mnemosyne/009 S.onFlightTruth): it can fly, and it follows (under Prey that says nothing). A denizen has an article, or we asked it before
-- (a named one); a player has neither. The question stays open (`rev`): what else the kind can do is not known from this.
function ataxiaBasher_sawFlyer(name)
  if type(name) ~= "string" or airborne() then return false end
  if not (name:find("^An? ") or name:find("^The ") or ataxiaBasher_resistKnown(name)) then return false end
  if ataxiaBasher_isOwnDenizen and ataxiaBasher_isOwnDenizen(name) then return false end
  local key = ataxiaBasher_resistKey(name)
  local rev = key and ataxiaBasher.denizenResist and ataxiaBasher.denizenResist[key] and ataxiaBasher.denizenResist[key].rev
  local row = resistRow(name)
  if not row then return false end
  row.rev, row.flyer, row.tracks = rev, true, row.tracks or not prey() or nil
  return true
end

local function behaviour(name, text)
  for pattern, field in pairs(CONSIDER_BEHAVIOURS) do
    if text:find(pattern) then
      if (field == "flyer" and airborne()) or (field == "tracks" and prey()) then return true end
      local row = resistRow(name)
      if row then row[field] = true end
      return true
    end
  end
  return false
end

-- Other behaviours that the game names, with nothing of ours that uses them. Whole lines, so that no other sentence is taken for one.
local CONSIDER_KNOWN = { ["It will reset to you."] = true }

-- "Physical cutting:         66%": a row of the resistance table. The type and the number, or nil.
local function tableRow(text)
  local dtype, n = text:match("^(%a[%a ]-):%s+(%-?%d+%.?%d*)%%%s*$")
  dtype = dtype and dtype:lower()
  for _, t in ipairs(CONSIDER_TYPES) do if t == dtype then return t, n end end
  return nil
end

-- One line of a CONSIDER block of `name` that follows its strength line. Returns "known", "stored" or "sample". A percent sentence that
-- we read for ourselves is kept as a sample too: the first one is how we check the reading.
function ataxiaBasher_considerOther(name, text)
  if type(text) ~= "string" or text:match("^%s*$") then return "known" end
  if text:find("^Sentience governs") or text:find("%% health remaining%.$")
    or text:find(" exudes an aura of ", 1, true) or text:find(" has an air of ", 1, true)
    or text:find(" almost glows with nearly god-like power.", 1, true) or readBy771(text) then return "known" end
  if CONSIDER_KNOWN[text] or text:find("^Resistance%s+Value%s*$") or text:find("^%-%-%-+%s*$") then return "known" end
  if behaviour(name, text) then return "stored" end
  local dtype, pct = tableRow(text)
  if dtype then
    ataxiaBasher_considerResist(name, pct .. "%", dtype)
    return "stored", tonumber(pct) >= 0 and "resist" or "weak"
  end
  local stored = ataxiaBasher_considerExact(name, text) > 0
  ataxiaBasher.considerSamples = ataxiaBasher.considerSamples or {}
  local list = ataxiaBasher.considerSamples
  -- One sample for each sentence: the denizen's name and the numbers are not what makes it new.
  local shape = withoutName(name, text):gsub("%d+", "#")
  for _, row in ipairs(list) do if row.shape == shape then return stored and "stored" or "known" end end
  if #list < SAMPLES_MAX then list[#list + 1] = { shape = shape, text = text, mob = name, read = stored or nil } end
  return stored and "stored" or "sample"
end

local function blockEnd()
  local T = ataxiaTemp or {}
  if T.considerBlockId and killTrigger then pcall(killTrigger, T.considerBlockId) end
  T.considerBlockId, T.considerBlock = nil, nil
end

-- Read the rest of a CONSIDER block: from its strength line to the next prompt or the next strength line, BLOCK_LINES at most.
function ataxiaBasher_considerBlock(name)
  if type(name) ~= "string" or type(tempLineTrigger) ~= "function" then return false end
  ataxiaTemp = ataxiaTemp or {}
  blockEnd() -- one block at a time: the lines that follow are about the newest denizen
  local me = {}
  ataxiaTemp.considerBlock = me
  ataxiaTemp.considerBlockId = tempLineTrigger(1, BLOCK_LINES, function()
    if ataxiaTemp.considerBlock ~= me then return end
    if isPrompt and isPrompt() then blockEnd() return end
    local _, side = ataxiaBasher_considerOther(name, line)
    if side and selectString then -- the colours of trigger 771: what to route around, what to use
      selectString(line, 1); fg(side == "resist" and "indian_red" or "spring_green"); setBold(true)
      deselect(); resetFormat()
    end
  end)
  return true
end

function ataxiaBasher_resistKnown(name)
  local key = ataxiaBasher_resistKey(name)
  return (key and ataxiaBasher.denizenResist and ataxiaBasher.denizenResist[key]) and true or false
end

-- THE QUESTION CONSUMERS ASK (user: "when fighting against X denizen and we know their weakness,
-- if we can, use their weakness against them"). Substring in EITHER direction, so a caller may ask
-- in its own vocabulary: the row says "physical cutting", the Bard asks about "cutting"; the row
-- might one day say "cold" while the Blademaster asks about "ice"'s type list. Reads the CURRENT
-- target (`secondTarget`); nil/unknown mob -> false, never a guess.
local function resistLookup(field, dtype)
  if type(dtype) ~= "string" or dtype == "" then return false end
  local key = ataxiaBasher_resistKey(secondTarget)
  local row = key and ataxiaBasher.denizenResist and ataxiaBasher.denizenResist[key]
  if not row or type(row[field]) ~= "table" then return false end
  local want = dtype:lower()
  for t, q in pairs(row[field]) do
    if t == want or t:find(want, 1, true) or want:find(t, 1, true) then
      local n = pctOf(q)
      if not n or n >= RESIST_MIN then return true end -- a word counts; a number counts from RESIST_MIN
    end
  end
  return false
end
function ataxiaBasher_targetResists(dtype) return resistLookup("resist", dtype) end
function ataxiaBasher_targetWeakTo(dtype) return resistLookup("weak", dtype) end

function ataxiaBasher_considerRecon()
  if ataxiaBasher_towerBoon(mnemDeathStare) then return false end
  if type(target) ~= "number" then return false end
  local key = ataxiaBasher_resistKey(secondTarget)
  if not key then return false end
  if ataxiaBasher_resistKnown(secondTarget) and (ataxiaBasher.denizenResist[key].rev == CONSIDER_REV or airborne() or prey()) then return false end
  resistRow(secondTarget) -- the attempt is the record: once per name for each form of the output
  send("consider "..target, false)
  return true
end

-- Per-class special rage thresholds for the standard battlerage pattern
-- Classes not listed here use unique logic handled below
-- The rage is the game's record of the class's special (kb/classes/battlerage.md). Two were
-- wrong until 2026-11-13: Blue Dragon AGUE costs 14 (ABADMIN 2309; was 16) and Infernal
-- SOULSHIELD 20 (ABADMIN 2281; was 21).
ataxiaBasher_specialRageThresholds = {
  ["Blue Dragon"] = 14,
  Bard = 28,
  Runewarden = 28,
  Infernal = 20,
  Pariah = 32,
  Blademaster = 26,
  Magi = 35,
  Serpent = 28,
  Apostate = 32,
  Monk = 22,
}

-- RAGE FLOOR (v4.7.141). Some gear pays a flat damage bonus while battlerage is at or
-- above a threshold (live example: "+23% damage so long as you have 40 battlerage or
-- more"). Spending down through that line silently forfeits the bonus on EVERY attack
-- until rage rebuilds, so `ataxiaBasher.rageFloor = N` makes the rotations spend only
-- the SURPLUS: an ability costing C fires only at C + N rage.
--
-- nil/0 = off and provably behaviour-identical to the pre-floor code (the existing
-- battlerage suites run unmodified). Culling reap is deliberately NEVER floored -- an
-- execute that ends the fight outright beats a per-swing multiplier, and flooring it
-- would idle the culling cooldown. Set via `bash floor <n|off>`; persists with
-- ataxiaBasher.
-- RAGE-FUELLED (Mnemosyne boon, v4.7.179): "When slaying a denizen, your next battlerage
-- attack will cost no resource." A kill banks ONE free battlerage; the charge sits there
-- until a battlerage actually goes out, so it is a state to mirror, not a timer.
--
-- `brFreeCharge` lives on ataxiaTemp (transient, survives a SYSUPDATE reload, never
-- serialized). Armed by the Rage-Fuelled game line (mnemosyne/137); spent by
-- ataxiaBasher_brSent below, which is the moment a rotation commits to sending one.
--
-- THE GAME SAYS IT TOO (2026-12-21): the GMCP defence `freerage` is added and removed with the charge. Our flag is
-- spent at the SEND, so a stun, a missing target or a blade on cooldown lost the charge; the defence gives it back once
-- the send is over 2 s old (inside that the cast may still be landing, and a second "free" pick must not go out).
function ataxiaBasher_brFree()
  if not ataxiaTemp then return false end
  if ataxiaTemp.brFreeCharge == true then return true end
  if not (ataxia and ataxia.defences and ataxia.defences.freerage) then return false end
  return (getEpoch and getEpoch() or 0) - (tonumber(ataxiaTemp.brFreeSpentAt) or 0) > ataxiaBasher_BR_REFUND_WINDOW
end

-- INDIFFERENCE (the Apathetic ripple, or the ordinary affliction cured by bellwort/cuprum): "you will be unable to use
-- any battlerage attacks or generate any battlerage" (AFFLICTION SHOW). Only what the game says: never a guess from a
-- ripple's name, because a wrong one would also hold BULWARK when we are dying. Two sources: the GMCP affliction, and the
-- game's refusal when it hides the affliction (OURS, 2026-12-21 and 22: 25 refusals in 8 episodes with none in GMCP). The
-- refusal counts for BR_INDIFF_FOR s only; the next try is refused again, or it works.
local BR_INDIFF_FOR = 5
function ataxiaBasher_brBlocked()
  if ataxia and ataxia.afflictions and ataxia.afflictions.indifference then return true end
  local at = ataxiaTemp and tonumber(ataxiaTemp.brIndiffAt)
  local age = at and (getEpoch() - at)
  return (age and age >= 0 and age < BR_INDIFF_FOR) and true or false
end

-- The same gate for the four rotations that hold a pick. A pick still held (under 3 s, no fire line) did not fire, so
-- its cooldown was not used: give the stamp back. Only for the abilities whose fire line we read (rwConfirm, dwConfirm,
-- gdragonConfirm): any other one may have fired unseen, and its cooldown stays counted.
local BR_FIRE_READ = { bulwark = true, etch = true, onslaught = true, collide = true, curse = true, drain = true, lash = true, deaden = true,
  psidaze = true, overwhelm = true }
local function brGiveBack(pendKey, atKey, refused)
  local pend = ataxiaTemp[pendKey]
  if pend and (refused or BR_FIRE_READ[pend.verb]) and (getEpoch() - (tonumber(pend.at) or 0)) < 3 and ataxiaTemp[atKey] then
    ataxiaTemp[atKey][pend.verb] = nil
  end
  ataxiaTemp[pendKey] = nil
end
function ataxiaBasher_brHold(pendKey, atKey)
  if not ataxiaBasher_brBlocked() then return false end
  brGiveBack(pendKey, atKey)
  return true
end

-- Trigger 841: "You feel so indifferent to the rages of battle that you cannot use that ability." The refused ability never
-- ran: the pick's cooldown stamp comes back here, at the line (the next round can be past the 3 s of the hold), and so does
-- a Rage-Fuelled charge. For each ability, also one whose fire line we do not read: here the game itself says that it did not run. The Magi, the
-- Blademaster and the Bard hold no pick, and a hit and run's trip holds none for any class, so there it is the newest stamp, when it is under 3 s old. (Without it a Psion lost devastate, whirlwind
-- and barbedblade in three tries, and a Magi Dilation and Stormbolt.)
local BR_STAMPS = { -- the slots whose clock is an epoch stamp ("ready at"), and their cooldown; every other slot has its battleRage_Timers
  Magi = { small = { "magiWindlashReadyAt", 16 }, special = { "magiDilationReadyAt", 35 }, specialuse = { "magiFirefallReadyAt", 23 },
    specialafflict = { "magiStormboltReadyAt", 27 } },
  Blademaster = { specialuse = { "bmHeadstrikeReadyAt", 23 }, specialafflict = { "bmNerveslashReadyAt", 31 } },
  Monk = { specialafflict = { "monkRipplestrikeReadyAt" } }, -- its fire line sets it (trigger 023): no cooldown here
}
local function bardCycloneCd() return ataxiaBasher_brCd(tonumber(ataxiaBasher.bardCycloneCd) or 23) end
local function brUnstampNewest(held)
  local class = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  local T, best, key = ataxiaTemp, getEpoch() - 3, nil
  local function look(k, cd)
    local at = tonumber(T[k])
    if at and cd and at - cd > best then best, key = at - cd, k end
  end
  for _, s in pairs(BR_STAMPS[class] or {}) do look(s[1], s[2]) end
  if class == "Bard" then look("bardCharmAt", 0); look("bardCycloneAt", bardCycloneCd()) end
  -- A class with its own table, after a trip: it holds no pick then. Only an ability with no fire line can be the trip's own stamp.
  local own
  for _, c in pairs(not held and ataxiaBasher_brRows or {}) do
    for ability, at in pairs(type(T[c.at]) == "table" and T[c.at] or {}) do
      if not BR_FIRE_READ[ability] and (tonumber(at) or 0) > best then best, key, own = tonumber(at), ability, T[c.at] end
    end
  end
  if not key then return end
  if own then own[key] = nil return end
  T[key] = nil
  if key == "bardCharmAt" then T.bardCharmWaits = nil end
end
function ataxiaBasher_brIndifferent()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.brIndiffAt = getEpoch()
  local held = false
  for _, c in ipairs({ "rw", "dw", "psion", "gdragon" }) do
    held = held or ataxiaTemp[c .. "BrPending"] ~= nil
    brGiveBack(c .. "BrPending", c .. "BrAt", true)
  end
  brUnstampNewest(held)
  ataxiaTemp.brFreePick = nil
  ataxiaBasher_brRefused()
end

-- A FREE PICK STAYS IN THE ROUND (2026-12-21), for the rotations of assembleBattlerage, which hold no pick. The round is
-- rebuilt every 0.3 s; the charge is spent at the send, so the next rebuild could not pay and its `queue addclearfull`
-- took the free cast out, with the cooldown counted as used. So the same command is sent for up to 3 s, until it fired
-- (a fire line, or the game removes `freerage`), was refused (triggers 329, 344, 345) or the target changed. It also ends
-- when our class changed, when the second denizen it names (charm, dragonfear, korkma) is gone, and when a Bard stands
-- behind the target with the doubled back bonus: CHARM and TRILL would move us.
local function brDenizenHere(id)
  local here = ataxia.denizensHere or {}
  return here[id] ~= nil or here[tonumber(id)] ~= nil -- the List keys by number, an Add by the id as sent
end
function ataxiaBasher_brFreeHeld()
  local pick = ataxiaTemp and ataxiaTemp.brFreePick
  if not pick then return nil end
  local def = ataxia.defences and ataxia.defences.freerage
  if def then pick.seen = true end
  if getEpoch() - pick.at >= 3 or pick.target ~= target or (pick.seen and not def) or ataxiaBasher_brBlocked()
     or (pick.cmd:find("^reap ") and ataxiaBasher_areaHeld()) or pick.class ~= gmcp.Char.Status.class
     or (pick.other and not brDenizenHere(pick.other)) or (pick.cmd:find("^play ") and ataxiaBasher_bardDoubledBack()) then
    ataxiaTemp.brFreePick = nil
    return nil
  end
  return pick.cmd
end

-- The moment a rotation COMMITS to sending a battlerage: arm the ~1s global cooldown and
-- spend the free charge. Consolidated here so the two facts stay in lockstep -- they were
-- six separate assignments before, and a seventh call site that forgot the charge would
-- have leaked a free battlerage silently.
--
-- Deliberately spent on SEND, not on a confirmed fire line: several battlerage abilities
-- have no fire line at all. The two error directions are not symmetric -- believing the
-- charge is spent when it is not costs us one missed free cast (self-corrects on the next
-- kill), while believing it is still banked costs a rejected command. Both are mild; the
-- former is quieter.
-- Spend the Rage-Fuelled charge if a rotation actually produced a battlerage, and return
-- the command unchanged so this can WRAP a call rather than be threaded through every exit.
--
-- That wrapping is the point. v4.7.179 made the READ side global -- `ataxiaBasher_rageAfford`
-- short-circuits to true for all 37 call sites while a charge is banked -- but wired the
-- SPEND side only where an `ataxiaTemp.brGlobalReadyAt` assignment already existed to be
-- replaced. Seven rotations (standard, crowd-control, bard, monk, the assembleBattlerage
-- fallback, golden dragon, psion) never had one, so they read the charge and never cleared
-- it: one kill made every battlerage free FOR THE REST OF THE RUN, rage floor included.
-- Found by review, v4.7.192.
--
-- Wrapping the CONSUMPTION point rather than each `return` is deliberate -- those rotations
-- have up to six exit points apiece, and patching each is exactly how the spend got missed
-- the first time.
function ataxiaBasher_brCommit(cmd)
  if cmd and cmd ~= "" and ataxiaTemp then ataxiaBasher_brSpendCharge() end
  return cmd
end

-- Spend the banked charge, remembering WHEN, so a battlerage the game then refuses
-- ("You must wait a short time...", trigger 329) can give it back (v4.7.421). The game did
-- not spend it -- the ability never executed -- so forgetting it lost a free cast.
function ataxiaBasher_brSpendCharge()
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaBasher_brFree() then
    ataxiaTemp.brFreeSpentAt = getEpoch and getEpoch() or 0
  end
  ataxiaTemp.brFreeCharge = nil
end

-- Trigger 329: the battlerage just queued was refused by the global cooldown. If it is the
-- one that spent a free charge (within BR_REFUND_WINDOW), the charge is still banked. Not when a
-- battlerage fired since the spend: that one used the charge, and the refused one is a second copy (v4.7.859).
ataxiaBasher_BR_REFUND_WINDOW = 2
function ataxiaBasher_brRefused()
  ataxiaTemp = ataxiaTemp or {}
  local spent = tonumber(ataxiaTemp.brFreeSpentAt)
  local nowT = getEpoch and getEpoch() or 0
  if spent and nowT - spent <= ataxiaBasher_BR_REFUND_WINDOW and (tonumber(ataxiaTemp.brFiredAt) or 0) <= spent then
    ataxiaTemp.brFreeCharge = true
  end
  ataxiaTemp.brFreeSpentAt = nil
end

-- The game's ~1s GLOBAL battlerage cooldown, from `brGlobalReadyAt`: armed by brSent, by
-- the refusal line (329) and, since v4.7.421, by every CONFIRMED battlerage fire line
-- (330-333, 342). The shared paths below never read it before v4.7.421, so the round right
-- after a battlerage kill queued another one and the game refused it (live Serpent log).
function ataxiaBasher_brGlobalReady()
  local readyAt = tonumber(ataxiaTemp and ataxiaTemp.brGlobalReadyAt) or 0
  return (getEpoch and getEpoch() or 0) >= readyAt
end

-- A battlerage fire line: the global cooldown started at that moment.
function ataxiaBasher_brFired()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.brGlobalReadyAt = (getEpoch and getEpoch() or 0) + 1
  ataxiaTemp.brFreePick, ataxiaTemp.brFiredAt = nil, getEpoch and getEpoch() or 0
end

function ataxiaBasher_brSent()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.brGlobalReadyAt = (getEpoch and getEpoch() or 0) + 1
  ataxiaBasher_brSpendCharge()
end

-- RAGE FLOOR (v4.7.141). Some gear pays a flat damage bonus while battlerage is at or
-- above a threshold. `ataxiaBasher.rageFloor = N` makes the rotations spend only the
-- SURPLUS: an ability costing C fires only at C + N rage. nil/0 = off.
--
-- A banked Rage-Fuelled charge short-circuits BOTH the cost and the floor -- the ability
-- is free, so there is no surplus to preserve and nothing to afford. This one function
-- gates all 37 rotation call sites, so the boon lands on every class at once.
-- CULLING vs THE RAGE FLOOR (v4.7.229). User: "we need to keep 40 battlerage at all times in
-- order to increase our damage by 23 percent."
--
-- Culling has always been exempt from `rageFloor` -- every gate reads `rage >= 36 or brFree()`
-- directly instead of going through rageAfford. That exemption is right for GOLDEN DRAGON,
-- where the ability is `reap`: an EXECUTE, and a kill is worth more than any damage bonus on
-- swings that will never happen.
--
-- It is wrong for the artifact culling blade on a class like Bard, where it is simply a 1505
-- unblockable hit. Firing it at 36 rage drops us under a 40 floor and switches off a 23% bonus
-- on every subsequent swing until rage rebuilds -- and at ~1.8s per swing across culling's own
-- 24s cooldown that is roughly a dozen swings, which comfortably outweighs the one hit.
--
-- So the exemption becomes a SETTING rather than a rule. Default OFF preserves the existing
-- behaviour exactly (and keeps reap unfloored, which is still correct); `bash floor culling`
-- makes culling respect the floor like everything else.
function ataxiaBasher_cullAfford(rage, cost)
  if ataxiaBasher_areaHeld() then return false end -- the blade hits every denizen here
  if ataxiaBasher_brBlocked() then return false end
  cost = tonumber(cost) or 36
  if ataxiaBasher and ataxiaBasher.floorCulling then
    return ataxiaBasher_rageAfford(rage, cost)
  end
  return (tonumber(rage) or 0) >= cost or ataxiaBasher_brFree()
end

function ataxiaBasher_rageAfford(rage, cost)
  if ataxiaBasher_brBlocked() then return false end
  if ataxiaBasher_brFree() then return true end
  local floor = tonumber(ataxiaBasher and ataxiaBasher.rageFloor) or 0
  -- A floor read from a tower-only piece (gear_system/001) pays nothing outside. Berserker's Edge pins its own floor.
  if floor > 0 and ataxiaBasher.rageFloorTower and not ataxiaBasher.rageFloorSavedForBerserkersEdge
     and not ataxiaBasher.inMnemosyne then floor = 0 end
  return (tonumber(rage) or 0) >= ((tonumber(cost) or 0) + floor)
end

-- A KEPT HIT GOES IN AGAIN WITHOUT WHAT IS SPENT (v4.7.847). The hit and run carries the text of the last cycle's hit into the room (mnemosyne/009
-- S._hitRunEntry); no rotation builds that round, so nothing asked a cooldown, and the abilities it had just used went out again. OURS, the raw
-- records of 2026-12-21 to 23: "You cannot use that ability again so soon." for REAP, ONSLAUGHT, COLLIDE, BULWARK and THRASH. Such a refusal takes no
-- rage and no balance. A refused FRENZY is worse: it was the attack of that round, so we went in and out, or tumbled out, with no hit at all.
-- Each piece is asked as the class round asks it, by the clocks that the GAME'S lines set: the fire line starts them, the ready line ends them.
-- `sentAt`: when that round was built. An ability whose fire line we read and that has no landing since then did not fire: it stays.
-- An ability with no fire line that we read (all of the Magi but squeeze, all of the Psion, Headstrike, the Depthswalker's but curse, drain and lash, psiblast, the
-- Bard's charm and cyclone) gets its clock from the stamps in the third value: ataxiaBasher_hitRan sets them when the hit really went in.
-- THE AVATAR'S PIECE IS CHOSEN AGAIN, by the rule of ataxiaBasher_lycanRound: DEVOUR at LYC_SLAY % or less, else a FRENZY that is ready, else CLAW. One trip
-- has one hit, so a CLAW kept from before went in again below 15%, and in place of a ready FRENZY. Not under Haemophiliac: the count of the room
-- decides there, and we stand next door. A FRENZY that the game refuses starts its 30 s (trigger mnemosyne/166). A spent FRENZY with neither of
-- the others leaves the kept round without an attack: nil, and the way in is the old one.
-- `id`: the denizen of the trip. The basher can have another target by the time a lost entry is sent again; the trip's own is then of unknown health.
-- `guest`: Ironbeard is a guest in the room that the hit goes into (mnemosyne/009 S._hitRunHit). Next door our own flag for him is down, so the trip says
-- it. What hits the whole room makes him strike us: a rider of that kind stays out, and a swing of that kind is no hit (the way in is the old one, and
-- the round in there knows him).
-- Side-effect-free. Returns the hit, what was left out or changed (or nil) and the stamps, or nil and why.
local function lycPiece(piece, id, guest)
  id = tonumber(piece:match("%d+")) or tonumber(id) or tonumber(target)
  local hp, fangs = id == tonumber(target) and ataxiaBasher_infoHp() or nil, ataxiaBasher_towerBoon(mnemLycFangs)
  if piece:find("^devour ") and not (fangs and hp) then return piece end -- a class's own DEVOUR, or a health that we do not know
  if fangs and hp and hp <= LYC_SLAY then return "devour " .. tostring(id or "") end
  local ready = not guest and getEpoch() - (tonumber(ataxiaTemp.lycFrenzyAt) or -math.huge) >= LYC_FRENZY_CD
  if piece == "frenzy" and ready then return piece end
  if ready and ataxiaBasher_towerBoon(mnemLycFury) and mnemHaemophiliac ~= true then return "frenzy" end
  if ataxiaBasher_towerBoon(mnemLycClaws) then return "claw " .. tostring(id or "") end
  if piece:find("^claw ") then return piece end
  if piece == "frenzy" then return nil, guest and "the kept hit is FRENZY, and Ironbeard is a guest in there" or "the kept hit is FRENZY, and it is on its 30 s" end
  return nil, "the kept hit is DEVOUR, and the target is at " .. hp .. "%"
end
-- Why a piece stays out (or nil), and the stamp to set when it went in (or nil).
local function brPieceSpent(piece, class, sentAt)
  local T, nowT = ataxiaTemp or {}, getEpoch()
  local rage = tonumber(ataxia.vitals and ataxia.vitals.rage) or 0
  local low = piece:lower()
  if low:find("^reap ") then
    return T.bladeCooldown and "on its cooldown" or not ataxiaBasher_cullAfford(rage, 36) and "not affordable" or nil
  end
  if low:find("^falcon rake ") then return ataxiaBasher.falconRakeReady == false and "on its cooldown" or nil end
  if low:find("^hyena maul ") then return ataxiaBasher.hyenaMaulReady == false and "on its cooldown" or nil end
  local own = ataxiaBasher_brRows and ataxiaBasher_brRows[class]
  if own then
    for _, ab in ipairs(own.rows) do
      if low == ab.cmd or low:sub(1, #ab.cmd + 1) == ab.cmd .. " " then
        local at = tonumber(T[own.at] and T[own.at][ab.key])
        local ran = at and nowT - at < ab.cd and not (BR_FIRE_READ[ab.key] and at <= sentAt)
        return ran and "on its cooldown" or not ataxiaBasher_rageAfford(rage, ab.rage) and "not affordable" or nil,
          not BR_FIRE_READ[ab.key] and { own.at, ab.key } or nil
      end
    end
    return nil
  end
  if class == "Bard" and low:find("^play charm ") then
    local at = tonumber(T.bardCharmAt)
    return at and nowT - at < ataxiaBasher_brCd(43) and "on its cooldown" or nil, { "bardCharmAt", 0 }
  end
  if class == "Bard" and low:find((ataxiaBasher.bardCycloneCmd or "cyclone"):lower() .. " ", 1, true) == 1 then
    return nowT < (tonumber(T.bardCycloneAt) or 0) and "on its cooldown" or nil, { "bardCycloneAt", bardCycloneCd() }
  end
  local slots = ataxiaBasher.battlerage and ataxiaBasher.battlerage[class]
  local verb = low:gsub("%s*%d+.*$", "")
  for _, slot in ipairs({ "small", "large", "special", "specialafflict", "specialuse" }) do -- in this order: two slots can hold one command
    local cmd = type(slots) == "table" and slots[slot]
    if type(cmd) == "string" and cmd:lower():match("^%s*(.-)%s*$"):gsub("%s*%d+.*$", "") == verb then
      local stamp = BR_STAMPS[class] and BR_STAMPS[class][slot]
      local spent
      if stamp then spent = nowT < (tonumber(T[stamp[1]]) or 0) else spent = battleRage_Timers and battleRage_Timers[slot] end
      local cost = slot == "small" and 14 or slot == "large" and 36 or slot == "special" and ataxiaBasher_specialRageThresholds[class] or 0
      return spent and "on its cooldown" or not ataxiaBasher_rageAfford(rage, cost) and "not affordable" or nil, stamp and stamp[2] and stamp or nil
    end
  end
  return nil
end
-- The hit with these stamps went in (mnemosyne/009 S._hitRunArrived): { key, seconds } is "ready at", { table, ability } is "used at".
function ataxiaBasher_hitRan(stamps)
  ataxiaTemp = ataxiaTemp or {}
  for _, s in ipairs(stamps) do
    if type(s[2]) == "number" then
      ataxiaTemp[s[1]] = getEpoch() + s[2]
      if s[1] == "bardCharmAt" then ataxiaTemp.bardCharmWaits = nil end
    else
      ataxiaTemp[s[1]] = ataxiaTemp[s[1]] or {}
      ataxiaTemp[s[1]][s[2]] = getEpoch()
    end
  end
end

-- THE MANA OF A KEPT HIT IS ASKED WHEN IT GOES (v4.7.849): the round was made at another mana, and the way in to a corrupted priest starts at 60%.
-- BASE costs. Returns why the piece may not go, and what goes in its place.
-- Not a Monk's mind crush: 150 (1% of ours) is his whole hit, and a way in with nothing costs more. A Dragon's pieces: basher/002 ataxiaBasher_dragonKept.
local HIT_MANA = { { "^cast stormhammer ", 1200 }, { "^simultaneity", 1000 }, { "^cast deepfreeze$", 500 } }
local function noManaFor(piece, id)
  -- A Magi's strip with no shield up any more (v4.7.860). S._hitRunAim takes the last swing for a strip; with none in 120 s the erode went in each time.
  if piece:find("^cast erode at %d+$") and tonumber(id) and not ataxiaBasher.shielded then
    return "no shield up now", "staff cast horripilation at " .. id
  end
  -- A Magi's surge comes from the ashbeast: known to be away, or the surge resting after refusals (002 ataxiaBasher_magiSurgeReady), the staffcast goes.
  if piece == "elemental surge" and tonumber(id) and ataxiaBasher_magiSurgeReady and not ataxiaBasher_magiSurgeReady(2) then
    return "no surge now", "staff cast horripilation at " .. id
  end
  if piece == "belch" then
    if ataxiaBasher_belchAffordable and not ataxiaBasher_belchAffordable() then return "no mana for it" end
    return nil
  end
  for _, c in ipairs(HIT_MANA) do
    if piece:find(c[1]) then
      local may, why = true, nil
      if ataxia_manaMaySpend then may, why = ataxia_manaMaySpend(c[2]) end
      local mp = tonumber(ataxia.vitals and ataxia.vitals.mp)
      if mp and mp > 0 and mp < c[2] then may, why = false, "mana " .. mp .. ", and it costs " .. c[2] end -- the game refuses it (v4.7.860)
      if may then return nil end
      return why, c[2] == 1200 and tonumber(id) and "staff cast horripilation at " .. id or nil
    end
  end
end

-- "swing" or "rider" for a piece that hits every denizen in the room, else nil. FRENZY: lycPiece.
local ROOM_SWING = { arc = true, belch = true, ["cast deepfreeze"] = true, tyranny = true, ["summon hands of the grave"] = true, tailsweep = true, trample = true,
  simultaneity = true, ["cast hellfumes"] = true, ["cast quake"] = true, ["cast flood"] = true, ["cast gust"] = true, ["elemental surge"] = true,
  breathstorm = true, ["educe salt"] = true }
local ROOM_RIDER = { "^reap ", "^shin thunderstorm$", "^shin blizzard$", "^conjure lightwall", "^sketch sowulu", "^kai choke ",
  "^chrono distortion", "^enact upheaval$", "^psi radiate$" }
local HAND_VERBS = { purge = true, secrete = true, unwield = true, wield = true }
-- Is there more in this text than a weapon in the hand? With that alone we would go in, strike nobody and step out. Each command counts, not each piece:
-- a Shikudo combo brings its own wield (basher/002 shikudoComboNow).
local function strikes(text, sep)
  local at = 1
  while at <= #text do
    local from, to = text:find(sep, at, true)
    local verb = text:sub(at, (from or #text + 1) - 1):match("^%s*(%a+)")
    if verb and not HAND_VERBS[verb:lower()] then return true end
    at = (to or #text) + 1
  end
  return false
end
local function hitsTheRoom(low)
  if ROOM_SWING[low] or (low:find("^bisect ") and ataxiaBasher_towerBoon(mnemThunderclap))
    or (low:find("^incantation ") and ataxiaBasher_towerBoon(dragonSparkExtant))
    or (low:find("^blade flourish ") and ataxiaBasher_towerBoon(mnemDeadlyFlourish)) then return "swing" end
  if low == "badjoke" and ataxiaBasher_towerBoon(mnemToughCrowd) then return "rider" end -- without the boon it is only a shield strip
  for _, p in ipairs(ROOM_RIDER) do if low:find(p) then return "rider" end end
end

function ataxiaBasher_refreshHit(hit, sentAt, id, guest)
  if type(hit) ~= "string" then return nil, "no hit was recorded" end
  local status = gmcp and gmcp.Char and gmcp.Char.Status or {}
  local class = tostring(status.class or ""):title():gsub(" Lady", ""):gsub(" Lord", "")
  local sep = ataxia.settings.separator or ";"
  local out, left, stamps, at = {}, {}, {}, 1
  sentAt = tonumber(sentAt) or 0
  -- Blademaster: one charge for each draw, asked when the hit goes (002 ataxiaBasher_bmInfuseDue): the blade may be charged or empty by now.
  local blade = class == "Blademaster" and ataxiaBasher_bmInfuseDue ~= nil
  -- basher/002; areaKept: a knight's arc and tyranny, an Apostate's hands
  local kept = class:find("Dragon", 1, true) and ataxiaBasher_dragonKept or class == "Depthswalker" and ataxiaBasher_dwKept or ataxiaBasher_areaKept
  while at <= #hit do
    local from, to = hit:find(sep, at, true)
    local piece = hit:sub(at, (from or #hit + 1) - 1):match("^%s*(.-)%s*$")
    at = (to or #hit) + 1
    if blade and piece:find("^infuse %a+$") then
      if select(3, ataxiaBasher_bmInfuseDue()) then left[#left + 1] = piece .. " (the shin is held for phoenix)" end
      piece = ""
    elseif blade and (piece:find("^drawslash %d") or piece:find("^multislash %d")) and ataxiaBasher_bmInfuseDue(piece:find("^multi") ~= nil) then
      out[#out + 1], stamps[#stamps + 1] = "infuse " .. ataxiaBasher_bmInfuse(), { "bmInfuseSentAt", 0 }
    end
    local now, no
    if kept and piece ~= "" then now, no = kept(piece, id) end
    -- What goes, not what was kept: the swing in place of a tyranny is no hit on the guest.
    local wide = guest and hitsTheRoom((kept == ataxiaBasher_areaKept and now or piece):lower())
    if wide == "swing" then return nil, "the kept hit is " .. piece .. ", and Ironbeard is a guest in there" end
    if wide then left[#left + 1], piece, now = piece .. " (Ironbeard is a guest in there)", "", nil end
    if piece ~= "" then
      if piece:find("^transmute %d") then -- its amount belongs to the health and the mana of the moment when it was made (v4.7.849)
        left[#left + 1] = piece .. " (made for another moment)"
      elseif now then
        if no then left[#left + 1] = piece .. " (" .. no .. ")" end
        if now ~= "" then out[#out + 1] = now end
      elseif class == "Monk" and ataxiaBasher_monkKept and ataxiaBasher_monkKept(piece, id) then
        local now, no = ataxiaBasher_monkKept(piece, id)
        if no then left[#left + 1] = piece .. " (" .. no .. ")" end
        if now ~= "" then out[#out + 1] = now end
      elseif noManaFor(piece:lower(), id) then
        local no, instead = noManaFor(piece:lower(), id)
        left[#left + 1] = piece .. " (" .. no .. ")"
        out[#out + 1] = instead
      elseif piece == "frenzy" or piece:find("^claw %d") or piece:find("^devour %d") then
        local now, no = lycPiece(piece, id, guest)
        if not now then return nil, no end
        if now ~= piece then left[#left + 1] = piece .. " (now " .. now .. ")" end
        out[#out + 1] = now
      elseif piece:find("^blade flourish %d") and ataxiaBasher_bardKept then
        local now = ataxiaBasher_bardKept(piece)
        if now ~= piece then left[#left + 1] = piece .. " (now " .. now .. ")" end
        out[#out + 1] = now
      else
        local why, stamp = brPieceSpent(piece, class, sentAt)
        if why then left[#left + 1] = piece .. " (" .. why .. ")" else out[#out + 1], stamps[#stamps + 1] = piece, stamp end
      end
    end
  end
  local now = table.concat(out, sep)
  if not strikes(now, sep) then return nil, "nothing of the kept hit is ready: " .. table.concat(left, ", ") end
  return now, #left > 0 and table.concat(left, ", ") or nil, stamps
end

-- THE SWING OF A ROUND, ALONE (v4.7.849): the attack and what it needs in the hand or on the fang (`purge;secrete camus;bite 9001`). For a way in with no
-- hit of its own cycle (mnemosyne/009 S._hitRunAim), kept from a round of a plain fight. Such a round carries riders that a pull's round leaves out
-- (ataxiaBasher_classRiderHeld): a lightwall costs 4.00 s of equilibrium BASE, a rune 1.5 s of balance OURS, and the hit and the step out would wait for it
-- in the room that we left as deadly. So: from the back, the first piece that is no rider, no battlerage and no pet order. It must name the target (or be an
-- attack on the room), and it is none of the attacks for one moment of one denizen: a killing blow, a shield strip. Nil and why not else.
local RIDER_VERBS = { angel = true, badjoke = true, chrono = true, conjure = true, deathaura = true, enact = true, fury = true, kai = true, numb = true,
  psi = true, quash = true, shin = true, sketch = true, summon = true, transmute = true, wrack = true }
local PET_ORDERS = { falcon = true, hyena = true, order = true }
local ONE_DENIZEN = { bisect = true, devour = true, flay = true, raze = true, razeslash = true }
local ROOM_ATTACKS = { arc = true, frenzy = true }
-- BISECT is the ordinary swing under Thunderclap (ataxiaBasher_rwBisect), else the execute of Stormcleaver.
function ataxiaBasher_forOneDenizen(verb)
  verb = tostring(verb or ""):lower()
  return ONE_DENIZEN[verb] == true and not (verb == "bisect" and ataxiaBasher_towerBoon(mnemThunderclap))
end
function ataxiaBasher_roomAttack(piece) return ROOM_ATTACKS[tostring(piece or ""):lower()] == true end
-- Hits every denizen here too, but only with its boon and a crowd: a pull may keep it at another denizen, and it is never the last swing.
local ROOM_BOONS = { ["educe salt"] = true, ["elemental surge"] = true }
function ataxiaBasher_roomWide(piece) return ROOM_BOONS[tostring(piece or ""):lower()] == true or ataxiaBasher_roomAttack(piece) end
local function isBattlerage(low, verb, class)
  if verb == "reap" or class == "Bard" and verb == (ataxiaBasher.bardCycloneCmd or "cyclone"):lower():match("^%a+") then return true end
  local own = ataxiaBasher_brRows and ataxiaBasher_brRows[class]
  if own then
    for _, ab in ipairs(own.rows) do if low == ab.cmd or low:sub(1, #ab.cmd + 1) == ab.cmd .. " " then return true end end
  end
  local slots = ataxiaBasher.battlerage and ataxiaBasher.battlerage[class]
  local bare = low:gsub("%s*%d+.*$", "")
  for _, cmd in pairs(type(slots) == "table" and slots or {}) do
    if type(cmd) == "string" and cmd ~= "" and cmd:lower():match("^%s*(.-)%s*$"):gsub("%s*%d+.*$", "") == bare then return true end
  end
  return false
end
local function roundPieces(hit)
  local class = tostring(gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class or ""):title():gsub(" Lady", ""):gsub(" Lord", "")
  local sep, pieces, at = ataxia.settings.separator or ";", {}, 1
  while at <= #hit do
    local from, to = hit:find(sep, at, true)
    local piece = hit:sub(at, (from or #hit + 1) - 1):match("^%s*(.-)%s*$")
    at = (to or #hit) + 1
    if piece ~= "" then pieces[#pieces + 1] = piece end
  end
  return pieces, class, sep
end
-- A ROUND WITH NO BLOW (v4.7.859): these take the place of the swing and hurt nobody, or once only: TAILSWEEP and TRAMPLE with the proc of their boon
-- (30 s, 40 s; the next round of a plain fight takes it again), the summoned hands once in a room. A list, and never "the text names no target": ELEMENTAL SURGE and EDUCE SALT name none and hit
-- everybody, KAI CHOKE is the whole hit of an int Monk (the review of v4.7.859). With a piece that nobody knows the answer is no. Not here: BREATHSTORM
-- (what a second one in the same room does is not known), a Depthswalker's cash-in (002 ataxiaBasher_dwKept makes it a swing).
local NO_BLOW = { ["invoke regeneration"] = true, ["summon hands of the grave"] = true, swiftcurse = true, tailsweep = true, trample = true, tyranny = true,
  ["weave secondskin"] = true }
function ataxiaBasher_noBlow(hit)
  if type(hit) ~= "string" then return false end
  local pieces, class = roundPieces(hit)
  local none = false
  for _, piece in ipairs(pieces) do
    local low = piece:lower()
    local verb = low:match("^%a+") or ""
    if NO_BLOW[low] or low:find("^dance %a+$") then none = true
    elseif not (verb == "stand" or HAND_VERBS[verb] or RIDER_VERBS[verb] or PET_ORDERS[verb] or isBattlerage(low, verb, class)) then return false end
  end
  return none
end
function ataxiaBasher_swingOf(hit, id)
  if type(hit) ~= "string" or not tonumber(id) then return nil, "no round" end
  local pieces, class, sep = roundPieces(hit)
  local i, verb = #pieces, nil
  while i > 0 do
    local low = pieces[i]:lower()
    verb = low:match("^%a+") or ""
    if not (RIDER_VERBS[verb] or PET_ORDERS[verb] or isBattlerage(low, verb, class)) then break end
    i = i - 1
  end
  if i == 0 then return nil, "no swing in the round" end
  local swing = pieces[i]
  if ataxiaBasher_forOneDenizen(verb) then return nil, verb .. " is for one denizen" end
  if not ataxiaBasher_roomAttack(swing) and not (" " .. swing .. " "):find("%f[%w]" .. tonumber(id) .. "%f[%W]") then return nil, "the swing names no target" end
  if ataxiaBasher_bardKept then swing = ataxiaBasher_bardKept(swing) end -- a flourish does harm once in 15 s only
  local out = { swing }
  while i > 1 and HAND_VERBS[pieces[i - 1]:lower():match("^%a+") or ""] do
    i = i - 1
    table.insert(out, 1, pieces[i])
  end
  -- A Dragon's blast spends the breath, and his round ends with the summon of the next one.
  if verb == "blast" and pieces[#pieces]:lower():find("^summon ") then out[#out + 1] = pieces[#pieces] end
  return table.concat(out, sep)
end

-- BERSERKER'S EDGE (Mnemosyne boon, v4.7.296, user-directed): "Your attacks deal 1% extra damage
-- for each point of battlerage you possess, up to a maximum of 100 rage." A static per-swing bonus
-- that SCALES WITH THE RAGE WE ARE SITTING ON, capped at the same 100 the resource itself caps at
-- -- so the boon is worth the most precisely when we do the opposite of what a battlerage rotation
-- normally does, and spending any of it below the cap gives up bonus damage on every ordinary
-- swing until rage rebuilds. User: "we should keep our battlerage and not use it to maximize it."
--
-- THE MECHANISM ALREADY EXISTS. This is exactly the shape `rageFloor` (v4.7.141) was built for --
-- "some gear pays a flat bonus while battlerage is at or above a threshold" -- so Berserker's Edge
-- is not a new system, it is `rageFloor` pinned at the boon's own cap. `ataxiaBasher_rageAfford`
-- already gates all 37 rotation call sites, so setting the floor lands the hold on every class at
-- once with no per-rotation change.
--
-- BYPASSES THE USER ALIAS'S CLAMP ON PURPOSE. `bash floor <n>` caps at `MAX_FLOOR` (46) because
-- above that the priciest gated ability (54 rage) could never fire and a rotation banking for an
-- unaffordable cast would stop producing battlerage entirely -- exactly the outcome this boon
-- WANTS. That clamp is a safety rail for a human typing a number; it does not apply to an
-- automated boon whose whole point is to hold rage at the cap. Written directly to
-- `ataxiaBasher.rageFloor`, not through the alias.
--
-- THE REVERT IS DESIGNED WITH THE EFFECT (the Borrowed Power rule, v4.7.204: "a per-run boon
-- that mutates persistent state needs its revert designed before its effect"). The PRE-BOON floor
-- is saved once -- guarded so a second confirm (BOONS row after the claim, a mid-run re-latch)
-- cannot overwrite a real saved value with the boon's own 100 -- and restored on the confirmed
-- run end, mirroring `M.onRunEnd()`'s Borrowed Power branch exactly.
--
-- A MANUAL `bash floor` COMMAND ALWAYS WINS. If the user sets or clears the floor by hand while
-- the boon is held, `016_Rage_Floor.lua` drops the saved-for-boon bookkeeping -- so our own
-- revert never overwrites a choice the user made afterwards. Without that, a user typing
-- `bash floor off` mid-boon would find their floor mysteriously restored to the OLD value when
-- the run ended.
function ataxiaBasher_berserkersEdgeApply()
  if not ataxiaBasher then return end
  if not ataxiaBasher.rageFloorSavedForBerserkersEdge then
    ataxiaBasher.rageFloorPreBerserkersEdge = ataxiaBasher.rageFloor
    ataxiaBasher.rageFloorSavedForBerserkersEdge = true
  end
  ataxiaBasher.rageFloor = 100
end

function ataxiaBasher_berserkersEdgeRevert()
  if not (ataxiaBasher and ataxiaBasher.rageFloorSavedForBerserkersEdge) then return end
  ataxiaBasher.rageFloor = ataxiaBasher.rageFloorPreBerserkersEdge
  ataxiaBasher.rageFloorPreBerserkersEdge = nil
  ataxiaBasher.rageFloorSavedForBerserkersEdge = nil
end

-- INSIDIOUS (a shrine's boon of Season 3; the run tracker's text, SINGLE): "Your battlerage attacks deal 500% increased base damage." With it the attacks
-- that only hit go before the special (amnesia, charm, fear, clumsiness; the Infernal's Soulshield, which gives 90% of what it absorbs back within 10 s).
-- OURS (7 Runewarden records of 2026-12-21 to 23, hits without a critical): Onslaught 5,215 and Collide 1,606 against 3,410 of a normal hit, so six times
-- that is 9 and 3 normal hits. The culling blade keeps its place: 4,928 (154 hits), for the same 36 rage, and it strikes a second denizen.
-- A denizen of `controlMobs` keeps the control first. The rotations that own a tested order of their own are as they were: the Blademaster, Magi, Monk,
-- Psion, Depthswalker and Runewarden spend most of their rage on damage already, and the Golden Dragon banks for Deaden and Psidaze by the maintainer's order.
function ataxiaBasher_rageHitsFirst()
  if mnemInsidious ~= true or not ataxiaBasher_towerBoon(mnemInsidious) then return false end
  return not (ataxiaBasher_controlFirst and ataxiaBasher_controlFirst())
end

-- Is the big hit off its cooldown and payable at all? (Not with a rage floor above 64: then nothing waits for it.)
local function bigHitComes(cost)
  return not battleRage_Timers.large and ataxiaBasher_rageAfford(100, cost)
end

-- The order while Insidious is held, for the two shared rotations: the big hit, the small one, the special. The big one first: a free charge goes to the
-- dearest ability. The special waits while the big hit is off its cooldown: it costs less, so while the rage climbs it always came first, and the big hit
-- hardly ever (the Shaman's never). `can(slot, cost)` is the rotation's own test; without `big` this level or class has no big hit.
local function ataxiaBasher_hitsFirstOrder(brData, specialCmd, can, sp, small, big, special)
  if big and can("large", big) then return brData.large..sp end
  if brData.small and can("small", small) then return brData.small..sp end
  if big and bigHitComes(big) then
    whySkip("battlerage", "Insidious: the rage is kept for the big hit (%d rage), it does six times its damage", big)
    return ""
  end
  return specialCmd and can("special", special) and specialCmd..sp or ""
end

-- Generic battlerage handler for the standard pattern:
-- With 2+ targets: try special -> small -> large (small/large wait while special is ready but
--   unaffordable: that is banking rage for the special).
-- With <2 targets: try small -> large -> special.
--
-- NEVER IDLE (v4.7.421, user: "We should be using all battle rage abilities if others (damage)
-- are on cooldown for every class"). The single-target branch used to stop after small and
-- large, so with both on cooldown the special (Serpent obliviate, Infernal, Pariah, Apostate,
-- Blue Dragon ...) never fired against one denizen however much rage sat there. It is the
-- last resort now: damage first, then whatever is off cooldown.
local function ataxiaBasher_standardBattlerage(class, specialRage, level, sp)
  local brData = ataxiaBasher.battlerage[class]
  if not brData then return "" end
  if not ataxiaBasher_brGlobalReady() then return "" end
  local rage = ataxia.vitals.rage
  local function can(slot, cost)
    return brData[slot] and not battleRage_Timers[slot] and ataxiaBasher_rageAfford(rage, cost)
  end
  local bigOk = (tonumber(level) or 0) > 35

  local twoPlus = ataxiaBasher_validTargets() >= 2
  if ataxiaBasher_rageHitsFirst() then
    return ataxiaBasher_hitsFirstOrder(brData, brData.special, can, sp, 14, bigOk and brData.large and 36, specialRage)
  elseif twoPlus then
    if can("special", specialRage) then return brData.special..sp end
    if not battleRage_Timers.special and brData.special then return "" end
    if can("small", 14) then return brData.small..sp end
    if bigOk and can("large", 36) then return brData.large..sp end
  else
    if can("small", 14) then return brData.small..sp end
    if bigOk and can("large", 36) then return brData.large..sp end
    if can("special", specialRage) then return brData.special..sp end
  end
  return ""
end

-- Crowd-control battlerage for 3+ targets (Black Dragon dragonfear, Shaman invoke korkma).
-- Below 3 targets the special is the last resort after small and large (v4.7.421).
local function ataxiaBasher_crowdControlBattlerage(class, specialCmd, level, sp, smallRage, bigRage)
  local brData = ataxiaBasher.battlerage[class]
  if not brData then return "" end
  if not ataxiaBasher_brGlobalReady() then return "" end
  local rage = ataxia.vitals.rage
  local function can(slot, cost)
    return not battleRage_Timers[slot] and ataxiaBasher_rageAfford(rage, cost)
  end
  local bigOk = (tonumber(level) or 0) > 35

  if ataxiaBasher_rageHitsFirst() then
    return ataxiaBasher_hitsFirstOrder(brData, specialCmd, can, sp, smallRage, bigOk and brData.large and bigRage, 29)
  elseif #stormhammerTargets >= 3 then
    if can("special", 29) then return specialCmd..sp end
    if not battleRage_Timers.special then return "" end
    if brData.small and can("small", 14) then return brData.small..sp end
    if brData.large and bigOk and can("large", 36) then return brData.large..sp end
  else
    if brData.small and can("small", smallRage) then return brData.small..sp end
    if brData.large and bigOk and can("large", bigRage) then return brData.large..sp end
    if can("special", 29) then return specialCmd..sp end
  end
  return ""
end

-- Bard battlerage. Bard is excluded from the global culling-blade check below and owns culling
-- here, so it fires at our own 36-rage threshold (not bigRage, which is 54 under rageraze) and
-- doesn't hit the global "culling available but unaffordable -> no battlerage" skip. Priority:
-- culling blade (reap, off cd + >=36) > charm 2nd denizen (2+ denizens, >=32) > trill target
-- (2+ denizens, >=28, off its ~42s cd) > howlslash (>=36) > moulinet (>=14).
-- Charm has a stamp of its own (2026-12-21): a refused charm costs no rage and no free charge, so rage did not limit it,
-- and it stood in front of trill, howlslash and moulinet for the 43 s of its cooldown.
-- Global, like the other OWNED rotations (blademaster/monk/magi). It was the only one of that
-- group still file-local, which meant it could not be unit-tested at all -- and the cyclone
-- branch below is exactly the kind of conditional that wants a test.
-- SHADOW TEMPO (v4.7.241): "Increase the bonus damage when striking denizens from the back
-- position with bladedance attacks to 100%."
--
-- Bladedance already moves us around the target on its own -- "Your deadly dance carries you
-- with lethal promise to the blindspot", "carries you back around to face" -- so the BACK
-- position arrives and leaves without us choosing it. Doubling its bonus makes it worth
-- choosing: while we are behind the target, a battlerage spent moving us off it is a
-- battlerage that costs 100% of a swing.
--
-- So with the boon held AND the position live, the crowd abilities that reposition us yield to
-- plain damage. Gated on the boon -- without it the back bonus is small and the crowd
-- abilities are worth more.
-- Reads `bardtempo`, which the tempo triggers (tempo/001-004) have been maintaining all along
-- -- "back" / "front" / "side" straight off the bladedance lines. Inventing a second position
-- flag would have meant two sources of truth for one fact, and the one nobody looks at is the
-- one that goes stale.
-- Not `ataxiaBasher_bardBackBonus`: that is the SIZE of the bonus (002), a number and so always true.
-- Both had that name from v4.7.562 to v4.7.590, and the bard used neither charm nor trill.
-- Not under the Lupus claws: the Avatar's rounds make no bladedance, so `bardtempo` keeps the side of the last blade swing.
function ataxiaBasher_bardDoubledBack()
  if ataxiaBasher_towerBoon(mnemLycClaws) and not ataxiaBasher.shielded then return false end
  return ataxiaBasher_shadowTempo() and bardtempo == "back"
end

-- True when charm may be sent; it stamps the first send. For 3 s after that it stays true, because each rebuild replaces
-- the queued round. The charm line (denizen_attacks_misc_lines/011) ends that wait, the ready line (basher/011) the 43 s.
function ataxiaBasher_bardCharmReady()
  local nowT, at = getEpoch(), tonumber(ataxiaTemp.bardCharmAt)
  if at and nowT - at < ataxiaBasher_brCd(43) then return ataxiaTemp.bardCharmWaits == true and nowT - at < 3 end
  ataxiaTemp.bardCharmAt, ataxiaTemp.bardCharmWaits = nowT, true
  return true
end

function ataxiaBasher_bardBattlerage(sp)
  local rage = ataxia.vitals.rage

  -- Culling blade first, above everything else: usage toggled on, off cooldown, >=36 rage.
  if ataxiaBasher.cullingBlade and not ataxiaTemp.bladeCooldown
     and gmcp.Room.Info.area ~= "the Fathomless Expanse of the World Tree" and ataxiaBasher_cullAfford(rage, 36) then
    return "reap "..target..sp
  end

  local twoPlus = ataxiaBasher_validTargets() >= 2  -- also refreshes stormhammerTargets
  -- SHADOW TEMPO (v4.7.241): while the boon is held AND we are actually behind the target, the
  -- back-position bonus is 100% -- a doubled swing. `charm` and `trill` are the two abilities
  -- here that reposition us, so spending one now trades a doubled swing for a crowd effect.
  -- Yield to plain damage while the bonus is live; everything else about the rotation is
  -- unchanged, and without the boon this is inert.
  local backBonus = ataxiaBasher_bardDoubledBack()
  local hitsFirst = ataxiaBasher_rageHitsFirst() -- Insidious: the two hits below go first, and the crowd abilities come last
  local function crowd()
    if backBonus or not twoPlus then return end
    if ataxiaBasher_rageAfford(rage, 32) and ataxiaBasher_bardCharmReady() then
      return "play charm at "..(stormhammerTargets[2] or target)..sp
    elseif ataxiaBasher_rageAfford(rage, 28) and not battleRage_Timers.special then
      return "play trill at "..target..sp
    end
  end
  local first = not hitsFirst and crowd()
  if first then return first end

  -- CYCLONE on a mob carrying STUN or CLUMSY (user, 2026-08-04). Same shape as Runewarden's
  -- Etch and Blademaster's Headstrike: an ability that CASHES IN an affliction already on the
  -- denizen, so it outranks generic damage but yields to the crowd abilities above -- charm
  -- takes a mob out of the fight entirely, which beats a bonus on one.
  --
  -- Both afflictions come from our own kit and are already tracked per-denizen
  -- (`ataxiaBasher_BR_AFFS`: stun 4s from Daze-likes, clumsy 7s from Mind Scramble), so this
  -- reads the same denizen-state layer every other exploit uses and is PvP-inert via the
  -- numeric-id guard inside dsHasAff.
  --
  -- THREE VALUES BELOW ARE NOT CONFIRMED and are settings rather than constants, because
  -- guessing them silently is how dead config gets written:
  --   * the COMMAND. Bard battlerages in this rotation split between bare verbs (howlslash,
  --     moulinet) and `play <x> at <t>` (charm, trill); which family cyclone belongs to has
  --     not been observed. Default is the bare form.
  --   * the RAGE cost, defaulted to 25 -- the tier every other affliction-cashing battlerage
  --     in this package costs (Headstrike 25, Etch 25, Firefall 25).
  --   * the COOLDOWN, defaulted to 23s, the same tier. Tracked as a send-side TIMESTAMP
  --     because no fire line has been captured; a stale timestamp merely expires, whereas a
  --     stuck timer id would skip the ability forever.
  -- If the command is wrong the game answers with syntax help -- and highlighting/042 now
  -- makes exactly that loud, so this will announce itself rather than failing silently.
  local hasAff = ataxiaBasher_dsHasAff
    and (ataxiaBasher_dsHasAff(target, "stun") or ataxiaBasher_dsHasAff(target, "clumsy"))
  if hasAff and ataxiaBasher_rageAfford(rage, tonumber(ataxiaBasher.bardCycloneRage) or 25)
     and getEpoch() >= (ataxiaTemp.bardCycloneAt or 0) then
    ataxiaTemp.bardCycloneAt = getEpoch() + ataxiaBasher_brCd(tonumber(ataxiaBasher.bardCycloneCd) or 23)
    local cmd = ataxiaBasher.bardCycloneCmd or "cyclone"
    return cmd.." "..target..sp
  end

  if ataxiaBasher_rageAfford(rage, 36) and not battleRage_Timers.large then
    return "howlslash "..target..sp
  elseif ataxiaBasher_rageAfford(rage, 14) and not battleRage_Timers.small then
    return "moulinet "..target..sp
  end
  return hitsFirst and not bigHitComes(36) and crowd() or ""
end

-- Blademaster owns its own battlerage (like Bard), so it is EXCLUDED from the global
-- culling check in assembleBattlerage and drives culling here. Two goals: (1) actually
-- SPEND rage -- the shared standardBattlerage stranded it (culling suppressed the class
-- rotation below bigRage; small/large were gated behind special being on cooldown), and
-- (2) cash afflictions in for BONUS DAMAGE. Config (get_Battlerage, Blademaster):
--   small = leapstrike (14r/16s)   large = spinslash (36r/23s)   special = shin daze (26r/33s, stun)
--   specialuse = strike ... head (Headstrike, 25r/23s -- BONUS vs reckless/feared)   raze = shin shatter
-- Cooldowns for small/large/special come from the shared battleRage_Timers (triggers
-- 330/331/332 match the fire lines); Headstrike has no fire-line trigger so we use an
-- optimistic client-side timer. Priority (spend the highest value that's affordable and
-- off cooldown, so rage never idles):
--   1. Culling reap (AoE finisher)   2. Headstrike while target is reckless/feared (bonus)
--   3. Spinslash (big)   4. Leapstrike (filler)   5. Daze (spend surplus + stun/mitigate)
function ataxiaBasher_blademasterBattlerage(sp)
  local br = ataxiaBasher.battlerage and ataxiaBasher.battlerage["Blademaster"]
  if not br or type(target) ~= "number" then return "" end
  -- Global ~1s battlerage cooldown (after ANY BR ability): queuing another BR while it is
  -- up gets it rejected ("You must wait a short time...") and that cycle's rage goes unspent,
  -- so skip BR until it clears. TIMESTAMP -> reload-safe (a stale value just expires, never
  -- strands). Armed below on our own fire AND by the reactive "must wait" trigger (which also
  -- catches BR abilities fired outside this function, e.g. a shielded shin-shatter).
  if getEpoch() < (ataxiaTemp.brGlobalReadyAt or 0) then return "" end
  local rage = ataxia.vitals.rage or 0

  local function choose()
    local inMnem = ataxiaBasher.inMnemosyne == true
    -- Control-first denizens (v4.7.198, user: "a manifested nightmare -- use as many
    -- battlerages that slow their attacks down as possible"). This mob's own attacks ARE
    -- the threat, so every battlerage that takes its balance away outranks every battlerage
    -- that deals damage. Strictly stronger than the `inMnem` rule, which promotes only the
    -- single best hit-preventer; see ataxiaBasher_controlFirst.
    local ctrl = (ataxiaBasher_controlFirst and ataxiaBasher_controlFirst()) or false

    -- 1. Culling reap -- AoE; clearing the room is itself the best mitigation. (Owned here;
    -- Blademaster is excluded from the shared culling check.)
    if ataxiaBasher.cullingBlade and not ataxiaTemp.bladeCooldown
       and gmcp.Room.Info.area ~= "the Fathomless Expanse of the World Tree"
       and ataxiaBasher_cullAfford(rage, 36) then
      return "reap "..target..sp
    end

    -- 2. In Mnemosyne (no-flee, dangerous), HIT-PREVENTION beats damage: Daze -> Stun (mob does
    -- nothing 4s). Blademaster's only hit-prevention affliction (Amnesia/Aeon/Clumsy belong to
    -- other classes). Uses the shared `special` cooldown (tracked by trigger 332).
    if (inMnem or ctrl) and br.special and not battleRage_Timers.special and ataxiaBasher_rageAfford(rage, 26) then return br.special..sp end

    -- 2b. Control-first only: Nerveslash -> Weakness (mob deals 66% damage for 7s) ALSO beats
    -- damage here. Deliberately not folded into the `inMnem` rule above: that ordering was
    -- tuned in-game (Daze already fires at its cooldown ceiling, and starving the cheaper
    -- abilities to feed it lost damage for no mitigation), so it is left exactly as measured.
    if ctrl and br.specialafflict and ataxiaBasher_rageAfford(rage, 22)
       and getEpoch() >= (ataxiaTemp.bmNerveslashReadyAt or 0) then
      ataxiaTemp.bmNerveslashReadyAt = getEpoch() + 31
      return br.specialafflict..sp
    end

    -- 3. Damage battlerages: Headstrike (bonus damage on a reckless/feared target) then Spinslash.
    -- Timestamp cooldowns (reload-safe -- a stale timestamp just expires; a stuck timer id would
    -- skip the ability forever); Headstrike/Nerveslash have no fire-line trigger to track them.
    if br.specialuse and ataxiaBasher_rageAfford(rage, 25) and getEpoch() >= (ataxiaTemp.bmHeadstrikeReadyAt or 0)
       and ataxiaBasher_dsExploit and ataxiaBasher_dsExploit(target) == "headstrike" then
      ataxiaTemp.bmHeadstrikeReadyAt = getEpoch() + 23
      return br.specialuse..sp
    end
    if br.large and not battleRage_Timers.large and ataxiaBasher_rageAfford(rage, 36) then return br.large..sp end -- Spinslash

    -- 4. Other afflictions: Daze -> Stun when NOT in Mnemosyne (spends surplus + still mitigates),
    -- and Nerveslash -> Weakness (mob deals 66% damage for 7s). In Mnemosyne, Daze is checked at
    -- tier 2 and fires near its cooldown ceiling on its own -- no need to starve the cheaper
    -- abilities to feed it (verified in-game: Daze fires ~every 33s regardless).
    if not (inMnem or ctrl) and br.special and not battleRage_Timers.special and ataxiaBasher_rageAfford(rage, 26) then return br.special..sp end
    if br.specialafflict and ataxiaBasher_rageAfford(rage, 22) and getEpoch() >= (ataxiaTemp.bmNerveslashReadyAt or 0) then
      ataxiaTemp.bmNerveslashReadyAt = getEpoch() + 31
      return br.specialafflict..sp -- Nerveslash (Weakness)
    end

    -- 5. Small damage: Leapstrike (cheap filler -- spends whatever rage is left, so it never idles).
    if br.small and not battleRage_Timers.small and ataxiaBasher_rageAfford(rage, 14) then return br.small..sp end
    return ""
  end

  local cmd = choose()
  if cmd ~= "" then ataxiaBasher_brSent() end -- arm the ~1s global cooldown, spend any free charge
  return cmd
end

-- Monk battlerage. Kit (AB BATTLERAGE): Spinningbackfist SBP 14 (damage), Scramble MIND
-- SCRAMBLE 22 (Clumsy), Splinterkick SPK 17 (shield break), Mindblast MIND BLAST 25
-- (conditional damage), Ripplestrike RPST 25 (Inhibit), Tornadokick TNK 36 (damage).
--
-- Priority:
--  1. RIPPLESTRIKE -> Inhibit, but ONLY where healing is actually happening. Inhibit stops a
--     denizen healing, so it is dead rage against a mob that never heals -- and gold against
--     the "Sanguine Restoration" affix ("Pools of blood shall heal nearby denizens."). Also
--     fires on a denizen flagged as a healer. Skipped once the mob already has Inhibit.
--  2. Damage: TNK (large) then SBP (small filler), so rage never idles.
--  3. SCRAMBLE -> Clumsy (mob misses 33%) with surplus rage; mitigation on the no-flee climb.
--
-- MIND BLAST is deliberately NOT prioritised: its bonus wants Weakness or Sensitivity, and
-- NOTHING in Monk's own kit applies either (Scramble = Clumsy, Ripplestrike = Inhibit), so it
-- is only a flat 25-rage hit unless a boon/groupmate supplied one. SPK is never used: both
-- specs break shields free (shatter / rhk) -- see ataxiaBasher_monkBashing2.
function ataxiaBasher_monkBattlerage(sp)
  local br = ataxiaBasher.battlerage and ataxiaBasher.battlerage["Monk"]
  if not br or type(target) ~= "number" then return "" end
  local rage = ataxia.vitals.rage or 0

  -- Healing to shut down? The ripple's affix, or this specific denizen being a known healer.
  local healing = false
  local mnem = ataxia.mnemosyne
  if mnem and mnem.hasAffix and ataxiaBasher.inMnemosyne and mnem.hasAffix("Sanguine Restoration") then
    healing = true
  elseif ataxiaBasher.healerDenizens and ataxia.denizensHere then
    local name = ataxia.denizensHere[target]
    if type(name) == "string" then
      for k in pairs(ataxiaBasher.healerDenizens) do
        if name:lower():find(tostring(k):lower(), 1, true) then healing = true break end
      end
    end
  end

  -- 1. Inhibit the healing (skip if already inhibited -- dsHasAff lazily expires).
  -- The cooldown is a reload-safe TIMESTAMP stamped by trigger 023 from the REAL fire-line.
  -- It cannot use battleRage_Timers.specialafflict: nothing ever sets that (330/331/332 cover
  -- only small/large/special), so gating on it never blocks and we would re-fire Ripplestrike
  -- on every attack while healing was up, burning rage against a 27s cooldown we cannot see.
  if healing and br.specialafflict and ataxiaBasher_rageAfford(rage, 25)
     and getEpoch() >= (ataxiaTemp.monkRipplestrikeReadyAt or 0) then
    local already = ataxiaBasher_dsHasAff and ataxiaBasher_dsHasAff(target, "inhibit")
    if not already then return br.specialafflict..sp end
  end

  -- 2. Damage, biggest affordable first.
  if br.large and not battleRage_Timers.large and ataxiaBasher_rageAfford(rage, 36) then return br.large..sp end
  if br.small and not battleRage_Timers.small and ataxiaBasher_rageAfford(rage, 14) then return br.small..sp end

  -- 3. Surplus -> Clumsy (hit-prevention).
  if br.special and not battleRage_Timers.special and ataxiaBasher_rageAfford(rage, 22) then return br.special..sp end
  return ""
end

-- Magi battlerage. Kit (AB BATTLERAGE): Windlash 14 (damage), Dilation 35 (Aeon -- mob 66%
-- speed), Disintegrate 17 (DENIZEN shield break), Squeeze 36 (damage), Firefall 25 (conditional
-- -- bonus vs a clumsy/reckless target), Stormbolt 25 (Sensitivity -- +33% damage taken). Config
-- (get_Battlerage, Magi): small=windlash large=squeeze special=dilation specialafflict=stormbolt
-- specialuse=firefall raze=disintegrate.
--
-- Magi OWNS culling (excluded from the shared check, like Bard/Blademaster). Priority -- spend
-- the highest value that's affordable and off cooldown, so rage never idles:
--   1. Culling reap (>=36, AoE finisher)
--   2. In Mnemosyne: Dilation -> Aeon (mob slower -- mitigation on the no-flee climb)
--   3. Firefall on a clumsy/reckless target (bonus damage, from ANY source)
--   4. Stormbolt -> Sensitivity when not yet sensitive (sets up the burst)
--   5. Squeeze (big damage -- lands harder while the Sensitivity from 4 is up)
--   6. Dilation (surplus, outside Mnemosyne)
--   7. Windlash (cheap filler)
-- Disintegrate is NEVER fired: magiBashing casts the free `erode` shield strip when shielded,
-- so 17 rage on Disintegrate is the worse trade (the Monk shatter-over-spk rule).
--
-- Cooldowns (from AB BATTLERAGE): Windlash 16s, Dilation 35s, Squeeze 23s, Firefall 23s,
-- Stormbolt 27s. Squeeze uses the shared battleRage_Timers.large (trigger 331 tracks "vice-like
-- squeeze"). The rest have NO fire-line trigger (not in 330/332), so they use reload-safe
-- TIMESTAMPS (ataxiaTemp.magi*ReadyAt). Dilation/Stormbolt ALSO gate on their affliction
-- (Aeon via trigger 015 / Sensitivity -- no capture yet) so they skip when the aff is already up
-- from another source (a boon/groupmate). Cast syntax confirmed vs AB: all `cast X at <t>`
-- except Squeeze (`cast squeeze <t>`, no "at").
function ataxiaBasher_magiBattlerage(sp)
  local br = ataxiaBasher.battlerage and ataxiaBasher.battlerage["Magi"]
  if not br or type(target) ~= "number" then return "" end
  -- Global ~1s battlerage cooldown (as Blademaster): skip while it's up so a queued BR isn't
  -- rejected and its rage wasted. Reload-safe timestamp; armed below on our own fire.
  if getEpoch() < (ataxiaTemp.brGlobalReadyAt or 0) then return "" end
  local rage = ataxia.vitals.rage or 0
  local function has(a) return ataxiaBasher_dsHasAff and ataxiaBasher_dsHasAff(target, a) end

  local function choose()
    local inMnem = ataxiaBasher.inMnemosyne == true
    -- Control-first denizens (v4.7.198, user: "a manifested nightmare -- use as many
    -- battlerages that slow their attacks down as possible"). This mob's own attacks ARE
    -- the threat, so every battlerage that takes its balance away outranks every battlerage
    -- that deals damage. Strictly stronger than the `inMnem` rule, which promotes only the
    -- single best hit-preventer; see ataxiaBasher_controlFirst.
    local ctrl = (ataxiaBasher_controlFirst and ataxiaBasher_controlFirst()) or false

    -- 1. Culling reap (owned here; Magi is excluded from the shared culling check).
    if ataxiaBasher.cullingBlade and not ataxiaTemp.bladeCooldown
       and gmcp.Room.Info.area ~= "the Fathomless Expanse of the World Tree"
       and ataxiaBasher_cullAfford(rage, 36) then
      return "reap "..target..sp
    end

    -- 2. Mnemosyne mitigation: Dilation -> Aeon (mob attacks slower). Gate on the aff (no
    -- fire-line cooldown for special) + a short in-flight bridge until the Aeon line lands.
    if (inMnem or ctrl) and br.special and ataxiaBasher_rageAfford(rage, 35) and not has("aeon")
       and getEpoch() >= (ataxiaTemp.magiDilationReadyAt or 0) then
      ataxiaTemp.magiDilationReadyAt = getEpoch() + 35 -- Dilation cd (AB); aff-gate (015) also skips if aeon up
      return br.special..sp
    end

    -- 3. Firefall: bonus damage on a clumsy/reckless target (from ANY source -- Magi's own kit
    -- applies neither, so this only fires off a boon/groupmate). ESTIMATED cooldown.
    if br.specialuse and ataxiaBasher_rageAfford(rage, 25) and getEpoch() >= (ataxiaTemp.magiFirefallReadyAt or 0)
       and (has("clumsy") or has("recklessness")) then
      ataxiaTemp.magiFirefallReadyAt = getEpoch() + 23 -- Firefall cooldown (AB)
      return br.specialuse..sp
    end

    -- 4. Stormbolt -> Sensitivity (+33% dmg taken), when not already sensitive -- sets up Squeeze.
    -- Same aff-gate + bridge as Dilation (prevents re-casting before the Sensitivity line lands).
    if br.specialafflict and ataxiaBasher_rageAfford(rage, 25) and not has("sensitivity")
       and getEpoch() >= (ataxiaTemp.magiStormboltReadyAt or 0) then
      ataxiaTemp.magiStormboltReadyAt = getEpoch() + 27 -- Stormbolt cooldown (AB); no Sensitivity capture yet
      return br.specialafflict..sp
    end

    -- 5. Squeeze (big damage; hits harder while Sensitivity is up). Real cooldown via 331.
    if br.large and not battleRage_Timers.large and ataxiaBasher_rageAfford(rage, 36) then return br.large..sp end

    -- 6. Dilation surplus outside Mnemosyne (spend + Aeon).
    if not (inMnem or ctrl) and br.special and ataxiaBasher_rageAfford(rage, 35) and not has("aeon")
       and getEpoch() >= (ataxiaTemp.magiDilationReadyAt or 0) then
      ataxiaTemp.magiDilationReadyAt = getEpoch() + 35 -- Dilation cd (AB); aff-gate (015) also skips if aeon up
      return br.special..sp
    end

    -- 7. Windlash (cheap filler -- spends whatever rage is left). 16s cooldown, untracked (not
    -- in 330), so a timestamp -- else it re-fires a doomed cast every prompt for 16s.
    if br.small and ataxiaBasher_rageAfford(rage, 14) and getEpoch() >= (ataxiaTemp.magiWindlashReadyAt or 0) then
      ataxiaTemp.magiWindlashReadyAt = getEpoch() + 16
      return br.small..sp
    end
    return ""
  end

  local cmd = choose()
  if cmd ~= "" then ataxiaBasher_brSent() end -- arm the ~1s global cooldown, spend any free charge
  return cmd
end

-- Bloodboil is Magi's ACTIVE self-cure (Elementalism main skill: 75 mana, BASE 4.00 s equilibrium, ours
-- about 3.4 s; clears one affliction, two with major Fire+Water resonance). It is NOT a battlerage -- it
-- takes the equilibrium slot in magiBashing, same as the staff bash (see 002_Class_Bashing). Two
-- independent reasons to fire; everything read here is nil-guarded so the predicate is reload-safe:
--   HEAL -- the Hot Springs boon (ataxiaBasher_magiHotSpringsHeal, below).
--   CURE -- the class-cure rule (v4.7.484, can(x)/003): 3 afflictions that a random cure can take.
--           Until v4.7.484 it also waited for our tree tattoo to be down.
-- Skipped under haemophilia (the cast just fails) and when mana can't cover the 75.
-- The second value names the branch that fired ("heal" or "cure") and the third its reason, for the
-- ladder's decision log (basher/002); a caller that reads only the first value is unchanged.
function ataxiaBasher_magiShouldBloodboil()
  if gmcp.Char.Status.class ~= "Magi" then return false, nil, "not a Magi" end
  local affs = ataxia.afflictions or {}
  if affs.haemophilia then return false, nil, "haemophilia: the cast fails" end
  local mp = tonumber(ataxia.vitals and ataxia.vitals.mp) or 0
  if mp < 75 then return false, nil, "mana " .. mp .. " is below the 75 a bloodboil costs" end

  -- HEAL. The predicate's clock is the game's run line (trigger magi_offense_tracking/031), which comes
  -- when the queued cast RAN. So it cannot turn this branch off while the cast still waits in the
  -- queue: the round is rebuilt and re-queued with `queue addclearfull` on every prompt, and it keeps
  -- sending the same command until the cast runs. (A clock stamped when the round is BUILT would let
  -- the next round's addclearfull replace the waiting cast; that is why this branch had no clock.)
  local heal, healWhy = ataxiaBasher_magiHotSpringsHeal()
  if heal then return true, "heal", healWhy end

  -- CURE: the shared rule. It reads activeCureUsed, so a cure on cooldown no longer costs the round.
  if ataxia.afflictions and ataxia_loadCureReady and ataxia_loadCureReady() then
    return true, "cure", "the class cure: 3 or more afflictions a random cure can take"
  end

  return false, nil, "no heal (" .. tostring(healWhy) .. ") and no class cure due"
end

-- ============================================================================
-- THE HOT SPRINGS HEAL (Mnemosyne boon, 2026-11-29)
-- ============================================================================
-- Boon: "Casting bloodboil heals you for 25% of your maximum health and restore 5% of your willpower.
-- This effect has a 30 seconds cooldown before it can trigger again." (kb/raw/live/
-- hot_springs_boon_2026-11-29.txt). User: "When having this boon we should be using this in all
-- situations that we can because of how powerful that is".
--
-- ONE predicate, read by every site that casts it: the ladder (basher/002, through
-- magiShouldBloodboil), the reflection stand's hold (ataxiaBasher_assembleAttack), the kite in the air
-- and in the next room (mnemosyne/018), the swarm's recovery and funnel wait (009), and the cleared
-- room before the sweep walks on (008). The rule:
--   * the boon (magiHotSprings), a Magi, no haemophilia, 75 mana;
--   * bloodboil has its OWN cooldown: while ataxiaTemp.activeCureUsed is set (trigger curing_bals/006 on
--     the cast line, cleared by 007 "You may boil your blood once again."; 008 sets it on the refusal
--     "You have not recovered enough to boil your blood again as of yet.", CAPTURED
--     kb/raw/live/reflection_greater_elemental_2026-11-29.txt) the game would refuse it -> no;
--   * the heal's 30 s clock: from ataxiaTemp.hotSpringsHealAt when the heal line has been seen this
--     session (trigger magi_offense_tracking/033, "Warmth floods your veins, lifting the pain that plagues
--     you in body and mind.": INFERRED to be the heal line, by its position and wording, not confirmed);
--     otherwise from ataxiaTemp.bloodboilCastAt (trigger 006, the first-person cast line "You summon
--     spirits of fire to burn off that which afflicts you.", CAPTURED). Under 30 s -> no: the heal
--     cannot trigger, so 3.4 s of equilibrium buys only a cure;
--   * health under `magiHotSpringsFloor` (60) -> yes: the old rule, kept as the floor, so the heal
--     still works if neither line ever matches;
--   * health at or under `magiHotSpringsAt` (75; the heal is 25%, so none of it is wasted) -> yes ONLY
--     when the clock is proven this session (either stamp exists): without that, a pattern that never
--     matches would cast every round between 60 and 75.
-- Willpower alone never casts it: 5% willpower is not worth 3.4 s of equilibrium in a fight.
-- Settings on the saved ataxiaBasher with `or` defaults (new keys, so no migration).
-- Returns true/false and the reason. Side-effect free.
function ataxiaBasher_magiHotSpringsCfg()
  local b = ataxiaBasher or {}
  return { at = tonumber(b.magiHotSpringsAt) or 75, floor = tonumber(b.magiHotSpringsFloor) or 60 }
end

function ataxiaBasher_magiHotSpringsHeal()
  if not ataxiaBasher_towerBoon(magiHotSprings) then return false, ataxiaBasher_boonWhy(magiHotSprings, "no Hot Springs boon") end
  local cls = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  if cls ~= "Magi" then return false, "not a Magi" end
  local affs = (ataxia and ataxia.afflictions) or {}
  if affs.haemophilia then return false, "haemophilia: the cast fails" end
  local v = (ataxia and ataxia.vitals) or {}
  local mp = tonumber(v.mp) or 0
  if mp < 75 then return false, "mana " .. mp .. " is below the 75 a bloodboil costs" end
  if ataxiaTemp and ataxiaTemp.activeCureUsed then
    return false, "bloodboil is on its own cooldown: the game would refuse it"
  end
  local nowT = (getEpoch and getEpoch()) or os.time()
  local healAt = tonumber(ataxiaTemp and ataxiaTemp.hotSpringsHealAt)
  local castAt = healAt or tonumber(ataxiaTemp and ataxiaTemp.bloodboilCastAt)
  local clockSrc = healAt and "heal line" or "cast line"
  if castAt and nowT - castAt >= 0 and nowT - castAt < 30 then
    return false, string.format("the heal's 30 s clock (from the %s): %.0f s left", clockSrc, 30 - (nowT - castAt))
  end
  local c = ataxiaBasher_magiHotSpringsCfg()
  -- HIDDEN HEALTH (2026-12-04, basher/018). Reckless, v.hpp reads 100 (kb/afflictions/README.md,
  -- "Recklessness hides our health", CONFIRMED): in ripple 45 the rows skipped it with "health 100% is
  -- above 75%" (11 of them in kb/raw/logs/2026-12-04_bravado-blazing-deaths.txt). The estimate is read
  -- instead, and, because it is a guess, the heal is also due whenever we fought or burned in the last
  -- 30 s (user, 2026-11-29: "we should be using this in all situations that we can"). The clock and
  -- the cooldown above still refuse.
  local hidden = ataxia_healthHidden and ataxia_healthHidden()
  local hp = (ataxiaBasher_safeHpp and ataxiaBasher_safeHpp("health")) or tonumber(v.hpp) or 100
  if hidden then
    local T = ataxiaTemp or {}
    local lastHit = math.max(tonumber(bashStats and bashStats.lastDamageAt) or -1e9, tonumber(T.infernoLineAt) or -1e9)
    if nowT - lastHit <= 30 then
      return true, "health is hidden (" .. hidden .. "; estimate " .. tostring(hp)
        .. "%), and we fought or burned in the last 30 s: the Hot Springs heal"
    end
  end
  if hp < c.floor then return true, "health " .. hp .. "% is under " .. c.floor .. "%: the Hot Springs heal" end
  if hp <= c.at then
    if castAt then
      return true, "health " .. hp .. "% is at or under " .. c.at .. "% (no heal wasted), the heal's clock is up"
    end
    return false, "health " .. hp .. "% is at or under " .. c.at .. "%, but the heal's clock is not proven yet"
      .. " (no bloodboil cast line or heal line seen this session): only under " .. c.floor .. "%"
  end
  return false, "health " .. hp .. "% is above " .. c.at .. "%"
end

-- BLOODBOIL OUTSIDE THE ROUND: a site where our equilibrium would otherwise idle (the reflection
-- stand's hold, the kite in the air or in the next room, the swarm's recovery and funnel wait, a
-- cleared room before the sweep walks on). Sent only when balance and equilibrium are both up and
-- nothing the spell refuses binds us, so the entry runs at once ("Added ...", then "Running queued eq
-- command: CAST BLOODBOIL": the shape of the captured TOUCH SHIELD probe, kb/raw/live/
-- shield-touch-prone_2026-11-24.txt rows 22-23), and no later `queue addclearfull` round can delete
-- it. ONE queue entry in the `eq` queue: never a `;` chain (Mudlet splits it), and not `free`, whose
-- `addclear` would delete a queued `lvmove` step or fly. A send-side stamp (`bloodboilSentAt`,
-- BOIL_RESEND) stops a second send before gmcp shows the equilibrium spent: this is a direct send once
-- per look, not a re-queued round (.claude/AGENTS.md, "decides between a HOLD and a REPLAY"). `site`
-- names the caller for the decision log. Returns true and the reason, or false and why not. With no
-- boon, or the predicate false, nothing is sent and the caller goes on unchanged.
local BOIL_RESEND = 2 -- seconds: longer than a gmcp round trip, shorter than our 3.4 s equilibrium
local BOIL_BLOCKS = { "paralysis", "entangled", "webbed", "transfixation", "impaled", "bound", "stun",
  "aeon", "unconsciousness", "asleep", "sleeping" }
-- The state of ours in which the game refuses a bloodboil, or nil. can(x)/003 asks it too.
function ataxiaBasher_boilBlockedBy()
  local affs = (ataxia and ataxia.afflictions) or {}
  for _, a in ipairs(BOIL_BLOCKS) do if affs[a] then return a end end
  return nil
end
function ataxiaBasher_magiHotSpringsCast(site)
  local ok, why = ataxiaBasher_magiHotSpringsHeal()
  if not ok then return false, why end
  local gv = gmcp and gmcp.Char and gmcp.Char.Vitals
  if type(gv) ~= "table" or tostring(gv.eq) ~= "1" then return false, "off equilibrium" end
  if tostring(gv.bal) ~= "1" then return false, "off balance" end
  local held = ataxiaBasher_boilBlockedBy()
  if held then return false, held .. ": no cast" end
  -- NOTHING SPENDS THE EQUILIBRIUM WHILE AN ESCAPE WAITS (2026-11-30, the Dyissan death: a 3.12 s
  -- bloodboil took it 2.5 s before the death, with the shield and the tumble both waiting for it).
  -- Every Hot Springs site comes through here, so the one predicate (mnemosyne/009) gates all five.
  if ataxia_escapeOwnsEq then
    local okE, owns, ownWhy = pcall(ataxia_escapeOwnsEq)
    if okE and owns then return false, "the escape owns the equilibrium: " .. tostring(ownWhy) end
  end
  ataxiaTemp = ataxiaTemp or {}
  local nowT = (getEpoch and getEpoch()) or os.time()
  local sentAt = tonumber(ataxiaTemp.bloodboilSentAt)
  if sentAt and nowT - sentAt >= 0 and nowT - sentAt < BOIL_RESEND then
    return false, string.format("a bloodboil was sent %.1f s ago", nowT - sentAt)
  end
  -- The wield rule rides the same queued line (basher/002 ataxiaBasher_magiWield).
  local wieldB = ataxiaBasher_magiWield and ataxiaBasher_magiWield(ataxia.settings.separator) or ""
  send("queue addclear eq " .. wieldB .. "cast bloodboil")
  ataxiaTemp.bloodboilSentAt = nowT
  whyDecide("bloodboil", "cast", "%s: %s", tostring(site or "?"), tostring(why))
  return true, why
end

-- Was a bloodboil sent at or after `since`, and has gmcp not yet shown its equilibrium spent? For a
-- site that must wait for the cast before it moves: true while the send is under BOIL_RESEND old and
-- gmcp still shows the equilibrium up. After that the caller's own equilibrium test (S._moveAble)
-- waits for the equilibrium to come back.
function ataxiaBasher_magiBloodboilPending(since)
  local sentAt = tonumber(ataxiaTemp and ataxiaTemp.bloodboilSentAt)
  if not sentAt or sentAt < (tonumber(since) or 0) then return false end
  local nowT = (getEpoch and getEpoch()) or os.time()
  if nowT - sentAt < 0 or nowT - sentAt >= BOIL_RESEND then return false end
  local gv = gmcp and gmcp.Char and gmcp.Char.Vitals
  return type(gv) == "table" and tostring(gv.eq) == "1"
end

-- ARE WE DYING? Health falls so fast that the swarm says DYING FAST, or it is at or under the escape line (mnemosyne/009). For what saves our life and is paid
-- in rage: the Runewarden's Bulwark (basher/002) and the Infernal's Soulshield (below) then go in front of the hits and under the rage floor. The health is our
-- estimate (ataxiaBasher_safeHp): recklessness shows a full bar.
function ataxiaBasher_dyingNow()
	local S = ataxia.mnemosyne and ataxia.mnemosyne.swarm
	if not S then return false end
	if S._dyingFast and S._dyingFast() then return true end
	local hp, max = tonumber(ataxiaBasher_safeHp("health")), tonumber(ataxia.vitals.maxhp)
	return S.escapeLine ~= nil and hp ~= nil and max ~= nil and hp > 0 and max > 0 and hp * 100 / max <= (tonumber(S.escapeLine()) or 35)
end

-- SOULSHIELD WHEN HE IS DYING (q37): it "absorbs any damage you take for the next 12 seconds" and gives 9% of it back each second for 10 s (20 rage, 37 s; ABADMIN
-- 2281). It was the last choice against one denizen, and with a rage floor or a Culling Blade to save for it did not go at all. Nil: not now.
local function soulshieldNow()
	local brData = ataxiaBasher.battlerage and ataxiaBasher.battlerage.Infernal
	local cost = ataxiaBasher_specialRageThresholds.Infernal
	if not (brData and brData.special) or battleRage_Timers.special or not ataxiaBasher_brGlobalReady() or ataxiaBasher_brBlocked() then return nil end
	if not (ataxiaBasher_brFree() or (tonumber(ataxia.vitals.rage) or 0) >= cost) or not ataxiaBasher_dyingNow() then return nil end
	return brData.special
end

function ataxiaBasher_assembleBattlerage()
	local command = ""
	local class = gmcp.Char.Status.class:title():gsub(" Lady", ""):gsub(" Lord", "")
	local level = tonumber(string.match(gmcp.Char.Status.level, "%d+ "))
	local sp = ataxia.settings.separator

	local bigRage = (ataxiaBasher.rageraze and 54 or 36)
	local smallRage = (ataxiaBasher.rageraze and 34 or 16)

	-- Mob health-based rage conservation: skip rage abilities if mob is nearly dead
	-- Set ataxiaBasher.rageConserveThreshold (e.g., 15) to enable.
	-- Culling Blade (reap) is exempt since it's a finisher.
	-- Nor is the Soulshield of an Infernal who is dying.
	local saves = class == "Infernal" and soulshieldNow()
	if ataxiaBasher.rageConserveThreshold and not saves then
		-- Extra parens truncate gsub's second return (the substitution COUNT): without
		-- them tonumber(str, count) reads count as a BASE -> "base out of range" error
		-- on every prompt, killing the whole attack dispatch (live Psion failure).
		local mobhp = ataxiaBasher_infoHp() or 100
		if mobhp > 0 and mobhp <= ataxiaBasher.rageConserveThreshold then
			return ""
		end
	end

	local held = ataxiaBasher_brFreeHeld()
	if held then
		-- A second Rage-Fuelled line during the hold is the same one charge; left banked, it made a false free cast later.
		ataxiaTemp.brFreeCharge = nil
		return held
	end
	local free = ataxiaBasher_brFree()

	-- Culling Blade check (applies before class-specific logic). Bard/Blademaster/Magi/
	-- Psion/Depthswalker/Runewarden are excluded -- they own culling inside their own battlerage
	-- functions so it fires at 36 rage, not bigRage (54 under rageraze), and their whole
	-- rotation isn't suppressed below bigRage. (Depthswalker, v4.7.142: this branch WAS
	-- the DW dead-rotation -- with culling on it returned "" every round below 36/54 rage,
	-- so shadow drain and shadow lash never fired. Its fire-lines were fine; this was.) (Psion's old branch here gated Barbedblade/Whirlwind
	-- behind battleRage_Timers.special, which triggers 330-332 NEVER set for Psion --
	-- the rotation was Regrowth-only; ataxiaBasher_psionBattlerage in 002 replaces it
	-- with timer-free send-side cooldown stamps.)
	if saves then
		command = saves..sp
	elseif ataxiaBasher.cullingBlade and not ataxiaTemp.bladeCooldown
		and gmcp.Room.Info.area ~= "the Fathomless Expanse of the World Tree"
		and gmcp.Char.Status.class ~= "Bard" and gmcp.Char.Status.class ~= "Blademaster"
		and gmcp.Char.Status.class ~= "Magi" and gmcp.Char.Status.class ~= "Psion"
		and gmcp.Char.Status.class ~= "Depthswalker"
		and gmcp.Char.Status.class ~= "Runewarden" then
		-- Rage-Fuelled reaches this branch too (v4.7.193, Codex). The seven OWNED culling
		-- gates got `or ataxiaBasher_brFree()` in v4.7.179; this SHARED one -- the branch
		-- every class that does not own a rotation actually runs -- was not among them,
		-- because it compares raw rage rather than going through ataxiaBasher_rageAfford.
		-- So the majority of classes banked a free charge and then declined the single
		-- best thing to spend it on: a free AoE execute. The charge was not lost (it stays
		-- banked), it was spent on a cheaper battlerage further down this function instead.
		if ataxiaBasher_brGlobalReady() and ataxiaBasher_cullAfford(ataxia.vitals.rage, bigRage) then
			command = command.."reap "..target..sp
		end
	-- Black Dragon: dragonfear on 3rd target when 3+ mobs present
	elseif gmcp.Char.Status.class == "Black Dragon" then
		ataxiaBasher_validTargets() -- the list of this room, also for an attack by hand
		local specialCmd = " dragonfear "..(stormhammerTargets[3] or target)
		command = ataxiaBasher_crowdControlBattlerage(class, specialCmd, level, sp, smallRage, bigRage)
	-- Shaman: invoke korkma on 3rd target when 3+ mobs present
	elseif gmcp.Char.Status.class == "Shaman" then
		ataxiaBasher_validTargets()
		local specialCmd = " invoke korkma "..(stormhammerTargets[3] or target)
		command = ataxiaBasher_crowdControlBattlerage(class, specialCmd, level, sp, smallRage, bigRage)
	-- Bard: charm (2+ denizens, >=32) -> trill (2+ denizens, >=28) -> howlslash (>=36) -> moulinet (>=14)
	elseif gmcp.Char.Status.class == "Bard" then
		command = ataxiaBasher_bardBattlerage(sp)
	-- Blademaster: owns culling; spends rage by value so it never idles; cashes in a
	-- reckless/feared target with Headstrike for bonus damage (see ataxiaBasher_blademasterBattlerage)
	elseif gmcp.Char.Status.class == "Blademaster" then
		command = ataxiaBasher_blademasterBattlerage(sp)

	-- Monk owns its rotation so Ripplestrike -> Inhibit can be spent where healing is actually
	-- happening (the "Sanguine Restoration" affix / known healer denizens) instead of never --
	-- standardBattlerage only ever fires small/large/special, so rpst was dead config.
	elseif gmcp.Char.Status.class == "Monk" then
		command = ataxiaBasher_monkBattlerage(sp)

	-- Magi owns its rotation (excluded from the shared culling check): completes its kit
	-- (Stormbolt/Firefall/Disintegrate were dead config under standardBattlerage), owns culling,
	-- and runs the Stormbolt->Sensitivity->Squeeze combo. See ataxiaBasher_magiBattlerage.
	elseif gmcp.Char.Status.class == "Magi" then
		command = ataxiaBasher_magiBattlerage(sp)
	-- Standard pattern: check if class has a known specialRage threshold
	elseif ataxiaBasher_specialRageThresholds[class] then
		command = ataxiaBasher_standardBattlerage(class, ataxiaBasher_specialRageThresholds[class], level, sp)
	-- Fallback for unknown classes: just use small/large
	elseif ataxiaBasher.battlerage[class] and ataxiaBasher_brGlobalReady() then
		local br = ataxiaBasher.battlerage[class]
		if br.small and not battleRage_Timers.small and ataxiaBasher_rageAfford(ataxia.vitals.rage, smallRage) then
			command = br.small..sp
		elseif br.large and not battleRage_Timers.large and ataxiaBasher_rageAfford(ataxia.vitals.rage, bigRage) and level > 35 then
			command = br.large..sp
		elseif br.special and not battleRage_Timers.special and ataxiaBasher_rageAfford(ataxia.vitals.rage, bigRage) then
			-- the special's cost is unknown for an unlisted class; bigRage is the safe guess
			command = br.special..sp
		end
	end
	-- One wrapper covers every rotation this dispatcher reaches. Blademaster/Magi also spend
	-- via brSent internally; clearing an already-clear flag is a no-op.
	if free and command ~= "" then
		local other = command:match("(%d+)%D*$")
		if other and (other == tostring(target) or not brDenizenHere(other)) then other = nil end
		ataxiaTemp.brFreePick = { cmd = command, target = target, at = getEpoch(), other = other,
			class = gmcp.Char.Status.class, seen = ataxia.defences and ataxia.defences.freerage }
	end
	return ataxiaBasher_brCommit(command)
end
-- ---------------------------------------------------------------------------
-- STUN (v4.7.219) -- user: "there is a noticeable lag from this message to
-- actually doing something."
-- ---------------------------------------------------------------------------
-- Two things were costing us time on every stun, and neither was the dispatch itself
-- (723 already calls ataxiaBasher_attack() straight off the line).
--
-- 1. THE THROTTLE OUTLIVED THE STUN. ataxiaBasher_atk is the 0.3s re-queue cooldown, and it
--    is set by the LAST dispatch before the stun latched -- then a tempTimer that has been
--    running the whole time clears it. Meanwhile `affed("stun")` blocked every tryAttack, so
--    the flag went stale mid-stun and could still be set when the stun lifted. 723's direct
--    call is not gated by it, but the follow-up prompt dispatch IS -- so a refused or wiped
--    round waited out a fresh 0.3s window before anything retried. Clear it on the way out.
--
-- 2. THE FLAG HAD NO FAILSAFE. `ataxia.afflictions.stun` is set by 722 -- and two of its
--    three patterns are Vertani-specific, so in practice the setter is the REFUSAL line
--    ("You are too stunned to be able to do anything"), which arrives only because we tried
--    to act. Exactly ONE line clears it, with no timeout behind it. If that line is ever
--    missed -- a different stun source with different wording, a split line, a lost packet --
--    the flag latches TRUE and tryAttack's affliction gate blocks the basher indefinitely,
--    until the next stun cycle happens to print the clear line. That is not lag, it is a
--    stall, and it looks exactly like lag from the chair.
--
--    Achaea stun is bounded at a few seconds, so a self-expiring flag is strictly safer than
--    a latched one: the worst case becomes STUN_FAILSAFE seconds instead of forever. The
--    failsafe dispatches too -- if the clear line never came, nothing else is going to.
--
-- What this does NOT do is pre-queue during the stun. That would need a command sitting on
-- the server so it fires with no round-trip, and the evidence says the server does not hold
-- it: the refusal line exists, and is gagged (011_GAG2), which means queued commands are
-- attempted and burned mid-stun. Re-queuing through the stun to beat that would re-run the
-- whole round assembly each time, spending battlerage charges, deck picks and cooldown
-- stamps on rounds that get refused -- the exact class of bug ataxiaBasher_brCommit exists
-- to prevent. Not worth it without confirming the server's behaviour first.
ataxiaBasher_STUN_FAILSAFE = 5

function ataxiaBasher_stunStart()
  ataxia.afflictions.stun = true
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.stunAt = (getEpoch and getEpoch()) or 0
  if ataxiaBasher_stunT then pcall(killTimer, ataxiaBasher_stunT) end
  -- Timer ID on a script-local, never on ataxiaTemp: a serialized id is meaningless after a
  -- reload and killTimer on it would either no-op or kill an unrelated timer.
  ataxiaBasher_stunT = tempTimer(tonumber(ataxiaBasher_STUN_FAILSAFE) or 5, function()
    ataxiaBasher_stunT = nil
    if not ataxia.afflictions.stun then return end -- the real clear line beat us to it
    ataxiaEcho("Stun flag expired without the clear line -- resuming.")
    ataxiaBasher_stunEnd()
  end)
end

function ataxiaBasher_stunEnd()
  ataxia.afflictions.stun = nil
  if ataxiaTemp then ataxiaTemp.stunAt = nil end
  if ataxiaBasher_stunT then pcall(killTimer, ataxiaBasher_stunT); ataxiaBasher_stunT = nil end
  -- Drop the stale re-queue cooldown and the timer that would have cleared it later, so the
  -- next prompt dispatch is free immediately rather than serving out a window that was armed
  -- before the stun even started.
  if ataxiaBasher_atkTimer then pcall(killTimer, ataxiaBasher_atkTimer); ataxiaBasher_atkTimer = nil end
  ataxiaBasher_atk = false
  if ataxiaBasher and ataxiaBasher.enabled then ataxiaBasher_attack() end
end
