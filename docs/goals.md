# Goals for LEVI in Achaea, and what Claude does without asking

The maintainer approved this charter on 2026-12-14 ("yes, build it"). It is the one home of the goals that every
session works toward. Memory points here (`autonomy-system.md`); the MKW record is scope `achaea`,
`achaea-autonomy-20261214` (`E:/MKW-Recovery/Decisions/achaea/`).

## The goals, in order

1. **Finish the wade without dying.** Survival comes before depth and before speed (the maintainer, 2026-12-14:
   "do what you believe is best ... that achieves completing the wade without dying").
2. **Go deeper.** Reach a deeper ripple each season.
3. **Less downtime.** Less time per ripple outside combat, never at the cost of goal 1 ("do what is best to clean up the
   downtime in ripples", 2026-12-14).
4. **Fewer things the maintainer must do by hand.** Every manual move, paste or command that the system could have
   done is a fault (the manual lava walk, 2026-12-14).
5. **Win more fights against players, alone and in a group** (the maintainer, 2026-12-17: Season 3 first, then the full PvP system;
   2026-12-16: an offence and a defence that learn the opponent live). Learning and adapting are the means; the goal is the fight won
   or left alive. While a season runs, goals 1 and 2 go first.

## The measures (the weekly outcome check reports each one against the week before)

| Measure | Source |
|---|---|
| Deaths per wade | `.wades/wades.db` (the 15-minute task "LEVI wade analysis") |
| Deepest ripple per wade, and per season | the same |
| Seconds outside combat per ripple (median, p90) | the wade logs and the decision logs (07-explorer.md, "Downtime between rooms") |
| Faults found by a detector or `levi flag`, and how many reached the maintainer first | `.wades/faults/` |
| Fights against players: won, lost, unclear, per class of ours | `tools/pvp_scorecard.py --trend` |
| Hours from a fault to its release | the fault record and the release tag |

A measure with no data stays UNKNOWN. It is never zero.

The weekly page lands in `.wades/weekly/<date>.md` (beside the worktrees, outside git); how it is made: `.claude/projects/mnemosyne/10-wade-log.md`, "Faults".

## What Claude does without asking

- Find, analyse and fix faults in LEVI; write tests; get an outside review; release each version as soon as it is tested
  and reviewed (the maintainer's rules of 2026-12-02 and 2026-12-10); build it locally and say "reimport now: v...".
- Send game commands that only ask (HELP, PROBE, AB, MEMSHOP SHOW, TALISMAN LIST/INFO/PIECES, WADE STATUS) through the
  Mudlet MCP, outside a fight.
- Choose designs, numbers and thresholds from the maintainer's own data, and say the reason in the CHANGELOG and docs.
- Push back when the data disagrees with the maintainer's idea, and give both judgments before any decision he must make.

## What needs the maintainer's word

- Spending: credits, bound credits, threads (MEMSHOP BUY), gold over small upkeep, real money.
- Trades with other players, and anything sent to another player.
- PvP actions and anything that starts a fight with a player.
- A change to how he plays: a new standing rule, a setting he chose, his boon order.
- An action that cannot be undone in the game.

## Decisions on record (newest first)

| Date | Decision | Where |
|---|---|---|
| 2026-12-22 | "gravedigger is amazing at all levels": it is a top pick at every ripple, also after a death with an empty cape. It replaces the last sentence of the decision of 2026-12-15 below. The hit-and-run count rule stays as it is. He carries 3 plumbum ("turn it on") | `mnemosyne/014`; `rift/002` `ataxia_precacheOnce` |
| 2026-12-15 | Death's Demise against the death cape. He said: "I think picking Death's Demise and not getting echos is hurting us in longer wades" and "proceed with your best judgement"; then "The problem with the death cape is once you die in the later wades, it is almost impossible to build up your cape which is why people choose death demise". Decision: the first copy stays on top in every state, because our wades prove no state where it should go down (a tie with a full cape and no death, far ahead after a death). The screen says the deciding fact. Gravedigger loses its top place after a death when the cape cannot pass +50% in the kills our wades had left | `kb/items/talisman-deathcape.md`, "Against Death's Demise"; `mnemosyne/014` |
| 2026-12-15 | "Star of Winter is an incredible boon because it gives us new ways to be defensive and stay alive and gain a life if we die": it is the top pick of every screen, also beside an echo of Death's Demise | `.claude/projects/mnemosyne/README.md`, the bands; `mnemosyne/014` |
| 2026-12-15 | "move on below 100 bleeding": the tower's waits end under the game's clot line (100 in his setting), not under 30. It changes his rule of 2026-12-11, "clot to 0 bleeding first before moving", which stays in force from the line up | `07-explorer.md`, "The bleed hold"; `BLEED_RULE` in `mnemosyne/008` |
| 2026-12-14 | PM ruling under the maintainer's standing PM instruction: one register of open cases (`docs/achaea-register.md`); a WIP cap (no new feature or system while more than 130 live checks are open; death fixes, data-loss fixes and the maintainer's asks exempt); per-fix outcome rows; every MKW event checked first (`mkw_check.py`); no review-round gate yet (judge 12-28) | `docs/achaea-register.md`; report `E:/TAOM-handover/sessions/achaea-pm-report-2026-12-14.html` |
| 2026-12-14 | Three roles: death replay tests, live-proof job, weekly strategy page; no standing role session | memory `autonomy-system.md` |
| 2026-12-14 | Build this system (charter, fault detectors, `levi flag`, fault to release by the PM session, weekly check) | memory `autonomy-system.md`; MKW `achaea-autonomy-20261214` |
| 2026-12-14 | Keep the 55% escape line while Echo of Nemuritoaure is held | memory `nightmare-bleed-decisions.md` |
| 2026-12-14 | No CLOT below SSC's 45% mana floor until the next Haemophiliac wade is checked | the same; live check 103 |
| 2026-12-14 | Wade stones are used by themselves; never bought | `.claude/projects/mnemosyne/12-wade-stones.md` |
| 2026-12-14 | The stay in lava is deferred (a survival risk with no gain at our numbers) | `07-explorer.md`, "The lava crossing" |

The full list of the maintainer's standing rules is the memory index (`MEMORY.md`); this table keeps the ones that set
goals or limits.
