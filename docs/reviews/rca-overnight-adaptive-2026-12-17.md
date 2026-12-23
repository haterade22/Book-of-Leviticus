# Root causes: the HIGH findings of the tier-1 review of the overnight adaptive build, 2026-12-17

For the next refresh of the checklists. The change was branch `ov-int` (merge base `ead11ecc7`, tip `6a145078b`): the live opponent
model `ataxiaOpponent` (ataxia/013, 014) and adaptive code for Serpent, Pariah, Bard, Apostate and Monk (Tekura), merged from five
branches. Each branch had its own review round before the merge (commits `599bdf099`, `023f0df85`, `1f36fd83e`, `7e8b0846c`). This
review: five checklist reviewers (Opus; Sonnet for tests and tools), one cross-branch reviewer, a blind simulator check, and Gemini,
Codex, Kimi and Grok blind. Every row below was read at its line and not refuted; none was fixed when this was written, and none had
reached a player (the branch is not on main).

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | `014_Opponent_Model.lua:889` reads a smoke only as `takes a long drag off %w+ pipe%.$`. A pipe name of more than one word does not match: "off an enamel bubble pipe." (208 rows in `kb/raw`), "a stitched corpse-head pipe." (17), "a ruby-studded pipe." (9). Those smokes are lost to the model: no smoke clock, no asthma absence, no votes | The Lua was ported from the offline learner, and the learner has the same regex (`tools/opponent_model.py:65`). The parity check compares the two, so a fault they share passes it. The lesson of v4.7.415 (every pipe, `off .+ pipe`) was not searched. The tests feed "off his pipe" only | Nothing yet. Open: a test of `O.cureOf` with each pipe spelling counted in `kb/raw`, and the same fix in the learner |
| 2 | HIGH | `013_Opponent_Data.lua:147` (Accelerate), and the same at :175 (Expunge), :235 (Leech), :247 (Angel Care): the line holds `he`. Matching is exact, and the generator (`tools/opponent_live_data.py:33`) expands his, her, its and him, never he or she. 7 of the 10 Accelerate lines in `kb/raw` say "she" (Akri, Ildiko, Morasla). A female Depthswalker's Accelerate is never counted, `unused:Accelerate` becomes 1, and the Serpent defers eurypteria (`serpent/004` classVenomDeferred) on a false reason that is saved per name | The source table `kb/afflictions/class-cures.md` writes each line with "he". The generator's own check (`--check`) proves only that the file is current. No test feeds a female line | Nothing yet. Open: expand he and she in the generator; a test with the captured "as she grows less pale" line |
| 3 | HIGH | `defence/001_Pre_Apply.lua:83` and `algedonic_defense_1.0/003_Kill_Alarms.lua:204` read `shikudostance` as the attacker being a Shikudo. It is our own form: the stance triggers (`triggers/.../stances/001`-`006`) set it on "you snap your weapon", and nothing clears it. After one Shikudo form in a session, both new defences against a Tekura (the arms pre-restore and the prone-leg priority) are off for the rest of the session | The meaning of the global is written nowhere; the new code copied the reading of `self_limb_tracking/003_Parrying.lua:71`, which has the same misreading (older). The tests set it to nil and never to a value. `state.md` asks which game line makes a value true: here the line is our own | Nothing yet. Open: remove both checks (the class detector already names a Shikudo); a test with `shikudostance = "rain"` and a Monk attacker |
| 4 | HIGH | `serpent/002_Serpent_Offense.lua:1192`, `:1203`, `:1221`: when the model is confident that he cures the kelp pieces before paralysis (`adaptKelpFirst`), the round no longer starts with curare, and the class lock venom goes first, before the kelp pieces and before curare. Before this branch the class venom came only after paralysis. A verifier run printed round 1 as `dstab Agathon voyria kalmia` (Apostate) and `dstab Agathon aconite kalmia` (Alchemist) | The simulator copies the same order (`tools/sim/serpent/serpent.lua:113-123`), so it measured the code and not the rule. The code's own comment says curare goes "right after the kelp pieces". The tests assert the kelp pieces, not the place of the class venom before paralysis | Nothing yet. Open: put the class venom after curare while paralysis is not held; a test on round 1 with kelp first |
| 5 | HIGH | The merge `19ac0b4ac` (ov-monk into ov-int) dropped the 21 `tekura_sim.*` stamps of `tools/sim/sources.json` (ov-monk has 422 stamps, ov-int 414). `tools/ci_local.py` on the tip ends `103 PASS, 2 FAIL` (`sim-sources`, `sim-sources-test`), `Ready to push: NO`. The handover said 102-103 PASS | A conflict in a JSON file was resolved by hand. The CI result reported at the handover was not a run on the merged tip, or its FAIL rows were not read | The gate itself (`sim-sources`) caught it. A scratch copy with the 21 stamps of ov-monk passes the checker |

## Why each checklist missed this

The per-branch reviews used these checklists before the merge; this review found the rows above with them and with outside models.

- `triggers.md` asks whether a pattern fits the captured row. Rows 1 and 2 are generated or ported patterns: the row that was checked was
  the learner's, and the learner was wrong too. The checklist does not say that a pattern copied from another tool must be checked against
  `kb/raw` again, nor that a pronoun list must hold the subject forms (he, she) as well as the object and possessive forms.
- `state.md` asks which game line says a value is true. Row 3 is a global that a game line sets, but the line is ours, not the
  opponent's. No check asks whose line it is when a value is read as a fact about the other person.
- `tests-and-tools.md` asks whether a test can fail. Row 4 is a simulator that imports the decision it should judge, so it cannot disagree
  with it; check 8 ("the same input as the consumer") does not cover a simulator that shares the consumer's logic.
- No checklist reads a merge commit as its own change (row 5). Only the gate saw it.

## Fix-round review (2026-12-17, tier 1)

The fix rounds merged into `ov-int` after `c488f62fd` (tip `0bdfeb9f8`): fx-def, fx-model, fx-class, notechis, darkshade,
pronouns, and the PM commits (tekura6.forget in 401, sim re-stamps). 188 files, 103 of them triggers. Read by one Claude
reviewer, with Codex (`gpt-6-astra`, high) as the one blind first pass on the Lua diff. Each Codex claim was read at its line.

**Gates on the tip, run in this review:** `tools/ci_local.py` printed `107 PASS, 0 FAIL, 0 NOT RUN in 430 s`, `Ready to push: YES`
(`unit`: "All tests passed!"; `sim-sources`: "440 parameters ... 0 unsourced, 0 changed since review"). `check_orphans`, `check_load`
("361 scripts load in the order of the package ... 0 known faults"), `check_wrap` and `check_pronouns` ("FIXED 107, OK 83"): all exit 0.

### The five HIGH rows above

| # | Status | Where |
|---|---|---|
| 1 | FIXED | `014_Opponent_Model.lua:960` `takes a long drag off .+ pipe%.$`; learner `tools/opponent_model.py:67` the same; test `test_opponent_model_live.lua:483` (enamel bubble, corpse-head, ruby-studded, faes, his) |
| 2 | FIXED | Generator writes a `%a+` pronoun slot: `013_Opponent_Data.lua:147` `as %a+ grows? less pale%.$`, also :175, :235, :247; matched by `text:match(s)` (`014:949`) with the name escaped (`014:934`); test `:491`, `:501-506` (he, she, they; a wrong end and a longer name do not match) |
| 3 | FIXED | Shikudo-stance reads removed from `defence/001_Pre_Apply.lua:83`, `003_Kill_Alarms.lua:214`, `003_Parrying.lua:71`, `:280`; tests `test_fx_def_review_2026_12_17.lua:90-110` |
| 4 | FIXED | `serpent/002:1233` calls `serpentRoutes.venomOrder`; `serpent/004` `R.venomOrder`: kelp first and paralysis missing = pieces, `curare`, then the class venom; tests `test_serpent_adaptive.lua:148`, `:361-381` (Alchemist, Apostate round 1) |
| 5 | FIXED | `sim-sources` and `sim-sources-test` PASS in the run above |

The MEDIUM rows of the earlier review are not in this file, so their list cannot be checked for completeness. Each fix marked
"review MEDIUM" in the diff was read and holds: Shikudo/Tekura = Monk (`014:91-97`), the `name|?` record carried and moved
(`014:240-248`, the moves in `O.save`), the save built in a copy (`014:1145`), clock/habit/limbPace silent while the model is off
(`014:792`, `:821`, `:841`), Pariah restores only names we raised (`001_Anti_Priorities.lua:537-548`, `:822-828`), the
Tekura pace unknown when he is not our target (`defence/001:93-100`), the two Serpent adaptive switches independent
(`serpent/002:3649-3650`).

### How the merged branches compose

- **serpent/002 (venomOrder, bite-only gate, darkshade mode).** They compose. `venomAllowed` (`:277`) refuses notechis, camus and
  sumac before `pickVenom` builds its order, and `CLASS_LOCK_VENOM` has no notechis row any more, so no class venom is a bite venom;
  `KALMIA_FLAY_FILL` and the ginseng order dropped notechis; the darkshade lead's buffer is vardrax/euphorbia. The darkshade mode
  (`:3589`, `serpentRoutes.darkshadeMode`) decides the strategy before the venoms, so a darkshade-first round and a kelp-first
  round do not touch the same list. Curare order: kelp first puts the class venom behind curare in every mode.
- **004_Aff_gains_losses (darkshade).** The load-time `threshold = 17` is gone; the saved 17 is cleared once at the read in
  `gotAff`, behind the saved marker `clockMigrated`; the timer, the latch and the tick count are on `ataxiaTemp`. Day/night is
  never read as faster than day; a room not read counts as outdoors by day; indoors with no wall our cure uses the daylight
  value (we can walk out). Correct as written.
- **Trigger 818.** Both patterns match the 29 captured tick lines and the paralysis line (kb/raw, ANOTHER PLAYER logs); the
  folder is active; one handler, no other trigger has the lines.
- **Pronoun sweep.** Every changed regex pattern was compared with its old form over all of kb/raw (a script, 5,568 files):
  17 files have captured lines, and none lost a line (169 Start_Shikudo 123 = 123, 449 Evaluate 39 = 39, 015 Hypersomnia
  22 = 22, 002 Line_Deletion 21 = 21, 007 Livestrike 16 = 16, 078 Fae_Lapse 10 = 10, 011 Mind_Lock 3 = 3, 122, 236, 397, 407,
  658, 659, 771, 002 Berceuse, 001 Delete, 006 Dampen); the one gain is the intended `The blade of Claes is a blur as she
  moves forward` (236). The other 46 changed files have no captured line in kb/raw: those are UNVERIFIED against the game, and
  each change only adds an alternative. No capture group moved: every widened group kept its kind (Python `re` group counts
  equal, old and new, for every changed pattern; 637's four lines merged into two with non-capturing groups). The Lua `%a+`
  literals (`twists %a+ body`, `fumbles %a+ parry`, `shakes %a+ head`) are anchored at both ends and only widen; none has a
  captured line in kb/raw.

### Findings of this review

| # | Sev | Where | What | Verdict | Fix |
|---|---|---|---|---|---|
| R1 | MEDIUM | `001_Anti_Priorities.lua:596` | `changed target` puts back every Pariah-raised priority, also while the Pariah is still on us: in a group fight we change target and he is not our target. Case: voyria held at prio 1, we target another enemy, voyria goes back to the set's value until our next affliction gain or loss (`004:519` ApplySwaps re-raises), two sends per change | PLAUSIBLE (code path read; no log) | Release on a target change only when `ataxia_facingClass() ~= "Pariah"` |
| R2 | LOW | `001_Anti_Priorities.lua:595` | The `player death` handler: nothing in `src_new` raises that event (also `rca-cape-pick-2026-12-04.md:28`); the test raises it by hand (`test_fx_def_review_2026_12_17.lua:181`), so it proves a path that does not run. Our death is covered only if GMCP sends a full list | CONFIRMED (no raiser) | Call `Algedonic.pariahRelease(nil)` from `407_Player_Slain`, as that trigger now calls `ataxiaOpponent.onDeath` |
| R3 | LOW | `serpent/004:120`, `:303` (Codex) | `darkFor` counts from the darkshade gain, also during an indoor remission; when a lightwall then appears the darkshade route reads as near its kill | PLAUSIBLE; the same shape existed with the outdoor 26 s; whether remission time counts is live check 301 | Leave until row 301 answers |
| R4 | LOW | `docs/live-checks.md:311` (row 350) | Still expects darkshade first OUTDOORS and the echo `(darkshade kills only outdoors)`; the code now runs the lock outdoors by day and says the clock's reason (`serpent/002:3589-3598`) | CONFIRMED | Mark superseded by the darkshade-clock rows, or rewrite the expected echo |
| R5 | LOW | `014_Opponent_Model.lua:606` | Comment says `onDeath` is "not wired there"; 401 and 407 now call it | CONFIRMED | Delete the clause |
| - | REFUTED | `014:96` (Codex) | "Saved `name|shikudo` records are stranded by the alias." No such record can exist on a player's disk: `014` has no commit on `origin/main` (`git log origin/main -- 014_Opponent_Model.lua` is empty) and the branch never shipped | - | - |

A decision to know about, not a defect: our darkshade backstop outdoors by day moved from 17 s to 39 s (5th tick at about 30 s
is the first trigger), on ANOTHER PLAYER kill times (60 s by day). The tick evidence (the 7th tick paralyses and does not kill)
does not fit the maintainer's earlier 26 s outdoors. Live checks 301 and 570 hold it.

Pre-existing, outside this diff (one line each): `637_Target_Left.lua:97` reads `matches[3]` as the direction, but in the
Frosty-scales pattern group 3 is the pronoun; `003_Parrying.lua:163` `ataxia_shikudoParry` reads OUR `shikudostance` as the
enemy's form; `ataxia.lightwall` is a room belief on the saved `ataxia` table (reset by the next room list).

**Verdict: SHIP.** Nothing here blocks the release: all five HIGH rows are fixed, the gates are green, and no pattern lost a
captured line. R1 should be fixed in the next round (or before the push if the push already carries a version). R2-R5 are small.
Not covered: the live game, the 46 changed trigger files that have no captured line, and the CI run on `main`.
