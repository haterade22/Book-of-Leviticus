# Fight Share review, 2026-12-17

## Share re-review (fix commit 007a5f03f on 07a5fdb34)

Read-only re-review: privacy and security first. Earlier review: `lv-bisect` the file review-735-builds-2026-12-17 of the lv-bisect tree, section B.
Lines are of the files at 007a5f03f: `053` = `src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/053_Fight_Share.lua`,
`026` = `.../misc_scripts/026_Fight_Log.lua`.

**Method.** Three of our recorded logs (`kb/raw/logs/ours/2026-10-27_112717_Tabethys.log`, `2026-10-12_201153_Tabethys.log`,
`2026-11-11_101431_Mizik.log`) went through the REAL 026 and 053 (Lua 5.1, lupa) in three ways:
`l2` = the file as recorded, no `C` mark (the second layer alone); `before` = replayed row by row through `F.onLine`/`F.onSent` with the
clock and a 2 s flush, and a synthetic gmcp `Comm.Channel.Text` BEFORE each channel, tell or say row (every second one ANSI-coloured);
`late` = the same, with the gmcp 3.5 s AFTER the row. `l2` was also run over all 26 logs in `kb/raw/logs/ours`. Then 12 synthetic
adversarial cases (split message with late gmcp, coloured line, names holding a speech word, emotes, a long quote, a prompt between
pieces, our command echoes) and a late-answer probe. Survivors were classed by regex and by reading a random sample of 120 rare rows.
Test run: `tools/run_lua_tests.py src_new/tests/test_fight_share.lua`: `Passed: 38  Failed: 0  Total: 38`.

### Surviving rows by class (OURS, this run)

| Log | mode | kept | chat | LEVI echo | queue echo (our command text) | SSC/curing echo | target/party echo |
|---|---|---|---|---|---|---|---|
| 2026-10-27_112717_Tabethys | l2, before, late | 8389 | 0 | 0 | 80 | 609 | 153 |
| 2026-10-12_201153_Tabethys | l2, before, late | 366 | 0 | 0 | 0 | 5 | 0 |
| 2026-11-11_101431_Mizik | l2 / before / late | 7055 / 7014 / 6967 | 0 | 0 | 6 | 35 | 168 / 160 / 156 |
| all 26 logs | l2 | 85837 | 0 | 0 | 162 | 4747 (+8 parry) | 1709 |

Chat: no surviving row with a quote, a `(Channel):` head, or a verb of speech, in any mode. The second layer alone already removes every
channel, tell and say row of our logs; the `C` marks add nothing there. The token is in none of the bodies or kept rows written in this run, all modes and all 26 logs (grep of the token).
Not one LEVI echo row: the recorder's `^` trigger sees only game lines.

### Findings

1. **HIGH, privacy: the game's echo of our queued commands is uploaded.** `053:297-307` (`echoOfUs`) drops only `[System]`/`[Curing]`
   lines and rows that contain a whole `>` row; the game's `<command> was added to your <x> queue.` holds the command without the
   `queue add <q>` prefix, so it never matches. Case: `kb/raw/logs/ours/2026-11-03_081009_Froedine.log:3109` `combo Lauryyn risingkick torso
   livestrike ruku torso was added to your equilibrium queue.`; `2026-11-02_122916_Antoninus.log:2532` `mind crush Titonus was added ...`;
   synthetic case E kept it with the `>` row present. CONFIRMED. Fix: drop `was added to your .- queue%.$` (026:736 already parses it).
2. **HIGH, privacy: our curing and parry settings are uploaded.** The game's confirmations of our SSC commands are not in `echoOfUs`:
   `2026-10-27_112717_Tabethys.log:3922` `You will now cure using the knights set.`; `2026-11-11_101431_Mizik.log:236` `You have set the
   'rebounding' defence to the 0 priority.`; `2026-10-27_135412_Tabethys.log:938` `You will now attempt to parry attacks to your right leg.`;
   thresholds (`Health curing threshold set to 70%.`). They show which curingset we switch to against each class and when we drop
   rebounding: the strategy a shared log should not give away. CONFIRMED. Fix: drop `^You have set the '.-' %a+ to the %-?%d+ priority%.$`,
   `^You may not set a priority`, `^All your %a+ priorities have been reset`, `^You will now `, `curing threshold set to`, `^Curing %a+%.$`,
   `^Curing aids:` in `echoOfUs`.
3. **MEDIUM: a late answer can still be filed under another log.** `053:582-585` forgets `st.late` after `S.LATE_WAIT` (600 s) at the next
   Share, and `053:628` takes `st.inflight or st.late`. Probe (case L): X times out, 601 s later Y is shared, X's answer comes: the index
   row has `file` = Y's log and `paste_id` X's; Y's own answer finds no job and is dropped, so Y's paste is public, unlisted and cannot be
   deleted from `fightlog shared`. CONFIRMED (synthetic). Whether Mudlet's `postHTTP` can answer after 600 s is UNVERIFIED. Fix: put a
   per-job nonce in the URL (`S.CREATE_URL .. "?j=" .. n`) and match the answer's URL exactly (UNVERIFIED that the server ignores the query),
   or never expire `st.late` without an answer and add `fightlog shared reset`.
4. **LOW, privacy, UNVERIFIED in the game: unquoted talk with no gmcp passes the second layer.** Case B3 `Sadey: SECRETB3 hold the gate`
   (the shape the 053 tests use for gmcp text) and case D, a custom EMOTE with words (`Sadey motions toward the gate, mouthing ...`), are
   kept without a gmcp mark; with one (case B2, D2) they go. None seen in the 26 logs. Whether Achaea sends `Comm.Channel.Text` for EMOTE
   is not checked: a live-check row. Fix: drop `^[%u][%a' %-]-: ` rows outside a small allowlist; check EMOTE gmcp live.
5. **LOW: an open quote longer than 8 rows, or a comma head followed by more than 2 rows, leaks a row.** `053:321-333`: case G kept
   `SECRETG9`, case K kept `SECRETK3`. Needs a server wrap, which `CONFIG SCREENWIDTH 0` removes. Fix: keep a quote open until it closes
   (bounded by count of rows, not 8), and the comma head until a prompt.
6. **LOW: echoes of our target and party commands stay** (`Your target is now: Tharonus (an adventurer)`,
   `2026-11-11_101431_Mizik.log:231`; `X is already an enemy.`): 1709 rows over 26 logs (OURS, this run). The target is visible in the fight
   anyway. Fix: add those three sentences to `echoOfUs` if they should go.
7. **LOW, data quality: over-drop of fight rows.** (a) `053:314` + `echoOfUs` match a sent command as a substring: `st akri` is in
   `against akri`, `follow tabethys` in every `You follow Tabethys ...`; 71 such rows in Mizik `l2` (OURS). (b) `026` `belongs()` marks
   every row that holds a called name (`(Party): ... "Tharonus."`) within HOLD/TALK_FOR: Mizik keeps 41 fewer rows with marks before and 88
   fewer with late marks than `l2` (OURS), room descriptions and `Tharonus buckles under an unseen blow.` among them. Privacy-safe. Fix:
   match a sent command as the whole row or at word bounds; mark only rows whose bare text is at least 12 characters or contains the body.
8. **INFO, recorder (026): no loss, no reorder.** The replay kept 10039 game rows of 10039 (Tabethys 10-27), 0 rows out of time order, and
   every `C` row stands right before a `|` or `P` row. Two edges, PLAUSIBLE: `s.tm` has holes at the header rows, so `table.insert(s.tm, ...)`
   (`026:853`) shifts nothing and misaligns the times that the HOLD window reads (the file is not affected); and an insert into rows that a
   refused write already put half on disk makes the `torn` compare (`026:244-248`) fail and writes the buffer again (duplicate rows, no
   loss). Back-marking reaches only unflushed rows (`F.TICK` 2 s is less than `W.HOLD` 3 s), so a late mark is partial; the second layer
   covers it (case A: all three pieces of a split party message dropped with the gmcp 3.5 s late).
9. **Checked, no defect.** Tools: with `C` rows inserted into the Tabethys 10-27 log, `tools/pvp_scorecard.py --json` gives the same output
   and `tools/kb_timing.py --score` differs only in row numbers; `tools/fightlog_import.py` counts kinds; `opponent_live.py` and
   `kb_attack_map.py` skip unknown kinds (read). the tool fight_corpus does not exist in this tree. Token: used only in `headers()`
   (`053:545-547`); every echo goes through `say()` and `scrub()`; a body holding it is refused (`053:590`); `fightlog token paste` keeps it out
   of the command line; no folder under the profile is used (`053:83-90`). Upload: the one `postHTTP` (`053:597`) is reached only from
   `S.share`, only from `S.click('share')` (`053:684`, the link at `053:697`). Delete: unchanged since section B item 7 (anchored name pattern,
   fight header required, refused while recording).

### Verdict

**FIX FIRST.** Chat no longer reaches the paste in any of our logs (0 rows, OURS), and the token, the click and Delete hold. But our own
commands do: the queue echo carries the command text (finding 1) and the SSC/parry confirmations carry our curing plan (finding 2). Both
are a few patterns in `echoOfUs`, with a test row each from the lines above. Finding 3 is worth the same release.

Not covered: the live game (gmcp order, EMOTE gmcp, `postHTTP` time-out), Linux and macOS paths, the full `tools/ci_local.py`.

## Independent check (commit 32b7df10e, 2026-12-17)

Own harness (not reused): the real `053_Fight_Share.lua` loaded under Lua 5.1 (lupa), `S.read` run over all 26 logs of `kb/raw/logs/ours`
(none holds a `C` row, so the second layer carries everything), then every uploaded row classified by my own regexes, broader than the
script's. Counts are OURS. Rows: 101,137 read, 79,106 uploaded, 22,031 dropped (4,847 `(..)` channel, 1,604 quote, 283 talk verb, 960
`Name:` words, 7,170 `[System]`/`[Curing]`, 7,167 other echo families). So the cleaner is exercised by real chat and real echoes.

**Real logs, per class, over the 26 logs (pass mark 0):**

| Class | Raw regex hits | After reading each hit | Survivors |
|---|---|---|---|
| (a) chat / anyone's words | 1,298 | all game text: 1,163 `Balance used:` / `Equilibrium used:` / `Health lost:` / `Syntax:` / `Primary:` rows (the script's own COLON_OK), 135 "cry" lines ("cries aloud his renunciation", "You cry out in pain") | 0 |
| (b) echoes of our commands/settings | 636 word-bound command hits + 451 config-word hits | game prose only ("You purge every drop of venom", "You have the following defences:", room text). With sent commands matched whole and multi-word at word bounds: 0. Strict config patterns (queue, priorit, threshold, You will now, Your target is now, enem, ally, set the '): 0 | 0 |
| (c) our bracket tags | 18 | `[Rage]: +0.2. Total: 0.2` is the GAME's line (gagged by `triggers/.../006_GAG.lua:52`), not ours; no (LEVI)/[Levi]/[V3]/(MNEM) row | 0 |
| (d) token-like strings (20+ chars) | 44 | all dash/plus rulers (`-----`, `+-Vitals---+`); none has letters and digits mixed | 0 |

Also 0 in the 79,106 rows: any `"`, backtick or curly double quote, any row opening `(`, any `http`/`@` string, any `You say/tell/ask`.
Single-quoted text does survive in 58 rows, all scripted game lines: `'shhhiiiinnngggt!'`, `'THUMP.'`, `'swish'`,
"Ficus utters, 'Gibblug... gibblug... gibb...'" (a fixed death line), "bellows a single contempt-laden name: 'Kushy'" (ability text). No player words.

**Adversarial probes of my own (rows through the real `S.clean`; token through the real `S.share` with a stub `postHTTP`):**

| Class | Probes | Dropped | Survived (what) |
|---|---|---|---|
| (a) chat | 35 | 22 | `utters '...'` (verb not in TALK_WORDS), `[Ada]: hi`, `  (Party): ` with a leading space, ESC-colour before `(City)`, `Ada1: x`, `ada: x`, curly single quotes, full-width quotes, `murmurs ...` (no quote, unlisted verb) |
| (b) own echoes | 34 | 20 | `[SYSTEM]:` / `[system]:` / `[curing]` in other case, "Curing priorities reset", "You are now parrying the left leg.", "Priority for asthma set to 3.", "Curing threshold set to 70%.", "Ada is now your target.", "Ada has been added as an ally.", auto-sip and auto-curing wordings |
| (c) our tags | 34 | 8 | every `[Levi]`, `[LEVI]`, `[V3]`, `[Mnem]`, `[Why]`, `[Ataxia]`, `[Basher]`, `[GMCP]`, `[SSC]` ... row (only `(..)` openings are dropped) |
| (d) token | 12 text forms x 2 row kinds | 6 blocked (verbatim, `Bearer`, `token=`, in `|` and `P` rows) | upper/lower-case, split, prefix, reversed, base64 forms are NOT caught (no realistic route into a game row; low) |

A `C` mark is honoured end to end (marked row and the sent `>` row gone, game rows kept). A verbatim token in any row makes `S.share` refuse
before `postHTTP` (`scrub(body) ~= body`).

**Reading.** On the 26 real logs: 0 in (a)-(d). The adversarial survivors are not reachable from the logs we have, but they show how
the layers are built: (a) a verb list and double quotes, (b) exact English wordings, (c) no tag rule at all. (c) is safe only because the
recorder (`026`, `tempRegexTrigger("^")`) sees game lines and never our `cecho`; a test that breaks that premise would let `[Levi]` text through.
Not a privacy fault today: the title carries our character name and the opponent's (`S.title`), and the rows carry other players' names
(public game text; the maintainer's call that the paste is shared).

Hardening (not blocking): drop a row that opens with `%s*[%[<{(]` then a tag word or `(..)`; drop `[System]`/`[Curing]` case-insensitively
and with leading blanks; treat `'...'` after a talk-like verb and curly/full-width quotes as quotes; add `utters murmurs bellows hisses rasps`
to TALK_WORDS.

**Verdict: SHIP** for the 26 logs and the stated pass mark (0 in (a)-(d)). Not covered: the live game (gmcp `C` marks, free-form EMOTE text,
which stays by design), logs recorded after 2026-12-02, Linux paths, `tools/ci_local.py`.
