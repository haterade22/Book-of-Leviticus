# Ground runes: what each one gives us, and how long it lies

The Runewarden's runes on the ground of a room. BASE costs are the AB's (`kb/raw/abadmin/runelore_*.txt`); OURS are measured in the raw wade
records of 2026-12-21 and 2026-12-22 (four records, about 12,500 s).

| Rune | What it does | Size and rhythm | Cost |
|---|---|---|---|
| uruz | heals us and our allies in the room | **5.3 to 5.4% of maximum health every 6.0 s** (OURS: 62 heals; the two long records give a period of 6.01 s, one clock for all rooms). It has NO line of its own | 5.00 s of balance BASE, 1.5 to 2.4 s OURS (72 sketches: it follows our speed at that moment) |
| dagaz | takes one random affliction off us | every 15.03 to 15.10 s (59 ticks, other players and ours: `foundations.md`, `clocks.md`). "A rune like a rising sun upon the ground flares, bathing you with healing magic." | 5.00 s of balance BASE; OURS not measured (live check 847) |
| sowulu | with the boon Hammer and Nail: each attack throws a nail at another denizen | about 7,800 damage a nail (OURS) | 2.00 s BASE, 0.6 s OURS |
| isaz | takes the levitation of an adventurer enemy, or throws a weary, lethargic or not levitating one off balance | the tick is not measured; `.claude/classes/runewarden.md`, "Isaz on the ground" | 4.00 s BASE |
| nauthiz, othala, fehu, kena and the others | act on adventurers | no record of any effect on a denizen | not used in a hunt |

- **Three runes lie in one room at most.** TRUESKETCH (1154): "coordinate three separate earth magics within the same space". Without it, one.
- **They lie until the ripple ends** (OURS): the room's row still showed a rune after 405 s, and none was missing in a room of the same
  ripple. The cases that we read back where a rune was gone: a new ripple (its rooms have the same numbers), or we were in the air.
- **The room's row names them**, whoever laid them: "A rune like a lightning bolt has been sketched into the ground here." (uruz), "A rune like a
  rising sun ..." (dagaz), "A rune that looks like a nail ..." (sowulu), "A rune resembling a horse ..." (raido).
- **Whose row is it?** The line above the row is the room's title. Two steps in one packet print the first room's row when GMCP already names the
  second room (OURS, 2026-12-22 15:45:53.791). LEVI counts a row only under the title of the room where GMCP says we are.
- **A second uruz costs nothing:** "There is no need to duplicate runes.", no balance taken (OURS, 2026-12-22). A second **sowulu** is allowed: it
  began and took its 0.5 s of balance (15:45:38), and a third gets "There may not be more than two of a single type of rune per room."
- **It needs whole arms and legs:** "Both your arms must be free and functioning to do that.", "Both of your legs must be free and unhindered to
  do that." (OURS, 2026-12-22 09:27 and 09:53).
- How uruz was measured: gains of 5.2 to 5.6% with no healing line beside them (or that plus another heal of known size) came 62 times in the 564 s that we were under 95% health in a room with
  the rune, and 5 times in the 4,560 s in rooms without it.

## When a sketch pays

**Not in a room that kills us (v4.7.830).** Uruz gives 0.9% of our health a second. In the death of 2026-12-23 12:37:27 three giant honey bees took about 18% a
second (OURS): uruz and dagaz went first, 1.8 s each, and we fell from 100% to 29% with no attack. So no sketch in a fight while we are dying fast, or where the
room deals more than 6.5% a second for uruz (`ataxiaBasher.uruzRate`) or 3% for dagaz (`ataxiaBasher.dagazRate`). The rate is the higher of what hits us and
0.54 of what the denizens here deal by our records (`ataxiaBasher_roomRatePct`). Why 0.54: the records count every blow as a hit. Of our 45 uruz sketches with three
or more denizens (7 records, 2026-12-21 to 23) the whole sum would have stopped 31, and 15 of those healed more than they cost; 0.54 of it stops 12 (5 of them had paid)
and still the bees. The two lines are ASSUMED: at 6.5% the 1.8 s cost 12%, which uruz gives back in 13 s.

1.5 s of balance buys 5.3% each 6 s. In a wait the balance idles, so it is free. In a fight it is one attack, so the room must hold us for two heals or
more. LEVI (v4.7.821, uruz stricter since v4.7.829) lays them so:

| Where | uruz | dagaz | sowulu |
|---|---|---|---|
| The recovery after an escape | more than 5 points under the recovery's target, 85% at the most (a recovery heals to 85 to 95%) | with one affliction or more, after uruz; first when health is over 90% | - |
| The room next door of a hit and run, the funnel before the followers come | the funnel: always. The hit and run: at 90% health or less, because above it we go back in at once | with one affliction or more, after uruz | - |
| A fight | three denizens (`ataxiaBasher.uruzAt`), or we fight followers in the funnel room, or 10 s of fight, 40% of the target left and our health at 80% or less | the same rooms, with three afflictions (`ataxiaBasher.dagazAt`), after uruz | Hammer and Nail and two denizens |

**What it brought (OURS, 5 records of 2026-12-21 to 23, 72 sketches).** Gain and cost are % of our maximum health; the cost is the damage we take in the seconds without an attack.

| Where | Sketches | Healed | Cost | Healed nothing |
|---|---|---|---|---|
| One denizen, the long fight, all at 80% health or more | 35 | 4.2% | 4.0%, and 2.3 s of attack | 17 |
| Three denizens and more | 29 | 11.8% | 8.8% | - |
| The waits (hit and run, recovery); 6 of 7 at 95% health or more | 7 | 3.0% | 3.0% | 4 |

One sketch with two denizens is not in the table. So a hurt us is what makes one denizen or a short wait pay.

The order in one wait: a heal, a cure or the mount first, then the bloodshield when it is ready, then the rune. The shield needs our balance up, and the
sketch takes it. A rune that was asked for 6 s and never began (stuns wipe the queue) is asked for again after 60 s.

`mnem use off` stops the sketches of the waits. Code: `basher/002` (`ataxiaBasher_rwUruz`, `ataxiaBasher_rwDagaz`, `ataxiaBasher_groundRuneFree`), `mnemosyne/024` ("Uruz rune", "Dagaz rune").
