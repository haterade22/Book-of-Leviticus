# Plan: a wade that waits only as long as it must

**The maintainer, 2026-12-21:** "The problem is as you ripple higher, the mobs do more afflictions and damages, so if we can make it
adaptive, we can save some time. I think the system waits for X but doesnt check for X that often ... it should just do the math", and:
"we need to glance so we understand what we are walking into ... (5 denizens in the room, we can plan better and execute plan when we
enter room)". His older rules stand: less downtime, never at the cost of survival; Haemophiliac waits for 95% mana.

## What the wade of 2026-12-21 shows (OURS; Runewarden with the Hunter's Avatar, 59 min of ripple time; estimates)

41% of the time we recovered from our own attack, 31% the room was empty and we were ready, 17% it was empty and we were off balance.
Health was at 90% or more for about 71% of the time. No death.

| # | Finding | About | State |
|---|---|---|---|
| 1 | The pull (hit and run) at 3 denizens: 39 of 68 began at 90% health or more; 96 of 106 "trickle over" had no follower; the funnel waits (33 of 2 s, 15 of 8 s) are longer than a real follower needs (1.1 s) | 300 s per hour, 125 s of it the funnel windows | the 8 s window: built v4.7.796 (`S._funnelEarly`: back in from 2 s on when the sum allows it); pull or fight: open, step 3 |
| 2 | The 90% health waits: 31 waits, 212 s, no sip in any (`curing siphealth 80`); Last Word blasts were 1,570 on average, 2,007 at most | 212 s | the look at each prompt: v4.7.785; the sip in the wait: built v4.7.796 (`mnemosyne/030`); the bar stays at 90% |
| 3 | The settle and glance delays (`TICK_DELAY` 0.5 s, `GLANCE_DEFER_POLL` 0.25 s) | 150 s per hour | built on branch feat/faster-sweep (after v4.7.797): an ordinary step whose List the Room.Info claimed settles `FAST_TICK` 0.15 s (`M._arrivalSettle`); the swarm's moves and dementia keep 0.5 s; the glance that waits for balance goes on the vitals that bring it back (`M._glanceDeferOnVitals`). The cost: in 910 empty arrivals of 2026-12-21_094634, 2 NEW denizens came 0.15 to 0.5 s after the room line and are no longer waited for (5 more were followers). Live check 788 |
| 4 | BUG: the denizen list is stamped with the room we left (`update_stuff/003`: the List came before the Room.Info in 822 of 823 room changes of part 1, 541 of 542 of part 2, at most 0.118 s before), so `S._roomListFresh` waited 2 s (147 rows from 09:46 to 10:59) | | built on branch feat/faster-sweep: the Room.Info claims the List (`ataxia_roomListClaim`), and the hit and run next door counts "the need is already met" as its heal (`S._hitRunNeedMet`). It switches the count rule on; live check 788 |
| 5 | Blazing: a fire tick of about 1,760 each 5 s in every room, so a wait there costs health | | open: step 3 |
| 6 | The boon autopick waits `FIGHT_QUIET` (5 s) in the holding room too (`027_Auto_Pick.lua`) | 50 s per hour | built v4.7.793: no wait with `M._denizenCount() == 0`. 8 of 40 screens took 8 to 13 s (OURS); the other screens' time is the advisor's own 4 s fill (`BOON_FILL_IDLE`), the player and the explorer |
| 7 | Slips on ice | 59 s per hour | no proven fix |
| 8 | "Vaulted onto a giant spectral owl, but no id is known" 132 times (`013_Mounts.lua`) | noise | built v4.7.793: the id comes from `[Curing]: VAULT <id>` (trigger 831) |

## Steps

1. **v4.7.785, done:** a hold looks at each vitals event; the glance counts the denizens ahead (`M.denizensAhead`).
2. **The bar from what is ahead:** how much health the next room needs, from the count ahead and what this ripple's denizens did to us.
   An empty room ahead needs no wait for health. **Sip while we hold: built v4.7.796** (`M._waitSip`; server-side curing does not sip
   between 80% and 90% health, nor between 75% and 95% mana). The bar itself is not changed.
3. **Pull or fight:** the count ahead, their measured damage, our health and the affixes decide it before we enter, not 3 at every depth.
   **The plain funnel window, built (feat/faster-sweep):** 1.5 s (max of 1.2 and the chase judging) at the return bar or over, 2 s otherwise and whenever the wait has its own reason (`S._followShortWhyNot`). **The stand rule, in shadow (feat/faster-sweep):** a decision-log row per crowded visit at wades 20 and over (`would stand` / `would not stand` with the margin, or `stand unknown`), nothing done (`S._standShadow`); the logs decide whether to build it, after about 60 such visits.
   **Rooms of 1 and 2, a separate record (2026-12-21):** where the room rate or the big hit starts the cycle, `small room: stand` / `small room: step out` / `small room: unknown` (text `SHADOW 1-2`, with the target's health; since v4.7.847 the study's limits are notes in these rows and no longer make them unknown). Do NOT count these rows in the 60 visits: that decision is about 3 and 4 denizens. What they are for: whether stepping out from one or two costs time (two counts of the December logs, OURS, UNCHECKED, gave 6 s and 20 s against two and did not agree on one); the groups compared were not alike, and the logs are older than the shorter waits of v4.7.796 and v4.7.798.
   **Decided 2026-12-23: the pull stays at 3 and 4 denizens, no stand rule.** The shadow rows of 2026-12-22 and 23 (OURS): 105 visits, 48 with a number.
   Standing was safe by the sum in 16 of the 48: in 1 of 14 at ripples 20-29, 3 of 10 at 30-39, 2 of 4 at 40-49, 10 of 20 at 50 and over. One round of
   all of them is 30 to 48% of our health (medians), against the 2.5 rounds that the sum asks for. It would seldom act, and where it acts it adds risk.
   **Rooms of 1 and 2, decided 2026-12-23 and built in v4.7.842: stay and fight while the sum allows it** (`S._standsIn`). OURS, the Serpent wade of 2026-12-23 (54 ripples, 8,782 s
   from GO to the end, about 30,000 health, Roll Hide and Acrobat held):
   - 160 tumbles at 8.3 s of balance (median), about 1,300 s. 83 of them came within 10 s after a cycle was planned in the room: 43 against one denizen, 31 against two; health at the plan 92% and 85% (medians).
   - The reason of 118 of 145 choices: "we leave to heal", and the denizen is known to follow.
   - One denizen took 8% of our health in 2.8 s (one attack) at ripples 41 to 49 (median of 91; worst tenth 17%, worst 28%), and 13% at 50 and over (79; 32%, 46%).
   - In rounds of the sum, over the 5 s after such a moment: one denizen 0.87 (median of 74), 2.4 (worst twentieth), 2.7 (worst); two 0.74, 2.2 and 4.4 (42). From the decision to the landing: 5.1 s (median),
     6.7 s (worst tenth), so 3 rounds for one, 4 for two. The room's own rate counts when it is more than the blows.
   - What it saves by the same rows: 46 of 116 would now stay (45 beside one denizen), 21 of those ended in a tumble, so about 174 s, 2% of the wade. An estimate: the next wade decides (live check 881).
   - **These rows do not prove that a stay is safe.** We left after one attack, so part of the "5 s after" is a quiet room next door. The 46 rows began at 74% health or more and fell to 68% at the lowest; none shows a stay down to the new leaving point.
   - The first count of 2026-12-23 took one stretch twice (a file `<log>-<computer name>.log` is OneDrive's conflict copy of the start of the same log) and said 158 rows, 89 stays and 270 s. **Leave files with a computer's name in them out of each count.** (The tools do it themselves since 2026-12-24: `decision_import.logs_in`.)
   **Hit and run: the wait next door is balance, not a needless sip (REFUTED as a gain, 2026-12-23).** OURS, the Serpent wade of 2026-12-23 to ripple 55: of 576 s in 76 waits that ended with "one sip
   clock with no sip", 15 s came after balance, equilibrium and 95% health were all back; in the 68 waits with a sip, 4 of 550 s.
4. **The delays with no choice in them:** findings 3, 4, 6 and 8. 6 and 8: v4.7.793; 3 and 4: built on branch feat/faster-sweep (`.claude/projects/mnemosyne/07-explorer.md`, "The List comes first, and a faster sweep").
   **2026-12-22: the record was blind where we wade.** All 34 rows of 3 and 4 denizens of that morning said `stand unknown` (wade 55 to 65 is over 40), and with no number. Since v4.7.818 such a row holds `the sum alone: margin N`.
   A first measure (OURS, three records of 2026-12-21 and 22; seconds with N hostile denizens in the room, hits as a share of our maximum): with 3 of them 5.9% a second at ripples 17-39, 5.6% at 40-52, 6.5% at 53 and over;
   the worst tenth of the 5-second windows 36 to 39%. We kill one in about 4 s of attacks (224 kills in 907 s), and a sip gives about 4% a second. So on the average three are bearable at any depth, and the bursts decide.
   The step out was a tumble of 5.5 s of balance in these records; since v4.7.814 a pull walks. **So decide after the first wade with v4.7.818,** from the margins and from how low we came with them.
5. **Know each kind of denizen** (a high-level basher, 2026-12-21, `kb/raw/live/2026-12-21_basher_advice.txt`): who chases, who breaks a shield. Kite the
   ones that chase away from the others and kill them alone. **Measured and built (branch feat/chase-record):** the table, the learner (`ataxiaBasher.chaseRecord`, `S.chases`) and the one gate (a hit and run's funnel wait is 0.5 s when every kind there is known to stay) are in `kb/mechanics/denizen-chase.md`. Open, a choice for the maintainer: a pull or hit and run into a room of kinds that stay, and a pull that picks the chasers first.
6. **Battlerage without waste** (same source): what stays unused in a wade, measured first.
7. Later: SQUINT shows several rooms in a line with their denizens (`kb/mechanics/elementals-and-glance.md`); its cost is not known.

## The short gaps, measured (2026-12-23; OURS, the Serpent wade of 54 ripples)

Balance and equilibrium up, nothing sent, from GO to the end of each ripple.

| Part | Version | Gaps | Idle s | Middle gap before a glance or a move |
|---|---|---|---|---|
| Ripples 1 to 28 | 4.7.829 | 983 | 788 | 0.57 s |
| Ripples 28 to 54 | 4.7.834 and later | 1,088 | 632 | 0.22 s |

- The explorer's fixed 0.5 s after a look (686 glances) is gone since v4.7.831 (`M._lookHere`): 0.15 s now, the time a denizen list needs.
- What is left is in few long gaps: 28 of more than 3 s hold 252 of the 632 s. The two longest (86 s) were the recovery that waited for its own DIAGNOSE: fixed in v4.7.844.
- Read line by line of the rest: two (13 and 11 s, ripples 44 and 34) are the patrol of a swept grid, not a wait of ours; one (10.6 s, ripple 49) is equilibrium that stayed down after a DIAGNOSE of 0.85 s. That is one event: of 5,527 equilibrium costs in all raw records, one other came back more than 1.5 s late. The others are not read yet.

## The review of all wade data (2026-12-24)

The maintainer: "Please review our data and analysis and ensure we have the most up to date and best system we can for wading." Two sweeps read the raw records and the analysis (nine readers,
each finding read again by a second one). What was built is in `CHANGELOG.md`, v4.7.846, and in `.claude/projects/mnemosyne/07-explorer.md`, "The way out, corrected from one wade".

**Looked at and not built, with the reason (OURS, the Serpent wade of 2026-12-23 unless another is named):**

| Idea | Why not |
|---|---|
| End hit and run only when nothing died, not after three cycles | 9 such ends; health fell under 35% once in the 20 s after, 64 to 95% in the other eight |
| Sip in the hover between 80 and 95% health | two cases in 54 ripples, about 8 s; needs a hold of the landing until the sip is back |
| The garrote in place of the bite to finish a denizen at 25% health or less | a model only: the garrote's balance is 1.15 s against 2.83 s, about 40 s a wade if it holds. Measure it first |
| Leave the cloak tattoo off after each tumble | 88 touches, about 25 to 30 s; it waits for live check 248 (does the cloak do anything against denizens) |
| Leave a room because the GLANCE names a hard room, before we enter | only a shadow row can prove it: the sum over 10 s was over 150% in rooms that we won. No hold |
| Jump our own icewall when the leap is refused | about 2 s, in four places at once; optional |
| Put a deadly room off at the door by its sum, not by its count | BUILT in v4.7.857, below ripple 50. 2026-12-24: of 2,413 glances (OURS, UNCHECKED), rooms of three or more were named in full in 68 of 104, in 89 with a table of the sentences; each unnamed denizen must count as a usual one (two pythons alone 123%, with the unnamed toad 201%). **The shadow, counted from the raw records (2026-12-24):** below ripple 50 the glance showed 145% or more at 9 entered doors, and 3 of them killed us; it cannot say whether waiting helps (`kb/mechanics/deadly-rooms.md`, "The glance knows it before we step in") |
| ONE known round of 40% of our health as the bar of a deadly room, not 145% in 10 s | 6 arrivals below ripple 50, 2 deaths: too few (`kb/mechanics/deadly-rooms.md`) |
| A tactic for Prey on the Weak without a boon that sheds | the data does not carry one; the affix is now recorded reliably |
| Leave a wade when the explorer is off and health falls | the player walks alone then; the ESCAPE button is the answer |

**The bloodshield** took 247 s of balance in the same wade (291 casts) and was not judged: how much damage its blocks stopped is not measured.
