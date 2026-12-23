# Season 3: readiness and the improvements that move the climb most (plan, 2026-12-17)

The maintainer ranked his work on 2026-12-17: "Season 3 wade not just readiness but also improvements and then the full pvp
system". Season 3 starts with the reset "shortly after Serenade on December 19th GMT", the evening of 2026-12-18 in North America
(`kb/mechanics/mnemosyne-boons.md`, "Seasons"). The goals are `docs/goals.md`: finish the wade without dying, then go deeper.
This plan is ADVICE and an order of work. The day's own checklist stays `docs/plans/mnemosyne-season-3.md`.

**Status (2026-12-17, branch s3-plan, not released).** Item 2: BUILT, OFF by default (the maintainer's ruling: "build it, off by default,
with a setting"). Item 3: BUILT. Item 4: BUILT (tools). Item 5: REJECTED by the maintainer. Item 6: no change (his answer). Details under each item.

**Labels.** OURS = our wade database (`.wades/wades.db`, 210 wades: 17 from the wade log, v4.7.584 to v4.7.705, and 193 from the
older run history, read 2026-12-17 07:41). MODEL = a number a tool infers. A "checked" tag with a run id = a blind agent re-derived the
number from the raw sources (`tools/repeats.py`, control `rederive`). The death files are `.wades/deaths/<time>.md`.

**The WIP cap.** `docs/live-checks.md` holds 315 open rows (the "## Open" section, counted 2026-12-17; 133 of them name the wade,
the tower, the swarm, the explorer or a boon). The PM rule of 2026-12-14 (`docs/goals.md`) allows no new feature above 130 open
checks, except death fixes, data-loss fixes and the maintainer's asks. Items 2, 3 and 4 below are death fixes or tools; item 5 is
the maintainer's ask of 2026-12-17.

## The ranked list

| # | Item | The evidence in one line | Ready before the day? | Agent work | The maintainer's time |
|---|---|---|---|---|---|
| 1 | Season-day readiness: the boon base today, a snapshot before the reset, the day's checklist | The detector starts 2026-12-17 18:00 Central; a boon it first meets after that keeps the SEED text as its base | YES, deadline today 18:00 Central | Haiku + Sonnet, about 1 h before, 2-3 h on the day | about 8 min today; about 5 min in his first Season 3 wade |
| 2 | After a death: the sweep comes back, the killers' room comes last | 19 of 44 deaths came in a ripple where that wade had already died, and so did the last death of 11 of the 14 wades that died [checked: r-20261217075135-40a50021]; the explorer was off at 12 of those 19 and at 1 of the 25 first deaths [checked: r-20261217075135-713ffcda] | YES (no Season 3 fact needed) | Opus design, Sonnet build, about 1 day | 1 min: he hears it before the release (it changes what happens after a death) |
| 3 | The panic tumble is not refused by its own 10 s cooldown when we are back in the room it fled | Death 2026-12-15 11:58:59: "the last panic was 7.8s ago (cooldown 10s)" at 100% with balance; the fix its death file names was never built [checked: r-20261217075135-9c0b8aa8] | YES | Sonnet, about 2 h | none |
| 4 | The report's "refused escape" line counts a 2 s debounce as a refusal | 24 deaths had a "hold, escape" row in the 15 s before; in 14 of them the only rows were "an emergency started 0.Xs ago (cooldown 2s)" or "the escape already under way", bound or similar; a rule refused the escape before 10 [checked: r-20261217075135-592a62e2] | YES | Sonnet, about 1 h (tools only, no version) | none |
| 5 | The boon bands: immunities stop outranking the damage, resistance and health boons | Each immunity boon held goes with 24% more wade ends at the same class and ripple (z 4.96, 32 boons); the immunities to common afflictions show the same (+24%, z 3.18, 10 boons) as those to rare ones (+26%, z 3.92, 20 boons) [checked: r-20261217075135-744cc13f]; the other kinds go with fewer ends (OURS, `wade_stats.py kind_table`: damage 0.91, resistance 0.91, health 0.88) | YES if he says yes today; it should land before the first Season 3 wade, because the bands trial starts again in each season | Sonnet, about 3 h | 2 min: it changes his boon order |
| 6 | Play Runewarden, not Serpent | MODEL: Runewarden reaches about ripple 32 and Serpent about 23, corrected for time (33 and 29 wades): `.wades/weekly/2026-12-14_strategy.md`, open since 2026-12-14 | it is a choice, nothing to build | none | his choice, no extra time |
| 7 | Live proof of the death fixes of 2026-12-14 and -15 | Rows 115-118 and 210-215 of `docs/live-checks.md` are open; one wade (Bard, ripple 45, 0 deaths) has run on a version with them | comes with his wades | the PM session, as today | none beyond his wades |
| 8 | Season 3 learning, after the day | New and changed boons are unknown until the day; the boon verdicts restart at 20 Season 3 wades (`MIN_SEASON_WADES`), the bands trial at its first look of 40 wades | NO: needs Season 3 data | Sonnet, ongoing | none |
| 9 | The restock (supplies stage B, built, not released) | Hours, not deaths: no death in the 44 names a missing cure | owned by the supplies work (`.claude/projects/supplies/README.md`) | as planned there | as planned there |

## 1. Season-day readiness

**Why today.** `M.detectSeason()` (`mnemosyne/007_History.lua:111`) runs a day ahead of the date, so the detector starts at
2026-12-18 00:00 GMT, which is 18:00 of 2026-12-17 in Central. The first time it meets a known boon it keeps the values the catalogue
has THEN as the boon before the season (`.claude/projects/mnemosyne/06-history.md`, "Seasons and the change detector"). For a boon
never contemplated that is the seed's text, so a seed text that differs from the game's Season 2 text shows as CHANGED in Season 3,
and every such boon costs a read on the day. The session that started this plan counted 118 of 404 boons never contemplated
(UNCHECKED: not re-derived here). Step 3b of `docs/plans/mnemosyne-season-3.md` is still open.

**The cheapest place for it.** The maintainer has a stilled Season 2 climb: the run history saved 2026-12-16 17:18 holds
`climb = { ripple = 46, run = 281, paused = true }` (the Bard climb that the database shows open at ripple 45). A resumed climb
shows the boon screen at once, before anything else (`kb/mechanics/mnemosyne-boons.md`, "A paused climb (WADE STILL) keeps
everything", CONFIRMED live). The reset ends that climb at its floor in any case (announce 5871). So:

| Step | Who | Tier | When |
|---|---|---|---|
| 1a. Resume the stilled climb; at its boon screen, before GO!, type `mnem boonfill all`; then `mnem season unseen`. About 0.6 s a boon (the plan's figure), so about 4 min for 404. Then WADE STILL again, or climb on: that is his choice (Season 2 is over either way). | the maintainer | - | before 18:00 Central today |
| 1b. If 1a cannot happen today: run it at any boon screen before the reset. The boons it fills after 18:00 get a false CHANGED mark; step 1c keeps the Season 2 text so that the day's session can tell them apart. | the maintainer | - | before the reset |
| 1c. Copy `mnemosyne_boons.lua`, `mnemosyne_history.lua` and the Season 2 archive from the profile to a dated folder beside the repository (`.wades/s2-final/`), before the reset. Read-only on the profile. | agent | Haiku | 2026-12-18, afternoon Central |
| 1d. The day: `docs/plans/mnemosyne-season-3.md` step 4 (HELP MNEMOSYNE into `kb/raw/live/`, `boon_facts.py --changed`, seed, combos, advisor, `boon-use.json`, `class-synergy.json`, one release). A false CHANGED from 1b is checked against the snapshot of 1c. | agent | Sonnet; Opus for a new archetype's advisor weights | from the reset |
| 1e. His first Season 3 wade: `mnem season` before it, `mnem boonfill all` at its starter screen. | the maintainer | - | first Season 3 wade |

**Risk.** Low. A boonfill sends only BOON CONTEMPLATE at a boon screen. If 1a and 1b both miss, the cost is noise on the day, not a
wrong decision: each CHANGED line shows both texts.

**Push back.** Do not spend his time finishing the Bard climb for its own sake: the Season 2 board is final, and whether a climb
ended by the reset still pays threads is UNKNOWN.

## 2. After a death: the sweep comes back, and the killers' room comes last

**DONE (built 2026-12-17). ON by default since v4.7.801, after a pause of 120 s (the maintainer, 2026-12-21; `07-explorer.md`, "After a tower
death"). What follows is the state of 2026-12-17.** The maintainer, 2026-12-17: build it, off by default, with a setting in the `mnem`
family. Built as `mnem explore afterdeath on|off` (`ataxia.settings.mnemAfterDeath`, only `true` is on; no migration), in
`mnemosyne/023_After_Death.lua` part 4, 008 `M.exploreOnDeath`, `003` (help, `mnem status`): the rooms of a death (the death's, every room
that hit us in the 30 s before it, the room the last panic fled; not the rebirth's), held last by the sweep through 008 `M._panicHeld`; the
sweep starts again (`M.exploreOn()`) only if it was on at the death, once reborn, curing on, no fight in the room for 5 s,
`S._recoverHealed` and 80% mana, 180 s at most; the
death-room hold covers those rooms with 1 denizen or more for 600 s. NARROWER than 2a: no stop on `slain` was kept (the stop restores the
basher; the restart is `mnem explore on`, the same path the death file advised the player to take), and no "enter only by a pull" rule (the
sweep's own `returnAt` gate applies). The recommendation below (default `auto`) was overruled: default OFF. Doc: `.claude/projects/mnemosyne/07-explorer.md`,
"After a tower death". Live checks 451-453.

**Evidence.** OURS, 44 recorded deaths of 14 wades, 2026-12-03 to -15:

- 19 deaths came in a ripple where the same wade had already died; the last death of 11 of the 14 wades that died was one of them
  [checked: r-20261217075135-40a50021]. Median gap from the previous death: 135 s (UNCHECKED).
- The explorer was ON at 24 of the 25 first deaths in a ripple and OFF at 12 of the 19 repeats; it is on in 531 of 596 recorded
  ripples [checked: r-20261217075135-713ffcda]. `auto` is `M.explore.on` at the death (`mnemosyne/020_Wade_Log.lua:1340`).
- The cause is in the code: a death stops the sweep (`mnemosyne/008_Explorer.lua:4286`, `M._exploreStop("slain")`, written when a death
  was thought to put us outside the ripple). The game puts us back in the ripple's first room with the denizens alive (HELP 14.12,
  "Death and Lives"). No script in `mnemosyne/` starts the sweep again after the rebirth (searched for `_exploreResume` and
  `explore.on = true`: only GO! and `mnem explore on`).
- The death files tell the rest: 8 of 47 explained deaths have "by hand" in their title, most of them back in the room of the
  earlier death (2026-12-11 10:17, 14:36; 2026-12-14 10:39, 15:25; 2026-12-15 11:58, 12:09) (UNCHECKED).
- What exists: the death-room hold (`mnemosyne/023_After_Death.lua:224`) waits 3 s once, only in the room of the death, only with the
  explorer off and 5 or more denizens (`ROOM_LEAST = 5`, line 31). The robed dwarves (2026-12-15) were 4, in the room NEXT to the
  first death. The brazier already will not summon what killed us again in the ripple (`008:4279`).

**A competing explanation.** A repeat death is in a ripple that already proved hard, and the explorer may be off because the
maintainer took over a fight he judged hard. So the off-rate is not the cause by itself. The by-hand re-entries into the killers'
room are the part the code can change.

**Expected effect.** UNKNOWN in numbers. The ceiling is the 19 repeat deaths. Measure in Season 3: repeat deaths per death, and
wades whose last life went in a ripple of an earlier death, against the 19 of 44 and 11 of 14 above.

**Build steps.**

| Step | What | Tier |
|---|---|---|
| 2a | Design: what the sweep does after a rebirth with lives left. Proposal: no stop on `slain`; a REST state in the first room until health and mana are full and curing is on (the 023 rules); then the sweep goes on with the room of the death AND the room the last panic fled marked "last": the sweep takes every other door first, and enters such a room only by a pull (brazier, the class's own pull) or after a full heal at its door. A setting `mnem explore afterdeath auto|ask|off`. Check every consumer of `_exploreStop("slain")` and of `deathRoom` before the change. | Opus |
| 2b | Widen the death-room hold for play by hand: any number of denizens (not 5), and the room the last panic fled as well as the room of the death | Sonnet |
| 2c | Tests: replay the deaths 2026-12-14 15:25:38 and 2026-12-15 11:58:59 and 12:09:43 (`src_new/tests/replay/scenarios/`, `tools/death_replay.py`; 2026-12-14 10:39:43 needs a scenario from its wade log); break each fix back and see the test fail | Sonnet |
| 2d | `deep-review` (tier by `ci_local`'s Review row), the CHANGELOG, `07-explorer.md` "After a tower death", one live-check row with its proof entry | Sonnet; reviewers as the skill picks |

**Needs the maintainer.** One minute: he hears that a death no longer stops the sweep, with the setting to turn it back, before the
release. My recommendation: default `auto`, because 11 of the 14 wade ends came in such a ripple and the sweep carries every escape fix of
December. My prediction of his choice: yes, medium confidence: his rule "fewer things the maintainer must do by hand" (`docs/goals.md`,
goal 4) and "do what you believe is best ... completing the wade without dying" (2026-12-14).

**Risk.** The sweep walks back into the killers' room. That is why the room comes last and only by a pull. The setting undoes it.

## 3. The panic tumble and its own cooldown

**DONE (built 2026-12-17, not released).** 009 `S._backInPanicRoom`: no cooldown in the room the last panic fled, once we stood elsewhere,
for the panic floor or a rate alarm made of a hit in this visit; the old visit's memory alone still waits (the hit-and-run risk). CORRECTION
to the step below: the replay does NOT return `se` at 11:58:57.374. Live the alarm read DYING FAST at 100% there from the old visit's
memory; the replay's alarm first reads it at 57.734 (67%, after the 8,392 volley), and the fix tumbles se there. At 57.374 the fix would
hold by design (no hit of this visit yet). The replay needed `ownDenizens` (our falcon and phantom grizzly bear) to reach the live state at
all: before, it fought them as company and never ended the recovery. Live check 450.

**Evidence.** Death 2026-12-15 11:58:59 (ripple 52): back in the room of 4 robed dwarves at 100% health with balance; the decision log
says "the last panic was 7.8s ago (cooldown 10s)" and again at 9.3 s, then we died. The death file's section THE CHANGE says: skip
the cooldown when the room we stand in is the room the last panic fled from, and we are not recovering. v4.7.694 released the salve
fix of that death, not this. `S.panicTumbleReady` (`mnemosyne/009_Swarm_Tactics.lua:5028`) checks `PANIC_COOLDOWN` with no exception
(lines 5042-5045) [checked: r-20261217075135-9c0b8aa8].

**Effect.** One death of 44 (OURS). Small, but cheap and in the after-death path of item 2.

**Build steps.** Sonnet: the exception in `S.panicTumbleReady` (the fled room is already recorded by `S._noteEscape`); the replay of
11:58:57.374 must return `se`; a test that a hit-and-run return with a warm rate alarm does not tumble out at once (the risk the death
file names); `deep-review`. Can ship with item 2 or before it.

## 4. The report's "refused escape" line

**DONE (2026-12-17, tools only).** `tools/wade_report.py` `refusal_rule` and `NOT_A_REFUSAL`; the line is now "A rule of the swarm code
refused ..." with the rules named. On `wades.db` of 2026-12-17 (OURS): a hold row of "escape" before 24 of 44 deaths, a rule's refusal before
11 (the plan's 10 counted differently), so the line no longer shows. Also, by the ruling on item 5: a boon kind's link is a NOTE, "a link,
not the boons' effect", confounded by our progression; the per-boon lines carry the same sentence.

**Evidence.** The report says "The swarm code refused "escape" before 24 of 44 deaths". Of the rows behind it, 56 are "an emergency
started 0.Xs ago (cooldown 2s)": an escape already running, not a refusal. A rule refused the escape before 10 deaths: a last stand's
shield (3), "we already left one room" (2, 3 if a bound row counts), "stand started" (1 wade, 2 deaths in December's first week),
"shield-safe" (2, fixed v4.7.635), "the swarm follows every retreat" (1), "the rate is from the room we left" (1, fixed v4.7.676)
[checked: r-20261217075135-592a62e2]. Each of these deaths has a released fix (`.wades/state.json`, the deaths' titles). So the line sends a
reader to a problem that is mostly not there.

**Build steps.** Sonnet, tools only: `tools/wade_report.py` (lines 118-127) counts a refusal only for a rule's reason, says the rule,
and drops the debounce and "already under way"; a test in the report's tests; the weekly strategy page then stops ranking it.

## 5. The boon bands and the immunities

**RULED: REJECTED by the maintainer (2026-12-17).** His reason: "as you get stronger the wades get stronger. Nothing to do with immunities.
Some is a defensive test, some are offensive dps checks (nightmares, thralls, priests spawning)". The band ladder stays. The report shows the
kind's link as a note (item 4). The weekly strategy page still lists the kind as a candidate: the PM records the ruling with
`wade_report.py strategy declined "kind:immunity to an affliction:bad" <note>`, so it is never picked.

**Evidence.** `tools/wade_stats.py` `kind_table`, Season 2: each immunity boon held goes with 24% more wade ends at the same class and
ripple (z 4.96); split by how often the tower gives the affliction (share of recorded ripples, 0.2 the line), the common ones show
+24% (z 3.18, 10 boons) and the rare ones +26% (z 3.92, 20 boons) [checked: r-20261217075135-744cc13f]. The other kinds go the other way
(more damage 0.91, resistance 0.91, constitution and health 0.88, speed 0.86; OURS, the same table, not re-derived). The band ladder
puts an immunity we lack in band 2, above "Other" (`mnemosyne/014_Boon_Advisor.lua:2371`), whatever the rate; the rate changes only
the score inside the band.

**Caveats.** A link, not a proof: an immunity pick is a pick of nothing else. 193 of the 210 wades come from the old history, whose
last ripple is counted as lost because it has no reason (`tools/wade_db.py:736`); a wade that was left on purpose counts as an end.
The split refutes the idea that only rare immunities are the problem, so a rate gate is NOT the fix.

**Proposal.** An immunity goes to band 1 with the other boons, where its score (which already scales by the tower's rate) orders it.
It keeps band 2 only when it ends a permanent affliction of this run (`has.endsPermanent`) or answers a permanent cost of a boon on
the same screen (the pair rule). Defence (3) and the bands above do not move.

**Why before the day.** The bands trial draws its arms in pairs inside (class, season), so the season boundary is the one point where
the ladder can change without splitting a trial. In Season 3 the per-boon verdicts are empty until 20 Season 3 wades, so the band
order carries more of the advice than in Season 2.

**Build steps.** Sonnet: `BAND` rule in 014 and its Python reference (`docs/plans/boon-bands.md`, "Parity"); tests in
`src_new/tests/test_boon_bands.lua` (one immunity in band 1, one that ends a permanent affliction in band 2); the replay parity run;
`.claude/projects/mnemosyne/README.md` band table; CHANGELOG.

**Needs the maintainer.** About 2 minutes: it changes his boon order (`docs/goals.md`: "his boon order" needs his word). My recommendation:
yes, because the data put immunities below every other kind and the change is one line to undo. My prediction of his choice: yes,
medium-low confidence: he put "analysis" at the top of his own order (2026-12-08) and said "proceed with your best judgement" on
Death's Demise (2026-12-15), but he chose this ladder after a debate and called it FINAL.

## 6. Play Runewarden

**RULED: no change (the maintainer, 2026-12-17).** He tries every class: "Bard and Runewarden seemed to still do the best".

The weekly page of 2026-12-14 (`.wades/weekly/2026-12-14_strategy.md`) ranks it first with strong evidence (MODEL: corrected for
time, about 8.5 ripples deeper than Serpent). His deepest logged climb is Runewarden, ripple 52 (2026-12-15, OURS). Season 3 can
change a class's boons, so recheck after 20 Season 3 wades. No build. His choice; it costs no time. Record his answer with
`wade_report.py strategy acted|declined class:Runewarden>Serpent`.

## 7. Live proof of the December death fixes

Every one of the 6 deaths at ripple 40 (4 of the 9 logged wades that reached ripple 40 lost a life there, all on a boss floor:
Celepharn twice, the Wyrm Lord, Terias) [checked: r-20261217075135-d350b589] has a released fix (v4.7.635, .675, .676, .680). None has
been seen at work in a fight yet. The proof comes from his wades through `tools/live_proof.py` and the PM session, as today. No build.

## 8. After the day (needs Season 3 data)

- Each new boon: a row in `boon-use.json` and, if it needs a command, a rule in `024_Boon_Use.lua` (the maintainer's rule of
  2026-12-15: every boon we know is used when it should be). A Season 3 boon with no row keeps its points and says nobody checked it.
- The new "boon archetype" (announce of 2026-12-01): an advisor design step once its text is known (Opus).
- At 20 Season 3 wades: the boon verdicts come back (`MIN_SEASON_WADES`); rerun the kinds (item 5) and the class ranking (item 6).
- At 40 trial wades: the bands trial's first look.

## Checked and rejected

| Candidate | Why not |
|---|---|
| A build for "the wall at ripples 40 to 43" | 30 of the 34 wades that ended at 40-43 come from the old history, whose end is ASSUMED lost (`tools/wade_db.py:736`) [checked: r-20261217075135-1473e45d]. The logged deaths there are the ripple-40 boss floor, and each has a fix (item 7). Watch, do not build. |
| A build against the top killers (lesser fire elemental, manifested nightmare, undead colonel) | Their 11 deaths come from 2, 3 and 2 wades. Each has a released fix (v4.7.613, .662, .675, .676, .678, .679, .680) or a closed analysis (2026-12-11 14:40: "no fix", live check 126), except 2026-12-04 12:59, still "wanted" (hold the door back into a room a panic fled); v4.7.619 and v4.7.676 hold such a room, which should cover it (UNVERIFIED: the PM closes or reopens it). |
| Celepharn | 3 of its deaths are one Magi wade on v4.7.602 (2026-12-04), fixed in v4.7.619; the open idea (quake at one denizen) is for the Magi only. |
| A fix for the "refused escape" itself | Most of it is a debounce (item 4); the rule refusals all have released fixes. |
| An immunity rule by the affliction's rate | The common and rare immunities show the same link (item 5). |
| Carry Season 2 boon verdicts into Season 3 | No evidence that the verdicts help: the bands trial, 4 wades against 5, wade ends per 100 ripples 2.65 against 2.66 (OURS, `wade_stats.py band_trial`, too few to judge). |
| Still and resume a wade to renew a ripple after a death | WADE STILL works only during boon selection (HELP 14.12), and at a shrine's offer since 2026-12-23 (Changes 469). |
| The two armour-swap faults of the 15-minute detector | The one of 2026-12-15 10:48 was outside the tower (bashing at Tasur'ke, the decision log of that wade, line 10776): a detector false positive. The one of 2026-12-16 17:18 is the minute the Bard climb was stilled. Report to the PM, no wade fix. |
