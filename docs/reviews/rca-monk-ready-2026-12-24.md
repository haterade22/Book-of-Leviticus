# RCA: the readiness check of a Monk (T140, 2026-12-24)

Two parts: faults that shipped and that the check found (1, 2), and faults of the correction itself that its review found (3 to 7). The check: four readers over the whole round of a Tekura and
a Shikudo Monk, each finding read again by a second one. The review: tier 1, three Opus readers and three second readers on commit 286daead6, before the push. There is no decision log of a
Monk since that trip came in (v4.7.549, 2026-12-01; OURS), so no death belongs to these.

| # | Severity | What was wrong | Why it was missed | What prevents it |
|---|---|---|---|---|
| 1 | HIGH, shipped | The hit that a hit and run keeps is text. A Shikudo combo that ends with `transition oak` was sent again in Oak, where the game refuses it: up to 13 trips into a deadly room without a blow | The kept hit was built and reviewed with the classes that we wade with. Its cooldowns were asked again (v4.7.847), the stance or form that the text needs was not | `ataxiaBasher_monkKept` makes the combo anew; tests in `test_monk_ready_2026_12_24.lua` and section 9 of `test_first_swing_2026_12_24.lua` |
| 2 | HIGH, shipped | With the staff out of the hand the basher sent refused combos without end; only the start of the basher wielded it | The refusal line had a trigger, and the trigger only forgot an id. Nobody asked what the NEXT round does | Trigger 794 and `staffWield`; tests |
| 3 | HIGH, judged MEDIUM; from the correction | After a start of Mudlet a Tekura Monk logged in with the Shikudo defences: the login empties `ataxia.vitals` and then asked `ataxiaBasher_monkSchool`, which read the stance only from that table | The test filled the table before it ran the login's part, and it did not run the line above it that empties it. I moved a reader from the game's rows to our copy and did not ask when the copy is empty | The school reads the game's rows. The test runs the login from the line that empties the table |
| 4 | LOW, from the correction | An int Monk with no stance got Scorpion on a shielded round, and Dragon after it: 4 s of balance (BASE) instead of 2 | The fallback behind the int round was written for the strength Monk | `ataxiaBasher_monkIntSpec` in the rung; a test for shield and for mana |
| 5 | LOW, from the correction | A wield that stupidity ate counted as "the wrong staff", and the good id was forgotten | Built is not done: the flag was set when the text was made ("Stamp on the confirmation line") | The game's item list says whether it is in our hand; without it three refusals |
| 6 | LOW, from the correction | A cost line with no damage (SCS) waited in the wade log and made an attack of the next passive strike | The tests called `closePrompt`; the live prompt calls `onPrompt`, which did not know the new field | `onPrompt` asks it; the tests go through `onPrompt` |
| 7 | MEDIUM, from the correction | The min-max table never saw a Rain or a Willow combo: its start lines are those of a LATER strike of a combo | The two lines came from the table in `kb/combat/shikudo.md` without its column heads, and only Oak had a record in the test | The first-strike lines, a test for both forms |

## Why each checklist missed 3, 6 and 7 before the review
They did not run before: 3, 6 and 7 are faults of new code, found by its first review. What they share: **the test entered the code behind the place where the game enters it** (after the login's
reset, at `closePrompt` instead of `onPrompt`, with the one form that had a record). A test of a live path starts where the trigger or the event starts.

## The re-check of the fixes
One Opus reader and a second one, on the commit that corrects 3 to 7: no new fault. One LOW point that is older than this change (a wrong staff in the slot `staff2` comes back) is in
`.claude/classes/monk.md`, "Known, not built".

## What nobody checked
The live game: which rows a Monk with no stance gets (live check 940), the names in the skill list (944), the first line of HIRU (ASSUMED in `kb/combat/shikudo.md`).
