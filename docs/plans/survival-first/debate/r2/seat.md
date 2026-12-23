# Round 2 seat (for Gemini, Codex, Kimi, Grok): attacks on v2

Paths: `009` = `mnemosyne/009_Swarm_Tactics.lua`, `aq` = `ataxia/003_Queueing_Related.lua`, `036` = `misc_scripts/036_Group_Danger.lua`, under `src_new/scripts/levi_ataxia/levi/ataxia/`.

## Core attacks

1. **Core 2: the stall test as written reads a stall when the denizen regenerates at all, and it is reset by the escape itself.**
   Proof: `_pullProgress` counts progress only when `hp < snap.hp` (009:1324). With a LEAVE snapshot, any regen while we heal gives `hp >= snap.hp`: every cycle is a stall, even 60 -> 30 -> (regen 40) -> 10. It returns false whenever `S.pulls[cur]` is 0 (009:1322), as for any plain escape. On progress it sets `S.pulls[cur] = 0` and prints "hit-and-run continues" (009:1328-1333). And v2:34 resets on "we change room", which every escape does.
   Change: snapshot at each ENTRY (as entrySnap is written today, 009:1495, :2541). Compare one entry with the next, i.e. net progress over a whole cycle, in a pure comparator of its own (do not call `_pullProgress`). Reset on target death, a change of `S.swarmRoom`, or the end of the ripple. CONFIRMED (code).

2. **Core 1: the prone-shield hold is not a shield. Used standing, it is a half-fight of 1.5 s.**
   Proof: `ataxia_proneShieldHoldStart` sends nothing (aq:733-742). Its only caller is the basher, which queues the stand and the shield itself (basher/001:472-473). Standing with no shield, the hold ends after `ataxia_PRONE_SHIELD_UP_GRACE` = 1.5 s (aq:714, :771-780). Our shield equilibrium alone is 3.40 s OURS (aq:705). The filter returns "" for the WHOLE `queue addclear(full)` line (aq:823-832). combatQueue joins `stand` and `parry` into that same line (aq:130, :196). So v2:48-49 ("the prefix still goes") is false.
   Case: standing, off equilibrium, the rule fires: no shield sent, rounds dropped 1.5 s, then the next round goes.
   Change: keep hand-written rules (replay.md:25 stands), but on a new PvP shield hold. It queues `touch shield` (the filter already passes that body, aq:825) and has a grace of at least 3.4 s plus equilibrium wait. Its end comes on the shield line or its strip. The prefix is sent as its own entry. CONFIRMED (code).

3. **Core 1: the rule's two inputs miss the deaths it is for.**
   Proof: `kb/classes/shield.md:16-18`: "A record is the game's data, not proof of what it enforces ... code reads this list only after a log confirms the row it needs". `non-aggressive` is also the default, and DOUBLESTAB, a player attack, carries it (shield.md:6-8). Every Apostate record (Evileye, Necromancy, Apostasy) says neither blocked nor bypasses. The health gate: "Health at death was 90-99% in several fights where the prompt shows true health" (foundations.md:46-47).
   Case: a lock or timed route kills at 95%, and "health under N" never fires.
   Change: each rule's trigger is its route's tell (`docs/kill-paths.md`, the existing softlock stage), not health. The "blocked" status needs a captured log line for that ability; with no capture the rule ships off. CONFIRMED (kb quotes).

4. **Core 1: no single rule can be "scored by kb_replay's frozen bars".**
   Proof: G1 and G2 are aggregate bars (4 deaths, 3 attackers; replay.md:31-32). G4 is per rule and labels any rule with no survived fight UNTESTED (replay.md:34). Today three of seven existing rules are UNTESTED, and airlord fails at 0.75 (replay.md:43).
   Change: v3 names the per-rule gate: G4 at or under the 0.647 baseline. An UNTESTED rule ships off. This does not overturn the choice. CONFIRMED.

5. **Core 3: `sr`/`srr` are not group keys.**
   Proof: `srr` is "Scytherus (All Classes)": Serpent scytherus mode, Magi stormhammer (157:3, :16-30). For Monk, `sr` is the Shikudo LOCK: "`sr` is the lock; the group damage route is `srd`" (154:29). For Blademaster, `sr` is `bmd()` (154:45-57).
   Case: a Monk solo presses `sr` to lock. That reads as group, so no hold, which is against ask B.
   Change: the press counts as group only for classes whose `sr` sets a group mode (Apostate, Serpent, DWB, Shaman, Magi, Infernal), plus `srd`. Drop `srr`. A press holds group for a stated number of seconds. CONFIRMED.

6. **Core 3: "a friend here" is not "a friend fighting".**
   Proof: `ataxia_isFriend` is true for 30 min after a party line or after "X has joined OR LEFT the group" (Party Friends trigger 007:34-41; 016:63-80). `D.hit` also drops a friend's hits (036:226).
   Case: X leaves our party (or is a spar partner) and attacks us alone. X is in `playersHere` and is a friend, so "group": no hold. D.check never counts X, so there is no warning either.
   Change: never count the current target or a player who hit us as the group's friend. Better: group means a friend here who acted on a hostile in the last N s. CONFIRMED (code). How often it happens: UNVERIFIED.

All three choices survive in kind; attacks 1, 2 and 5 break the mechanism as v2 wrote it.

## Slips and test gaps

- v2:19 healScale: a pool-heal line is seen only in the room. While we heal next door the 30 s window cannot open.
- v2:45 "the attacker's kill ability": with two enemies and no friend, which rule? Say: the lowest number wins.
- The Magi kite starts on `S.escapeLine()` (009:5254, 018:547, :632). A lift starts kites earlier, so the measure must log kite starts per arm.
- 009:1950: outdoors with a hover, `_retreatBlock` returns nil. The hover cycle is outside every latch.
- Test 5 break-backs: (a) +2% regen while out, net gain over the cycle: no stall; (b) `S.pulls[cur] = 0`: no false stall; (c) `S.pulls` and the hit-and-run line untouched; (d) the escape's room change does not reset the count.
- Test 6: standing, off equilibrium: shield queued, hold until the shield line or bound, stand/parry sent. Prone: byte-identical.
- Test 7: Monk `sr` = solo; Magi `srr` = solo; the target in the friend list = solo; a friend idle in the room with no action = solo.
- Test: the escape-cycle bound (item b) with each `_restoreRetreat` caller.

## Open items a and b

**(a) Solo PvP full retreat: default `warn`, with `auto` as a choice that ships off.** For leaving: "Leaving the room resets the race" (MEASURED, foundations.md:67-68). Against an automatic default:
- A failed leave costs 0.85-0.98 s of balance (foundations.md:68).
- At the first alert, an exit was open in 1 of 2 counted warnings (G3) and in 2 of 6 lock deaths (G5; replay.md:42, :44).
- Deaths come at 90-99% health (foundations.md:46-47), so a health-gated leave fires late.

`warn` already exists: the box "LEAVE: sd (wings)" or "IMPALED - WRITHE" (036:180-197). The case for `auto`: the trigger is a route tell plus a NAMED open exit, scored by G5 (at least 4 lock deaths with an exit named), never by health. Until G5 passes, auto stays off. The maintainer decides.

**(b) Bound: 2 escapes out of one room per ripple with no entry-to-entry progress. At the bound: fight in place, never leave.**
- Today the escape/heal/re-entry cycle has no counter (`_beginReenter` restores the retreat, 009:2848).
- Both existing bounds fight in place: MAX_PULLS 3 (009:63; "back in to fight that room in place", 009:1457-1462, :2528-2532) and LOCK_RETREAT_MAX 2 (009:854; "fighting here, the curing and the lock breakers own it", 009:937-941).
- Leaving fails the maintainer's hard limit (rounds.md r0: "press at cap 0 meets it, skip does not").
- Build: skipping one restore is not enough (`_restoreRetreat` also at 009:1002, :1464, :4283, :4453, :4661, :4878, :5063). A per-room count read in `S._retreatBlock` (009:1947-1966), like `_lockRetreats`, counting hovers too (as 009:958-961; the 1950 gap).
- Panic floor and last stand stay (009:688; the last stand's line: UNVERIFIED).

## Files opened
agent-brief, v2, rounds; 009 (392-524, 660-689, 900-1005, 1300-1504, 1947-1966, 2500-2573, 2770-2859, 3811-3870, 4444-4455, 5180-5344); aq (1-40, 110-219, 440-499, 700-834); 036 (160-246); 016 (50-94, 284-295); triggers 002 Allies List, 007 Party Friends; aliases 154, 157; 038 (83-87); kb replay.md, foundations.md (40-84), mnemosyne-affixes.md (40-69), classes/shield.md (1-40). Not opened: docs/kill-paths.md, kb/raw/logs, wades.db, 020, wade_db.py.
