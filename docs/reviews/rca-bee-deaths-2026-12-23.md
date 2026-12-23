# Root cause: two deaths to giant honey bees in ripple 29, 2026-12-23 (12:37:27 and 12:38:11)

A Runewarden, Sword and Shield, v4.7.829, 13,800 health. All figures are OURS, from the raw wade record and the decision log of that day.

**The room:** three bees, then two, each about 830 damage a second in blows of 1,400 to 4,800. They follow every step out, they fly, and they break a shield.
**The cause:** we hardly attacked. Two swings in the last 16 s of the first death, one in the last 15 s of the second. The balance went to other things:

| # | Severity | What took the time | Seconds | Why it was missed | What prevents it now |
|---|---|---|---|---|---|
| 1 | HIGH | uruz, then dagaz, in the room with three bees: 100% to 29% with no attack | 3.6 | The rule counted denizens and never asked how hard they hit. Uruz gives 0.9% a second, the bees took 18% | `ataxiaBasher_roomRatePct` (`basher/002`), test in `test_ground_runes_2026_12_22.lua` |
| 2 | HIGH | `falcon recall` in the fight (trigger 022) | 2.97 of equilibrium | Three comments called it free; nobody had measured it | `ataxiaBasher_petStrayed` (`basher/005`) waits for the end of the fight; the hyena's trigger 373 too |
| 3 | MEDIUM | BISECT as the hit of a hit and run | 2.9, not 1.5 | The rule compared damage, not the time until the step out can go | The short swing when a way out waits and the room is hard |
| 4 | MEDIUM | A touched shield at 29%, broken after 0.65 s | 5.1 of equilibrium (confusion doubles it) | Nobody had seen that a bee breaks shields | Learned from that fight (`ataxiaBasher.shieldBreakers`), saved |
| 5 | - | `cq all;falcon recall` sent 15 times in 4 s from the keyboard: each `cq all` deleted the queued attack | about 4 | Not ours | Told to the maintainer |

The sweep was started again 22 s after the first death, and the bees stood next door. Our own pause after a death is 120 s.

## What the review of the fix found (2026-12-23, one independent reviewer; its replay was run again with other lines)

| Severity | Finding | What was done |
|---|---|---|
| HIGH | The rate counted every blow in our records as a hit: uruz was off in 31 of 45 recorded sketches with three or more denizens, against the maintainer's rule | 0.54 of the sum counts: 12 of 45, the bees are still among them. A test with our real records (bees, buckawn, handmaidens, vampires), not with invented blows |
| MEDIUM | The recall went out without balance: the game ran it behind the queued step, in the next room (12:37:55.98) | It waits for balance, equilibrium and the end of a step; the whistle line ends the wait, not our send |
| LOW | A hyena that mauled again was still recalled; a second refusal within 10 s left a false cooldown of 30 s | An order that she obeys ends the wait; each refusal gives the maul back |
| LOW, not changed | After a crash of Mudlet the fractures can stay at 26 on the server until the next bad fight with a fracture (`ataxia/016`, also `024_Tender_Salve`) | Known gap; it only delays a fracture's cure |
| HIGH (the re-check) | The 0.54 also counted for BISECT: two bees fell under its line (5.0%), and two bees were the second death | BISECT asks for the whole sum (9.2%), with a test on two real bees |
| MEDIUM (the re-check) | The recall could go out on entering a room, and it was repeated for ever with the basher off | Not while the room settles; at most 3 times, once with the basher off; it waits 300 s, so the next boon screen gives it a free moment |

**Why the first version missed it:** its test used blows that I had chosen (1,660 and 500), so it could not show what the rule does in the rooms that we really meet.

## What was not changed

- The one retreat for each fight held until 18% health ("we already left one room"). It is the existing rule, and the bees follow every step anyway.
- The two rate lines (6.5% and 3% of our health a second) are ASSUMED from the sums in `kb/mechanics/ground-runes.md`. Live check 861 reads them in the next Runewarden wade.

## The third death: ripple 30, 12:45:28, a room with two savage hellcats and two wizened imp mages

The last life, 13,803 health and full on the way in; dead after 10.5 s. Prey was in force ("every denizen tracks a retreat", our own echo), so no step out could help.
All four hit us for about 1,750 to 2,250 a blow. **We landed no swing in those 10.5 s.** The time went to:

| At | What | Cost | What changes |
|---|---|---|---|
| +0.2 s | `activate bloodshield`, in the room | 0.85 s of equilibrium | It goes up before the door (v4.7.831). The glance had just taken the equilibrium, so the raise before the step was refused |
| +1.2 s | uruz | 1.8 s of balance | Not sketched in such a room (v4.7.830) |
| +2.9 s | the last stand's shield; an imp mage broke it after 1.07 s | 3.4 s of equilibrium | Learned in that fight: "a wizened imp mage breaks shields", saved |
| +6.3 s | the card Icosse | 1.5 s | Nothing |
| +7.7 s | sowulu, for the nails | 0.7 s | Nothing: with the boon Hammer and Nail it nearly triples our swing |
| +8.5 s | dagaz at 5% health | 1.3 s | Not sketched in such a room (v4.7.830) |
| +9.7 s | the card Maran | - | Nothing |

**Would the attacks have saved us? No.** The four had about 68,000 health each. At our best base rate (3,628 a second, BISECT with nails, crits x2.6 on top) all four need about
29 s, and we had about 8. With Prey the way to survive this room is to be stronger or to stop before it, not a better order. The count rule and the sum both knew it ("margin
-12669") and had no move left. That is the maintainer's strategy question: end a run on the last life before such a room, or fight on.

### What the review of v4.7.831 found (2026-12-23, one independent reviewer, tier 1)

| Severity | Finding | What was done |
|---|---|---|
| HIGH | The shield and the step stood in one queue. The game runs every waiting entry of a queue at once, so the step would be refused (`kb/raw/logs/ours/2026-12-17_195720_Veera.log`:6734-6738: TOUCH SHIELD, then ENDURE refused 1 ms later) | The step waits for the glance's equilibrium (`M._shieldDefers`), then the raise and the step go as before every step down |
| MEDIUM | That path also lost the watch on a lost step (6 s instead of 2) | Gone with the same change |
| MEDIUM | A quiet wait asked for our health each 3.3 s, not 2.1 s: its gap was tuned to the slow tick | `VITALS_GAP` 1.6 s, with a test of the interval |
| LOW | A look no longer restarted the 2 minutes of the holding room; saved `_...Trig` ids came back | Both fixed |

**Why the first version missed it:** the queue behaviour stood in our logs, and I wrote the rule from the help text. The two older places with the same form (NUMB before a door, the raido and
the hermit before a step) work only because the game holds the refused step by itself; not changed.

## The fourth death: Serpent, ripple 19, 13:43:28 (4.7.829 was loaded)

A room with a fungal toad and two massive swamp pythons, entered at full health (11,305). 14,142 damage in 4.3 s. By our records the three deal 21% of our health a second.

| At | What |
|---|---|
| +0.00 s | The bite goes out, 13 ms after the room's list: 2.8 s of balance (OURS, the usual cost); this time the balance came back after 3.5 s |
| +0.06 s | 59% health. The escape is chosen at once and queued, but a leap needs balance |
| +2.7 s | 18%, webbed |
| +4.3 s | Dead, with the leap still waiting |

**The cause:** the longest swing we have, as the first act in a room whose sum we knew. The garrote takes 1.7 s, so the leap would have gone before the web. That is a calculation, not a proof.
**The fix (v4.7.833):** `ataxiaBasher_serpentShortSwing`. The line of 10% is ASSUMED; live check 866 reads it.
**The first version was wrong too:** it had a rule for "an escape waits", which never runs (the round holds then), and it took the garrote for every hit of a hit and run. The bite does 644 damage a second there and the garrote 479, so that would have cost about twice the trips in rooms that were no danger.
