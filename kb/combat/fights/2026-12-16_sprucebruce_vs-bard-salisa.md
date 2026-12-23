---
title: Sprucebruce (Apostate) vs Salisa (Bard, Woe), two spars, both lost to SLITH
sources:
  - kb/raw/logs/2026-12-16_sprucebruce_apostate-vs-bard_loss_1cmdikIP.txt
  - kb/raw/logs/2026-12-16_sprucebruce_apostate-vs-bard_loss_EP_u7Wfg.txt
  - kb/raw/abadmin/bladedance_*.txt, composition_*.txt, woe_slith_3228.txt, sagas_endbringer_3201.txt
code:
  - src_new/scripts/levi_ataxia/levi/levi_scripts/bard/001_LeviBard.lua
  - src_new/scripts/levi_ataxia/levi/levi_scripts/bard/002_Bard_Group.lua
---

# Sprucebruce (Apostate) vs Salisa (Bard, Woe): two spars, both lost to SLITH

The maintainer shared two Mudlet exports, 2026-12-16 ("fight logs against bard here so you can see what they are
doing and improve our own offense"). Both are spars against the Bard Salisa, seen from the victim's seat.

- **Log A** = `kb/raw/logs/2026-12-16_sprucebruce_apostate-vs-bard_loss_1cmdikIP.txt` (862 rows).
- **Log B** = `kb/raw/logs/2026-12-16_sprucebruce_apostate-vs-bard_loss_EP_u7Wfg.txt` (778 rows).
- Row numbers below are `A:<row>` and `B:<row>`.

## Who and what the logs can show

- **The logger.** The export title says "Infernal profile", but the class is **Apostate**: evil eye curses
  ("Your attempt to invoke the evileye was so clumsy", A:522), daegger, pentagram, Baalzadeen and nightmare demons.
  Its name is not printed; the demons it commands are "loyal to Sprucebruce" (A:12, A:18). So the logger is read as
  Sprucebruce (SINGLE, an inference). He wields a Shield of Absorption (A:648).
- **Salisa** is a Bard of **Woe** (Cyrene): her kill is RECITE SLITH (the tale of Woe and Death's Demise, A:776,
  A:805, A:855; ABADMIN `woe_slith_3228.txt`).
- **No time.** Neither log has a time in its prompts (`kb_log_import` counts 0 stamps; `kb_timing` and `kb_replay` skip
  both). Every "when" below is a row order. `Balance used: 1.7s.` lines are the LOGGER's own balance, never hers.
  Her balance, her artefacts and her timings are unknown: any number about her is ANOTHER PLAYER (Salisa), unknown kit.
- **Logger echoes, not game text:** `[AFF]: X` (his GMCP gain or loss), `[DEF]: X`, `Damage Taken : left arm | 21.0`
  and the 6-number tuple `( head, torso, left arm, right arm, left leg, right leg )` (his own limb model, a constant
  21 per hit: a setting, not a measurement), `[Warning] Your left arm is prepped!`, `-- Target Gained X --`,
  `[ Deadeye ] ...`, `[Strategy]: ...`, `(( Herb Balance ))`, `[OUTR]: ...`. The prompt's `Parrying: <limb>[...]` lists
  his afflictions in short form (`LA2 H2` = left arm and head at level 2).
- **Tools.** `opponent_model.py` and `pvp_scorecard.py` read only our recorder format (`HH:MM:SS.mmm <kind>`), so
  both skipped these logs ("no opponent or no rows"). `kb_events.py` covers the four Serpent logs only. The table below
  was read by hand and checked with a grep of her lines.
- **Tells** are filed verbatim, as in the earlier logs (`2026-11-01_claes_..._WO7tC3kL.txt` row 1): one from Salisa
  ("I'm going to assume ready", B:1) and one from the logger (A:65).

## Her offense, every action in order

Position = her place in the bladedance (FOOTWORK). She moves after the row named "to your flank" (side),
"behind you" (back), "back to your front" (front). The limb column is the LOGGER's model, given for shape only.

### Log A

| # | Row | Pos | Refrain (its line) -> affliction | Blade move (its line) -> affliction | His limb model after | His answer |
|---|---|---|---|---|---|---|
| 1 | A:94-97 | enter | nomos: "The nomos of Salisa sings out as it shatters the shield surrounding you." | punctuate: "The staccato song ... punctuates a flurry of blows"; "strikes only air" (no aura up) | 0 | none |
| 2 | A:131-139 | front | paean ("slams into you with all the weight of history's greatest triumphs") -> paralysis | highsun left arm ("steps in close, her blade slicing at your left arm" / "cut into the tendons beneath") -> clumsiness | LA 21 | magnesium A:142, tree A:146 |
| 3 | A:179-186 | front | paean -> paralysis | highsun left arm -> clumsiness; his Shield of Absorption takes the damage | LA 42 | magnesium A:189 |
| 4 | A:234-242 | front | paean -> paralysis | highsun left arm -> clumsiness; "around to your flank" | LA 63 | elixir A:247, magnesium A:252 |
| 5 | A:275-283 | side | paean -> paralysis | highsun left arm ("a line of icy fire across the bone") -> weariness | LA 84, "prepped" A:286 | magnesium A:288 |
| 6 | A:316-324 | side | paean -> paralysis | highsun head ("scrapes against your skull") -> addiction; "dances behind you" | head 21 | magnesium A:343 |
| 7 | A:366-373 | back | **ode** ("leaves you gasping for breath") -> asthma | highsun head ("slashes into the back of your head, a line of keening ice") -> paralysis | head 42 | magnesium A:384 |
| 8 | A:409-418 | back | **ghazal** ("brings sweat to your skin") -> slickness; also strips his fangbarrier | highsun head -> paralysis; "back to your front" | head 63 | magnesium A:442 (cures slickness) |
| 9 | A:461-465 | front | paean | **flick** ("a keening note raising from the blade's lunge" / "A rich, vibrant hum") -> crescendo | - | magnesium A:473: crescendo builds on the eat (A:476) |
| 10 | A:503-510 | front | paean -> paralysis | highsun head ("rings in your ears as the point cuts deep") -> clumsiness | head 84 | magnesium A:514 |
| 11 | A:547-555 | front | paean -> paralysis | highsun right arm -> weariness; "to your flank" | RA 21 | magnesium A:558 |
| 12 | A:601-606 | side | paean -> paralysis | jab torso ("between your ribs as your breath becomes laboured") -> asthma (already held) | torso 21 | magnesium A:620 |
| 13 | A:644-658 | side | paean -> paralysis | **SUNSET left** ("Like a setting sun ... cutting across your left shoulder") -> broken left arm, damaged left arm, shield dropped, slickness, damaged head, stupidity, impatience; "behind you" | head, LA broken | plumbum A:672 (stupidity) |
| 14 | A:687-693 | back | **bhajan** ("The sinister implications of Salisa's refrain") -> dizziness | jab torso ("cold steel sinks low into your unprotected back") -> anorexia | torso 42 | none (anorexia) |
| 15 | A:714-719 | back | ode (asthma held) | jab torso -> anorexia (held); "back to your front" | torso 63 | none |
| 16 | A:737-743 | front | ghazal (slickness held) | highsun left arm -> weariness | - | none |
| 17 | A:763-770 | front | **prosodion** ("brings misfortune unto you") -> "Your hearing is suddenly restored." (his deafness defence gone) | highsun left arm -> haemophilia | - | none |
| K | A:776, A:805, A:855 | - | RECITE SLITH, three stages, no blade action between | - | crescendo 4 at the start (A:771), 6 at the end (A:823) | elixir, potash, plumbum (health 77% at A:823): no effect |

Death at A:861. He held asthma, blindness, clumsiness, crescendo, damagedhead, damagedleftarm, haemophilia,
paralysis, slickness and weariness (A:858).

### Log B

| # | Row | Pos | Refrain -> affliction | Blade move -> affliction | His limb model after | His answer |
|---|---|---|---|---|---|---|
| 1 | B:13-16 | enter | nomos -> shield shattered | punctuate -> "The anti-weapon field surrounding you shatters": BOTH defences gone in one action | 0 | resmokes rebounding B:17 |
| 2 | B:47-52 | front | paean -> paralysis | flick -> crescendo | - | magnesium B:56; crescendo 3 by B:62 |
| 3 | B:93-100 | front | paean -> paralysis | highsun left arm -> clumsiness | LA 21 | stannum B:91 (crescendo 3 -> 1), tree B:133 |
| 4 | B:143-151 | front | paean -> paralysis | highsun left arm -> clumsiness; "to your flank" | LA 42 | magnesium B:156 |
| 5 | B:192-200 | side | paean -> paralysis | highsun left arm -> weariness; shield absorbs | LA 63 | syphon B:208, magnesium B:211 |
| 6 | B:239-248 | side | paean -> paralysis | highsun left arm -> weariness; "behind you" | LA 84 | magnesium B:253 |
| 7 | B:295-302 | back | **ode** -> asthma | highsun head -> paralysis | head 21 | magnesium B:311 |
| 8 | B:342-349 | back | **ode** (asthma held) | highsun head -> paralysis; "back to your front" | head 42 | magnesium B:359, aurum B:391 (asthma) |
| 9 | B:396-401 | front | paean -> paralysis | highsun head -> recklessness (he held clumsiness and weariness) | head 63 | focus B:407 |
| 10 | B:458-463 | front | paean -> paralysis | highsun head -> recklessness | head 84 | focus B:471 |
| 11 | B:513-521 | front | paean -> paralysis | highsun right arm -> clumsiness; "to your flank" | RA 21 | magnesium B:525 |
| 12 | B:565-571 | side | paean -> paralysis | jab torso -> asthma | torso 21 | magnesium B:572 |
| 13 | B:622-637 | side | paean -> paralysis | **SUNSET left** -> broken left arm, damaged left arm, slickness (fangbarrier stripped B:631), damaged head, stupidity, impatience; "behind you" | head, LA broken | plumbum B:655 |
| 14 | B:671-676 | back | **nomos** -> "shatters the anti-weapon field" (rebounding) | jab torso -> anorexia: it LANDED in the same action | torso 42 | none |
| 15 | B:692-699 | back | **prosodion** -> "Your hearing is suddenly restored." | jab left arm ("bites into your left arm just below the shoulder") -> weariness; "back to your front" | - | none |
| K | B:718, B:733, B:771 | - | RECITE SLITH, three stages | - | crescendo 2 at the start (B:701) | syphon, tree back (B:729): no effect |

Death at B:777 with anorexia, asthma, blindness, crescendo, damagedhead, damagedleftarm, impatience, paralysis,
slickness and weariness (B:774).

## What she does

- **Opener.** Punctuate with the NOMOS refrain. The refrain hits first (ABADMIN `composition_refrain_3172.txt`), so
  nomos breaks the shield and punctuate takes the aura: both in one action (B:13-16). In log A the aura was not up
  and the punctuate struck air (A:97).
- **Rebounding alone later:** nomos rides a damaging blade move. It breaks the aura and the jab lands (B:671-676).
- **Tempo: Moderato** (ABADMIN `bladedance_tempo_3159.txt`: 3, 2, 2). Front 3, side 2, back 2 in both logs; the
  opener punctuate is not counted (4 front rows before the first "flank" line in each log).
- **Only two parts prepped: head and left arm**, four hits each (A #2-6, #6-10; B #3-6, #7-10), then Sunset left on
  the fifth. No torso prep (torso at one hit), no leg hit at all. Sunset is not the kill: it closes the lock
  (impatience from the head tonal, slickness from the arm, ABADMIN `bladedance_tonal_3167.txt`; stupidity from the
  head break, CONFLICTS #105).
- **Sunset at the LAST side slot**, both times, two actions after both parts were ready (A #11-12, B #11-12): the back
  slots that follow are torso jabs from the back, which give anorexia (ABADMIN `bladedance_jab_3150.txt`). At the
  Slith start both victims held asthma, slickness, anorexia (B), impatience and paralysis.
- **Refrain never repeats the blade's own affliction.** Paean (paralysis) on every front or side move, ode or ghazal on
  every highsun-head-from-the-back (A #7-8, B #7-8: that strike itself gives paralysis, ABADMIN
  `bladedance_highsun_3165.txt`), paean on the side torso jab (which gives asthma itself, A #12, B #12).
- **Paean against a cured paralysis.** He cured paralysis at once every time (magnesium), but each eat built the
  crescendo (ABADMIN `bladedance_flick_3211.txt`: every non-ash herb builds it; "Song swells" after the eat, A:476).
- **One flick per fight** (A #9, B #2). The crescendo then grows from his herb eats and from her passive song: her
  performance is BHAJAN (fear lines "Salisa's bhajan of trouble and toil", A:200, B:60). Stannum cuts it
  ("The building crescendo about you is greatly diminished", A:597-598, B:91-92).
- **Prosodion right before the saga**, both times, when he had raised deafness (A:762-764, B:690-693). Whether
  deafness blocks a recital is UNVERIFIED.
- **The kill: RECITE SLITH** (Woe), at crescendo 4 (A) and 2 (B), on a locked target, three stage lines, no blade
  action between. The Sagas twin is ENDBRINGER (ABADMIN `sagas_endbringer_3201.txt`, the same crescendo rule). The
  stage time is not known (no stamps).

## Her defence and curing

| | Log A | Log B |
|---|---|---|
| Bloodroot (paralysis, after every curse) | 9 | 11 |
| Kelp | 7 | 2 |
| Goldenseal (impatience) | 1 | 4 |
| Prickly ash (hypersomnia from his nightmare) | 1 | 2 |
| Tree | 3 | 2 |
| Focus (his echo "Target Used Focus") | 4 | 0 |
| Diamond vial (elixir) / pipe | 4 / 0 | 0 / 5 |
| "A song can be heard on the edge of hearing as the air distorts about Salisa." | 1 | 2 |

- **No FITNESS**: a Bard has none (`kb/afflictions/class-cures.md`); she ate kelp for asthma.
- **No shield** of her own in either log. Rebounding by pipe in log B ("aura of rebounding around Salisa", B:154,
  :389, :686, :738); each one went just before her next attack (B:191, :395, :691, :770).
- The "song ... air distorts" line is followed each time by one of her afflictions gone in his tracker (A:455-458,
  B:160-161, B:528-530). It reads like the SONATA movement (ABADMIN `composition_sonata_3180.txt`: "healing one at
  random"). UNVERIFIED.
- **No parry line** in either log ("parr" in lower case: 0 rows), although he parried a limb all through.

## Her mistakes

- A #1: punctuate into no aura. Nomos on a damaging move would have broken the shield (refrain first) and dealt the
  hit: UNVERIFIED for a shield (only the aura case is in the logs, B #14).
- Refrains for afflictions he already held: ode A #15 (asthma), ghazal A #16 (slickness), ode B #8 (asthma); and the
  side torso jab A #12 gave asthma he already held. Our picker takes the first MISSING affliction, so it does not do this.

## The Bard route research (TAOM handover, 2026-12-16): its single claims against these logs

`E:/TAOM-handover/sessions/achaea-bard-prep-route-2026-12-16.md`.

| Claim | Verdict | Line |
|---|---|---|
| (a) Asthma comes with blade attacks: the Ode refrain | PROVEN | A:366-367 "Salisa's refrain leaves you gasping for breath." / "[AFF]: Asthma" |
| (a) ... and the side torso jab | PROVEN | B:567-570 "...between your ribs as your breath becomes laboured." / "[AFF]: Asthma" |
| (a) A broken torso (mild trauma) re-gives asthma on each hit | NOT TESTED: she never broke the torso | torso at one to three hits, A:606, :693, :719 (his model) |
| (b) A head break gives impatience and stupidity | PROVEN | A:646 Sunset, A:653-656 "[AFF]: Damagedhead", "[AFF]: Stupidity", "[AFF]: Impatience" |
| (b) A torso break gives asthma | NOT TESTED | no torso break in either log |
| (c) Sunset needs head + ADJACENT arm, not the torso; both break, impatience + slickness at once | PROVEN | A:646-656 (torso at 21, A:606); B:624-635 |
| (c) Sunset is not the kill; the kill is Endbringer or Slith | PROVEN for Slith | A:855-861 "At last Salisa brings you to tale's end ..." / "You have been slain by Salisa." |
| (c) After Sunset, the Bhajan finale | NOT SEEN: no FINALE in either log | - |
| (d) About 4 hits prep a part, the 5th breaks | CORROBORATED for head and arm: four hits each, then Sunset breaks both. Her per-hit damage d is then 20 <= d < 25 (UNCHECKED: from her choices, no parry, no damage line) | A #2-5 and A:286 "prepped"; A:644-657 |
| (d) The route is 4 head + 4 arm + 5 torso + Sunset | REFUTED as her route: no torso prep | A #1-13 |
| (e) FITNESS cures asthma for knights, monks and others | NOT TESTED (neither fighter has it) | - |

## Our offense against hers

`001_LeviBard.lua` is the solo offense; `002_Bard_Group.lua` the `sr` group round. Before 2026-12-16:

| She does | Our code at that point (before) | Verdict |
|---|---|---|
| Nomos + punctuate strips shield and aura in one action | Punctuate with the paean refrain (001 dispatchOne :384-386, dispatchTwo :528-530, 002 :114-121) | WORSE: a shield and an aura took two actions. BUILT |
| Nomos rides a damaging move under rebounding alone | Punctuate (no damage, no prep) | WORSE. BUILT |
| Sunset when head + adjacent arm are ready | dispatchOne tested `tAffs.mildtramua` (a misspelling of `mildtrauma`): Sunset never fired on preps (:398-403); dispatchTwo wanted the torso as well (:536-554) | WORSE. BUILT (AB rule) |
| Sunrise (torso + adjacent leg) | Wanted head, arm, torso and leg (:405-416) | WORSE (needless prep). BUILT; she did not use it |
| Refrain never repeats the blade's own affliction | `selectRefrain()` ignored the move: paean with highsun-head-from-the-back | WORSE. BUILT |
| Refrain for a missing affliction only | First missing affliction (:172-181) | BETTER than hers |
| Sunset at the last side slot | dispatchTwo has exactly this slot (`sunsetSlot`); dispatchOne fires at once | UNKNOWN which is better; the slot is kept |
| Back-slot torso jabs for anorexia after Sunset | dispatchOne: `bardsunset` sent a fang jab envenomed with slike (:392-394) | WORSE in the simulator: built in wave B1 (2026-12-17, the fill route; the fang dropped; `.claude/classes/bard.md`, "Kill routes (all)") |
| RECITE SLITH / ENDBRINGER to kill a locked target | No RECITE ENDBRINGER in `src_new` (git grep, 2026-12-16; the only recital is `recite haidar`, `ataxia/004_Aff_gains_losses.lua`:415) | WORSE: we had no kill. Built in the Bard phase 2 build (`.claude/classes/bard.md`, "Adaptive offense") |
| Prosodion to strip deafness before the saga | Prosodion is 5th in the picker, for sensitivity | Built in wave B1 (2026-12-17, `bard.deafStripRound`); whether deafness stops the saga is live check 261 |
| BHAJAN as the passive song | Login composes `paean sonata scherzo maqam prelude` (`login/001_Login_Function.lua`:204) | UNKNOWN. Recommendation |
| Right-leg prep | dispatchOne's right-leg branch sent `heelsnap ... left` (:469-471) | A BUG. Fixed |

One finding outside the logs: **no alias in the package calls `bard.dispatchOne`, `bard.dispatchTwo`,
`levibardone` or `levibardtwo`** (git grep of `src_new/aliases`, `src_new/scripts`, 2026-12-16): `zz`, `xx` and `vv`
had no Bard branch. Only `sr` reached Bard code, and the maintainer's live profile had no alias for it either
(coordinator, 2026-12-16). Fixed the same day: `zz` runs `bard.dispatchOne`, `xx` `bard.dispatchTwo`; `zz` also got the
Pariah (`pariah.dispatch`, also keyless). Gate: `src_new/tests/test_zz_class_routes.lua`.

## Built (2026-12-16)

Tests: `src_new/tests/test_bard_salisa_2026_12_16.lua` (16 cases, each with its break-back).

1. **Nomos strips.** Shield -> `blade punctuate <t> nomos`; rebounding alone -> the chain's own move with nomos (solo
   and group). The fang jab carries no refrain, so under rebounding it is punctuated first, as before.
2. **Sunset and Sunrise on their records.** dispatchOne: Sunset on head + adjacent arm, Sunrise on torso + adjacent
   leg; dispatchTwo: Sunset in its slot without the torso. `mildtrauma` spelled as the game spells it (both
   misspellings gone); the right-leg heelsnap goes right.
3. **The refrain skips the blade's own affliction** (`bard.bladeAff`, `bard.refrainFor`), from our dance position.

## Recommendations (not built: these logs cannot prove them)

1. **The kill: RECITE ENDBRINGER** (our maintainer is in Mhaldor, so Sagas) on a target that holds asthma,
   slickness, anorexia, impatience and paralysis, as both Slith starts did. Unknown: how long a stage takes per
   crescendo stack, what interrupts the channel, whether the target can walk out. Needs AB ENDBRINGER read in game and
   one Bard spar of ours with the recorder on.
2. **Prosodion before the saga** if deafness blocks a recital: ask the game (HELP, AB) first.
3. **After Sunset, torso jabs from the back** for anorexia, in place of the fang + slike jab; and the Sunset slot in
   dispatchOne. Needs one of our own Bard fights to compare.
4. **BHAJAN as the PvP song.** Her crescendo grew with each passive hit; whether fear is worth more than paean's
   bleeding is not measured.
5. ~~A key for the solo offense~~: done 2026-12-16 (`zz`, `xx`).
