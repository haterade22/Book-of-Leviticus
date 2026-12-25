# Walls across an exit, and the jumps over them

A wall stops a walk. A LEAP crosses it on foot and a MOUNTJUMP crosses it from the saddle. Our handler is
trigger `766_Wall` with `ataxiaBasher_wallBlocked` (`basher/013`); the explorer has its own
(`.claude/projects/mnemosyne/07-explorer.md`, "Wall-leap navigation").

| Fact | Source |
|---|---|
| A walk into a wall prints `A wall blocks your way.` The exit stays in the exit list | LOG, OURS: `raw/live/wall_mountjump_2026-12-02.txt` (wall of stone); `raw/logs/ours/2026-10-27_135412_Tabethys.log`, 14:00:03 (icewall) |
| LEAP is refused from the saddle: `You cannot do that while mounted.` | LOG, OURS: the same file, 11:06:07, 11:06:18 and 11:06:19 |
| MOUNTJUMP (short form MJ) crosses a wall of stone: `You pull back the reins on your mount and jump off to the north.` | LOG, OURS: the same file, 11:06:20 |
| MOUNTJUMP costs 1.0 s of balance, and it needs no arms and no legs | LOG, OURS: `Balance used: 1.0s.` (11:06:20); ABADMIN: `raw/abadmin/riding_mountjump_1521.txt` |
| LEAP on foot crosses an icewall: `You bunch your powerful muscles and launch yourself in a majestic leap westwards.` | LOG, OURS: `2026-10-27_135412_Tabethys.log`, 14:00:03 |
| Our own icewall (`point <Bracers of Frost> south`) prints `You raise your hands dramatically and summon an icewall to the south.` and costs **2.97 s of equilibrium** (OURS, raw wade records of 2026-12-21 to 23, 28 icewalls: 2.97 s in 17, among them all 15 of a Serpent; 2.37 s in 6, 2.17 s in 4, 1.95 s in 1; the jump behind it went 2.99 s after the wall, median). The first sample, 2.45 s, was the exception. What makes it cheaper is not known. Trigger `281_Auto_Tumble` reads the line | LOG, OURS: `raw/live/icewall_pull_death_2026-12-03.txt`, 10:24:12.582. A second sample, 2.37 s ("You raise your hands dramatically and summon an icewall to the east.", `<profile>/wades/deaths/2026-12-14_103943.txt`, 10:39:00.523; not yet in `raw/`). The cost is OURS (Aldar Diadem worn), not a base cost |
| **A second `point` at a wall that stands is refused: `There is already a wall present in that direction.` It takes no equilibrium** (the prompt behind the line still shows `e`, 3 of 3) | LOG, OURS: `raw/logs/ours/2026-10-27_135412_Tabethys.log`, 14:00:12.053; `raw/logs/ours/2026-11-10_112805_Mycen.log`, 11:34:22.704 and 11:38:48.763 |
| A jump over a wall is refused on one hurt leg, from the saddle too: `Both of your legs must be free and unhindered to do that.` A TUMBLE (`Balance used: 8.1s.`) goes out on that leg. Treat the refusal as hurt-leg evidence even when our tracker misses it; `ll1` covers both crippledleftleg and brokenleftleg | LOG, OURS: the same file, 10:24:12.582 and 10:24:14.791; `raw/live/2026-12-10_airborne_leap_death.txt:546`; prompt keys: `src_new/scripts/levi_ataxia/levi/ataxia/008_Affliction_Colouring.lua:91`, `:96`; ABADMIN `raw/abadmin/survival_tumbling_1393.txt:19`: `Requires legs: 0` |
| **A TUMBLE crosses an icewall.** 13:18:36.751 the room shows `An icewall is here, blocking passage to the southwest.`; 13:18:43.376 `You begin to tumble agilely to the southwest.`; 13:18:43.385 `You tumble out of the room.`, and the room behind shows `An icewall is here, blocking passage to the northeast.`: the wall still stood. One sample, with the boon Acrobat (the tumble lands at once). The only other tumble at a walled door in our logs ended in a death 1 s after it began | LOG, OURS: `<profile>/wades/deaths/2026-12-07_132043.txt` (not yet in `raw/`). ABADMIN agrees: `raw/abadmin/survival_tumbling_1393.txt:4`: "Tumble past obstructions." Players agree, with no boon: `raw/classleads/reports/252.txt:13` ("tumbling a wall will still give you enough time to shield"), `370.txt:8` |
| A river current that pushes us against an icewall prints the SAME wall line. We did not walk | LOG, OURS: `2026-10-27_135412_Tabethys.log`, 13:59:17, 13:59:26, 13:59:39 and 13:59:49 |
| **The room's item list (`Char.Items.List`, `Add`, `Remove`) holds `a large wall of ice` for each icewall in the room, with no direction.** It was in the list at 185 of 185 `An icewall is here` lines; the `Add` comes 1 to 19 ms (median 3) before the line of the raise (28 of 28), the `Remove` 1 to 12 ms (median 4) before the line of the melt (26 of 26). The SKY above a room has the room's number and lists no wall (37 of 37 takeoffs) | LOG, OURS: the 12 raw wade records of 2026-12-21 to 12-24 (11,281 lists on the ground) |

Not known: whether a wall of any kind also stops a MOUNTJUMP, and which line it prints then.

## Hamstrung: jumps are refused, a tumble and a walk go

`hamstrung` ends by time only, 10 s (`afflictions/database.md`). In the tower a Delosian guard's cut to the leg gives it.

| Verb | While hamstrung | Source |
|---|---|---|
| BACKFLIP (Bard) | Refused: `You can not do that with your legs in their current state.` 52 of 52, in three episodes (37, 11 and 4 lines). The first one after `You feel the tightness in your hamstring subside, allowing free movement once again.` went (17:37:43.368, then 17:37:44.333) | LOG, OURS: `<profile>/wades/deaths/2026-12-19_173754.txt` and `2026-12-19_173839.txt`, counted by two readers (not yet in `raw/`) |
| LEAP, MOUNTJUMP | The same line, 2 of 2. He queued `mj w` AND `leap w` each time and got ONE line, so it does not say which verb was refused, nor what happens from the saddle | LOG, ANOTHER PLAYER: `raw/logs/2026-11-01_unknown_earthlord-vs-blademaster_loss_OwkA-G99.txt:1788-1800` and `:2116-2128` |
| TUMBLE | Goes, 2 of 2: ours began at 17:36:49.892 and landed at 17:36:53.854; his began at 48:02.6 with two broken legs as well, and landed 6 s later | LOG, OURS: the first file above; ANOTHER PLAYER: the same log, `:2368-2372` and `:2435` |
| A walk | Goes: `You slowly hobble east.`, 3 of 3 | LOG, ANOTHER PLAYER: the same log, `:1266`, `:1293`, `:1767` |
| A walk, on two whole legs | The new room 1.03 s and 1.46 s after the hobble line; two more were stopped 1.00 and 1.19 s after it, `Duke Semiro stops you from moving that way.` | OURS, 4 cases of 2026-12-23 (15:28:30, 13:09:54; 13:09:41, 15:27:31), raw wade records (outside git); one reader, UNCHECKED |

**ABADMIN is wrong here, or incomplete.** It says `Requires legs: 0` for the backflip (`raw/abadmin/swashbuckling_backflip_1616.txt`),
the leap and the mountjump. The captured refusal wins (`CONFLICTS.md` #120). Our code: `mnemosyne/009` `S._hamstrung`, trigger `mnemosyne/160`.

## On a hurt leg: a walk is out in one second, a tumble in four

OURS, the 13 raw wade records of 2026-12-21 to 12-24 (outside git) and the decision logs of December; one reader, UNCHECKED. "Hurt" is one broken or damaged leg.

| Verb | On one hurt leg | Count |
|---|---|---|
| A walk, standing, on foot | `You slowly hobble <dir>.` is the START of the step; the new room comes 0.80 to 1.41 s later, about 1.0 s in the middle. No `Balance used:` line | 11 of 11 arrived |
| A walk, on the ground | Refused, for the stand is: `Both of your legs must be free and unhindered to do that.`, then `You must be standing first.` | 2 of 2 |
| A walk, both legs out | Refused | `mechanics/balance-and-queueing.md` |
| A walk, from the saddle | Not on record | 0 |
| A tumble | 3.9 to 4.1 s in the room, then 5.5 to 8.1 s of balance. With the boon Acrobat it is out at once | 21 timed |
| LEAP, MOUNTJUMP | Refused (the table at the top) | |

- **A denizen can stop a walk** (`<name> stops you from moving that way.`); it was never seen to stop a jump or a tumble (27 refusals, all of walks).
- **What the tumble cost us.** Without a boon that sheds, and off ice, December has 76 slow tumbles with a denizen in the room; in 40 of them we stood on one good leg. 17 of those
  were the escape's own order (8 wades): 71 s in the room together, 4 of the 15 with a known health lost 15 points or more, and one was a death (2026-12-07 16:44:24, ripple 26,
  68% to 20% in the tumble).
- **A tumble without Roll Hide sheds nobody**, so a walk gives nothing away.

What LEVI does since v4.7.860: `mnemosyne/009` `S._hurtWalks` (`.claude/projects/mnemosyne/07-explorer.md`, "On one hurt leg the way out is a walk").

## Does our icewall hold them?

Not without Maklak's Promise [checked: rederive]. OURS, the 12 raw wade records of 2026-12-21 to 12-24, exits on foot with two or more denizens left in the room;
two readers, the second one blind:

| Way out | Denizens left behind | Came along, second reader | First reader |
|---|---|---|---|
| Over our icewall, just raised, without the boon | 57 (first reader 61) | 23 (40%) | 24 (39%) |
| Plain step or jump, ripple 15 or more | 515 (602) | 94 (18%) | 119 (20%) |
| The same, ripple 35 or more | 230 | 62 (27%) | not counted |

- **The price:** 3.0 s from the raise to the exit (median), 108,185 health in 20 exits.
- **It does not spread them either:** where two or more came through a wall, they came within 0.1 s of each other (8 of 8).
- **With the boon it held:** four walled leaps after the claim of 2026-12-23 14:01:19, and nobody came (first reader only).
- **What the table does not prove:** that the wall draws them. The walls stand in the deeper and harder rooms (median ripple 41 against 30), and we stay longer next door. By kind
  of denizen, 12 of 38 came where 12.4 were expected (first reader only, UNCHECKED): no difference.
- Another count of the same records looks at the health: `.claude/projects/mnemosyne/10-wade-log.md`, "What holds an ordered way out".

What LEVI does: the wall for each crowd indoors, as the maintainer chose on 2026-12-22. `mnem swarm icewall maklak` raises a new one only with the boon, or before two greater elementals.

## Open

**Open (2026-12-14).** Our code used to take a tumble for stopped by our own icewall. It uses the tumble through a wall only on
ice so far (`009 S._icyHere`). With a hurt leg it still refuses a walled door (`S._backDir`, `S._panicDir`, `S._clearedDoor`,
`resendLegEscape`), although the leap is refused there and the tumble would go. Next: one ordinary tumble (no Acrobat) at a walled
door, then the same change for a hurt leg.
