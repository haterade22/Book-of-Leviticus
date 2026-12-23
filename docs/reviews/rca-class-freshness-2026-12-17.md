# Review: class freshness, curing-sync idle guard, V3 reset echo (commit f994aa15e), 2026-12-17

Tier 1 review of `git show f994aa15e -- src_new tools` on branch `antoninus-spar` (the later merge f6cdd54a8 not reviewed).
Blind first pass: Codex `gpt-6-astra` (`high`, `-s read-only`), from a packet with the diff, the stated purpose and the
questions, without the reviewer's findings. Each Codex claim was then read at its line by the Claude reviewer; two were
also run as probes in a throw-away copy of the tree (`git archive HEAD`), never in the worktree.

Verdict: **FIX FIRST** (rows 1 and 2; both fixes are small).

| # | Severity | What is wrong | Proof | Verdict | Fix |
|---|---|---|---|---|---|
| 1 | HIGH | `observeClass` lets HONOURS or the API replace a Shikudo (seen by a staff line) with "Monk", and moves the set from `shikudo` to `normal` without the 500 ms delay. HONOURS never says Shikudo: the captured line is "He is a member of the Monk class." (`kb/raw`, several logs). Two routes: (a) a target change on a Shikudo stored more than a day ago asks the API, whose "Monk" overwrites the stale line (pre-fight, every day); (b) an HONOURS of the Shikudo who is hitting us (the hidden-city auto-HONOURS queue, or a typed `honours`) mid-fight. `attackerClass` becomes "Monk", so `defence/001_Pre_Apply.lua:85` treats him as a Tekura, and `006_Monk_Class_Grab.lua` ("never downgrade to Monk") is bypassed | `class_detect/001:207` `if how == "api" and rec.classHow == "line" and old and old ~= className and classDetect.classIsFresh(name)` (no spec rule); `:413` `if hit then hit.class = className end`; `:417` and `:422` `switchCuringset(className, nil, true)`. Probe (copy of the tree, the real engine and the real 007 trigger body): route (a) "set after API: normal class=Monk attackerClass=Monk"; route (b) "set during fight: shikudo", then "set after HONOURS Monk: normal facing=Monk attackerClass=Monk" | CONFIRMED (probe). Codex found (b) and rated it MEDIUM | In `storeClass`, a parent class never replaces its spec: old "Shikudo" and new "Monk" keeps "Shikudo" (restamp it), and observeClass returns before `applyObservedClass`. A test for each route |
| 2 | MEDIUM | `ataxia_curingSyncIdle` is now reachable (it never was since v4.7.713), and it has no clock of recent player hits. A single attacker whose lines prove no class (trigger 032 "Someone Hit Us"), before an affliction lands, leaves every guard open: `groupFight()` needs two attackers within 6 s, `attackerClass`/`combatTimeout` are set only by a class line. Also a lull of more than 6 s in a group fight whose attackers printed no class line. The sync then switches the server to another set and writes priorities; the per-step `check()` sends it home only at its next step | `misc_scripts/036:90-91` `return #recent(D.GROUP_WINDOW) >= D.NEEDED` (`D.NEEDED = 2`, `D.GROUP_WINDOW = 6`); `036` `D.hit` calls `ataxia_pveAttacked`, which stamps `ataxiaTemp.playerHitAt`, read by `ataxia_playerHitRecent` (`deffing/008:204`); `010_Curing_Sync.lua:296-321` never reads it | CONFIRMED (code). Codex found it and rated it HIGH | Add to the idle guard: `if classDetect and classDetect.attackerRecent and classDetect.attackerRecent(60) then return false, "a player hit us in the last 60 s" end` (it also counts the login once, so the login sync waits one poll). A test with one 032 hit and no class |
| 3 | LOW | An API answer that agrees with a fresh game line rewrites `classHow` to "api", so a later API answer within the day can overwrite the line | `class_detect/001:210` `rec.class, rec.classAt, rec.classHow = className, clockNow(), how` runs when `old == className` | CONFIRMED (code); real cost low (the API would have to flip within a day) | When `how == "api"` and the class is the same, keep `classHow` |
| 4 | LOW | A failed API download leaves `classDetect._apiPending[key]` set for the session (it survives a reload), so that name is never asked again. Old, but the freshness rule now asks for many more names | `class_detect/001:585` `if classDetect._apiPending[key] then return end`; only `onApiResponse` clears it; no `sysDownloadError` handler for `classDetect_` paths | CONFIRMED (code), pre-existing | Clear it on `sysDownloadError` for a `classDetect_` path, or store the ask time and retry after 60 s |
| 5 | LOW | `ataxiaNDB._classBefore` lives on the saved `ataxiaNDB`; a save between the class line and the closing prompt keeps it, and the next capture's echo names a stale "was" | `007_Player_Class.lua:48`; `001_Save_Load_Settings.lua` saves `ataxiaNDB` whole | CONFIRMED (code); echo only, same pattern as `_class` | Keep it on `ataxiaTemp` |
| 6 | LOW | `resetEchoAtV3` is a new global (no `local`), and the 0.25 s window is per time, not per target change: two real target changes inside it print one line (the reset itself runs) | `affliction_tracking_core/007:1104-1105` | CONFIRMED (code); echo only | `local resetEchoAtV3` at the top of the file |
| 7 | LOW | The capitals test does not run the shipped regex: it checks the first five characters and then matches a separate Lua pattern | `test_class_freshness.lua:281-282` | CONFIRMED (Codex; read at the line) | Match `"HONOURS Antoninus"` against the real regex (PCRE through the test lib), and see it fail without `(?i)` |

Not findings (checked): a groupmate's or bystander's keening or HONOURS moves no set (`applyObservedClass` follows the
attacker of the newest hit, else the target with nobody hitting us; `countAttackers() > 1` returns); a masked name
("A shrouded figure ...") cannot match `^(\w+) lets out a great keening`; the opponent model creates no state for an
unknown name (`014:1304`); the V3 handler id is on `ataxiaTemp` (session), `classAt`/`classHow` on the saved NDB record
(facts about a player, epoch seconds). A Dragon goes to `normal`: `dragon` is not in `validCuringsets` (`001:94-101`), as
the tests expect. The first reload after the upgrade still carries the old version's unnamed V3 handler until a restart
(idempotent reset; the echo dedup hides it).

API ask rate: at most one download per name per target change while a record is unstamped, older than a day or
unknown; a valid answer stamps it fresh for a day; nothing is sent to the game.

Silent gates (Trap sheet "Silence"): `observeClass` returns with no trace when a fresh line keeps its class over the API
(`001:228`), and `applyObservedClass` with no trace on two attackers or another face. A decision-log row would answer "why
did the set not move".

## Tests, run in this review

The four test files at HEAD, in the copy of the tree:

- `test_class_freshness.lua`: `Passed: 17  Failed: 0  Total: 17`
- `test_curing_sync_2026_12_16.lua`: `Passed: 44  Failed: 0  Total: 44`
- `test_v3_reset_echo.lua`: `Passed: 3  Failed: 0  Total: 3`
- `test_opponent_model_live.lua`: `Passed: 49  Failed: 0  Total: 49`

Break-backs (in the copy):

- `010_Curing_Sync.lua:315` put back to `if ataxiaDanger and ataxiaDanger.groupFight then`: `FAIL: a group fight is the
  answer of ataxiaDanger.groupFight(), not the presence of the function`, `Passed: 43  Failed: 1`.
- `class_detect/001:393` without `not correction and`: `FAIL: an answer that comes inside the 500 ms switch delay still
  moves the set (a correction is not flapping)`, `Passed: 16  Failed: 1`.

## Why each checklist missed this

- `state.md` ("which line says this is true"): the HONOURS line is true, but at a coarser grain (class) than the staff line
  (spec). The design ranked sources by kind (line over API) and age, not by grain.
- `commands.md` ("what does this send, who else sends it"): the fix turned on a sender (the sync) that had never run live;
  its guard was read as a list of named fight states, not against every path that records a player hit.
- Not covered: the live game (live-check rows 252 and 253 in `docs/live-checks.md`, the first automatic sync, stay open),
  the HONOURS of a real Shikudo (the captured Monk lines do not say which spec), `tools/sim/sources.json` and
  `023_Darkshade_Clock.lua` beyond their comment hunks.

## Re-review of b7186c760 (the fixes), 2026-12-17

Narrow re-review of `git show b7186c760`, read at each line; HIGH 1 and MEDIUM 2 broken back in a copy of the tree
(`git archive b7186c760`, deleted after). At the commit: `test_class_freshness` 27/27, `test_curing_sync_2026_12_16` 45/45,
`test_v3_reset_echo` 4/4.

| # | Status | Line | Note |
|---|---|---|---|
| HIGH 1 | FIXED | `class_detect/001:199` `SPEC_PARENT`, `:218` `storeClass(..., keepSpec)`, `:244-252` fight-named spec in `observeClass` | Break-back (`SPEC_PARENT = {}`): 5 tests fail (route a, route b, stored rule, fight rule, Tekura), `Passed: 22  Failed: 5`. A different class (Shikudo -> Dragon, by HONOURS or by a stale API answer) still replaces the spec: probed, passes. |
| MEDIUM 2 | FIXED | `ataxia/010_Curing_Sync.lua:319` | Break-back (`if false then`): `FAIL: one unclassed attacker 30 s ago holds the sync; 70 s ago it may run`, `Passed: 44  Failed: 1`. The test runs the real bodies of both readers. |
| LOW 3 | FIXED | `001:222-224` (agreeing API leaves the line's record) | test "LOW 3" |
| LOW 4 | FIXED | `001:628-655`, handler `:842` | pending is now a time; cleared on answer and on `sysDownloadError`; retry after 60 s; 2 tests |
| LOW 5 | FIXED | `007_Player_Class.lua:48`, `002_Close_Capturing.lua:92-95,115`, `006_ataxiaNDB_Success.lua:218` on `ataxiaTemp.ndbClassBefore`; no `_classBefore` left in src_new, tools or docs outside tests | test asserts both |
| LOW 6 | FIXED | `affliction_tracking_core/007:254` `local resetEchoAt`; test `rawget(_G, ...)` nil. The "two real target changes in 0.25 s print one line" half is accepted (echo only) |
| LOW 7 | FIXED | test runs the shipped regex through `trigger_lib` (`HONOURS Antoninus`, `honours antoninus`, bare `honours` false) |
| Silent gates | FIXED | `holdWhy` rows at the API-vs-line hold, the spec hold, two attackers, a newer hit of another class, a face already hitting us; 2 tests |

### New findings

| # | Sev | Where | Defect and case | Fix |
|---|---|---|---|---|
| N1 | LOW | `001:218-222` (keepSpec restamp) | A spec never ages out. Nothing writes "Tekura" (`ataxia/007`), so a stored "Shikudo" stays under every later "Monk" of HONOURS or the API, and each restamp makes it fresh again: a player who really moved Shikudo -> Tekura (same parent Monk) keeps `shikudo` as pre-fight set and as `ataxiaNDB_getClass`. Probe: `class=Shikudo, classAt 30 days old`, API Monk: stays Shikudo, restamped. Bounded: his first hit line names the live class (`hit.class`, `facingClass`); a switch to any other class replaces it (probed). | Do not restamp `classAt` in the keepSpec branch (keep the spec's own age) and keep it only while age < 7 days; older: let Monk replace it. Cost: one wrong day-guess per week, never a wrong fight set |
| N2 | LOW | `001:244-252` | `st.hits[key].class` / `attackerName` persist until the player leaves the room or `clearCombat`; an old spec there is written to the NDB as a "line" at the next HONOURS Monk. Same family as N1, same bound | none needed once N1 is fixed; or require `classDetect.attackerRecent(60)` for that branch |
| N3 | INFO | `001:628-655` | API retry is not a loop and cannot flood: only a target change calls `apiLookup`; an error frees the name once; a persistent failure (offline, a 404 for a deleted character) costs one request per target change. Before: never retried | none |
| N4 | INFO | `010_Curing_Sync.lua:319` | The 60 s guard cannot block forever: `ataxiaTemp.playerHitAt` and `pveLoginAt` are session state (never saved), an age < 0 reads as "not recent", and the callers poll (`later(reason, IDLE_POLL)`, the nightly refresh re-checks). It delays the login sync by up to 60 s and stops an in-progress nightly capture on a player hit, as intended | none |
| N5 | INFO | `trigger_lib.lua:233-251` | `(?i)` handling is test-only (tools of `src_new/tests`), handles only a leading `^(?i)`; the only shipped users are `182_Honours_Person` and `mnemosyne/002_Boon_Claim`. A capture returns lowered; a class escape such as `\W` is kept. A mid-pattern `(?i)` would not be handled (none exists) | none |

Verdict: **SHIP**. N1 is a follow-up (LOW), not a blocker.
Not covered: the live game (rows 252 and 253 of `docs/live-checks.md` stay open), `ci_local.py` (not run here), a real Shikudo's HONOURS.
