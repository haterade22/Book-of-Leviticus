---
topic: denizen-behaviours
confidence: CAPTURED (OURS); the enrage, healing and resistance numbers are MEASURED (OURS, the wade records of 2026-12-21 to 23), the numbers of the holds too (2026-12-21 to 24)
sources:
  - "%LOCALAPPDATA%/LEVI/wades-raw/Leviticus Dom Profile/ (the records of 2026-12-21 to 24; the maintainer's machine, not in git)"
code:
  - src_new/scripts/levi_ataxia/levi/ataxia/basher/001_Bashing_Functions.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/031_Room_Window.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/009_Swarm_Tactics.lua
last_verified: 2026-12-24
---

# What CONSIDER says a denizen can do

CONSIDER lists the behaviours of a denizen as sentences (Changes 467, 2026-12-18), then its resistances with their numbers. LEVI asks once for each kind and
keeps the answer in `ataxiaBasher.denizenResist[<kind>]`. The Room window shows it beside the denizen (v4.7.824).

| Sentence | Times in our four records | Kept as | The word in the Room window | Used in a decision |
|---|---|---|---|---|
| "It will track foes who flee." | 40 | `tracks` | chases | the pull and the hit and run: [denizen-chase.md](denizen-chase.md) |
| "It will enrage at low health." | 28 | `enrages` | enrages | no: see the last section |
| "It will reset to you." | 26 | not kept: its meaning is not known | - | no |
| "It can fly." (35 of the 211 kinds that we asked outside Airborne, OURS, 12 raw records; under the affix Airborne it is said of every denizen, so LEVI does not keep it then, v4.7.830) | 25 | `flyer` | flies | yes, with `tracks` (v4.7.853): no flight when everybody here flies and follows (`denizen-chase.md`). Alone it means nothing: archers stay below |
| "It cannot be dealt a critical strike." | 6 | `nocrit` | no crits | not yet |
| "It is hardened against critical strikes." | 6 | `hardcrit` | hard to crit | not yet |
| "It will block those who attempt to flee." | 6 | `blocks` | blocks the door | listed in `mnem swarm chases`; its refusal of our step out queues the jump at once (v4.7.836, `denizen-chase.md`) |
| "It will heal its wounds in the heat of battle." | 1 | `heals` | heals itself | no: see the last section |

A CONSIDER without a sentence proves nothing: the flags are only set, never cleared. Not every glass or skill shows them.

## "Low health" is about 30% (OURS)

"<Name> grows visibly enraged and begins to fight with increased desperation." In 100 such lines the target stood at 25 to 29% in 31, at 10 to 24% in 36, under 10% in 15: a hit
jumps past the line. The other 18, above 30%, were another denizen of the room and not our target. So the line is close to 30%. How much harder it hits after
it is measured below. In our death of 2026-12-22 16:42 two Stormshapers, one of them enraged, took 84% of our health in 3.2 s.

## What a decision would gain (OURS, 2026-12-21 to 23)

- **Enraged.** 99 of 100 enrage lines were followed by the kill: after 1.3 s (median), 3.0 s (75 of 100), 9.3 s (90 of 100). Damage to us was 550 a second in the 6 s before
  (median 394) and 720 after it (median 495; the 47 cases that lasted 1.5 s or more): **about 30% more**. The slow ones (9 to 50 s: corrupted priest, buckawn royal guard, Seasone,
  armoured stormshaper, nascent vampire) were hit and runs or escapes. In about 5 h we left a target at 20% health or less some 6 times.
- **Heals itself.** All healing that we saw in a fight: 461% of one denizen's health over about 1,200 denizens. Corrupted priest 116% over 20, haskrovska vine 87% over 11,
  vampire guard of Cor Triphyn 57% over 21.
- **Resistances.** Of 361 stored kinds 87 resist cutting and 79 blunt, nearly always both at the same size. Cutting alone: Arcadian archer, armoured exemplar, fire wyrm (33%), ideryc
  demon. Blunt alone: greater water elemental. Magical 45, psychic 45, fire 31, cold 29, poison 24, electricity 23, asphyxiation 22. A Runewarden's damage is mostly cutting (slice) and blunt (smash), so there is
  nothing to choose between.

**So LEVI does not decide by `enrages`, `heals` or a resistance:** the target is dead before it matters. `nocrit`, `tracks` and `blocks` are used or shown already. The sentences are asked
again for each kind (v4.7.822); on 2026-12-23 5 of the 361 kinds had the new form.

## A denizen that holds us in the room: what it costs, and why no price is on it (OURS, 2026-12-21 to 24)

Impaled, webbed, entangled, transfixed, paralysed or stunned, we cannot step out. The hit and run prices blows and time only (`S._roomRound`, `S._hitRunReady`, `S._againWhy`), so a price for
a hold was measured before anybody built it. A Runewarden and a Serpent, 12 raw records with their decision logs, 14.0 h, versions up to 4.7.839. A stun counts as a hold from 1.5 s, paralysis from 1 s.

| Hold | Times | Median | The longest tenth from |
|---|---|---|---|
| transfixed | 49 | 4.1 s | 6.0 s |
| impaled | 28 | 2.9 s | 3.5 s |
| webbed | 37 | 2.2 s | 3.1 s |
| entangled | 60 | 2.1 s | 3.1 s |
| stunned (all lengths) | 586 | 0.5 s | 1.0 s |
| paralysed (all lengths) | 132 | 0.2 s | 1.3 s |

**Who holds** (OURS, UNCHECKED; visits with a hold, of all visits to a room with that kind): tash'la interceptor 11 of 15 (entangled), dream horror 8 of 11 (webbed), scimitar-wielding vertani soldier
7 of 11 and ironbeard 7 of 20 (stunned), undead nautilus 4 of 6 and spectral daemon 9 of 22 (transfixed), dryad handmaiden 21 of 51 (entangled), aristocratic vampiress 7 of 19 (transfixed, aeon), giant spider 5 of 15 (webbed),
armoured stormshaper 5 of 18, earth wyrm 4 of 14, undead spearman of cor kanth 3 of 11 and hahaha lancer 3 of 31 (impaled).

**A hold comes from a kind that is known for it** (OURS, UNCHECKED): a hold came on 21 of the 149 ways back in to a room with a kind that held us in another visit, and on 2 of the other 538.

**And a price on it buys next to nothing:**

- **Little health goes while we are held.** 64 of the 1,399 hit-and-run visits had a hold; they have 12.0% of the health that we lost in all of them, and 7.5% was lost from the blow that brought the hold to its end
  (OURS [checked: r-20261224161946-39bbfc57]). What a price could save at most is what we lost after the moment at which we would have left without the hold: 1.8% (29 visits, ten of them are most of it; OURS, UNCHECKED).
- **A longer wait next door cannot help when we go in with full health.** Of 25 ways back in that met a hold, 6 fell under 35%, and 5 of the 6 began at 97% health or more (OURS; blind recount 5 of 20, and 4 of the 5
  [checked: r-20261224161946-f1f9e2fd]).
- **To wait longer before the way in** (one round more for each beat of the hold, up to our maximum; a replay of the 687 ways in whose round has a price, UNCHECKED): 16 more waits, 22 s in all. 3 of the 16
  met a hold, and one visit would have come out about 9% of our health higher.
- **To refuse the room when round and hold are over our maximum** (the same replay, UNCHECKED) stops 50 ways in. One of them went under 35%, and 46 of them put a hit in.
- **The second swing** (`S._againWhy`, v4.7.849; no record has it yet, so this is from the time in the room): a hold comes at 5.6% a second in the second 1.1 s of a visit, and at 6.0% a second in the first 1.1 s of
  the next way in to such a room. Ratio 1.07, 95% interval 0.42 to 2.72 (OURS [checked: r-20261224161946-71816dd8], blind 1.00). A price would refuse 13 of 121 second swings (UNCHECKED), and each one would be one more way in with the
  same risk, as far as 18 holds can tell.

**What does cost health is a step that stupidity ate and that we did not send again at once.** The queue runs our step, the game prints an act of stupidity in its place ("You give up a round of applause.",
"You drop to one knee."), and nothing is queued any more. LEVI sends a step again at once after a stun or a rope (`S.onMoveLine`, `MOVE_EATEN`, v4.7.846); after an act of stupidity its watch waits 1.0 s
(`S.MOVE_LOST_AFTER`). 30 cases in 14 h, median 1.1 s from the moment we were free to the next step; the health lost in those gaps adds up to 297% of our maximum. A blind recount found 23 cases, 1.1 s and
242%; the cases that only one of the two has are not explained. In 26 of 31 the queue ran the step as `LVMOVE`, and a line that answers the `stand` before it can come first ("You are not fallen or kneeling."). Being built
in another job (2026-12-24, claim `boss-follows-every-exit`). It is not known how much of the 297% a faster step saves.

Aeon is a hold of its own kind: each command takes about a second and the next one replaces it, so our cures and our own re-send took the step away for 4 s and more (Celepharn; an aristocratic vampiress with a
vampire noblewoman; 3 visits). Too few to build on.

**Two traps for the next count.** (1) Without the limits (1.5 s and 1 s) each short stun is a hold: that gives 194 visits with 30% of the loss, and 19 of the 23 visits under 35% in place of 9. The first count of this job made that mistake,
and the blind recount found it. (2) Our own falcon and bear stand in the room list like denizens.

**Not covered:** no record has the second swing of v4.7.849, and no other class than these two. Look again when a wade with the second swing shows a hold in the swings after the first
(scripts: `%LOCALAPPDATA%/LEVI/analysis/2026-12-24-holds/`, not in git).
