# Wade stones: WADE SKIP, the limits, and when we use each one

Raw source: `kb/raw/live/wade_stones_2026-12-14.txt` (HELP 14.12 "Boon Tailoring", MEMSHOP LIST and SHOW, PROBE, the
maintainer's `ii stone`; captured 2026-12-14). Our code: `src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/022_Wade_Stones.lua`
(`mnem stones`); the system doc: `.claude/projects/mnemosyne/12-wade-stones.md`.

## The game's rules

- `WADE SKIP <stone>` tailors the NEXT NON-BOSS boon offering to the stone's pool. **CONFIRMED (HELP 14.12)**
- One tailoring pending at a time; it is consumed when the next options are generated; WADE STATUS shows a pending
  one. **CONFIRMED (HELP)**; the row: "Your next non-boss offering of boons shall be tailored to Legendary Boons." **CONFIRMED (OURS, 2026-12-22)**.
- Not while choosing boons (a boon screen is open). **CONFIRMED (HELP)**; the refusal's words are **UNVERIFIED**.
- A boss floor's offering is not tailored; a pending tailoring carries over to the offering after it. **CONFIRMED (HELP)**
- Per run: Classes up to 3, Legend once and only in ripples 10+, Lessers once, Offence/Defence/Utility no limit.
  **CONFIRMED (HELP)**. Whether "ripples 10+" is the ripple we send in or the ripple of the tailored offering is
  **UNVERIFIED**; our plan sends in ripple 11 for the screen of ripple 11, which meets both readings.
- A pool can give fewer than 3 options; an empty pool gives a normal offering. **CONFIRMED (HELP)**
- Pools: Lessers = Strength of Lessers, Resilience of Lessers, Death's Demise (MEMSHOP SHOW 102). Classes = boons of
  our class, race or a skill we have. Legend = legendary boons. **CONFIRMED (MEMSHOP SHOW, HELP)**
- The stone decays even in stockrooms (30 months left on the Legend and Lessers stones, 27 on Classes stone607604,
  2026-12-14) and is consumed on use. **CONFIRMED (PROBE, MEMSHOP SHOW)**
- MEMSHOP prices (threads): Offence 97 / Defence 98 / Utility 99 at 30, Classes 100 at 50, Legend 101 at 100,
  Lessers 102 at 75. **CONFIRMED (MEMSHOP LIST)**
- The cast line: "You cast the wade stone across the river Mnemosyne, ... your next boon offering shall be tailored
  to Legendary Boons." **CONFIRMED (live, 2026-09-01, quoted in trigger `highlighting/059`)**. The pool word for
  Lessers is "Starter Boons", for Classes "Class/Racial Boons". **CONFIRMED (OURS, 2026-12-22)**. A race boon (The Human Spirit) came on a Classes screen.

## When the screens come (OURS, the wade log)

- A fresh wade shows a STARTER screen at once, about 4 s after "You begin to wade out" (wade log 2026-12-11: `offer at 0`
  at +4.2 s), before ripple 1 is fought. Then one screen at the end of each ripple. **CONFIRMED (our wade log)**
- After the last claim the next ripple counts down; GO! came 13-14 s after the claim in every ripple of the wade of
  2026-12-11. **CONFIRMED (our wade log)**. That gap, in the next ripple's room with no denizens yet, is where we send.
- Boss floors: ripples 5, 10, 15 ... 45 and no other (`.wades/wades.db`, `ripples.boss`, 207 wades). Their screens have
  6+ options and 2 picks. **CONFIRMED (our database)**
- The wade itself is a 5 s channel that breaks (`kb/mechanics/mnemosyne-entry.md`), so nothing is sent before the starter
  screen. Whether WADE SKIP works outside a run (at the statue, before `WADE MNEMOSYNE`) is **UNVERIFIED**.

## Our numbers (OURS, `.wades/wades.db`, 207 wades, v4.7.584 to v4.7.665, read 2026-12-14)

| Fact | Number |
|---|---|
| Non-boss screens that offer Death's Demise (or its echo) | 157 of 4,599 (3.4%) |
| Wades that first saw Death's Demise by ripple 1 / 4 / 9 / 29 | 6 / 21 / 47 / 107 of 207 |
| Wades that ever claimed it | 107 of 207; 63 of them first at ripple 10 or later |
| Its echo, once held, on a non-boss / boss screen | 63 of 1,588 (4.0%) / 19 of 399 (4.8%) |
| Its echoes possible | 4 (tracker export, `num_echoes_possible`) |
| Non-boss screens with a legendary option, ripples 1-4 / 6-9 / 11-14 / 16-19 / 21-29 / 31+ | 7.5% / 11.7% / 12.2% / 12.5% / 11.7% / 14.3% |
| A legendary option claimed when offered | 449 of 530 (85%) |
| Wades (from ripple 1) that reach ripple 11 / 16 / 21 / 30 | 94% / 86% / 69% / 51% |
| Ripples a boon is held, averaged over all 204 wades, from ripple 1 / 11 / 16 / 21 | 28.4 / 18.6 / 14.1 / 10.4 |
| A class-pool boon claimed when offered vs any other option (Runewarden, Blademaster, Monk, Serpent, Bard, Magi, Dragon) | 47/35/47/49/46/42/67% vs 30/32/27/27/30/28/30% |
| Class legendaries claimed when offered | Serpent's Maw 7/7, Serpent's Grace 6/8, Spirit Rend 10/10, Stormcleaver 7/9, Songstep 9/9, Legend of Man and Blade 6/6 |
| Class-pool size (tracker export: boons seen for at most 2 classes) | Serpent 18, Bard 14, Magi 14, Dragon 13, Runewarden 12, Blademaster 12, Monk 11; Apostate 9, Psion 9, Depthswalker 9, Shaman 8, Infernal 8 |
| A category is missing from a non-boss screen: Defence / Offence / Utility | 24.5% / 29.7% / 26.1% |
| Threads a wade (13 wades with the reward line) | 144 on average; 206 for wades that reached ripple 40+ |

The class pool is approximated: the export lists the classes that saw a boon, so a boon seen by one class only is a
class boon, and race boons are not counted (Human: 2-3). **INFERRED**.

## Our plan (the maintainer's request of 2026-12-14; built in `mnemosyne/022`)

| Stone | When | Why |
|---|---|---|
| Lessers (1) | After the starter screen's claim: the screen at the end of ripple 1 | Death's Demise is the top band (the maintainer's order). By chance it comes by ripple 4 in 10% of our wades and never in 48%. With the stone it is held from ripple 1: 28.4 ripples on average. Not beside Gravedigger |
| Classes (3; 1 for a thin or unmeasured pool) | The next non-boss screens (ripples 2, 3, 4 after Lessers) | Our class boons are claimed 1.3x to 2.2x as often as other options, and their legendaries nearly always. Earlier = held longer. A pool of 8-9 boons (Apostate, Psion, Depthswalker, Shaman, Infernal) and a class we never measured get 1: a thin pool repeats |
| Legend (1) | The screen of ripple 11, sent after the ripple 10 boss screen's claim | The first non-boss screen the rule allows. Each five ripples of delay costs about 4.5 ripples of hold (18.6 / 14.1 / 10.4). Waiting teaches nothing: the stone tailors a screen we cannot see yet |
| Defence (v4.7.840) | Each other non-boss screen up to ripple 19 | +10 a screen early, and nothing for the wade past ripple 19: "Which stones, and until when" below |
| Offence / Utility | Never | Such a screen is worth less than a normal one: Offence -9 at every depth, Utility -3 at first |

A Serpent's Classes stones stop when Toxicologist is held (v4.7.840).

## Which stones, and until when (OURS, simulated 2026-12-23)

The maintainer, 2026-12-23: "Do analysis on if there are stones we should be throwing and when to maximize our wades". **INFERRED**: a simulation of whole wades
to ripple 50, not a count of wades. The options come at the rate of our 5,500 non-boss screens (216 wades), the advisor of v4.7.839 scores them with the boons
held so far and picks the best, and the held boons go on. The model's best option of a Serpent screen scores 64 on average, the real screens' 63 (119 screens).
**Worth** = the score of each pick x the ripples that it is held, over 50. It is our advisor's scale (defence first), not damage or survival. 55 wades a row.

| Plan | Serpent: worth, against no stones | Runewarden | Threads |
|---|---|---|---|
| No stones | 2,139 +-40 | 2,223 +-37 | 0 |
| Lessers and Legend | +4% | +5% | 175 |
| ... and Classes at 2-4 (the plan until v4.7.839) | +4% | +6% | 325 |
| ... and Defence up to ripple 9 | +4% | +7% | about 430 |
| **... and Defence up to ripple 19 (the plan now)** | **+6%** | **+9%** | about 640 |
| ... and Defence on every screen | +7% | +9% | about 1,360 |

An earlier run with only Offence or only Utility on the other screens (45 wades, before Toxicologist was corrected) gave 18% and 7% less than the old plan.

**What one stone adds to the best option of its screen** (12 Serpent wades, the live choice at each step; Runewarden's run is too small to quote):

| Stone | Ripples 1-10 | 11-20 | 21-30 | 31-40 | 41-50 |
|---|---|---|---|---|---|
| Legend | not allowed | +44 | - | - | - |
| Defence | +10 | +9 | +7 | +3 | +2 |
| Classes | +4 | +1 | -2 | -4 | -5 |
| Utility | -3 | +1 | +2 | +4 | +5 |
| Offence | -9 | -9 | -9 | -9 | -7 |

- **Classes for a Serpent are for Toxicologist.** Its second dose is 67 to 81% of the bite's own damage in every band of both Serpent wades of 2026-12-23. With
  the stones at 2-4 it is held by ripple 10 in 95% of the simulated wades, without them in about 40%. **The rate rests on 5 offers in 222 labelled Serpent screens.**
- Classes at 6-8 or 12-14 instead of 2-4: within the noise.
- Not covered: damage and survival themselves; races other than Human; the other classes; how the rates changed in Season 3.

## When to throw the Classes stones (OURS, measured 2026-12-14)

The question (the maintainer, 2026-12-14: "we can only throw a certain number of stones per wade run"): is a Classes stone
worth more early, or later where class legendaries or stronger class boons might come? Source: `.wades/wades.db` (202 wades
from ripple 1, before v4.7.670, so no tailored screen), non-boss screens, the starter screen left out (it cannot be tailored).
The class pool is the tracker export's (a boon seen by at most 2 classes), so race boons are not counted. **Score** is our
advisor's own `M.scoreBoon` for that class and ripple with no held boons and no usage data: a proxy, not the live number.
**Gain** = the expected best of 3 options drawn from the class options seen in that band, minus the best option of the
natural screens there (the stone replaces a natural screen). **Ripples held** = the average over all wades of the ripples
left from 3 / 8 / 15 / 25 (a wade that ends earlier counts 0). The 95% interval is a bootstrap over wades. **INFERRED**.

All classes pooled:

| Ripples | Screens | Class share of options | Class legendaries, of class options | Best class vs best other option, same screen (score) | Tailored best (3 class draws) vs the natural best = gain | Class claim vs other claim | Wades that reach it | Ripples held | Gain x held |
|---|---|---|---|---|---|---|---|---|---|
| 2-4 | 596 | 5.2% | 3.2% | 42 vs 46 | 61 vs 56 = +5 (95%: -4.5 .. +11.2) | 43% vs 32% | 99% | 26.6 | +128 |
| 6-9 | 776 | 4.3% | 5.6% | 38 vs 48 | 56 vs 56 = -1 (-7.8 .. +5.1) | 47% vs 31% | 97% | 21.6 | -15 |
| 11-20 | 1,327 | 4.4% | 7.0% | 42 vs 47 | 59 vs 57 = +2 (-4.1 .. +5.6) | 48% vs 29% | 87% | 15.1 | +27 |
| 21+ | 1,676 | 3.8% | 6.4% | 40 vs 49 | 57 vs 55 = +1 (-3.3 .. +4.3) | 41% vs 26% | 62% | 7.8 | +9 |

By class (the estimate behind each cell rests on few class options, so one class's sign is noise):

| Class (wades) | Gain x held at 2-4 / 6-9 / 11-20 / 21+ | Class options behind each band's estimate |
|---|---|---|
| Serpent (28) | -202 / -33 / -125 / +64 | 19 / 16 / 31 / 22 |
| Blademaster (39) | +172 / +153 / +83 / -24 | 19 / 24 / 45 / 46 |
| Runewarden (33) | -142 / -347 / -28 / -76 | 14 / 14 / 30 / 66 |
| Monk (29) | -341 / +36 / +313 / +138 | 9 / 13 / 25 / 41 |
| Bard (22) | -223 / -254 / +217 / -18 | 5 / 7 / 19 / 20 |
| Magi (15) | -362 / -390 / -281 / -19 | 8 / 11 / 16 / 24 |

**Decision: keep the Classes stones early (the screens of ripples 2-4; `St.plan` unchanged).** The gain of a tailored
screen is about zero in every band, and every interval holds zero; no later band is better than 2-4. Class legendaries do
come a little more often deeper (3.2% of class options at 2-4, 7.0% at 11-20), but a tailored screen then expects 0.21
legendaries against 0.10, and the hold falls from 26.6 to 15.1 ripples: 3.2 legendary-ripples against 2.6, within the noise
of 3 and 14 class legendaries seen. The one class with a late positive band, Serpent (+64 at 21+), reaches ripple 21 in only
half of its wades (50%): a stone kept for it is unused in the other half. We claim class options more often than others in
every band (41-48% against 26-32%), so the stone is not wasted early either. What would change this: a band whose gain
interval clears zero with the hold counted, or the live score of the class options (with held boons and usage) once tailored
screens are recorded (`history.stones.last`).

"Maxing out" Death's Demise: with it from ripple 1, its echo comes on about 4% of screens, so a wade of 28 ripples
expects about one echo offer; four echoes by chance are out of reach (about 100 screens). The Lessers stone gives the
first copy only (a second Lessers stone is not allowed in a run). **INFERRED from the numbers above.**
