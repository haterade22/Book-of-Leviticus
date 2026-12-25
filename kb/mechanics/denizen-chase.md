---
topic: denizen-chase
confidence: MEASURED (OURS, one wade; the steps and the flights of four days); the advice is ANOTHER PLAYER, not confirmed
sources:
  - kb/raw/live/2026-12-21_basher_advice.txt
  - kb/raw/live/2026-12-15_tenderised_flesh_salve_death.txt
  - "%LOCALAPPDATA%/LEVI/wades-raw/Leviticus Dom Profile/2026-12-21_094634_Runewarden.log (and _part2.log; the maintainer's machine, not in git)"
code:
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/009_Swarm_Tactics.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/basher/001_Bashing_Functions.lua
  - src_new/triggers/levi_ataxia/for_levi/leviticus/771_Consider_Lines.lua
last_verified: 2026-12-24
---

# Which denizens chase a step out, and which break our shield

Kiting a denizen that chases away from the ones that stay is how a fight is split; knowing the kind decides it. The advice below
is another player's; the table is ours. Plan: `docs/plans/wade-adaptive-waits.md`, step 5.

## The advice (ANOTHER PLAYER, a high-level basher, 2026-12-21; verbatim in `kb/raw/live/2026-12-21_basher_advice.txt`; not confirmed)

| Claim | Where we stand (code read 2026-12-21) |
|---|---|
| "Kiting mobs that chase away from other mobs is big" | Done in kind, not by kind: the pull and the hit and run step out and fight what follows in the funnel room (`009_Swarm_Tactics.lua`, header "-> in the funnel room: fight whatever follows"; `S._enterFunnel`). It never asked WHICH kind chases; in the release after v4.7.786 it does (`S.chases`, `S._funnelWindow`). |
| "Learning the mobs matters"; "a lot of [elementals] don't chase" | Now measured below (OURS). Elementals: one errant firestorm elemental in two steps out followed once, one errant frost elemental followed once: too few to say. |
| "Lots of critters chase but actually don't break shields" | The shield side was already per kind: `SHIELD_BREAKERS`, `SHIELD_PASSERS` and the learned `ataxiaBasher.shieldBreakers` (`basher/001`). In our wade the chasers split both ways: nightmare passes the shield, dream horror and hideous claw fiend break it, pit demon is blocked ("hurls itself against your shield"). |
| "Glancing" | Done: the glance counts the denizens ahead (`M.denizensAhead`, `008_Explorer.lua:2337`; v4.7.785). |
| "Rage pulling, optimizing battlerage use so there's no waste" | NOT done as a plan; step 6 of the plan, measured first. |
| "Crows deal massive damage when you have slashedthroat" | NOT in the code (no match for `crow` with `slashedthroat` in `src_new/scripts`, `kb/mechanics`, `.claude/projects/basher`). Unverified; check the logs for a crow before acting. |
| "Oryxes can now be parried" | NOT used: the oryx code is about its charge and the shield (`basher/001:1986`, `009:1020`); no parry of a denizen. Unverified. |

No strategy changes from the advice alone. The only behaviour built is the measured one below.

## Method (OURS)

One wade: Runewarden, `2026-12-21_094634` (two log files, 1,364 room changes, 104 steps out with a denizen with us, by walk,
mountjump, tumble or leap). For each step out: the hostile denizens (by id) listed in the room we left; **followed** = the same id is
listed in the landing room within 5 s (median delay 0.65 s; the two slow ones, an undead knight 4.96 s and a whisper spider outrider
3.27 s, may be roamers). A kind is counted once per step out (an event), not once per id: one step out beside a crowd of four kinds is
one event for each kind, so the three kinds of the lava room (pit demon, giant centipede, hideous claw fiend) are ONE event each.
Steps out with an icewall or a wall of thorns in either room are left out (16 of 104): a wall stops a follower for another reason.
Our own denizens and mounts are out. One wade, one character, one afternoon: **UNVERIFIED for any other class, ripple or affix.**

## The table (OURS, open door, 88 steps out)

"Ids" is how many different denizens of the kind we saw; a kind seen as one or two ids is one mob's habit, marked thin and left out of the seed.

| Kind | Steps out | Ids | Followed (steps out / ids) | Reading |
|---|---|---|---|---|
| iron malagma | 15 | 6 | 0 / 0 | stays |
| lean dirangi | 10 | 5 | 0 / 0 | stays |
| Arcadian archer | 9 | 5 | 0 / 0 | stays |
| invar malagma | 9 | 3 | 0 / 0 | stays |
| undead knight | 10 | 8 | 1 / 1 | stays (one slow arrival, 4.96 s) |
| sleek dirangi | 6 | 4 | 0 / 0 | stays so far (under 8 steps out) |
| accursed skeleton | 5 | 4 | 0 / 0 | stays so far |
| dryad handmaiden | 4 | 3 | 0 / 0 | stays so far |
| steel malagma | 14 | 2 | 0 / 0 | THIN (2 ids): not in the seed |
| Arcadian sentry | 6 | 1 | 0 / 0 | THIN (1 id) |
| Tsol'dasi warrior | 6 | 1 | 0 / 0 | THIN (1 id) |
| watch spiderling | 5 | 1 | 0 / 0 | THIN (1 id) |
| whisper spider outrider | 6 | 1 | 1 / 1 | THIN (1 id), mixed (3.27 s) |
| manifested nightmare | 8 | 8 | 8 / 8 | chases (delays 0.65 s median, 6 of 10 at 0.76 to 0.94 s; it also SUMMONS, `S.onSummoned`) |
| dream horror | 2 | 5 | 2 / 5 | chases (2 of 2 steps out) |
| lava wyrm | 2 | 3 | 2 / 3 | chases (2 of 2 steps out) |
| pit demon, giant centipede, hideous claw fiend | 1 each | 3, 2, 2 | 1 / all | one event each: unknown |
| rajamala slaver, dwarf initiate, vampire noblewoman, soldier of Nemuritoaure, undead nautilus, errant frost elemental | 1 each | 1 to 2 | 1 / all | unknown |
| errant firestorm elemental, trained dwarven sentry | 2 each | 2 and 3 | 1 / 1 each | unknown |
| Lyaeus (5), Seasone (4), aristocratic vampiress (3) | 3 to 5 | 1 to 2 | 0 / 0 | named NPCs, THIN, not in the seed |

Followers by the way we left: walk 6 of 6 chasers, mountjump 20 of 20, tumble 5 of 5 (a leap had no chaser in it). Whether a kind
was hit before we left made no difference to the chasers.

The earlier count by id (a kind's every id counted) said "pit demon 3/3, lava wyrm 3/3, claw fiend 2/2, centipede 2/2": they stood in
one room at one step out (`11:23:29.97`), so they were one event each, not three. Checked in the raw log.

**The rules of `S.chases(name)`** (`009_Swarm_Tactics.lua`): `true` when every one of 2 or more steps out was followed, or 70% or more
of 3 or more; `false` when 15% or less of 8 or more steps out were followed (3 steps out with no follower proves nothing: a wall or a
slain mate also leaves nobody); `nil` otherwise, with the reason; under 3 steps out, what CONSIDER said of the kind stands in (below). The seed (`CHASE_SEED`) is the kinds above that are not THIN.
The learner adds to the saved `ataxiaBasher.chaseRecord[mobKey] = { left, followed }` (with `chaseRecordV`; a record of an older
version is thrown away) at every ground retreat. `mnem swarm chases` lists it, `mnem swarm chases reset` clears it.

**What the learner counts.** The hostile denizens (ids) of the room left, when the retreat is noted; the verdict is read 1.5 s after
the landing from the landing room's list (not before that room's `Items.List`, `S._roomListFresh`). A kind is "followed" when one of its
ids stands there. An id that is first seen there up to 5 s after the landing, after we called it "stayed", turns the verdict into
"followed" (once). Not counted: a retreat with a wall of ours in either room (read at the landing and again at the judging, because the
wall is raised after the retreat is noted), a boon that sheds pursuers, the kind that summoned us this ripple, and an id slain after the
note (`S.onSlain`).

## Every step out of four days (OURS, 12 raw records 2026-12-21 to 24, all affixes and boons mixed; one reader, UNCHECKED)

**1,083 steps out with a denizen beside us.** With one or two there, 119 of 817 were followed; with three or more, somebody came along in 45 of 266, and everybody in 15. An arrival that our
own way back into the room can explain is not counted.

**The line "It will track foes who flee." tells it, on open ground** (no wall in either room, a walk, a leap or a mountjump):

| CONSIDER had said | Followed, per kind and step |
|---|---|
| tracks | 68 of 88 (77%); of those that had already hurt us 63 of 78 |
| asked, no such line | 10 of 391 (3%) |
| not asked yet | 48 of 163 (29%) |

- **A tumble loses them:** 7%, 4% and 5% in the same three rows. **A wall too:** 11%, 0% and 11%.
- **Kinds that nearly always come:** Ironbeard 13 of 14, giant honey bee 8 of 10, a cat wearing a hat 7 of 7, huge ferocious manticore 5 of 5, Unsidhe wretch, giant crow and dwarf initiate 4 of 4
  each, the Wyrm Lord 3 of 3.
- **What a step gives us** (damage to us per second, before and after it): from 840 to 86 when nobody followed (106 steps, no death in the next 30 s), from 1,349 to 807 when all followed (60
  steps). So a step pays even then: LEVI does not stay in the room because they follow.
- **Upwards the same:** who can fly and follows came up in 3 of 3 flights ([flight-in-the-tower.md](flight-in-the-tower.md)). Until v4.7.853 our table knew 9 of the 35 flyers: the sentence is read since
  v4.7.824 (2026-12-22), and a kind that was asked from 2026-12-18 to then was never asked again (`CONSIDER_REV`).
- **Under Prey the line stands in every block** (9 of 9; three of those kinds were asked outside Prey without it), so LEVI does not keep it then, nor "It can fly." under Airborne. A kind that it
  met only in such a ripple is asked once more in another one (v4.7.853).

## What CONSIDER says of a kind (SOURCE: the game's own lines; the comparison is OURS, one wade)

Since Changes 467 (2026-12-18, `kb/raw/announcements/changes_467_2026-12-18.txt`: the contendersglass shows "several common denizen
behaviours") a CONSIDER block holds sentences like these (wades-raw `2026-12-21_094634_Runewarden.log`, 10:28:41, answer to `consider 419928`):

    A rajamala slaver almost glows with nearly god-like power.
    Sentience governs this creature's actions.
    It will block those who attempt to flee.
    It will track foes who flee.
    He has 100% health remaining.

The sentences are about the denizen that was considered (the strength line names it; they themselves say "It"). Others seen: "It can fly.",
"It will enrage at low health.", "It is hardened against critical strikes.", "It cannot be dealt a critical strike.". Blocks from before
2026-12-18 have none of them (a manifested nightmare on 2026-12-14, the profile's `wades/deaths/2026-12-14_153804.txt`), and a player
without the glass may see none: **a missing line proves nothing.** After the health line the glass prints the exact resistances as a table
(`Resistance              Value`, then rows such as `Physical cutting:         66%`; 16 blocks of 2026-12-21, whole, in
`kb/raw/live/consider_table_2026-12-21.txt`). Seen: 25% to 100% in steps, no negative number.

**When we ask:** once for each name and form of the output (`ataxiaBasher_considerRecon`, `basher/001`: a direct send with the first attack
round on a new name; never while Death Stare is held). 39 kinds were asked in the wade of 2026-12-21.

**Does the line agree with what they did?** Yes, in every case we have. The method is the one above, but steps beside a wall are NOT left out
here; "followed" = within 1.5 s (a script over the raw log, 2026-12-21; the numbers are OURS, one wade, UNCHECKED by a second reader).

| CONSIDER said | Kinds that were beside us at a step out | Steps out | Followed |
|---|---|---|---|
| tracks | manifested nightmare 10 of 10, dream horror 2 of 2, rajamala slaver, dwarf initiate, vampire noblewoman, errant frost elemental 1 of 1 each, errant firestorm elemental 1 of 2, trained dwarven sentry 1 of 2 | 20 | 18 |
| asked, no such line | iron malagma 15, steel malagma 14, Arcadian archer 12, undead knight 10, Arcadian sentry 9, invar malagma 9, Tsol'dasi warrior 6, whisper spider outrider 6, watch spiderling 5, spectral daemon 2, burly Ioje guard 1 | 89 | 0 |

The two slow arrivals of the table above (undead knight 4.96 s, whisper spider outrider 3.27 s) are kinds WITHOUT the line: more likely
roamers. Outside that wade: a Delosian guard (Bard, `wades/deaths/2026-12-19_173754.txt:71-75`, both lines) followed our tumble within
0.2 s with two others (`:1755-1767`). Tracks, but no step out seen: Ramean the Arcadian gatekeeper, towering black-skinned daemon,
crimson-skinned daemon, undead squire, unbound firestorm elemental, Dr. Kortoxian; elite Quisalis assassin (`wades/deaths/2026-12-19_164614.txt`);
tash'la interceptor (the saved samples of the profile).

**The bosses: the line decides (OURS, 12 raw records of 2026-12-21 to 24, 88 exits of our own from a boss who stood with us; exits where he pushed us out are left out).**

| CONSIDER said | Bosses | Our exits | Beside us within 1.5 s | Came later |
|---|---|---|---|---|
| tracks | Ironbeard 7, Wavel 3 | 10 | 9 (0.06 to 1.04 s) | 0 |
| asked, no such line | Terias 26, Hildabroom 19, Celepharn 13, Duke Semiro 6, Lyaeus 5, Giacinto 4, Seasone 4, the Imp Lord 1 | 78 | 0 | 4 (Terias 3, Celepharn 1; after more than 2 s, never at the next exit too) |

- Ramean and Dr. Kortoxian have the line too; no exit from them is recorded. The Wyrm Lord has it as well (asked 2026-12-22 17:33:48): his charge pushed us out three times, and he was beside us 0.97, 0.82 and 0.70 s later; no exit of our own from him is recorded.
- **Of the three who came along, the Wyrm Lord and Ironbeard can fly** ("It can fly."); Wavel cannot. So a rest in the air is an answer to Wavel only (`flight-in-the-tower.md`, "When LEVI flies").
- **A tumble with Roll Hide did not lose Ironbeard** (2026-12-24 15:03:23.95: he was there 0.06 s later). One case.
- An earlier count here and in the code, "a boss came along in 4 of 32 first exits, and in 11 of 11 once he had done it", mixed bosses with and without the line, and counted the times when Ironbeard pushed us.

**Blocks:** rajamala slaver, manifested nightmare, Delosian guard, ursu man (saved sample). The line of the block is
"<name> stops you from moving that way.": we hold it from a rajamala slaver (10:28:51.843, on a walk out) and from a Delosian guard
(2026-12-19 17:35:54.037, on the pull), and since 2026-12-23 from the kinds below. Those two have the CONSIDER line; the others were not asked here. Ten steps out beside a nightmare were not blocked, so a
blocker does not stop every step. **How often (OURS, the raw wade records of 2026-12-21 to 23):** 28 lines: 27 refusals of a plain walk of ours, and one of a panic run. Among the steps sent as
`stand/<dir>`: Duke Semiro 3 of 7, a Fomori of Unsidhe 3 of 24, a stout footsoldier 3 of 39, the others 1 of 10 to 1 of 20. So it is rolled at each step (INFERRED).
No leap, mountjump or tumble was refused with this line. The game rolls it BEFORE it asks for our balance: 24 of the 27 came while we were off balance
(`kb/raw/live/2026-12-23_denizen_blocks_step.txt`). Ironbeard's "chuckles merrily as he blocks you in." is another thing: it comes as we ARRIVE, with no step of ours sent.

**In the code:** trigger 771 learns both for the kind (`ataxiaBasher.denizenResist[kind].tracks` / `.blocks`); the kinds of our logs are built in
(`CONSIDER_SEED`), because a name is asked once for each form of the output (`CONSIDER_REV`). `S.chases` answers "chases" from it only while our own record has no verdict and fewer than 3
steps out; "stays" never comes from it. A blocker is listed (`mnem swarm chases`); its refusal of our step out is answered with the jump at once (`S.onStepBlocked`, trigger 766, v4.7.836).

## After a death: do they go back? (OURS, 39 deaths with lives left, 2026-12-03 to 12-21; UNCHECKED by a blind reader)

The maintainer's picture (2026-12-21): after a death the denizens go back to their places and stop chasing. Read from the death files, the
decision logs and the one raw wade record that has the ids of a whole room. **It is true for some and not for others, and no reset time is
known.** We never see what they do while we are away: every position is from the moment we met them again. Seconds count from the slain line.

| Case | What we saw |
|---|---|
| Went back: undead colonel, 2026-12-09 15:12:53 | Followed our tumble one room south into the ripple's start room and killed us there. At +91 s the start room had no denizen; at +98 s a glance showed him in his own room (the same id) |
| Probably went back: lava wyrms, 2026-12-14 10:39:08 | Followed us one room west; at +29 s three wyrms stood in their first room again. By kind and count, not by id |
| Still after us: Delosian guards, 2026-12-19 | Five in the start room at +15 s (one id matched); after the death before that one, four walked in on us at +38 s |
| Still after us: shade of nature, 2026-12-11 | The same id with two others at +39 s in the first room we came to |
| Not back: unbound magma elemental, 2026-12-10 | At +134 s in a room that was neither its own nor the death's |
| Not back: lesser fire elemental, 2026-12-14 | At +1,808 s in another room than before the death |
| Not back: six followers of ripple 47, 2026-12-21 | At +144 to +389 s in or near the room of the death; where they live is not known |
| Nearer, then stayed: giant honey bees, 2026-12-23 12:37:27 and 12:38:11 | At +25 s three stood one room nearer to the start room than the room of the death, and killed us again. At +126 s two of them stood in that same room, at 40% and 74% of their health |

- **Under 40 s is too short** (the guards, the shade). Nothing in the logs shows that more than about 120 s helps, and the killers heal while we wait
  (the colonel 35% to 53% in about 100 s). So LEVI pauses 120 s: a judgement, not a measured reset (`mnem explore afterdeath`).
- **The rebirth's room is safe.** "Wading the Mnemosyne" has one exit, down, and no denizen came into it in any stay (39 stays, about 1,580 s, in the raw
  record of 2026-12-21; up to 1,803 s in the death files). **The start room below it is not:** denizens stood there at many returns, and some live there.
- **Only Sanctioned Wade punishes the wait:** "You feel weakened by the residual energies of the Eye of Proteus." came each 30 s through a wait of 1,803 s in that room.
- **A pause does not save us by itself:** in 24 of the 39 we died again in the same ripple. The rooms of the death last, and the glance before a step, must do that.
- **They stand behind doors that we have walked** (OURS, 13 raw wade records of 2026-12-21 to 24; one reader, UNCHECKED): after 7 of 8 rebirths the first denizens that we
  met stood behind a walked door, and the sweep looked only through new ones. Twice they killed us again, 18 s and 21 s after that step (2026-12-23 12:38:11 and 14:14:28).
  Since v4.7.860 the sweep looks through walked doors too, after a death below ripple 50 (`.claude/projects/mnemosyne/07-explorer.md`, "After a death of ours").

## Do they leave while we are away? (OURS, 13 raw wade records of 2026-12-21 to 24, all affixes and boons mixed; one reader, UNCHECKED)

Question (2026-12-24): does a room empty when we wait beside it? Counted at each return to a room that we had left with somebody alive in it, in the same ripple, by the ids of the
room lists. Our own pets and those who came along with us are left out.

| Away for | Returns | Stayed behind when we left | Still there | Gone | New ones |
|---|---|---|---|---|---|
| 0 to 8 s | 707 | 1,413 | 1,336 (95%) | 77 | 45 |
| 8 to 15 s | 260 | 481 | 445 (93%) | 36 | 27 |
| 15 to 25 s | 35 | 66 | 54 (82%) | 12 | 5 |
| 25 to 45 s | 18 | 50 | 35 (70%) | 15 | 9 |
| 45 to 90 s | 17 | 28 | 17 (61%) | 11 | 8 |
| 90 to 180 s | 20 | 35 | 17 (49%) | 18 | 14 |
| 180 to 1,200 s | 11 | 34 | 5 (15%) | 29 | 3 |

- **They roam out, and others roam in.** After 25 to 180 s, 69 of 113 still stood there and 31 others had come: 113 then, 100 now. So a wait beside a door changes who stands there,
  and hardly how many. LEVI does not wait at the only door to a deadly room; it goes in prepared.
- **After three minutes and more the rooms were nearly empty** (34 then, 8 now; 11 returns only). Some of the 29 we had met and killed elsewhere by then; they are not counted
  apart. So the other rooms first is worth it, by time and by the fights on the way.
- **Who came along with us does not go home soon:** at our return to the first room 2 of 119 stood there again.

## Shield breakers (OURS)

The line: "A massive, translucent hammer rises out of <name>'s tattoo and smashes your magical shield." (`ataxiaBasher_onShieldLine`).

| Kind | Raw line | Built in |
|---|---|---|
| hideous claw fiend | wades-raw 2026-12-21_094634 part 2, 11:23:37.201 | yes (the release after v4.7.786) |
| robed dwarf | `kb/raw/live/2026-12-15_tenderised_flesh_salve_death.txt:302` | yes (the release after v4.7.786) |
| lich of Nemuritoaure, shade of nature, dream horror, firestorm elemental | see the comment above `SHIELD_BREAKERS` | yes (before) |
| greater earth elemental, unbound magma elemental, tash'la warrior, delosian guard | NOT found in any raw log we hold; they stand in the maintainer's saved `ataxiaBasher.shieldBreakers` (stamped 2026-12-19 16:16, 2026-12-10 13:25, 2026-12-19 10:47, 2026-12-19 17:36) | no: learned, not verified here |
| khalayx (a named foe, `kb/raw/logs/ours/2026-12-01_091132_Aegoth.log:4406`) | yes, the same line | no: not a denizen of the tower |

"A pit demon hurls itself against your shield in a futile attempt to harm you." (58 lines in the wade) is the shield HOLDING.
