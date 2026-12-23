# Survival first: plan 2 (blind architect, round 0)

Paths are under `src_new/scripts/levi_ataxia/levi/ataxia/` unless full. Every `file:line` was read in this run.

## Goal

One module, `ataxiaGuard` (new `misc_scripts/048_Guard.lua`), answers three questions for every arena:
how much defence bias now (`G.bias()`, 0..1), where each line sits at that bias (`G.line(name)`), and how
dangerous this moment is (`G.danger()`, 0..1 with its dominant part). Wades read the lines; PvP reads the
danger. Each moment is PRESS (full offence) or GUARD (a full defensive action, offence held); never both.
With the setting off, `B = 0` and every line is byte-identical to today.

## The danger model

**Bias B (unitless, 0..1).**
- Wade: `B = ramp(r) * healScale * cap`, `ramp(r) = clamp((r - from) / (full - from), 0, 1)`, `from = 10`,
  `full = 30` (r = `M.run.ripple`). From 10 because our first deaths are in band 11-20 (0/2/3/6 by band);
  30 is the maintainer's "by like wade level 30". `healScale = 0.5` while Sanguine Restoration is up
  (`M.hasAffix`, as `basher/001:3880`), while a known healer denizen is here (`ataxiaBasher.healerDenizens`), or
  within 30 s of a pool-heal line in this room; else 1. `cap` is the heal cap (below). Outside the tower: 0.
- PvP: `B = 1` when solo, `0` in group combat (guard off = today). Group combat = a friend
  (`ataxiaTemp.friends`, `016_Targeting_Functions.lua:59`, noted in the last 30 min) is in `gmcp.Room.Players`,
  or the press is `sr`/`srr` (the group keys). Two enemies on us with no friend here is NOT group: we guard.

**Lines.** Two profiles; `line(B) = press + B * lift`. Press = today's saved values (a player's own
`escapeAt` stays theirs). Lift defaults (new, not saved): `escapeAt +15` (35 -> 50), `panicAt +10` (35 -> 45),
`returnAt +10` (85 -> 95, never above `recoverAt`), `threshold -1` (3 -> 2, never below 2),
`hitRunHit -1000` (4000 -> 3000). Hidden health keeps `max(line, 50)` (`009:513-519`); `boomPct()` is still added.

**Danger D (0..1) = max of parts; the largest names the reason.**
| Part | Formula | Read from |
|---|---|---|
| hp | `clamp((line("returnAt") - hpp) / (line("returnAt") - line("escapeAt")))`: 0 at the return line, 1 at the escape line | `ataxiaBasher_safeHpp()` (numb debt out); hidden health: the estimate, as `S.escapeLine` |
| hit | `n = hp / big`; `clamp((4 - n) / 3)`: 1 blow left = 1, 4+ = 0 | `ataxiaBasher_biggestHitHere(10)` (`basher/001:2059`), `ataxiaBasher_safeHp()` |
| rate | `ttd = hp / incoming`; `clamp((12 - ttd) / 6)`: 1 at `dangerTTL` 6 s | `ataxiaBasher_incomingRate()` (`basher/001:716-723`) |
| lock (PvP) | stage 0..4 -> 0, .3, .6, .85, 1 | `ataxia_lockStage()` (`can(x)/003:311`) |
| limb (PvP) | fewest hits to break legs/head/torso: 1 -> .8, 2 -> .5, else 0 | `ataxia_selfHitsToBreak` (`self_limb_tracking/002:134`) |

PvP GUARD enters at `D >= 0.6`, leaves at `D <= 0.3` (hysteresis, so no flicker). In wades D is logged on
every decision record (`ataxiaWhy`) and on the wade log, so we can see it next to what the ladders did.
UNVERIFIED: that `attackHits` and the incoming-rate samples fill outside the basher; build step 1 checks,
and a part with no data counts 0 and says "no data".

Run-time cost: one `G.danger()` per prompt in PvP (about 12 table reads); `G.line` O(1); the send filter
one pattern match per send, only while a hold is up.

## Wade behaviour

No new actor: the existing ladders (escape, panic, last stand, hit and run, pull, Magi kite) already
retreat FULLY; B moves the lines they read:
- `S.escapeLine()` and `S.panicLine()` (`009:513-520`) add `B * lift`. Their callers (`009:1091`, `3055`,
  `3100`, `4705-4727`, `basher/001:998` last stand) follow at once.
- `S.threshold()` (`009:410`) subtracts `floor(B * 1 + 0.5)` before the Bravado clamp.
- New `S.returnLine()`: `returnAt` is read raw at 13 sites in 009 (e.g. `1870`, `2794`, `4143`) and at
  `basher/001:1834`. All go through the new owner (Trap: fix every consumer).
- `S._hitRunApplies()` bar (`009:1073`): `hitRunHit - B * 1000`. `hitRunFrom` (30) stays.
Unchanged: the last stand's release 70%, `LAST_STAND_MAX`, the one-retreat latch, Prey, Bard hawkstep (25).
PRESS or GUARD stays the ladders' own: above the escape line we attack fully, below it we leave fully.

## PvP behaviour

**Seam 1, the decision:** `ataxia_pvpPress(key)` (`ataxia/003:37`) runs at the top of all six PvP aliases
(`aliases/.../152-157`). It calls `G.pvpTick(key)`, which is also called from the prompt while a hold is up.
**Seam 2, the hold:** `ataxia_guardFilter(out)` in the send wrapper (`misc_scripts/031:261-285`) right after
`ataxia_proneShieldFilter`, on that model (`ataxia/003:818`). While `ataxiaTemp.guard.holdUntil > now` it
drops a `queue addclear*`/`cq all` line unless its body is a guard action (touch shield, cast reflection at me,
epitomise, stand) or a move; each drop goes to `whyHook("onDropped", "guard hold", <D and reason>)`. Every
offence, key or prompt driven (blademaster retryTick), passes there, so no dispatcher changes.

**The action picker, in order; the first that can act wins:**
1. A lock-breaker is due (`ataxia_needLockBreak()`): send nothing, hold (its equilibrium is the defence).
2. `hit >= .67` or `hp >= .8`: SHIELD (Magi: `cast reflection at me`; tattoos dead: skip). Not when our shield
   is up already (then the hold IS the action), not after 2 shields razed in 10 s, not against a class whose
   kill bypasses shields (Priest, CONFLICTS #84). 3.40 s of our equilibrium (OURS, CONFLICTS #79).
3. 2+ attackers (`ataxiaDanger.attackers(6)`, `036:84`): EPITOMISE through `D.askEpitomise` (it owns the cooldown).
4. Class defences that already exist (Serpent auto-evade, `Algedonic.Anti<Class>`) own their sends as today.
5. Nothing can act: NO hold. Echo "guard: no defensive action ready, full press" (never half-fight).
The hold ends at `D <= 0.3`, at 8 s with no new guard action, on group combat, target dead or gone, room
change, basher on, death, or setting off; each end says why (Trap: guarded start needs a guarded stop).
A reload loses `ataxiaTemp.guard`: no hold, which is press, the safe default.

## The heal cap and how we measure mob regen

**Reactive cap (needs no data, ships first).** The swarm already snapshots the target at each step out
(`S.entrySnap[cur] = {n, id, hp, g}`, `009:1494-1496`) and refunds on any chip (`S._pullProgress`, `009:1320`).
Add `at = now()` and `name` to the snap. On re-entry, the first `S._targetHp()` of the same id gives one
sample: `regen = (hpBack - hpLeave) / (tBack - tLeave)` %/s. If the target ended two cycles in a row no lower
than it was two leaves ago (net gain below 5 points), the room's `cap = 0`: B falls to 0, the lines go back
to the press profile, and we say so ("guard off here: <name> healed 30% in 24 s; we gained 2%"). It lasts until
that target dies or we change room.

**Predictive cap (after data).** Per cycle we need `a * t_in >= (1 + m) * h * t_out`, `m = 0.5`, where `a` is
our chip rate while in (%/s, from leave hp minus entry hp over `t_in`), `h` the denizen's regen (%/s, median of
5+ samples for its name, else its band median), `t_out(B) = t0 + B * dt` with `t0`, `dt` measured per band from
the same log. So `cap = clamp((a * t_in / ((1 + m) * h) - t0) / dt, 0, 1)`. With fewer than 5 samples: 1.

**Recording.** New `ataxiaWades.note(e, row)` export in `mnemosyne/020_Wade_Log.lua` (wraps `write`, `020:211`):
event `regen` `{n, name, id, hl, hb, away, tin, a, sang, pool}` and event `guard` `{n, B, ramp, healScale, cap}`
once per ripple. Trigger on the CONFIRMED pool line "is shrouded by a crimson nimbus as the bloody pool roils"
(`kb/mechanics/mnemosyne-affixes.md:48-58`) writes `poolheal` with the next hp%. The `wades.db` importer and
`tools/wade_report.py` belong to the other session: we hand them the row shapes.

## Settings and migration

`ataxia.settings.guard = { wade, pvp, from, full, margin, healScale, lift = {...} }`, read through `G.cfg(k)`:
a nil key returns the code's default and is NOT written into the saved table. So no one-shot migration is needed,
and a later default change reaches every profile. Defaults: `wade = true`, `pvp = true` (both are the maintainer's
ask; the switch is the undo). Commands: `levi guard` (B and its parts, each line press -> now, last D and
reason, room cap), `levi guard wade|pvp on|off`, `levi guard ramp <from> <full>`, `levi guard ab on|off`
(on/off per wade, for the measure); each gets its tutorial lesson.

## Tests (written first, each broken back)

1. `test_guard_bias.lua`: r = 5, 10, 20, 30, 55 -> 0, 0, .5, 1, 1; Sanguine halves; out of tower 0; off 0.
2. `test_guard_off_identity.lua`: guard off, for saved configs (defaults; escapeAt 40; threshold 4), each of
   escapeLine, panicLine, threshold, returnLine, hit-run bar equals today's value. The no-change gate.
3. `test_guard_lines_scaled.lua`: r = 30 -> 50/45/95/2/3000; returnLine <= recoverAt; hidden health
   `max(.., 50)`; Bravado clamp still 2; boom reserve still added.
4. `test_guard_returnline_consumers.lua`: no raw `returnAt` read left outside `S.returnLine` in 009 and basher/001.
5. `test_guard_regen_cap.lua`: leave at 40% t=0, back at 60% t=20 -> 1.0%/s sample written; two stalled cycles
   -> cap 0 with its reason; a kill or a new room resets; different id -> no sample.
6. `test_guard_danger.lua`: each part at its 0 and 1 points; max picks the dominant part and its reason; no data = 0.
7. `test_guard_pvp_hold.lua`: solo D .8 -> one shield, an `addclearfull` attack dropped with a reason, a move and
   a lock-breaker pass; D .3 -> released, the next attack goes; 8 s bound; friend in room -> no hold; nothing
   ready -> no hold and the "full press" line.
8. `test_guard_basher_isolation.lua`: basher on -> PvP guard never holds; wade lines only in the tower.
9. `test_guard_settings.lua`: nil keys not written to the saved table; the commands set and report.

## Measure plan (before/after)

Wades. Before: `wades.db` rows (read `mode=ro`) for the same class, per band. After: `levi guard ab on`
alternates per wade (the wade log `start` row carries `guard`), same class, ALL before 2026-12-18 or all after
(Season 3 changes boons). Per band 11-20/21-30/31+: deaths per 100 ripples, seconds per ripple, retreats per
ripple, dealt/taken per s, room caps fired, and `regen` samples. 4 timed wades is thin: 8+ per arm gives a
trend, not proof. **Wrong if:** deaths per 100 ripples in 21+ do not fall by 30%, OR seconds per ripple rise
more than 25%, OR room caps fire more than once per wade (we are too defensive to kill).
PvP. Before any live fight: replay our captured fights (`tools/fightlog_import.py --dry-run` data) through
`G.danger()` offline: when would GUARD have entered against each of our deaths? **Wrong if** it is not up 3+ s
before most deaths, or it holds through more than 20% of fight time in the wins. Live after: solo deaths per
fight, time to kill, hold seconds per fight, deaths with a hold up in the last 10 s.

## Build steps

1. Haiku/low: confirm who fills `attackHits` and the rate samples outside the basher; list every line reader.
2. Opus/high: tests 1-9 from this plan; each fails before the code exists.
3. Opus/high: `048_Guard.lua` (bias, lines, danger, cfg, regen cap), `S.escapeLine`/`panicLine`/`threshold`/hit-run bar.
4. Sonnet/medium: `S.returnLine()` and the consumer sweep (test 4).
5. Opus/high: PvP picker, `ataxia_guardFilter` in 031, `G.pvpTick` in `ataxia_pvpPress` and the prompt.
6. Sonnet/medium: wade log `note`, the pool-heal trigger (pattern within one row, `tools/check_wrap.py`),
   `levi guard` commands, tutorial lesson, style rows.
7. Sonnet/medium: `.claude/projects/mnemosyne/` and `.claude/projects/defense/` pages, CHANGELOG, a row spec
   for the wades.db owner.
8. Haiku/low: `ci_local.py`, then the deep review it names.

## Edge cases

- Hidden health (recklessness): the hp part reads the estimate; the escape line stays at least 50.
- Bravado (no hit record): the hit part is 0, hit and run keeps its 10 s clock; the threshold clamp still wins.
- Prey: a higher escape line meets a blocked retreat, so the last stand starts earlier; its 70% release is unchanged.
- Target swapped while we were out: no regen sample; the cap does not fire on another denizen.
- Shield stripped at once (Sentinel lemming, about 2 s; Dragon): two razes in 10 s and the shield leaves the
  picker; with nothing else, full press.
- Aeon: no guard send at all (a command costs the turn).
- Group combat starts mid-hold: release at once with the reason.
- `returnAt` lift above `recoverAt`: clamped, else a hover never lands before the return.

## Open questions

1. Group combat: is two enemies on us with no friend here "group" (no guard), or solo (guard, my choice)?
2. Ramp start 10 or later; the guard lift values (50/45/95/2/3000).
3. Flee as a PvP guard action when `D = 1` and the shield failed? Not in this plan.
4. A PvP kill window: should press win while the target is one action from our kill?
5. Raise `curing siphealth` while GUARD holds?
6. The line of a denizen that "tends its wounds" is not captured; it needs a log before a trigger.
