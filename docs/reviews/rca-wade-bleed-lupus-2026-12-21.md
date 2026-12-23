# Root causes: the bleeding escape and Ironbeard, v4.7.785 and v4.7.786, 2026-12-21

For the next refresh of the checklists. Two Opus reviews read the branch before the push: one read v4.7.785, one read the
first version of v4.7.786. A third
review read the fixes of the second and found faults 5 and 6. All six were corrected before the push and reached no player.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | "Ironbeard is no target" was the default, and the ripple in which he is the boss was the exception. After a restart in that ripple no objective is read, so the boss was hidden and the ripple could not end | The author tested both known states and not the third: nothing read yet | `ataxiaBasher_isGiftGiver` needs positive evidence (`ataxiaTemp.mnemWavesRipple`, set by the objective line). Test: "no objective read yet" |
| 2 | HIGH | The bleeding escape could not go in the death it was written for: the one retreat of the ripple was spent, and `S._spentRefuses` refused it | The tests started from a fresh fixture. Nobody replayed the state of the death log, where a retreat was made 40 s before | The exemption "bleed" in `S._spentExemption`, once in 15 s. Tests at 14.9 s and 15.1 s |
| 3 | HIGH | It fired on one vitals event over 2,500. The server clots a kill's bleed in about 0.3 s, so it left rooms for nothing | The threshold came from the user's words; how long a bleed lasts was not measured | `BLEED_LASTS` 0.5 s, and at once from 5,000. Test: "clotted at once is no escape" |
| 4 | HIGH | Low health with bleeding still took the shield stand. Bleeding goes through a shield | The gate asked "is this escape for the bleeding" and not "do we bleed" | The gate asks `bleeding`. Test: health 30 and bleeding 9,000 |
| 5 | HIGH | The bleed stand (part of the fix for 2) returned at the top of `ataxiaBasher_attack`, above the danger level: for 8 s no last stand, no shield, no Maran, at 9% health | The same mistake as the death room's hold of 2026-12-14, whose comment stands 3,400 lines lower in the same file | The hold stands beside the death room's, below the danger level, and asks the same rescues. Test: the danger level and the card layer are both asked |
| 6 | HIGH | The panic tumble for the bleeding was taken back 0.5 s later: `S._panicTakeBack` calls 90% health healed | The new reason to leave was added at the start of the escape, and not at the places that end one | `_panicTakeBack` asks `S._bleedLeave`. Test: 5,200 bleeding keeps the tumble |

## What the author can do before the review

- **Replay the log that caused the work.** Fault 2 and fault 3 are both visible in the death log of 11:23:41: the spent
  retreat, and a bleed that came and went. A fix for a death needs one test whose fixture is the state of that death.
- **A flag that is not set has three meanings: yes, no and not read yet.** Fault 1 is `.claude/AGENTS.md`, "Three separate facts".
- **A new hold of the attack goes beside the last one** (`ataxiaBasher_assembleAttack`, "THE DEATH ROOM"), never at the top of
  `ataxiaBasher_attack`. **A new reason to leave has two ends:** grep what starts an escape and what cancels one.
- **Review the fixes too.** Faults 5 and 6 were in the fixes, and the first two reviews could not see them.
- **Break-backs found six more tests that did not test** (the exemption's gap, two holds in `basher/001`, two glance rows,
  the objective's flag). Each had a test for the function and none for the caller. The tests are in the same release.
