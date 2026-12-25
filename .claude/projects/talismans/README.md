# Talisman tracker (`levi talismans`)

The maintainer, 2026-12-14: "tells me what talisman pieces I am missing from completing the whole talisman", and
"capture and record what talisman I want to complete so it can track what is important to me". The game rules and the
raw answers: `kb/items/talismans.md`.

| File | What |
|---|---|
| `src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/049_Talismans.lua` | everything: parsers, the maths, the query engine, the report, the wanted list. Namespace `ataxiaTalis` |
| `src_new/aliases/levi_ataxia/for_levi/levi_062424/206_Talismans.lua` | the alias `levi talismans [...]` |
| `src_new/triggers/levi_ataxia/for_levi/leviticus/807_Stocking_Talisman_Award.lua` | also calls `ataxiaTalis_award` (a wanted talisman's piece: one echo) |
| `src_new/tests/test_talismans.lua` | tests on the verbatim game text |

## Commands

| Command | Does |
|---|---|
| `levi talismans` | the report: the wanted talismans first, in full; then the incomplete ones by set, fewest missing pieces first |
| `levi talismans <set>` / `<keyword>` | one set, or one talisman in full |
| `levi talismans wanted` | only the wanted block |
| `levi talismans want <keyword>` / `unwant <keyword>` | edit the wanted list. An unknown keyword is asked of the game (`TALISMAN INFO`); no answer = `The game gave no TALISMAN INFO for ...`, and nothing is added |
| `levi talismans refresh` | ask the INFO of each one again. An answer replaces the saved one; without an answer the saved one stays, and the report names it |

**It only asks.** Sent: `TALISMAN LIST`, `TALISMAN PIECES`, `MORE`, `TALISMAN INFO <keyword>`. Never COMBINE, SPLIT, TRADE,
COMPLETE (or PARTIAL): the report lists those commands for the player. A test checks every sent line.

## How it works

- **One query at a time.** Each query arms one temp regex trigger and two timers (3 s of silence ends an answer, 6 s before its first line, 40 s is the
  hard limit) and kills them when the answer ends or fails. `ataxiaTemp.talisJob` holds the job; a reload drops it.
  Nothing is sent when the explorer is on, the basher is on with a denizen here, or health is under 90%: it says why.
- **Ends.** Only the lines of the answer count (heads, rules, fixed-width rows, INFO fields, the MORE prompt, the anchored end
  line once the answer has started); any other line of the game changes nothing and does not move the timer. LIST ends at
  its incomplete table's closing rule, or after its sets table when a 3 s silence follows and no MORE is waiting (else
  FAILED: a short list would make a wanted talisman look complete). PIECES ends by silence; the report warns only when the
  last thing seen was a MORE prompt. The trigger is a catch-all `^` for the one query in flight, in a `pcall`.
- **INFO.** It starts at `Name:`, and its `Keyword:` must be the one that we asked for (a late answer, or one that the player asked for, was saved under the
  wrong talisman). It ends at `Description:`, at the next `Name:`, or by 3 s of silence after `Set:` (aeyr and thoth have no Description line). Until
  2026-12-24 the reader wanted a Description line and took the one that had ended the answer before, because Mudlet shows a line also to a trigger that is
  made on it: each run learned one talisman at most, and `aeyr` and `thoth` never (live check 105).
- **Fight guard before every send** (MORE and each INFO too): explorer on, basher on with a denizen here, a fightlog
  recording, health under 90%. It stops with the reason.
- **`want` takes `[%w']+` only** (the keyword goes into a command). `seen` (the last LIST) is session state, not saved.
- **Saved** (`ataxia.talismans`, data only): `info[keyword]` (the INFO, fixed), `wanted[keyword] = {name, added, noted}`,
  `done[keyword]`.
- **The maths** (`ataxiaTalis.plan`): per required piece HAVE, COMBINE (steps from level 1 up, `x times`), SPLIT (higher
  pieces split down for any count, then the rest combined) or MISSING (the level-1 pieces still to find). COMBINE is
  preferred when it covers all. A higher piece than required is not counted as held.
- **Wanted echoes, once:** when a wanted talisman can be completed or made by combining (`wanted[kw].noted` remembers the
  state); when it is complete in LIST (and not in the incomplete table) it leaves the list. A stocking award line of a
  wanted talisman gives `wanted: <talisman> -- got <part>`. **The award line has no level**, so no `(L<n>)`.
- **Not built:** `TALISMAN SET <set>` (its answer is not captured), a talisman with no piece held that was never named
  (its keyword is unknown), the market, `TALISMAN POWERS`.

## Live check

`docs/live-checks.md` row 105: run `levi talismans`, compare with `TALISMAN LIST`.
