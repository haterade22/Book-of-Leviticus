# The opponent model (`tools/opponent_model.py`)

The maintainer, 2026-12-16: a PvP system that learns each opponent live and adapts. One class at a time, the
Apostate first, because its curse lines confirm each landing (a landing we can read is a certain input for the
learner). Stage 1a (this tool) is built; its cure-order rule runs live since 2026-12-17 (`ataxiaOpponent`, "The live layer").

Evidence tags in its output: OURS (our logs), BASE (AB/ABADMIN), POOLED (`kb/mechanics/clocks.json`, many loggers),
STATED (a kb page states it), ASSUMED (a parameter of the model), MODEL (simulated). Read the tag before you quote a
number. Nothing here names a player or tunes to one class.

## The three layers

| Layer | What it holds | Fed by |
|---|---|---|
| 1 Universal | the cure channels (eat, apply, smoke, sip, focus, tree), their blockers, what each cure removes, the clocks, the third-person cure lines | `kb/afflictions/cure-channels.md` ("Blocked by"), `kb/afflictions/afflictions.json` (`cure_options`), `kb/mechanics/clocks.json`; line patterns are those of our triggers (`UNIVERSAL_LINES` cites each file) |
| 2 Class | what his class can add: active and passive cures, blocker, line, balance, lockout | `kb/afflictions/class-cures.md`, the skill headings of `kb/classes/<class>.md`, `kb/classes/abadmin.json`, `clocks.json` |
| 3 Learned | per opponent name (all logs for that name pooled): cure-order votes, clocks, lives of afflictions, which class cures he really uses, what his attacks carry | our fight logs (`kb/raw/logs/ours/`); the prior order is `ataxia_defaultCuringPrios` (`kb/afflictions/catalog.md`, column "PvP prio") |

A missing value stays missing; `--gaps` lists it. The server's untouched default order is not in kb (a gap).

## How the cure order is learned

Order channels are eat, smoke, apply and focus. Tree and passives are random (`cure-channels.md`, class-cures
"Passive cures"), so they give no votes. Each landing opens a group of afflictions it could have been; a cure line
takes one off.

- **Inside one herb (or pipe) the cure is random, so it is no vote** (`RANDOM_WITHIN` = eat, smoke; `kb/CONFLICTS.md`
  #107, 2026-12-16). His priority picks the HERB; the herb takes one of its held afflictions at random. A resolved eat
  over several afflictions of one herb is counted as a DRAW (`draws`, printed under CURE ORDER), and casts no pair vote,
  not even across herbs: the member that picked the herb need not be the one the draw took. The cross-herb order comes
  from eats with one candidate (`A>B`: he ate A's herb while B, of another herb, was on). Until then the learner voted
  `asthma>weariness` from one aurum eat. A SMOKE line does not name the pipe: inside one pipe it is a draw, but a smoke
  whose cure was the only held one of its pipe is his choice of pipe, an order vote over the other pipe's held ones
  (`same_item`, `CureMap.pipes`). Apply still votes inside its spot (a salve took the same affliction every time in our
  own records, UNVERIFIED for these spots: the rows are limb mending and epidermal to the head); focus is unchanged.
- STRONG vote (weight 1): the cure took exactly one affliction while others he could have cured were certainly on
  (`A>B`: he cured A while B was on), or a channel used while its blocker was believed on proved the blocker absent.
- WEAK vote (weight 0.5): inferred from a window, e.g. no smoke for 3 s after a smoke-cured landing means the smoke
  blocker was still on.
- AMBIGUOUS: re-landed or overlapped groups, where which affliction a cure took is not known. These are listed
  ("ambiguous, not guessed") and never voted.

`learned_order` starts from the prior and moves a pair only when one side has the majority; Copeland score on pairs
won, so a big count against one rival does not sink an affliction below others it was never seen with. The output
shows each vote pair with its count and the log rows.

## The clocks

Printed as `CLOCKS` per channel: gaps (n, min, median, p10, p90), the busy median for eat and smoke, and
landing-to-cure (`react`). With fewer than 3 of his own `react` values the model takes the fight corpus's median of the
opponents in our recordings (`corpus_react`, `kb/sim/corpus.json` `derived.react.pooled`, MODEL; was ASSUMED 0.2 s;
`.claude/projects/fight-corpus/README.md`). A clock is OURS when the log shows it, else POOLED or STATED. An unknown lockout uses the
BASE balance cost as a lower bound, so he cures as fast as the data allows.

## The replay scorer

`simulate`/`replay` runs our delivery against a simulated opponent built from the layers (`--seeds`, default 50;
`--horizon`, default 60 s). It compares the current chooser with a model-aware one (`policy_model`: it tries each
option pair against a copy of the opponent). It reports time to softlock, hardlock and truelock, and means for
landed, wasted and redundant afflictions. Its stated assumptions (`ASSUMPTIONS` in the tool) are:

1. we see his afflictions perfectly (it reads the simulated truth, not our tracker);
2. our action lands all its afflictions at once at the delivery clock; no shield, rebounding, curseward, mana or
   clumsy failure; his attacks, damage and our own curing are not simulated;
3. he cures SSC-like: each channel fires as soon as it is ready and not blocked; in eat and smoke the top of his order
   picks the herb, which takes one of its held afflictions at random (the look-ahead of `policy_model` takes the top);
4. random cures pick uniformly with a seeded generator;
5. clocks as in the section above;
6. a class cure that the logs never show in 30 s or more of opportunity is learned as unused;
7. no affliction wears off, nothing else acts.

A MODEL result is a replay of a model, not a fight. Deliveries: `ApostateDeadeyes` (first), `SerpentDstab`,
`SimpleDelivery` (the plug for another class).

## Action accounting ("denied by our defences")

`account_actions` reads his blades from the log (health, afflictions, limb damage per blade) and sorts each blade by
what our defence did: rebounding, shield, parry, held shield. It prints blades, health, afflictions, limb %, his
balance seconds and our defence uptime. "Denied" is blades times his per-blade output: an estimate, not a count of
what he would have done. The paralysis line is an upper bound (his own balance recovery overlaps it). It also counts
the times our own attack dropped our rebounding (`kb/CONFLICTS.md` #102).

## CLI and CI

    C:/Python314/python.exe -B tools/opponent_model.py <log> [<log> ...] [--json] [--seeds N] [--horizon S] [--class C] [--no-replay]
    C:/Python314/python.exe -B tools/opponent_model.py --gaps

With no log it prints an empty summary (it does not scan a folder); give the log paths. The tests are `tools/test_opponent_model.py`; the CI
step is `oppmodel-test` in `tools/ci_steps.json` (`ci_local.py --only oppmodel-test`).

## Attack map grades (`tools/kb_attack_map.py`, 2026-12-16)

The maintainer, 2026-12-16: map each attack in each log to the ability we believe it is, with a confidence, "because
if you are wrong and it impacts the offense". `tools/kb_attack_map.py` grades every line where another player acts
(HIGH, MEDIUM, LOW, UNKNOWN; the rules are in its docstring) and infers each actor's class per log. Its output,
`kb/combat/attack-map/` (GENERATED; CI step `attackmap`), is the one place that says how sure we are of a line.

**The rule.** This tool and the class threat matrix (`kb/classes/threat-matrix.*`) take only HIGH and MEDIUM lines and
a class whose map confidence is HIGH or MEDIUM, and they record the grade beside every fact they learn. A LOW or
UNKNOWN line may be shown, never counted.

What the grades are today (read `kb/combat/attack-map/README.md` for the counts):
- HIGH comes only from MIND SAPIENCE commands (Mystor's logs: the opponent's own typed command, matched to the
  ABADMIN syntax) and from the game's citizens table (the Class column). No ABADMIN record holds the message an
  attacker, a target or the room sees, so no attack LINE is HIGH yet.
- MEDIUM is our own belief: a trigger pattern that names a class (mostly `determine_class/`). It names the class,
  rarely the ability, so an ability label on a line (TRIP, GOUGE, WRENCH) is at best LOW.
- **A class belongs to one log, not to a name.** Haeron is Magi (MEDIUM) in our logs of 2026-12-02 and Sentinel
  (MEDIUM) in `0qM6svmi`; Aegoth is Magi, Apostate and Shaman in one log (`Ab~4gsWF`, citizens rows 151, 772, 915).

**How `detect_class` picks today** (`tools/opponent_model.py`, also for `pvp_scorecard.py` and `opponent_live.py`): the header's
`attacked by`; else the one class whose class-cure lines the log shows; else (2026-12-17) the recorder's own last row,
`# result W|L|? | name <ours> | oppclass <class>` (v4.7.737+, the class detector's belief or the player database's; `?` is none),
how = "result row", only for a class the cure lines know and, when they left several candidates, one of them; a two-word
name stays whole. Without it the Veera spars F2 and F3 (header "our attack", no EXPUNGE) had no class offline. Test:
`test_the_result_row_names_his_class_when_nothing_better_does`.

**The change to `opponent_model.py` (not made yet; the PM schedules it):**
1. `detect_class` (`tools/opponent_model.py:443`) takes the map's class for the opponent when its confidence is HIGH or
   MEDIUM; the header's `attacked by` is our own trigger's belief, so it is MEDIUM at most and loses to a HIGH
   map class. A LOW class returns None with the reason "attack map: LOW".
2. `extract_events` (`:465`) and `account_actions` (`:795`) look up each row's grade in
   `kb/combat/attack-map/<log>.json` and drop LOW and UNKNOWN rows from the class layer and from "what his attacks
   carry"; the summary prints the grade counts it used.
3. `learn_opponent` (`:1197`) pools logs by (name, class of that log), not by name alone.
4. Tests: a LOW row is not counted; a name with two classes in two logs gives two opponents.

## Data gaps (`--gaps`)

On 2026-12-16 it listed 33 gaps. They fall in three groups: the server's default priority list (get it with
`CURING PRIORITY LIST` on a set never changed); class cures with no lockout time or no blocker in AB/ABADMIN (Rage,
Continuation, Root, Alleviate, Phoenix and others: a spar, or a log with two uses); third-person lines we never saw
(Grove Cure; Purify has one of its two lines since 2026-12-17); and measured tick intervals of the "about every 10 s" passives (Syphon, Hallelujah, Harmony
and others). Close a gap by capture, then put the fact in its kb home, not here.

## Stages

| Stage | What | State |
|---|---|---|
| 1a | the offline learner, replay and accounting on our own logs | done (this tool) |
| 1b | the same on other players' logs (pasted or logged chat and fights; `.chat/` rules of `chat-lessons`) | open |
| 2 | the live model: the same cure-order rule on the running fight (`ataxiaOpponent`, "The live layer"); it sends nothing, and a class acts on it only through the contract and only while it is confident | built 2026-12-17 (unreleased; live checks 500-506) |
| 3 | the planner: chooses our afflictions from the model | ships only if a replay beats the current chooser |

Stage 3 is a gate, not a promise: the replay assumptions above must be checked against a live fight first.

## The PvP scorecard (`tools/pvp_scorecard.py`, 2026-12-16)

The maintainer's request (2026-12-16): "We should build a measurement system that accomplishes everything we need it to and keep ongoing", and "EVERYTHING is about TIMING". The scorecard scores each fight log with measures of effectiveness and efficiency. It is built on the opponent model's parser and action accounting (`account_actions(detail=...)`).

- `python -B tools/pvp_scorecard.py <log>` prints the timeline view:
  - his rhythm and clocks, and the windows when a cure channel is spent;
  - each defensive action as an event: its cost to our offense against what it denied him, with refused or useless defences marked;
  - waste: already on, cured within 0.5 s, sent into a ready cure;
  - critical points and locks on both sides;
  - the Rebound Hold model (as coded, and holding until he strikes);
  - mana against his kena and mannaz, with the model of mana sips instead of health sips;
  - his falcon, and the value of disloyalty per second.
- `--all --append` scores every log in `kb/raw/logs/ours` into `D:/LEVI-Data/.pvp/scorecard.csv` (outside git). `--trend` prints it per class and per opponent.
- **The measure registry is living.** `MEASURES` holds one row per measure: id, unit, formula, source rows, the date added, the reason, and who asked. `PROPOSED` holds measures not built yet, with what each needs. `--measures` prints both. A test fails when a registered measure is not computed. After each fight analysis, every correction from the maintainer becomes a measure or a proposed one.
- "Not measured" is printed where the log cannot give a value, never 0.
- **Caution on "sent into a ready cure":** paralysis landed into his ready eat is partly a deliberate trade (it uses up his eat), so that count overstates waste for paralysis until a soak measure exists (proposed).
- Hook: `tools/fightlog_import.py` could score each new log right after copying it. Not wired: the import runs by hand, and running it on a schedule would write into `kb/raw` without anyone asking, which is the maintainer's decision.

## The parry against a limb-prep opponent (`tools/parry_sim.py`, 2026-12-16)

The maintainer (2026-12-16): "our opponents will have their own automated logic, so we shouldn't always follow his hits ...
or stick nausea so it bypasses our parry ... His goal is to prep my limbs to one hit of breaking it; ours should be to
delay that as long as possible. Account for all use-cases."

- **The parser** (`opponent_model.limb_swings`, one of our logs; `limb_swings_text`, another player's log, including the
  `Name: Dsl <limb> -> You` echo of Mystor's system) reads his swings: each blade's limb (none = unaimed), parried
  (`You parry the attack with a deft manoeuvre.` after it), bypassed (a `BYPASS_LINES` row before it), or landed with
  the perceive %, our parry and our afflictions at that moment. `limb_response` gives HIS RESPONSE: after a parried, a
  landed and a bypassed swing, the next aimed swing (<= 10 s) at the same, the mirror or another limb. The learned
  layer carries it per opponent (`model["limb_response"]`, printed as "HIS LIMB TARGETING").
- **The scorecard** registers the measures (section 10 of its report): the prep timeline in 002's numbers
  (`pvp_scorecard.LimbState`), the first limb one hit from break, parry cover and success, the landings with paralysis
  on us, bypass lines and nausea uptime, the share of his swings with the parry shut, and his response.
- **The simulator** plays our parry rules (stand, follow, auto ported from `003_Parrying.lua`, THREAT-MIXED and
  THREAT-MIXED with the need learned from his targets) against seven policies of his (replay, follower-detector,
  rotator, random, bypass, best response, learned response). Score: his swings until the first route limb is one hit
  from break, and until a second one is. Routes per class are `ROUTES`, each with its source. `--learn` prints his
  response for any log. Assumptions are in its docstring and the report: a parry change always lands before his next
  swing at `--lag 0` (since 2026-12-16 the default `spec["lag"]` is the measured median below, `PARRY_LAG_S`), parry success 1.0 when not shut (OURS: 27 of 27 blades at the parried limb without
  paralysis), his best response looks one swing ahead, unaimed swings are left out, prep is never healed below a break.
- **Findings (Arcturus, 2026-12-16, our Apostate vs his DWC Runewarden, `stand`; corrected after the review of 054bcdc1):**
  paralysis or nausea was on us at 78% of his aimed swings; every blade at the parried limb that landed (18) had
  paralysis on us, every one parried (27) had none. His head reached one hit from break after 6 aimed swings (16 s),
  the no-parry floor. Simulated (7.9% x 2 blades, 200 seeds; cells are mean / p10 / min over seeds): with no lag,
  the learned THREAT-MIXED (`mixed+`) has the best mean against the reacting opponents (19.4, against 12.0 stand,
  11.0 follow, 9.0 auto, 12.5 plain mixed), and it holds when his route differs from the one we assume (17.3; plain
  mixed falls to the 6-swing floor). With a lag of 0.26 swing (0.5 s) it still leads (16.1 against 14.7 follow).
  With a lag of ONE swing the lead is gone (mixed+ 10.1, follow 10.0, auto 10.0, stand 6.0). Whether PARRY waits for
  balance is not in kb (ABADMIN #1465 names no cost and says "Useable paralysed: No"), so the lag decides the
  choice and is the first thing to measure. A rule that sits still (stand, follow, auto) holds a hammer that never
  switches forever; plain mixed does not. (Two things this text had wrong, corrected 2026-12-18: a PARRY waits for balance and
  equilibrium, `kb/afflictions/limb-damage.md`; and `auto`'s history counts the parried swings too, trigger 027 since v4.7.416.)

**The parry lag, measured (2026-12-16, OURS).** From our parry send to the GMCP `parrying` defence in the Arcturus fight
(`<profile>/fightlogs/2026-12-16_085948_Arcturus.log`): 20 changes, a median of 0.14 s and a p90 of 1.22 s. In 19 of 20, none of his
blades landed during the lag. His swing clock is 1.96 s, so the lag is about 0.07 of a swing at the median and 0.6 at the p90. The
real case lies between the simulator's lag 0 and its lag 0.26 swing, where `mixed+` leads (19.4 and 16.1 swings against at most 14.7).
This rests on one fight; measure it again in every limb-class fight (scorecard). Since 2026-12-16 `parry_sim.py` runs it by default (0.14 s in swings of his clock), and `--scenarios` runs no lag, the p90 (1.22 s) and one swing; gate `sim-sources` ties both numbers to this paragraph.

**The fight simulation that chose the adaptive parry (2026-12-18, MODEL).** `tools/parry_sim.py --fights --seeds 60` adds what the runs
above left out: our balance clock (2.1 s OURS), restoration healing a limb (4 s), limbs that break, and the kill (all limbs of the route
broken at once). His clock 1.96 s and 7.9% x 2 blades are OURS from one fight against a Dual Cutting Runewarden. Cells: his swings to
the first prepped limb / to the kill (200 = never in the run), the mean of every class route. "Old" = `stand`, or always the head
against Two Handed.

| His logic | never shut: old | adaptive | shut 25%: old | adaptive | shut 50%: old | adaptive |
|---|---|---|---|---|---|---|
| goes on until parried, then switches (follower) | 13.1 / 190 | 22.3 / 200 | 10.6 / 135 | 16.1 / 144 | 9.1 / 119 | 12.6 / 122 |
| rotates | 21.0 / 190 | 25.6 / 200 | 20.5 / 130 | 22.9 / 140 | 20.2 / 118 | 21.3 / 121 |
| random | 20.7 / 190 | 23.0 / 200 | 18.3 / 133 | 20.0 / 141 | 16.8 / 117 | 17.6 / 123 |
| reads our parry (best response) | 11.5 / 190 | 17.1 / 200 | 11.5 / 127 | 15.4 / 138 | 11.5 / 116 | 13.8 / 121 |
| feints | 15.0 / 184 | 27.1 / 185 | 13.6 / 156 | 22.0 / 155 | 12.3 / 136 | 17.7 / 138 |
| hammers one limb | 161.7 / 190 | 169.1 / 200 | 14.3 / 135 | 13.5 / 146 | 8.9 / 119 | 9.1 / 122 |

- The worst opponent per route, never shut: adaptive is later to the first prep for every class. Two costs: a feinter can kill a
  route of three limbs (about 152 to 168 swings) where `stand` never loses, and with the parry shut on half of his swings the first
  prep of the legs, Blademaster and Sentinel routes comes about 1 swing earlier (the kill still comes later).
- Replay of 27 filed logs (his swings fixed, so he does not react): swings parried 32% `stand`, 40% `auto`, 47% adaptive. The
  Arcturus fight (OURS, 101 swings): 47%, 49%, 59%.
- Rejected: following his hits (a rotator or a feinter kills it in 21 to 110 swings), `mixed+` (it drops a prepped limb, and a
  feinter kills it at about 80), holding one limb on a route of three or more, always the head against Two Handed (first prep 6.0
  against 15.8 and more), a heavier first limb.

## The live layer (`ataxiaOpponent`, 2026-12-17)

The maintainer, 2026-12-17: every class we fight with adapts to what the target does, "a fully adaptive system that
continuously autonomously learns what the opponent is doing and changes to still accomplish our objective which is to
kill him". This is the shared layer the class offenses build on. It learns; it never sends.

**Files.** `src_new/scripts/levi_ataxia/levi/ataxia/ataxia/014_Opponent_Model.lua` (the module), `013_Opponent_Data.lua`
(GENERATED by `tools/opponent_live_data.py` from the offline learner's layers: the game's cure table, the class cures
and their third-person lines, the channel blockers; CI step `opplive-data`), the alias `levi opponent [name|list]`
(`aliases/.../levi_062424/214_Opponent.lua`). Both scripts load after the V3 tracker and the group lock engine and
before every class offense (`tools/check_load.py --order`).

**Inputs: game lines only, never a key press.**
- A landing: the tracker's `"tar afflicted"` event for our target (`ataxia/017_Affliction_Management.lua:378` and its
  siblings, raised on the game's hit line). The fight log writes the same event as `+tar` rows, so a filed log replays
  into the live module exactly.
- A cure: his third-person line, read by ONE catch-all temp trigger (`ataxiaTemp.opponentTrig`) that returns at once on
  a line without our target's name: eat, smoke (both lines), apply, sip, focus, tree (the patterns of `UNIVERSAL_LINES`)
  and the class cures of `kb/afflictions/class-cures.md` (only the rows of his class; every row while his class is not
  known). A class-cure line is one Lua pattern in 013: his pronoun is any word (`%a+`; the maintainer, 2026-12-17: "we
  should just regex them to capture it not matter the sex"), and the verb right after a subject pronoun takes either
  number (`grows?`, `ha[sv]e?`: a they-line is UNCAPTURED). Until 2026-12-17 only his/her/its/him were spelled out, so a
  female Depthswalker's ACCELERATE ("as she grows less pale") was never counted. The learner uses the same slot
  (`opponent_model.PRONOUN`), and any pipe for a smoke (`off .+ pipe`). It keeps its own belief of his afflictions, as the offline learner does; it never reads V3, so another
  trigger of the same line cannot change what it sees (build rule 4).
- His shield (`A nearly invisible magical shield forms around <Name>.`), his parry line, his attack lines (`<Name> ...
  you/your`, which give the next `"self limb damaged"` of the self limb counter to him within `HIT_LINK` = 1 s), his
  class (`"attacker class detected"` outranks `ataxiaNDB_getClass`; a Shikudo or a Tekura is a Monk for the class cures
  and the saved key, `CLASS_ALIAS`, in both learner and live model). A change from one known class to another drops this
  session's class-cure counts of the old class and keeps the cure-order votes. `"player class observed"`
  (`classDetect.observeClass`: HONOURS, his keening, the API) corrects a class for a name the model already holds: a game
  line at the class detector's rank, the API at the player database's (the 2026-12-17 spar: the NDB's Runewarden would
  have matched his keening to no class cure).
- A held key changes nothing: the module listens to no send (test "held key", broken back).
- A block (2026-12-18): `"tar blocked"` (`ataxia/017` `ataxia_attackBlocked`; the V3 README, "A blocked attack").
  `O.onBlocked` takes back the landing that the hit line just before made (no landing is learned from a blocked
  attack; one snapshot per give record of 017, so two venoms on one line come back together, taken after the fight-gap
  rule so that it is of this fight), and counts his block as a HABIT, once per block line: `habit(name, "blocked:<kind>")` = our attacks his shield, rebounding,
  reflection, parry, dodge or curseward stopped, per minute of fight. His defences (`curseward`, `rebounding`,
  `shield`) reach `"tar afflicted"` from their own lines and are no affliction he cures (`DEFENCES`). The offline
  learner (`tools/opponent_model.py`) reads the fight log's `!tar` rows and skips the same three, and
  `tools/opponent_live.py` replays `!tar` into `O.onBlocked`, so the parity check holds.
- A drive-off (kind `metabolise`, v4.7.800) names ONE affliction, so `tookOne` takes back only its landing: from the
  snapshot of its own give record (the last 6 are kept; two hits on two lines are two records), with its part of `gives`
  and `redundant`. The other venom of the hit stays given.

**The rule** is a port of `Learner` and `learned_order` (votes STRONG 1 / WEAK 0.5, draws inside one herb or pipe,
ambiguous groups never voted, Copeland over the prior). One live rule more: `FIGHT_GAP` = 120 s with no landing or
cure of his starts a new fight (his afflictions are forgotten); the replay cuts the offline events at the same gaps.
A target change ends the old target's fight too (`O.onTargetChange`, on `"changed target"`: we no longer read his cure
lines, so what we believe he holds goes stale), and so does a death (`O.onDeath(name)`; `O.onDeath()` = ours, every
name; OPEN: the death triggers 401 and 407 do not call it yet, so until then a death ends the fight only after
`FIGHT_GAP`). A fight is counted once, when something of his was seen since the last end. The blockers of a class cure follow
class-cures.md: any of them, all of them ("together", Dragonheal), or both arms broken (Bloodboil, `blockGroups`); a
clause about a boost only is not a blocker (prone and Accelerate); Expunge takes a mental (what FOCUS cures) and a mangled
head blocks it (classlead #79). A salve on the torso is its own spot (APPLY HEALTH TO TORSO), not body.

**The contract** (the class agents code against these names; all accept any case of the name):

| Call | Returns |
|---|---|
| `ataxiaOpponent.cureOrder(name)` | the list of every known affliction, soonest cured first; confidence 0..1; `"MODEL"` or `"DEFAULT"`. Never nil |
| `ataxiaOpponent.rank(name, aff)` | the position in that list: 1 = cured first, **HIGHER = CURED LATER**; confidence; source. nil for an unknown name |
| `ataxiaOpponent.clock(name, channel)` | his median seconds between two uses: eat and smoke while he had something of it to cure (busy gaps <= 10 s), else all gaps <= 60 s; channels `eat smoke apply sip focus tree class:<Name>`. nil below 3 samples |
| `ataxiaOpponent.habit(name, h)` | per minute of fight seen (nil below 30 s): `shield tree focus parry sip eat smoke apply class:<Name>`, and `blocked:<kind>` (his blocks of our attacks, 2026-12-18); `shieldHp` (his median health % at a shield, from `gmcp.IRE.Target.Info`); `shieldAfterLanding` (median s from our last landing to his shield); `unused:<Name>` 1 = 30 s of chances and never used, 0 = used, nil = not known |
| `ataxiaOpponent.limbPace(name, limb)` | his hits on our limb per 10 s over the last 30 s (two hits at least), or nil |
| `ataxiaOpponent.summary(name)` | one line for the decision log: class, source, top 5, confidence, eat clock, shields, top-1 score |
| `ataxiaOpponent.confident(name)` | true/false, confidence, the reason (a class may print it) |
| `ataxiaOpponent.onDeath(name)` | ends his fight (name nil: our death, every name); guarded, for the death triggers |

It WRITES `ataxiaTemp.opponentOrder[target]` = `{ aff = rank }` in the SAME sense as `rank` and as our SSC numbers
(higher = cured later), because its one reader says so (`pariah/001_Pariah_Logic.lua:290`, `pariah.pickPlague` stings
the plague he cures LAST). It writes it only while `confident`; otherwise it removes it, and Pariah falls back to the
package's priorities. (The PM's first brief said "higher = cured sooner"; its correction of 2026-12-17 and the reader
agree on "later".)

**Confidence.** decisive votes v (strong 1, weak 0.5, this session plus the saved record): confidence = v / (v + 6).
Not confident below `MIN_VOTES` = 6, or when, after `MIN_SCORED` = 5 scored predictions, the learned order predicted his
herb or spot worse than the default did. Not confident = `cureOrder` returns the DEFAULT. ASSUMED parameters (model
choices), tested and broken back, not tuned on data.

**The prior** is `ataxia_defaultCuringPrios()` itself (ataxia/001), the table Pariah falls back to; catalog.md's
column fills in only without it. catalog.md lacks some of the function's rows (sandfever 4, rebbies 7), so the offline
learner's prior is not the package's for those (the tie-break only; votes are the same).

**Saved state.** Session state is `ataxiaTemp.opponent[name]`. A small summary per name (votes, seen afflictions,
clocks, habit counts, score, class, fights; at most 40 samples a list, 300 names) is saved with `table.save` to
`<profile>/levi_opponents.lua`, never under `ataxia` (ADR 001), keyed by name AND class (`saibel|monk`, `saibel|?` while
his class is unknown; a bare-name record of an older file is read while its class fits, and replaced at the next save;
the `name|?` record is read for any class until his class's record exists, and merged into it at the next save).
Written `SAVE_DELAY` = 20 s after the LAST change (every line restarts the wait, so not mid-fight), at once at the end of
a fight, at disconnect and at exit. The write goes to `levi_opponents.lua.tmp`, is read back, and is renamed over the
file; a false or nil-and-reason answer of `table.save`, or a file that does not read back, is `SAVE FAILED` and the old
file stays. The new store is built in a copy and becomes the carry only after the rename, so a failed write never
counts the session twice. A write at once is not put off by the next change. A file that exists but does not load is renamed `.bad`, said once (`FILE DAMAGED`), and nothing is saved
this session (`ataxiaTemp.opponentUnreadable`). A known opponent starts with his old model, unless this fight's class
differs from the saved one (a class belongs to a fight).

**A guessed landing is not learned.** Timers of ours that only predict a landing (serpent hypnosis ticks, two-handed
fracture relapses, apostate nightmare) raise it through `ataxiaOpponent.tarAffedGuess`, which sets
`ataxiaTemp.opponentPredicting` around `tarAffed`; `onGive` ignores the event while it is set. A pair moves away from the
default order only at a net vote of `MIN_PAIR_NET` = 2.

**Faults.** Every entry runs in pcall; 5 faults switch it off for the session with one `[opp] OFF` echo, clear
`ataxiaTemp.opponentOrder` and the pending save timer, and the classes use the package's priorities (`confident` is false;
`clock`, `habit` and `limbPace` answer nil).

**Not built.** His parry TARGET (his parry line names no limb; only the count is kept); his class from GMCP (GMCP does
not carry another player's class); class-specific priors (the prior is one table for every class). The older live vote
set (`ataxia_cureOrderObserve` in V3 007, `ataxiaTemp.opponentVotes`) was deleted on 2026-12-18: `apostate.curedBefore`,
its one reader, reads `ataxiaOpponent.rank` while the model is confident (`.claude/classes/apostate.md`, "Phase 3"). The
Apostate also reads `clock(name, "smoke")` (the window of its asthma check).

### Validation (OURS, 2026-12-17)

`C:/Python314/python.exe -B tools/opponent_live.py` replays every filed log (`kb/raw/logs/ours`, 26) into the shipped
module under lupa and into the offline `Learner` (no delivery: both read `+tar`):

- **Parity: 26 of 26 logs**: the same strong and weak votes per channel, draws, landings, repeats, unexplained cures,
  blocker contradictions, ambiguous groups, eat gaps and seen afflictions (`parity: 26 of 26 logs`).
- **Top-1 prediction** of each eat or apply where his held afflictions span more than the herb or spot he used: the
  learned order (MODEL) against the package's prior (DEFAULT). UNCHECKED (not re-derived blind), the run of 2026-12-17
  after the review fixes of ov-int (any pipe, any pronoun, the class-cure blockers): fresh per log MODEL 91 of 145,
  DEFAULT 90 of 145; with what earlier logs of the same name taught, MODEL 92 of 145, DEFAULT 90 (the run before those
  fixes: 89 and 91 of 146 against 90). So on these logs the learned order is about as good as the default, not better:
  most opponents' herb choice already follows an order close to ours. Where it led (Ficus 4 against 3 of 9) the gain is
  one eat; Saibel (22 of 31) and Aegoth 2026-12-01 (17 of 23) are now even. What changes this: logs
  where the opponent's order differs from ours (a learned order can only win there), and the class agents' use of
  `clock` and `habit`, which the default has no answer for.

### Tests (each broken back on 2026-12-17)

`src_new/tests/test_opponent_predicted_landings.lua` (6 tests: each guessing site on its real file) and
`src_new/tests/test_opponent_model_live.lua` (48 tests; the real 013, 014, 001 and pariah/001; captured lines) and
`tools/test_opponent_live.py` (CI `opplive-test`: parity on every filed log, a broken port fails the parity, the data
converter, the event owners). Break-backs, each reverted and a test seen failing: a send that feeds the model (held key),
no MIN_VOTES gate, no veto, the rank sense flipped (also fails the Pariah test), REACT_MARGIN 0, eat not random inside
one herb, class rows that ignore his class, a carry that ignores the class, a limb hit without his attack line, a
reload that does not kill the old handlers, no switch-off after faults; (2026-12-17 review) a save over an unreadable file, opponentOrder or the save timer kept
after switch-off, the guess flag ignored (and each of the three sites reverted to `tarAffed`), one net vote moving a
pair, the carry keyed by the bare name, no timer restart, `setClass` without `writeOrder`; (2026-12-17, the review of
ov-int, 30 break-backs, each test seen failing) the pronoun slot, the verb number, an exact match for a pattern, `%w+`
for the pipe, the save built in the live store, `writeOrder` on a target change, no `name|?` fallback, no class alias, no
off-guard in `habit`, "all" and the arm group ignored in accrue, prone as Accelerate's blocker, Expunge without mangled
head, the 0 s save put off, -1 read as 1 %, parry not dirty, torso as body, the old class's counts kept, a fight counted
at every end; in the learner the same rules and the bypass line's pronoun.
