---
topic: minmax
confidence: mixed (OURS measured, except baseline.jsonl: ADMIN TEST)
code:
  - tools/minmax_db.py
last_verified: 2026-12-24
---

# The min-max database

What each attack, boon and class did for us, kept in git so that two computers add to it. The maintainer, 2026-12-23: "This needs to be
tracked in a database ... it is critical for us to continue to update and mature this".

## Update

```bash
python -B tools/minmax_db.py update      # new wades of this computer -> kb/minmax/; a second run changes nothing
python -B tools/minmax_db.py page        # %LOCALAPPDATA%/LEVI/reports/min-max.html
python -B tools/minmax_db.py report      # the tables as text (`ask` is the same)
python -B tools/minmax_db.py baseline kb/raw/live/<DPSTEST file>
```

Run `update` on each computer that waded, then commit `kb/minmax/`. It reads the wade log of the Mudlet profile (through `tools/wade_db.py`) and the
raw wade records (the client's folder, `.wades/raw`, the shared store's `wades-shared`; `--raw <folder>` adds one). It never deletes a wade that
this computer does not have, and a row is only replaced by a better one.

## Files and fields

One JSON row a line. `wades/<start time in UTC>-<class>.jsonl` holds one wade: the id comes from the data, so it is the same on every computer.
The class in the name is the one that the wade began with. A wade can be paused as one class and go on as another: each `ripple` and `attack` row has the
class that fought it, and the `wade` row has the last one. A file that is already there keeps its name.

| Row (`t`) | Fields |
|---|---|
| `wade` | `season`, `class`, `spec` (a knight's), `shrine` (only Lupus is detected, from its boons), `last_ripple`, `end` (died, left, open, not seen), `deaths` |
| `ripple` | `sec`, `combat` (fight seconds), `base` (damage without criticals), `how` (below), `din` (damage taken), `minhp` (lowest health, percent), `deaths`, `kills`, `partial`, `boss`, `boons` (all held, echoes repeated). DPS = `base` / `combat` |
| `attack` | one attack name in one ripple (a Bard's: `flick`, `punctuate`, `flourish`; the paean of Warmarch counts in the row of its swing, and has a row `paean` only when it killed before the swing; a knight's: `combination`, `dsl`, `whirl`, `raze` (a RAZESLASH; a RAZE SMASH stays `combination`), `arc`, `tyranny`): `targets` (one, several denizens in the room), `ramp` (CLAW only: `full` = five stacks, else `ramp`), `uses`, `bal` (balance seconds, the game's own), `dmg` (criticals divided back), `dmg_plain` (each critical row as the mean of our plain rows of the same source: the headline figure), `later` (the Toxicologist second dose), `hit_sum`/`hit_n` (the first row of the attack, plain ones only), `mods` (held boons that change this attack; empty = a clean row) |
| `boons.jsonl` `ripple_effect` | `boon`, `basis` (`base` = corrected ripples, `carry` = not), `pct` (damage a second, four ripples from the claim against the four before, above the usual growth at that depth), `n` claims, `tstat`, `classes`, `applies` |
| `boons.jsonl` `attack_effect` | `boon`, `attack`, `hit_pct`, `rate_pct` (same wade, three ripples before and after; 20 uses and 10 plain hits a side), `uses_*`, `hits_*`, `alone` (no other damage boon came with it) |
| `baseline.jsonl` | the game admin's DPSTEST: `test`, `class`, `attack` (commands), `12B`, `16B`, `19B`, `12B_art`, `16B_art`, `19B_art`, `read`, `raw`. Never merged with our rows |

`boons.jsonl` is made again from the wade files at each update. After a merge conflict in it, run `update`.

**`how`, the source of a ripple's damage.** `raw`: from the raw record, criticals divided back, the Maya figurine's carried overkill counted as a
plain hit. `client`: the client's own figure, ripple started on v4.7.832 or later. `carry`: older, still holds the figurine's carry and reads
**1.5 to 2.4 times too high** (`kb/mechanics/critical-hits.md`). `null`: no damage recorded. Never add or compare `carry` with the others.

**Three layers, never mixed:** an attack on its own (`attack` rows with empty `mods`), what a boon changed (`boons.jsonl`), and what we did in a
ripple (`ripple` rows).

**Privacy:** numbers, class, spec, shrine, boon names, ripple and time of the wade only. No player, room, gold or game line.

## The last update, and what it changed

2026-12-24, the Serpent wade that ended at ripple 60 (OURS, base damage, criticals divided back). **No verdict changed.** CLAW is still ahead of the bite at every depth where
both are on record: from ripple 41 on 5,104 a second (five stacks, 891 uses) against 2,778 (bite with Serpent's Maw and Toxicologist, 525 uses; 2,655 with 327 uses
before). One wade each, of two classes, so it is a lead and no proof. New: the garrote with Assassin's Blade, +29% a hit and +39% a second (59 uses before the claim,
26 after, one wade). Over whole ripples the same boon shows nothing (two claims, -4%), because the garrote is a small part of what a Serpent does.

## Not known

- Whether a CLAW hit is the same size on another class or weapon. No kb/ or AB text says. Every claw on record is a Runewarden's.
- The DPSTEST's unit, and what 12B, 16B, 19B and (art) mean. Its LIST was cut at 58% and RESULTS PRIMARY at 91%; `RESULTS ALL` was not read.
- Which boons change damage is a hand list in `tools/minmax_db.py` (`ANY_ATTACK`, `BY_ATTACK`): add a new damage boon there.
- A plain hit can still be cut on a killing blow, so attack figures read a little low.
- A ripple with no raw record before v4.7.832 cannot be corrected.

## Wanted next

1. Serpent with the Lupus shrine, ten ripples of CLAW: settles claw against bite.
2. A new Serpent wade's bites without Toxicologist and without Serpent's Maw (there is no clean bite yet), and any clean claw.
3. (Done 2026-12-24: a Serpent wade to ripple 60 with the raw record on.) Next: a second Serpent wade that deep, because each depth row of the bite below ripple 20 comes from one wade.
4. `DPSTEST RESULTS ALL` and `DPSTEST SerpentCamus`, and the rest of the two cut answers.
5. One wade each with Depthswalker and Monk. (Blademaster: done 2026-12-24, 13 ripples. Drawslash 463 base damage a balance second in 729 uses, 575 in 201 infused ones; 203 of 930 swings carried the infusion then, v4.7.857 sends it to each. Next: one with v4.7.857.)
6. The other computer's wades.
