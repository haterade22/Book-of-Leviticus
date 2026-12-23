# Combined deep review of three builds, 2026-12-17

Read-only review. Builds: (A) `lv-bisect` 514a0781f, (B) `lv-fightlog-share` 07a5fdb34, (C) `lv-magi-wave` 74d5db4b9.
Method: one blind outside pass (Codex `gpt-6-astra`, `high`, read-only, on a copied packet of the three diffs and the changed
Lua files); then every claim of Codex and of this reviewer read at its line. Line numbers are of the committed file.
Tests run in this review: `tools/run_lua_tests.py` on each build's new test file: A `Passed: 14  Failed: 0`,
B `Passed: 25  Failed: 0`, C `Passed: 20  Failed: 0`. Not run: the full `tools/ci_local.py`, `tools/review_scope.py`, the live game.

## Verdicts

| Build | Verdict | Why, in one line |
|---|---|---|
| A BISECT line | FIX FIRST | The learner lowers the saved line from unconfirmed and pre-swing readings; the DWB/DWC sites still read another target's or a stale ASSESS |
| B Fight share | FIX FIRST | CRITICAL: Share uploads chat and the game's echo of our queued commands: the fight recorder never removes them |
| C Magi wave | FIX FIRST | The leash takes the round from a ready convergence, a destroy probe, the torso kill and the group truelock; `==` on `getEpoch()` |

## A: BISECT threshold (lv-bisect 514a0781f)

1. HIGH (it was there before; the commit edited these lines) | `dwb_runie/001_DWB_Runie_Logic.lua:234` `return ataxiaTemp.lastAssess <= line`;
   `dwc_runie/004_Head_Prep.lua:191,237` `if ataxiaTemp.lastAssess and ataxiaTemp.lastAssess <= (ataxia_bisectThreshold ...`; the snb aliases
   (`php <= ...`). Nothing checks whose reading it is, or how old it is. A target change resets `php` but not `lastAssess`
   (`ataxia/016_Targeting_Functions.lua:228`). Case: ASSESS Alice 25%, switch to Bob at full health: DWB/DWC send BISECT at Bob, and 4 s of
   balance are lost. rw2h and rwsnb guard with `rw2h.healthKnown()` (this target, 8 s or less). CONFIRMED.
   Fix: put the who/age check in the shared function (for example `ataxia_bisectReady(tgt)`) and have every site call it.
2. MEDIUM | `class_things/008_Bisect_Threshold.lua:130` `t.bisectPending = { who = tgt or target, p0 = t.lastAssess, at = now(), ...}`. The
   sample is stamped when the round is CHOSEN, not when the swing lands. A round that the repeat rule drops, that is paused or that is refused
   still produces a "drop". At DWC 004/006 the queue is `assess X;bisect X`, so the ASSESS of the same queue comes BEFORE the swing. If that queue
   waits more than SETTLE (2 s) for balance, line 83 takes the pre-swing reading as the answer. A heal (394_Sipped adds +21 without a stamp) or another
   player's damage between the readings gives a small positive drop. Three such drops lower the share to as little as 5, and the line to 25.
   It is SAVED (`ataxia.settings.bisect.samples`), counts for every target, and no command resets it. The result is missed kills between 25 and 34,
   never a wasted swing. CONFIRMED by reading the code (Codex agrees).
   Fix: stamp the pending sample on the game's BISECT line ("Lightning follows the path of ..."), take p1 only from a reading after that line,
   and add `bisect reset`.
3. MEDIUM, design | `008:87-89`. The drop is lightning plus cutting, so it never goes under L+C. The learner therefore cannot correct a model share
   (14) that is too HIGH, which is the case that wastes a swing, unless the cutting damage is small. Codex case: L=4, C=6 gives a share of 11
   and a line of 31, while the true line is 24. The outcome is the better signal: a target that SURVIVED at reading p0 proves L < p0-20, and a
   kill at p0 proves L >= p0-20 (slain at 20% when the cutting applies: `kb/raw/abadmin/runelore_bisect_3107.txt`). PLAUSIBLE: the size of C
   is not captured. Fix: learn the bracket from the outcomes, not from the drop.
4. MEDIUM | `008:89`. The samples hold no target and no maximum health. A share is a percentage of that target's maximum health, so drops from a
   tank set the line for every target, also over a restart. Lowering only, so the cost is missed kills. CONFIRMED. Fix: key the samples by target
   name (or bucket them by the max health from `lastAssessMax`), and let them expire.
5. NOTE, the maintainer's choice | rw2h (`bisectAt = 20`) and rwsnb (`bisectAt = 20`) sent only at 20% or less, which never wastes a swing. They
   now send at 34 (37.5 with sensitivity), which is MODEL. Miz's bracket (ANOTHER PLAYER) allows L as low as 1.5, so a send between about 22% and 34% can
   waste 4 s. This is the decision in the commit, but the report to the maintainer should say it. Live checks 600/601 hold it open.
6. Checked, no defect: every PvP BISECT site reads `ataxia_bisectThreshold` (dwb 233, dwc 004 191/237, rwsnb 92, rw2h 315, snb aliases 001/002/003;
   `git grep` of `bisect ` sends in `src_new`, tests excluded). Pending state is on `ataxiaTemp`, samples are saved (deliberately). The snb aliases
   never call `ataxia_bisectNote` (they do not learn; harmless). One line, outside this commit: the snb aliases send
   `queue addclear free stand;falcon slay ...;bisect ...` as a `;` chain, so only STAND is queued (trap sheet).

## B: Fight log share (lv-fightlog-share 07a5fdb34)

1. CRITICAL, privacy | `misc_scripts/053_Fight_Share.lua:288` `if kind == "|" or kind == "P" then` together with `026_Fight_Log.lua:282`
   `F.write(prompt and "P" or "|", text)`. The fight recorder writes EVERY game line. Chat removal (026:80-91, `W.onChat`) applies to the WADE record
   only. The 053 header (line 26, "Chat is already left out by the recorder") and the README say the opposite. Captured proof (OURS):
   `kb/raw/logs/ours/2026-10-27_112717_Tabethys.log:11` `| (Party): You say, "Sadey: Resonance Earth (broken right leg)."`; tells appear too (same
   file :7136, "tells you,"). A grep of this run found party/city/web channel rows in 21 of the 26 files in `kb/raw/logs/ours` (OURS, that grep).
   One Share click publishes party calls, tells and the city channel to a public paste. CONFIRMED. The test fixture (test_fight_share.lua:216) has
   no chat row, which is why the tests pass. Fix: run the wade record's talk filter (W.line / W.onChat logic, or its `bare`/`talkHead` tests) over the
   rows in `S.read`, or keep a talk flag per row in the recorder. Fail closed: drop any row that has a `(Channel): `, a quote or a `tells you`.
   Add a test with party, tell, city and say rows.
2. HIGH, privacy | the same lines. The game echoes our queued commands as game lines:
   `kb/raw/logs/ours/2026-10-12_201153_Tabethys.log:291` `| [System]: Running queued free command: E` (also "Added SKETCH JERA ON TABETHYS to your
   free queue"). The brief says the body never carries our commands. CONFIRMED. Fix: drop `^%[System%]: (Added|Running queued|Queued) ` rows and any
   `[Curing]:` row, or reduce them to the verb.
3. MEDIUM | `053:541` `local job = st.inflight or st.late` with `053:499` (checks only `st.inflight`). Upload X times out (60 s, line 484 sets `late`),
   the user shares Y, and X's late answer is filed under Y's name. Y's own answer then finds no job and is dropped, so Y's paste is public but not in
   the index and cannot be deleted from `fightlog shared`. CONFIRMED (Codex agrees). Fix: while `st.late` is set, refuse a new Share (WAIT), or
   match the answer by title or content length before you file it.
4. LOW | `053:324` the body is not passed through the token scrub. A token can reach a game line only if it was typed into a channel, and then
   finding 1 is the leak anyway. Cheap fix: `scrub()` the content and refuse to upload when it changed.
5. LOW, UNVERIFIED | `fightlog token <value>` is typed on the command line, so it is in Mudlet's command history and in any Mudlet log the user
   keeps. The README admits the first. Whether Mudlet writes the history to disk (the profile folder is in OneDrive) is not checked. Fix:
   `fightlog token paste` reads `getClipboardText()`, so the token is never typed.
6. LOW | `053:77` and `026:541`: with no `LOCALAPPDATA` (Linux, macOS), or if 026 failed to load, the token goes to a folder in the profile.
   The maintainer's machine is Windows. Fix: refuse to store the token when the path is under `getMudletHomeDir()`.
7. Checked, no defect: Delete cannot leave `fightlogs`. `NAME_PAT` (`053:262`) is anchored, and `[%w_%-]+` allows no `/`, `\` or `.`, so there is
   no `..`. The first row must be the fight header, and a recording is refused. The paste id must match `^[%w_%-]+$` and is put after
   `S.BASE` (https, ada-young.com). Link arguments use `%q`, which allows no code injection. The token is used only in `headers()` (053:465). It is not
   in `ataxia.settings.fightlog` (only `prompt` is saved), never in a `>` row (the alias does not send, and 026:27 records only `sysDataSendRequest`),
   and every `say` is scrubbed. Nothing uploads without a click: only `S.click('share')` reaches `S.share`, and `S.command` has no share word.
   Another script's post or delete is ignored: the URL is compared (`053:539`, and 575/583 against `job.url`).

## C: Magi wave (lv-magi-wave 74d5db4b9)

1. HIGH | `mage/004_Magi_Offense.lua:684-688`. The leash's exemption covers only `frozen` and the stormhammer at its threshold. The shield branch a
   few lines above (`004:651-668`) treats as a kill that waits: a destroy probe that is due, a ready convergence (adaptive) and the freeze window (water).
   The P6 torso kill (`torsoKillOk`, `004:629`) is not exempt either. Group mode (`sr`) is not exempt either, so a horripilation goes before the truelock piece. That is against the
   standing rule "group = truelock first". Case: adaptive, the target came back 30 s ago at 40%, convergence ready, not bound: the round is horripilation
   and the convergence waits. This happens again each time the bond lapses (15 to 45 s). CONFIRMED in the code (Codex agrees). Fix: build `leashKill`
   from the shield branch's kill list for the mode, and skip the leash in `group` while the engine has a piece.
2. MEDIUM | `algedonic_defense_1.0/001_Anti_Priorities.lua:1108` `return g.dehydrated == now or l.dehydrated == now or (g.burning == now ...`. `==` on
   `getEpoch()`, which has milliseconds (memory bug-patterns.md, "A throttle by `==` on `getEpoch()` never throttles"). The same file uses
   `getEpoch() - at < 0.5` at line 319. Live, `touched` is almost always false. When the dehydrated swap writes burning 1 in the same pass, the
   confirmed value still reads the old 3, so no correction goes out until a later pass, if one comes. CONFIRMED. Fix: `now - (g.dehydrated or 0) < 0.5`.
3. MEDIUM | `004:790` `then magi.offense.noteLeashSent() end`, in `selectSpell`, before `sendAttack` (`004:2857-2861`). The comment there says that the
   repeat rule can drop the round, and that group counts only by serial. Two presses of one leash round count as 2 tries (`leashTries = 2`). The leash
   then rests and prints the false "Is the Glacial crystal in the staff?". CONFIRMED. Fix: count with the send serial, as `noteGroupSend` does.
4. LOW-MEDIUM, PLAUSIBLE | `001_Anti_Priorities.lua:1152-1162`. The release clears `magiBurnOrder` and restores only when `ataxia_getPrio(b)` (the
   CONFIRMED value, `002_Prio_Management.lua:933`) differs from the default. A target change or a death within one round trip of a `burnsTo` write
   finds the old confirmed value. It sends nothing, and when 719 confirms, the override stays on the server. Fix: release by what we SENT (keep the
   sent value on `ataxiaTemp.magiBurnOrder`), or send the restore without the confirmed-value test.
5. LOW, waits for the live check | `001_Anti_Priorities.lua:1171-1182`. `curing focus withfulminated|withoutfulminated` is UNVERIFIED syntax (HELP 13.7.8
   lists only `ON|OFF` and `FIRST|SECOND`; the 2021 WITH/WITHOUTGUILT form is the analogy). Nothing reads the answer. If the game refuses, the saved
   `magiFocusOurs = true` blocks every retry, and the release assumes that the baseline is "No" (captured 2026-12-15, SOURCE). Nothing harmful goes out:
   a refused word is "no effect". Fix: set `magiFocusOurs` on the game's confirmation line, not on the send.
6. LOW | `basher/013_Mounts.lua:43` `ataxia_facingClass()` falls back to the target's NDB class (`007_Pariah_things.lua:93-96`). Any targeted player
   therefore counts as "a player fight", and a throw while the basher is off sends STAND and VAULT. Harmless lines.
7. Checked, no defect: the vault is two separate `send(..., false)` calls (`013:56-57`), not a `;` chain, so the queue trap does not apply. It does not
   touch the game queue, so a queued round stays. The time it costs is a live check. The AntiMagi writes are restored on cure, target change, death,
   a full list and a reload (`001_Anti_Priorities.lua:1194-1203`). The dehydrated rule is respected on release (`burnsTo(1)` while dehydrated), apart from finding 2.

## Codex's claims and their result

| Claim | Result |
|---|---|
| A: upper bound unsafe (L+C) | Accepted as A3 (design; it lowers only, so it is safer than the model but cannot correct it) |
| A: sample from a choice, not a hit | CONFIRMED, A2 |
| A: global saved samples | CONFIRMED, A4 |
| A: DWB stale/wrong-target reading | CONFIRMED, A1 (it was there before) |
| B: chat and queue echoes uploaded | CONFIRMED with captured logs, B1 and B2 |
| B: body not scrubbed | Accepted, LOW (B4) |
| B: late answer misfiled | CONFIRMED, B3 |
| B: token fallback into the profile | Accepted, LOW (B6): Windows always has `LOCALAPPDATA` |
| C: leash before ready kills / group | CONFIRMED, C1 |
| C: release loses a pending override | PLAUSIBLE, C4 (needs a release within one round trip) |
| C: focus flag set on send | Accepted, LOW (C5) |
| C: `==` on the clock | CONFIRMED, C2 |
| C: leash counted before delivery | CONFIRMED, C3 |

Not reviewed: the tools/sim changes of C (`magi_sim.py`, `sources.json`), the kb and doc parts of all three, and live behaviour. Codex had only the
changed Lua files. This reviewer read the base files named above.

## Re-review of the fix commits, 2026-12-17 (A ec5187d48, C 27d4578a9)

Read-only, narrow. Tests run: A `test_bisect_threshold_2026_12_17.lua` `Passed: 29  Failed: 0`; C `test_magi_wave_2026_12_17.lua`
`Passed: 26  Failed: 0`. Break-backs were made in a copy (`<scratch>/rr735`, deleted). Not run: `ci_local.py`, the live game.

### A: earlier findings

| # | Status | Where |
|---|---|---|
| A1 who/age readiness | FIXED | `class_things/008:160-173` `ataxia_bisectReady` (who, 8 s, line); callers: dwb `001:232`, dwc `004:191,237`, the 3 snb aliases. Break-back (who and age tests removed) fails 3 tests: "not a reading of ANOTHER target", "not an old reading", "dwbRunie.useBisect: the old target's 25%...". rw2h/rwsnb keep their own check. |
| A2 sample on the choice | FIXED | stamped on our fire line (`035` -> `ataxia_bisectLanded`, `008:176`); the `bisectNote` callers are gone (grep: none). |
| A3 upper bound only | FIXED (design) | slay lower bound and survive upper bound (`008:190`, `settle` 008:77-93). |
| A4 global saved samples | FIXED | per target, on `ataxiaTemp`, `bisect reset` (`043_Bisect_Reset`). |
| A5 note to the maintainer | open, unchanged | rw2h/rwsnb now send at 34, MODEL; live checks 600/601. |

### A: new findings

1. MEDIUM | `008:176-187` and `008:77-93`. The survive ceiling `(p0-21)/f` is taken from the reading at the fire line, which may be 8 s old
   (DWB sends `bisect;assess`, so its reading at the fire line is the PREVIOUS round's). Heal-then-fall: reading 30 (stale), target healed to 40,
   BISECT -14 gives 26, the next reading 26 is under 30 and over 20, so ceil = 9 and the line is capped at 29 for that target. The ceiling only
   goes down (`min`) and the true line is 34. The median cap has the same flaw: `settle` accepts any reading up to 20 s (SETTLE_WINDOW) after the
   landing, so a heal before it makes the drop too small. Cost: missed kills 29-34 until `bisect reset`. Fix: take p0 only from a reading at most ~2 s
   old at the fire line (DWC/rwsnb read it in the same queue), and the outcome reading only within ~4 s of the landing.
2. LOW-MEDIUM | `008:193-204` slay: a kill of our target within 3 s (SLAY_WIN) is credited to the BISECT even if another source killed it
   (our own queued attack, a bleed tick). The bound `(p0-20)/f` is then too high and RAISES the line permanently (`max`), which wastes swings.
   The same stale-p0 issue as above works the other way (stale-high reading -> bound too high). Fix: SLAY_WIN 1.5 s; the same p0 age limit.
3. LOW | `401_Target_Has_Died.lua` new line: the third pattern ("Unable to withstand the arrow ...") has no `matches[3]`, so `killer` = nil, which
   means "You have slain" (ours). Someone else's arrow kill of our target within 3 s teaches a slay. Fix: pass `matches[1]:sub(1,15) == "You have slain "`
   as an explicit flag, or return when pattern 3 fires (`matches[3] == nil and not our line`).
4. Checked, no defect: "our name as killer" reads `gmcp.Char.Status.name` and finds it plain in the killer string; if gmcp has no name the slay is
   refused (fail closed). A denizen kill cannot teach: pattern 1 takes one word, and the name must equal the pending target. The 8 s window vs our
   own round: DWC/DWB rounds carry an `assess`, so the reading is renewed each round; an older reading sends no BISECT, never a wrong one.

### C: earlier findings

| # | Status | Where |
|---|---|---|
| C1 leash vs waiting kill / group | FIXED | `mage/004:652-700` `waitingKill()` shared by P2 and the leash, + frozen finisher, torso kill, stormhammer; group excluded (`004:693`) and asked in `selectGroupLock` after piece and finisher (`004:2497-2501`). Break-backs: group not excluded -> FAIL "sr: the truelock piece goes before the leash"; `wk` dropped -> FAIL "a kill that waits for this round goes first"; torso term dropped -> same FAIL. |
| C2 `==` on getEpoch | FIXED | `Anti_Priorities:1108-1112`, `now - at < 0.5`. |
| C3 count before delivery | FIXED | counted on our cast line (`013_Staffcast_Freeze` -> `noteLeashCast`, `004:1232`); `noteLeashSent` has no caller left (grep). |
| C4 restore after a fresh write | FIXED | `ataxiaTemp.magiBurnOrder = {kind, value}`; release writes the sent value into the mirror first (`Anti_Priorities:1156-1171`). |
| C5 focus flag on send | PARTLY | `magiFocusStatus` (`Anti_Priorities:1196-1205`) clears the flag on "No" and sets it on "Yes", but nothing asks CURING STATUS after the order; 018 asks once a session. So the flag still stands on the send until a status is read (a typed `curing status` or the session ask). Not harmful. |
| C6 facingClass fallback | not touched, LOW. |

### C: new findings

1. `sr` still sends exactly one round: `selectGroupLock` returns on the first `wGo` (piece, convergence, frozen chain, destroy probe, leash, damage),
   and the stormhammer kill returns before it (`004:716-723`). No defect.
2. `noteLeashCast` (`013`): the pattern is `^You point ... at (\w+) and ...`, so only OUR staff; another Magi's horripilation reads "Name points" and
   never fires it. Counting needs `leftAt` within `leashMemory` and our target, so a route's own horripilation outside the leash window is not counted. No defect.
3. LOW | the cast line is counted only when it arrives. Two rounds sent before the first line lands both see 0 tries, so a missing crystal costs up to
   one more cast than `leashTries`. Harmless; not a fix item.
4. CURING STATUS reader with the row absent: `fw` is nil, nothing runs, the flag keeps its value (`curing/003` guard `fw and Algedonic and ...`, `pcall`).
   A late status that was asked before our order and says "No" clears the flag; the next pass re-sends the order, which is idempotent. No defect.
5. LOW (pre-existing, now one more caller) | `leashPick` echoes "Leash: ... Is the Glacial crystal in the staff?" and writes state from a function that
   `pickSpell` calls with no side effects promise (stage word path, `rec = false`); it is now also reached from `selectGroupLock`. Said once, harmless.

### Verdicts

| Build | Verdict |
|---|---|
| A BISECT line | SHIP after one small fix: A-new-1 (p0 and outcome age limits) is the only one that can lock a line low; A-new-3 is a two-line fix. A-new-2 and 1 share the same fix. If it must ship now, the harm is bounded: per target, session-only, `bisect reset`. |
| C Magi wave | SHIP. All HIGH and MEDIUM of C are fixed and their tests fail when broken back. C5 waits for the live check. |
