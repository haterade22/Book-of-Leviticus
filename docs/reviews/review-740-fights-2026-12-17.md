# Review: the Arcturus and Veera fight fixes (2026-12-17)

One combined tier 1 review (read-only) of two branches. It covers code, tests and docs only, not the filed logs or the
regenerated `kb/` tables.

- **(A)** `lv-alchspar`, branch `alch-spar`: `5c681695f` (Alchemist asthma order vs paralysis; rebounding kept across
  the out-of-room reset; no lily drop while paralysed) and `e177dbd4c` (Serpent PINSHOT opener only against a runner).
- **(B)** `lv-veera`, branch `veera-spar`: `442729519` (Psion: asthma first from unweaving spirit 2 even over paralysis,
  FLURRY box and `killShield` from spirit 3; `tools/opponent_model.py` class from the result row; the fight-log header).

Reviewers: Claude (this file) and one outside model, Gemini (`gemini-4-neon-high`), as the blind first pass
(`docs/outside-models.md`). Its packet held the diffs and the questions, not Claude's findings. Claude read each Gemini
claim at its line (the section "Gemini's claims, checked" below).

## What was run (2026-12-17, this review)

The tests ran on a copy that holds A's tree (`e177dbd4c`) with B's code diff applied on top. Both bases already contain
main's changes to `001_Anti_Priorities.lua` (fx-def's Pariah, Bard and Tekura parts and the Magi wave's `AntiMagi`). Since
those bases, `git log` shows no change on main to that file.

| Check | Result row |
|---|---|
| `git merge-tree --write-tree origin/main e177dbd4c` and `... origin/main 442729519` and `... e177dbd4c 442729519` | No conflict in any `src_new/` or `tools/*.py` file. The conflicts are in `CHANGELOG.md` and the generated `kb/` pages only |
| `test_kill_alarms.lua` (A+B) | `Passed: 94  Failed: 0  Total: 94` |
| `test_glass_lily.lua` | `Passed: 12  Failed: 0  Total: 12` |
| `test_target_presence_lines.lua` | `Passed: 26  Failed: 0  Total: 26` |
| `test_serpent_spar_fixes.lua` | `Passed: 255  Failed: 0  Total: 255` |
| `test_opponent_model_live.lua` | `Passed: 51  Failed: 0  Total: 51` |
| `test_decision_log_stage4b_serpent_shikudo.lua` | `Passed: 47  Failed: 0  Total: 47` |
| `test_fight_log.lua` | `Passed: 19  Failed: 0  Total: 19` |
| `pytest tools/test_opponent_model.py` | `31 passed` |
| The whole Lua suite (A+B copy) | `Passed: 11659  Failed: 3  Total: 11662`. All 3 failures are in `test_shaman_wave_b2.lua`, which lists triggers with `git ls-files`, and the copy is not a git tree. The same file in `lv-alchspar` itself: `Passed: 40  Failed: 0  Total: 40` |

**Break-backs (each fix taken out in the copy, the test run again):**

| Fix taken out | Result |
|---|---|
| A1: the third argument `Algedonic.stackOf("kelp") >= 2` removed | `FAIL: Alchemist: phlegmatic 6+, the asthma order waits behind paralysis ...`, `Passed: 93  Failed: 1` |
| B: the new `spirit >= PSION_FLURRY_ASTHMA` branch disabled | `FAIL: FLURRY: from unweaving spirit two with asthma the asthma goes first, also over paralysis`, `Passed: 93  Failed: 1` |
| A2: `if n >= 1` made `if true` | 2 FAILs ("a target who never left ...", "no opponent model at all ..."), `Passed: 253  Failed: 2` |
| A1: the reset writes `rebounding = false` again | `FAIL: the out-of-room reset keeps a rebounding that we saw up ...`, `Passed: 25  Failed: 1` |
| A1: the lily paralysis guard removed | `FAIL: paralysed: no drop and nothing stamped ...`, `Passed: 11  Failed: 1` |

**Not run:** `tools/ci_local.py` on either branch (the owner's step before the push), the live game, and the CI run on main.

## Priority writes: restore and class sets

Neither diff adds a `curing priority` write, `ataxia_setAffPrio` or a curing-set write (no added line in the three diffs
matches them). The changes use only the `curing prioaff` slot (`ataxia_prioAff` / `Algedonic.prioWhile`). The game ends that
slot at the cure ("Temporarily prioritise an affliction until said affliction is cured", HELP CURING, quoted at
`001_Anti_Priorities.lua`:84 in B). A cure, a death (which clears the afflictions) and a full list therefore end it, as
before. So no global default can reach a class set through these changes. One path holds the slot longer (B-4 below).

## (A) alch-spar: findings

| # | Sev | Where | The finding, a case, the quoted line | Verdict |
|---|---|---|---|---|
| A-1 | MEDIUM | `CHANGELOG.md`:5 (at `e177dbd4c`) | **Two version problems before the release.** (a) The heading `## 2026-12-17 - v4.7.738: Serpent: the bow opener (PINSHOT) only against a runner` reuses a number that main already has: origin/main's CHANGELOG has `v4.7.738: Serpent: curare always first again` (:11) and `v4.7.739` (:5). (b) `5c681695f` changes shipped Lua (`001_Anti_Priorities.lua`:898, `003_TargetOutOfRoom.lua`:54, `024_Glass_Lily.lua`:107), but no CHANGELOG line names the Alchemist asthma order, the rebounding reset or the lily guard. | CONFIRMED. (a) is FIXED by `af875135a` (it removes the heading; the release writes the entry). (b) is open: the release entry must name all four changes |
| A-2 | MEDIUM | `014_Opponent_Model.lua`:852-856, `001_ataxia_Players_Update.lua`:82 | **"Runner" counts every `Room.RemovePlayer` of the targeted name, at any time, for ever.** `O.onLeft` adds 1 whenever the person we target leaves our room. That includes a walk out of a city room or the arena lobby while he is still our target, outside any fight. The count is saved (`O.record`) and never ages; `O.MAX_NAMES` drops only whole names. So after one such walk, every later fight with him opens with PINSHOT, which is the old `always` behaviour. The Magi leash reads the same event with a 180 s window (`mage/004_Magi_Offense.lua`:161 `leashMemory = 180`, :1219-1223). Case (constructed, not seen in a log): Arcturus walks out of the arena lobby once while targeted, and from then on each spar with him opens with a 2.8 s PINSHOT (OURS, the Arcturus page). What else sends RemovePlayer for him (his death, a logout, a hide or shroud) is UNVERIFIED: no log of ours records GMCP room rows. The harm is bounded, because the worst case is the behaviour before this commit. | PLAUSIBLE. Suggest: count a leave only inside a fight (opponent state with a recent `lastAt`), or age it as the leash does. Also a live check: what RemovePlayer arrives on his death and in the arena |
| A-3 | LOW | `014_Opponent_Model.lua`:844-849 | **`O.leaves` reads the saved count only when a session state already exists.** `O.state(name)` without `create` returns nil until a hook makes the state (`O.onLine` does on any line with his name, :1048). Then `leaves` is 0 though the file holds his leaves. `levi opponent` uses the fallback: `O.state(name) or (O.stored(name) and O.state(name, true))` (:1298). Case: a new session; we target him in a room where no line has named him yet (a target swap, no LOOK) and press `zz`, so no PINSHOT although he is a known runner. Usually a room line names him first. | PLAUSIBLE. Gemini rated it HIGH and CONFIRMED; I rate it LOW, because `O.onLine` makes the state on any game line that holds his name, before the first round in most rooms |
| A-4 | LOW | `serpent/002_Serpent_Offense.lua`:3109 | **The call into the opponent model is not guarded.** `local n = ataxiaOpponent and ataxiaOpponent.leaves and ataxiaOpponent.leaves(target) or 0` runs inside `buildRound`. The other offense sites use `pcall` (:3720 `pcall(ataxiaOpponent.confident, target)`). The model's own entries run in `O.guard`. An error in `O.store`/`O.carry` would kill the first round. `O.store` is defensive (:1119-1140), so no concrete throw was found. | PLAUSIBLE (consistency) |
| A-5 | LOW | `026_Fight_Log.lua`:494; `020_Setup_Wizard.lua`:854, :1163 | **The new setting is missing where `serpent attackfirst` is shown.** The fight-log header records `serpent attackfirst on/off`, but not `serpent opener`. A later reading of a log therefore cannot tell runner from always without the decision-log rows. The setup wizard lists attackfirst and its command, but not the opener. | CONFIRMED (gap, not a defect) |
| A-6 | LOW | `024_Glass_Lily.lua`:107 | **A silent guard.** `if not force and ... paralysis then return false end` gives no reason, on purpose (it runs on every prompt). The flying guard above it (:96-101) shows the pattern that the trap sheet wants: one echo, a flag, and the flag cleared. Paralysis comes and goes in a fight, so one echo per drop that is due would be enough. | CONFIRMED, by choice. Owner's call |
| A-7 | LOW | `003_TargetOutOfRoom.lua`:54 | **A believed rebounding is not always one that we saw.** The reset keeps `tAffs.rebounding == true`, and the Magi's `settarget` writes `tAffs.rebounding = true` as an assumption (`mage/006_Target_Priority.lua`:282). The kept value then lives until he comes back, however long that takes. HELP 13.7.1 says the aura lasts "until taken down by others or you act aggressively" (quoted in `kb/CONFLICTS.md` #102), and he can act aggressively in another room. Cost: one pre-empt round against a target that dropped it, against a DSTAB reflected into us. The trade favours the fix. | CONFIRMED. Ship; the comment "one that we saw" is slightly too strong. Gemini's point that `resetStatesV3()` runs after it and clears V3's rebounding does not change the Serpent round: it reads `haveAff("rebounding") or (tAffs and tAffs.rebounding) or Rebounding` (`serpent/002_Serpent_Offense.lua`:2462) |
| A-8 | LOW | `014_Opponent_Model.lua`:1210 | **A leave is saved only for a name with a cure line this session.** `O.save` writes a record only `if st.cures > 0 then`. A runner who leaves before any cure line of his is seen (and a walk-past name) keeps his count for the session only. The test reads `O.record(...)` directly (`test_opponent_model_live.lua`), not `O.save` and then a fresh session, so it does not see this. The CHANGELOG text "saved with his record" is true only after a cure line. It also limits A-2: a pure walk-past is not saved. | CONFIRMED (Gemini found it; I read the line). Say it in the entry, or save on a leave too |
| A-9 | LOW | `test_serpent_spar_fixes.lua` ("serpent.config.useBowOpener overrides ...") | **Part of the override test passes with the old code:** `true` and `"always"` are truthy, so the old `if serpent.config.useBowOpener` gives the same results. The override `useBowOpener = "never"` over a saved `always` is not tested. The two "never left" tests do fail without the fix (break-back above), so the change as a whole is covered. The wiring at `001_ataxia_Players_Update.lua`:82 and the alias `044_Serpent_Opener.lua` have no test. | CONFIRMED (Gemini), LOW |

**A1, the third argument.** `Algedonic.prioWhile(aff, on, yields)` (`001_Anti_Priorities.lua`:266) passes `yields` to
`ataxia_prioAff`. There `prioParalysisWins` (:137-140) lets paralysis win when `yields` is set and the cure is eaten. With
the slot already on asthma, `prioWhile` only rewrites `prioSlot.yields`. A later paralysis then takes the slot through
`ataxia_paralysisFirst` (:286-290, `s.yields and prioEaten(s.aff)`). `stackOf("kelp")` counts asthma itself
(`Stack_My_Affs`, :40-63; kelp = asthma, clumsiness, sensitivity, weariness, healthleech, parasite, rebbies in `_groups.yaml`), so
`>= 2` means "asthma and one more kelp affliction". This matches the comment and CONFLICTS #107 (one herb eat takes a random
affliction of its group, OURS). When paralysis wins and no slot is ours, nothing is sent, and the Alchemist curing set
decides (:286-289). The test breaks back (above). **SHIP** after A-1.

**A2, the opener.** The default `runner` and the alias validate their values (`044_Serpent_Opener.lua` regex,
`002_Check_For_Any_Missing_Variables.lua` forces an unknown value to `runner`). `useBowOpener` true/false still work. A
group press never pins. Each first round writes a `+pinshot`/`-pinshot` decision row with the reason (no silent gate). The
tests break back. A-2 is the open question of signal quality. **SHIP** after A-1. A-2 is a follow-up, because its worst
case is the old behaviour.

**The coordinator's three questions on A2 (2026-12-17).**
- *Does RemovePlayer fire for the target only when he really leaves?* In our code, `onLeft` runs only on the
  `gmcp.Room.RemovePlayer` event. The handler is registered on exactly `gmcp.Room.Players`, `gmcp.Room.AddPlayer` and
  `gmcp.Room.RemovePlayer` (`001_ataxia_Players_Update.lua`:16-18), and the `else` branch is the RemovePlayer one. Our own
  move, a room change of ours and a login arrive as `Room.Players`, the full list (:26-42), which never calls `onLeft`.
  `onLeft` counts only when the name is the current `target` (`014_Opponent_Model.lua`:853). What the game sends when HE
  dies, logs out, hides, phases or is moved by the arena is UNVERIFIED: no log of ours holds GMCP room rows, and `kb/` has
  no capture (searched for `RemovePlayer` in `kb/`, `docs/` and `.claude/`). Live check wanted: record
  `gmcp.Room.RemovePlayer` with the time for one spar that ends in a death and one arena exit (A-2).
- *Saved shape of the count.* It is `counts.leaves` inside the opponent record, a number summed into the saved carry
  by `O.record` (`addCounts`, :1192) and read back as session plus carry (`counted`, :808-813). The record is keyed
  `name|class` (`storeKey`, :229). A class change therefore starts a new count, and the `name|?` record merges into the
  keyed one. It is written only when `st.cures > 0` (A-8), and it is never aged (A-2).
- *The setting's precedence.* `serpent.openerMode()` (`serpent/002_Serpent_Offense.lua`:3071-3079): a
  `serpent.config.useBowOpener` of `true`/`"always"` -> always, and `false`/`"never"` -> never. Any other value,
  including the default `"runner"`, falls through to `ataxia.settings.serpentopener` (`always`/`never`), and else to runner.
  `ataxiaCheckForMissing` rewrites an unknown saved value to `runner` (`002_Check_For_Any_Missing_Variables.lua`:304-307).
  `serpent.config` is rebuilt at each load, so a config override lasts one session. A group press and an existing pin
  come before the mode (:3099-3102). As the comment says.
- *The re-stamp.* `kb/sim/rules_hand.json` and `tools/sim/sources.json` move the TRIVIAL_SUGGESTIONS source from :223-227
  to :226-230. The list at :226-230 is the same 15 names as at :223-227 of `fb4953a41`, and
  `ci_local.py --only sim-sources` gives `PASS sim-sources ... 0 unsourced, 0 changed since review`.

**Verdict (A): SHIP once the release entry names all four changes** (A-1 b; `af875135a` closed A-1 a). A-2 and A-8 are
the follow-ups that matter: they decide whether "runner" means what it says.

## (B) veera-spar: findings

Line numbers are those of `lv-veera` at `442729519`.

| # | Sev | Where | The finding, a case, the quoted line | Verdict |
|---|---|---|---|---|
| B-1 | MEDIUM | `003_Kill_Alarms.lua`:52, :43; `001_Anti_Priorities.lua`:1384-1385 | **The FLURRY shield is spent by our own next attack, and the box does not say so.** The shield record: "Committing any aggressive act, or moving, will cause your shield to be dispelled." (`kb/raw/abadmin/tattoos_shield_1476.txt`:9). The box reads `"FLURRY: UNWEAVING SPIRIT N AND ASTHMA - CURE ASTHMA, SHIELD"`. CATASTROPHE says `"SHIELD, DO NOT ATTACK"` (:115), and nothing in `serpent/` holds a round after a kill shield (`killShieldAt` is read only in `003_Kill_Alarms.lua`). Case: spirit 3, asthma, not paralysed, balance and equilibrium up. `send("cq all;touch shield")` wipes the queued round and costs 3.4 s of equilibrium (OURS, base 4.00 x the Aldar Diadem, `kb/mechanics/foundations.md`:122). The next `zz` DSTAB then dispels the shield, and 4 s later the next affliction event raises it again. Also, `killShield`'s reason is dropped, so the box says SHIELD while paralysis refuses it (:43 `if a.paralysis then return false, "paralysis" end`). The other callers fold the reason into the box (:112-115, :438-444). **A third cost (Gemini found it; I read the record):** her answer to the shield is CLEAVE, and "When you cleave through a magical shield, also knock your target prone." (`kb/raw/abadmin/weaving_cleave_2360.txt`:7-8). Prone opens her OVERHAND (impatience: `.claude/classes/psion.md`:43, record 2361), and our next `killShield` takes the prone path, `ataxiaBasher_queueShield(true)`. That path sends `cq all`, queues stand and shield, and holds our rounds (`ataxia_proneShieldHoldStart`, `basher/001_Bashing_Functions.lua`:497-516). So each 4 s cycle can be: shield, CLEAVE, prone, stand+shield with our rounds held. The trade against FLURRY (5968 health, OURS) may still be right, but it is not one shield: it can repeat as long as spirit 3+ and asthma last. | CONFIRMED (the dispel is the game's record; that the player attacks through it is PLAUSIBLE). Fix: call `killShield` first, put its result in the box, and add "DO NOT ATTACK" while the shield is up or sent. Decide a cap, for example one shield per spirit level, or none while prone (a window cap like `priestLegs`, `001_Anti_Priorities.lua`:1948, per Gemini; not read by me) |
| B-2 | MEDIUM | `001_Anti_Priorities.lua`:1398-1399 with `003_Kill_Alarms.lua`:43 | **At spirit 3 and up, the two halves of the fix work against each other.** The non-yielding asthma order keeps paralysis on us until the asthma is cured, and `killShield` refuses while paralysed. So the shield that the box asks for cannot go out in that time, and the new test asserts exactly that (`test_kill_alarms.lua`, "paralysed: no shield"). Her weave clock: one weave each 2.08 to 2.10 s, nearly every one with paralysis (OURS, the Veera page :50-52). Our paralysis was held a median 0.99 s (page :87). Below spirit 3 the trade favours asthma, as the page argues: a paralysis cure buys about 1 s before the next weave, and the asthma stood 33.85 s in F3. From spirit 3, a paralysis cure with the shield down and equilibrium up opens the only window for the shield, which blocks FLURRY outright (record 2704) and costs her a CLEAVE. Whether that beats waiting for the kelp draw is not measured: the page's own estimate for F3 is "at most three aurum eats (about 5 s)" (MODEL, page :179), against 4.0 s a spirit level (OURS, page :42). | PLAUSIBLE, a decision for the maintainer. Option: from `PSION_FLURRY_BOX`, with the shield down and equilibrium up, give the asthma order `yields = true` (paralysis first, then the shield, then asthma). Not a blocker: the rule is a clear gain over the old one below spirit 3 |
| B-3 | LOW | `001_Anti_Priorities.lua`:140, :286-290, :1399 | **"Does not yield" is not true in a group fight.** `prioParalysisWins` returns `(yields or prioGroupFight()) and prioEaten(aff)`, and `ataxia_paralysisFirst` sends paralysis on every gain in a group fight. So against a Psion among several attackers, the asthma order gives way to paralysis. That is probably right (the group rule is the impale guard, :80-100), but the comment `-- does not yield: see FLURRY above` says otherwise, and no test covers it. Also, the Psion `killShield` call has no group-fight guard; the Magi mudslide caller has one (`003_Kill_Alarms.lua`:438-440). | CONFIRMED (comment and coverage) |
| B-4 | LOW | `001_Anti_Priorities.lua`:469-480 | **The asthma slot is not released when we stop facing the Psion,** or when the spirit falls below 2 with the asthma still held. `Prioritize` releases only the Bard and the Tekura slots on a change of the class we face. The slot then prioritises asthma until its cure. That is harmless in most fights, because asthma is a good cure, but it is the one path where a slot outlives its reason (the old yielding branch had the same shape). | CONFIRMED, low cost. Gemini rated a sharper case HIGH: the spirit falls to 1 or 0 by the tree while paralysis and asthma stay, so the non-yielding order outlives the rule that sent it, and the old branch does not update `yields` while paralysed (`and not a.paralysis`, :1400). True, but the slot still serves asthma against the same Psion, whose spirit climbs again at 4.0 s a level. I keep it LOW. Fix: from spirit < 2, `prioWhile("asthma", true, true)` also while paralysed, which only rewrites `yields` |
| B-5 | MEDIUM | `test_kill_alarms.lua`:717; A's `001_Anti_Priorities.lua`:898 | **A and B take opposite sides of the same trade.** With asthma plus a second kelp affliction, one eat takes a random affliction of the herb (CONFLICTS #107, OURS). A makes the Alchemist's asthma order yield to paralysis for that reason. B keeps the Psion's order over paralysis with clumsiness held, and its test asserts that (`gain("clumsiness", "paralysis") -- her next weave: the slot stays`). Both can be right (a Psion re-paralyses in about 2.1 s; against the Alchemist, magnesium always takes the paralysis before an INUNDATE). But the reason is written only on B's fight page, not at the rule. Gemini rated it HIGH as a defect (with three kelp afflictions an eat takes asthma one time in three, which the page itself says at :40-41). I rate it a MEDIUM decision: the trade is argued on the page (:179, MODEL), but A's rule takes the other side on the same evidence. | CONFIRMED (composition). The maintainer's call, together with B-2. At least add one comment line at :1399 that names #107 and says why the Psion case differs |
| B-6 | LOW | `tools/opponent_model.py`:559-563 | **The result row can contradict the class-cure candidates.** When the cure lines leave several candidates, `return rc, "result row"` takes the recorder's belief even when it is not one of them. A stale class from the player database would then name a class that the game's own lines exclude. | PLAUSIBLE. Prefer `rc` only when `cands` is empty or contains it. Also (Gemini): `r"\| oppclass (\w+)"` cuts a class name with a space. That is harmless today, because no `kb/classes/*.md` page has a two-word class (21 headings read), so such a class fails either way |
| B-8 | LOW | `001_Anti_Priorities.lua`:1398; `test_kill_alarms.lua` (the anorexia sub-assertion) | **`and not a.anorexia` is dead, and its test assertion cannot fail.** The branch needs asthma, so with anorexia `ataxia_lockComponents()` has two parts (`can(x)/003_Lock_breakers.lua`:766-772), `Algedonic.lockGrows()` is true, and `AntiPsion` returns at :1393 first. The heartbeat owns the slot then, which is the right result. | CONFIRMED (Gemini), harmless |
| B-7 | MEDIUM | `CHANGELOG.md` (at `442729519`) | **Shipped Lua with no version and no changelog line.** `001_Anti_Priorities.lua` and `026_Fight_Log.lua` change; the commit has no `CHANGELOG.md` and no version bump (`git show --stat 442729519` lists no CHANGELOG). AGENTS.md: "Every change to shipped Lua is a version". | CONFIRMED |

**The asthma-over-paralysis rule and our own actions.** Paralysis blocks our attack, the tree, the shield and every move
(`001_Anti_Priorities.lua`:96-97). In a duel against a Psion the cost is bounded by her tempo: her next weave paralyses
again about 2.1 s later, so a magnesium eat buys about 1 s of action. The asthma, held, lets the spirit rise one level each
4.0 s up to FLURRY (OURS, page :42-44). DECONSTRUCT keeps its place in front (`unweavingFirst`, tested), anorexia turns
the order off, and the group rule still puts paralysis first. So the rule can starve paralysis cures only in a duel, and
only for as long as the kelp draw takes. Below spirit 3 that is the right trade. At spirit 3 and up, see B-2.

**`killShield` conditions.** It refuses when the shield is up, when we are paralysed, bound, under aeon or retardation, or
when the lock breaker goes first. It sends at most once in 4 s (`003_Kill_Alarms.lua`:39-58). It fires only while spirit
>= 3 and asthma are both held, from `Prioritize`, that is on each affliction gained or lost. It cannot loop faster than
once in 4 s. Its costs are B-1 (our attack dispels it; `cq all` wipes the queued round) and the 3.4 s of equilibrium,
which the Serpent's hypnosis rider also needs.

**Verdict (B): FIX FIRST** for B-7 (version and changelog) and B-1: the box gets the reason and "DO NOT ATTACK", and the shield
gets a cap so that CLEAVE-prone cycles cannot repeat every 4 s. It is a small change with a test. B-2 and B-5 are one decision for the maintainer
(asthma over paralysis with a kelp buffer, and at spirit 3+). Ship without it, with a row in the plan. B-3, B-4, B-6 and B-8 are follow-ups.

## Composition

- A and B change different branches of `001_Anti_Priorities.lua` (`AntiAlchemist` :884-910, `AntiPsion` :1380-1401).
  `git merge-tree` merges them, with each other and with origin/main, without a conflict in `src_new/`. The A+B copy passes
  all touched tests and the whole suite, except the 3 `git ls-files` rows that do not apply to a copy.
- Both bases already hold main's v4.7.734 to v4.7.737 changes to that file (the Pariah raise release, `bardFirst`, the
  Tekura slot release, `AntiMagi` with its handlers :1271-1276). Neither diff touches those lines, and both use the same
  `prioWhile` door.
- Both test diffs append to `test_kill_alarms.lua`, in different `describe` blocks. They merge cleanly.
- The CHANGELOG and the generated `kb/` pages conflict between the branches and with main. The second branch to land must
  regenerate the `kb/` pages, not merge them by hand.

## Gemini's claims, checked (blind first pass, `gemini-4-neon-high`, 537 s, 470,936 tokens, no denied action)

The dispatcher exited 4 ("the working tree changed"). The one change was this file, which Claude wrote during the run
(`git status`: `?? docs/reviews/review-740-fights-2026-12-17.md`). Gemini wrote nothing.

| Gemini's claim (its severity) | Ruling after reading the line |
|---|---|
| `O.leaves` misses the saved count on a fresh session (HIGH) | TRUE in the code; LOW in effect: A-3 |
| `O.save` skips names with `st.cures == 0` (HIGH) | TRUE: A-8. LOW, because the session count works and the worst case is a missed pin |
| AntiPsion never releases asthma when the spirit falls (HIGH) | TRUE: B-4. LOW (the slot still serves asthma against the same Psion) |
| AntiPsion orders asthma over paralysis with no kelp-stack check (HIGH) | TRUE: B-5. A decision (MEDIUM), argued on B's page, opposite to A's rule |
| `killShield` every 4 s: `cq all`, 3.4 s of equilibrium, CLEAVE prones us (HIGH) | TRUE (record 2360 read): folded into B-1. Its "PSI FORESIGHT SHIELD" point does not apply: that is a Psion's own ability, and our seat in these fights is Serpent |
| AntiAlchemist never releases when phlegmatic falls below 6 (HIGH) | TRUE but OLD: the pre-A1 line was `prioWhile("asthma", true)`, so A1 changed nothing there. Same shape as B-4. Not counted against A |
| RemovePlayer is a weak runner signal, never aged (MEDIUM) | TRUE: A-2 |
| No release of slots on target change, death, full list or reload (MEDIUM) | Target change: TRUE for the Psion slot (B-4). Death, full list and reload concern the existing slot machinery (`ataxia_onPrioSlot`, the game's "No longer prioritising" line), which neither branch changes. Whether the game prints that line at our death is UNVERIFIED. Out of scope here |
| `killShield`'s reason dropped (MEDIUM) | TRUE: B-1 |
| `oppclass (\w+)` cuts two-word classes (MEDIUM) | TRUE, but no effect today: B-6 |
| Tests that pass with the old code (MEDIUM) | Partly TRUE: A-9, B-8. The break-backs above show that each fix as a whole has a test that fails without it |
| Kept `tAffs.rebounding`, but `resetStatesV3()` clears V3's (LOW) | TRUE, no effect on the Serpent round: A-7 |
| Lily: silent guard; `lily now` while paralysed still sends (LOW) | TRUE: A-6. `lily now` sends by design (`force`); the game refuses and says so |

What Gemini found that Claude had missed before reading it: A-8 (the save filter), the CLEAVE-prone cost in B-1, B-8 and
A-9. What Claude found that Gemini did not: A-1 (the changelog and version), B-3 (the group-fight yield) and B-7.

## Not covered

The live game (A-2's RemovePlayer causes, B-1's CLEAVE cycle), the full `tools/ci_local.py` on either branch, the CI run on
main, Linux paths. The filed logs and the regenerated `kb/` tables were outside the scope, as asked. Numbers taken from the
fight pages (the weave clock, the paralysed shares, the 4.0 s spirit rise) are the pages' OURS values with their own
`[checked: ...]` tags. I did not re-derive them.
