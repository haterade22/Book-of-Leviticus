# Defense systems and the Self Limb Counter (SLC): the reference that was in CLAUDE.md

> Moved verbatim from `CLAUDE.md` on 2026-11-13 (`docs/adrs/002-knowledge-delivery-tiers.md`). Until then every session loaded this text. It is not yet reconciled with the other documents of this subject: where they disagree, check the code or the game source, then correct the wrong one.

## Defense Systems

### Core Defense Files
```
src_new/scripts/levi_ataxia/levi/ataxia/deffing/001_Defence_API.lua        # Main defense tracking API
src_new/scripts/levi_ataxia/levi/ataxia/deffing/003_Defence_Reporting.lua  # Defense status display
src_new/scripts/levi_ataxia/levi/ataxia/deffing/004_Defence_Sorting_-_Cleaner.lua  # Defense priority management
src_new/scripts/levi_ataxia/levi/ataxia/deffing/007_Sense_Keepers.lua      # Monk/BM DEAF + BLIND keepers; MINDSEYE (any class)
src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/036_Group_Danger.lua  # PvP: who is on us, EPITOMISE by itself, the 50% warning
```

**MINDSEYE KEEPER (v4.7.378, user: "touch mindseye, thralls tend to strip defences").** Blind, the room hides its occupants ("A mysterious entity abides") and the explorer's look-ahead sees nothing. A third `ataxia_SENSE_KEEPERS` entry: any class (`anyClass`), only while `ataxia.defences.blindness` is up (`when`), not under Rimewrought, `touch mindseye` with a 4s `hold` (not the trance hold). Off with `ataxia.settings.senseKeep.mindseye = false`. **In a fight the touch is the basher's round (v4.7.576, `ataxia_mindseyeRound`, asked by `attackRound` in basher/001):** it costs equilibrium (2.34 s OURS, BASE 3.00), so the plain send waited in the game's queue and the next `addclearfull` deleted it. The round is `touch mindseye` + `ql`; the attacks are held for at most 5 s, and a touch that does not work is tried again after 15 s.

**MONK/BLADEMASTER SENSE KEEPERS -- THE POINT IS HERB BALANCE (v4.7.315/316).** DEAF and BLIND are
defences we WANT UP, and they are TIMED -- they lapse on their own, and a mob or a venom can strip
them. Two different wastes of the EATING balance are possible and they need different answers.
**(1) SSC eating a herb to CURE them off** (to *undeafen* us) is prevented by the AFFLICTION
priority **26**, which means ignored -- `curing priority deafness 26` / `curing priority blindness
26`. Already set for EVERY class at `ataxia/001_Default_Curing_Prios.lua:505-507`, and correct
there: the whole tree treats these two as kept defences (`004_Aff_gains_losses.lua` ignore lists,
`mnemosyne/009` `AFF_IGNORE`), so **do not make that per-class**. **(2) SSC eating a herb to put the
defence back UP** after it is stripped is what the SKILL keeper prevents -- the trance costs no herb
balance, so raising it ourselves is free where the curative is not. **The keeper IS the herb
saving**; it only had to be made to behave. (An earlier draft of this note claimed the herb saving
had not been delivered and recommended excluding the two names from `systemDefup` -- that was wrong,
and is retracted. The `curing priority defence` axis is a separate lever that is not what these two
run on.) Note for anyone auditing the priority write path: a `curing priority defence ...` command
is NOT filtered by `ataxia_sendCuringPriority`'s classifier (the pattern needs a trailing number, so
both the `25` and `reset` forms slip through) and lands in whichever curingset is ACTIVE, and
`isDefenceForCurrentClass` is a NO-OP for these two because it returns true for anything in
`curatives`.

**AND THE MECHANICAL BUG BEHIND IT -- A GUARD FED BY THE GAME'S REPLY CANNOT HOLD OFF THE SENDS THAT
PRECEDE IT (v4.7.315).** AB Deaf (Kaido 875) is `DEAF`, self, "enter a short TRANCE" -- it resolves
over TIME and spends no balance or equilibrium we track, so nothing about sending it makes the next
send wait. The keeper lived in `318_Prompt_Trigger.lua` guarded only by `incomingdeafness`, a global
set when the game's ATTEMPT ECHO printed -- which cannot close until our command has made the round
trip, so every prompt inside that window re-sent: **six DEAF for one trance in 0.15s**. The hold is
now stamped at SEND time, the only moment we know something is in flight (the `shin augment` lesson,
v4.7.270). `deffing/007` owns the class gate, the GMCP check and the hold; the trigger just calls
`ataxia_senseKeepTick()`, because **a guard inside a trigger is a guard the test suite cannot see**.
Three further rules came out of the same three lines. **A missing stamp reads READY** (v4.7.192):
`incomingdeafness` was never initialised and `nil == false` is FALSE, so a fresh session raised
nothing until the first *manual* DEAF. **GMCP owns whether a defence is up; we only own whether one
is in flight** -- the old triggers wrote `ataxia.defences.<sense> = true` from the ATTEMPT line, and
an interrupted trance would leave us believing in a defence GMCP never confirmed and so will never
Remove, i.e. a keeper silently off for the session (v4.7.280); that write is gone, and the hold is a
timestamp against a window rather than a flag awaiting a confirmation, so it cannot livelock
(v4.7.167). **The attempt echo still stamps** (762/763), because it proves an attempt is in flight
whoever started it -- without it a manually typed DEAF draws a duplicate from the keeper. And the
blind half of that block had **never executed**: it read `incommingblindness` (two m's, assigned
nowhere) against 762's `incomingblindness`, and read `ataxia.afflictions.blindness` where 762 writes
`ataxia.defences.blindness` -- two names wrong and one table wrong. Fixed and enabled at the user's
direction, treating the repaired branch as new code (the v4.7.314 Kai Choke rule). **That repair
carries an UNVERIFIED PvE risk worth naming:** `ataxia.denizensHere` is fed from GMCP `Char.Items`
for the room -- what the character PERCEIVES -- and v4.7.125 already records that "airborne gmcp
`Char.Items` reflects the SKY so `denizensHere` is empty". If blindness does the same on the
ground, `_roomHasDenizens` reads clear, the explorer walks out of occupied rooms and targeting
finds nothing, silently. Hence the per-sense opt-out (`ataxia.settings.senseKeep.blindness =
false`, default ON) added in v4.7.316. **Both landed lines are now captured (v4.7.317)** -- `772_Blind_Landed`
("You open your eyes once more, and the world about you is darkness.") and `773_Deaf_Landed`
("The world about you falls silent as the deafness trance sinks upon you."), which also CONFIRMS
`blind` as a real command. A live blind capture brackets the trance at **3.2-5.9s** (the landed
line sits between two prompts), condemning the inherited 6s hold that sat right on that boundary;
it is **10s** now. Raising it used to trade against masking an opponent STRIPPING deafness
(stridulation, prefarar) -- **that trade is gone**: `ataxia_senseLanded` collapses the hold to a
1.5s grace the moment the game says the trance resolved, so a strip is answered in ~1.5s rather
than ~10s. A grace, not a clear, because GMCP's Add can lag the landed line. The landed line never
writes `ataxia.defences`: it proves the ACTION finished, GMCP still owns the STATE. **Both REFUSAL lines are captured too** (v4.7.317, `774`/`775`: "You are already deaf." /
"You are already blind."), so all six lines -- attempt, landed and refusal per sense -- are live and
none is inferred. A refusal is a free state probe (the Fury / shin-augment rule): it proves no
trance started AND that the defence is up. It takes the FULL hold rather than the landed grace,
since a refusal means our picture is already wrong. **It still does not write `ataxia.defences`** --
the one place that rule is genuinely tempting, and the reason is that a GMCP which disagrees here is
a GMCP not tracking the defence, which will therefore never Remove it: the write would be a belief
nothing can clear, i.e. the v4.7.280 livelock from the opposite direction. It warns once per session
and lets the hold re-probe.

### Group danger: who is on us, EPITOMISE, the warning (v4.7.559)

`src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/036_Group_Danger.lua`, namespace `ataxiaDanger`, every class, PvP only
(it does nothing while the basher is on). State: `ataxiaTemp.danger`.

- **A hit** is a row that names an attacker and us: each class row (`classDetect.noteHit` calls `ataxiaDanger.hit`), and the
  rows of trigger `determine_class/032_Someone_Hit_Us`, which prove no class (an impale, a limb damage row, thorns, a knight's blow on no named limb, an attack
  that EPITOMISE avoided). An ally's blow is no hit (`ataxia_isFriend`; a Knight's ARC hits the whole room). A room change forgets the hits. **A new enemy attack row goes into the class trigger, or into 032
  when it proves no class.** A row that nothing reads is an attacker that nothing counts.
- **A knight's blow that proves no class (2026-12-21, `class_detect/001` `classDetect.blowOnly`, `refreshKnight`).** Until then no class trigger read a
  slash or a swing on a named limb, nor the shield to the throat, the temple and the ribs: in the Arcturus duel of 2026-12-16 the set stayed
  `normal` from 09:03:57 to 09:05:01 while he struck on (OURS). These rows are in 011 and 029 now, and name a class only when the player database
  says he is a knight (Runewarden, Infernal, Paladin, Unnamable): another class can have a like row, and a class from a game line outranks the
  API's answer for a day. A blow on no named limb (032) of the knight we already track starts his 30 s again with the class we have and
  stores nothing; anybody else's only counts as a hit. The five old patterns of 011 and three old ones of 029 still call an unknown name a
  Runewarden. Tests: `test_knight_lines_2026_12_21.lua` (the real rows of both logs).
- **EPITOMISE by itself:** 2 attackers in 3 s, health 80% or less, ready, and nothing that refuses it (paralysis, impaled,
  entangled, webbed, transfixed, stunned, asleep, aeon). `autoepi on|off` (`ataxia.settings.autoEpitomise`, nil = on).
  A send with no "You stand tall" row is tried again after 3 s. After three of them it rests a minute and says so.
- **`ep`** sends `epitomise` alone. Blocked by one of those afflictions, it waits up to 4 s for the end of it.
- **The warning:** 2 attackers and 50% or less. A box with the way out (`sd`, the wings, or IMPALED - WRITHE) once per 4 s,
  and one party line per 20 s with the names. We do not leave by ourselves: to leave costs the group a player. The player
  decides. **50% is late** (corrected 2026-12-18; this line said "14 s before the end"): in the death of 2026-12-02 the
  prompt 14 s before the end said "Wounded", which is over 50% (`kb/raw/help/4.11.1_the-prompt.txt`). "Maimed" (50% or less)
  came at 11:04:33.303, 0.65 s before the end (OURS, `kb/raw/logs/ours/2026-12-02_105932_Aegoth.log`). So the LEAVE box
  below comes at 75% with two on us, and this box keeps quiet while that one stands.
- **The same count decides "a group fight"** for paralysis first (`.claude/projects/curing/README.md`, the one slot).
- The game facts of EPITOMISE: `kb/defences/epitomise.md`. Tests: `src_new/tests/test_group_danger.lua`.

### Defend or leave, and the leave key (2026-12-18)

`misc_scripts/054_Fight_State.lua` (`ataxiaFightState`, the advice: it reads, shows and records; a LEAVE also puts paralysis before our
own asthma or slickness order, `ataxia_leaveParalysisFirst`, `.claude/projects/curing/README.md`) and
`misc_scripts/055_Leave.lua` (`ataxiaLeave`, the key `pvpleave`). The design and its reasons: `docs/plans/pvp-disengage.md`.
PvP only: a player hit us in the last 10 s, the basher is off, and we are not in the tower.

**The advice.** A kill alarm says that the kill is ready, and then we can mostly not move. So each signal counts the steps that
his kill still needs: 0 = now, 1 = one step.

| Signal | One step | Now (0) |
|---|---|---|
| The lock, only while our class cure cannot go (`ataxia_canActive`) | `ataxia_lockStage()` 2 or 3; stage 1 with impatience; an Alchemist's phlegmatic at 5 | stage 4 |
| His limbs (`kb/classes/kill-limbs.json`) | every limb broken or one hit from it, but one, and that one two hits away; or all broken and the kill's record asks for more (`when`: prone, a crushed throat, two mentals, CALCIFY). Limbs that only open a lock (Runewarden dual cutting, the Bard) are no signal of their own: the lock row sees that lock, and reads our class cure | all broken and the record's conditions hold |
| A kill alarm | the `Algedonic.killBox` keys of `F.BOXES`, for 8 s and only while what it warns of stands (`F.BOX_NEEDS`) | the boxes that say "now" |
| A Psion's spirit | level 2 with asthma (the alarm comes at 3, FLURRY killed at 4) | |
| Mana | 60% or less with a Priest or an Apostate on us | under 50% |
| An Air Lord's pressure | 3 or more | 6 |
| Health | 50% or less and falling 4% a second or more (ASSUMED), 75% or less with a fall that ends in 6 s, 50% or less after one heavy blow (15% of max health or more within 3 s, read from the highest reading to a later lower one, so a sip after it hides nothing; the first minus the last of 8 s misses it); with two on us 75% or less | 25% or less |

| State | When | What you see |
|---|---|---|
| CALM | his kill is more than one step away | nothing |
| LEAVE | a leave pays (`kb/classes/pursuit.json`, or two on us, or the sky is open) | one red box and one sound. Within 10 s of the last box (ASSUMED), also in the next room, it is a quiet line with neither, but for the moment inside one LEAVE in which his kill goes from one step to ready (once in 10 s, or for a danger of a kind and name that the last 10 s did not show: two dangers that take turns do not box every 6 s); what comes in one moment (0.5 s) is one box. Against a knight the walk has its price in the box: `A FREE STRIKE IF YOU WALK` (ENGAGE) |
| DEFEND | he comes after us on foot and we have no way up; a Serpent once the lock has closed | one line with what to do. DEFEND and LEAVE speak again when his kill goes from one step to ready and when the danger changes its kind, at most one line in 5 s (ASSUMED) |
| EASED | a danger passed (the old state stood 6 s, its signal was gone 4 s) | one grey line, with no advice to attack |
| RECOVER | we left the room or the ground in a fight | one line; `FOLLOWED` when he comes after us; `READY` when 80% health and no lock piece on us held for 8 s without a break, nobody hit us in that time (ASSUMED) and none of them is here |

Each is a `fightstate` row of the decision log. The sound is the player's own file `<profile>/Alerts/LowHealth.mp3`
(`ataxia_alarmSound`, misc_scripts/010; the basher's alarms play it too, and `Normal.mp3`). LEVI ships none. Without it the button of Mudlet in the task
bar is marked until the player looks, and nothing happens while Mudlet has the focus; `pvpleave status` says "no file". An affliction that we accept (justice, a filler stack) is no signal.

**Justice is written down, no more** (2026-12-18; the maintainer: "Its the risk we accept"). "Justice is dealt out and your attack rebounds
onto you." (trigger `821_Justice_On_Us`) marks the next `Health lost:` row within 0.5 s (ASSUMED) as our own blow: one `fightstate JUSTICE` row
with its size and the sum of the fight, and the reason of a health signal names its share from 5% of max health (ASSUMED). That blow no longer
counts as "he still hits us". The prompt (trigger 318, `F.onPrompt`) and our death end the mark: the damage row comes before the prompt, and
some of these rows have none (ANOTHER PLAYER, `2026-12-17_tabethys_magi-vs-priest_loss_pG3d-L8a.txt:900`). No cure, no state and no attack changes.

**BEHEAD** (2026-12-18). "X raises his <sword> over his head and begins to swing it ..." (trigger 658) is the alarm `behead` (one step) when we are
held (`HOLDS` in `003_Kill_Alarms.lua`: prone, paralysed, asleep, tied up, frozen) and X is no friend; "X begins to bear down on you ..." (659) is
`beheadnow` (0). ANOTHER PLAYER, three filed beheads: 10 s and 5 s before the end (the clock of one), each victim held, each dead in the room, and
no raise row that was harmless. Only the room counts (record 1472), so `F.BOX_LEAVE` makes it a LEAVE against every class and puts it before
every other signal (a truelock, a DISPATCH, low health); to be cured or to stand does not end it. It ends (`Algedonic.beheadEnd`) at another room
number, at our death, and when the one who swings dies (trigger 401) or leaves the room (`gmcp.Room.RemovePlayer`). Not at a LOOK, not at a flight
above the same room, and not at our DISTRACT, of which no success line is filed.
The raise names no victim. When others hit us and X did not in this fight (`F.fightsUs`), and he is not our target, the box is `beheadnear`: a
warning, no signal. If it was for us, 659 names us 5 s later and gives the LEAVE. The WIELD is no signal: it comes one row before the raise, and one
of the three had none.

**Our side** is one fact, `he is locked`, at the end of a DEFEND line or a quiet LEAVE line (and of the decision row): our one
attacker is our target, and every lock piece on him is certain (`isAffCertainV3`). It changes neither the state nor the box. There
was a state PRESS ("our kill is nearer") in the first two builds; why it went: `docs/plans/pvp-disengage.md`, "What the second
review changed".

**One danger, one box.** The group danger warning (036) runs at the hit, the advice at the vitals. Before its own box 036 asks
`ataxiaFightState.leaving()`, which brings the advice up to date first, so in either order only the LEAVE box comes. In the air the
room number can stay the same: "Flying above ..." counts as another place, and the people below neither follow nor raise a state.

**Hidden health.** Recklessness shows full health and blackout shows none (`ataxia_healthHidden`, `basher/018`): the last state
stands, and 0 is never read as a death. We are dead at the game's line (trigger 407, `F.onDeath`), which also drops the old hits
and alarms. **The gate** stays open under a danger while `Health lost:` rows come (trigger 351), because not every blow names its
owner; trigger `032_Someone_Hit_Us` reads a knight's jab, slash and swing on no named limb since this change (its other readers,
the group danger count and the bash profile's release, gain the same hits). A room where nobody hit us and none of those who did
is seen never raises a state. After five faults in one fight the advice says `STOPPED` and shows no state until the fight ends; the end of a fight also clears fewer than five.

**The key.** `pvpleave [direction]` (LEAVE is a verb of the game, so the alias is not `leave`). The order: wings (outdoors; no
balance, also paralysed; under a stun the word waits for its end), the ring of flying (outdoors, not under water, not up already,
nobody on us has an ability that brings a flyer down), a Serpent's EVADE, the walk, the tumble (Bard and Jester SOMERSAULT). The
way: typed, else back where we came from, else the first exit. One queue entry, `queue addclearfull free lvmove`; wings and a
slowed move go past the queue, after a `clearqueue all`. Paralysed, webbed or off balance the game's own queue keeps the entry and
runs it at the cure (`kb/mechanics/balance-and-queueing.md`, "A `free` entry put in while paralysed"). Slowed (aeon, retardation)
only one command happens: the stand first, then the move. A refusal line (trigger 819) gives the next move, three for one press: a
wall stops a walk and not a tumble, fear stops the wings and the ring. Once a tumble has begun a press changes nothing and says so.
An order that fails or is stopped takes its entry out of the queue.

**The hold.** While the order waits:
- The attack keys build no round (`ataxia_pvpPress` returns true, the one gate), so no offence notes a round that never went. The
  Blademaster's prompt retry asks the same question.
- The send wrapper (`misc_scripts/031`) hands each line to `ataxiaLeave.filter`, which judges it piece by piece: a clear never goes;
  a cure goes, without its clear (`queue addclear free restore` becomes `queue add free restore`); a free command goes when nothing
  in its line waits; a shield goes only when the player typed it (`ts`, also beside a chase that waits); everything else waits. An unknown command waits, because
  it can spend balance, and a command lost for some seconds costs less than the move.
- A movement that the player types replaces the order. The automatic movers (the chase, the wall jump, the auto-evade, the random
  tumbles of `004_Aff_gains_losses.lua`, each timer of the limb counter's flee, a Serpent's round held for paralysis) ask
  `ataxia_leaving()` and stay quiet. A new one must do the same, at the send and not only where its timers are made.
- **Engaged (2026-12-18).** Who has us engaged is tracked by `serpent.evade.engaged` (serpent/003, from the game's engage,
  ease-off and lash lines, cleared on a room change; MODEL). As a Serpent in PvP a typed walk is then EVADE <dir>
  (`E.moveWord`, the 12 movement aliases). Details: `.claude/classes/serpent.md`, "EVADE when engaged".
- A class cure waits only while the move can run now (`ataxia_leaving(true)`); held or off balance it goes, and against a true lock
  always. The automatic shields wait.
- One `HELD` line in 5 s, not one per command.

It ends by the room change (or "Flying above"), by the game's last refusal, by `pvpleave stop`, when the basher is switched on, or 10 s after the last press. With the separator `/` the move goes as one
queue entry for each command, because the game cuts the body of an alias there.

**Switches** (`ataxia.settings.fightAdvice`, saved; a save without them reads the defaults): `pvpleave advice on|off` (on), `sound`
(on), `call` (the party line at the press, only in a group; off). `pvpleave status` shows his step and each way out.

**Outside the tower** `S._bound`, `S._legsOut` and `S._oneLegOut` are reused: they read afflictions only. `S._canFly` is not: it
also reads the tower's own switch, ripple latch and affixes, which can outlive a wade.

**A move that goes without a key** was not changed, but for its silence while the key waits: the random tumble of
`004_Aff_gains_losses.lua` (prone on two damaged legs; entangled or a leg down against a Druid). `selfLimbDamage.bothArmsFlee` of the
self limb counter waits for the threshold "broken". The torso gets it from the counter (`002_Track_The_Damage.lua`), and an arm gets it
from the break lines (`triggers/.../037_mangled.lua`, `038_Limb_Broken_L1.lua`, which raise `self limb threshold <limb> broken`), so it
runs when both arms are broken (this note said "does not run today" until 2026-12-18; it was wrong at source). Its timers ask for the
order all the same. With our group in the room it does not start (2026-12-18, `self_limb_tracking/004_Defensive_Reactions.lua`
`handleBothArmsBrokenFlee`: `classDetect.groupHere()`, one `[slc] NO FLEE` line; `test_slc_flee_party.lua`): a fixed-direction run
would leave the group's room.

**On our filed fights** (`tools/fight_state_replay.py`, the shipped Lua; OURS through its health model, UNCHECKED; run again 2026-12-18 with the BEHEAD and JUSTICE triggers: the same figures, no filed log of ours has such a row): 27 boxes (won 7 in 11 logs, lost 17 in 10, unfinished 3 in 44; the heavy-blow bar of 15% within 3 s at 50% or less adds no box, and the 2026-12-18 follow-ups changed no first warning before a death); 34 LEAVE, 22 DEFEND, 4 EASED, 26 RECOVER, 11 FOLLOWED, 7 READY lines in
65 logs. Tests: `src_new/tests/test_fight_state.lua`, `src_new/tests/test_press_echo_gate.lua` (the hold against the real round of every
class and key), `tools/test_fight_state_replay.py`.

### The SSC defence list follows every curingset switch (v4.7.520)

SSC keeps a defence list in EACH curingset. A `curingset switch` therefore brings back whatever that set was last told, which can be another class's list. On 2026-11-24 a Blademaster stopped the basher after a wade: the bash profile switched to `normal`, which still held a Serpent list, and SSC sent `lipread`, `weaving` and `scales` on every prompt ("I'm sorry, I don't know what ..."). Before v4.7.520 only `classDetect.switchCuringset` re-applied our list.

`ataxia_reapplyDefencePriorities(bashing)` (`deffing/001_Defence_API.lua`) sends `curing priority defence list reset`, then writes the steady state that `gotDef` leaves for the current profile: a keepup defence at 25; a defup defence at 25 while the basher runs, or while it is not up yet. It skips what `isDefenceForCurrentClass` rejects, what the game refuses a priority for (`ataxia_defenceTakesPriority`; harrying, lifesteal and hawkstep since v4.7.708) and, when `bashing`, the PvE keep-list (below). With no profile it sends nothing (`defup none` sent its own reset; a reset at each switch would take the throttle slot of the switch's priority read). Its callers:

| Switch | Site | `bashing` |
|---|---|---|
| Bash profile on | `ataxia/008_Bash_Curing_Profile.lua`, `ataxia_bashProfileOn` | `true` (the tower arms the profile before the basher starts) |
| Bash profile off | same file, `ataxia_bashProfileOff` | `false` ("mnemosyne left" can release it while the basher still runs) |
| Class detect switch and reset to normal | `class_detect/001`, `switchSend` | `ataxiaBasher.enabled` |
| Login | `login/001`, `ataxia_loginCuringsetNormal` (each class branch sends its defup BEFORE this switch) | `ataxiaBasher.enabled` |

The bash install (`bashInstallWrite`) returns to the set it came from and does not re-apply itself; since v4.7.709 trigger 815 does (below). The old re-apply wrote the whole defup list at 25, so after a switch SSC kept every defup defence up, not only the keepup ones. Tests: `test_bash_curing_profile.lua` ("the defence list follows the switch") and `test_group_fight.lua` ("the defence list").


#### A switch nobody of ours sent, and the spam itself (v4.7.709, 2026-12-16)

**Incident.** 2026-12-16 17:21 Central: the PM typed `curingset switch infernal` as a Bard. The infernal set still held an Infernal list, and SSC sent groundwatch, selfishness, conjure, lipread, weaving and scales at every prompt ("I cannot fathom the meaning of ..."). Every re-apply above runs only when OUR code switches; a hand-typed switch, or any path that skips it, brought the stale list back. The PM had reset the lists of 20 sets by hand.

**Two controls that do not depend on who switched** (`deffing/001_Defence_API.lua`):
1. Trigger 815 ("You will now cure using the <set> set.") calls `ataxia_switchLineSeen`. Our switchers call `ataxia_expectSwitch(set)` when they send (a mark each, `ataxiaTemp.switchExpect`, 10 s). A line that matches a mark is ours and writes nothing (they re-apply, or have a reason not to). Any other line re-applies once (`ataxia_reapplyDefencePriorities`; the PvE list only when the set is the bash set and `ataxia_pveListOn()` holds), debounced to one write per second per set, with one decision-log row (`curing | reapply <set>`).
2. Trigger 816 feeds `ataxia_defenceSpamLine`: 3 lines `I cannot fathom the meaning of "x".` / `I'm sorry, I don't know what "x" does.` within 2 s, where `x` is a defence name (the defence tables, `classDefences`, or the profile's lists), reset the list once (the re-apply sends the reset; with no profile a bare reset), echo once and write a decision row `curing | defence list reset`. A 10 s cooldown keeps the lines already in flight from firing it again.

**Send sites of `curingset switch` (9 in `src_new/scripts` and the curing sync's two in `010`; the tests count the 9):** `002_Prio_Management` `ataxia_switchCuringsetSend` x2 (bash branch, normal branch), `008_Bash_Curing_Profile` x5 (install switch to bash, install return to the old set, `bashProfileOn`, the release retry in `ataxia_bashSwitchSilent`, `bashProfileOff`), `login/001` x1, `class_detect/001` `switchSend` fallback x1. Eight mark the switch. The install's return to the old set is left unmarked on purpose: trigger 815 then writes our list into the set we return to (the install itself still calls no re-apply). Test: `test_defence_list_switch_2026_12_16.lua`.

**Review fixes (same version).** The re-apply gets `true` only while `ataxia_pveListOn()` holds and `nil` otherwise, so its own basher rule decides and defences already up are kept. Since 2026-12-25 each switch has its own mark, oldest first (before, ONE mark: two switches inside one round trip made our own first line a stranger's, and the list went out once more; `kb/raw/logs/ours/2026-12-17_194826_Arcturus.log`:4678-4830, two resets at 19:50:26.179). A line takes the oldest mark of its name and drops the marks before it, unless the restores that left with that switch have no answer yet: then the player typed the same switch just before, and the line is that one's (`ataxia_prioBatchDue`); the game's refusal ("You have no such set.", trigger 844) and the answer to a later `curing priority list` of ours end a mark too, so a refused switch cannot hide a later hand switch. A line for the bash set while the profile is `away` clears `away`. Trigger 816 skips a word we sent in the last 2 s (`sysDataSendRequest` handler `ataxia_defenceSent`) and counts only a defence that another class's table holds and ours does not; after 2 resets in 60 s it stops and echoes once, naming the defence.

**One reset for each defence, not one for each gain (2026-12-18).** `gotDef` sends `curing priority defence <def> reset` when a defence comes up that
we do not keep. ENDURE comes up at each paralysis, so `endure reset` went 116 times in three fights (OURS). Now trigger `820_Defence_Priority_Answered`
reads the game's answer to every such write ("You have set the 'endure' defence to the 0 priority."), and `gotDef` is quiet while the last answer
was 0 (`ataxiaTemp.defenceZero`). Any other answer, a set switch, a list reset, a load of the script, a login, a `curingset clone` and a write of ours
that raises the defence clear it. A defence with two names (`caloric` is `insulation` in GMCP) is never kept quiet. Replayed on our logs (MODEL on OURS, UNCHECKED): 429
single resets become 156, and 137 become 10 in those three fights. `endure` and `endure stop` themselves stay (`kb/mechanics/balance-and-queueing.md`).

### The PvE keep-list: what stays down while bashing (v4.7.708)

`deffing/008_PvE_Defences.lua`. While the bash curing set is in force (`ataxia_pveListOn`, i.e. `ataxia_bashProfileActive`),
the defences on the list are not kept up and not raised again; every PvP class set keeps its whole list. With no bash set
installed, the SSC list is never shortened. The maintainer, 2026-12-16: "for some reason we keep curing
blindness and deafness when in tower and not leaving them alone". That "curing" was SSC raising the two DEFENCES again (HELP
13.7.1: arsenic "Gives blindness", calamine "Gives deafness"); the affliction priority of both is 26, never cure.

| On the list (default) | Why it may stay down in PvE | OURS, four wades 2026-12-15/16 |
|---|---|---|
| blindness, deafness | we keep mindseye ("See while blind, hear while deaf", HELP 9.65); the basilisk petrified us with blindness and mindseye up (`.wades/deaths/2026-12-09_135637.md`) | RIFTEAT ARSENIC 171, CALAMINE 202 |
| lifevision | anti-illusion; no tower denizen or affix casts illusions (`kb/mechanics/mnemosyne-affixes.md`) | 17, 3.11 s of equilibrium each |
| shroud, deathsight | information for PvP | 6 and 15 |
| levitation | only while a flying power is owned (`ataxia_artefact("flying")`); it stopped no ice slip (58 on foot, 228 mounted) and no earth launch (18 of 18) while up | 15 vials |

**Not on it: the cloak tattoo.** A manifested nightmare summoned us back into its room in two deaths
(`kb/raw/live/survey_silence_death_2026-12-03.txt`, `.wades/deaths/2026-12-10_133835.md`); whether the cloak stops a denizen's
summons is live check 248. `aconfig pvedefs add cloak` puts it on.

Every writer asks the list: `ataxia_reapplyDefencePriorities(true)` and `systemDefup` (the list writes), `checkSSCErrors` (the
direct `shroud`, `lifevision`, `deathsight` sends), the Monk/Blademaster DEAF/BLIND keeper (`deffing/007`) and the Rimewrought
tattoo restore (`mnemosyne/004`). Each skip writes one decision-log row (`defences | pick skip <names>: <why>`), once per change
of the list or of PvE/PvP (`ataxia_pveNote`). The same file holds `ataxia_endureSkip`: no ENDURE / ENDURE STOP while the bash
curing set is on (it cures paralysis at 2; ENDURE only orders bloodroot to cure paralysis first, ABADMIN 3111). METABOLISE is
PvP only: `ataxia_metaboliseSkip` (`deffing/001`) also skips it during gowade. The prone handler (`ataxia/004`) smokes malachite
in PvP only, and not for a SIT of our own (issue #182: it broke off a Shaman's communion; `ataxia_sitSent`, a mark of 1 s, ASSUMED; only a direct SIT while we stand marks, a queued one does not). Command: `aconfig pvedefs [on|off|add <def>|remove <def>|reset]`. Test: `test_waste_audit_2026_12_16.lua`.

**Only the bash set holds the short list (the coordinator's decision, second review of v4.7.706).** A short list written
into a PvP class set outlived a Mudlet restart (the note was session state; the game kept the list) and a `basher on` in a
fight. So only `ataxia_reapplyDefencePriorities(true)` from the bash profile, and the list writes and raises that ask
`ataxia_pveListOn` (`systemDefup`, `checkSSCErrors`, the deaf/blind keeper, the Rimewrought restore), leave the six out; a
class-set switch (`classDetect`, no argument) never filters. Nothing needs restoring: `ataxia_bashProfileOff` writes the
whole list into the set it returns to. At login `ataxia_pveLoginList` (deffing/008, a 17 s timer in login/001) writes the
whole list once for every class unless the bash set is in force; the classes that switch to normal there have written it
already. A METABOLISE skipped in PvE is owed and sent once on `attacker class detected` (an invasion counts) or when PvE ends
(`basher disabled` / `mnemosyne left` outside the tower). ASTRALVISION (the Occultist's deathsight and lifevision in one,
`kb/classes/occultist.md`) stays down when both are on the list. The malachite, METABOLISE and gold rules still follow PvE
(`ataxia_pveMode`: the basher runs or we are in the tower).

**In force, and the release in a fight (third review of v4.7.706).** `ataxia_pveListOn` is the one test every reader calls
(the keepers, `checkSSCErrors`, `systemDefup`, `aconfig pvedefs`, the reapply, ENDURE): the profile is active, the server is
not `away` on another set (the login's switch to normal; classDetect's two-attacker switch), and the bash set is KNOWN to
exist (`ataxia_curingsetHas` true; unknown writes the whole list). A player's attack while the bash set is active
(`attacker class detected`) releases it at once into his class set with the whole list (`ataxia_bashProfileOff` asks
`classDetect.setFor(state.attackerClass)`; the same when the basher stopped first): classDetect could not switch while the
bash set owned the curingset, and his later blows only refresh its timer. In the tower too: HELP 14.12 calls a wade "a
solitary one", but the same file has WADE INVADE (`kb/raw/help/14.12_the-trials-of-mnemosyne.txt`:122). When the fight
ends (`classDetect.resetToNormal`: its 30 s timer, 12 s after a room change or the attacker leaving with no new blow, our death) it goes to normal with
the whole list, as before. The bash set comes back only on a SAFE signal (fourth review, the coordinator's decision):
`basher enabled`, `mnemosyne entered` or a wade-progress line (`mnemosyne confirmed`), and only when no player attacked us
for `ataxia_BASH_ARM_QUIET` (60) s (`classDetect.attackerRecent`, the time of his last class line, kept past
`clearCombat`). A kiting invader or one flee-walk room therefore never brings the short list back mid-fight. A set armed
during a fight is released by his next blow (the refresh branch of `setAttackerClass`). An `away` profile owns nothing
(`classDetect.bashProfileOwnsCuringset` uses the in-force rule) and is armed again by the same safe signal. A release goes
to his class set only when `ataxia_curingsetHas` says it exists, else normal. Each arm, release and the first refusal of a
fight writes one decision-log row (`curing | arm bash`, `curing | release <set>`, `curing | hold: bash set not armed`).

**The leave hold (2026-12-21, `class_detect/001`, "THE LEAVE HOLD").** Until then a step of ours or of his ended "the fight" at once, and in a duel he
follows: 31 of 75 returns to normal went back to the same set within 15 s, and the Proficy duel (194 s) had 14 set changes, each with a list
read and the whole defence list (OURS, UNCHECKED; the harm of the wrong list in between is not measured). Now one timer (`state.leaveTimer`,
`classDetect.LEAVE_HOLD_S` = 12) keeps his class set, his class and his spec. Who left is out of `attackers` and `hits` at once, else the next
attacker counts as a second one and forces `normal`. It ends with any blow that names a class or comes from the knight we track, a new target or
observed class that takes over the set (another man: `takeOver` ends the old fight, else its 30 s timer resets the new man's set and he
carries the old spec), our death, and the 30 s with no blow; a second room change does not start it again. With nobody tracked, on `normal`,
with the bash set in force, or with no player's blow in the last 30 s (a man we only targeted; the login does not count as a blow here) the reset is at once, as before, and the end of a hold never arms the bash set. Harm: up to 12 s on his set after a
real escape; the curing sync counts those seconds as a fight. Tests: `test_class_leave_hold_2026_12_21.lua`.
- **A hunt or a wade never saves that class set as the set to go back to** (`ataxia_bashProfileOn`): nobody struck us for 60 s, so the set of the
  man classDetect tracks, and the set we stayed on when the 0.5 s delay dropped the switch to his (`state.switchDropped`: the set of the man
  before him), are saved as `normal`. A set that is neither stays the player's own. If he is still tracked when the hunt ends, `releaseTo` finds his set by itself.
- **A switch inside the 0.5 s delay (`debounceMs`) is dropped, not lost:** `state.switchDropped` makes his next blow try again (`retryDropped`, also
  for `refreshKnight`). Only then: a blow does not take away a set that the player chose himself.
- **The set of a man we only target has no timer: while we stand still it stays, and the curing sync waits.** That is wanted: the set is for the
  fight we are about to start, and a sync would visit other sets. It ends at our step, when he leaves the room, or with another target whose class we know.

**Every player hit, the login and the confirmed switch (fifth review).** One function, `ataxia_pveAttacked(who, cls)`
(deffing/008), stamps the 60 s clock (`ataxia_playerHitRecent`; `classDetect.attackerRecent` asks it) and releases an
active bash set. Every "a player hit us" path calls it: `classDetect.noteHit` (the class triggers through
`setAttackerClass`, with the class, so the release goes to his set in one write), the refresh branch and the `attacker
class detected` event, and `ataxiaDanger.hit` (misc_scripts/036), which also takes the lines that name no class
(`determine_class/032_Someone_Hit_Us`, 9 patterns): those release to normal. In all, 32 trigger files with 170 patterns
reach it. An ally's class line that does not name us is no hit on us, so it stamps nothing. A login counts as a blow: no arm
in the first 60 s (`ataxiaTemp.pveLoginAt`, login/001). The release's `curingset switch` waits for the game's line, "You
will now cure using the <set> set." (trigger 815; OURS: `bash` in the wade records of 2026-12-15/16, `normal` in
`kb/raw/live/survey_silence_death_2026-12-03.txt`:81, `sentinel` and `normal` in
`kb/raw/logs/2026-08-19_leviticus_blademaster-vs-sentinel_loss_Sentinel.txt`:1108 and :1395; a refusal line is UNVERIFIED):
no answer in 3 s, one more send; silence again, the set is UNKNOWN (`bashcuring.setUnknown`), never "still bash": unknown
is not in force, so the whole list is kept and the keepers raise. The next 815 line or the next safe arm settles it. An
echo and a `curing | hold` row say so.

### Defence API (`ataxia.defense`)
The defense system tracks active defenses and manages automatic rekeeping.

**Key Functions:**
| Function | Purpose |
|----------|---------|
| `ataxia.defense.add(def)` | Mark defense as active |
| `ataxia.defense.remove(def)` | Mark defense as lost |
| `ataxia.defense.has(def)` | Check if defense is active |
| `ataxia.defense.list()` | Return all active defenses |

### Anti-Serpent Defenses
`Algedonic.AntiSerpent` in `levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua` (corrected 2026-12-17 to the
code; this section said until then that an `ataxia.defense.antiSerpent(true|false)` switch raised metawake, insomnia and
kola/gypsum. No such function exists: no match for `antiSerpent` in `src_new/scripts`, `src_new/triggers` or
`src_new/aliases`, and AntiSerpent sets none of those priorities). There is no switch: `Algedonic.Prioritize` runs on each
affliction gain and loss and calls the handler of the class we face (`Algedonic._handlers`, `Serpent = "AntiSerpent"`,
`ataxia_facingClass()`). Each branch is a DELAY of one of the class's kills, none a stop:

| Branch (in order) | What it does | Delays |
|---|---|---|
| Approaching lock | asthma + slickness + (impatience or anorexia), and the tree can be touched (`Algedonic.canTree`: no paralysis, an arm free, not just used): `touch tree` | the lock, before paralysis blocks the tree |
| The bomb (`Algedonic.serpentBomb`, `bombHerb`) | addiction + nausea up, no anorexia, fewer than two lock pieces: `ataxia_prioAff("addiction")`, giving way to paralysis when one lock piece is up (unless haemophilia and health under 80%) | the camus bomb: one ginseng or ferrum eat between the venoms broke it 12 of 12 times (OURS, `kb/raw/logs/ours/2026-11-23_083421_Xylarys.log` 3172-3194) |
| Impatience, no paralysis | `ataxia_prioAff("impatience", true)` (not over the bomb or a growing lock) and `cq all;touch shield` once per 4 s, never while our shield is up, a due lock-breaker first (the user, 2026-11-09: "Lock breaker and then shield") | the next DSTAB and the bomb's bite |
| Hypochondria, no paralysis | `ataxia_prioAff("hypochondria", true)` | its impatience (9.3 s alone, 3.1 s with nausea and lethargy up) |
| Fratricide with scytherus, no paralysis | `ataxia_prioAff("scytherus", true)` (until 2026-12-18 it was the fratricide) | the relapses: scytherus makes them, fratricide adds 22% (`.claude/classes/serpent.md`, "poison_resist") |

Elsewhere: **Darkshade** (2026-12-17). The game's line leads: each "Sunlight shines down upon you mercilessly, rippling
across your skin like fire." is one tick (trigger `818_Darkshade_Sunlight_Tick`, `ataxia_darkshadeTick` in `ataxia/004`),
the 5th tick prioritises the darkshade cure, and "The sun has rendered you too weak to move a muscle." (the 7th, with
paralysis) prioritises it at once. The ticks come every 2.0 s with a lightwall in the room (indoors too), every 6.0 s by
day without one (ANOTHER PLAYER logs, `kb/afflictions/locks.md`, the Darkshade row), so the 5th is at 10 s or 30 s. The
timer of the gain is the backstop: `ataxia_darkshadeThreshold()` = the darkshade clock's kill less 9 s, or its paralysing
tick less 3 s, whichever is sooner (`ataxia/023_Darkshade_Clock.lua`: 22 and 14 s with a wall gives 11 s; 60 and 42 s by
day gives 39 s; indoors with no wall, where the allergy rests, the daylight value, since we can walk out). `srroutes
darkshade <s>` moves the kill. A saved `ataxia.darkshadeTracker.threshold` wins; the 17 that the tracker's own init wrote
into every profile until 2026-12-17 (so the computed threshold never ran) is cleared once (`clockMigrated`). The paralysis
itself is cured as any paralysis (SSC, bloodroot). Not built: a move indoors, away from any wall, while darkshade is held
(the remission), and limb pre-restoration or a parry target (a Serpent's kills are not limb kills:
`kb/classes/kill-limbs.json` has no Serpent row). The class doc's Dossier lists what delays the class.

### The shield under timeloop (Depthswalker, 2026-12-19)
`Algedonic.timeloopShield` (`levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua:1163-1195`), called by `Algedonic.AntiDepthswalker` (`:1197`) while we have timeloop. It sends `touch shield` at most once per 4 s (`ataxiaTemp.timeloopShieldAt`), never `cq all`. Nothing when the shield is up (`ataxia.defences.shield`), while stunned, asleep or in aeon, when the shield tattoo is inert, when a lock-breaker is due (`ataxia_shieldWaitsForLockBreak`) or when we leave; prone it goes through `ataxiaBasher_queueShield(false)` as the SLC reaction does (`self_limb_tracking/004_Defensive_Reactions.lua:101`). A refused or held try is not stamped, so the next call tries. **Before:** `send("cq all;shield")` on each call; Prioritize runs on each affliction gain and loss, so one timeloop sent it 3 times in 0.13 s, each `cq all` cleared our queue ("[System]: All queued commands cleared."), and the bare `shield` got no reply (`kb/raw/logs/ours/2026-12-18_135810_Dunn.log`, rows 1675-1710). Off balance the raw touch is queued by the game, and the next round's `queue addclearfull` can delete it; the 4 s throttle then tries again (live check 771).

### Self Limb Counter (SLC) — Defensive Limb Tracking

Tracks exact limb damage percentages from combat text with automated defensive responses (auto-parry, auto-shield, party callouts, SSC priority).

**The auto-shield** (`self_limb_tracking/004_Defensive_Reactions.lua`, `handleAutoShield`) sends `touch shield` when a limb reaches the `critical` threshold, once per `shieldCooldown`. It skips the touch when the shield is already up (`ataxia.defences.shield`) or under aeon. Until v4.7.522 the guard read `ataxia.afflictions.shield`, which nothing sets, so it touched over a shield that was already up. Test: `src_new/tests/test_slc_auto_shield.lua`. Standing, the touch is a plain send. Prone, the game refuses a plain touch ("You must be standing first.", `kb/raw/live/shield-touch-prone_2026-11-24.txt`), so since v4.7.523 the reaction calls `ataxiaBasher_queueShield(false)` (basher/001): a `freestand` shield entry and a separate `queue prepend eqbal stand`, with no `cq all`. Prone on a bad leg the stand is refused, so it sends nothing, echoes the reason and does not start the cooldown. Since v4.7.524 the helper also starts the prone shield hold: until the shield forms (or a bad leg, a move, or 9 s), the send wrapper drops every round that would clear the two entries (`queue addclearfull`, `queue addclear freestand|eqbal`), in PvP as in bashing, so the next attack press no longer deletes the shield. The mechanism: `.claude/projects/basher/05-safety-systems.md`, "The prone shield holds the attack rounds".

**Who may send a parry (v4.7.806).** `ataxia_autoParryOn()` (`self_limb_tracking/003_Parrying.lua`) is the one test, for the prompt (`010`) and both round builders (`ataxia/003`): `settings.use.parry` (cleared by `parryy none` until the next login), `slc on`, `slc autoparry on`, and no manual mode, neither of this fight (`pll`, `parryy manual`) nor saved (`slc parry manual`). Before, the senders read only the first and the last but one, so with `slc autoparry off` the prompt sent our last choice again and again over a typed parry. `slc autoparry on`, its row in the setup and `parryy <mode>` switch all of them on for this session (`ataxia_autoParryStart`), also after a `pll`; a saved manual mode and `slc off` stay, and the answer names them (`ataxia_autoParryWhyNot`).

**Restoration before a double leg break (v4.7.562)** (`levi_scripts/defence/001_Pre_Apply.lua`, `ataxia_preRestore`, on every prompt; `slc prerestore on|off`, on by default). A restoration chooses its limb when it RESOLVES, 4.0 s after it goes on, not when it goes on (`kb/raw/logs/2026-11-01_unknown_earthlord-vs-blademaster_loss_OwkA-G99.txt`, rows 470-573: applied for the right leg, the left leg broke 3.5 s later, the LEFT leg healed 0.5 s after that). So a salve that goes on just before a double break heals a leg 1.7 s after the break on average, not 4 s. Without a limb to heal it has no effect and the salve balance is gone for 4 s (6 of 6 in our logs), so the rule is narrow:
- **When:** both legs at `damage + next attack >= 100` with a measured last hit, the last limb hit under 12 s old, a player faces us, and we do not bash. **Or (2026-12-19) ONE leg** at `damage + next attack >= 100`, under 100%, and that leg's own last hit under 12 s old (the plan `leg`, `defence/001_Pre_Apply.lua:53-69`, the check at `:138-148`). Both plans share one clock: once in 8 s (12 s when scalded).
- **Why one leg (2026-12-19, OURS):** one damaged leg keeps us prone, "Both of your legs must be free and unhindered to do that." on each stand. A Tekura (Mizik) jumpkick slammed us prone and broke the right leg at 13:57:45.9; SSC put restoration on at 46.9, when the stun ended, and we died at 49.7, before its 4 s (`kb/raw/logs/ours/2026-12-18_135613_Armali.log`, rows 2830-3001). The left leg stood at 47.9%, so the plan for both legs could never start. The cost is the same as for both legs (a salve that resolves with no break is lost for 4 s) and the clock is shared, so the salve spend does not rise above one in 8 s. Whether the earlier salve would have saved that fight is UNVERIFIED (live check 770).
- **The next attack, not the last hit (2026-12-19):** one attack can land several hits on one limb at once: the Tekura's two hammerfists put 14.8% and 14.8% on the leg 1 ms apart (rows 2522-2527). `ataxia_selfNextHit(limb)` (`self_limb_tracking/002_Track_The_Damage.lua:137`) returns the BURST, the sum of the hits on that limb with gaps of 0.2 s or less (`BURST_GAP`, `:100`; summed at `:262-271`), and at least the last hit; 0 with no measured hit. At 77.5% the last hit said 92.3% (holds); the burst said 107.1% (breaks). All three plans read it. `ataxia_selfLimbPrepped`, `ataxia_selfHitsToBreak` (the SLC thresholds) and the Priest gate (`001_Anti_Priorities.lua`, `priestCanUseInquisition`) still read `lastHit`: not changed here.
- **Not when:** any limb is broken, damaged or mangled, or the head, the torso or the throat; slickness, anorexia, bloodfire, aeon, blackout, stun, sleep, hypothermia, frozen, heartseed, internal bleeding; burning 4 or more, or the fire of a Druid near its kill line; asthma with impatience (anorexia comes next and needs a salve); the salve balance is used.
- **The salve balance** is `ataxia.bals.used.salve`, set by triggers `curing_bals/010` ("You take out some salve and quickly rub it on your legs.") and `curing_bals/005` ("You may apply another salve to yourself."). Both had an old wording until v4.7.562 and matched 0 of 312 rows of our logs, so the flag was always true, and the Vulture's Talon, which waits for a used salve, never fired. Now it can. Ask `ataxia_salveUsed()`, not the flag: after 8 s a used salve counts as back, because a blackout hides the second row, and a used salve that the settings file brought back from an old session does not count.
- **How:** `curing queue insert 1 restoration to legs`. Only the row for the legs says that ours went on. An entry that the server did not use in 2 s goes out again with `curing queue remove`, but not while we bleed internally, or are entangled against a Druid: two other rules put the same cure in the queue then. **No log has the game's answer to the insert**: the pattern of trigger `pre_apply/001` is older than our logs. If neither the answer nor a salve comes, one line says so.
- **Data:** from "both legs one hit away" to the break the eight cases in our logs took 1.4, 2.4, 2.9, 3.6, 10.9, 13.4, 18.4 and 18.9 s. One salve in 8 s covers seven. The real rule on all 56 of our own fight logs (2026-12-02) fired 0 times in 20 limb hits, so it has no false alarm there and no proof either.
- **Before:** `lpreapply()` ran on each prompt and did nothing: it read `slc.percentages`, which no active script fills. It also tumbled; a tumble is a decision about the fight, so the rule does not.
- **The general form (step 1 built 2026-12-17, the forecast not built):** `kb/classes/kill-limbs.json` is the hand-kept table of the limbs each class and spec's KILL needs, in order, with the break level, a source and a confidence per kill. `tools/kb_threat_matrix.py` merges it into each row of `kb/classes/threat-matrix.json` as `kill_limbs` (`unknown` for a class with no row; a class with no stated limb is `UNVERIFIED` with no limbs). It is the input for the general pre-restore forecast: restoration about 4 s before the predicted break of the limb the opponent's kill needs (`kb/afflictions/limb-damage.md`, "Pre-applying restoration"; plan `.claude/projects/opponent-model/README.md`). The forecast and any send are not built; no code reads the column yet.

**A limb warning and the priority slot (v4.7.562)** (`004_Defensive_Reactions.lua`, `handleSSCPriority`). The warning for a limb that is not broken yet goes through `ataxia_prioAff`, and it never takes the one `curing prioaff` slot from an affliction that we have. On 2026-12-02 at 10:49:57 a warning for the head took the slot from weariness 0.1 s after the server had it.

**Full documentation**: See `memory/slc.md` (thresholds, events, parry modes, defensive reactions, config)

**The parry against a thinking opponent (2026-12-16):** `tools/parry_sim.py` plays our parry modes against an opponent's
own logic, and `tools/pvp_scorecard.py` (section 10) measures parry, bypass and his response per fight
(`.claude/projects/opponent-model/README.md`, "The parry against a limb-prep opponent"). The parry cannot work while paralysis
or nausea is on us (`kb/afflictions/limb-damage.md`). `ataxia_parrySuccess` runs in PvP since v4.7.416 (trigger
`highlighting/027` has the line with no limb and gives it the limb we parry); this page said until 2026-12-18 that it never did.

### The adaptive parry

`self_limb_tracking/006_Adaptive_Parry.lua` (2026-12-18). Mode `adaptive`, the default for every class in PvP; PvE (mode `bashing`)
does not use it. The maintainer, 2026-12-16: "we shouldn't always follow his hits because his system will see that he was parried
and switch ... His goal is to prep my limbs to one hit of breaking it, ours should be to delay that as long as possible."

- **Which limbs:** the row of his class and spec (`ataxiaThreat.row`, the GENERATED `class_detect/003_Threat_Rows.lua`, from
  `kb/classes/kill-limbs.json` through `tools/kb_threat_matrix.py`; gate `threat-matrix`). A row with no limb, or with one
  limb only, takes both legs as well. Each other limb he has aimed at joins at half weight.
- **Which one now:** a draw, once after each swing of his, and again when the limb we parry breaks. A limb weighs more when his next
  swing is likely to go there and when it is nearer a break; the chances are then levelled, so that no limb is the better choice for
  him. His answers in this fight to a parry and to a landed hit move the chances, over a prior from 27 filed logs (mostly ANOTHER
  PLAYER).
- **Two cases that do not draw:** he hit the limb we parry twice running and was parried (stay there, 95%); his kill needs two limbs
  and both are one hit from a break (hold one).
- **One opponent, one mix:** the habits belong to a name (`classDetect.state.attackerName`); a swing of another known name starts a new
  mix, as 60 s with no swing does. It keeps the newest 40 swings. Between two swings of his the row does not change, so a target change or a
  spec line makes no draw that he could read; before his first swing a newly known class draws at once.
- **A denizen as our target and no player on us** (`slc bashparry off`, or a hunt by hand): the old `stand` rule, no draw.
- **The cost:** a change needs balance and equilibrium and uses neither (`kb/afflictions/limb-damage.md`), so one draw per swing is
  also about the fastest that the game allows.
- **See it:** `slc` prints the limb, the chance of each limb and the reason; the decision log has a `parry` row per change.
  **Go back:** `slc parry stand` (the old rule). `parryy <mode>` and the setup wizard set the same mode (`ataxia_setParryMode`).
  A mode set while the basher runs starts when the basher stops; `pll` ends at the next start of the basher.
  A saved `stand` became `adaptive` once (`ataxia_parryMigrate`); a mode the player chose after that stays.
- **What it does not do:** it cannot parry through paralysis, nausea or a class bypass; with the parry shut on half of his swings the
  gain is small (the table in the opponent model's page). The order of the kill limbs is not weighted: a 1.5 to 2 times weight on the
  first limb gained nothing and made the worst case worse (MODEL).
- **Tests:** `src_new/tests/test_adaptive_parry_2026_12_18.lua`; the same rule is policy `adaptive` in `tools/parry_sim.py`, and
  `tools/test_parry_sim.py` compares the numbers of the two. Live checks 730 to 732.

**ARMY OF THE DEAD IS AN APOSTATE RIDER TOO (v4.7.347, user: "For Apostate").** `ataxiaBasher_infGravehands` has carried the Apostate command since v4.7.149 (`(class == "Apostate") and "summon hands of the grave" or "tyranny"`) and **nothing ever called it from the Apostate round** -- only `ataxiaBasher_infernalBashing` did -- so the boon was inert on this class: no error, no echo, simply nothing. Two differences from the Infernal copy, both from ABADMIN 144 (`SUMMON HANDS OF THE GRAVE`, 3.00s of EQUILIBRIUM, 1.50% life essence + 350 mana): (1) **it REPLACES the swing on its round, like TYRANNY** (corrected v4.7.354, user: "Gravehands takes balance") -- v4.7.347 believed the AB block's "3.00 seconds of EQUILIBRIUM" and prepended the summon beside the belch and the soulstorm, so the `deadeyes` swing behind it (also balance) was refused on every gravehands round; the belch and soulstorm (equilibrium) still ride that round; (2) **it costs 350 mana**, gated on the Apostate branch only (TYRANNY is a different ability and its cost is not this one) with a 40% floor -- lower than the belch's 50 because this is once-per-room, not every five seconds. The flat 350 check is NOT redundant with the floor: the floor is configurable and is inert when maxmp is unknown. **The once-per-room stamp is written at SEND time**, so a refused cast burns the room; the Apostate cast has a visible line (trigger 782 -> `ataxiaBasher_gravehandsUp`; matched on its FIRST-PERSON OPENING "You mutter words of death and decay..." since v4.7.351 -- the original fragment began at column 88 of a 148-character line and the server wrap went straight through it, so the confirmation never arrived and every room was cast twice), so an unconfirmed summon retries ONCE after `GRAVEHANDS_CONFIRM` 6s, per room. The Infernal is excluded from that retry by name -- TYRANNY's confirmation line was never captured, so "unconfirmed" would be its permanent state and it would re-cast every few seconds (the v4.7.148 essence burn). **That line does NOT latch the boon**, unlike the belch's: the base ability prints it with or without Army of the Dead, and a wrong latch costs 1.5% essence + 350 mana in every room after it -- the BOONS row (`mnemosyne/039`) and the claim line own that fact. Both lines are highlighted `cadet_blue` (belch goldenrod, soulstorm medium_orchid); the summon line WITHOUT the boon's "chill of the grave" line is the tell that the hands went up and the boon did not.

**GRAVEBORN -- gravehands in EVERY room (v4.7.348, user: "We need to ensure we gravehands every room to maximize this").** The combo boon (`mnemGraveborn`; rare / Offence / no echo; unlocked by **Army of the Dead + Maliceborn + Necrotic Aura**): *"While standing in gravehands, your attacks will command them to ravage your enemies, damaging all denizens in your location. This can only trigger every 15 seconds."* The crowd gate existed because the summon was ONE AoE hit; Graveborn makes the hands an ENGINE that fires every 15s for as long as we stand in them and swing, so a room we skip is an engine we never built. Three gates move with the boon, and all three had to, because any one of them silently skips a room: **denizens 2 -> 1**; **essence floor 20% -> 10%** (Graveborn is unlocked BY Maliceborn -- "slaying a denizen will now restore 5% of your life essence" -- so holding the combo means holding the refund); **mana floor 40% -> 25%**. LOWERED, NEVER WAIVED -- mana is the curing pool, and an explicit `infTyrannyAt`/`infEssenceFloor`/`gravehandsManaFloor` still beats the boon both ways. Wired in all five places a boon flag must be (BOON_FLAGS, run start, confirmed run end, claim line, BOONS row `mnemosyne/098`) plus the combo recipe. **NECROTIC AURA WAS INERT ON THE APOSTATE TOO** -- the identical v4.7.347 defect, found by reading what Graveborn is unlocked by: `ataxiaBasher_infDeathaura` is class-agnostic (DEATHAURA is a Necromancy defence) and only the Infernal round ever called it, so an Apostate on the combo path held a required component that did nothing. It now rides BOTH Apostate branches -- raising a defence is not an attack. **Two for two: when a helper is named for one class but its body is not, the name is not the gate, the CALL SITE is.**

**OUR BAALZADEEN WAS READING AS A SWARM (v4.7.348, user: "the denizens in the room should not count our Baalzadeen as Apostate! It is thinking it is a swarm").** `baalzadeen` and `falcon` have always been in the DEFAULT `ownDenizens` list -- which only runs when `ownDenizens` is nil, i.e. a fresh install -- while the backfill loop beside it, whose entire reason for existing is that "existing saves keep the old default", carried only `ashbeast` and `hyena`. So no existing save ever got them. The cost is not that the pet gets hit: `isOwnDenizen` is what `M._denizenCount`/`M._roomHasDenizens` filter through, so a missing keyword INFLATES THE SWARM COUNT, and that threshold fires the pull, the funnel and the icewall -- one pet beside two denizens reads as three, the default threshold exactly. Both are in the backfill now with a one-time echo. **A seeded default and a backfill are two different lists and only one runs for an existing user; adding to the seed alone ships a fix nobody receives.**

**PSION BOON KEEPERS (v4.7.349, user: "Psion is another class we need to add").** Two of the three pasted boons pay out only while a DEFENCE stands, which makes them keepers rather than attacks -- and ENACT costs EQUILIBRIUM (2.30s), the channel `psi transcend`/`enact wrath` already ride (not idle beside a weave: the weave waits for it, v4.7.553, `kb/mechanics/balance-and-queueing.md`, "An equilibrium rider is not free") (the round sent `enact roth` -- the BOON's name -- until v4.7.360, so the heal never fired). `ataxiaBasher_psionEmulationKeepers(sp, rothFired)`: **Razor Clarity** (`psionRazorClarity`, +50% damage / +2% crit) keeps `clarity` via `enact clarity`; **Bloodletter's Fury** (`psionBloodletter`, weaves become unblockable, +50% base damage, 20% faster balance) keeps `rupturesight` via `enact rupture`. Commands and defence names are all confirmed, never guessed -- the two ENACTs are the package's own `emulation/004`/`005` aliases, both defence keys are already in `ataxiaTables.defences`, and the boon text names `rupturesight` itself. **THE HOLDS DIFFER DELIBERATELY** (clarity 12s, rupturesight 4s, `ataxiaBasher.psionKeepHold` overrides both): rupture's ability text is "your next three blows shall all deal significantly increased bleeding", which may make `rupturesight` a CHARGE rather than a lasting defence -- the keeper does not need to know, since it reads gmcp every round, so the uncertain one just gets the shorter anti-spam guard. They ride the shielded round too (raising a defence is not an attack). **ONE EQUILIBRIUM ACTION PER ROUND (v4.7.351):** roth, then psi transcend, then ONE keeper, RUPTURE FIRST -- v4.7.349 chained `enact clarity;enact rupture;`, and the second ENACT was refused while its hold was stamped as sent (the test asserted the collision as correct). The keepers take `eqSpent`, not just `rothFired`. Both keeper holds and the transcend hold are TIMESTAMPS (`ataxiaTemp.psionKeepAt[def]`, `psionTranscendAt`), not flags cleared by a tempTimer -- a lost timer wedged a keeper off for the session. **[REVERSED v4.7.356 -- shatter goes out ONLY at full transcendence, free, first in the round; user: "you keep using Psi shatter when we should be using weavings. Therefore, we should only use PSI Shatter when at 100 transcendence! PSI Shatter target;Weave deathblow target". The paid shatter below held every weave back: the queued round needs eq AND balance, and weaves build transcendence. What follows is v4.7.352's reasoning, kept for the record.]** **PSI SHATTER IS THE MAIN EQUILIBRIUM TOOL (v4.7.352, user: "Psi Shatter is the main tool to use unless we have other boons with full transcendence").** AB 2750: `PSI SHATTER <target>`, works on denizens, **3.10s of equilibrium** -- it was only ever sent at FULL transcendence (where it is free), and the user's log had it at 12,992 (Mindbreak) against deathblows of ~900-1,900. Equilibrium order: roth > psi transcend > ONE boon keeper > **psi shatter**; never shielded; rides a secondskin round. **At full transcendence the free shatter goes FIRST in the chain (v4.7.353)** -- it costs no equilibrium but REQUIRES equilibrium and balance to execute (user: "it does need EQ and Balance to execute but costs no EQ. Just requires it"; the wiki's "while off equilibrium" is wrong), so anything ahead of it that spent equilibrium would leave it none. With nothing else wanting equilibrium, the paid shatter followed it (v4.7.353-355; gone in v4.7.356 -- the round today is just `psi shatter <t>;weave deathblow <t>` at full transcendence and the weave otherwise). **PSIWAVE (v4.7.355, `psionPsiwave`)** swaps it for `psi radiate` (AB 2714, no target; with the boon it deals magic damage to every denizen) in `psionTranscendSpend(sp)` (v4.7.355 had a separate `psionEqAttack`, folded in v4.7.356) -- user: "When we have this boon please use this instead of shatter"; unconditional, over Mindbreak too. A keeper that fires now MARKS the round (`eqSpent`) -- before, it did not, which would have chained keeper + shatter (caught by the tests on the first run). The full-transcendence spend is `psionTranscendSpend(sp)` in basher/002 -- the one place a future boon changes it. **WRATH, NOT ROTH (v4.7.360).** The emergency heal is `ENACT WRATH` (AB 2739, 1.30s eq, below 50% HP, every 3 minutes, grants clarity + rupture); the round sent `enact roth` -- the Mnemosyne boon's name -- from the start, so it never fired, and every test asserted the wrong command. The **Roth** combo boon (Razor Clarity + Bloodletter's Fury, `psionRoth`) makes it 75% HP on a 30s cooldown. Lockouts (user, v4.7.361): 120s normally, 30s with Roth. **Rupture (v4.7.361)** is tracked from the game's lines -- up/already (psion/007) stand the Bloodletter keeper down, the down line (psion/008, "Distractions reassert themselves...") clears the belief and the hold so the next round re-enacts; the belief expires after 20s. Wrath is still stamped at BUILD -- a replaced round loses it for the lockout -- until its game line is captured. **Mindbreak changes no rotation** -- it multiplies the one free shatter per full transcendence. **EARTHQUAKE (v4.7.357, `psionEarthquake`)**: `enact upheaval` (AB 2730, 2.30s eq; "deals significant blunt damage to all denizens in the location when it summons rubble") rides on the equilibrium nothing else took -- after roth/transcend/keepers, after the free shatter, beside the weave -- via `ataxiaBasher_psionUpheaval(sp, eqSpent)`; only with 2+ denizens (`ataxiaBasher.upheavalAt`), at 50%+ HP, unshielded, because its rubble blocks OUR exits too. Costs a deathblow round 0.10s. Leaving over rubble is a slow clamber, so `M.onClamber()` (008, trigger mnemosyne/104) re-arms the explorer's pending move timeout for `CLAMBER_GRACE` (10s) once per move -- the 5s timeout used to re-send the step and could condemn a real exit. **PROPHET OF CREATION (v4.7.358, `psionProphet`)** -- foresight works on denizens and makes the next attack against us miss -- was latched only in v4.7.358 and is USED since v4.7.359: `ataxiaBasher_psionForesight(sp)` opens the round with `psi foresight <target>` (user: "No tree or shield that is optional") whenever it is off cooldown and the target is at 50%+ HP -- a foresight that does not come true stuns us, and against a denizen that means a target that dies before it swings. The cooldown is stamped by the CAST LINE (psion/005) and the refusal retries in 5s (psion/006); the build only takes a 2s in-flight hold, because a rebuilt round replaces the queued one and a build-time 30s stamp would lose the dodge. Free per the user; a test pins that the round is unchanged by it. First in-game test: the prediction is simply the denizen's next attack ("Your prediction comes to pass, and you effortlessly avoid the attack from <denizen>."), true in under 0.3s, no stun; about a 30s cooldown (refusal: "Your mind has not yet recovered enough to pierce the fabric of time once again."); the open question is a denizen that dies or never swings. **The round is re-queued the moment transcendence fills** (`ataxiaBasher_requeueNow`, genrunning/004, called from `psion/002` only on the change to 100): the round is rebuilt on prompt/vitals events behind a 0.3s anti-spam flag, so the "achieved transcendence" line could land after the last rebuild and the stale entry fired without the free shatter -- the user's "behind one attack". It clears that flag for one call and goes through tryAttack's normal gates; with no target it does nothing.

**THE TRANSCENDENCE DECAY LINE COULD NEVER HAVE MATCHED (v4.7.349).** `psion/001_Transcendence_Set` watched both directions with `$`-anchored patterns. The decay line ("Your inaction causes the harmonisation of your body and mind to falter: you are now only N percent of the way to transcendence.") is **128 characters**; Achaea wraps server-side at ~114, so it arrives in halves and an anchored pattern cannot match it. The BUILD line is 94, fits, and matched fine -- which is what hid it: **transcendence counted up and never came back down**, so `ataxiaBasher_psionBashing` kept sending `psi shatter <target>` believing it was at 100 when the game had taken it away. Both patterns now stop at the captured number (keeping only `^`), and "Your body and mind are no longer in harmony." -- the bottom of the ladder, previously unwired -- zeroes the counter in trigger 003. **The fix created a display bug (v4.7.351):** `deleteFull()` gags the first row and only deletes the next if it is a prompt, so the tail "transcendence." was left alone on screen every tick; `psion/004` gags it, but only within a second of `psion/001` firing (`ataxiaTemp.transcendLineAt`). **An anchored pattern is a bet that the line is short enough, and the lines that break it are exactly the informative ones** (v4.7.286 reached the same lesson from the other side: there the answer was a fragment, here it is stopping before the wrap).

**A RELOAD NOW BRINGS EVERY BOON BACK (v4.7.350).** Boon flags are bare globals, so a reimport clears them; `M._relatchBoons` sends `boon claimed` once per run so the rows (`<name>  <echoes>  <rarity>`) can re-latch what we own. `M.BOON_FLAGS` documented itself as latched from "the BOON CLAIM ... and the BOONS list (on demand, and after a reload)" -- **only the claim half was ever wired**. The generic row trigger `mnemosyne/013_Boons_List_Row` learned, recorded, coloured and annotated every row and never called `latchBoonFlag`, so a boon returned after a reload only if it ALSO had a hand-written row trigger. 15 of the table's 20 did not -- including Dead Breath and Deathtempest, so a mid-run reimport silently stopped the Apostate's belch and soulstorm (and Dead Breath cannot self-rescue from its boon line, because the belch that prints it never fires without the flag). The row trigger now calls `latchBoonFlag(name)` -- **only while `ataxiaBasher.inMnemosyne`** (v4.7.351: only one of the twenty consumers, Sharp Mind, checks for itself, so a list printed outside a run would have armed the belch and soulstorm for ordinary bashing; the wade-status trigger sets the flag before the re-latch is sent, and the per-boon rows 098-101 carry the same gate). **Run start now calls `M.clearBoonFlags()` too** (v4.7.351) -- it had cleared only a hand-written list missing 13 of the 20. Safe because the pattern requires an echo count AND a rarity word -- the offer screen's `Name:   description` rows have neither. **When adding a boon to `BOON_FLAGS`, no row trigger is needed any more** -- a test feeds a row for every name in the table and requires every flag back. Panoply (the user's prompt for this) was never affected: it has its own row trigger, and `weave flurry` has replaced `weave deathblow` under it since it shipped.

**A TRIGGER PATTERN MUST FIT ON ONE WRAPPED ROW (v4.7.351).** This user's Achaea wraps server-side at **119-124 columns** (measured from the break points in their pastes), so a long line reaches Mudlet as separate rows and a pattern that runs past the break -- or a fragment that straddles it -- can never match, silently. Three triggers from one week did exactly that (782 gravehands confirmation, 779 belch fouled, 780 soulstorm landing for long mob names) plus the highlights for all three. **Match an EARLY phrase of any line near or over ~110 characters; for a highlight, add a short anchored tail `^.{0,60}<last words>\.$` so the wrapped row is coloured too.** Chat pastes arrive UNWRAPPED, so a paste is not evidence of the line's length. Two guards: `tools/check_wrap.py` (CI) fails any pattern whose shortest match is wider than 118 columns (6 pre-existing allowlisted since v4.7.419; a stale entry fails the check), and `tests/test_trigger_wrap.lua` + `tests/trigger_lib.lua` catch the straddling class the lint cannot see -- they wrap known lines at 100/119/124 and run the trigger's REAL patterns per row, through an evaluator that raises on any regex shape it cannot judge. **Assert on the PATTERN, never on the file text** -- after the first fix, 782's old test still passed on the comment explaining the fix.

**THE GAME NO LONGER SPLITS LINES: `CONFIG SCREENWIDTH 0` (v4.7.441).** The user set it on 2026-10-22
("You have set your screen width to 0, which should disable wrapping completely") and it is now a
saved setting, `ataxia.settings.screenwidth` (default 0), sent at EVERY login (`login/001`) and by
`aconfig screenwidth <width|off>` (`configs/029`; `off` = `false`, never sent). Mudlet wraps the
display only, so a trigger sees the whole line, and the 145 allowlisted long patterns match again. The
one-row rule above STAYS as defence in depth: a width other than 0 -- set by hand, or by another
client on the same character -- brings every one of those misses back, and new patterns must still pass
`check_wrap.py`. Evidence that settled it: a highlight coloured BOTH screen rows of the Rampage proc
line, which only a whole line can do.

**THE GAME PRINTS EACH COST: `CONFIG SEEBALANCES YES` (v4.7.470).** It is a saved setting,
`ataxia.settings.seebalances`, **default off** until the user reports that the extra line breaks nothing. When
on, it is sent at EVERY login (`login/001`) and by `aconfig seebalances <on|off>` (`configs/032`; `off` is never
sent, and the game keeps what it has, so the user's own character already has it on). The game then prints `Balance used: 2.8s.` and `Equilibrium used: 3.40s.`, so every fight log
holds the true costs (`kb/raw/live/seebalances_2026-11-01.txt`). It adds a line after each spend, so a
trigger that acts on "the next line" can see that line instead (`docs/plans/timing-probes-2026-11.md`).

**A SERPENT ROUND CAN SEND ITS ATTACK FIRST: `aconfig serpent attackfirst <on|off>` (v4.7.479).** A saved setting,
`ataxia.settings.serpentattackfirst`, **default off** (`002_Check_For_Any_Missing_Variables.lua`), set by the alias
`configs/034_Serpent_Attack_First.lua` (no argument shows it). On, `serpent/002`'s `buildRound` sends the attack as the
round's first command: a wield goes before it only when GMCP shows the weapon is not in hand, a raw `stand` only when
prone, and an equilibrium step the offense puts before the attack (suggest, seal, hypnotise) stays before it. Purge, the
adder order and combatQueue's commands go after it. Why: in the 2026-11-07 spar the game answered a send's second and
later commands about 0.09 s after the first, so an attack behind six commands landed about 0.12 s later on our clock.
Whether that is our side or the server pacing its output is open (`kb/CONFLICTS.md` #69); a spar with it on settles it,
which is why it is off by default. The setup wizard's combat page shows it (`020_Setup_Wizard.lua`:760), and
`levi setup guide core` entry 16 explains it. A Serpent fight log's header has ` | serpent attackfirst on|off` just before its last field, ` | rounds raw|alias`.

**A STATE trigger whose target NAME falls after the wrap reads it from the following rows (v4.7.419-420).**
An early fragment drops the name, and recording on `target` instead would record a spell cast at anyone
else. `general/022`'s `withName` and the four emanation triggers (`enamation/001-004`) read up to two more
rows, one at a time, with `tempLineTrigger(1, 1, ...)`, and keep their name check (the highlighting/071
idiom, used to record). **When the name sits MID-sentence** (the fire, air and earth emanations), join the
rows until the sentence closes, read the name with the old pattern's tail, and stop at the first closed
sentence so no reader stays armed. `check_wrap.py` reads patterns FOLDED across YAML lines since
v4.7.436 (`kb/CONFLICTS.md` #2).

**A fragment that ends before the name matches DENIZENS too (v4.7.420).** A whole-line strike pattern ending
in a one-word `(\w+)` name never matched a multi-word denizen; cut to an early fragment, it can (`calls/008`
and two of `gags/001`'s fragments still read a one-word name). A body meant for PvP then needs the PvE test
the basher's own triggers 337/338 make: `if type(target) ~= "string" or (ataxiaBasher and
ataxiaBasher.enabled) then return end`. Without it `gags/001` would hide our own strike lines while bashing,
and 166 would clear the PvP target's shield on every basher shatter round.

**MOUNTJUMP RECOVERS BOTH WAYS (v4.7.351).** "You have no mount on which to jump." (705) now re-sends a recorded MOUNTJUMP as `leap` (`ataxiaBasher_jumpRefusedOnFoot`) -- a stale mounted belief (died in the saddle, mount killed, thrown by an uncaptured line) previously lost the escape. Both recoveries HOLD the send, still latching, while a tumble is in flight (`S.moveLocked`) or we stand in lava (`M.onLava` owns movement). `S.reset` clears the jump ledger; `ataxiaBasher_onDeath` sets the belief to UNKNOWN (nil) above its enabled-check. **The gravehands once-per-room record is cleared at each ripple** (`M.onRippleReset`) -- the tower reuses room numbers.

**Namespace:** `selfLimbDamage` (global). **Alias:** `slc`. **Files:** `self_limb_tracking/002-006`, `triggers/.../highlighting/027_Parry_Success.lua`, `aliases/.../slc/005_SLC_Toggle.lua`. PvE predictive layer (005, v4.7.109): `selfLimbDamage.denizenPatterns[name]` holds fixed swing cycles (e.g. the Mnemosyne axe-wielding revenant: right leg x2 → left leg x2 → torso x2) or, since v4.7.111, `{ fixed = "<limb>" }` for mobs with exactly one parryable attack (a steel-encased Death Knight = left leg, a ravager of the Infernal Legion = torso, an unbound frost elemental = torso, and v4.7.167 **an iron malagma = right arm** / **an invar malagma = right leg** — the iron malagma has two arm attacks to one head attack and broken arms REFUSE the SnB combination outright, so arms are the limbs gating the whole offence; `fixed` not `cycle` because neither arm line names a SIDE, so an unsynchronised cycle would guard the wrong arm half the time); `ataxia_denizenParryPredict()` parries the NEXT swing's limb, including the cycle opener before the first hit lands. Lives inside the **`bashing` parry mode** (v4.7.110), which auto-engages on `basher enabled` (saving the prior mode) and restores on `basher disabled` — ladder: pattern/fixed prediction → focus-follow (`lasthit`, 12s-fresh via `lasthitAt`, fed by perceive lines AND confirmed parries through `ataxia_parrySuccess`) → head default (head → right leg → left leg → torso); `manual` never hijacked, opt-out `slc bashparry off`. **The level-1 break line had NO handler until v4.7.167** (trigger `038_Limb_Broken_L1`, `^Your (left arm|right arm|left leg|right leg) breaks with a loud crack\.$`) — SLC captured both ends of the trio (`036_Limb_healed` → `ataxia_clearLimbDamage`, `037_mangled` → `SLC_broke`) but not the most common of the three. Because `ataxia_brokenLimbFound` only branches on the `damaged*`/`mangled*` families, a level-1 break never reset the accumulator: `selfLimbDamage[limb].damage` climbed past the real break, `ataxia_selfHitsToBreak` pinned at 0, the threshold latched `critical` forever, and every one-shot reaction latch (SSC priority, party callout, auto-shield cooldown) stayed set and never re-armed — and `computeThreshold` never returns `"broken"` for a limb at all (torso only), making `004_Defensive_Reactions`' `if threshold ~= "broken" then return end` unreachable for arms. The fix uses the GAME'S OWN FIRE TEXT, which names limb AND side, sidestepping the unresolved `crippled*` vs `broken*` vs `damaged*` naming split the codebase is genuinely inconsistent about. **Two refusal lines** are also wired (v4.7.167): `344_Broken_Arms` (which previously fired an unthrottled `diag` that nothing parses) and the new `345_Broken_Legs_Block` both roll back every owned rotation's in-flight replay, and the legs one also calls `M._disarmMove()` — its expensive victim is not a lost swing but the swarm escape ladder's `leap`, whose refusal was otherwise silent. The parry-success line ("You parry the assault to your <limb> with a deft maneouvre." — game spells it "eo"; trigger tolerates both spellings) is highlighted bold spring_green and feeds the tracker; parried swings emit no perceive line, so without that feed the system went blind exactly while the parry worked.

---

**Restoration to the arms before a Tekura's upper break (2026-12-17, the Monk class build)** (`defence/001_Pre_Apply.lua`,
`PLANS`, the arms row). The legs rule above is the first plan and is unchanged; the second puts `restoration to arms` on
when we face a Monk that is not Shikudo, both arms are one hit from a break, and the opponent model's `limbPace` (when it
has him) says he works on an arm. His torso wrench prones us only while both arms are broken and gives the bruised ribs
of a three-backbreaker kill (records 861, 868); an arm healed about 1 s after his upper break denies both. MODEL
(`tools/sim/tekura`, UNCHECKED): his six-limb route kills 1-2% of fights against it, 59-60% without. Prone on a bad leg
before a Tekura, `Algedonic.AntiTekura` (`algedonic_defense_1.0/003_Kill_Alarms.lua`) gives the worst leg the
`curing prioaff` slot. Facts and numbers: `.claude/classes/monk.md`, "Tekura adaptive round". Live checks 548, 549.

**Who is the Shikudo (review of 2026-12-17, `docs/reviews/rca-overnight-adaptive-2026-12-17.md` row 3).** The global
`shikudostance` is OUR form (the stance triggers `stances/001`-`006` set it on our own line, nothing clears it). It never
says who the attacker is: the attacker's class is `classDetect.state.attackerClass` ("Shikudo" only after a staff line).
`facingTekura` (Pre_Apply), `Algedonic.AntiTekura` and the two anti-Shikudo checks of `003_Parrying` read that class only
(`test_fx_def_review_2026_12_17.lua`). Open: `ataxia_shikudoParry` still picks the limb from `shikudostance`, our form, for
his form; no source of his form exists yet. The arms plan allows a Tekura who is not our target (the model records limb
hits only for the target; the decision log says so). The Tekura leg slot is released when we stop facing a Monk and gives
way to the dispatch window (head and throat). The Pariah raises are tracked in `ataxiaTemp.pariahRaised` and put back by
their cure, our death, `changed target` and a full affliction list (`Algedonic.pariahRelease`).

## After a class change: the profile is named, not raised (2026-12-21)

A class change empties the profile (`update_stuff/004`, `systemDefup("none")`). 3 s later `ataxia_classDefupNotice` (`deffing/002`) says `no defences raised for <class>: defup <name>` when the class is still the same, no `gowade` runs, we are not in the tower, no profile is up, and a profile is known for the class: the last one raised as that class (`ataxia.settings.defences.lastByClass`, written by `systemDefup` for the class that GMCP names, or for `ataxiaTemp.defupClass` when a game line named the new class first; `currentOf` beside it is the character whose profile is on, because one save serves every character of the Mudlet profile), else gowade's memory, else a profile with the class's name. Nothing is sent, and there is no setting for an automatic form (a defence costs balance and equilibrium, and a switch can be a hostile one). Test: `test_class_defup_notice_2026_12_21.lua`.

## AVOID, and the 60 s after a defup (v4.7.804)

SSC takes no priority for AVOID, so `ataxia_raiseAvoid` (`deffing/001`) sends `queue add freestand avoid <type>`: 15 s after a login, and on each
defup whose profile has `avoid`. Not when it is up, not on the PvE keep-list, and once per 30 s (ABADMIN 3260: a change once every thirty
seconds). With the basher on and denizens here it waits (a round's `queue addclearfull` would wipe it) and looks again each 31 s;
a send that did not bring it up is tried three times in all. The type is `ataxia.settings.avoidType`, else `physical`. A death takes the defence, and before v4.7.804 only a login raised it.

`defupFailsafe` (`deffing/002`) takes the defences that are not on keepup off the server's list 60 s after a defup. While the basher runs it
only looks again each 60 s: a hunt keeps the whole list, as in `gotDef`. After the hunt it gives the release's list 60 s more, to raise what is down. Test: `test_claims_2026_12_21.lua`.

## Icefisted: the tattoo touches wait (v4.7.773)

Icefisted ("This layer of frost prevents you from touching your tattoos", 15 s BASE, `kb/afflictions/database.md`) refuses
every tattoo: "The thick rime of ice covering your skin prevents your tattoos from activating." (`kb/raw/live/2026-12-19_icefisted_tattoo_refusal.txt`).
`ataxiaBasher_tattoosDead()` (basher/001) is true under it as under Rimewrought: the tracker's `icefisted`, or the refusal
line's stamp (trigger 827, 15 s), cleared by the expire line (trigger 828). Every tattoo touch gates on it: the basher's shield
and last stand, the mindseye keeper and round, the tower's tree and shield, SLC, the algedonic shield and tree sends, the Psion
lock (`ataxia_sendTattoo` / `ataxia_tattooFilter` drop only the touch parts of a command). They come back by themselves at
their next turn when the rime falls away. Blind with mindseye down and no tattoo working, `ataxia_blindCureTick` (deffing/007,
each prompt) applies epidermal to the head, at most once each 2 s. `ataxia_tattooKeepupTick` takes the kept tattoo defences (`ataxia_tattooDefenceNames`: the six of `deffing/004`) off the server keepup meanwhile and puts them back at 25 after. A list written meanwhile (`systemDefup`,
`ataxia_reapplyDefencePriorities`, `M.restoreTattooKeepup`) leaves them out through `ataxia_dropTattooDefences` (v4.7.804). Test: `src_new/tests/test_icefist_tattoos_2026_12_19.lua`.
