---
topic: minmax
confidence: mixed (OURS measured, except baseline.jsonl: ADMIN TEST)
code:
  - tools/minmax_db.py
last_verified: 2026-12-23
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

| Row (`t`) | Fields |
|---|---|
| `wade` | `season`, `class`, `spec` (a knight's), `shrine` (only Lupus is detected, from its boons), `last_ripple`, `end` (died, left, open, not seen), `deaths` |
| `ripple` | `sec`, `combat` (fight seconds), `base` (damage without criticals), `how` (below), `din` (damage taken), `minhp` (lowest health, percent), `deaths`, `kills`, `partial`, `boss`, `boons` (all held, echoes repeated). DPS = `base` / `combat` |
| `attack` | one attack name in one ripple: `targets` (one, several denizens in the room), `ramp` (CLAW only: `full` = five stacks, else `ramp`), `uses`, `bal` (balance seconds, the game's own), `dmg` (criticals divided back), `dmg_plain` (each critical row as the mean of our plain rows of the same source: the headline figure), `later` (the Toxicologist second dose), `hit_sum`/`hit_n` (the first row of the attack, plain ones only), `mods` (held boons that change this attack; empty = a clean row) |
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

## Not known

- Whether a CLAW hit is the same size on another class or weapon. No kb/ or AB text says. Every claw on record is a Runewarden's.
- The DPSTEST's unit, and what 12B, 16B, 19B and (art) mean. Its LIST was cut at 58% and RESULTS PRIMARY at 91%; `RESULTS ALL` was not read.
- Which boons change damage is a hand list in `tools/minmax_db.py` (`ANY_ATTACK`, `BY_ATTACK`): add a new damage boon there.
- A plain hit can still be cut on a killing blow, so attack figures read a little low.
- A ripple with no raw record before v4.7.832 cannot be corrected.

## Wanted next

1. Serpent with the Lupus shrine, ten ripples of CLAW: settles claw against bite.
2. A new Serpent wade's bites without Toxicologist and without Serpent's Maw (there is no clean bite yet), and any clean claw.
3. Serpent past ripple 20 with the raw record on.
4. `DPSTEST RESULTS ALL` and `DPSTEST SerpentCamus`, and the rest of the two cut answers.
5. One wade each with Depthswalker, Blademaster and Monk.
6. The other computer's wades.
