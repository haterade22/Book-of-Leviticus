# Root cause: the Sylvan park of the damaged limbs had no end, 2026-12-22

For the next refresh of the checklists. Found by the audit "state after a lost link" on v4.7.804, confirmed by a second reader on the real scripts
(virtual clock, the writes answered as the game does), corrected in v4.7.805. It was in released versions. No player reported it.

| Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|
| HIGH | Facing a Sylvan, the first damaged limb sets eight names (damaged and mangled arms and legs) to priority 26, which the game's own list calls ignored (`kb/raw/live/curing-priority-list_normal_2026-10-10.txt:35`). The one restore needed a cured heartseed AND a damaged leg still up. The limb cured, the Sylvan gone, our death, a new target, a login: none put them back. The names stayed ignored on that set until a switch to another class's set, and the next fights often stay on `normal` (a party, or a class without a set) | The code came from another system and its release was read as "heartseed is over", not as "the reason for the park is over". Every test of the priority code tested the doors (`ataxia_setAffPrio`, `ataxia_restorePrio`), none the caller. The record that we have of open swaps (`ataxiaPrioSets.live`) was used at a switch of sets only | `ataxia_heartseedWatch` (`swaps/004`): while one of the eight is a live swap it looks every 5 s and restores when no Sylvan is here (`Algedonic.classHere`). A restore that cannot go (no link, set not known) is tried again. It looks once at each load too, because the record survives a restart. Tests: `test_curingset_priorities.lua`, "the Sylvan park of the damaged limbs ends with the Sylvan" (six cases: he left, he is here, a second fight, a cured heartseed, a lost link, a restart) |

A side effect of the same fault: the curing sync does not write a name that a live swap holds, and keeps no hash for that set, so a set with the park
up was visited again at each sync.

## What a checklist could ask

`state.md`: a write that turns a protection OFF (a priority of 26, a `curing ... off`, a stood-down defence) needs one line that names every way in
which its reason can end, and a test for each. An event that "usually" ends it is not an owner. Where a record of open changes exists, a watch on that
record covers the ways that nobody listed.
