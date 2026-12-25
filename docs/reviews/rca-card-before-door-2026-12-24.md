# RCA: a card drawn at the door cancelled the bloodshield before that door (2026-12-24)

Found by the review of the Seasone rule (one Opus reviewer, board row q26), before the release of that rule. The same fault was in the shipped Matic rule since v4.7.815.

| # | Severity | What was wrong | Why it was missed | What prevents it |
|---|---|---|---|---|
| 1 | HIGH, shipped | `ataxiaBasher_ldeckBeforeDoor` (`basher/010`, v4.7.789) draws a card next door, and the draw takes the balance. The bloodshield before a new door (`mnemosyne/008` `M._exploreMove`, v4.7.815) needs balance and equilibrium, so it was refused at each door with a card: the doors with three or more denizens. OURS, the raw record of 2026-12-24 (Serpent): 14:49:32.32 the draw, 14:49:32.38 `bal=0`, 14:49:32.62 the step without the shield, 14:49:34.47 blows of 990 and 1,500 | Two rules of two releases on one door, each tested alone. v4.7.831 repaired the same refusal for the glance's equilibrium and did not list the other things that go before the step | The raise goes before the draw, in the same call. The test runs the real `basher/001` and `010` together (`test_bloodshield_2026_12_22.lua`, "before a card that is drawn at the door"); the order inside the explorer's tick has no test of its own |
| 2 | MEDIUM, new | A door's draw with no answer stamped the card's whole interval, so the draw at 35% health was off for 300 s | The lapse was written for a draw in the fight, where the two are one rule | A lapse at the door holds the door rule only (`ataxiaTemp.ldeckDoorLapse`) |
| 3 | LOW, shipped | A fight's round repeated the door's draw for up to 4 s: in the crowd at full health, and before Maran at 15% | Matic was the only door card, and there a repeat is what the room wants | The round drops a door's draw that is 1 s old, and the room's own rules pick |
| 4 | LOW, shipped | The draw went into the `freestand` queue also while we were prone, where nothing stands us up | The rider gate belonged to the round | The door asks `ataxiaBasher_riderGate` |

## Why each checklist missed this

- **commands.md**, item 6, asks for two spenders of one balance "in a round". This was a step, not a round. It was run on the Matic rule before the shield rule existed, and on the shield rule with `_exploreMove` as its scope. The card stands three lines above the call of `_exploreMove`.
- **state.md** has no question about balance as a thing that two rules share within one tick.
- **tests-and-tools.md**: in both tests the other rule was absent, and nothing said so.

The question that finds it: *what else wants this balance before the next step, and does it go first?*
