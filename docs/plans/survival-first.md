# Plan: survival first (deep wades and solo PvP)

Status: ARCHIVED 2026-12-18 (the session that owned it is gone; nothing of it was built under this plan). Use it as a source for the open defence work, not as a build order. It was final at v3 on 2026-12-07.

Owner: achaea-22 (claim `survival-first`). Ask: the maintainer, 2026-12-07 (wades: more defensive as the wade
deepens, never so defensive that a mob heals to full; PvP: defence over offence, except in group combat).

The decision is `survival-first/debate/v3.md`. The debate (Claude seats only, the PM's brief) is in
`survival-first/debate/`: `plan-1.md` (v0), the blind `plan-2.md`, `v1.md` to `v3.md`, `rounds.md` (every
ruling with its reason), `r1/seat.md` and `r2/seat.md`.

| Round | Version | KB | Live B | Live G | W | D | BG | Outside |
|---|---|---|---|---|---|---|---|---|
| r0 | v1 | 8.9 | 11 | 1 | 1 | 2 | 12 | 0 |
| r1 | v2 | 7.6 | 14 | 1 | 2 | 1 | 15 | 0 |
| r2 | v3 | 6.4 | 9 | 3 | 1 | 0 | 12 | 0 |

## What the debate changed (and what it refused)
- Refused: a ramp from ripple 10 (kept 20 to 30); defaults on in the first release (off until the maintainer's look
  and the A/B data).
- Plan 1's PvP danger score and "leave the room" verdict were dropped: the replay gate forbids a general
  evaluator (`kb/mechanics/replay.md:25`), and leaving fails the maintainer's hard limit.
- Plan 1's group test (`ataxiaDanger.groupFight()`) counted enemies, so two enemies on us solo got no
  defence. The group test is a current party member in the room.
- The heal cap is one entry comparator (`S._entryStall`), shared with the escape bound.

## Build order
1. The alias bash round (claim `alias-bash-round`) ships first, so both A/B arms have the same round.
2. The escape bound (v3, "The heal cap and the escape bound"): own change, own branch.
3. v3 build steps 1 to 6 on branch `survival-first`; nothing ships before the maintainer's look.

## Open for the maintainer
- Solo PvP full retreat: `guard.pvpLeave` default `warn`; his answer changes one value.

## Done
- 2026-12-07: debate frozen at v3.
