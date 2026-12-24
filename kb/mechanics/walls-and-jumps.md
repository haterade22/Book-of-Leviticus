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
| A jump over a wall is refused on one hurt leg, from the saddle too: `Both of your legs must be free and unhindered to do that.` A TUMBLE (`Balance used: 8.1s.`) goes out on that leg. Treat the refusal as hurt-leg evidence even when our tracker misses it; `ll1` covers both crippledleftleg and brokenleftleg | LOG, OURS: the same file, 10:24:12.582 and 10:24:14.791; `raw/live/2026-12-10_airborne_leap_death.txt:546`; prompt keys: `src_new/scripts/levi_ataxia/levi/ataxia/008_Affliction_Colouring.lua:91`, `:96`; ABADMIN `raw/abadmin/survival_tumbling_1393.txt:19`: `Requires legs: 0` |
| **A TUMBLE crosses an icewall.** 13:18:36.751 the room shows `An icewall is here, blocking passage to the southwest.`; 13:18:43.376 `You begin to tumble agilely to the southwest.`; 13:18:43.385 `You tumble out of the room.`, and the room behind shows `An icewall is here, blocking passage to the northeast.`: the wall still stood. One sample, with the boon Acrobat (the tumble lands at once). The only other tumble at a walled door in our logs ended in a death 1 s after it began | LOG, OURS: `<profile>/wades/deaths/2026-12-07_132043.txt` (not yet in `raw/`). ABADMIN agrees: `raw/abadmin/survival_tumbling_1393.txt:4`: "Tumble past obstructions." Players agree, with no boon: `raw/classleads/reports/252.txt:13` ("tumbling a wall will still give you enough time to shield"), `370.txt:8` |
| A river current that pushes us against an icewall prints the SAME wall line. We did not walk | LOG, OURS: `2026-10-27_135412_Tabethys.log`, 13:59:17, 13:59:26, 13:59:39 and 13:59:49 |

Not known: whether a wall of any kind also stops a MOUNTJUMP, and which line it prints then.

## Hamstrung: jumps are refused, a tumble and a walk go

`hamstrung` ends by time only, 10 s (`afflictions/database.md`). In the tower a Delosian guard's cut to the leg gives it.

| Verb | While hamstrung | Source |
|---|---|---|
| BACKFLIP (Bard) | Refused: `You can not do that with your legs in their current state.` 52 of 52, in three episodes (37, 11 and 4 lines). The first one after `You feel the tightness in your hamstring subside, allowing free movement once again.` went (17:37:43.368, then 17:37:44.333) | LOG, OURS: `<profile>/wades/deaths/2026-12-19_173754.txt` and `2026-12-19_173839.txt`, counted by two readers (not yet in `raw/`) |
| LEAP, MOUNTJUMP | The same line, 2 of 2. He queued `mj w` AND `leap w` each time and got ONE line, so it does not say which verb was refused, nor what happens from the saddle | LOG, ANOTHER PLAYER: `raw/logs/2026-11-01_unknown_earthlord-vs-blademaster_loss_OwkA-G99.txt:1788-1800` and `:2116-2128` |
| TUMBLE | Goes, 2 of 2: ours began at 17:36:49.892 and landed at 17:36:53.854; his began at 48:02.6 with two broken legs as well, and landed 6 s later | LOG, OURS: the first file above; ANOTHER PLAYER: the same log, `:2368-2372` and `:2435` |
| A walk | Goes: `You slowly hobble east.`, 3 of 3 | LOG, ANOTHER PLAYER: the same log, `:1266`, `:1293`, `:1767` |

**ABADMIN is wrong here, or incomplete.** It says `Requires legs: 0` for the backflip (`raw/abadmin/swashbuckling_backflip_1616.txt`),
the leap and the mountjump. The captured refusal wins (`CONFLICTS.md` #120). Our code: `mnemosyne/009` `S._hamstrung`, trigger `mnemosyne/160`.

## Open

**Open (2026-12-14).** Our code used to take a tumble for stopped by our own icewall. It uses the tumble through a wall only on
ice so far (`009 S._icyHere`). With a hurt leg it still refuses a walled door (`S._backDir`, `S._panicDir`, `S._clearedDoor`,
`resendLegEscape`), although the leap is refused there and the tumble would go. Next: one ordinary tumble (no Acrobat) at a walled
door, then the same change for a hurt leg.
