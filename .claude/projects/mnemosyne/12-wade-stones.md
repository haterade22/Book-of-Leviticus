# Wade stones (`mnem stones`, `mnemosyne/022_Wade_Stones.lua`)

The game's rules, our numbers and the reasons for the plan: [kb/mechanics/wade-stones.md](../../../kb/mechanics/wade-stones.md).
This page is how the code does it.

## The plan

`ataxiaStones.plan(ctx)` is pure: `ctx = { U, uses, fails, stock, class, held, pending }`, where `U` is the ripple whose
end-screen the stone would tailor (`St.upcoming()`: the number of the first "You wade N ripples deep" after the screen opened,
which is the screen's own WADE STATUS and names the NEXT ripple; never a counter of ours, so a reroll, a reprint, a resume
and a pause that ran out all read the game's number. With no such line yet, `St.consider` sends `wade status` and decides on
its answer). First match:

1. A tailoring is pending: nothing (one at a time).
2. `U` unknown, or a boss floor (`St.isBoss`: `U % 5 == 0`, or the objective names a boss): nothing; we wait one screen
   rather than lean on the carry-over.
3. Lessers, once a run: unless Gravedigger is held, and from ripple 15 on only with Death's Demise held (for its echo; v4.7.784).
4. Legend, once a run, from `U >= 10` (so the screen of ripple 11).
5. Classes, `St.classUses(class)` a run: 3 for Runewarden, Blademaster, Monk, Serpent, Bard, Magi, Dragon; 1 for any
   other class (`St.CLASS_USES`). Not when the class's goal boon is held (`St.CLASS_GOAL`: Toxicologist for a Serpent; v4.7.840).
6. Defence, on any other non-boss screen up to `St.DEFENCE_TO` (19; v4.7.840). Offence and Utility never.

Classes go on the NEXT non-boss screens (ripples 2-4) on purpose: measured 2026-12-14 (v4.7.672), no later ripple band gains
enough to make up for the shorter hold. The full table and the reasons: `kb/mechanics/wade-stones.md`, "When to throw the
Classes stones". Pooled, 202 wades:

| Ripples | Screens | Class share of options | Class legendaries, of class options | Best class vs best other option, same screen (score) | Tailored best (3 class draws) vs the natural best = gain | Class claim vs other claim | Wades that reach it | Ripples held | Gain x held |
|---|---|---|---|---|---|---|---|---|---|
| 2-4 | 596 | 5.2% | 3.2% | 42 vs 46 | 61 vs 56 = +5 (95%: -4.5 .. +11.2) | 43% vs 32% | 99% | 26.6 | +128 |
| 6-9 | 776 | 4.3% | 5.6% | 38 vs 48 | 56 vs 56 = -1 (-7.8 .. +5.1) | 47% vs 31% | 97% | 21.6 | -15 |
| 11-20 | 1,327 | 4.4% | 7.0% | 42 vs 47 | 59 vs 57 = +2 (-4.1 .. +5.6) | 48% vs 29% | 87% | 15.1 | +27 |
| 21+ | 1,676 | 3.8% | 6.4% | 40 vs 49 | 57 vs 55 = +1 (-3.3 .. +4.3) | 41% vs 26% | 62% | 7.8 | +9 |

A kind that is due and not held is "short": one echo a run, `MEMSHOP BUY <n>`, its price and how many a wade uses (`St.perWade`), and nothing is bought.

## The send moment

| Hook (in `004_Parsers.lua` unless named) | What it does |
|---|---|
| `M.onRunStart` -> `St.onRunStart(resuming)` | the stock is stale: it is read at the climb's first safe moment |
| `M.onBoonsOffered` (top) -> `St.onScreenStart` | the screen is open; it is NEW only as the first screen after GO! (or a fresh wade's starter screen), with the wave's ripple and the wave's boss objective; a reroll, a reprint or a resume's screen is not new. Another player with the setting unset is told once (`St.tellOnce`) |
| `M.onRipple` (top) -> `St.onRippleLine(n)` | in a wave: the wave's ripple; between a screen and GO!: the next ripple (`U`) |
| the offer capture's `onDone` -> `St.onScreen(list)` | a NEW non-boss screen uses up the pending tailoring (`history.stones.last`: kind, ripple, the options; for Lessers whether Death's Demise was on it); a boss screen or a screen that is not new keeps it |
| `M.onBoonClaimConfirmed` -> `St.onClaimed` | with a screen open only: `St.SETTLE` (1.5 s) later `St.settle()` decides, unless... |
| trigger `mnemosyne/130` -> `St.onAnotherPick` | ..."Claim another boon." came: the screen stays open |
| `M.onGo` -> `St.onGo` | a wave is on: no send until the next claim |
| `M.onRunPause`, `M.onRunEnd` -> `St.onRunEdge` | timers off; the end also drops a pending tailoring |
| trigger `highlighting/059` -> `St.onCastLine(line)` | only "You cast the wade stone ..." counts: the use, the pending tailoring, the stone leaves the stock. A "tailored to <X> Boons" row alone counts nothing; within `St.CAST_WRAP` (3 s) of a cast it is that cast's wrapped second row and names its pool. A cast by hand counts too, and the stock is read again (which id went is unknown) |
| trigger `mnemosyne/142` -> `St.onStockRow(id, kind)` | one `ii stone` row |

`St.consider` gates (each a decision-log hold with its reason): the setting, in the tower, a tracked run, not paused, no
open screen, no wave, no send waiting for its answer, no escape owning the next command (`ataxia_escapeOwnsEq`), no lava
(`M.roomLava`), no bleeding at the explorer's bar or over (`M._bleedBars`, `07-explorer.md`, "The bleed hold"). A bleeding gets one more look before GO!: 1.5 s later when
the game's clot line had to be asked, else after `St.BLEED_AGAIN` (6 s). Between a claim and GO! the next ripple has no denizens yet, so the
last three are rare; they are gated because a send must never sit in front of an escape's command. Then, if the stock is stale, `ii stone` and a second look after
`St.STOCK_WAIT` (1.5 s). The send is `wade skip stoneNNNNNN` with one echo and one decision-log row
(`stones`, `WADE SKIP <id> (<kind>)`). No cast line within `St.CONFIRM_WAIT` (5 s): not counted, the lines that came
with "stone", "tailor", "skip" or "pending" in them are echoed and kept on `ataxiaTemp.wadeStoneAnswers`, and a kind is
tried at most `St.FAIL_MAX` (2) times a run; the stock is read again before the next send.

## State

- Session (`ataxiaTemp.wadeStones`): the stock (`stock.ids[kind]` = the ids, in the order `ii stone` listed them), the
  open screen, the wave, the send in flight, the timer ids.
- Run (`ataxia.mnemosyne.history.stones`, saved with the run history): `{ run, uses, fails, warned, pending, last }`,
  valid while `run` is the history's run number. Each write also opens the climb record (`history.climb`) when no ripple
  line has yet, so a reload before the first ripple line (reporting off) does not start a new run number. A pause, a
  reload and a restart keep it; a new climb starts a new one.
- Setting (`ataxia.settings.wadeStones`): `on` unset = on for the maintainer (`ataxia_isMaintainer`, misc_scripts/038), off for
  every other player (the PM session's decision, 2026-12-14: a stone costs 50-100 threads); written only by `mnem stones on|off`.
  `told`: the one line another player got.

## Not known yet (live checks in `docs/live-checks.md`)

The refusal lines (a screen open, a limit, Legend before ripple 10, a second pending); whether WADE SKIP works before the wade (then the
starter screen could be tailored too).
