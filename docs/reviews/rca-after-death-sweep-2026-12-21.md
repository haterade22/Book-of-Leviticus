# Root causes: the sweep after a tower death that did not walk, 2026-12-21

For the next refresh of the checklists. Found by the review of v4.7.801 before its push (two reviewers, each with a second reader who re-ran the claims), on the setting
`mnem explore afterdeath`, which was off by default since 2026-12-17 and is on from this release.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | A sweep started in the rebirth's room never left it. That room is the holding room we came down from, so its `down` door is walked: `MAP.unexploredExits` drops it, and the backtrack and the patrol take planar steps only. The sweep said ON, "grid swept", patrolled 4 times and waited for a GO. The same happened to a player's own `mnem explore on` (live 2026-12-17 09:51:42 and 2026-12-07 09:51:22) | The tests of 023 replaced `M.exploreOn` with a counter: "it was started" was the whole claim. Live check 452 (a death with the setting on) was never done, because the setting was off. The two live logs were there and nobody asked them | `M._nextExploreStep` takes the walked `down` from a room with no planar exit. `test_after_death_sweep_2026_12_21.lua` runs the death, the pause and the walk on the real 005, 008, 009 and 023, and reads the rooms we walk through |
| 2 | MEDIUM | `mnem explore off` in the pause said "not running" and the sweep started later | The wait is a second kind of "on", and `off` knew one | `ataxia_afterDeathCancel` in `M.exploreOff`; test in the same file |
| 3 | MEDIUM | A second death in the pause lost the rooms of the first: the new record held only the rebirth's room | The record is one for each death; the need is one for each ripple | The rooms of a death in the same ripple are kept (`ataxia_deathConfirmed`); the pause starts again |
| 4 | MEDIUM | The wide hold was one for each death: one denizen next door used up the hold of the room that killed us. Known class (review of 0103825a4), then fixed for the rebirth's room only; the new default gave it to every save | A fix at the one room that was reported | One judgement for each room (`d.judged`) |
| 5 | LOW | The look down was sent off balance, where a glance shows nothing, and no answer counted as an empty room. Under dementia each look gives the room a new number, which read as "you moved" | The explorer's own glance waits for both; this one called the sender below that wait. | The wait (5 s at most), a second glance, and `movedAway` |

The second review, of these fixes, found five more, all fixed before the push:

| # | Severity | What was wrong | What prevents it now |
|---|---|---|---|
| 6 | MEDIUM | The new way down was also taken BETWEEN ripples: the holding room keeps its number for a whole climb, so the old `down` is still on the map. The refused step took the sweep out of its pause, and a GO in the next seconds did not resume it | `wayDown` says no while the room prints "There are no obvious exits." |
| 7 | MEDIUM | A start room of lava kept the restarted sweep upstairs: the lava edge refuses the only door | The door is taken through the crossing's gate |
| 8 | MEDIUM | Under a permanent dementia the reckoning stayed in the cell of the death, and up to half of the grid was never walked (simulated) | `MAP.drResetPos` at the rebirth |
| 9 | LOW | One attack with the explorer on still ended the hold for every room of the death: the one branch that the fix of row 4 left | `j.done` there too |
| 10 | LOW | `on` and then `off` within a second cancelled the restart and left the sweep running | `off` goes on to stop a running sweep |

The third review (a simulator on random grids, and a reader) found eight more, all fixed or written down before the push:

| # | Severity | What was wrong | What prevents it now |
|---|---|---|---|
| 11 | HIGH as reported, MEDIUM in play (permanent dementia at a death is not in our records) | What was left of row 8: the reset came 2 s after the death, and by then the rebirth's exits line had replaced the exits of the cell we died in with `down` alone. 21 of 40 simulated grids ended with the killers alive | The line itself says where we are: it names `down` and nothing else. `MAP.drHome` (005) goes to the origin BEFORE it is written, and undoes a step that died with us |
| 12 | MEDIUM | Wrath and Righteousness judges a slain line for 1.5 s, and in that time the new way down walked the reborn player into the grid, where the basher then went off | No step while `ataxiaTemp.rfDeathHold` stands (3 s at most) |
| 13 | MEDIUM | The lava gate on the only door had no bound and no reason: under Bravado the sweep stood in the holding room | `M._wayDownWaits`: it says why, keeps looking, and goes after 60 s at 90% health when only the number is in the way |
| 14 | MEDIUM | A step that was sent and died with us was written as the way into the holding room: the door of the death room counted as walked, and the room behind it was never swept | `holdingRoomEdges` (005) takes that edge off and puts the true one back |
| 15 | LOW | Under dementia the rooms of the death were held by the game's invented numbers | The map's own cell (`MAP.drLeft`) is held too |
| 16 | LOW | Both lava crossings of a ripple could be spent before the death, and the new sweep starts on the first side | They are given back with the new sweep |
| 17 | LOW | The tutorial still said that the sweep stays off after a death | The lesson and `docs/tutorial.md` |
| 18 | LOW | The restart types no `defup` | Said in the changelog; server-side curing brings the kept defences back within about 15 s (decision logs) |

The fourth pass (a simulator with 40 random grids for each series, old code against new) found no regression in an ordinary wade: the traces without a death are the same, room by room. It found four more faults, three of them older than this work, fixed in v4.7.803 (UNCHECKED simulator numbers, none seen live):

| # | Severity | What was wrong | What prevents it now |
|---|---|---|---|
| 19 | HIGH as reported, MEDIUM in play | A dementia that ends inside a ripple leaves numbers and "dr:x,y" strings as room keys; the patrol sorted them together, and the Lua error ended the tick with no next one. 40 of 40 grids stood. "Everything treats the key as opaque" (04-ripple-map.md) was not true for one sort and one `<` | `roomKeyLess` (008) |
| 20 | LOW | Row 11 undid only the last Room.Info of a burst | The record of the step stays for 0.2 s (`MAP.drArrive`), until the room's exits line is read: the first form of this fix also undid a step that had landed 0.1 s before the death (found by the review of v4.7.803) |
| 21 | LOW | Row 8's fault at its mirror site: the hermit's landing reset the reckoning and left the map on the cell we fled | `MAP.drHome` (005), the death's own undo, at the landing too: a step in flight was counted by the landing's Room.Info (review of v4.7.803) |
| 22 | LOW | Row 12's gate was only in the tick; the hermit's landing sends its step itself | The same gate there. Open: the order Room.Info, then slain line |
| 23 | HIGH while dementia lasts, older than this work | `MAP.drArm` was called for the sweep's steps only. The comments in 005 said that the swarm's tumbles and pulls are counted; no code did it. A pull did not heal itself: its landing left the map on the swarm room, the move watch called the move lost and sent it again. 0 of 20 simulated grids cleared | `M._tacticalArm` arms, `S.onTumbleStart` too (the panic's tumble is sent without it), and a refused, lost, dropped or given-up move disarms. `mnem explore off` and `S.reset` do not: the step can still land |
| 24 | LOW, made by the fix of row 21 | Slain within 3 s of a fling: the rebirth's Room.Info was taken for the landing, whose undo then forgot the cell of the death | `MAP._drFled` keeps it for 5 s |
| 25 | LOW, made by the fix of row 20 | The holding room's own `down` line marked the step as landed; and `MAP.drHome` did not ask the mark when the exits line came first | Not set by a line that names `down` alone; asked in `MAP.drHome`. The test runs five orders of the lines, each with and without a step in flight |
| 26 | LOW, made by row 22, **the one effect of v4.7.803 outside dementia** | The new gate returned before the lines that end the fling's attack hold. After a SAVE the sweep went down and stood among the denizens without a round until the hold's 8 s, counted from the fling, were over | The landing ends the fling's own hold, judged or not |

Rows 20, 21, 24, 25 and 26 are one lesson: four small fixes in a row each broke an order of events that the one before had right. The list of the orders came last; it belongs first.

Known and left under dementia (the last pass, 2026-12-21; simulator, none seen live, most of them also in the version before):
- A second Room.Info of one landing, after the swarm armed its next step, is counted as that step until the true landing. A window of 0.4 s was proposed and refused: a true step can land 0.1 s after the last one, and no log shows such a second event.
- A look typed by the player while a pull waits: the same, and it heals the same way.
- "In, hit, out" with the step in lost: the step out is counted as the step in.
- A queued step that the game runs in the same moment as the panic's `cq all` is not counted.
- The exits line of the rebirth's room before the slain line: the cell of the death is not known. Our two records have the slain line first (`kb/raw/live/2026-12-15_tenderised_flesh_salve_death.txt`, rows 698 and 701).
- A second bout in one ripple goes on from the last cell of the first one.

Known and left: with a maximum health under about 9,800 the step into a lava start room after 60 s leaves less than one more tick of lava (row 13). No bar on the health changes that; the other choice is a sweep that never leaves the holding room.

## What to ask in a review

- **A correction that runs on a timer: what does the game write in between?** Row 11's reset was right and 2 s late. Hang it on the line that proves the fact.

- **A rule for one moment in a room: who else stands in that room, and when?** The holding room is the rebirth's room, the room between ripples and the hermit's landing.

- **A feature that ends in "start X": does X do its work from THAT place and state?** Run the real X in the test, and assert what it does (a room walked), not that it was called.
- **A setting that goes from off to on by default is a new release of everything behind it.** Read all its live checks first: a check that was never done is an unknown, not a pass.
- **A new way of waiting to be "on": does every `off` reach it?**
- **A comment that says "this also covers X": grep the caller that does it.** Row 23 stood for months behind such a comment.
- **A fix of an order of events: write down all the orders, and run each, before the first line of the fix.**
