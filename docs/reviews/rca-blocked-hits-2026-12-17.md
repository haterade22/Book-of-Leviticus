# Root causes: the next-line link of commit f5438a44d (blocked hits), 2026-12-17

For the next refresh of the checklists. The change was the branch `blocked-hits`, commit f5438a44d: every give of the
target tracker (`ataxia/017`, `tarAffed` and six siblings) arms a `tempLineTrigger(1, 1, ...)`; a block line
(`ataxia_BLOCK_LINES`) on the next line takes the give back. The deep review before the push (tier 1: state, triggers,
commands + saved-data, tests-and-tools; outside: Gemini, Codex, Kimi, Grok) found the fault below. One refuter could
not refute it. It is in the code (CONFIRMED); the game line order that triggers it has no capture yet (PLAUSIBLE). It
did not reach a player: the branch was not pushed when the review ran.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH (game order PLAUSIBLE) | The link watches the line after the line on which the give RAN, and treats a block there as a block of that give (`017_Affliction_Management.lua:231`, `tempLineTrigger(1, 1, function() giveLinkLine(rec, line) end)`). Two kinds of line break that premise. (a) A multiline trigger that reads the line after its hit line and gives on THAT line (`snb/001_SnB_slice_no_limb.lua`, `double_slash/001`, `594`-`599`, `613`-`631`, `blade_dance/*`: hit line + `^.*$`, `tarAffed` on line 2 after it checked line 2 is no block) arms the link on line 3, which can be the block line of the NEXT attack of the round: a landed affliction of attack 1 is taken back. (b) A miss, a "You are prevented ... shield" refusal and a curse ward REPLACE an attack line; when blade 1 lands on its own line and blade 2's line is `You lash out at Ada with X, but miss.`, the link of blade 1 (and `double_slash/007`'s own stamp, which reads the same `pendingGive`) takes back blade 1's landing. The state reviewer reproduced (b) in the test harness with the real trigger bodies (`paralysis P 0` after a landed swing) | The design note in 017 states the premise ("a block line THERE belongs to the hit that gave") and the tests built every case from it: each test gives on the hit line itself and puts the block line right after it. No test gives on line 2 of a multiline trigger, and none has a round of two attacks. The census (`tools/blocked_hits_census.py`) counts give sites and block rows; it does not ask on which line a site gives, nor whether a row is a line that replaces an attack line | Fixed in the fix round of 2026-12-18 on the same branch, as proposed: `ataxia_outcomeLine` (each live multiline trigger that gives calls it; the gate `blocked-hits` fails one that does not), the `inplace` rows, and the tests named below (each fails on f5438a44d and on its own break-back). Proposed then: (1) a give made by a trigger that already read its outcome line (the multiline triggers above) arms no link (`ataxiaTemp.giveNoLink`, as `paAff` does), and stamps its block itself when line 2 is a block; (2) rows that replace an attack line (`miss`, the "You are prevented" shield row, `curseward`) get a flag `inplace = true`: they stamp, and take nothing back, from the link or from their own trigger. Tests: a two-attack round where attack 1 lands and attack 2 is missed or parried keeps attack 1; a multiline give on line 2 followed by a block on line 3 keeps it. Live check: an unsubstituted log of our two-blade round where only blade 2 misses, and an SnB slice that lands followed by a dodged or parried second attack (`docs/live-checks.md`) |

## Why each checklist missed this

The checklists did not miss it: `state.md` (its check 2, "what else prints the line") and `triggers.md` (which line each
class gives on) both found part (b), and the outside reviewers Gemini and Codex found part (a). What missed it was the
builder's own test plan, and the census gate.

- `tests-and-tools.md` read the new test and found four guards that no test breaks (the age limit, the same-line guard,
  `DEFENCE_GIVES`, the merge of two gives on one line). It did not ask whether the test's fixtures reach the line order
  that the client meets: every fixture gives on the hit line. The check could ask: for a mechanism keyed to "the next
  line", does a test give from a multiline trigger and from a round of two attacks?
- `triggers.md` asked which line each class gives on, and answered it for the single-line knight swings; part (a) needed
  the same question for the multiline triggers that read their outcome on line 2.
- The premise was written as a fact in the design note with no capture of a two-attack round behind it. `kb/README.md`
  rule: a premise that code acts on needs a SOURCE row; here none existed, and no check asked for one.

## Re-review of the fix round e16313a51 (tier 1, 2026-12-17)

One reviewer (Opus) read the diff, the code and the tests in a copy of e16313a51. Outside, blind first pass: Codex gpt-6-astra
(8 claims; each one was checked at its line below). Lua suite in the copy: `test_blocked_hits_2026_12_18.lua` 32 of 32 pass; the full suite
has 3 failures in `test_shaman_wave_b2.lua`. The same 3 fail at f5438a44d, so this commit did not cause them. `blocked_hits_census.py --check`: 0 faults.
Break-backs: removing `inplace` from the `You lash out ... but miss.` row makes HIGH 1 (b) fail. Removing the
`v3Changes` count in 007 makes MEDIUM 2 fail.

| Earlier finding | Result | Where |
|---|---|---|
| HIGH 1 (a) multiline gives | PARTLY | Fixed for triggers that give without moving the cursor. NOT fixed for the 11 live triggers that call `moveCursor(0, getLineNumber()-1)` between `ataxia_outcomeLine` and `tarAffed` (503, 517-525, 550). `lineKey` (017:170) reads `getLineNumber()`, which is the user cursor's line, so `outcomeKey ~= key`, a link is armed and a parry on line 3 takes the landed weave back. A test in the copy with the real 519 body and a cursor-moving `moveCursor` fails (`Expected 1 but got 0`). Codex found the same |
| HIGH 1 (b) in-place rows | FIXED | 017:402; break-back fails the test |
| MEDIUM 2 cure on the block line | FIXED, with a new defect (N2) | 017:308 |
| MEDIUM 3 per-record snapshot | FIXED live; offline PARTLY (N4) | 014:861, 014:887 |
| MEDIUM 4 per-piece accounting | FIXED for one round (test). With two rounds in flight the serial picks the newest round, not the one that was answered (012:827-830): no worse than f5438a44d, LOW | 012 |
| MEDIUM 5 Psion weave blocks | PARTLY: a block on line 2 now gives nothing. The landed weave still has the cursor fault of 1 (a). Any in-place kind on line 2 also drops a landed weave (N5) | 517-525 |
| MEDIUM 6 clock remainder | FIXED (test) | 017:286 |
| MEDIUM 7 tests and census | PARTLY: `gameMulti` (test:109) runs the body without matching the patterns, and the `getLineNumber` mock ignores `moveCursor`, so 1 (a) above went unseen. The census requires `ataxia_outcomeLine` in every live multiline trigger that gives, even when its last pattern is the HIT line (N1) | tools/blocked_hits_census.py stamp_table |

New findings:

| # | Severity | Finding | Fix |
|---|---|---|---|
| N1 | MEDIUM (CONFIRMED in the harness) | `composition/009_Dstab_Venom_-_Jab.lua:47` (and `misc/006_Burrowed.lua`) call `ataxia_outcomeLine()`, but their last pattern is the hit line (`^You viciously jab .+ into \w+\.$`). The give arms no link, so `The attack rebounds back onto you!` on the next line leaves the venom given. A test in the copy fails (`Expected 0 but got 1`) and passes without the call. This is a regression against f5438a44d | Remove the call from 009 and 006. Let the census exempt a trigger whose last pattern is the hit line (a marker comment) |
| N2 | MEDIUM (CONFIRMED by code) | `007:1202` counts every `syncToOldSystemV3()`, including a call that changes nothing. `443_Nausea_Lost_-_Parry` runs `erAff("nausea")` on EVERY parry of the target, and `removeAffV3` (007:453) syncs without a condition. So every parry take-back fails the check at 017:308 and drops to the fallback, and a partial belief that the blocked hit raised (0.5 to 1.0) stays certain | Compare a hash of the branches, simple affs and burning (as at `hashAffsV3`) at `v3After` with the hash now, instead of a call count |
| N3 | MEDIUM (PLAUSIBLE; fix with 1 (a)) | `lineKey` depends on the cursor (017:170) | Key on `getLastLineNumber("main")` or on the processed `line` and its epoch, not on `getLineNumber()` |
| N4 | LOW (CONFIRMED in the harness) | A block line whose own trigger stamps it (274 rebound) raises `tar blocked` TWICE when the link fires after it: `took=0 new=true`, then `took=1 new=false`. 026 writes two `!tar` rows, and `tools/opponent_live.py:87` replays both, so `blocked:rebounding` is counted twice offline. f5438a44d raised once | Pass `isNew` into the 026 row, and have the replay skip a row that is not new |
| N5 | LOW (PLAUSIBLE) | `ataxia_outcomeLine` (017:399) returns in-place kinds too, and 517-525 drop the weave on any kind. An in-place line is the NEXT attack's, so a landed weave is lost | Return nil for `row.inplace` (still stamp it) |
| N6 | LOW | `tools/opponent_model.py:533-540` takes back the latest give of that aff within 1 s and does not check that its row comes before the block row. A later real landing with the same time can go instead. `tools/pvp_scorecard.py:503-506` discards an aff that was held before the blocked give | Require `gives[i]["row"] < block row`, and keep a held aff in the scorecard |
| N7 | LOW | A no-link give leaves `ataxiaTemp.giveRec` set to the previous record, so its `tar afflicted` carries that record's id (012 `onAfflicted`, 014 `onGive`). Harmless unless that record is blocked in the same window | Clear the id, or pass the give's own id with the event |

Checked and clean: no `isActive` change in the diff (no trigger that was off is now on). `ataxiaTemp` growth is bounded: 20 names
x 20 stamps, `openGives` emptied by each link, one deadline per affliction. The in-place rows never record a real hit as
blocked in `ataxia_attackOutcome` (a landing is checked first; test HIGH 1 (b)).

The known limit (a DSTAB reflection after prick 2 stays given) is ACCEPTABLE. A reflection takes the first attack
(serpent/001 comment, Mycen.log:8426-8432), so "prick 1 lands, prick 2 is reflected" needs a reflection to appear between the
two pricks. f5438a44d would have taken back both venoms there. It is not in `docs/live-checks.md` yet: add a row.

Verdict: FIX FIRST (1 (a) for the cursor-moving triggers, N1, N2; N3 is the fix of 1 (a)). The LOWs can follow.

## Fix of the re-review (2026-12-18)

1 (a)/N3: `lineKey` keys on `getLastLineNumber("main")`; the test harness's `getLineNumber` follows `moveCursor`, and the
real 519 body runs through its real patterns (`gameMulti` matches each pattern). N1: the calls are gone from
composition/009 and misc/006, which carry the marker `-- blocked-hits: gives on its hit line`; the census accepts the
marker, and fails a marked trigger that also calls `ataxia_outcomeLine`. N2: a fingerprint of V3's belief replaces the
sync count (007 is back as it was). N4: a trigger of the block line that stamps before the link does the link's work, so
one block line is one event. N5: `ataxia_outcomeLine` returns nil for an in-place line. N6: the offline take-back needs the
give's row before the block row; the scorecard keeps an affliction held before the blocked give. N7: a no-link give
clears `ataxiaTemp.giveRec`. Each has a test that fails at e16313a51 and on its own break-back. The known limit is live
check 621. The 3 failures of `test_shaman_wave_b2.lua` are not order-dependent: its coagulation-refusal block lists the
triggers with `git ls-files`, which finds nothing outside a git checkout (reproduced in a plain copy of `src_new/`: 37 of
40, the same 3; 40 of 40 in the worktree, alone and in the full suite). The test is on origin/main (9b1395351); not this
branch's.

## Third review of 49a17f3a9 (tier 1, 2026-12-17)

One reviewer (Opus) read the diff and the code, and ran the tests in a copy of 49a17f3a9. Outside, blind
first pass: Codex gpt-6-astra (3 claims and 2 notes). Each claim was checked at its line below. In the worktree, the committed test file
gives `Passed: 42  Failed: 0  Total: 42`, `tools/ci_local.py --quick` gives `24 PASS, 0 FAIL, 0 NOT RUN`, and `blocked_hits_census.py --check`
gives `0 faults`. The tool tests (`test_blocked_hits_census`, `test_opponent_model`, `test_pvp_scorecard`) give `66 passed`.

What Mudlet does (SOURCE: Mudlet `development` branch, https://github.com/Mudlet/Mudlet/blob/development/src/TBuffer.cpp and .../src/TConsoleModel.cpp, read 2026-12-17; the
installed client's version was not checked). The triggers of a game line run once, right after that line is committed,
with `lineIndex = lineBuffer.size() - 1` (TBuffer.cpp:3058, :3115). `getLastLineNumber` is `buffer.size() - 1`
(TBuffer.cpp:1263-1268). So at the START of a trigger pass, `getLastLineNumber("main")` is the line being processed.
During the pass, though, script output goes into the buffer at once. In trigger mode `TBuffer::append()` writes into the
trigger's line, and a `\n` opens a new line (TConsoleModel.cpp:495-498). The echo of a `send()` is appended as a line of
its own (`printCommand`, TConsoleModel.cpp:397-410). Each `cecho("\n...")`, `ataxiaEcho`/`leviEcho`
(047_Style.lua:149) and each echoed send inside the pass raises the number. Two calls in one pass can therefore read two
different numbers for one game line. The old key, `getLineNumber()`, did not have this fault, but `moveCursor` moved it.

| Earlier finding | Result | Where |
|---|---|---|
| HIGH 1 (a) / N3 line key | PARTLY. The `moveCursor` route is fixed: break-back 1 (`pcall(getLineNumber)` in `lineNo`) fails exactly the N3 test. A new route is open: an echo or an echoed send between `ataxia_outcomeLine` and a later give of the same pass (R3-1) | 017:172-181 |
| MEDIUM 7 harness | PARTLY. The patterns are real and the cursor is modelled. The buffer growth from echoes is not: `world()` sets `cecho` and `ataxiaEcho` to no-ops (test:148-149). And `REBOUND_FILES = {274, 007}` is the reverse of Mudlet's order: 007_Hit_Dodged sits under `leviticus > Ataxia > Combat/Aff Tracking`, 274 under `leviticus > LeviAtax > Leviticus > BM`, and `Ataxia` comes before `LeviAtax` in `src_new/triggers/_groups.yaml` | test:141, :148 |
| N1 hit-line marker | FIXED. composition/009 and misc/006 carry the marker and no call; the census accepts the marker and fails a marked trigger that calls `ataxia_outcomeLine` (unit test). 0 faults | census `HIT_LAST` |
| N2 fingerprint | FIXED. Break-back 2 (the fingerprint never matches) fails 3 tests, N2 among them. The fingerprint covers every field that `v3Restore` writes: a branch holds only `affs` and `prob` (007:536, 618, 691), and `simpleAffsV3`/`targetDefensesV3` hold `true` or nil (007:343, 422). Cost: 0.94 ms a call at the 300-branch cap (007:78), 0.012 ms at 8 branches (lupa Lua 5.1, this machine), once in each `giveEnd` (017:337). Not material | 017:187-205 |
| N4 one event per block | PARTLY. Break-back 3 (`took == nil` branch off) fails the N4 test, link last. But in Mudlet's order (007 before 274), 007 echoes `[REBOUND] ... did not land` (007_Hit_Dodged body lines 18-19) after its stamp. 274 then stamps the same line under a new key, `new` is true, and a second event goes out. That happens on every DWC rebound after a swing that set `lastAffAdded` (R3-2) | 017:403, :427-428 |
| N5 in-place outcome nil | FIXED (017:458-459; test) | |
| N6 offline tools | opponent_model.py FIXED: the `row` keys exist (519, 569). pvp_scorecard.py PARTLY (R3-4) | |
| N7 giveRec | FIXED (017:283, 287; test) | |

New findings (R3-1 to R3-3: CONFIRMED in a harness that models the buffer as above. Each case PASSES with the old `getLineNumber` key, so each is a regression of this commit's key):

| # | Severity | Finding | Case |
|---|---|---|---|
| R3-1 | MEDIUM (harness CONFIRMED; the Mudlet behaviour is SOURCE from the development branch, PLAUSIBLE for the installed version) | An outcome-line trigger that gives two afflictions in one pass loses `nolink` for the second one when anything prints a `\n` line between them. `tarAffed` calls `checkTargetLocks()` after each give (017:810), and that prints `cecho("\n"..toecho)` when a softlock first holds (curing/003:62, at most every 15 s). The second give's key is `N+1|text`, not `outcomeKey` (`N|text`), so it arms a link, and a parry of the NEXT attack on line 3 takes back a landing. This is the harm of HIGH 1 (a), at the moment a lock forms. Same shape: Serpent 001 DSTAB (`tarAffed(aff1)`, then `tarAffed(aff2)`, body lines 67-68), double_slash/001-006 exploit (weariness, then paranoia), blade_dance, 517/523 | `double_slash/001_Swing` with exploit; the lock echo after the first give; then `Ada parries the attack with a deft manoeuvre.`: paranoia 1 -> 0 (test R3-A, `Expected 1 but got 0`) |
| R3-2 | LOW (N4 reopened; Codex claim 1, CONFIRMED in the harness in Mudlet's order) | One rebound line gives two stamps and two `tar blocked` events: 007 stamps and echoes, then 274 stamps under the new key. 014 counts `blocked:rebounding` twice, and 026 writes two `!tar` rows | Swing (curare or exploit), then `The attack rebounds back onto you!` with 007 before 274: `#ataxiaTemp.blocks.ada` = 2 (test R3-E, both venoms) |
| R3-3 | LOW | The same split also hits two gives on one single-line hit line with an echo between them: two records, two links, two events for one block (R3-B). And a lock echo in 274's own give, before 007 stamps (R3-C), does the same | R3-B: `Expected 1 but got 2` events; R3-C: 2 stamps |
| R3-4 | LOW (Codex claim 2, CONFIRMED by code) | `pvp_scorecard.py` `+tar` takes only the first affliction of a row: `aff_name` is the first token (388-389), while 026 writes a space-joined list (026:395-396). So `held_before` never records the second one, and a `!tar` row discards a weariness that was held before. That was an existing gap for `cur_tar`; the N6 fix inherits it | `+tar asthma`, `+tar weariness`, `+tar asthma weariness`, `!tar parry asthma weariness`: weariness is dropped |
| R3-5 | NIT (Codex claim 3, UNVERIFIED as reachable) | `%.9f` folds a weight change below 1e-9. No V3 update moves a weight that little: a cure, a branch or a prune moves it by a weight factor (007:536, 830, 1066) | none in the game |
| R3-6 | LOW (Codex note, PLAUSIBLE, not reproduced) | `deleteLine()` during a pass (tarZealHit, 017:561) lowers the number, so the next game line can reuse it. With identical text inside 0.05 s, two lines then share a key: the merge or the stamp dedupe joins them, which is the behaviour before f5438a44d (no take-back) | not reproduced |

Fix proposal (the fixer decides): a key that neither a cursor move nor buffer growth can change. One option is a line serial that ONE catch-all trigger at the top of the package's tree advances on every line, read by `lineKey`. Another is to read `getLastLineNumber` once per pass and cache it under the `line` text and epoch. The harness then models the buffer growth (`cecho`/`ataxiaEcho`/`leviEcho` with `\n` and an echoed `send` raise `lineNo`), and uses Mudlet's order (007 before 274) for the rebound line. Tests: R3-A, R3-B, R3-C, R3-E (their text is in this review's report).

(3) A normal round with no block: identical to before, in the parts a replay can reach. A replay of four of our logs (Aegoth 2026-11-12, Saibel 2026-11-07, Tabethys 2026-10-27, Xylarys 2026-11-23) ran in both trees: 599bdf099 (before f5438a44d) and 49a17f3a9. It used the real tracker and the real bodies of every live trigger that gives, erases, stamps or fills `envenomList` (403 triggers run; 165 off; 6 multiline triggers of another shape and 37 whose pattern or body the harness cannot read were left out). It followed our own target commands, and echoes raised the line number. On each game row the afflictions given and the tracked set were the same in both trees (`lines with different tracked set 0` in each log; gives 70, 89, 148 and 187 in both). The only additions were three `tar blocked` events, each on a block line (Tabethys rows 416 rebound, 6888 and 7053 shield beam): no extra event on any other row. Limits: no give of ours came right before a block line in these logs (the swing at Tabethys row 415 had no venom state in the replay), so the take-back itself was not exercised. `checkTargetLocks` was a no-op, so the lock-echo route of R3-1 was not run. The trigger order is the file path order, not Mudlet's. The harness tests above cover what the replay does not.

Verdict: FIX FIRST (R3-1, and R3-2 because it reopens N4 in the real order). The LOWs can follow.

## Fix of the third review (2026-12-18)

The line key is a count of GAME lines: `ataxiaTemp.gameLine`, advanced once per line by a catch-all trigger that is the first
of the package (`game_line_counter/001_Game_Line_Counter.lua`, its folder the first child of the root in `_groups.yaml`;
Muddler emits child folders before items). Our own output (a "\n" echo, an echoed send) runs no trigger, so it cannot move
the count (Mudlet `development`, TConsoleModel.cpp: `echo()`, `print()` and `printCommand()` only write the buffer; live check 622). The census gate `blocked-hits` fails when that folder is not first, the trigger
is off, its pattern misses a line, or its body does not count (unit test). R3-1, R3-2 and R3-3: the reviewer's cases R3-A to
R3-E are in `test_blocked_hits_2026_12_18.lua`; with the key of 49a17f3a9 they and 6 earlier cases fail (37 of 48), with the
counter all 48 pass. The harness now echoes into the line number (`cecho`, `ataxiaEcho`, `leviEcho`, an echoed `send`), runs
the counter first and every trigger in tree order (007 before 274). R3-4: `pvp_scorecard.py` reads every affliction of a
`+tar` row (unit test, fails on 49a17f3a9). Break-backs: a key on the cursor, a key on `getLastLineNumber`, a key on the text
alone, and a counter that does not count each fail a test or the gate. The no-block replay of the four logs (Aegoth, Saibel,
Tabethys, Xylarys), with the driver advancing the counter per game line, is identical in 599bdf099 and this tree: gives 148,
70, 187 and 89 in both, 0 lines with a different give or tracked set, 3 `tar blocked` events (Tabethys block lines only).

## Fourth review of 281ac3e55 (tier 1, 2026-12-17)

One reviewer (Opus) read the diff, 017 and the converter. It ran the tests in the worktree and break-backs in a copy of 281ac3e55.
Outside, blind first pass: Codex gpt-6-astra, 9 claims. Each claim was checked at its line below. In the worktree:
`test_blocked_hits_2026_12_18.lua` gives `Passed: 48  Failed: 0  Total: 48`. `blocked_hits_census.py --check` gives `0 faults`. The tool tests
(`test_blocked_hits_census`, `test_pvp_scorecard`, `test_opponent_model`) give `68 passed`, and `tools/ci_local.py --quick` gives
`24 PASS, 0 FAIL, 0 NOT RUN`.

**(1) Is the counter first?** In the package, yes. The converter drops `For Levi` and `leviticus` from a trigger's hierarchy
(convert_to_muddler.py:410-415, 424), so the counter's path is `Levi_Ataxia/Game Line Counter`. It unwraps the root (:468) and
emits a group's child groups before its items (:548, then :576-584). In the package built from main
(`LEVI-Achaea/muddler_project/build/Book_of_Leviticus.xml`, 2026-12-17 17:11), none of the 280 trigger groups has a folder after an item. The top
order is the `_groups.yaml` order (Ataxia, zData, LeviAtax), so the counter folder would be the first child of
`Book_of_Leviticus`. In Mudlet (SOURCE: the `development` branch of TTrigger.cpp and TriggerUnit.cpp, read 2026-12-17), a folder
with no pattern enters its children (`if (conditionMet || (mPatterns.empty()))`, then `enterChildren()`). The children are walked in
`*mpMyChildrenList` order, and the indexed walk only moves forward. After a package import, temporary triggers move to the end
of the root list (`reorderTriggersAfterPackageImport`). Other packages: only 017:174 reads `ataxiaTemp.gameLine` (no other match in
`src_new` outside the tests), so a trigger of another package that runs earlier changes nothing. The XML import order (document order =
child order) is PLAUSIBLE; it was not read in the source. The installed client's version is UNVERIFIED: Mudlet's MCP could not be reached.

**(2) Which lines count?** A `^` regex counts every line that gets a trigger pass. `match_perl` rejects only `rc < 0`, and the zero-length
group 0 runs the script (SOURCE, development). An empty line gets no pass: `processDataStream` starts with `if (data.isEmpty())` and
returns. No trigger runs on it, and no `tempLineTrigger` counts it either, so the counter and the next-line link see the same lines.
A GMCP update with no text makes no pass. `deleteLine` does not stop the pass (no check in the match path read). The counter runs
before our own `deleteLine` (tarZealHit) in any case, so R3-6 is gone by design. `feedTriggers` runs a pass ("as if it came from the
game", Mudlet manual, Miscellaneous Functions), so it counts. Our only callers are the `` `echo `` aliases (src_new/aliases/**/echo/*).
They are typed by hand, never called inside a pass, and nothing in `src_new` outside the tests calls `feedTriggers` from a trigger
or a script. Echoes run no trigger: in TConsoleModel.cpp, `echo()`, `print()` and `printCommand()` only write the buffer, and no
function there calls the trigger unit (SOURCE, development). The commit cites "the Mudlet manual" for this. The UI and Miscellaneous
manual pages read here state nothing either way: cite the source instead (R4-4). Prompt lines are a pass: PLAUSIBLE, not read.

**(3) Cost and the link.** The counter adds one compiled `^` match and one Lua call per line (not measured; small next to the 400-odd
live triggers). A line trigger counts its own `match()` calls (`if (--mStartOfLineDelta < 0)`), not other triggers. The counter does
not change which line `tempLineTrigger(1, 1)` sees.

**(4) Earlier findings.** HIGH 1 (a)/(b), MEDIUM 2, 3, 5, 6, 7, N1-N7, R3-1, R3-2, R3-3 and R3-4: FIXED. Each has a named test in the 48,
and the scorecard has a unit test. The open LOW of MEDIUM 4 (two rounds in flight) is unchanged. Break-backs in the copy (each restored and
compared with the commit):

| Break-back | Result |
|---|---|
| BB1 the counter does not count | 47 of 48 (MEDIUM 4 fails) + census FAULT "does not advance" |
| BB2 the counter folder second (after Ataxia) | 48 of 48 (the harness puts the counter first: test:157) + census FAULT "first folder ... is 'Ataxia'" |
| BB3 the key on the text alone | 47 of 48 (MEDIUM 4) |
| BB4 the counter pattern `You` | 34 of 48 + census FAULT "does not match every line" |
| BB5 the key of 49a17f3a9 (`getLastLineNumber`) | 37 of 48 (R3-A, R3-B, R3-C, R3-E x2, N4 x2 and 4 more), as the fix section says |

So the census, not the harness, guards the tree position (BB2). That is acceptable, because the census runs in CI (`blocked-hits`).

**(5) The no-block replay.** NOT RE-RUN. The driver is not in this tree, and no file with its output line exists under `E:/Temp/claude` or
the Achaea folder (searched for `.lua` and `.py`). The claim was read: it is the same claim as in the third review, with the
counter advanced by the driver. It stays the fixer's claim (UNVERIFIED by this review).

Findings (none above LOW):

| # | Severity | Finding | Case | Verdict |
|---|---|---|---|---|
| R4-1 | LOW (Codex 3; CONFIRMED by code, reach PLAUSIBLE) | With two copies installed (the updater's window before `removeOther`, 021_Auto_Update.lua:64, or the failed removal at :54, "each trigger fires twice"), each copy's counter adds 1 in the same pass. Copy A's gives and stamps carry key 2L-1 and copy B's carry 2L. With the old key, both copies shared one key and merged | An update in a fight: one swing gives two records, and one rebound takes back only the newer one | Accept. The state is already broken: every give and stamp fires twice, and the user is told so. No fix |
| R4-2 | LOW (Codex 9; CONFIRMED by code, reach UNVERIFIED) | `pvp_scorecard.py:501-503`: a `+tar` row that names one affliction twice sets `held_before[a]` to True on the second token | `+tar paralysis paralysis`, then `!tar parry paralysis paralysis`: paralysis stays held. 017 appends to `added` for each `affs` entry, so a duplicate in the call gives a duplicate (017:796) | Fix (tools only): set `held_before` once per affliction per row |
| R4-3 | LOW (Codex 7; CONFIRMED by code) | `counter_check` (blocked_hits_census.py:324-349) checks the first group's NAME and that the file at the fixed path is live, matches the control line and "", and contains the increment text. It does not check that the file's hierarchy resolves to that group, that it is the only (first) item of the folder, or that it is single-line | A `000_*.lua` added to that folder, or the counter's `hierarchy:` edited to `Ataxia`, passes the gate while the counter is not first | Fix: check the resolved hierarchy, one item in the folder, and `isMultiline: 'no'` |
| R4-4 | NIT | `001_Game_Line_Counter.lua:40` says "only the game's lines count". `feedTriggers` lines count too (the `` `echo `` aliases). The rca says "Mudlet manual" for echoes running no trigger, but no manual line read here says it | | Correct the comment and the citation (TConsoleModel.cpp, development) |

Refuted or no defect: Codex 1 (agrees: emit order correct). Codex 2: temporary triggers before the counter after a reinstall. Mudlet
development moves temporary triggers to the end after an import, a link lives one line, and the Serpent `snapped` trigger
(002_Serpent_Offense.lua:4340) gives nothing to 017's records. For an older client this is UNVERIFIED and at most LOW. Codex 4: an
empty line counts for neither the counter nor the link, which is consistent. Codex 5: `feedTriggers` counts as a line, and so does the
link (R4-4 for the comment). Codex 6: a give outside a pass reads the last line's key, the same as the old key. No regression, and
the one timer that gives (apo/003_BLOODWORMS.lua:28) is `isActive: 'no'`. Codex 8: true (BB2), and covered by the census.

Not covered: the installed Mudlet version and live order (live check 622), the XML import code, prompt lines, the replay (5).

Verdict: SHIP. R4-2, R4-3 and R4-4 are small follow-ups (tools, census and comment). They can go into this branch before the push, or later.
