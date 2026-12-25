# Bard

## Metadata
- **Type**: Base Class
- **Combat Style**: Affliction | Damage
- **Difficulty**: Medium
- **Lock Affliction**: Voyria (blocks immunity elixir sip)

## Skills
```
Composition: Song-based abilities and harmonics
Bladedance: Combat dancing with rapier
Sagas: Storytelling abilities and effects (default)
  -OR-
Woe: Alternative Cyrene-exclusive skill
```

## Specializations
```yaml
Sagas:
  description: "Default storytelling abilities"
  style: "Narrative-based combat effects"
  unlock: "Default for most bards"

Woe:
  description: "Cyrene-exclusive variant"
  style: "Alternative to Sagas"
  unlock: "Cyrene city exclusive"
```

**Our Bard (OURS, the maintainer's SKILLS output of 2026-12-16, saved in his Mudlet profile as
`classes_skills_2026-12-16.txt`, not filed in git):** class skills Bladedance, Sagas and Composition, all
Transcendent. He is a **Sagas** Bard: his kill is RECITE ENDBRINGER, not Woe's SLITH. Mini skills Constitution,
Thermology, Frost, Antidotes, **Fitness**, Galvanism, Philosophy, all Transcendent. So the offense below is built for
Sagas, and Woe (Salisa) is the opponent model: what a Woe Bard does to us. He HAS Endbringer: SKILLS shows Sagas at 100%, Transcendent (above). `AB SAGAS` is no proof: it lists every
Sagas ability, and the single AB says "Known: No" even for paean, which he uses (`.claude/AGENTS.md`, "AB's "Known: No" is not").

## Kill routes (all) (wave B1, 2026-12-17)

R7 of `docs/plans/all-classes-adaptive.md`: every route that ends in a certain kill, and each moment the round takes the
one whose kill condition is closest. The code: `bard.killRoutes()` (`bard/001_LeviBard.lua`, SECTION 8c) lists them with
a distance (MODEL: actions to the kill condition) and picks the smallest; `bardstatus` prints the line
(`closest saga_fill (saga_fill=2 saga_sunset=-)`), and each `zz`/`xx` round writes it into the decision log. Every route
of a Sagas Bard ends in the same kill, RECITE ENDBRINGER (`kb/raw/abadmin/sagas_endbringer_3201.txt`: "upon its final
word they shall be cast from this life", bypasses starburst, a channel faster with more crescendo stacks, 25 s of voice,
not usable paralysed); the routes differ in how the truelock (`bard.SAGA_GATE`) is reached.

| Route | Kill condition | Pieces and who gives them | Counters | Source | Status |
|---|---|---|---|---|---|
| `saga_sunset` | truelock, voice ready, we are not paralysed | impatience ONLY by the Sunset's head tonal (head + adjacent arm one hit from a break, SUNSET 3161); slickness by the arm tonal or ghazal; paralysis by paean or a back highsun; asthma by ode or a side torso jab; anorexia by the back torso jab (the post-Sunset fang + slike jab was dropped in wave B1) | restoration of head or arm (slickness blocks it), goldenseal for impatience, the channel broken, deafness (live check 261), Fitness and class cures (blockers below) | Salisa's two SLITH kills (`kb/combat/fights/2026-12-16_sprucebruce_vs-bard-salisa.md`); HIGHSUN 3165, JAB 3150, SUNSET 3161 | **built**: `zz` and `xx` chains. Wave B1 added to `zz`: the Sunset waits for its slot (`bard.sunsetNow`: the last side slot or a back slot, at most `bard.SUNSET_WAIT_SECS` = 6 s, MODEL), meanwhile the torso jab from the side, else the other arm unless it is broken or already prepped (`bard.sunsetWaitMove`; `xx` uses the same waiting move since the tier-1 review of 3c96cba22, where it flicked from any position at any crescendo); even preps of head and left arm (`bard.evenPrep`, also `xx`); the flick only at crescendo 0 from the front or back, at most every 6 s from our flick's line (`bard.wantFlick`, also `xx`); after the Sunset, with no Sunset buildable, the simulator's order (`bard.postSunsetMove`); the prosodion strip of a deaf target before the recital (`bard.deafStripRound`, also `xx`); no fang jab |
| `saga_fill` | the same | impatience already held (from the Sunset or an ally): the move that gives a missing piece from our position (`bard.FILL_MOVES`: anorexia by the back torso jab, paralysis by a back highsun, asthma by the side torso jab), the refrain the next piece | as above | the same records | **built** (wave B1): `bard.fillMove`, a branch of `zz` and `xx` before the Sunset |
| group truelock | the same, in a group | the engine's piece table `bard.GROUP_SPEC` (`bard/002`): the allies' pieces count through V3 and the party calls | as above, and the allies' tracking | `.claude/projects/group-lock/README.md` | **built** (wave B1): `sr` on the group lock engine, below |
| PROLOGUE ENDBRINGER | the same; the channel recited BEFORE the fight, completed "instantly at the cost of 3 seconds of balance" within 5 minutes | the truelock as above | "Not all tales can be completed in this way" (is ENDBRINGER one?); 20 s of voice to set it up; one per 5 minutes until classlead #389 (approved: "Its probably safe to remove the cooldown") goes live | `kb/raw/abadmin/sagas_prologue_3284.txt`; `tools/kb_classleads.py show 389` | **planned**: removes the channel that a hit can break (the simulator's main loss). Needs live check 334 (which tales, and the completion command) |
| finale closers | not a kill: a lock step | Bhajan (stupidity, epilepsy, focus balance gone with a damaged head: stands in for impatience), Nomos (mangles a level-two leg), Gusheh (mangles a level-two arm) | ash or stannum before five stacks (crescendo back to 1) | FINALE 3189 and the songs' records (`kb/combat/bard-composition.md`) | **built** as R3 (`bard.finaleWanted`); Paean's reeling is never chosen (it lost in the model) |
| damage | the target's health to 0 | flick and torso jab damage, earworm's growing blade damage (FLICK 3211), Ghazal's finale (30 s unblockable physical damage) | healing, parry | - | **not a route yet**: no rapier damage figure of ours (fork F8, live check 262) |
| darkshade (universal) | darkshade held about 60 s outdoors by day, 22 s with a lightwall (ANOTHER PLAYER, `kb/afflictions/locks.md`) | the key: NO ability of ours gives darkshade (`kb/classes/venom-gaps.md`: "only by the weapon venom"); the ginseng buffer we give: addiction (gusheh), lethargy (elegy), nausea (front torso jab), haemophilia (front highsun arm, third) | an eat of ginseng or ferrum, indoors, night (live check 296) | `kb/afflictions/locks.md`, "Universal kill routes" | **not built**: the engine never offers it to us (no key, `handaxe = false`); a darkshade fang (our post-Sunset jab envenoms a fang) or a handaxe would be the key: R4 allows a weapon venom for a gap, live check 297 |
| voyria (universal) | voyria with the sip blocked | our gap (`kb/classes/venom-gaps.md`: voyria, weapon venom) | SIP IMMUNITY; no truelock piece stops a sip | `kb/afflictions/locks.md` | **not built**: no sip blocker is known (the engine offers it, never picks it) |
| SLITH (Woe) | the same truelock, voice ready | as `saga_sunset` / `saga_fill` | as above; 16 s of voice | `woe_slith_3228.txt` | **a setting** (wave B3, 2026-12-18): `bard.config.spec = "woe"` sends `recite slith` in place of `recite endbringer` (`bard.killSpec`); default Sagas, our Bard's SKILLS of 2026-12-16. Board question ach-16 (Sagas or Woe) is open: its answer is that one line. Salisa's kill, the opponent model |
| stall switch (`saga_block`) | not a kill: the blocker of a class cure he was SEEN using, when the lock stalls | `bard.stallState` (15 s with impatience held and no truelock since the latest of: this impatience first seen, the truelock last seen standing, our last recital; cleared when the impatience is cured, on a new target and on a death), `bard.stallBlockMove` (`ataxiaOpponent.habit(name, "unused:<Cure>") = 0`, the blockers of `ataxiaOpponentData.classCures`, `bard.BLOCK_MOVES`) | - | HIGHSUN 3165, JAB 3150 | **built, OFF** (wave B3): the detector writes its state into every `zz` decision row; the move only with `bard.config.stallBlock = true` (MODEL mixed: section "Wave B3") |
| DESCENT | - | damage by the afflictions the room's audience lost | - | `sagas_descent_3204.txt` | **not a route**: group damage, no certain kill |

**What the simulator says (MODEL, UNCHECKED).** `C:/Python314/python.exe -B tools/sim/bard/bard_sim.py --fork zz716 --fork zz_fill --fork zz_b1 --fork adaptive --seeds 200`
(add `--set bal_factor=1.0` for BASE). `zz716` is a port of `bard.dispatchOne` as released in v4.7.716, `zz_fill` adds the
fill route, `zz_b1` adds the Sunset slot as well, `zz_b2` adds the follow-up steps below (what wave B1 built), `adaptive`
is the phase 1 policy. Kill share at our balance factor x0.905, over the 10 victim rows: `zz716` 0-16%, `zz_fill` 2-46%,
`zz_b1` 12-78%, `zz_b2` 36-95%, `adaptive` 50-96% (x1.0: 0-2%, 0-12%, 0-22%, 3-55%, 7-59%). So **v4.7.716 did not build
the phase 1 decision model**: its chain fired Sunset whenever the parts were prepped, and the model kills almost nothing
that way. The ablation behind the slot rule (scratch forks, 120 seeds): the dance (Harrying), the leg preps and the parry
changed little; the Sunset's slot gave most of the gain.

**The follow-up steps (2026-12-17), each its own `zz` flag in `bard_sim.py`, measured at 200 seeds (MODEL, UNCHECKED).**
Kill share, the mean over the 10 victim rows, at x0.905 / x1.0; each step on top of the one before, then the loss when
only that step is taken out of the final round:

| Step | Cumulative | Taken out of the final | Kept |
|---|---|---|---|
| `zz_b1` (fill route, Sunset slot) | 43% / 11% | - | - |
| flick only at crescendo 0, from front or back, 6 s apart (`flick1`) | 43% / 11% | 0 / 0 | yes: the model never drops crescendo to 0 (an ash eat sets it to 1), our tracker does (herbs/006, 017), and a side flick gives no crescendo (FLICK 3211) |
| even preps, the left arm first on a tie (`even`) | 45% / 11% | -12 / -3 | yes; with the parry off (`p_parry=0`) the step gains nothing, and with the head first on a tie the cumulative falls to 36%: the gain rests on the model's parry (the most damaged part, the head on a tie: ASSUMPTION) |
| prosodion strip of a deaf target before the recital (`deafstrip`) | 55% / 16% | -16 / -8 | yes; whether deafness stops ENDBRINGER is the model's ASSUMPTION `deaf_blocks_saga` (live check 261) |
| after the Sunset, with the head (or both arms) broken, the simulator's order (`post`) | 57% / 16% | -6 / -1 | yes |
| no post-Sunset fang jab (`fang=False`) | 70% / 25% | -13 / -9 | yes, even with the fang's anorexia modelled as always landing: it has no refrain and moves no dance step |
| `zz_b2` = all of the above | 70% (36-95%) / 25% (3-55%) | | |
| Bhajan as the performed song (not built: a login and player setting; its finale needs "head trauma", UNVERIFIED) | 75% / 32% | | a recommendation |
| `adaptive` | 77% / 32% | | |

Command: the forks `zz716 zz_b1 zz_b2 adaptive` above; the per-step rows were scratch forks of the same `zz` flags
(`zz(d, fill=True, slot=True, flick1=..., even=..., deafstrip=..., post=..., fang=...)`, song paean or bhajan).
What the simulator cannot do: allies, our tracker's errors (it sees the true state, deafness included), a damage kill,
PROLOGUE, and any number of ours for the rapier hit (the model uses Salisa's d 22).

## Kill Routes

> Implemented in `bard/001_LeviBard.lua` via `bard.dispatchOne()` / `bard.dispatchTwo()`
> (backward-compat globals `levibardone()` / `levibardtwo()`). There is NO "resonance"
> mechanic anywhere in the offense code — the routes below are what the dispatch chain
> actually does with rapier `blade <move>` attacks.

### The kill: a saga on a locked target (seen 2026-12-16; our rung since the phase 2 build)

Two spars against the Bard Salisa (Woe) end the same way: Sunset closes the lock, then RECITE SLITH, a channel that
"resolves faster the more stacks of the crescendo affliction" (ABADMIN `woe_slith_3228.txt`), kills at crescendo 4
and 2 (`kb/combat/fights/2026-12-16_sprucebruce_vs-bard-salisa.md`). The Sagas twin is RECITE ENDBRINGER
(`sagas_endbringer_3201.txt`, 25 s voice balance). Both recitals began in a FULL truelock: the logger's prompt reads
"IMP AST ... PAR SLCK ... ANO" (`kb/raw/logs/2026-12-16_sprucebruce_apostate-vs-bard_loss_1cmdikIP.txt`:771,
`..._EP_u7Wfg.txt`:714). Until the phase 2 build there was no RECITE ENDBRINGER in `src_new` (the only recital,
`ataxia/004_Aff_gains_losses.lua`:415, is `recite haidar`, the escape); our rung: "Adaptive offense" below.

### Lock closers: Sunset and Sunrise (on their game records since 2026-12-16)
```yaml
type: limb
summary: Prep two parts with rapier hits, then one diagonal strike breaks both and fires both tonals

sunset:  "head + the ADJACENT arm one hit from a break (ABADMIN 3161): both break; tonal impatience (head) and
          slickness (arm); the head break adds stupidity. Salisa: four hits on each, Sunset on the fifth (2/2)"
sunrise: "torso + the ADJACENT leg (ABADMIN 3160): both break; tonal asthma (torso) and prone (leg). Not seen used"
prepped: "bard.calcPreps: hits + rapierdamage >= 100 and the part not yet damaged (torso: not mildtrauma)"

dispatchOne: "shield -> punctuate nomos; finale (and the prosodion strip of a deaf target before the recital); the fill route (impatience held: the move that
              gives a missing piece from our position, wave B1); Sunset (ph+pla / ph+pra) in its slot (the last side
              slot, a back slot, or after 6 s; meanwhile the side jabs the torso, elsewhere the other arm is prepped,
              wave B1); Sunrise (pt+pll / pt+prl); flick at crescendo 0; then highsun head -> arms, jab torso,
              heelsnap legs"
dispatchTwo: "Sunset only in its tempo slot (sunsetSlot: the last side attack or the first back one, the slot
              Salisa used both times); the torso is no longer required"
history: "Until 2026-12-16 dispatchOne tested tAffs.mildtramua (a misspelling of mildtrauma), so Sunset never fired
          on preps, and Sunrise wanted head + arm + torso + leg"
```

### Alternative Kill: Crescendo / Finale Burst
```yaml
type: damage
summary: Build crescendo, then trigger finale for the burst kill

prerequisites:
  - tAffs.crescendo built on target (crescendo is a Bard aff, cured by ash)
  - bladefinale flag set (finale is ready)

steps:
  1: "Attacks build crescendo (tracked via tAffs.crescendo)"
  2: "When bladefinale == true, dispatchOne fires 'blade flick <target>;finale <target>'"
  3: "dispatchTwo fires 'finale <target>' directly"

notes: "combatEcho shows [CRES:n] while building, [FINALE] when bladefinale set."
fault: "Steps 2 and 3 never land the finale: it follows a `;` and goes raw off balance. The fix (FINALE as its own equilibrium round): 'Adaptive offense', 'The `;` fault and the right sequencing' below."
```

### Finales that could kill or lock (recommendations, NOT built; 2026-12-16)

FINALE (ABADMIN 3189) needs five crescendo stacks, ENDS the performance, and does what the PERFORMED song's finale
says, not the refrain's. Each song's record states it (SOURCE, re-captured 2026-12-16; the full table:
`kb/combat/bard-composition.md`). Our PvP rounds never compose a song, so today the finale is whatever song the
player composed by hand. To use one, a round would have to compose that song first (2.50 s of equilibrium, BASE)
and keep it playing until crescendo reaches five. Before building: measure crescendo per hit in our own logs, and
check the conditions marked UNVERIFIED.

| Song to perform | Finale (SOURCE) | Why it can kill or lock | Condition |
|---|---|---|---|
| Paean | reeling for 20 s: every bladedance attack is from the back position | 20 s of back moves: highsun head and arm give paralysis first, the torso jab anorexia, heelsnap hamstring (`bard.BLADE_AFFS`). A lock window without walking the dance | the paralysis/anorexia lock is not yet closed; the reeling works on our moves, so the round must read it as "position = back" (`bard.position`) |
| Bhajan | stupidity and epilepsy; with head trauma, focus balance gone "for a significant period" | stupidity spoils eating, and no focus balance means no FOCUS cure for the mental afflictions: impatience, then the lock | head trauma first (UNVERIFIED which state; `damagedhead` likely): highsun head preps |
| Gusheh | mangles an arm already at level two (left first) | a mangled arm needs restoration first, a long salve cure; it stops arm abilities | an arm at level two (`damaged<arm>`); our Sunset breaks an arm (`kb/afflictions/limb-damage.md`) |
| Nomos | mangles a leg already at level two (left first) | a mangled leg keeps them prone and slow to stand: the kill window | a leg at level two; Sunrise breaks a leg |
| Ode | no communication by any means for five minutes | in a group fight the target cannot call for help or for a target | group or raid, not a duel kill |
| Prosodion | earworm incurable for 20 s | earworm raises blade damage while it persists (ABADMIN FLICK 3211, B3 below): a 20 s damage window | earworm already on (flick from the side or back) |
| Ghazal | 30 s: cannot perceive their own state, and all physical damage is unblockable | no parry for 30 s, and a curing system blind like recklessness: a damage kill | rapier damage high enough to kill in 30 s (not measured) |
| Elegy | removes any blessing of the stars and starburst tattoos | strips a starburst that would save them from death | they wear a starburst; then the kill attempt right after |

### Alternative Kill: Affliction Lock
```yaml
type: affliction
summary: Deliver refrains via blade moves to stack afflictions toward a lock

steps:
  1: "Each blade move carries a refrain from the priority table (selectRefrain)"
  2: "Use bladedance venoms for additional pressure"
  3: "Stack toward true lock"
  4: "Apply voyria to block immunity sip"
  5: "Damage to death through lock"

required_afflictions:
  - asthma: "blocks smoking"
  - anorexia: "blocks eating"
  - slickness: "blocks applying"
  - paralysis: "blocks tree"
  - impatience: "blocks focus"
  - voyria: "blocks immunity elixir (class-specific)"
```

## Adaptive offense: forks, decision model, simulation (phase 1, 2026-12-16)

The maintainer, 2026-12-16: an adaptive offense "that includes all possible forks and adapts as required. Try and
simulate as much as possible" (order: Pariah, Bard, Magi; timing first). Phase 1 is analysis and simulation; no
shipped Lua changed. The simulator: `tools/sim/bard/bard_sim.py` (its model in the docstring; every number in
`tools/sim/bard/params.json` with its tag and a row in `tools/sim/sources.json`; victims in `victims.json`; test
`tools/test_bard_sim.py`, CI step `bardsim-test`). Every simulated number below is a MODEL figure, UNCHECKED.

### The `;` fault and the right sequencing

- **Every Bard round was a `;` chain** (fixed in the phase 2 build, below). Before the build, `001_LeviBard.lua`:551
  and :693 sent `queue addclearfull freestand wield left lyre;wield right rapier;` .. atk, and :554 (the fang round)
  `queue addclearfull freestand` .. atk, where atk started with combatQueue's prefix `g body;g gold;stand;`
  (`ataxia/003_Queueing_Related.lua`:188). Mudlet splits `;`, so only the first command was queued; the blade went RAW
  (`.claude/AGENTS.md`, "chain is NOT one queue entry"). No round waits in the queue for the balance, so each loses the
  press-to-server time (0.13-0.28 s against 0-2 ms queued, `kb/mechanics/balance-and-queueing.md`:185-186).
- **The finale after a `;` never lands.** `blade flick <t>;finale <t>` (:484) and `;finale <t>` (:633): FINALE
  pre-checks balance, equilibrium and prone and spends 2.00 s of equilibrium (`kb/raw/abadmin/composition_finale_3189.txt`:43, :50);
  sent raw right after the blade spent the balance, the game refuses it and its auto-queue holds it until the next
  press's `queue addclearfull` wipes it.
- **The fix.** (1) FINALE is its OWN round: `FINALE <target>`, 2.00 s of equilibrium (the live AB of 2026-12-16,
  `kb/raw/live/2026-12-16_ab_finale_fitness_endbringer.txt`:7-8), sent only when balance AND equilibrium are up (it pre-checks both), never after a blade. (2) FINALE in
  place of the refrain (`blade <move> <t> [<limb>] finale`) is claimed by the change post
  `kb/raw/announcements/classleads_176_2026-09-16.txt`:14 and `kb/raw/wiki/Composition.wiki`:32, but the live AB FINALE
  shows no such form. The short AB also leaves out lines the records have (AB PAEAN has no "When refrained" line), so
  that absence decides nothing: build (1), and switch to (2) only after AB REFRAIN in game shows it. Where it works it
  saves the equilibrium round but costs that round's refrain affliction.
  (3) The round goes as ONE queue entry (an alias, as `ataxia_roundDeliver`, `ataxia/003_Queueing_Related.lua`:526, does
  for Monk; `balance-and-queueing.md`, "Our shim"), the wields only when GMCP says the hand holds something else.

### The forks

Kill rate and median time to kill, in OUR seconds, from the simulator (Moderato, 200 seeds, 90 s cap, 10 victim rows),
at two balance factors: x0.905 (our wade reading, `kb/mechanics/mnemosyne-boons.md`:231) and x1.0 (BASE, no PvP reading
yet: live check 259). All UNCHECKED. "Suits" names `kb/classes/threat-matrix.json` rows.

| Fork | Route | Prerequisites | Sim x0.905 / x1.0 (UNCHECKED) | Suits | Counters | Switch signal |
|---|---|---|---|---|---|---|
| F0 strip | shield: `blade punctuate <t> nomos` (both in one action); rebounding alone: nomos rides the attack | REFRAIN 3172, PUNCTUATE 3158 | in every fork | all | re-raised shield (p_reraise) | shield or aura seen |
| F1 Sunset -> ENDBRINGER (core, row `salisa`) | head + the adjacent arm one hit short (4 hits each at d 22), Sunset at the last side slot (impatience, stupidity, slickness), back slots jab torso (anorexia), prosodion strips deafness, then RECITE ENDBRINGER | the gate: a TRUELOCK (paralysis, asthma, anorexia, slickness, impatience), as at both SLITH starts (log A :771, log B :714); voice balance (25 s) | 49-92%, median 37-65 s / 6-61% | Depthswalker, Alchemist, Serpent, Psion, the passive-cure row | restoration of head/arm (slickness blocks it), Fitness + smoke for slickness, Rage, passives | gate holds -> recite; deafness -> prosodion first |
| F2 weaker gate (row `sunset_saga`) | as F1, reciting at paralysis + anorexia + (slickness or impatience) | no log shows it working | 44-91% / 2-50%: below F1 | none | every cure in the channel | not used |
| F3 Bhajan finale | song Bhajan; at crescendo 5+ with a damaged head: stupidity + epilepsy + no focus balance "for a significant period" | FINALE (5 stacks, ends the song; live AB :13); head trauma (WIKI: "Head must be damaged") | always-on: 44-80% / 10-59%: below F1 at x0.905, FIRST in 5 of 10 rows at x1.0 | where impatience is cured while paralysis and slickness hold | ash or stannum (crescendo back to 1, log A :590-598), restoration of the head | paralysis + slickness held, impatience gone, head damaged |
| F4 Paean reeling | song Paean; finale at 5: 20 s in which every move is a back move: no parry, highsun = paralysis, jab torso = anorexia | FINALE | 44-84% / 10-48%; first on Monk and Runewarden at both factors | Monk, Runewarden | ash before 5 | parried preps (live), or a Fitness class |
| F5 Sunrise | torso + the adjacent leg: asthma + prone; a broken leg refuses STAND (`kb/afflictions/limb-damage.md`:51), so no shield, and Phoenix, Might, Fool stay blocked; then F1 | SUNRISE 3160 | 30-68%, median 76-78 s / 0-28%: too slow as an opener | Blademaster (Phoenix), Druid, Sentinel, Jester (prone-blocked cures) | leg restoration, tumbling out | the class cure is prone-blocked and the head/arm are parried |
| F6 Wavedance | no parry, no limb damage: refrains and position afflictions only | WAVEDANCE 3242 | 0%: no tonal, so no impatience, and the herbs out-cure two afflictions a round | none alone | everything | a phase against a parry wall, then back to Harrying |
| F7 Gusheh / Nomos finale | mangle the damaged arm / leg (level two -> mangled): two restorations (ASSUMPTION) | a level-two break first (Sunset, Sunrise) | Nomos inside F5 | as F5 | restoration | after F5 or F1 when slickness holds |
| F8 Ghazal, Prosodion finales | 30 s unblockable damage and blind curing; earworm incurable 20 s | a damage figure | NOT SIMULATED: no rapier or earworm damage figure in `kb/` | - | - | - |
| F9 Ode, Elegy finales | no communication 5 min (group); strip starburst | - | not a duel kill. ENDBRINGER already bypasses starburst (`sagas_endbringer_3201.txt`:13-14), so Elegy matters only for Woe's SLITH | groups | - | - |

**Crescendo has no cap of five:** six stacks were seen (log A :823); five is FINALE's minimum. An ash or stannum eat
takes it back to 1 (log A :590-598: 4 -> 1). Our count (`tAffs.crescendo`) has no cap since the tier-1 review: the
flick (`blade_dance/004_Flick.lua`) and the game's build line on OUR target (`011`, its name bound) both call
`ataxia_bardCrescendoStep`, which counts one hit once when both see it within 0.25 s. The finale's gate is the game's
own line, "your crescendo is at hand" (`012` stores the NAME of our target in `bladefinale`; `bard.finaleAtHand` compares
it with the current target), never our count; a target reset (016 `targetresetafflictionslevi`), our death (407), the
target's death (401) and a reload clear it, and `010` and `012` act only on our target's name (that 012's word is the
name is UNVERIFIED: live check 257); the finale's line
(`performance_tracking/004_Finale.lua`) and the refusal (`013_No_Composition.lua`) clear the gate and the count. (Before
the fix our count gated it, and a landed finale was sent again on three presses.)

**Dances.** Harrying during the build and the channel (it makes escape hard; its size is an ASSUMPTION, swept), Hawkstep
when we must leave, Wavedance only as F6. One dance at a time (HAWKSTEP 3193).

**Refrain per opponent.** The order paean > ode > ghazal > elegy > prosodion > bhajan > gusheh, never the move's own
affliction (`bard.refrainFor`). The class-cure blockers come from the moves: weariness (Fitness classes, Serpent) by
highsun arm front/side or jab arm back; haemophilia (Magi) highsun arm front; recklessness (Depthswalker) and
confusion (Psion) highsun head front/side; stupidity (Alchemist) the head break; prone (Phoenix, Might, Fool) the leg
tonal. In the model, chasing a blocker after Sunset LOST against the plain F1 (Monk 61% -> 39%), so rung R5 is off.

### The decision model (built in phase 2: `bard.specialRound`, `001_LeviBard.lua`, SECTION 8b)

Inputs: the target's class row (`ataxia_targetClass`, and its class-cure blocker from `ataxia_activeCureBlockers`, the
same `kb/afflictions/class-cures.md` facts the threat matrix rows hold; written into each decision-log row), the V3
state (`haveAff`: the lock pieces; `tAffs`: damaged parts, crescendo), our own paralysis (`affed`), the performed song
(`bard.config.song`, default paean: login composes `paean sonata scherzo maqam prelude`), our voice balance. The
opponent model's learned cure order is not wired yet.

```
each press, first match wins:
H  hold:    ENDBRINGER went out (the wrapper counted it) and still waits in the queue (up to 6 s), or ran (the
            "Running queued" line, ataxia_bardQueueRan) less than 3 s ago, 15 s after a recital line of ours;
            ends on a new target, a lost truelock, bardreset. combatQueue's responses run first
                                                             -> no attack round (decision-log hold)
R2 kill:    target truelocked, we are not paralysed, voice back (25 s after our recital)
                                                             -> queue addclearfull freestand <prefix>recite endbringer T
R3 finale:  the game's at-hand line (bladefinale) and the song's finale is wanted:
                                                             -> queue addclearfull freestand <prefix>finale T
            bhajan: head damaged, paralysis + slickness held, impatience gone;  nomos: a leg damaged;
            gusheh: an arm damaged;  paean: never (lost in the model at x0.905; live check 259 may change it)
R1 strip:   shield up -> blade punctuate T nomos; rebounding alone -> this round's refrain = nomos
R4..R6:     the existing chain (flick at crescendo 0, Sunset on head + adjacent arm, the preps); since wave B1 the
            fill route and the Sunset's slot ("Kill routes (all)")
R5 blocker: off (lost in the model)
```

The freestand queue fires only with balance and equilibrium up and us standing, not paralysed or bound (HELP 4.6.1), the
pre-checks of FINALE and ENDBRINGER. The prosodion strip of a deaf target is built since wave B1 (`bard.deafStripRound`):
the phase 2 note "we do not track its deafness" was wrong. Our tracker holds it in `tAffs.deafness`: true on a new
target (016's reset, the RESET aliases, login), false on our prosodion line (`composition/001` -> `tarAffed("sensitivity")`,
which strips deafness first, `017`) and the other strip lines (`248`, `427`, `636`), true again 2.5 s after he eats
hawthorn or calamine (`herbs/011`), and true again after the target's death or Phoenix (`401`, `405`, `passive_active/010`,
since the tier-1 review of 3c96cba22; 401 and 405 already ran the `res` alias, which sets it true, so only the Phoenix
trigger changed in the game). The default true is an assumption of the tracker, not a game line: live check 335. Our
prosodion line reads both "unto <name>" and "upon <name>" (the only named capture says "upon":
`kb/raw/logs/ours/2026-11-03_081532_Tabethys.log`:7704) and counts for our target only. The strip's bound
(`bard.DEAF_STRIP_SECS`, 6 s) starts when the game RUNS the strip (its run line, `ataxia_bardQueueRan`); a strip wiped
before it ran starts nothing. With no run line of a Bard round seen this session (queue alerts off) it starts at the send,
or it could never start. The bound belongs to one truelock: a lost lock, a target change, a target no longer deaf and
`bardreset` end it.
Whether deafness stops ENDBRINGER is live check 261. Not built: Bhajan as the fight song (the song is a setting).

### What the simulation says (MODEL, every number UNCHECKED)

`C:/Python314/python.exe -B tools/sim/bard/bard_sim.py [--set bal_factor=1.0]` (10 victims x 9 forks, 200 seeds). The
Apostate, Priest, Pariah and Bard rows were the same victim in the model (one passive cure about every 10 s), so they
are one row, `Passive`.
- **The old code could not kill** (row `now1`): 0% everywhere.
- **Balance decides.** At x0.905 the adaptive model leads (50-96%, first in 7 of 10 rows; F1 `salisa` 49-92%). At x1.0
  every fork falls (adaptive 7-59%, F1 6-61%) and the always-on Bhajan finale is first in 5 of 10 rows. So the finale
  rule and the gate's value rest on our PvP balance: live check 259 first.
- **Queueing** (`--sweep-all`, 40 seeds): 0.3 s lost per round (a raw press, not a queued one) drops the adaptive model
  from 74% to 26%. That is why every round is now one queue entry.
- **Sanity against Salisa** (`--sanity`, actions, since her logs have no stamps): Sunset at action 13 in the model
  (both logs: 13), the first saga at a median 18 (logs: 17 and 15).
- **ENDBRINGER's channel** (a model choice: time = saga_t1 / (1 + saga_speed x (stacks - 1)), floor 4 s; the record
  says only "faster the more stacks", `kb/raw/live/2026-12-16_ab_finale_fitness_endbringer.txt`:57). Grid at x0.905,
  60 seeds: saga_t1 8-12 s gives the adaptive model 71-75% at any speed; 20 s gives 60-72%.
- **Not modelled / limits:** the victim's damage on us and any kill race; what breaks the channel (one hazard,
  ASSUMPTION); the parry (the model's one-part guard is always dodged by even preps); damage kills (F8).

### Phase 2, built (2026-12-16; not yet in a fight)

1. **One queue entry per round.** Bard rounds go through the round shim by default (`ataxia_roundMode`,
   `ataxia/003_Queueing_Related.lua`, `ROUND_DEFAULT_ALIAS`): `setalias lvfreestand a/b/c` and
   `queue addclearfull freestand lvfreestand` (`lvfree` with `stand` first). `aconfig rounds raw` still wins.
   `bard.roundPrefix` drops combatQueue's pickups (`g body`, `g gold`) and keeps stand (only when prone since v4.7.800), parry and the chase step. A
   round over 138 characters, or one with a move or a raw-only command, still goes raw (the shim's rules).
   The group round (`sr`, 002) was already one command per queue entry with no `;`; it drops the pickups too.
   A round too long for an alias says so once a session.
2. **FINALE is its own round** (R3); the `;finale` branches of both dispatchers are gone.
3. **RECITE ENDBRINGER** (R2) with the truelock gate and our voice clock (25 s), which starts at the game's "Running
   queued" line for the recital or the round alias holding it (a queued recital wiped before it ran spends no voice; it
   is held up to 6 s so no round wipes it). The dispatcher hold starts only when the line really went out (`bard.sendCounted`: the send wrapper counts each sent line in
   `ataxiaTemp.sendSerial`; it drops lines for the prone-shield hold, a slowed round, a repeated round). Our own recital
   lines are not captured in `kb/raw` or in Salisa's logs (those show the victim's side: "Salisa regales you with the
   tale of ...", "At last Salisa brings you to tale's end."), so the hold is 3 s, and `bard.reciteSeen()` (for the line
   live check 258 captures) extends it to 15 s. It ends on a new target, a lost truelock or `bardreset`. One
   decision-log row (pick, skip or hold) for each.
4. Tests: `src_new/tests/test_bard_rounds_2026_12_16.lua` (24 cases, each broken back).
5. Live checks 256-262 (`docs/live-checks.md`).

**What phase 2 did not build (found in wave B1, 2026-12-17).** The simulator's `adaptive` policy above is NOT what
shipped: `dispatchOne` kept its old chain, which fires Sunset whenever the parts are prepped. A port of the shipped chain
(`bard_sim.py` fork `zz716`) kills 0-16% at x0.905 where `adaptive` kills 50-96% (MODEL, UNCHECKED). Wave B1 built the
fill route and the Sunset's slot (fork `zz_b1`: 12-78%), then even preps, the flick rule, the prosodion strip, the
post-Sunset order and no fang jab (fork `zz_b2`: 36-95%; `adaptive` 50-96%): "Kill routes (all)" above.

Still open from the plan: Bhajan as the fight song; FITNESS for our Bard (`LOCK_BREAKERS`, `ataxia/can(x)/003_Lock_breakers.lua`:97-114, after
live check 260); the prosodion strip is built (wave B1), and live check 261 says whether it is needed.

## Offensive Abilities

The offense uses a single command family — `blade <move> <target> [<limb>] <refrain>` — plus
`finale <target>`. There is no SING/TUNE/SLASH/THRUST/RIPOSTE/RECITE in the code.

```yaml
# Bladedance — the one attack family (bard/001_LeviBard.lua)
blade:
  skill: Bladedance
  balance: bal
  effect: "Rapier strike; also delivers a refrain and preps a limb"
  syntax: "blade <move> <target> [<limb>] <refrain>"
  moves:
    - highsun: "head / arm prep"
    - jab: "torso prep"
    - heelsnap: "leg prep"
    - flick: "refrain delivery / crescendo build (default PvE attack)"
    - punctuate: "with the nomos refrain when the target's shield is up (nomos the shield, punctuate the aura); rebounding alone gets nomos on the normal attack, not punctuate (since 2026-12-16)"
    - sunset: "breaks head + adjacent arm when both are prepped (lock closer, not a kill); the envenom-fang jab that followed it was dropped in wave B1 (2026-12-17)"
    - sunrise: "breaks torso + adjacent leg when both are prepped"
    - flourish: "NO damage; advances TWO dance positions (front->back, side->front, back->side). 2.10s balance, adventurers-only. Unused in PvP; the Deadly Flourish boon is what makes it a PvE attack (see below)"

finale:
  skill: Composition
  effect: "Crescendo burst kill"
  syntax: "finale <target>"
  gate: "fires when bladefinale flag is set (tAffs.crescendo built)"

# Refrain -> affliction priority table (selectRefrain, REFRAIN_AFFS)
# First entry whose aff the target LACKS is chosen; fallback = paean.
# Each pair is the song's own record (SOURCE, "When refrained: gives ...", re-captured 2026-12-16,
# kb/combat/bard-composition.md; test src_new/tests/test_bard_refrain_records_2026_12_16.lua).
refrains:
  - paean: paralysis
  - ode: asthma
  - ghazal: slickness
  - elegy: lethargy
  - prosodion: sensitivity
  - bhajan: dizziness
  - gusheh: addiction
  fallback: paean

# Dispatch / commands (bard/001_LeviBard.lua)
dispatch:
  entry_points:
    - "bard.dispatchOne()  (key zz since 2026-12-16; global levibardone) — Sunset on head + arm"
    - "bard.dispatchTwo()  (key xx since 2026-12-16; global levibardtwo) — Sunset in its tempo slot"
    - "Before 2026-12-16 no alias reached either; gate src_new/tests/test_zz_class_routes.lua"
  offense_aliases:
    - bardstatus: "status display (preps, tempo, crescendo, refrain)"
    - bardreset: "reset dispatch state + bare globals"
    - barddebug: "toggle bard.config.debug echo"
    - bardecho: "toggle bard.config.echoStrategy per-attack echo"

# Rebounding / shield counter (2026-12-16, Salisa's logs; ABADMIN REFRAIN 3172: the refrain hits first)
punctuate_gate:
  shield: "'blade punctuate <target> nomos': nomos breaks the shield, punctuate the aura, ONE action (log B :13-16)"
  rebounding_alone: "the chain's own move carries nomos, which breaks the aura before the blade lands (log B :671-676)"
  fang_jab: "dropped in wave B1 (2026-12-17): no refrain, no dance step; the simulator kills more without it"
  lyre_risk: "NOMOS breaks a shield AND A LYRE first (ABADMIN 3172: 'Breaks shield and lyre if either are present';
    the NOMOS record of 2026-12-16 says 'shield and prismatic'). We do not track the target's lyre or prismatic.
    Against either, nomos on the attack may break it and leave the aura up, so the blade rebounds. UNVERIFIED:
    live check 250 (docs/live-checks.md)"
  aura_line: "composition/008 erases rebounding on the 'anti-weapon field' lines (nomos and rapier); until 2026-12-16
    it erased the shield instead when we believed one, so the aura stayed tracked"

# The refrain never repeats the blade's own affliction (bard.bladeAff / bard.refrainFor, 2026-12-16)
refrain_skip: "bard.bladeAff(move, limb) reads our dance position (bardtempo; unset = front) and the HIGHSUN, JAB and
  HEELSNAP records; the picker skips that affliction. Highsun head from the back gives paralysis, so the refrain is
  ode, not paean (Salisa 4/4)"

# Bardflick gate
bardflick:
  effect: "Each dispatch sets global bardflick via checkAffList(FLICK_AFF_LIST, FLICK_AFF_THRESHOLD): true when target has >=3 of the 14-aff FLICK_AFF_LIST"

# Sunset envenom mechanic
sunset_envenom:
  effect: "Until wave B1 (2026-12-17): when bardsunset was set, dispatchOne wielded a fang, envenomed it with slike and jabbed. Dropped: the fill route's back torso jab gives anorexia with a refrain"
```

**Tempo / footwork also drives PvP routing:** `bardtempo` (back/side), `bardtempostance`
(Adagio/Moderato/Allegro), and `bardtemposequence` select `sunset` vs `flick` inside
`dispatchTwo` — not just the bashing footwork loop (see Bashing).

**Symphony / harmonics:** when `ataxia.bardStuff.symphony` is set and `bardHarmsInRoom`, the
system wields the instrument and sends `play symphony`; missing harmonics trigger
`call harmonics` / `whistle for songbird`. Toggles live under `ataxia.bardStuff`
(`instrument`, `symphony`, etc.) -- see `bard/001_LeviBard.lua` and `010_Prompt_Running.lua`.

## Defensive Abilities
```yaml
# FITNESS is not a Bard CLASS skill (kb/afflictions/class-cures.md lists Knights, Monk, Blademaster, Druid, Sentinel),
# but it is a MINI SKILL, and our Bard has it at Transcendent (OURS, SKILLS of 2026-12-16, "Specializations" above).
# Whether the mini skill gives the asthma cure is UNVERIFIED: AB FITNESS answered only with HELP 9.69, "available to all
# adventurers above level ten", strengthening the lungs and endurance recovery, and no cure ability
# (`kb/raw/live/2026-12-16_ab_finale_fitness_endbringer.txt`:38-44). Live check: `fitness` with asthma in a spar. Salisa cured asthma with kelp in both logs.
# OUR CURING DOES NOT USE IT: LOCK_BREAKERS (ataxia/can(x)/003_Lock_breakers.lua:97-114) has no Bard row, so
# ataxia_activeCureCommand("Bard") is nil and no Bard round ever sends FITNESS (read 2026-12-16). Phase 2 fix: key the
# fitness row on the skill (GMCP Char.Skills or SKILLS), not on the class; then every class with the mini skill gets it.
# Until 2026-12-16 this entry said "A Bard has NO FITNESS"; before that, "Bladedance fitness cures asthma".

harmonic_shield:
  skill: Composition
  effect: "Song-based damage absorption"
  syntax: "SING HARMONY"
```

## Passive Cures
```yaml
# None known. A line seen in Salisa's logs, "A song can be heard on the edge of hearing as the air distorts about
# Salisa.", was each time followed by one of her afflictions gone: it reads like the SONATA movement ("healing one
# at random", ABADMIN 3180). UNVERIFIED.
```

## Limb Strategy
```yaml
enabled: true
notes: "The PRIMARY kill route is limb-based. bard.calcPreps() marks a limb 'prepped' when
  hits + rapierdamage (ataxiaTables.limbData.bardRapier) >= 100. Prep head+arm+torso+leg,
  then 'blade sunrise' / 'blade sunset' finishes. Refrains ride along each blade move."
```

## Bashing (PvE)
```yaml
attack_command: "blade flick <target> nomos"   # default; 'blade punctuate <target> nomos' when the bashPunctuate toggle is on (psychic-resistant denizens); 'blade flick <target> paean' while the Warmarch boon is active; a SHIELDED denizen gets one 'blade punctuate <target> nomos' (ataxiaBasher_bardSwing, 2026-12-24, 'The shield round' below); 'blade flourish <target>' REPLACES the swing once every 15s while the Deadly Flourish boon is held (v4.7.301, see below)
attack_skill: Bladedance
warmarch: "Mnemosyne 'Warmarch' boon makes the paean refrain hit denizens (+100% psychic). While bardWarmarch is set, flick becomes 'blade flick <target> paean', and since 2026-12-24 a punctuate with no shield up carries paean too (until then a ripple that taxes psychic damage turned the boon off: nomos does nothing to a denizen with no shield). Set on boon claim / seeing it in the BOONS list; cleared on Mnemosyne run start/end (triggers 001/009/010)."
mechanic:
  position_tracking: "bardtempo (front/side/back) is set by tempo/001-003 off the game's position lines. UNTIL v4.7.313 THOSE PATTERNS TOOK `\\w+` FOR THE PARTNER'S NAME -- a player's one word, never a denizen's 'a royal guard of Zanzibaar' -- so in PvE the position was NEVER updated: Shadow Tempo's back-bonus rule (v4.7.241) never saw 'back', and the footwork flourish, seeing a 'front' that never changed, flourished on every balance in a live log (back -> side -> front -> back, no attack ever landing). Now `.+?`. The pick also latches ONCE PER VISIT TO THE FRONT, released only when the position is seen to leave it, so a stuck flag costs one balance rather than every balance."
  footwork_tempo: "The dance auto-cycles front -> side -> back -> loop as you attack. Tempo/stance sets attacks-per-position before you're carried onward: Adagio 4/4/3, Moderato 3/2/2, Allegro 2/1/1, VIVACE 1/6/3 (ABADMIN 3159), none 5/2/1. Tracked by bardtempo/bardtempostance/bardtemposequence (tempo triggers; Vivace's line captured live 2026-09-16, tempo/008)."
  back_bonus: "Bladedance attacks vs denizens deal BONUS DAMAGE from the back position (AB FOOTWORK). The bashing goal is to maximize back-position uptime."
battlerage: "ataxiaBasher_bardBattlerage() (basher/001). Priority: culling blade (reap, off cooldown + >=36 rage; Bard is excluded from the global culling check and owns it here) > charm 2nd denizen (2+ denizens, >=32 rage, off its own 43 s cd) > trill target (2+ denizens, >=28, off ~42s cd) > howlslash (>=36) > moulinet (>=14)."
lifecycle:
  bash_start: "basher_engaged() (genrunning/003) sets tempo (bashTempo) and calls ataxiaBasher_bardCompose(). The song is then OWED until the game says that it plays (2026-12-24)."
  compose: "ataxiaBasher_bardCompose() (basher/002) wields the lyre (required to perform), composes bashCompose, and arms the 15-min 'Bard Performance' timer. Compose is NOT done per attack, and only ever runs when not performing (bash start / timer expiry / 'not performing' trigger / the probe of each ripple), so no 'performance end' is needed. It asks who owns the queue, and goes again until the game answers: 'The bash performance' below."
  refresh: "The performance lasts 15 min. On timer expiry the Bard Performance timer (timers/004) re-runs ataxiaBasher_bardCompose(); disengage disables the timer so it never fires while idle. If it lapses early, the 'You can hardly manipulate a grand performance...' line (performance_tracking/005) also re-composes while bashing."
config:
  bashTempo: "ataxia.bardStuff.bashTempo (default 'vivace' since v4.7.311; a saved 'moderato' is migrated once). Sent as 'TEMPO <name>' at bash start. Alias: 'bashtempo <vivace|adagio|moderato|allegro|none>'. 'none' = unmanaged."
  footworkFlourish: "ataxia.bardStuff.footworkFlourish (default TRUE since v4.7.312, user: 'We should flourish from the front to get to the back'; a v4.7.311 save's false is migrated once). 'bashflourish on|off|always': BLADE FLOURISH at every return to FRONT (front -> back), boon or no boon. ON does it when the numbers of 'Tempo: the numbers' say that the lost balance pays (ataxiaBasher_bardDanceRates, from the GAME's tempo line and the measured back bonus; v4.7.562); ALWAYS drops the rule (every return to front, whatever the tempo); OFF leaves flourish to the boon (ataxiaBasher_bardFootworkFlourishPays, basher/002)."
  bashCompose: "ataxia.bardStuff.bashCompose (default 'paean prelude scherzo sonata maqam') = paean song + prelude/scherzo(regen)/sonata(cleanse)/maqam(crit)."
  bashPunctuate: "ataxia.bardStuff.bashPunctuate (default false). Toggle with the 'bashpunctuate' alias; true -> attack becomes 'blade punctuate <target>' on nomos, or on paean with Warmarch (basher/002 ataxiaBasher_bardSwing)."
tempo_choice:
  vivace: "DEFAULT since v4.7.311. 3 of every 10 hits from the back (30%) alone, 3 of every 4 balances with a flourish at each return to front. Weakness: alone, its first back hit is hit #8, so on mobs dead in <8 hits it is no better than no-tempo. First by about 1% over Moderato. See 'Tempo: the numbers'."
  moderato: "The old default (2 of every 7 hits, first back at hit #6). 1% behind Vivace; flourish pays on it from a back bonus of 88% (Shadow Tempo)."
  allegro: "Reaches back fastest (hit #4) -> best ONLY on very short kills (~5 hits) with a big back bonus. Flourish never pays on it."
```

## Tempo: the numbers (redone 2026-12-02 with the game's cycle for Vivace)

**Vivace is 1, 6, 3** (ABADMIN 3159, captured 2026-11-13; the developer in classlead #265: "Possibly new tempo: 1, 6, 2-3"). The AB
text that was pasted on 2026-09-16 said 1, 6, 5, and the first table here used it.

Model: every attack is one balance (flick 2.10 s, flourish 2.10 s, BASE). A front or side hit does 1.00; a back hit does 1+B, where
**B is the bonus of the back position against denizens. Its base value is not known** (AB Footwork says only "bonus damage"); Shadow Tempo
sets it to 100%. A flourish does 0 and jumps from the front to the back (AB Flourish 3151). A new target starts at the front. Damage per balance:

| tempo | back share | B=50% alone | B=50% +flourish | B=100% alone | B=100% +flourish | flourish pays from B |
|---|---|---|---|---|---|---|
| none 5/2/1 | 12.5% | 1.06 | 0.75 | 1.13 | 1.00 | never |
| allegro 2/1/1 | 25.0% | 1.13 | 0.75 | 1.25 | 1.00 | 200% |
| moderato 3/2/2 | 28.6% | 1.14 | 1.00 | 1.29 | 1.33 | 88% |
| adagio 4/4/3 | 27.3% | 1.14 | 1.13 | 1.27 | 1.50 | 53% |
| **vivace 1/6/3** | **30.0%** | **1.15** | 1.13 | **1.30** | **1.50** | **56%** |

Balances to kill a denizen of H front hits (a simulation of the dance from the front): at B=50% Vivace needs 9 for H=10, 18 for H=20 and 27
for H=30; Moderato needs 9, 18 and 27 too. At B=100% Vivace with flourish needs 7, 14 and 20; Moderato with flourish 8, 15 and 23. At H=5 nobody
gains more than one balance.

**What follows:**
- **Vivace is still first, but by about 1% over Moderato** without flourish. With 1, 6, 5 it looked like 6%.
- **A flourish is a trade, and on Vivace it pays only from B=56%.** So the policy (`ataxiaBasher_bardFootworkFlourishPays`) calculates both
  numbers from the tempo and the bonus. Until v4.7.560 it always did it on Vivace, which cost about 2% at B=50%, and gave 15% with Shadow Tempo.
- **The package measures B (v4.7.562, by the right rows since 2026-12-24):** `ataxiaBasher_bardBackHit` compares each back hit with the mean of the
  front and side hits of the same attack on the same denizen (no critical hits, no Shadow Tempo). A hit is the FIRST damage row after the line of a
  flick or a punctuate (`ataxiaAttackDps.firstRow`, basher/022). From 20 back hits on, the measured number decides; before that the guess of 50%. Type
  `bashflourish` to see the number and the two results. The old tempo rule for Adagio, Moderato and Allegro comes out of the same formula.
- **The number that was saved until 2026-12-24 is false** (98% from 53 pairs, OURS). Every damage row counted, and each swing prints a second small row
  (venom or an aura): a true 20% on punctuates came out as 139%, and a flick was never compared at all. It stood over the 56% line, so on Vivace a
  balance went into a flourish at each return to the front, without Shadow Tempo: 15% less damage a balance by the formula, if B is 20%. A saved
  number without the mark of the new rule (`backBonus.v`) is not read any more. B looks like 20 to 26% (one log of 2026-12-19: flicks of 682 and 715 from
  the front or the side, 858 from the back; OURS, UNCHECKED); the new measurement will say.
- **Lessons:** Tempo (703) gives +15% (B=50%) to +30% (B=100%) with Vivace alone. Flourish (1924) adds nothing at B=50% and 15% at B=100%.
  Tempo first.
- **Vivace's tempo line, captured 2026-09-16:** `Your feet move in vivace perfected, speeding
  each step within a new blade's song.` -- exactly the inferred wording, so `bardtempostance`
  reads "Vivace" and the footwork flourish is live on it.
- **The ABs pasted 2026-09-16 show BOTH Tempo and Flourish as Known: No.** Until Tempo is learned
  the character is on no-tempo (5/2/1) and every `TEMPO vivace` at bash start is refused; the
  footwork policy reads the GAME's tempo line and so correctly stays off. A Deadly Flourish claim
  without Flourish learned would send a refused `blade flourish` every 15s -- one wasted balance
  each; the fire line was captured on 2026-09-15, so which character/session that was is worth
  checking.

## Bladedance dances (defences)
```yaml
# Confirmed from AB, 2026-08-06. All dances are DEFENCES: they appear in DEF and are raised
# with DANCE <name>. They are MUTUALLY EXCLUSIVE -- AB HAWKSTEP: "you can only dance one
# thing at a time, so the hawkstep is exclusive with the dance of the harrying, for example."
# Never put two of them in one keepup profile; the system would re-raise each in turn forever.
exclusivity: "one dance at a time -- raising any dance drops the current one"
dances:
  harrying:
    syntax: "DANCE HARRYING"
    cooldown: "2.50 seconds of balance"
    ab_effect: "Swift rapier blows keep the enemy pinned inside your encirclement. The blows typically do no real harm, but the threat of the point makes it hard for even a fleet foe to escape."
    abadmin_id: 3166
  hawkstep:
    syntax: "DANCE HAWKSTEP"
    cooldown: "2.50 seconds of balance"
    ab_effect: "Swift motion and exacting precision. While dancing it, attempts to hinder YOUR escape from a room (rites of piety and the like) are less likely to succeed."
    abadmin_id: 3193
  wavedance:
    syntax: "DANCE WAVEDANCE"
    cooldown: "2.00 seconds of balance"
    ab_effect: "You will NOT be parried while dancing, but you also do NO limb damage."
    abadmin_id: 3242
system_wiring:
  eligibility: "ataxiaTables.classDefences.bard (deffing/004) -- lets defadd/keepadd accept them"
  display: "ataxiaTables.defenceWords.bard (deffing/004) -- renders 'Hawkstep (dance hawkstep)' in `defs valid`"
  gmcp_names: "CONFIRMED live by the maintainer, 2026-12-15: `harrying`, `hawkstep`, `wavedance` (GMCP Char.Defences, the dance names). The list can hold two of them at once: see 'Songstep: which dance'."
bonuses: "The numbers 25% / 75% / 50% are the Songstep BOON's (a Mnemosyne legendary), not the AB's: the AB text above has no number. 'Songstep: which dance' below."
```

## Songstep: which dance (2026-12-15)

The maintainer, 2026-12-15: "I want the system to automatically choose the correct dance based on the situation when in
bard in a wade, if we have this boon". The boon: "Your dances gain additional bonuses. Hawkstep: Gain 25% resistance to
damage. Wavedance: Ignore 75% of a denizen's resistance. Harrying: Deal 50% bonus damage." The game facts and our
measurements are in `kb/mechanics/mnemosyne-boons.md`, "Songstep"; the code is basher/002 (`ataxiaBasher_bardDancePick`,
pure, with its numbers in `ataxiaBasher_BARD_DANCE`), the hold in basher/001 (`ataxiaBasher_bardDanceWaiting`), the
measurement and the replay in `tools/songstep_report.py <record>` (`--switches`, `--projection`).

**The old rule and what it did.** Wavedance on the boss, Hawkstep at 2+ denizens or ripple 25+, Harrying else (the user,
2026-08-03). In the wade of 2026-12-15 (30 ripples): 139 `dance` sends, 93 switches (45 Harrying, 45 Hawkstep, 3
Wavedance), about 212 s of balance on them; a dance stayed a median 20 s, and the fight in that room went on a median
6 s after a switch (31 under 5 s). Three faults besides the flipping:
- 41 sends were queued by the game ("dance harrying was added to your balance queue.") and wiped by the next round's
  `queue addclearfull`, and the 8 s hold then kept the wrong dance; 5 more had no answer in 8 s.
- At 13:44:53, under blackout, GMCP added `hawkstep` and never removed `harrying`; the list held both until 14:42. The old
  gate read `harrying` as up and sent no dance for 55 minutes (ripples 15 to 25) although it wanted Harrying.
- The boss match took the boss's first word and gave up when it was short: "the Imp Lord" and "Dr. Kortoxian" were never
  the boss (basher/001 `ataxiaBasher_targetIsBoss`, also Death Stare's and the legend deck's guard).

**The rule since 2026-12-15** (each line is a decision-log row with its numbers):
1. **Hawkstep on danger.** Our health over the next 10 s (or the fight, if shorter), projected from how fast it FELL in the
   last 20 s, ends below 50% in Harrying, and Hawkstep (a quarter of the room's damage off) ends at least 5 points higher.
   The fall holds our healing; the room's damage is ours over the 20 s, or the mob database's (`ataxiaMobs.room`, scaled by
   the share of it that reached us in this wade, 0.70 in the record) in a room younger than 10 s. Hawkstep stays while the
   Harrying projection is under 65% and for 10 s of calm after the last danger.
2. **The ripple-25 floor** (the coordinator's ruling on the review of 2026-12-15, from the maintainer's number of
   2026-08-03): from ripple 25, Harrying is never chosen in a room of 2+ denizens, or where the mob database's biggest
   single blow is 30% of our maximum health or more (`ataxiaMobs.room(...).worst.one`, basher/021 `B.ONE`): Hawkstep there.
   Why: at ripples 25-28 the worst 2 s took 6,740 (in Wavedance, Duke Semiro) / 7,978 / 7,028 / 6,807 (in Hawkstep), 49-57%
   of our maximum health (13.8k-13.9k), and 12,863 -> 5,956 in 4 s at 14:46:39-43; no projection saw a burst coming
   (point (b) below). The floor counts as danger for the 10 s of calm. The cost the reviewer estimated: about 355 s slower a
   wade at ripples 25-30.
3. **Wavedance** on the boss of the ripple (it stands under the floor too), or, wherever the floor does not hold (below
   ripple 25, and from ripple 25 in a room of one with no big blow known), on a denizen that CONSIDER
   showed resisting the damage type of the swing we use (flick psychic; punctuate, chosen when psychic is resisted, cutting).
4. **Harrying** else.
5. **A switch must pay.** Into Harrying or Wavedance: a fight left of at least 3 x (dance + swing) = 12.6 s (11.1 s for
   Wavedance) in the dance we have, since +50% gives back a third of it; from no dance, one dance + swing (4.2 s), since the
   first dance is held through the next rooms. Into Hawkstep: the dance + a swing. The fight left: the target's health and the
   other denizens at 4.0 + 0.18 x ripple s each in Harrying (OURS), x1.5 in another dance, a boss as 10. THE ROUND TRIP (the
   coordinator's ruling of 2026-12-15): from ripple 25, Hawkstep into Harrying must pay for the switch back too, 2 x 12.6 =
   25.2 s, because a hand-back there almost always buys a switch back at the next room of 2+ (23 of 56 replayed switches
   were at ripples 25-29 before it). A lone big hitter never gets a hand-back: the floor keeps Hawkstep there.
6. **One send.** After a dance goes, no round goes until it lands (GMCP Add, or the fire line 043-045) or 3.5 s pass; an
   unanswered dance is not tried again for 10 s. The hold sits BELOW the emergency layer: the card (Maran at 20%), Nicator,
   the horn, the class cure and the boon's heal go first, and a round that carries a swarm pull's hit goes too. A clear of
   ours that wipes the queued dance (`cq all`, `queue addclearfull`: the shield's flush, the bloodshield, the wand, Maran, a
   rider) drops it with no backoff (`ataxiaBasher_bardDanceNoteSent`, from `ataxiaBasher_diagnoseNoteSent`). The game's
   "Your state of paralysis prevents you from doing that." (clean-up/015) releases it with a 2 s wait. Prone releases it.
   **Never as the hit of a pull (2026-12-24):** a hit and run keeps that hit for its next ways in, so a dance there was up to three trips into the room
   with no harm done (`ataxiaBasher_bardPullHit`).
7. **What is danced.** The last dance that LANDED. A Remove drops it (every name of the list: a death removes about 20 at
   once), and a whole defence list that names no dance clears it.
8. **Under the Hunter's Avatar: Hawkstep only (2026-12-24).** CLAW, FRENZY and DEVOUR take the place of the blade's round, and only that round asked for
   a dance. So from the first claw on there was none: 827 rounds of the Avatar in the wade of 2026-12-19 (OURS, UNCHECKED), up to ripple 53, and five
   deaths, none of them in Hawkstep. Now `ataxiaBasher_lycanRound` asks for Hawkstep after DEVOUR and before FRENZY: one balance, then a quarter less
   damage for as long as it is held. Whether Harrying's 50% and Wavedance count for a CLAW is not known (UNVERIFIED), so they do not go there.

The numbers are `ataxiaBasher_BARD_DANCE` (basher/002). A key is filled only when missing, so a changed default reaches a
running session at its next restart, not at a reload.

**The replay over the record** (the real code through lupa, at each of the record's 4,999 rounds in a fight; a hit is
scaled to the replayed dance, and our health carries the extra damage of the last 20 s): 35 switches (15 Harrying, 14
Hawkstep, 6 Wavedance), about 77 s of balance, against 93 and about 212 s. By ripple band: 0-4: 3, 5-9: 2, 10-14: 8,
15-19: 11, 20-24: 7, 25-29: 4. Time in a fight: Harrying 2,333 s, Hawkstep 1,250 s, Wavedance 340 s. Lowest health 41%
(ripple 25, as in the record). Where it chooses otherwise: Harrying in the 2-3 denizen rooms below ripple 25 whose fight our
healing met, Wavedance on the Imp Lord and Dr. Kortoxian, Hawkstep on the floor from ripple 25 and on a fall below it. The
round trip applies from Hawkstep only: after the boss at ripple 26 the replay went Wavedance -> Harrying -> Hawkstep (one
switch that a round trip from Wavedance would have saved).

**Not proven.** (a) The replay keeps the record's fights: the time Harrying saves is not simulated, and its health is an
estimate (the extra damage of 20 s, the healing taken to meet the rest). (b) Neither our fall nor the database predicted
the big dips: of 4,999 rounds, the 64 followed by a dip of 3%/s or more were all projected under 1%/s (`--projection`);
below ripple 25 Hawkstep is a reaction to a fall, not a forecast. (c) How much a boss resists, and so whether Wavedance
beats Harrying on it (only above 40% resistance: (1 - 0.25R) / (1 - R) > 1.5), has no source; the boss rule is the user's
of 2026-08-03. (d) CONSIDER's resistance words have no percentage. (e) No live wade has run it.

## Fighting Against This Class
```yaml
priority_cures:
  - impatience: "GOLDENSEAL FIRST, before the bloodroot, also when paralysed (AntiBard since 2026-12-18): only the Sunset's head tonal gives it, so it is the one piece the Bard must prep about nine actions for; MODEL: a Bard's kill share 74% -> 35% (section 'Wave B3', below)"
  - asthma: "Restore smoking ability"
  - slickness: "Restore salve application"
  - anorexia: "Restore eating ability"
  - paralysis: "Restore tree usage"
  - dissonance: "Cure song afflictions"
  - diminished: "EAT BELLWORT when it alone holds back our class cure: it stops the active cure of EVERY class (ABADMIN 3165)"

dangerous_abilities:
  - highsun_head_from_behind: "Gives diminished, after paralysis and generosity. 'Diminished prevents the use of any active cures while afflicted with it' (ABADMIN 3165): no FITNESS, SHRUGGING, BLOODBOIL"
  - finale_burst: "Crescendo -> finale high burst damage (cure crescendo with ash)"
  - refrains: "Affliction pressure delivered by blade moves"
  - bladedance: "Rapier limb prep toward sunrise/sunset"

avoid:
  - "Letting crescendo build toward finale"
  - "Ignoring refrain afflictions"
  - "Letting lock afflictions stack"
  - "Letting the head and an adjacent arm get prepped (four hits each): the Sunset breaks both at once (SUNSET 3161)"

our_reaction: |  # v4.7.560. Not yet seen in a fight
  ataxia_canActive() is false while we have diminished, for every class, so the lock-breaker sends no cure that the game
  refuses and a shield does not wait for one. Algedonic.diminishedFirst: diminished is eaten first when it ALONE holds the class
  cure, a lock grows, the kelp stack is two or more, we can eat and we are not paralysed. The prompt heartbeat asks the same
  function, so it does not take the slot back for asthma. FINALE needs five stacks of crescendo (ABADMIN 3189): at four,
  crescendo keeps the slot also while we are paralysed in a group fight. Two lock afflictions go before it, because FINALE only
  hinders. No filed log shows a class cure under diminished: the
  block rests on the record and on a player's report (classlead #46). One success line under it disproves the rule.

in_play_2026_12_16: |  # Salisa (Woe) against an Apostate, kb/combat/fights/2026-12-16_sprucebruce_vs-bard-salisa.md
  Opener nomos + punctuate (shield and aura in one action). Moderato. Paean on almost every move (each cured
  paralysis is an herb eat that builds crescendo), ode when the blade gives paralysis itself. Head and left arm to
  four hits, Sunset left at the last side slot, two torso jabs from the back (anorexia), prosodion strips deafness,
  then RECITE SLITH: dead at crescendo 4 and 2. Her passive song was BHAJAN (fear). Stannum cut the crescendo.

recommended_strategy: |
  Cure crescendo (ash) before finale lands.
  (Our tracker: an ash eat with crescendo up is charged to crescendo alone. This is measured only with no
  other ash affliction up (kAQnlFAW, L8LSw7xD). With another ash affliction up, which one the eat takes is
  unknown (kb/mechanics/foundations.md #6), and crescendo-first is an assumption, herbs/006.)
  Cure refrain afflictions quickly.
  Prioritize curing lock afflictions.
  Impatience first (above): AntiBard and the Bard pick of the pre-lock heartbeat (Algedonic.bardFirst).
  A Bard has no FITNESS class cure (kb/afflictions/class-cures.md); whether its Fitness MINI skill cures asthma is
  live check 260. Until 2026-12-18 this line said "Apply weariness to block their Fitness".
  Shield and rebounding buy NO delay against a Bard with nomos: nomos + punctuate strip both in one action (BASE 3172,
  3158; log B :13-16), and SLITH, ENDBRINGER and FINALE bypass a shield. Until 2026-12-18 this line said "Rebounding
  helps slow their attacks".
  Pre-restoring the head before a Sunset bought nothing in the model (-4 to +4 points; section 'Wave B3'), so the
  double-leg rule of defence/001 has no Bard row.
  Don't let voyria stick or you can't sip immunity.
```

## Implementation Notes
```
Fixed 2026-11-08, not yet run in Mudlet: vibrato and tremolo (limb_hits_unorganised/003, 004) called a helper deleted
in 3c312975 and threw before setting ataxiaTemp.tvBal. The parry branch of six blade_dance triggers and of the morningstar
whirl (616) no longer throws on killTimer(numbRight) after a left-arm numb, so the parried limb is recorded.

Offense entry points (bard/001_LeviBard.lua):
- bard.dispatchOne() / levibardone()  — sunrise kill route, sunset tempo
- bard.dispatchTwo() / levibardtwo()  — tempo-gated sunset, shorter chain
- Shared preamble bard.preDispatch(): sets bardflick, clears envenomList, runs calcPreps.

State machine:
- Crescendo builds via tAffs.crescendo; bladefinale flag => finale burst.
- bardflick set when target has >=3 of FLICK_AFF_LIST (14 affs), threshold 3.
- Refrain chosen by bard.refrainFor(move, limb) -> bard.selectRefrain(skip): the first REFRAIN_AFFS affliction
  the target lacks, never the one the move gives by itself; when all are held, paean (ode if the move gives paralysis).
- Shield => 'blade punctuate <t> nomos'; rebounding alone => the chain's own move carrying nomos.
- Both dispatchers always end in an attack: when nothing else fits, the torso jab (with mild trauma held a torso
  hit re-gives asthma, ABADMIN TONAL 3167). Never the bare wield prefix, which wipes the queue (review of 08fe4711).
- calcPreps starts the target's limb record (all 0) and reads a missing rapier value as 0: before 2026-12-16 the
  first press on a new target threw and sent nothing. The solo echo is said only on a change (ataxia_echoOnChange).
  Both found by test_press_echo_gate when zz/xx got their Bard branches.
- Bare globals owned by triggers: bardtempo/bardtempostance/bardtemposequence,
  bardsunset, bardsunrise, bladefinale, rapierdamage, envenomList.

Edge cases:
- Voyria is their class-specific lock aff
- Our Bard no longer envenoms a fang after Sunset (wave B1); a weapon venom stays the only way to darkshade or voyria (R4)
- Crescendo builds and can burst via finale
- Sagas vs Woe have different abilities
```

## Movement in the tower: BACKFLIP, not LEAP (v4.7.217)

User, 2026-08-06: *"when in bard, we should BACKFLIP (direction) instead of Leap as it is
faster balance."* Acrobatics BACKFLIP recovers quicker than the chitin-greaves LEAP, and every
tactical move in Mnemosyne is a retreat made because something is going badly -- the balance we
get back is the balance we spend curing.

Applied in `S._tacticalGo` (`mnemosyne/009_Swarm_Tactics.lua`) via `S.moveVerb(dir)`: the pull
retreat, the low-HP escape, the re-entry and the forced disengage. The normal sweep already
WALKS (`_exploreMove` sends a bare direction), so there was never balance to save there.

**LEAP is kept wherever a wall is known to stand** -- `_escapeSuffix` wall-mode (both
branches), the wall-mode re-entry, and the explorer's "a wall blocks the way". Those jumps
exist to clear our OWN icewall, and greaves-LEAP is the ability confirmed to do that in both
directions (it is why re-entry needs no melt). **Whether BACKFLIP crosses an icewall is not
confirmed**, and guessing wrong is not a slow move -- it is a silent no-op in the indoor low-HP
escape, i.e. the anti-death ladder livelocking at crash HP, the exact failure the LEAP was
introduced to fix. `moveVerb` disambiguates from `wallRaised[room]` and falls back to LEAP when
the wall state cannot be resolved.

*Open:* if backflip does clear icewalls, the wall branch can be dropped and all four sites
converted. One in-game test settles it -- raise a wall with the bracers and backflip that edge.

## Acrobatics defence

The defence is toggled with `acrobatics on` / `acrobatics off` (not `defence acrobatics`).

## The bash performance: the attack eats the lyre (v4.7.232)

**Rewritten on 2026-12-24** (the readiness check of a Bard's wade; RCA `docs/reviews/rca-bard-song-and-avatar-2026-12-24.md`). The rules now:

1. **One server alias.** `setalias lvsong unwield shield/remove lyre/wield lyre/compose <list>`, then `queue addclearfull free lvsong`. Mudlet splits a sent
   line at each `;`: until then only `remove lyre` was in the queue, and `wield lyre` ran at once with both hands full. OURS, 2026-12-19: "You have no free
   hands to wield a Lasallian lyre.", then no song for 38 to 803 s.
2. **It asks first** who owns the queue (`ataxiaBasher_queueOwnedWhy`: an escape, a pull, a tumble, a shield, a last stand), because it clears the queue. It
   also waits while we are prone, bound, in aeon, or in danger (`ataxiaBasher_bardDanger`, point 4).
3. **The song is owed** (`ataxiaTemp.bardSongOwed`) until a line of the game says that it plays: triggers `performance_tracking/001`, `006` and `007`. With no
   answer, or the refusal of `008`, it goes again after 5 s: three tries in one room with denizens, then in a clear or another room, eight tries in all.
4. **The hold** (`ataxiaTemp.bardComposeHold`, 3 s) keeps the attack back, because the attack wields the shield again. An emergency ends it
   (`ataxiaBasher_bardComposeHolds`, basher/001): an escape that owns the equilibrium, or `ataxiaBasher_bardDanger`: health at the higher of 50% and the
   flee line, the shield line when a shield can go, a last stand that is on or would start now (55% with Echo of Nemuritoaure; only with a denizen here
   and no way out), or the damage alarm. The hold stands above the danger level, so until then the last stand's shield and the wand of reflection waited
   for the song too. A new danger rule with a line of its own goes into `ataxiaBasher_bardDanger`.
   **A song that still waits leaves the queue in the same moment** (`ataxiaBasher_bardSongDrop`: `clearqueue free`), and in front of each shield. This
   does not wait for a round: `ataxiaBasher_tryAttack` asks above the binds, because under paralysis, a web or a stun no round goes, and `free` runs at
   the cure, before the shield. The mark `ataxiaTemp.bardSongQueuedAt` says "our song is in `free`, and nothing else of ours is": the send wrapper
   (misc_scripts/031, `ataxiaBasher_bardSongSeen`) ends it when a line empties `free` or puts another command into it (all but `lvbash` and `diagnose`, which
   LEVI asks for again), so the drop never deletes a step out. The game takes a queue command during a stun (OURS: `queue addclear` 2026-11-12 13:37:16, `cq` 2026-12-02 11:04:14).
5. **Each round wields the rapier and the shield**, also a round of the Hunter's Avatar (`lycRiders`): until then the lyre stayed in the hand of the shield
   for the rest of the wade.
6. **The 15 minute timer sings only while the basher is on**, as the triggers `002` and `005` do: the song clears every queue and takes the shield off.

**How it was before (v4.7.232).** `ataxiaBasher_bardCompose` sent `remove lyre;wield left lyre;compose ...` **raw**, and the
basher dispatches an attack on the next prompt -- which **re-wields the shield into the left
hand**. The lyre was pulled out between `wield` and `compose`, so compose failed with *"How are
you going to perform a song without your instrument wielded?"* while the echo still said
*"composed"*. We announced a performance that never started, then bashed unbuffed for 15
minutes.

The fix of that time was a queued line with `;` in it (one entry only in the comment, not in the game) and the hold.

*General shape: any multi-command setup that changes what is in our HANDS races the attack
dispatcher, because the attack re-wields. Queue it as ONE alias, hold the attack, let an emergency end the hold, and read the game's answer.*

## The shield round (2026-12-24)

A denizen with a shield gets one attack: `blade punctuate <target> nomos`. Punctuate goes past a shield (ABADMIN 3158), a flick is blocked by it (3211), and
the nomos refrain breaks a denizen's shield (3175) before the blade lands (3172). It costs BALANCE: 2.00 s BASE, 1.8 to 1.9 s OURS, so live check 75 is
answered for that part. Until then the round was `blade punctuate <target> paean` and a flick behind it: the flick never had a balance, our next rebuild wiped
it, and nothing broke the shield. It also stood down for an escape as if it cost equilibrium, and with Warmarch the hit of a pull was then a flick into the shield.

## Battlerage runs on the SHARED slots (v4.7.230)

Bard owns no rotation table. `moulinet` gates on `battleRage_Timers.small`, `howlslash` on
`.large`, `trill` on `.special`; `cyclone` carries its own epoch stamp
(`ataxiaTemp.bardCycloneAt`), and so does `charm` since 2026-12-21 (`ataxiaTemp.bardCharmAt`, 43 s BASE,
`ataxiaBasher_bardCharmReady`). Until then charm had no cooldown gate, on the reason that rage limits it. A refused charm
costs no rage and no free charge, so it stood in front of trill, howlslash and moulinet for as long as it was on cooldown.

Those names were missing from `BR_READY_MAP`, so *"You can use Moulinet again."* was matched by
trigger 328, passed to `ataxiaBasher_brReady`, found nothing and was **dropped** -- we then waited
out the rest of a hardcoded 17s timer the game had already ended. Now mapped. **Do not map
`charm` to a slot**: clearing one on its ready line would free an unrelated ability. The line clears charm's own stamp.

## Shadow Tempo (boon, v4.7.241)

*"Increase the bonus damage when striking denizens from the back position with bladedance
attacks to 100%."*

Bladedance moves us around the target on its own -- *"carries you with lethal promise to the
blindspot"*, *"carries you back around to face"* -- so the back position arrives without being
chosen. Doubling its bonus makes it worth **keeping**: `charm` and `trill` are the two abilities
that reposition us, so while `mnemShadowTempo` is held AND `bardtempo == "back"` they yield to
plain damage.

Not while the Lupus claws are held and no denizen shield is up (2026-12-24): the Avatar's rounds make no bladedance, so `bardtempo` keeps the side of the
last blade swing, and a `back` that froze there held charm and trill back.

Reads `bardtempo`, which the tempo triggers (`tempo/001-004`) have maintained all along -- a
second position flag would have been two sources of truth for one fact. Gated on the boon:
without it the back bonus is small and the crowd abilities are worth more.

**The test is `ataxiaBasher_bardDoubledBack()` (basher/001).** It had the name `ataxiaBasher_bardBackBonus` until v4.7.591. Since
v4.7.562 a later script (basher/002) gave that name to the SIZE of the bonus, a number, which is always true in Lua. So for that
time every bard hunt skipped charm and trill, with or without the boon (seen in the live client with `debug.getinfo`).

## Deadly Flourish (boon, v4.7.301)

*"Your bladedance flourish ability now deals additional cutting damage to all denizens in your
location when used on a denizen. This can only occur once every 15 seconds."* User: *"if we have
this boon, we should use flourish every 15 seconds."*

**AB Flourish (Bladedance 3151, in-game AB 2026-09-16):** `BLADE FLOURISH <target>`, **2.10
seconds of balance**, "Works on/against: Adventurers and denizens" (the wiki's "Adventurers"
was stale). *"This elegant flourish with your blade may
not inflict any harm, but it'll certainly give you the opportunity to adjust your footwork while
your partner is spellbound by your peerless grace. In practice, you will advance two positions
through the bladedance immediately (so from front to back, side to front, back to side)."* First
time this ability appears anywhere in the package -- nothing in PvP uses it.

**What the AB dictates** (`ataxiaBasher_bardFlourish`, `basher/002_Class_Bashing.lua`):

| Fact | Source | Handling |
|---|---|---|
| 2.10s of BALANCE, same as flick | AB | it **REPLACES the swing** (the Songstep rule: eq rides, balance replaces); the battlerage still rides. A flourish round has no flick in it -- that is the price the user has accepted for the AoE |
| "Adventurers and denizens" (AB 3151, pasted 2026-09-16 -- the wiki text used on 2026-09-14 said adventurers only) | AB | the boon is NOT the denizen permit; flourish works on denizens natively. The `type(target) == "number"` gate stays because the basher's targets are denizens and a player target is never its business |
| once every 15s | boon | `FLOURISH_CD` 15s, send-side stamp + the v4.7.129 in-flight replay hold (`bardFlourishPendingAt`, 4s), because the flourish fire line is **uncaptured** -- move the stamp to the confirmed line once one is seen |
| "all denizens in your location" | boon | **2+ denizens** (v4.7.313, user: "only use flourish with multiple denizens and the boon, or in the front stance to get to the back stance" -- the later instruction; v4.7.302 had removed the gate at the user's request). The footwork policy covers the lone mob |
| advances TWO positions | AB | **the moment matters for footwork** (below) |
| shielded target | -- | skipped, so the punctuate breaks the shield first (the dance's rule); a Songstep dance switch outranks it for the same balance |

**Footwork is why WHEN matters.** The whole bard basher is built around the back-position bonus
(AB Footwork, doubled by Shadow Tempo), and a flourish moves us two positions:

| From | To | Verdict |
|---|---|---|
| front | back | best case -- straight to the bonus position, skipping every front and side swing the tempo would have charged |
| back | side | forfeits the remaining back swings, but lands two hits from back again where the natural cycle (back -> front) is five away |
| side | front | **the one loss** -- two hits from back becomes five |

So the pick **never fires from `side` while `bardtempo` is readable** (the same flag Shadow Tempo
reads, maintained by `tempo/001-004`). The hold is bounded twice over: the dance itself carries us
out of side within four hits (adagio), and `FLOURISH_SIDE_HOLD_MAX` (10s) caps it in case the
flag goes stale -- a flourish's own two-step jump may not print the position line we track. An
unreadable position (`nil`/`false`) fires: the user's rule is every 15 seconds, and a hold on a
fact we cannot read is a hold we cannot justify.

**The replay comes first (2026-12-24).** A round goes out several times for one balance, and each send clears the queue. The footwork flourish ends its own
reason when it is picked (once for each visit to the front), so the next round was a flick and wiped it: 85 of the 99 that went off balance on 2026-12-15 never
landed (OURS, UNCHECKED). Now a flourish that waits is sent again for 4 s, before its reasons are asked: at the front, on the same denizen.

**In a pull** a footwork flourish never goes (it does no harm), and the boon's may. A flourish that a hit and run or the last swing kept goes back in as a flick,
unless the boon's 15 s are over (`ataxiaBasher_bardKept`).

**Fire line, captured 2026-09-15** (highlighted chartreuse bold, `highlighting/062`):

```
You weave a Soulpiercer through the air in a dazzling display, the music of your bladesong
sweeping forth to wash over Seasone the Industrious while your feet shift to a new stance.
```

Two substring fragments (`through the air in a dazzling display` / `while your feet shift to a
new stance`) because it wraps at the player's width. Neither contains the word "flourish" -- the
only "flourish" lines in the tree are HIGHSUN's (*"With a flourish of <weapon> you step smoothly
into..."*, `blade_dance/005`) and an enemy bard's. It feeds `ataxiaBasher_bardFlourishConfirm`:
the 15s restarts from the LANDED moment (the queued flourish executes a balance after the pick's
send stamp) and the in-flight replay is released. The send-side stamp stays as a floor -- the line
prints with or without the boon, so it does not latch the flag, and a missed confirmation must
cost one window rather than a re-fire every hold. The boon's own AoE line is still unseen.

Flag `mnemDeadlyFlourish`: BOONS row (`mnemosyne/084`), claim intercept, run-start reset,
confirmed run-end reset (+ the three `ataxiaTemp.bardFlourish*` stamps). Seeded in
`010_Boon_Seed.lua` with the description above, no rarity (not shown on the capture).

## Group round (`sr`)

### Design (on the group lock engine since wave B1, 2026-12-17)

Entry: `bard_groupDispatch()` (`src_new/scripts/levi_ataxia/levi/levi_scripts/bard/002_Bard_Group.lua`). The installed
`sr` alias routes a Bard to it with the reason "truelock first, then damage"
(`src_new/aliases/levi_ataxia/for_levi/levi_062424/154_Group_(All_Classes).lua`). The maintainer, 2026-12-17 (R1): in a
group the truelock comes first, damage second. The engine is `ataxiaGroupLock` (`.claude/projects/group-lock/README.md`);
the Bard hands it `bard.GROUP_SPEC` and builds the round from its picks. Until wave B1 the round was "damage with group
support": the refrain picker on a flick or a torso jab, and three queue entries.

**The piece table (`bard.GROUP_SPEC`).** One round carries ONE blade move and ONE refrain (REFRAIN 3172: "the refrain hits
before the bladedance attack"), so each round can give two pieces. Every piece costs the round, BASE 2.20 s of balance
(`kb/classes/abadmin.json`: HIGHSUN 3165 and SUNSET 3161 2.20 s, JAB 3150 and FLICK 3211 2.10 s); the costs are equal on
purpose, so the engine's own order (impatience first) decides.

| Piece | Kind | How | Precondition |
|---|---|---|---|
| impatience | move | SUNSET (head tonal) | the head and an adjacent arm one hit from a break (`bard.calcPreps`) |
| paralysis | refrain | paean; also HIGHSUN head or arm from the back | - |
| asthma | refrain | ode; also JAB torso from the side | - |
| slickness | refrain | ghazal; also the Sunset's arm tonal | - |
| anorexia | move | JAB torso from the back | our dance position is back (`bard.bladeAff`) |
| weariness, haemophilia, recklessness, confusion | move (class blocker) | HIGHSUN arm or head, JAB arm from the back (`bard.GROUP_MOVES`) | the move gives it now: the record's "first affliction your foe does not have" |
| stupidity | move (class blocker) | SUNSET (head break) | as impatience |
| addiction, lethargy, nausea | darkshade buffer (`universal`) | gusheh, elegy, JAB torso from the front | inert: we give no darkshade, so the engine never offers that route |
| voyria | - | our gap (`kb/classes/venom-gaps.md`) | `handaxe = false` (R4; live check 297) |

**Rungs, first match wins.**

| Rung | Pick |
|---|---|
| rung 0 finisher | `bard.specialRound`: RECITE ENDBRINGER on a truelock (voice ready, not paralysed), or a wanted FINALE; one queue entry; the recital hold (`bard.reciteHeld`) holds the next presses |
| rung 1 punctuate (shield) | `blade punctuate <t> nomos` (Salisa's log B :13-16) |
| rung 2 nomos (rebounding) | the engine's move with the nomos refrain (log B :671-676) |
| rung 3 lock | the engine's picks (`bard.groupAssign`), in this order: (1) a truelock piece only a move gives now (anorexia, impatience) takes the move and the first refrain piece the move does not give takes the refrain; (2) else a refrain piece our position gives by the move (paralysis by a back highsun, asthma by a side torso jab) goes in the move so that the refrain carries another truelock piece; (3) else a class blocker only a move gives takes the move; (4) else the refrain carries the one piece and the damage move goes |
| rung 4 damage | no piece to give: flick until earworm is tracked, then the torso jab, with the shared refrain picker (never the move's own affliction) |

### Guards, queue and the charge

The checks are class, target, aeon, balance and equilibrium, the target present, the rebound hold, the prone-shield hold,
combatQueue and the solo helpers loaded; then combatQueue's prefix (`bard.roundPrefix`: its pickups dropped), Deliverance,
a target changed by combatQueue, the recital hold, our paralysis and both arms out (`ataxia_selfArmsOut`; JAB 3150
"Requires arms: 1"). On the last two the prefix goes alone (its stand, parry or shield still matter). Every hold returns
its reason and is said when it changes (`ataxia_echoOnChange`): a held key off balance prints it once.

**One queue entry.** `queue addclearfull freestand <prefix>wield left lyre;wield right rapier;<blade>` through the round
shim (`ataxia_roundDeliver`, `ataxia/003`): one server alias, `lvfreestand` (or `lvfree` with `stand` first). With raw
delivery (`aconfig rounds raw`, or the basher on) the shim leaves a `;` chain alone and Mudlet would queue only its first
command, so the round goes as before wave B1: the prefix alone, then `queue addclearfull free wield left lyre`,
`queue add free wield right rapier`, `queue add free <blade>` (the tier-1 review of 3c96cba22, F5); the blade's own run
line charges its pieces.

**The charge on the game's line.** The engine rests a piece sent `G.REPEAT_LIMIT` (4) times with no line showing it land.
The Bard's round charges it only when the GAME RUNS the round: the run line
`[System]: Running queued <q> command: <alias or command>` (trigger `clean-up/001_Queue_Scanning.lua` calls
`bard.groupRan`). A round that went out keeps its engine pieces pending (`ataxiaTemp.bardGroupPending`); the run line of
that alias (its text holds the round's blade) charges them once; a newer round replaces the pending one uncharged (the
game's ADDCLEARFULL replaced the queued one too); a run after a target change charges nothing. Why not at the send: with
balance up every press sends (the repeat rule skips a round only off balance), so ten presses 0.43 s apart would charge
ten times and rest a piece that lands. With the game's queue lines off (`CONFIG SHOWQUEUEALERTS`) nothing is charged, so a
piece that never lands cannot rest; after three such rounds the round says so once (per target: a run line seen on one
target does not silence the next; in raw mode the line says so). KNOWN LIMIT (the same as the Apostate's F7,
`docs/reviews/rca-apostate-phase2-2026-12-17.md`): the run line is matched against the alias body we sent LAST, so a press
that rewrites the alias between the game firing the round and its run line reaching us charges the newer round's pieces,
or none.

### What the group simulator says (MODEL, UNCHECKED)

`C:/Python314/python.exe -B tools/sim/group/group_sim.py --seeds 100 --ours Bard --policy fixed --policy engine`
(`--bard-per 1` for the lower bound). The model has no dance position, so it gives our seat both pieces of a round every
round (`per 2`, the upper bound) or the refrain's only (`per 1`); the Sunset's impatience is left out (no limb model).
FIXED is the `sr` before wave B1 (the refrain's piece only). Truelock share and median s, pooled over five victims (the
priest's voyria caps every cell at 80%):

| Allies | FIXED | ENGINE per 2 | ENGINE per 1 |
|---|---|---|---|
| Serpent | 19% 57.4 s | 78% 23.8 s | 45% 51.1 s |
| Apostate + Shaman | 80% 5.0 s | 80% 2.9 s | 80% 5.0 s |
| Infernal + Psion | 0% | 0% | 0% |
| Blademaster + Monk | 0% | 42% 12.9 s | 0% |
| Serpent + Apostate + Shaman | 80% 3.2 s | 80% 2.1 s | 80% 3.2 s |
| Serpent, Blademaster, Magi, Psion | 26% 6.5 s | 54% 6.5 s | 30% 6.5 s |
| Blademaster, Monk, Psion, Runewarden | 56% 7.5 s | 78% 5.0 s | 64% 7.5 s |

With Infernal + Psion nobody gives impatience (none of them does, and the model leaves out our Sunset): no truelock. (Superseded by wave B3: the engine's Psion row gives impatience by OVERHAND; this cell is the run before it.)

### Game evidence and live checks owed

Captured effects are narrow evidence, not proof of the whole rotation:

- Paean precedes a blade hit and applies paralysis:
  `kb/raw/logs/2026-11-01_nikita_depthswalker-vs-bard_win_L8LSw7xD.txt:125`.
- Flick applies crescendo and Earworm and deals damage:
  `kb/raw/logs/2026-11-01_nikita_depthswalker-vs-bard_win_L8LSw7xD.txt:178`.
- Ghazal applies slickness:
  `kb/raw/logs/2026-11-01_nikita_depthswalker-vs-bard_win_kAQnlFAW.txt:3509`.
- Prosodion applies sensitivity without deafness in the shown state:
  `kb/raw/logs/2026-11-01_nikita_depthswalker-vs-bard_win_kAQnlFAW.txt:3143`.
  It strips deafness in another state: `kb/raw/logs/2026-11-01_nikita_depthswalker-vs-bard_win_L8LSw7xD.txt:431`.
- Torso Jab deals damage and can be parried:
  `kb/raw/logs/2026-11-01_nikita_depthswalker-vs-bard_win_kAQnlFAW.txt:1344` and
  `kb/raw/logs/2026-11-01_nikita_depthswalker-vs-bard_win_L8LSw7xD.txt:290`.
- Earworm is cured by smoking elm or cinnabar: `kb/raw/live/affliction_show/earworm.txt:6`.
  A smoke followed by its cure is captured in
  `kb/raw/logs/2026-11-01_nikita_depthswalker-vs-bard_win_L8LSw7xD.txt:200`.
- A Bard wears a lute, takes a Shield of Absorption in the left hand, then lands Paean and a blade hit:
  "Anzerloi puts on a court bard's lute" at
  `kb/raw/logs/2026-11-01_nikita_depthswalker-vs-bard_win_L8LSw7xD.txt:122`, shield at `:123`,
  left hand at `:124`, Paean at `:125`, paralysis at `:127`, blade hit at `:128`.
  This captures a refrain without a wielded lute. It does not verify our lyre keywords or worn-item handling.
- The game's captured Refrain record lists Paean, Bhajan, Gusheh, Ode, Ghazal and Elegy effects
  (`kb/raw/abadmin/composition_refrain_3172.txt:14`, `:15`, `:18`, `:19`, `:20`, `:21`).
  Prosodion's sensitivity is captured in the victim log cited above. The remaining checks below concern
  our live execution, not whether these stated effects have a captured game record.

The following operational facts remain **UNVERIFIED**. ABADMIN is the game's stated rule, not a landed
attack. Evidence checked includes the cited records in `kb/raw/abadmin/`, the cited victim logs in
`kb/raw/logs/`, and the Earworm record in `kb/raw/live/`. These do not show our outbound commands or
confirm our existing triggers. Each row below identifies the live evidence still needed.

| ID | UNVERIFIED fact and source | Check | Where it shows |
|---|---|---|---|
| B1 | Punctuate strips rebounding before shield. `kb/raw/abadmin/bladedance_punctuate_3158.txt:11`; existing tracker `src_new/triggers/levi_ataxia/for_levi/leviticus/blade_dance/003_Raze_Two.lua:41`. | Use the shield rung with shield alone, aura alone, then both. Confirm each remaining defence and refrain delivery. | Our punctuate hit, defence loss and target state after each press. |
| B2 | Flick's full position matrix: crescendo at front, Earworm at side, both at back. `kb/raw/abadmin/bladedance_flick_3211.txt:12`. | Capture our Flick at each position and compare the existing tracker. | Our hit, position and target affliction lines. |
| B3 | Earworm increases blade damage as it persists. `kb/raw/abadmin/bladedance_flick_3211.txt:23`. | Compare the same blade attack before Earworm, while it persists, and after its cure with other conditions held fixed. | Victim health-loss lines and Earworm gain/cure. |
| B4 | Our execution of Torso Jab's full position matrix: nausea, asthma, anorexia. Stated in `kb/raw/abadmin/bladedance_jab_3150.txt:15`, `:19`, `:24`. | Capture each position on a target without the expected affliction, including back-position anorexia. | Our Jab and victim affliction lines. Nausea is already captured at `kb/raw/logs/2026-11-01_nikita_depthswalker-vs-bard_win_kAQnlFAW.txt:2152`, `:2154`. |
| B5 | Ode refrain applies asthma. `kb/raw/abadmin/composition_refrain_3172.txt:19`. | Select ode with paralysis present and asthma absent. | Our refrain and victim asthma gain. |
| B6 | Elegy refrain applies lethargy. `kb/raw/abadmin/composition_refrain_3172.txt:21`. | Reach elegy in the shared picker and capture its effect. | Our refrain and victim lethargy gain. |
| B7 | Bhajan refrain applies dizziness. `kb/raw/abadmin/composition_refrain_3172.txt:15`. | Reach bhajan and distinguish its refrain from its passive song. | Our refrain and victim dizziness gain. The passive fear line at `kb/raw/logs/2026-11-01_nikita_depthswalker-vs-bard_win_kAQnlFAW.txt:3140` is not proof. |
| B8 | Gusheh refrain applies addiction. `kb/raw/abadmin/composition_refrain_3172.txt:18`. | Reach gusheh and capture the effect on an unaffected target. | Our refrain and victim addiction gain. |
| B9 | Our fixed `wield left lyre`, `wield right rapier` sequence, keyword resolution, and handling of a worn lyre or an unusable arm remain UNVERIFIED (`bard/002`, `decide`: the parts of every round). The songblessed-rapier requirement is captured in `kb/raw/abadmin/bladedance_harmonise_1444.txt:12`. The worn-lute, left-hand-shield, Paean sequence is captured in `kb/raw/logs/2026-11-01_nikita_depthswalker-vs-bard_win_L8LSw7xD.txt:122`, `:124`, `:125`, `:128`. | Keep the current wield sequence for this fix. Check our equipment from worn-instrument and shield states, and with either arm unusable. | Our wield lines and the blade hit or refusal. The other Bard's equipment does not establish how our keywords resolve. |
| B10 | The listed balance/equilibrium checks and paralysis refusal apply to these attacks. `kb/raw/abadmin/bladedance_flick_3211.txt:30`, `:36`; `bladedance_jab_3150.txt:29`, `:35`; `bladedance_punctuate_3158.txt:13`, `:19`. | Capture actual refusals/recoveries. Check that the round holds and resumes on the corresponding state. | Game refusal, GMCP vitals and the decision-log hold. |
| B11 | The round as ONE queue entry (since wave B1; before, three `free` entries) runs as intended and feeds the existing Bard triggers, and its run line charges the engine's pieces (live checks 332 and 333). | Run each rung through the installed alias and switch the called target between rounds. | `setalias lvfreestand ...`, the queued-command run line, our hit and refrain lines, V3 state and the next decision. |

### Validation and limits

Tests: `src_new/tests/test_bard_group.lua` (the real round shim, `haveAff`, the engine, `bard/001`, `bard/002`, the run-line
trigger and the installed `sr` alias; V3's answer stubbed): the piece in each slot from each position, the Sunset, the
blocker, the damage rung, shield and rebounding, no engine, one queue entry, the finisher and its hold, the charge on the
run line (the held key, another command's run line, a replaced round, a target change, the said-once line, the engine's
rest), the ordered guards, the decision log and the alias. Each rule was reverted once and a test failed (wave B1,
2026-12-17: 19 break-backs in this file, 10 in the routes file). The held key for `zz`, `xx` and `sr` together: `src_new/tests/test_bard_routes_2026_12_17.lua`.

Limits: the position-giving moves trust `bardtempo` (the tempo triggers); the Sunset in a group fires only on preps another
round made (the group round itself never preps a limb); a fixed torso jab can be parried (as before).

## Wave B3: the opponent model, the stall detector and the defence (2026-12-18)

The overnight class build (the PM's brief of 2026-12-17: "adapts in its system to kill depending on what the target is
doing"). Every number here is MODEL, UNCHECKED: `tools/sim/bard/bard_sim.py` with its perfect tracking and its victims that
cure by our package's default priorities (`kb/sim/rules.json`). The simulator does NOT tie the victim's own offense to his
paralysis (one constant disrupt rate), so it undervalues paralysis as tempo; that is the open risk of the order change.

**What was built (offense, `bard/001`).**
- **The solo refrain order** (`bard.SOLO_LOCK_ORDER`, `bard.soloOrder`): the truelock pieces a refrain gives go in the order
  the target cures them LATEST first. With no confident model the order is fixed, asthma > paralysis > slickness (the
  default curing cures asthma at 7, paralysis and slickness at 3: the order a confident model of a default-curing victim
  would give). With `ataxiaOpponent.confident(target)`, his learned `rank`s. Every `zz`/`xx` decision row ends its refrain
  with what it read (`refrain ode (order DEFAULT (model not confident: 2.0 votes, 6 needed): asthma > paralysis >
  slickness)` or `order source MODEL conf 0.70: he cures paralysis last (rank paralysis 9, ...)`). `bard.config.soloOrder =
  "table"` puts back `bard.REFRAIN_AFFS` (paralysis first). The group round `sr` keeps the table.
- **The fill order** was NOT changed: paralysis (back highsun) and asthma (side torso jab) never come from the same
  position, so their order in `bard.FILL_MOVES` never decides a round.
- **The stall detector** and its switch (route table above), and **the spec setting** (SLITH row above). The review of
  2e23a3895 (MEDIUM) found its clock set once and never reset: a lost lock read as "60 s" stalled at once, and a later
  fight on the same name inherited it. It now restarts from the last round that saw the truelock stand (also the round
  that sends the recital), and it is cleared when the impatience is cured, on a new target and on a death
  (`ataxia_bardFinaleClear`). The impatience order of the defence is taken back once we no longer face a Bard (LOW).
- **The maintainer's general rule** (2026-12-17, "Yes for all classes": a piece fixed by an earlier rule may move when
  `ataxiaOpponent.confident(target)`): the solo refrain order is that rule for the Bard. Paralysis, first by the old
  table, moves to where his learned order puts it while the model is confident; the fixed order applies otherwise.

**Simulated before it was built** (`--fork zz_b2 --fork zz_b3o --fork zz_b3`, 300 seeds a cell; `zz_b3o` = `zz_b2` + the
order from a confident model, which for these victims is their priority table, an upper bound; `zz_b3` adds the stall switch).
Kill share, the mean over the 10 victim rows:

| x bal | `zz_b2` (shipped before) | `zz_b3o` (+ order) | `zz_b3` (+ stall switch, 15 s) |
|---|---|---|---|
| 0.905 | 69.4% | 78.1% | 79.9% |
| 1.0 | 24.1% | 33.4% | 32.0% |

Per row at x0.905 (Monk, Runewarden, Blademaster, Serpent, Magi, Passive, Psion, Depthswalker, Alchemist, Jester):
`zz_b2` 72 36 48 87 55 77 66 93 94 65; `zz_b3o` 85 58 44 92 68 88 77 97 97 75. The median truelock time on Monk, Magi and
Jester fell from 53-56 s to 28-29 s (100 seeds). The stall switch at 10/15/20/30 s: 80.3/79.9/79.5/76.0% at x0.905,
31.9/32.0/31.7/32.4% at x1.0, against 78.1% and 33.4% without it (it helps Blademaster at x0.905, 44 -> 60, and hurts it at
x1.0, 12 -> 6); a gate "at most one piece missing" never fired. So it ships OFF. The scratch sweep scripts were not kept;
the forks and knobs are in the simulator (`zz_b3o`, `zz_b3s`, `zz_b3`, `--vprio`, `--vset`).

**Defence against a Bard (what was built and what was not).**
- **Impatience first** (`Algedonic.AntiBard`, `Algedonic.bardImpatience`, and `Algedonic.bardFirst` for the pre-lock
  heartbeat; `algedonic_defense_1.0/001`). Simulated with the victim's impatience at priority 1 (`--vprio impatience=1`,
  200 seeds, mean over the 10 victim rows): a Bard's kill share fell from 74.3% to 34.8% (fork `salisa`) and from 80.1%
  to 38.0% (`zz_b3`) at x0.905; at x1.0 from 28.4% to 9.9% and 32.1% to 11.1%. Priority 2 gave the same; anorexia
  raised as well added nothing. The order does not yield to paralysis (paean gives it almost every move).
- **Pre-restoration of the head or an arm before a Sunset: NOT built.** The victim knob `--vset 'prerestore=["head"]'`
  (a restoration when the head and an adjacent arm are one hit from a break, at most one each 8 s, as defence/001's
  double-leg rule) moved a Bard's kill share by -3.7 to +4.1 points (head) and -4.5 to +2.8 (arms), forks `salisa` and `zz_b3`, x0.905 and x1.0, 200 seeds: no gain the model can see.
  The Sunset's arm tonal gives slickness in the same strike, so no salve goes on after it; a healed head is a head the
  Bard can break again for a second impatience. The kill-limb row is in `kb/classes/kill-limbs.json` ("Bard").
- **Shield and rebounding**: no delay (nomos), recorded above. **Parry**: paean paralyses almost every move and a
  paralysed parry does nothing (`.claude/projects/defense/README.md`), so no Bard parry rule.

**Tests** (each broken back on 2026-12-18): `src_new/tests/test_bard_adaptive_2026_12_18.lua` (19: the order with no
model, with a confident one, with one that is not confident and one that throws, the table setting; SLITH and its 16 s
voice; the stall clock against a held key, its restart at our recital, a new target; the switch off and on, a prepped
arm, a shut cure, a cure never seen), `test_classlead_fixes.lua` "bard-impatience-first" (5), `tools/test_bard_sim.py`
(`WaveB3`, and the Lua constants `STALL_SECS`, `SOLO_LOCK_ORDER`, `BLOCK_MOVES` read from `bard/001`). The older Bard
files pin their moves with `bard.config.soloOrder = "table"`.

**Live checks**: rows 520-523 of `docs/live-checks.md`.

### Wave B3 notes for the dossier

What a Bard does to us, what delays it, and what we know (2026-12-18). Grades: BASE (a game record), ANOTHER PLAYER (a
named logger), OURS, MODEL (the simulator, UNCHECKED), UNVERIFIED.

**Strengths.**
- One action carries a blade move AND a refrain: two lock pieces per 2.0-2.2 s of balance (BASE: REFRAIN 3172, the costs
  in `kb/classes/abadmin.json`).
- Nomos + punctuate strip shield and rebounding in one action (BASE 3172, 3158; ANOTHER PLAYER, Salisa log B :13-16).
- The kill (SLITH, ENDBRINGER) bypasses shield and prismatic, and our cures during the channel did nothing in both of
  Salisa's kills (BASE 3228, 3201; ANOTHER PLAYER, the fight doc's K rows).
- Every non-ash eat builds crescendo, which speeds the recital (BASE FLICK 3211, SLITH 3228).
- HIGHSUN from the back gives diminished: no active cure for any class (BASE 3165).

**Weaknesses.**
- Impatience only from the Sunset's head tonal (BASE 3161, 3167): about nine actions of head + arm prep (ANOTHER PLAYER).
- No FITNESS class cure and no shield of its own (`kb/afflictions/class-cures.md`); its Fitness MINI skill: UNVERIFIED (live check 260).
- One voice balance: 16 s (SLITH) or 25 s (ENDBRINGER) between recitals (BASE).
- Paralysed it cannot recite (BASE: "Useable paralysed: No").
- Low armour (classlead #260, ANOTHER PLAYER).

**What delays it (a delay, never a stop).**
- Goldenseal for impatience before the bloodroot: BUILT (AntiBard); MODEL 74% -> 35%.
- Ash early (crescendo back to 1): BUILT (`crescendo` priority, AntiBard's crescendo-at-four rule).
- Bellwort when diminished alone holds our class cure: BUILT (v4.7.560, never seen in a fight).
- Keep deafness up if deafness stops the recital: UNKNOWN (live check 261).
- Pre-restoring the head or an arm: NO gain in the model (above).

**Knowledge.**
- KNOWN: the Sunset's limbs and tonals (BASE 3161, 3167; ANOTHER PLAYER in two logs); the refrain lands before the blade
  (BASE 3172); SLITH's 16 s voice and pre checks (BASE 3228); ENDBRINGER's 25 s (BASE 3201).
- BELIEVED: the five-piece gate is what a recital needs (ANOTHER PLAYER, two kills); deafness blocks the recital
  (ASSUMPTION of the model).
- UNKNOWN: whether a cure breaks a channel; our Bard's PvP balance factor (live check 259; the model's kill share moves
  from about 78% to 33% on it); our rapier damage per hit; the cure order of the people we fight against OUR Bard (the
  opponent model learns it live: `levi opponent <name>`).


## Bard review fix round (fx-class, 2026-12-17)

LOW findings of `docs/reviews/rca-overnight-adaptive-2026-12-17.md` on `bard/001`; tests in `test_bard_adaptive_2026_12_18.lua` (28).
- **The choices were not saved.** `bard.setting(key, value)` validates and saves `spec`, `soloOrder`, `stallBlock` and `song` in `ataxia.settings.bard`; `bard.loadSettings` reads them at load (and at the first round when `ataxia.settings` was not there yet). `lua bard.config.spec = "woe"` still works for the session. Use `lua bard.setting("spec", "woe")` to keep it.
- **`xx` (`dispatchTwo`) lacked the stall block.** It now reads `bard.stallBlockMove` as `zz` does (the move only with `bard.config.stallBlock`, the reason in the decision log).
- **`xx`'s Sunset hard-coded bhajan.** It takes `bard.refrainFor("sunset", side)` as `zz` does (the solo lock order; paean on a bare target).
- **Simulator (`bard_sim.py`).** (1) The stall clock now ports `bard.stallState`: impatience held, and the latest of the first Sunset, our last recital and the last round that saw the truelock stand. (2) The fill order of a confident model (`model_fill`) is in no live code, and `zz_b3o`/`zz_b3` used it; removed (the shipped `FILL_MOVES` order everywhere). MODEL, UNCHECKED, 300 seeds, ten victim rows, x0.905 / x1.0: `zz_b2` 69.4 / 24.1, `zz_b3o` 78.1 / 33.4 (both unchanged: the fill order never decided a round), `zz_b3s` 69.1 -> 67.4 / 22.0 -> 24.1, `zz_b3` 79.9 -> 75.5 / 32.0 -> 33.5. The stall switch therefore gains nothing over the order alone (x0.905: -2.6 points; x1.0: +0.1), which confirms that it ships OFF.

## Dossier

The index `kb/classes/dossiers.json` reads this section (`tools/kb_dossiers.py`). Each bullet: text, then its source (Known/Believed/Unknown add `conf:` and, for Believed/Unknown, `ask:`).

### Strengths
- Every Sagas route ends in RECITE ENDBRINGER, which bypasses starburst and channels faster with more crescendo stacks (source: .claude/classes/bard.md:38; kb/raw/abadmin/sagas_endbringer_3201.txt)
- Highsun gives diminished, which blocks the active cures of EVERY class (FITNESS, SHRUGGING, BLOODBOIL) (source: .claude/classes/bard.md:637; kb/raw/abadmin/bladedance_highsun_3165.txt)
- A group truelock is built on the lock engine (`sr`), and a fill move gives each missing piece from our position (source: .claude/classes/bard.md:38)
- Woe Bard killed with RECITE SLITH at crescendo 4 and 2 after paralysis, head and arm prep (source: kb/combat/fights/2026-12-16_sprucebruce_vs-bard-salisa.md)

### Weaknesses
- Impatience comes ONLY from the Sunset's head tonal (head plus adjacent arm one hit from a break): one fragile source (source: .claude/classes/bard.md:38)
- ENDBRINGER cannot be used while paralysed and needs 25 s of voice (source: .claude/classes/bard.md:38; kb/raw/abadmin/sagas_endbringer_3201.txt)
- No ability gives darkshade and none blocks a sip, so the universal darkshade and voyria routes are not ours (source: .claude/classes/bard.md:38; kb/classes/venom-gaps.md)
- FINALE needs five crescendo stacks; an ash or stannum eat takes crescendo back (source: .claude/classes/bard.md:637; kb/raw/abadmin/composition_finale_3189.txt)

### Delays it
- Eating ash or stannum before five stacks resets crescendo and delays FINALE (source: .claude/classes/bard.md:637; kb/combat/fights/2026-12-16_sprucebruce_vs-bard-salisa.md)
- Restoration of the head or arm delays the Sunset, unless slickness blocks it (source: .claude/classes/bard.md:38)
- Paralysis stops ENDBRINGER and the voice routes (source: .claude/classes/bard.md:38)
- Weariness blocks the target's FITNESS (source: .claude/classes/bard.md:637)
- Rebounding slows the blade moves (source: .claude/classes/bard.md:637)
- Goldenseal for impatience before the bloodroot (our AntiBard set) cut the Bard kill share in the simulator from 74% to 35% (MODEL, UNCHECKED) (source: .claude/classes/bard.md:1076)

### Known
- ENDBRINGER: `upon its final word they shall be cast from this life`, bypasses starburst (conf: BASE | source: kb/raw/abadmin/sagas_endbringer_3201.txt)
- FINALE needs five stacks of crescendo (conf: BASE | source: kb/raw/abadmin/composition_finale_3189.txt)
- Diminished prevents every active cure (conf: BASE | source: kb/raw/abadmin/bladedance_highsun_3165.txt)

### Believed
- An ash eat with crescendo up is charged to crescendo alone, measured only with no other ash affliction up (conf: ANOTHER PLAYER | ask: log:an ash eat with crescendo AND another ash aff up, which one went | source: .claude/classes/bard.md:637; kb/mechanics/foundations.md)
- A class cure fails under diminished (conf: BASE | ask: log:a class cure sent under diminished, success or refusal line | source: .claude/classes/bard.md:637; kb/raw/abadmin/bladedance_highsun_3165.txt)
- PROLOGUE ENDBRINGER completes the channel in 3 s of balance, once per 5 minutes (conf: BASE | ask: game:AB SAGAS PROLOGUE | source: kb/raw/abadmin/sagas_prologue_3284.txt)

### Unknown
- Whether ENDBRINGER is a tale PROLOGUE can complete (`Not all tales can be completed in this way`) (conf: NONE | ask: spar:PROLOGUE with ENDBRINGER set up | source: kb/raw/abadmin/sagas_prologue_3284.txt; .claude/classes/bard.md:38)
- Our rapier damage figures, needed before damage is a route (conf: NONE | ask: log:flick and torso jab damage lines in a fight (live check 262) | source: .claude/classes/bard.md:38)
- Whether any Bard ability can block a sip (conf: NONE | ask: game:AB BLADEDANCE | source: .claude/classes/bard.md:38)
- Whether a Bard in a group fight sets up PROLOGUE ENDBRINGER before the fight (classlead #389 would remove the cooldown) (conf: NONE | ask: maintainer:Do you want PROLOGUE ENDBRINGER prepared before a group fight, given the 20 s of voice it costs? | source: .claude/classes/bard.md:38)
- Whether a cure breaks a recital channel (conf: NONE | ask: spar:a Bard recital with a cure sent mid-channel, the channel line or its break | source: .claude/classes/bard.md:1076)
- Our Bard's PvP balance factor; the model's kill share moves from about 78% to 33% on it (MODEL, UNCHECKED) (conf: NONE | ask: log:our Bard's blade balance times in a fight (live check 259) | source: .claude/classes/bard.md:1076)
