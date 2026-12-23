# Review of b1bfb019c (33 own logs filed, corpus pages regenerated), 2026-12-17

Reviewer: one tier-2 reviewer, tests-and-tools checklist. Read-only except this note. Verdict: FIX FIRST (two stamp defects, one hold).

1. HIGH - five stamps point at the wrong clocks.md row. `kb_sim.GAP_MIN/P10/MEDIAN/P90` and `kb_sim.BASE_ENV.gapSd` cite
   `kb/mechanics/clocks.md:331`. The regeneration inserted rows above it: line 331 is now the Engage row, the DSTAB "all" row is
   `clocks.md:349` (n=209). The gate passed because it hashes whatever is at line 331, so the new sha stamps the wrong passage.
   The values do hold at :349 (1.54 / 1.73 / 1.83 / 3.10, 78% within 0.25 s). Fix: change the five `sources` to `:349`, re-stamp,
   and correct the note "(n=202)" on `kb_sim.GAP_MIN` to 209.
2. HIGH - `opponent_model.react.fallback` should be HELD (MODEL/UNCHECKED), not re-stamped as "matches scripted 0.145". Pool of 31:
   13 values (42%) are one Runewarden, Arcturus, one log (median 0.101); the rest are 10 curers with 1-4 values each, including
   Magi curers at 5.2 s and 47 s (landing-to-eat with waits, not reactions). Median of curer medians is about 0.21, p90 8.84.
   The Learner does gate on "eat channel idle > 2.5 s" (opponent_model.py:886-889), which only approximates "his eat balance was up"
   (herb balance, unseen eats, and a cure that needs another affliction first all remain). The PM's measure-only-with-eat-balance-up
   decision is not met. Note that `corpus_react()` reads corpus.json at run time, so the sims already use 0.14 (was 1.603):
   the stamp changes only the record. Stamp with a note: MODEL, UNCHECKED, 1 log = 42% of n, per-curer median ~0.21; or hold until a
   second opponent has >= 5 values.
3. MEDIUM - the stamp text "gap/clocks medians unchanged" is not true. `clock.rebounding` went n 782 -> 1112 and from usable:true to
   usable:false (p90-p10 0.205 > 0.2), so it is now swept 8.416-8.621 (median 8.494, model 8.49 is inside). The Tree median moved
   13.96 -> 13.97 (the golden's 16.04 -> 16.05 follows from it). No consumer hard-codes 13.96/13.97. Reword the stamps; the model
   choices stand. `rebound_up` is tagged as a usable median in apostate/bard params.json: tag it "swept" in a later pass.
4. LOW - `apostate_sim.lockout_salt` cites `rules.json:787-806`; clock.salt now starts at 793, so the range holds the tail of
   rebounding and ends before salt's last six lines (median 9.313 still inside). Move to 793-812.
5. The FITNESS stamps (`lockout_fitness` x2, `kb_sim.BASE_ENV.lockout`): confirmed. Median 9.81 -> 9.89, n=6 not usable, model 9.81
   inside swept 9.06-10.04 (clocks.md:40, rules.json:671-690).
6. Tests: both constants are literals, and the tests still fail on a behaviour break (the golden is a whole-engine output) and stay
   green on a refactor. Weakness, not a blocker: they pin corpus data, so every filing will move them. Commit message names only
   FITNESS; the golden also changed Tree (16.04 -> 16.05) and every FIT column (+0.08). Both test files ran green here (56 and 110).
7. Privacy: clean. In the 33 files, no URL, e-mail, password, token, key or phone number (word-bounded grep); `check_secrets.py`:
   clean. 2,661 chat/tell rows, allowed for ours/. NOTE: `.claude/classes/runewarden.md:1366` says the Arcturus log "is not in git:
   it holds chat"; it is now filed (2026-12-16_085948_Arcturus.log). Correct that sentence. Real-person names in chat: not checkable by grep.
