# Plan 1 (v0): survival first, one danger model for deep wades and solo PvP

Author: achaea-22, 2026-12-07. Paths are under `src_new/scripts/levi_ataxia/levi/` unless given in full.

## Goal
The maintainer, 2026-12-07: deeper wades are fought more defensively, because time is cheap by about wade 30,
but never so defensively that a mob heals back to full. In PvP, defence wins over offence, except in a
group fight. One model serves both. Keep pressure or retreat fully: never half-fight.

## The danger model
One new script, `ataxia/misc_scripts/0NN_Survival_First.lua`, module table `ataxiaSurvival`. All maths
is in pure functions with a context table, so tests call them without the game.

- `ataxiaSurvival.depth(ripple, cfg)` -> 0..1. 0 below `cfg.from` (default 20), linear to 1 at
  `cfg.full` (default 30), 1 above. Why 20 to 30: Magi taken damage per s rises 235 -> 259 -> 333 over
  the bands 11-20, 21-30, 31+, and 9 of our 11 recorded wade deaths are at ripple 21+. Bard hawkstep's
  25 (user's "difficulty steps up") is the middle of the ramp.
- `ataxiaSurvival.healCap(ctx)` -> 0..1. The largest factor the mob's healing allows. Inputs: our
  damage per visit to this mob (wade log, OURS), the mob's measured regen per s (see below), the time
  a defensive cycle keeps us away (measured per room: leave -> back). Rule: if regen x away >
  (1 - margin) x damage per visit, the cap is 0 for that mob (margin default 0.5: a cycle must keep at
  least half of what we did). With no regen data for the mob kind, the cap is 1 below wade 30 and
  0.5 above (conservative until measured).
- Healing affix or a self-healer mob in the room (Sanguine Restoration, "tending his wounds",
  hellhound self-heal): cap x 0.5.
- `ataxiaSurvival.level(ctx)` = min(depth, healCap). PvP: `ataxiaSurvival.pvpDanger(ctx)` -> 0..1 from
  hp% (weight 0.4 below 60%), lock stage (`ataxia_lockStage()` / 4, weight 0.3), our lock escapes
  left (`ataxia_lockEscapes()`, 0 left = +0.2), a limb one hit from breaking (+0.1), non-ally
  attackers (`ataxiaDanger.attackers(3)` >= 2 = +0.2). Clamp 0..1.
- One verdict: `ataxiaSurvival.verdict(ctx)` -> "press" | "defend" | "leave", with a reason string,
  written as a decision-log row (`ataxiaWhy`).

## Wade behaviour
The level shifts existing knobs. It adds no new tactic. Each shift is linear in the level:
- `escapeAt` 35 -> 45 at level 1; `returnAt` 85 -> 95; `hitRunHit` 4000 -> 2500; `hitRunFrom` ->
  the current ripple when level > 0.5; the basher's `dangerTTL` 6 -> 8 s.
- Read through one accessor, `S._knob(name)` in 009, which returns the base value shifted by
  `ataxiaSurvival.level`. Every reader of those five settings goes through it (grep and count them).
- "leave": the mob outheals us at cap 0 and level 0 is not survivable here. The explorer marks the
  room "skip for now" (the existing greater-elemental skip path in 008), never strands.

## PvP behaviour
- Solo only. `ataxiaDanger.groupFight()` true = old behaviour, no change.
- Above `cfg.pvpLine` (default 0.6), the send wrapper (`ataxia/misc_scripts/031_Traits.lua:261-285`)
  holds attack lines while a defensive action is DUE: the lock-breaker, a shield or reflection
  (`combatQueue` cheese), the tree, restoration before a double leg break, a Serpent evade. The
  defensive command is sent alone after `cq all`, the hold lasts until its confirmation line or 3 s,
  with a reason echo. No defensive action due = attack as before (never stand idle).

## The heal cap and how we measure mob regen
No rate exists (kb/, code, wades.db). Build step 1 records, per mob, target hp% when we leave its
room and when we return, with the seconds between. Rows go to the wade recorder and to
`.wades/wades.db` (shape owned by AC3, achaea-37). `tools/wade_stats.py` derives regen % per s per mob
kind and per ripple band. Sanguine Restoration's pool heal is recorded as its own row.

## Settings and migration
`ataxia.settings.survival = { on = false, from = 20, full = 30, margin = 0.5, pvp = false,
pvpLine = 0.6 }`. Default OFF, so no migration. Command `levi survival [on|off|pvp on|off|show]`.
`show` prints the current level, cap, verdict and reason.

## Tests (first)
- `test_survival_first.lua`: depth ramp at 19, 20, 25, 30, 45; cap 0 when regen x away beats half
  the damage; cap x 0.5 with Sanguine; default cap with no data; pvpDanger terms; group fight =
  "press"; setting off = every knob unchanged (byte-equal to today).
- 009 knob reader: each of the five knobs, through `S._knob`, at level 0 equals the old value.
- Send wrapper: an attack line is held while a lock-break is due and danger > line; released on the
  confirmation line; released after 3 s with a reason.
Each fix is broken back: revert it, see the test fail.

## Measure plan
Before: wades.db bands as they are (Magi taken/s, min hp %, deaths per band; s per kill), and the
three PvP death logs. After (setting on, 10+ wades per class the maintainer plays): the same bands, plus
deaths per band, plus s per kill (the cost side). Success = fewer deaths at 21+ with s per kill up
less than 25%. PvP: replay the 3 death logs through `tools/kb_replay.py` with the hold on.

## Build steps
1. Regen measurement rows (Sonnet). 2. Pure model + tests (Opus). 3. 009 knob accessor (Sonnet).
4. PvP hold in the send wrapper (Opus). 5. Docs, CHANGELOG, `ci_local.py`, deep-review (Sonnet).

## Edge cases
- Health hidden (Bravado, recklessness): hp% reads 100; use the existing hidden-health estimate.
- A mob that follows (Prey affix): a retreat buys nothing; the level must not add retreats there.
- Lava rooms: leaving costs an entry hit again; "leave" never picks a lava path.
- A boss room: no skip; the verdict is press or defend only.
- PvP target leaves the room: the hold ends at once.
- Setting toggled mid-fight: knobs read the new value next round; no stale hold.

## Open questions
- Does a mob's regen depend on ripple level? The rows answer it.
- Should the PvP line differ per class (a tank class vs a glass class)?
