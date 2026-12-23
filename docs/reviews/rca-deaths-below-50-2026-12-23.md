# Why we die below ripple 50 (2026-12-23)

The maintainer, after the death at ripple 19: "There is no way we should be dying below wade 50 with all of our artefacts, etc. Fix that as a priority."
All numbers are OURS: the wade rows, the decision logs and the raw records of this laptop. One character, so its artefacts and boons are in every number.

## The hard rooms

LEVI prints a sum when we enter: what the denizens here deal in 10 s, in % of our full health (`ataxiaMobs.danger`). 122 such lines, 2026-12-15 to -23:

| Sum in 10 s | Rooms | A death within 30 s |
|---|---|---|
| 100 to 150% | 87 | 2 |
| 150% and more | 35 | 7 rows, 6 deaths |

Rows of one fight taken together, 32 rooms had 150% or more. **6 deaths. In 6 of the 32 a rule of ours said that we must not leave (they follow, Prey, "we already left one room"): 4 of the 6 deaths, and the other two went
to 9% and 45% health.** In the 26 others: 2 deaths.

## The rule that was wrong

"The swarm followed the retreat -- another retreat will not shake them" (v4.7.370, from one death; then 45 s with no way out). Eight raw records, 2026-12-21 to -23, 915 exits under fire:

| Damage in the 4 s before | Next 4 s: stayed | Left | Left, followed in the last 45 s | Left, and they came along this time |
|---|---|---|---|---|
| 4,500 to 7,000 | 2,741 (n 184) | 1,586 (n 116) | 2,156 (n 23) | 4,484 (n 16) |
| 7,000 to 10,000 | 4,233 (n 40) | 1,414 (n 78) | 2,237 (n 20) | 4,210 (n 14) |
| 10,000 and more | 7,601 (n 13) | 1,568 (n 120) | 1,635 (n 27) | 6,459 (n 20) |

After an exit that was followed, the next exit was followed in 18% (n 171), in hard rooms 20% (n 70). Leaving never cost clearly more than staying from 7,000 up, and usually a half or less.
**Built:** `S._roomDeadly` (`mnemosyne/009`): 13% of our full health a second by the blows taken here, or 15% by the known blows (the 150% of the table above).
The two rules that it lifts stood in 3 of the 4 deaths; the 4th was Prey, which it does not lift.

## Theories that the records refuted

- **"Step out before the first swing."** Of the hard rooms, 2 of 10 were deaths when the way out was decided within 1 s, 4 of 22 when later or never. No difference that this number of rooms can show: not built.
- **"Keep walking, then the followers cannot hit us."** They hit as they arrive: the first blow a median of 0.33 s after a follower comes in, about 1,770 damage a second in our first half second.
- **"Run several rooms at once."** n 80, and only 4% followed: too few to say. Not built.

## What the numbers do not say

- The exits were not drawn by lot: LEVI or the player chose them. A room that let us leave can be an easier room at the same damage. The control group (stayed) has the same limit.
- 6 deaths are few. Live check 868 reads the next wades: hard rooms, exits, followed again, deaths.
- **Prey** stays as it was: every denizen tracks us there, and the death at ripple 30 (12:45) is not solved by this rule.
- Leaving does not kill them. A room of 200% still needs a way to win: one at a time, or the burst on the first one.
- The stand rule in shadow (`S._standShadow`) agrees: 59 rooms with a margin over 0, no death; 47 at 0 or under, 3 deaths; one round of 60% of our health or more, 3 deaths in 6.
- An exit into an unexplored room is not told apart from one into a cleared room. Dying fast, LEVI takes either.

## What the first version got wrong (review of c1a475142, one Opus reviewer; all three proved by running the code)

| Finding | Why we missed it | Now |
|---|---|---|
| HIGH: `levi share` let the start of a game line out, player names included | the fix of the first review dropped the capital-letter filter for "two words", and its test used clean names; the recorder writes `~` and 60 characters of the raw line when it knows no source | `D.source` refuses `~` and anything that is not a denizen's name in small letters; the test uses the recorder's shape, and the whole output of our real records was read field by field |
| HIGH: with Roll Hide the escape went back to the denizens that had not followed | "deadly" is asked before "shed", and two guards looked for "shed" by name | `S._deadlyDoorNo` at both guards |
| HIGH: the panic tumble looped between two deadly rooms (the bug of v4.7.482) | the U-turn rule was never asked there; the one-retreat latch, now lifted, was the only guard | the same function refuses the room we just fled |
| MEDIUM: the known blows were measured by another yardstick than the evidence | one line for two numbers: blows taken, and blows if each one hits | 15% for the second, the 150% in 10 s of the table |

**The re-check found two of these fixes still open.** They worked only in a test that set the state by hand: the panic never sets `S._fled`, and the
record of who stayed was written only with Roll Hide. Now `S._noteRetreat` writes `ataxiaTemp.mnemLeftRooms` for every retreat and pull,
`S._stayedIn` reads it, and the room of the last panic (`mnemPanicFrom`) refuses too. The new tests go in through `S.onVitals`.

## The two deaths at ripple 25: a boss who follows (2026-12-23, 14:12:02 and 14:14:28)

Source: our raw record `2026-12-23_125429_Serpent.log` and the decision log of the same wade. Chief Inspector Wavel, ripple 25, Serpent, 11,305 maximum
health in both fights (the 7,576 after 14:14:28 is our health outside the tower).

| Measured | First fight | Second fight |
|---|---|---|
| Length | 28 s | 21 s |
| Health we lost | 29,597 | 23,090 |
| Damage we did | 25,961 in 13 hits over 500 | 13,770 in 8 |
| His health (by GMCP, and by our counted hits at about 56,000 in all) | 100% to about 54% | 79% to about 54% |

- **His attack:** one each 2.04 s (median of 15), 1,142 to 4,120. The arcane glyph is the big one, 2,365 to 4,120 fire or cold, with no line before it.
- **The leaps did not end the fight.** Three leaps, and he was there 1.0, 0.6 and 0.4 s later. From 14:11:34 to 14:11:50 we did 21,842 damage, 1,357 a second. In the
  12 s after, with one leap, one shield tattoo (3.4 s of equilibrium), four bloodshields and a card, 4,119: 343 a second.
- **The bloodshield does not stop the glyph:** 3,414, 4,120 and 3,649 with it up. One cane blow fell on it, and one tick of an affix ate one.
- **The pause gave him his health back:** about 54% to 79% in 125 s, 0.2% a second.
- **An estimate, not a proof:** at 1,357 a second for all of the 28 s the first fight would have taken about 68% of him, so we would still have died once. After 20 s in place of
  125 he would have had about 36%, 15 s of our attack, and we lived 21 s in the second fight.
- **He would have come again.** Nine raw records, we leave with one denizen there and no tumble: a boss came along in 4 of 32 first exits, and in 11 of 11 once he had done it
  (Ironbeard 7, the Wyrm Lord 2, Wavel 2).
- **Refuted on the way:** that a leap late in his beat makes him miss an attack (10 cases of one follower, 3 lost one, no pattern).
- **Boons:** none that we held stops fire or cold damage of this size. He "cannot be dealt a critical strike", so our critical boons and paragons did nothing in this fight.
- **Open:** the Serpent's EVADE says that it loses "anyone who may be following you" (AB, 2.00 s of balance). We have no record of it against a denizen. If it holds, it is the real way to rest from a boss who follows.

| Cause | Now |
|---|---|
| A retreat from a boss who follows | `S._loneFollower` refuses it after he was seen to follow once, unless a boon sheds him |
| Shields that he goes through | `ataxiaBasher_bloodshieldUseless`: none after two that let the damage through |
| 120 s of pause against a boss alone | `PAUSE_BOSS`, 20 s; our defences were up 14 s after the rebirth |

### What the first version of these rules got wrong (review of a90b7605d)

| Finding | Why we missed it | Now |
|---|---|---|
| HIGH: any denizen that had stood in a room we left counted as a follower, so it refused a first retreat, also before a lethal hit | the record says who was there, not who came; the evidence was one boss | only the ripple's boss, only after he was seen beside us at a landing; the count above was made for it |
| HIGH, found while we fixed that: the function stood above the flags it reads, so the player's own ESCAPE was refused too | a Lua local that is declared later in the file is a nil global there; no test pressed ESCAPE, and the review read it as exempt | moved below them, and a test presses ESCAPE |
| MEDIUM: an affix's tick that ended a shield counted as his attack, and the count never ended | the hit list gives every hit to the only denizen | only a hit behind his own attack line; each ripple starts again |
| MEDIUM (re-check): a boss who came 3.09 s after our landing counted as proof, and he did not come again (Terias) | our count said "came along" and not how soon; all 11 repeat followers came within 1.04 s | 1.5 s after the landing at most, and never with a dementia room key |
| MEDIUM (re-check): the shield count did not end with the ripple, because only a new shield cleared it and none was raised | our test raised a shield in the new ripple before it asked | the question compares the ripple itself |
| LOW: the game can empty the room list before the slain line (5 of 13 deaths) | the test stubbed the list | an empty list asks when the boss last stood alone with us, 5 s at most |

A full CI run on the first version also failed one older test, which held the old rule: it now tests both sides (`swarm.leaveRate` 0 and default).
