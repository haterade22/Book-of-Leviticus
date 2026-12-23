# Serpent vs Antoninus (Dragon): a spar against a "test dummy", fought as if he were a Runewarden

> Source: `kb/raw/logs/ours/2026-12-17_161653_Antoninus.log` (our recorder, v4.7.733, millisecond rows; 919 lines).
> OURS, one log (SINGLE). The maintainer, 2026-12-17: a spar, outdoors on Mhaldor Road, Antoninus "as a test dummy"; he
> never attacked. Times below are seconds after 16:16:53.212 (the first row) unless a clock time is given; `:N` is a line
> of the log. What our tracker believed is marked "tracker" (it is a belief, not a game line).

## The fight in six lines

1. We opened with DISPEL, PINSHOT, a FLAY of his rebounding and the adder, then three `dstab <t> darkshade curare`
   (the darkshade route of v4.7.733, which believed darkshade kills in 26 s outdoors), hypnosis and suggestions.
2. He cured paralysis with magnesium after every curare (12 landings, 12 magnesium eats): curare bought his eat balance
   and nothing else.
3. The darkshade from 16:17:01.742 stayed 30.3 s: five sunlight ticks 6.05 s apart (OURS), cured by ferrum after the
   fifth. No paralysis line from the target's side, no death.
4. At 16:17:20.174 (gecko + slike) the tracker held asthma, slickness, anorexia and impatience with his tree on its
   14 s rest: every cure channel shut but the Dragon's class cure. 1.89 s later he keened (Dragonheal) at 16:17:22.061,
   0.08 s before our voyria landed, and sipped it away at 16:17:22.431.
5. The maintainer stopped at 16:17:23.4 (`cwq all`, `cq all`, "Okay."); he cured to clean and raised a shield.
6. Our system fought him as a Runewarden: `[ClassDetect]: Switched curingset to: knights (vs Runewarden)` (the
   maintainer's screen). His HONOURS said Dragon. The NDB took the HONOURS, the curing set never heard it (fixed:
   `.claude/projects/curing/README.md`, "A stored class ages").

## Timeline

| t (s) | Clock | What | Log |
|---|---|---|---|
| 0.00 | 16:16:53.212 | `dispel`, `purge`, bow, PINSHOT (foot), then whip: `flay <t> rebounding curare`, `order adder kill` | :3-69 |
| 2.74 | 16:16:55.948 | FLAY strips rebounding and his fangbarrier (sileris), second lash paralysis | :55-63 |
| 2.82-3.21 | | magnesium, quicksilver apply, pipe: he cures at once | :67-79 |
| 4.82, 6.65, 8.53 | 16:16:58.031 ... | `dstab <t> darkshade curare` x3; tree at 5.11 takes the first darkshade, ferrum at 8.29 the second | :110-202 |
| 4.8-7.37 | 16:17:00.582 | HYPNOTISE, trance | :105, 16:17:00.582 |
| 8.53 | 16:17:01.744 | SUGGEST hypochondria; 10.45 SEAL 3; 12.41 SNAP; hypochondria fires at 15.57 (3.15 s after the snap) | |
| 10.45 | 16:17:03.666 | `dstab <t> curare xentio` | |
| 12.41 | 16:17:05.624 | FLAY rebounding again (it came back at 11.68) | |
| 14.15 | 16:17:07.359 | `dstab <t> curare kalmia` (asthma) | |
| 14.48 | 16:17:07.696 | first sunlight tick (scream) | :371 |
| 15.86, 17.86 | | `dstab curare vernalius` (weariness), `dstab gecko curare` (slickness, and his sileris sloughs) | |
| 15.86, 17.86, 21.57 | | HYPNOTISE refused: "The mind of Antoninus is too alert ..." (3.4, 5.4 and 9.2 s after the snap) | |
| 19.15 | 16:17:12.364 | his second tree (14.04 s after the first) | :474 |
| 19.85 | 16:17:13.058 | IMPULSE confusion + BITE kalmia (asthma, slickness) | |
| 21.57 | 16:17:14.780 | FLAY rebounding (third time) | |
| 23.32 | 16:17:16.533 | IMPULSE masochism + BITE monkshood: impatience (tracker) | |
| 25.11 | 16:17:18.319 | IMPULSE stupidity + BITE curare | |
| 26.96 | 16:17:20.174 | `dstab <t> gecko slike`: slickness + anorexia. HYPNOTISE accepted (14.5 s after the snap) | |
| 28.85 | 16:17:22.061 | "Antoninus lets out a great keening, casting the impurities from his form." | :758 |
| 28.93 | 16:17:22.141 | our `dstab <t> curare voyria` lands | |
| 29.02-29.22 | 16:17:22.229-431 | argentum eat (anorexia gone), quartz vial sip (voyria gone, tracker) | :797 |
| 30.2-31.2 | 16:17:23.4-24.4 | the maintainer: `cwq all`, `cq all`, "Okay." | |
| 33.2 | 16:17:26.419 | his third tree (14.06 s after the second) | :833 |
| 38.67 | 16:17:31.885 | fifth tick; 0.19 s later ferrum (:864): the darkshade ends | :861 |
| 38.9 | 16:17:32.159 | his shield | |

## Our rounds and what each landed

Every round was one `queue addclear freestand purge` and the attack, behind five commands that the game refused each
time: `order adder kill` ("already hostile"), `g body`, `g gold` ("I see no ..."), `stand` ("You are not fallen"),
`wield shield dirk` ("already wielding"): 13 of each of the first four refusals and 23 "already wielding" lines (OURS, counted in the log).

| Round | Sent | Landed (game line) | What it bought |
|---|---|---|---|
| 1 | FLAY rebounding curare | rebounding, sileris off; paralysis | the strip; paralysis eaten 0.08 s later |
| 2-4 | DSTAB darkshade curare (x3) | paralysis x3, darkshade x3 | darkshade from 16:17:01.742 stuck 30.3 s; each paralysis eaten |
| 5 | DSTAB curare xentio + SEAL | paralysis, clumsiness | clumsiness: a knight's parry blocker (the Runewarden belief) |
| 6 | FLAY + SNAP | strip; paralysis; hypochondria (3.15 s later) | the strip again |
| 7 | DSTAB curare kalmia | paralysis, asthma | asthma, smoked 5.13 s later (16:17:12.489) |
| 8 | DSTAB curare vernalius | paralysis, weariness | weariness (half the Dragonheal block) |
| 9 | DSTAB gecko curare | slickness, paralysis; sileris sloughed | slickness |
| 10 | IMPULSE confusion + BITE kalmia | confusion, asthma, slickness | the kelp stack |
| 11 | FLAY rebounding curare | strip; paralysis | the strip (third) |
| 12 | IMPULSE masochism + BITE monkshood | masochism, impatience | focus shut |
| 13 | IMPULSE stupidity + BITE curare | stupidity, paralysis | |
| 14 | DSTAB gecko slike + HYPNOTISE | slickness, anorexia | the soft lock (asthma, slickness, anorexia) with impatience |
| 15 | DSTAB curare voyria | paralysis, voyria | voyria, 0.08 s after his keening: sipped 0.29 s later |

## His cures (OURS: the recorder's millisecond rows)

| Channel | Uses | Timing |
|---|---|---|
| Eat | 24 (13 magnesium, 4 argentum, 4 ferrum, 2 aurum, 1 plumbum) | median 1.633 s between eats (23 gaps, 1.491-2.561 s): his eat balance is about 1.5-1.65 s |
| Magnesium after our paralysis | 12 of 12 landings | median 0.67 s; 0.08-0.12 s when his eat balance was ready (4 times) |
| Tree | 3 (16:16:58.320, 16:17:12.364, 16:17:26.419) | 14.04 and 14.06 s apart |
| Focus | 3 (16:17:13.133, 16:17:16.194, 16:17:27.041) | 3.06 s, then none while impatience held |
| Smoke (pipe) | 5 | 9.29, 6.78, 17.96, 1.84 s apart |
| Apply (quicksilver) | 3 | 16.31, 13.17 s apart |
| Sip (quartz vial) | 2 (16:17:22.431, 16:17:27.247) | the first 0.29 s after our voyria |
| Dragonheal (keening) | 1 (16:17:22.061) | 1.89 s after the soft lock closed |

He let the darkshade sit 30.3 s while he ate magnesium first each time: in this fight darkshade was low on his list.

## The darkshade sunlight ticks (the first OURS measurement)

"Antoninus lets out a piercing scream, as if wounded by the very sunlight." at 16:17:07.696, 13.754, 19.761, 25.757 and
31.885 (:371, 528, 699, 829, 861): 6.058, 6.007, 5.996 and 6.128 s apart (mean 6.05 s), the first 5.95 s after our last
darkshade DSTAB (:202). Outdoors on Mhaldor Road at noon ("Poised at the very peak of the firmament, the fiery sun ...",
:917), no lightwall (the maintainer). This is the 6.0 s daylight tick of Claes's log (ANOTHER PLAYER), now from our own
seat: `kb/afflictions/locks.md` (Darkshade row), `kb/CONFLICTS.md` #114, `docs/live-checks.md` 570 (partial: no
paralysis and no death, because ferrum ended it after five ticks). Our tracker reads the line (trigger `421_Darkshade`).

## The lock

- **Paralysis never held**: he ate magnesium after every curare. The tree was spent on paralysis and darkshade.
- **Soft lock**: asthma (16:17:13.058), slickness and anorexia (16:17:20.174), with impatience (16:17:16.533) and his
  tree resting until 16:17:26.4 (tracker). From 16:17:20.174 to the keening at 16:17:22.061: **1.89 s**, OURS (tracker
  beliefs, game times). No truelock: the Dragon's class cure was open.
- **His escape**: Dragonheal is blocked only by weariness AND recklessness together (`kb/afflictions/class-cures.md`,
  HELP). The tracker held weariness from 16:17:09.076; we never gave recklessness (eurypteria). The keening took three
  afflictions (anorexia among them: he ate argentum 0.17 s later), then the quartz sip took voyria.

## What tonight's build (ov-int) would have done differently

- **The class.** With the fix of this branch his HONOURS (or his keening) moves the NDB, the set (`normal`: no `dragon`
  set on the allowed list) and the opponent model at once, and the stale Runewarden is a guess that asks the API at the
  target change. Without it, ov-int's opponent model would also have held him as a Runewarden from the NDB and matched
  his keening to no class cure.
- **The darkshade clock** (`ataxia/023`): 60 s outdoors by day with no wall, so `serpentRoutes.darkshadeMode` is false
  and `zz` takes the lock route. Rounds 2-4 (three darkshade DSTABs, 5.4 s of balance: "Balance used: 1.8s" each) go to the lock pieces instead.
  The darkshade held 30.3 s here against a kill the players put at about 60 s (ANOTHER PLAYER): it could not have killed.
- **Curare order** (`curareByModel`): a first fight gives the model no confidence, so curare stays first: the same as
  tonight. Curare bought nothing here (12 of 12 eaten); its worth is his eat balance, which magnesium spent each time.
- **No Dragon row in `CLASS_LOCK_VENOM`** (`serpent/002`): nothing in ov-int gives recklessness against a Dragon, so the
  keening escape stays open. Not built here (combat mechanics, tier 3): a Dragon row of eurypteria once weariness is held
  would close the only channel left at 16:17:20.174. Risk and reward: one DSTAB venom slot (1.63 s of our balance, OURS:
  `kb/sim/rules.json` attack.cost.own.dstab) against the escape that ended the lock. Then, by the maintainer's rule, after
  the truelock the fastest finisher. **Built in A11 (2026-12-18)**, with the relapse order and a held close: the row alone
  never sent it in the simulation (`.claude/classes/serpent.md`, "Against a Dragon (A11)").

## What was wrong in our echoes and commands

- `[ClassDetect]: Switched curingset to: knights (vs Runewarden)`: the cause and the fix are in
  `.claude/projects/curing/README.md` ("A stored class ages"). The live state after the fight still read
  `attackerClass = Runewarden`, set `knights`, while the NDB said Dragon (`lastUpdate` 16:16:50).
- `[V3] States reset` four times on one target change: three resets by design in one pass (016 `switchTarget`, its
  `targetresetafflictionslevi`, the `changed target` handler of `affliction_tracking_core/007`) and a fourth from a handler
  that every reload of 007 registered again. Fixed: one line per pass, and the handler id is kept and replaced.
- `SYNC WAIT -- 9 curing set(s) ...; waiting: a group fight`: `ataxia_curingSyncIdle` (`ataxia/010`) read
  `ataxiaDanger.groupFight` (a function) as a value, always true, so since v4.7.713 no automatic curing sync and no nightly
  refresh ran (live after the fight: 9 sets pending, `a group fight`). Fixed.
- Five refused commands every round (`order adder kill`, `g body`, `g gold`, `stand`, `wield shield dirk`): 75 refusal
  lines in 30 s (OURS: 13 each of the first four, 23 "already wielding"). Fixed in A11 (2026-12-18): `.claude/classes/serpent.md`,
  "Against a Dragon (A11)".
- HYPNOTISE sent three times during its rest after a SNAP ("too alert", 3.4, 5.4 and 9.2 s after it); accepted 14.5 s
  after. Fixed in A11 (2026-12-18): a 10 s rest from the SNAP, 2 s after a "too alert" line (the same section).

## Open

- "Antoninus wears a look of consternation as he cries out, \"I require aid!\"" (twice) and "Antoninus blinks." (twice):
  which affliction they show is not in `kb/afflictions/` (UNVERIFIED).
- Which venom the round of 16:17:03.354 meant by xentio (the Runewarden class venom or the clumsiness of the standard
  order): the decision log of the fight was not read here (UNVERIFIED).
