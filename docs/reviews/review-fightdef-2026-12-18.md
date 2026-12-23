# Review of 51f566571 (branch fight-defence), 2026-12-18

Tier 1 review (shared curing core: the `curing prioaff` slot in `algedonic_defense_1.0/001`, plus the Serpent round).
Scope: `git show 51f566571 -- src_new tools .claude`. One outside model made the blind first pass (Codex `gpt-6-astra`,
`high`, read-only, on a copied packet: the diff, the touched files whole, 003_Kill_Alarms, 002_Damnation_Defence,
004_Aff_gains_losses and the two test files). Claude read every claim at its line and ran the probes below.

**Verdict: FIX FIRST** (two MEDIUM, both small). No CRITICAL or HIGH, so no RCA row.

## How it was checked

- The two test files on an exact copy of `src_new/` + `tools/` (`<a review copy>`, deleted after):
  `test_kill_alarms.lua` `Passed: 110  Failed: 0  Total: 110`; `test_serpent_spar_fixes.lua` `Passed: 265  Failed: 0  Total: 265`.
- Break-backs on the copy (each restored after):
  - AntiPsion without `psionHaemophilia()`: `Passed: 107  Failed: 3` (the three haemophilia tests fail).
  - AntiAlchemist without `Algedonic.alchemistTempers()`: `Passed: 104  Failed: 6`.
  - `_groups.yaml` without the `ginger` row: `Passed: 107  Failed: 3` (incl. "it waits behind paralysis").
  - Serpent without `if serpent.paraHold(groupPress) then return end`: `Passed: 260  Failed: 5`.
  - Serpent replay with `serp_ekanelia_offense(false)` instead of `(h.group)`: `Passed: 265  Failed: 0` (no test fails: L2).
- Probe tests (a copy of the kill-alarm fixtures with three extra cases, run on the copy, not committed): RV1, RV2, RV3 below.

## Findings

| # | Sev | Where | Finding | Status |
|---|---|---|---|---|
| M1 | MEDIUM | `001_Anti_Priorities.lua:949-957` | The temper order loses its marker on every antimony eat, so it is not taken back when we stop facing the Alchemist | CONFIRMED (probe RV1) |
| M2 | MEDIUM | `001_Anti_Priorities.lua:959`, `:1482` | The two new orders are standing fallbacks: on the next affliction event they take the slot from every non-class order, not only a free slot | CONFIRMED (probe RV3; code) |
| L1 | LOW | `002_Serpent_Offense.lua:3933` | A held solo press with a partial target name is dropped as "the target is not in the room" | CONFIRMED (code) |
| L2 | LOW | `test_serpent_spar_fixes.lua:1535` | "a group press is replayed as a group press" never replays | CONFIRMED (mutation) |
| L3 | LOW | `001_Anti_Priorities.lua:145`, `:959` | A refused `prioaff tempered...` leaves a local slot owner with no expiry | PLAUSIBLE (mock RV2; game answer is live check 644) |
| L4 | LOW | `002_Serpent_Offense.lua:3942` | Off balance at the cure: the held round is dropped (logged "balance is down"), yet `onParalysisCured` returns true | CONFIRMED (code); not a regression |
| L5 | LOW | `002_Serpent_Offense.lua:4635` | Remove(paralysis) and Add(paralysis) in one packet: the round goes in between and is refused | PLAUSIBLE; one refused command, as a plain press before this change |
| L6 | LOW | `.claude/projects/curing/README.md` heading "the tempers take a free slot" | The text says "free slot"; the code takes any slot that does not hold a temper (M2) | CONFIRMED (doc vs code) |

### M1: the temper marker is cleared on the eat and never set again

`001_Anti_Priorities.lua:949-951`:
`if not best then` / `ataxiaTemp.alchemistTemperOrder = nil -- no temper left: the next one is a new order, with its line`
and `:955-957`: `if slot and slot:find("^tempered") and (tonumber(a[slot]) or 0) > 0 then` / `ataxiaTemp.prioSlot.yields = true` / `return false`.

An eat sends Remove(`temperedphlegmatic (4)`) then Add(`temperedphlegmatic (2)`). On the Remove, `lostAff` zeroes the
stack (`004_Aff_gains_losses.lua`, `if ataxia.afflictions[base] == count then ataxia.afflictions[base] = 0 end`), and
`Prioritize` runs: no temper is above 0, so the marker is cleared. On the Add, the slot still names a temper, so the
early return keeps it and does not set the marker again. The release in `Prioritize` (`:486`,
`if facing ~= "Alchemist" and ataxiaTemp and ataxiaTemp.alchemistTemperOrder then`) then never runs.
Probe RV1 (fresh Alchemist, gain `(4)`, lose `(4)`, gain `(2)`, then face a Magi and gain clumsiness):
`RV1 marker after level change: nil`, `RV1 none sent: 0 slot: temperedphlegmatic`.
Effect: after the first eat, a switch to another opponent leaves the server curing tempers first until they are gone.
The existing test "a level change or another temper sends no second order" runs this exact sequence but never changes class.
Fix: set `ataxiaTemp.alchemistTemperOrder = true` in the early-return branch too (the slot is ours and a temper), or do not
clear the marker while `ataxia_prioSlot()` is still a temper; add the class change to that test.

### M2: the new orders take the slot from cross-cutting orders on the next event

`:959` `local sent = Algedonic.prioWhile(best, true, true)` and `:1482` `Algedonic.prioWhile("haemophilia", true, true)`.
`prioWhile` only checks whether the slot already holds the same affliction (`:270`). These orders stand while a temper
(Alchemist) or haemophilia (Psion; UNCHECKED: 42% and 65% of two fights, from the fight page kb/combat/fights/2026-12-17_leviticus_serpent-vs-psion-veera_three-losses.md) is held, and
`Prioritize` runs on every gain and loss (`004_Aff_gains_losses.lua:520`, `:610`). So any order of another system is
replaced on the next affliction event:

- confusion with disrupted, PvP bare send (`curing/004_Confusion_Disrupted.lua:63`): the game's `Now prioritising the confusion`
  row makes it the slot (ours = nil); the next gain sends the haemophilia again. Probe RV3:
  `RV3 slot after the confusion row: confusion`, `RV3 slot after the next gain: haemophilia prios: haemophilia,haemophilia`.
  That order exists because "no equilibrium comes back" while both are held.
- recklessness (`004_Aff_gains_losses.lua:97`), only with the basher on (`:80`), so rare against these two classes.
  Codex rated this case HIGH; downgraded, because `ataxia_prioRecklessness` returns at once with the basher off.
- `Algedonic.loyalFirst` (`:506`, "takes only a slot that nobody holds") and the deferred orders (`:216`, `held`) can no
  longer get the slot while the order stands; the limb pre-orders (`self_limb_tracking/004_Defensive_Reactions.lua:55`) yield
  to a held affliction by design, so they are lost for the whole time a temper or haemophilia is held.

Before this change AntiAlchemist sent nothing in its last branch, and AntiPsion nothing when only haemophilia was held.
The older Psion asthma order has the same shape, but it stands only with asthma and unweaving spirit.
Suggested rule: take the slot only when it is free, holds paralysis that is now cured, or holds one of this handler's
own orders (as `loyalFirst` does); or at least leave a `confusion` slot while `disrupted` is held. Then the "free slot"
text (L6) becomes true.

### L1: partial target

Solo press: `paraHold` (`:3957`) runs before `completeTargetName()` (`:4001`), and the replay requires an exact
listed name: `elseif not table.contains(ataxia.playersHere or {}, target) then`. With `t aga` and Agathon in the room, a
normal press completes the name; a held press is dropped. The case-ignoring `listedHere` (`016_Targeting_Functions.lua:357`)
or `completeTargetName()` before the check would close it.

### L2: the group replay is untested

`test_serpent_spar_fixes.lua`: `expect(serpent.state.paraHeld.group).toBeTrue()` only reads the record. With the replay
changed to `serp_ekanelia_offense(false)` the file still passes. A test that cures and checks `serpent.state.groupPress`
(or the retarget) is missing.

### L3: a refused temper order

`prioSend` (`:145`) records the slot before the answer, and `pendingUntil` does not expire it. Probe RV2: 5 s after the send
with no game row, `ataxia_prioSlot()` is still `temperedphlegmatic`, so `alchemistTempers` returns early and the release
on a class change would send `curing prioaff none` for an order the server never held. The temper names are in the game's
AFFLICTION SHOW records (`kb/afflictions/afflictions.json`), so a refusal is not expected; live check 644 captures the answer.
This is a property of the slot manager, not new here.

### Checked and found sound

- Paralysis is read from GMCP only: `ataxia.afflictions.paralysis` is set by `gotAff`/`afflictionList` and nowhere else
  (no other writer in `src_new/scripts` or `src_new/triggers`; `003_Paralysis.lua:40` writes `incoming_paralysis`, a separate key).
- The cure event: `lostAff` nils `paralysis` before `raiseEvent("aff cured", cured)`, so the replay passes `paraHold`;
  another affliction's cure does not fire it (handler tests `aff == "paralysis"`; test "another cure" passes).
- Double send: the replayed round sets `attackInFlight`, and a key press after it is held by the in-flight guard
  (`ATTACK_NO_SPEND`). A press during paralysis only refreshes `paraHeld`.
- Target change clears `paraHeld` (`:4616`); the age bound (`PARA_HOLD_SECS = 6`, MODEL) drops a stale record also when a
  cure came by a full List push with no Remove.
- Room change: while paralysed we cannot walk, so the A-B-A case (Codex 5) needs two moves by others inside 6 s. Negligible.
- Queue: the replay goes through the same `serp_ekanelia_offense` path as a key press; no new `queue` command.
- Decision log: `paraHold` writes its hold after the `wOpen()` of the press; a dropped replay opens its own record.
- No curingset write: the diff adds no `send` and no priority write; every order goes through `prioSend` (`curing prioaff`).
- `ginger` row: the readers of `Algedonic.whatcures` are `SyncStackKeys` (adds `mystack.ginger`), `Stack_My_Affs`
  (counts tempers under ginger) and `prioEaten`; nothing reads `stackOf("ginger")` and the only loop over `mystack` zeroes it
  (`004_Aff_gains_losses.lua:251`). So the row changes only the paralysis yield. The YAML fold keeps the Lua valid (the
  tests load it).
- Handler re-registration on reload: the old ids are killed first (`002_Serpent_Offense.lua:4586-4590`); one handler (test passes).

## Not covered

The live game (prioaff of a temper, the order of Remove and Add in one eat, the refusal line for a paralysed DSTAB), the
full `tools/ci_local.py` run, the simulator numbers quoted in the comments (UNCHECKED there), the doc and kb changes of the
commit beyond the one heading in L6.
