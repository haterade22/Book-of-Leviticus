# Root causes: numbers of ours that were counted wrongly, v4.7.809, 2026-12-22

For the next refresh of the checklists. Four readers counted 86 numbers and rounds again (every one marked OURS that steers a wade, a bash or the
boon screen), from the raw records and the journals. A second reader tried to refute each finding. 14 findings: 11 confirmed, 2 refuted, 1 not
settled (it was fixed as a precaution). The numbers that are not named here held.

| # | Severity | What was wrong | Why it was counted wrongly | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | Sohtanate's Suffering was scored three times too high: "an extra cure in 100% (measured)" where 34 of 100 is true. On 2026-12-14 it took a screen from Ormyrr Claws | The counter counted the game's line "Your intense focus lifts another malady from your mind." It comes with every FOCUS, also when nothing more was cured. Nobody compared the count with the number of FOCUS: equal in all 22 ripples | The share is a fixed 0.34 with its source. `focusx` is described as what it is. Test "109 lines in 109 FOCUS" |
| 2 | MEDIUM | DEVOUR waited for 10% health; it kills from 15% as surely as BISECT, faster, and heals | The count took the target's health from the last row before the text of the bite. The game sends the new health ABOVE that text, so it was the health after the bite | `LYC_SLAY` = 15. Tests at 11, 15, 16 and 20% |
| 3 | MEDIUM | The first crossing of lava asked for a fixed 5,890 health: a pool of 8,457 was refused every crossing, a large one was asked for too little | "5,890 against the 10,939 in that prompt" was read as the maximum. It was what was left | 35% of the maximum until a hit is measured. Test at 8,457 |
| 4 | MEDIUM | The tables behind "hit and run from 3 denizens" were one too high for a Runewarden | `den=` counts our own falcon; the rule does not | The decision log writes `foes=`. The tables are corrected; the rule stays (a choice of the maintainer) |
| 5 | MEDIUM | The supplies check let a wade start with half the mana and caloric that our hungriest wade used | The table says "the highest rate of any record" and held three old records | Four values from the record of 2026-12-21 |
| 6 | MEDIUM | "Too late for Gravedigger" by a median of 20 kills; it is 30 | True for 13 wades, and never counted again | 30, with the number of wades and the date |
| 7 | MEDIUM | How many ripples a wade has left (for the chance of a boon pair) read 0 for a Runewarden at ripple 19; the mean of all wades is 15.8 | The season's wades of one class: one or two, and one of them only left. The number stood without its count | `ripples_left` in `tools/wade_stats.py`: all seasons, no wade that is open or left, the class only from 5 wades, and the count is exported beside it |
| 9 | MEDIUM (found by the review of this change) | A one-shot piece counted as run when ANOTHER round spent the balance after deleting it: ENACT WRATH was then away for 2 minutes | "The balance was up and fell" says that something ran, not what | `piecesLeftOut` after each build (`ataxiaBasher_piecesNoteBuilt`) and after each round without class pieces (`ataxiaBasher_piecesNoteSent`); tests with a RESTORE, a higher rider and a health over the line between the two builds. The first repair called it branch by branch and missed four |
| 8 | LOW | "Held commands run before the queue" is not a rule | True under a held key, which is how each of our logs was made | One rule, "one list, in the order of addition", and the test model runs each round as one press and as two |

## What the author can do before the review

- **A counter needs a second number beside it.** Fault 1: 100 of 100 is a reason to look at the lines, not a result.
- **Say which moment a value belongs to.** Fault 2 and 3: a health in a packet is the health after the blow of that packet. Take the last value of
  the packet BEFORE.
- **Say what a field counts, in its name.** Fault 4: `den` was "the room list", and two readers took it for "the enemies".
- **A median has a date.** Fault 5 and 6: both were right on the day they were made. The number of wades and the date stand beside the number now.
- **A rule from logs carries the way in which the logs were made.** Fault 8: a held key.
