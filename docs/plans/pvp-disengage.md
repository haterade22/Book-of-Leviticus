# PvP: when to press, when to defend, when to leave

The maintainer (2026-12-17): "My biggest weakness in achaea pvp is not knowing when to be defense and even more when to
leave the room or fly or run multiple rooms to catch a break and recoup because I was losing the fight. Limb prep classes
have the advantage over momentum because they control the fight within the limb damage timers (3 minutes after hit to
reset damage fully if not hit or something like that)."

His standing rules apply: we cannot stop a class, only delay it while we keep our own kill. Every PvP offense works solo
and in a group (raids are most of his fights). Where our data disagrees with his knowledge, we say so with the source.

Status: steps 2, 3 and 4 BUILT (2026-12-18, unreleased), and of step 1 the facts that they need (`kb/classes/pursuit.json`). What was built and how it works:
`.claude/projects/defense/README.md`, "Defend or leave, and the leave key". Open: step 0, the rest of step 1 (the matrix columns, the limb timer), 5, 6, 7. Every count from the logs is UNCHECKED (not re-derived blind,
`docs/ai-includes/agent-brief.md`, "Numbers that back a decision"). Step 0 below re-derives them before any of them backs a
decision.

## 0. What the data says against the premise

1. **A limb reset timer exists. Its length is not known.** SOURCE: the developers named it in 2021 ("PREPME ... does not
   apply the limb reset timer", `kb/raw/announcements/old_classleads_2021.txt`:739), and in 2025 "Pending limb damage is now
   reset upon entering Oniar's arena" (`kb/raw/announcements/old_changes_2025.txt`:661). HELP 13.9 does not give it. The Announce post
   "Limb damage: please read" (announce 5582, 2024-07-15, public API, read 2026-12-17) says limb health is a flat value and
   does not give it either. "About 3 minutes after the last hit" is MAINTAINER and UNVERIFIED.
2. **No log we hold shows limb damage falling with time.** Every drop we found came from a cure, for example a restoration
   after the right leg reached 198% (ANOTHER PLAYER, `kb/raw/logs/2026-11-01_unknown_earthlord-vs-blademaster_loss_OwkA-G99.txt`:671-733).
   The loggers' own running totals did not fall after gaps of 71-87 s (ANOTHER PLAYER: Mystor's system,
   `2026-10-11_mystor_shikudo-vs-apostate_win_LcJC-rJ5.txt`:5801). Those totals are his system's sums, not the game's
   state. The game prints only the size of each hit ("you perceive that he has dealt 12.6% damage to your head",
   OURS, `kb/raw/logs/ours/2026-11-08_150356_Proficy.log`), so no log can show the timer directly. Scope searched: every
   file in `kb/raw/logs`. The sums of our own logs were not computed (step 1).
3. **Limb classes chase best.** Their skills carry the most pursuit and room hinders (section 2). In the one 1v1 death
   we logged ourselves, the Sentinel followed each of our three leaves within 1.6-1.9 s (OURS,
   `kb/raw/logs/2026-08-19_leviticus_blademaster-vs-sentinel_loss_Sentinel.txt`:1408/1431, 1858/1887, 2720/2737).
4. **The players themselves leave in order to reset afflictions and momentum, and not to reset limbs.** A Tekura player wrote
   that against momentum classes there is "no counterplay other than hit and run", to "lose some aff momentum" (classlead
   #392, rejected). A Sylvan's arcane power is bound to the room, so tumbling out resets it (classleads #118, #162). Shaman
   manaleech "risks getting none if opponent leaves" (#312). For a Pariah, leaving his sand costs him exposures
   (`.claude/classes/pariah.md`:423). Leaving also resets the opponent's timing: "Latency came 10.3 s later when the victim
   left first" (ANOTHER PLAYER, `kb/mechanics/foundations.md`, item 12).

So the data turns the premise around. Leaving pays most against classes whose build is bound to the room or to contact.
Against a limb class, leaving pays only by a route he cannot follow. What we gain there is a window to cure out of his
reach, because a restoration needs 4.0 s to heal a limb (OURS, `kb/afflictions/limb-damage.md`). Any timer reset counts
only if we can stay away for its whole length, and nobody has measured that length.

## 1. The fight-state read: PRESS, DEFEND, LEAVE

Signals that we already compute (a module that only reads, and never sends):

| Signal | Where | What it says |
|---|---|---|
| His kill route's progress on us | `kb/classes/kill-limbs.json` (route limbs and break rung), the self limb counter's per-limb damage and his last hit (`self_limb_tracking/`), `ataxiaOpponent.limbPace` (opponent-live branch) | how many hits until his kill; at his pace that becomes seconds |
| Instant-kill conditions met on us | kill alarms, `algedonic_defense_1.0/003_Kill_Alarms.lua` (`Algedonic.killBox` keys) | his kill is available now, which is late |
| Lock on us | `ataxia_lockStage()` 0-4 and `ataxia_canActive()` (`can(x)/003_Lock_breakers.lua`:317) | 2 = softlocked, 4 = truelocked with the breaker blocked |
| Attackers on us | `ataxiaDanger` (`misc_scripts/036_Group_Danger.lua`): attackers in 3 s | in a group this matters more than a single route |
| Our health and mana trend | prompt; the tower's "dying fast" reason in `ataxia_escapeOwnsEq` (`mnemosyne/009`:5510) | how fast we lose |
| Cure channels spent | tree, focus, salve (`ataxia_salveUsed()`), FITNESS | whether a defence is still possible |
| Our kill on him | V3 target tracking, the group lock engine (`ataxiaGroupLock`), each class's route state | what leaving would throw away |
| His habits | `ataxiaOpponent.clock`, `.habit` | his eat clock, his shield health |

Each signal becomes two estimates: **H**, the seconds until his kill, and **U**, the seconds until ours. H is the smaller of
two times. The limb part is the hits his route still needs, divided by his `limbPace`. The lock part is the time to the next
lock stage, from his landing rate. U comes from our class's route state.

- **PRESS** when U < H by a margin (`ASSUMED`: one of his attack cycles).
- **DEFEND** when H <= U and a defence can still stretch H. The defences are the class's "Delays it" rows
  (`kb/classes/dossiers.md`): parry mixed+, the restoration before a break, a shield against a kill a shield blocks,
  holding the tree before his lock, and switching to a class curing set.
- **LEAVE** when H is short (`ASSUMED`: H < 2 of his cycles + our leave time), DEFEND cannot stretch it, a leave is
  possible (section 2), and leaving costs him more than it costs us (section 3).

The simpler rule that we compare it with: LEAVE when one step remains in his route (all route limbs but one are one hit
from a break, or the lock stage is 2 with no breaker ready) AND our kill is not within N s. This rule fires one step
earlier than a kill alarm. That matters, because by the time an alarm fires we usually cannot move (section 4).

## 2. LEAVE options and what blocks them

| Option | Needs | Blocked by (kb) | Cost |
|---|---|---|---|
| Walk | standing, legs not out, an exit | prone, both legs out (`S._legsOut`, `mnemosyne/009`:763); webbed, entangled, transfixed, impaled, paralysed, bound (`FLY_BLOCKERS`, 009:5997); room hinders (below) | ENGAGE gives a knight a free strike when we leave (Discipline/Dominion/Valour/TwoArts ENGAGE, `kb/classes/abilities.json`); a failed leave costs 0.85-0.98 s of balance (ANOTHER PLAYER, `foundations.md` item 12) |
| Tumble | one leg out is allowed (009:765) | the binds above; traps (the noose in ANOTHER PLAYER, Tabethys's Sentinel log 7015-7028) | about 5 s from start to out (ANOTHER PLAYER, `2026-11-01_unknown_earthlord-vs-blademaster_loss_OwkA-G99.txt`:2372-2435) |
| Fly (wings, ring, duanathar) | `S._canFly` (009:6007): not underwater, not bound | Pestilence ECLIPSE; Noxtra card (no flight for 3 min, `kb/items/cards.md`); pulled down by GEYSER, EDUCE LEAD, FLAIL TENTACLES, butterfly bomb; Serpent fear ("cannot leave the ground", ANOTHER PLAYER, Claes's Serpent log 3798) | none if he cannot follow: Tabethys flew at 1,433 health, Haeron did not follow, and she healed to full (ANOTHER PLAYER, `2026-12-16_tabethys_infernal-vs-sentinel_loss_0qM6svmi.txt`:7376-7421, full health again by 8835) |
| Several rooms | the above, again in each room | his pursuit (below) | our own lock on him decays too |
| Wall and tumble (icewall, stonewall) | a wall in hand | walls can be broken (Sagas RECKONING, Necromancy CHILL on firewalls) | the maintainer's example of a defender against a Tekura |
| Class escapes | Serpent EVADE (loses followers), Jester SOMERSAULT (webbed or paralysed), Bard Sagas HAIDAR, Woe KHALAS (5-10 s immune to room hinders), the crumpled map (`lvmap`, the player's own key) | each one's own | `kb/classes/abilities.json` per ability |

**His pursuit and his hinders** (from `kb/classes/abilities.json`, WIKI grade; in-game AB wins):

- Gap closers and pulls: Tekura JPK; Bladedance HOUND; Pranks HANDSPRING; Subterfuge SHADOW and YANK; Shindo SHADOW;
  Skirmishing BTHROW AXE (pulls from a nearby room) and GRAPPLE (the Sentinel leaves or follows on balance,
  `.claude/classes/sentinel.md`:469); Apostasy DEMON BECKON; Spirituality ANGEL BECKON; Puppetry and Vodun SUMMON and
  TRAVEL (doll); Telepathy MIND TRAVEL (needs a mindlock); Aeonics PREEMPT (he moves first); Metamorphosis TRACK and
  PURSUE; Alchemy DISPLACE; Sublimation GRAVITYWELL; Charnel ARISE and CONGREGATION (on sand); Devotion PILGRIMAGE.
- Room hinders: Necromancy GRAVEHANDS; Anathema TENTACLES; Devotion PIETY; Groves WILDGROWTH; Aeonics DISTORT; Shindo
  BLOCK; Runelore ISAZ with ENGAGE; IMPALE (every knight, Skirmishing); Tarot HANGEDMAN and TOWER; Woe INFERNO
  (firewalls); Spiritlore ICEFORT; Crystalism TREMORS and Emulation UPHEAVAL (rubble); Metamorphosis ICEBREATH ground;
  Striking HAMSTRING; Woodlore traps; Airlord pressure ("You struggle to move", ANOTHER PLAYER, Claes's Airlord log 1488).

## 3. Per opponent class: when leaving pays

| Opponent | What his kill needs from the room | His chase | Verdict |
|---|---|---|---|
| Sylvan, Pariah on his sand, Shaman (manaleech) | arcane power bound to the room (#118, #162); sand exposures (`pariah.md`:423); contact | Sylvan Groves; Pariah ARISE and CONGREGATION only on sand | **Leave pays most.** Leave toward rooms that are not sand and toward indoor rooms (darkshade ticks only outdoors, `pariah.md`:423) |
| Serpent, Apostate, Shaman, Jester, Occultist (affliction lock) | new afflictions need him in the room; the ones already on us stay | Serpent is the best chaser (SHADOW, YANK, EVADE, PINSHOT); Apostate BECKON; Shaman and Jester summon a doll or puppet to them | **Pays before the lock** (lock stage 1 or lower, while we can move). Once we are paralysed or truelocked it is blocked, which was 8 deaths (UNCHECKED). A doll pulls us back, so leave is advice only once the doll is known |
| Runewarden, Paladin, Infernal, Unnamable (knights; since 2026-12-18 the advice offers the walk and names the free strike) | prepped limbs; IMPALE, DISEMBOWEL, PULP | ENGAGE free strike, IMPALE, ISAZ (Runewarden), GRAVEHANDS (Infernal), TENTACLES (Unnamable), PIETY (Paladin) | **Rarely.** DEFEND first (parry, restoration before the break). Leave only by air, or before the double-break window |
| Sentinel, Druid | limbs (SKULLBASH, EMBRACE) | GRAPPLE, BTHROW, traps, TRACK and PURSUE in morph; Druid WILDGROWTH | **By air only.** On the ground he followed 3 of 3 times in 2 s (OURS). By air he did not follow (ANOTHER PLAYER, Haeron) |
| Monk Tekura and Shikudo, Blademaster | six-limb or head prep (BACKBREAKER, DISPATCH) | JPK, HOUND, Shindo BLOCK and SHADOW, MIND TRAVEL | **Rarely.** DEFEND: restoration and mending between throws, standing up at once (dossier rows). A wall and a tumble against a Tekura is the maintainer's own example |
| Depthswalker, Priest, Earthlord, Airlord (a kill at a threshold) | a mana or health threshold, a mangled head, pressure 6 | PREEMPT and DISTORT (Depthswalker); Airlord pressure blocks movement | **Leave early,** when the threshold comes near and before the hinder lands. The kill alarm is the late signal |
| Psion | unweavings that rise by themselves (4.0 s a level, OURS), FLURRY under asthma, the bloodfire lock on a bleeding target | LIGHTBIND ("works 1 room away", `.claude/classes/psion.md`); she arrived after 22 of 22 of our leaves, median 1.6 s (OURS, `kb/combat/fights/2026-12-17_leviticus_serpent-vs-psion-veera_three-losses.md`) | **Rarely; DEFEND.** Cure asthma under a rising spirit, a shield against FLURRY and EXSANGUINATE, haemophilia down. A leave only right after lightbind fades, and two rooms (player text, UNVERIFIED) |

A group (raid) changes the verdict. With two or more attackers on us, any route gets faster. The cost of leaving is that
the raid loses a player and its target. The best move is to leave toward our own side, and to call it, rather than to run alone.

## 4. Evidence from the logs (UNCHECKED: from one agent's reading, not yet re-derived blind)

Scope: the 48 `*.txt` files in `kb/raw/logs` and the 26 in `kb/raw/logs/ours`, read 2026-12-17. The other players' deaths in
the raid logs (about 190 slain lines) were not judged one by one.

- Deaths of the logger in PvP: 4 OURS (the Sentinel 1v1, and three raid deaths: the Runewarden Ada on 2026-12-02, Akri the
  Depthswalker on 2026-11-03, and Crixos on 2026-10-27) and 12 ANOTHER PLAYER. UNCHECKED.
- A moment where leaving would have reset the threat: 3 (the Earth Lord against the Blademaster, Mystor against the Shaman,
  Tabethys against Haeron). UNCHECKED. In each the moment came before the first break or the paralysis: the first 17 s,
  before the first leg break, for the Earth Lord, and until 99 s before his death for Mystor (ANOTHER PLAYER, UNCHECKED).
- Leaving was blocked in 8: by paralysis, impale, prone, broken legs or fear. UNCHECKED. This is why the trigger must fire
  one step BEFORE a kill alarm.
- Leaves: 3 OURS, all followed within 2 s. 7 by other players worked in full or in part. UNCHECKED.

The five best examples:
1. `kb/raw/logs/2026-12-16_tabethys_infernal-vs-sentinel_loss_0qM6svmi.txt`:7376-7421 and 10690. She flew at 1,433 health,
   was not followed, and healed to full. She died after she came back. The leave worked; the return lost.
2. `kb/raw/logs/2026-08-19_leviticus_blademaster-vs-sentinel_loss_Sentinel.txt`:1408-1431, 1778-1887, 2600-2737 (OURS). One
   leap and two tumbles, each followed in 1.6-1.9 s. The axe went on landing (14.7% each), and we died at 2819.
3. `kb/raw/logs/2026-11-01_unknown_earthlord-vs-blademaster_loss_OwkA-G99.txt`:49-465, 2372-2440. A leg-prep route broke the first
   leg 18 s in. After that the victim was prone 12 times, and his only tumble, started while impaled, was followed.
4. `kb/raw/logs/2026-11-01_unknown_earthlord-vs-sentinel_loss_JDvzR7j7.txt`:1852-2011. He writhed free of the impale and tumbled
   out. The Sentinel did not follow. The guards killed him at 3202.
5. `kb/raw/logs/2026-12-16_tabethys_infernal-vs-priest_loss_Sm5kTj7i.txt`:6221-6354. She was prone from 6221 and her tumble came
   too late. The Priest arrived 18 lines after she got out.

The raid death of 2026-12-02 (Ada): the group danger warning at 50% would have come 0.65 s before the end, not 14 s as this
page said until 2026-12-18 (`.claude/projects/defense/README.md`, "Group danger"). So the group trigger of step 4 is 75% with two on us.

## 5. What the system should do

**Recommendation: an advisor, plus one key that leaves.** The state read shows a banner (`Algedonic.killBox` style), records
the reason in the decision log (`ataxiaWhy`) and plays one sound. A single alias (`leave`) then sends the best leave move
that is possible at that moment, as one line with a bounded hold of the dispatcher (Trap Sheet: `queue addclearfull`).
Nothing leaves without the key.

Why not auto-leave:
1. The maintainer's rules give the escape to the player: `ataxiaDanger` ("We do not leave by ourselves ... The player
   decides") and the crumpled map, which is the player's own key (`can(x)/003`, the map echo).
2. A wrong leave costs a lot. It costs a balance (0.85-0.98 s, ANOTHER PLAYER), a knight's free ENGAGE strike, and the lock
   we have built on him.
3. Nothing is validated yet. No fight has run the kill alarms (`.claude/projects/curing/README.md`, "KILL ALARMS"), and H
   rests on the limb pace, which has been measured in one fight.

Why not do nothing: the maintainer names this as his biggest weakness. In 8 of the deaths the move came too late
(UNCHECKED). A signal one step earlier, with a reason, is cheap and fully reversible.

Against the simpler rule (a kill alarm and no kill within N s): it fires when the kill is already available, and that is
exactly when leaving is blocked. Stage 1 therefore ships the "one step before" rule from section 1, and stage 3 decides
whether the H/U race replaces it, by its score on the logs.

**Solo**: a banner, the reason, the move (walk, tumble, fly or a class escape) with the blocker named when none is possible,
and the DEFEND switches when DEFEND is the state.
**Group**: the same, folded into the existing group danger warning (2 attackers and 50% health) with the earlier trigger,
plus one party line: `LEAVING <dir>: <reason>`, or `PEEL ME` when no leave is possible. In a raid, leaving toward our own
side and calling it beats running alone.

## 6. Simulator plan

No simulator has rooms today. `tools/sim/fight.lua`, `tools/parry_sim.py` and `tools/opponent_model.py` all assume one room.
The plan is a small driver, `disengage_sim.py` (new, in `tools/`), that changes no frozen file:
- **Limb side**: `parry_sim.py`'s routes and his policies. Add a leave at state X: he has no contact for W s. W comes from
  his pursuit delay D (OURS 1.6-1.9 s for a Sentinel on the ground; none by air) plus our stay. During W we cure: one
  restoration every 4.0 s on the route limb. A reset after T s (swept: none, 60, 180, 240) stands in for the unknown timer.
- **Affliction side**: `opponent_model.Opponent` or `fight.lua` through `tools/theorycraft.py`, with an interval with no
  attacks: our curing runs and his does not add.
- **Group side**: `tools/sim/group/group_sim.py` with our seat removed for W s. What does the raid lose?
- **Scenarios**: Sentinel leg prep, leave on foot or by air; Tekura backbreaker with JPK; Serpent at lock stage 1 and 2
  with SHADOW; a Pariah on and off his sand; Bard crescendo; the 2026-12-02 raid death.
- **Score**: time to his kill and time to ours, staying against leaving, at each X. A leave "pays" when his time grows by
  more than ours.

## 7. Build plan

| Step | Tier | Work | Test | Live check |
|---|---|---|---|---|
| 0 | Haiku/low | Re-derive the section 4 counts blind (`tools/repeats.py run --control rederive`) | the tags pass `tools/repeats.py tags` | none |
| 1 | Sonnet/medium | Facts: pursuit, hinder and grounding columns per class in `tools/kb_threat_matrix.py` (from `abilities.json`); a `kb/CONFLICTS.md` row for the limb timer; check our own logs and the wade logs for a natural experiment (hits on one limb, a pause with no salve, then a break earlier or later than the sum says) | the generator's test | the timer spar (below) |
| 2 | Opus/high | `ataxiaFightState`: a module that only reads, gives PRESS, DEFEND or LEAVE with a reason, the "one step before" rule first, and H/U behind a switch | replay every filed log; break-back for each signal | the banner seen in one fight |
| 3 | Sonnet/medium | `ataxia_leaveOptions()`: reuses `S._bound`, `S._legsOut` and `S._canFly`, and picks walk, tumble, fly or a class escape; the `leave` alias as one line plus a hold | one test per blocker; the hold against `addclearfull` | one `leave` in a spar |
| 4 | Sonnet/medium | Advisor output: banner, `ataxiaWhy` record, one sound; the group fold into `ataxiaDanger` and the party line | `test_group_danger.lua` extended | one raid |
| 5 | Sonnet/medium | `disengage_sim.py` (new, in `tools/`) with the scenarios; its numbers registered in the gate `sim-sources` | its test `test_disengage_sim.py` | none |
| 6 | Haiku/low | A scorecard measure `leave_window` in `tools/pvp_scorecard.py` (`PROPOSED` first): the first LEAVE moment, whether we could move, and the seconds to death | the measure test | none |
| 7 | Opus/high | After 10 or more fights with the advisor: compare its advice with the outcomes, then decide whether one narrow auto case is worth it (fly when the opponent pursues only on the ground, health is low and nothing hinders us). This needs the maintainer's word | the scorecard trend | the PM session |

**What step 2 to 4 changed against this design (2026-12-18).**
- The key is `pvpleave`: LEAVE is a verb of the game (LEAVE MNEMOSYNE, LEAVE BED, LEAVE WILDERNESS).
- Wings go before the ring, and they need neither balance nor the end of a paralysis (`kb/mechanics/wings-escape.md`).
- A press while paralysed goes into the game's queue at once. The game runs it at the cure (OURS, two rows), so no send of ours
  has to wait for the cure.
- A Runewarden's broken head (dual cutting) is not "one step": a lock must follow. The first replay gave ten DEFEND lines in the
  532 s of 2026-12-16 for that limb alone; with the rule, five (OURS through the replay's model, UNCHECKED).
- The Psion signal is spirit 2 with asthma, one level before the alarm.

**What the review changed (2026-12-18, three reviewers and Gemini; the PM's rulings).** The whole behaviour is in the defence README.
- The first build said PRESS when a danger passed, which called him back in: that is EASED now.
- RECOVER after a leave; READY when 80% health and no lock piece held for 8 s with no hit of a player (ASSUMED). In the first tuning
  READY came 0.4 s before the next LEAVE of the 2026-12-17 Alchemist fight (OURS through the model, UNCHECKED).
- One box and one sound in 10 s (ASSUMED); a LEAVE inside that time is a quiet line, but for the first time that his kill is ready. A room with nobody of theirs raises no state.
- Two signals come one step earlier: two lock pieces with impatience, and an Alchemist's phlegmatic at 5, both with our class cure shut.
- Broken limbs alone are no ready kill: the record's other conditions (prone, a crushed throat) make the step from 1 to 0.
- Knights: `strike`, not `followed`. The only evidence is ENGAGE (one free strike, once engaged), so the walk is offered with its price.
- The hold judges every piece of a line, and the attack keys build no round: the first build read only the start of a line.

**What the second review changed (2026-12-18, two independent reviewers; the PM's rulings).**
- **PRESS is gone, and the H/U race with it.** In 65 filed logs it never fired (OURS through the model, UNCHECKED), so nothing showed
  that it helps. Both reviewers found greens that could kill: it hid a health signal of the same number of steps behind another one,
  and `hpperc` of GMCP can be the health of another creature than the player who fights us. Our side is the fact "he is locked" at the end
  of a line. Sections 1, 5 and 7 above keep the old design as history.
- DEFEND and LEAVE speak again when his kill is ready or the danger changes its kind: the second Veera fight had been silent from 55 s
  to the death at 87 s, and the first one at the truelock of 281.6 s.
- A limb route that only opens a lock (the Runewarden's head) is no signal of its own. To require that our class cure is shut was
  not enough: an Apostate has no class cure (`can(x)/003`), so the two boxes of 2026-12-16 (46.1 and 72.4 s) stayed. The lock signal
  sees the same lock with the cure read.
- (Follow-up, same day: one heavy blow of 15% of max health within 3 s that leaves us at 50% or less counts too, so 72% to 42% is no longer silent. Chosen on the replay of 65 logs: 10, 15 and 20% add no box at 50%; at 55% the box of 308.0 s of 2026-12-16 comes back, at 65% a box in a won and an unfinished fight (OURS through the model, UNCHECKED).)
- At half health a fall counts from 4% a second (ASSUMED), not 1%: the box at 311.6 s of 2026-12-16 was 47% at 3% a second, and the
  prompt said "Healthy" 2 s later.
- The knights' free strike is in our logs three times ("lashes out at you as you turn to flee"), and Arcturus came after us 5.1 s
  after one leave: Runewarden and Infernal are graded OURS in `kb/classes/pursuit.json`.

**The live check for the timer** (for `docs/live-checks.md`, through the PM session). First the cheap step: ask the game
(`HELP LIMB`, an `AB` search), and see whether we hold the reflex mallet (`INVESTIGATE <target> <limb>` shows a limb's damage,
Scholars talisman set, announce 5619). Then a spar in the arena, already inside, since entering an arena resets limbs
(`kb/raw/announcements/old_changes_2026.txt`:1133). A partner hits our left leg until about 60%, with no salves on our
side. We wait W s, then he hits until it breaks. If the break comes at the old sum, no reset happened in W. Try W = 60,
120, 180, 240 s. PREPME cannot do this test, because it skips the timer.
