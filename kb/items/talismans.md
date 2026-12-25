---
topic: talismans
confidence: mixed (tagged per claim)
sources:
  - kb/raw/live/talisman_help_pieces_2026-12-14.txt
  - kb/raw/live/talisman_list_info_2026-12-14.txt
  - kb/raw/live/talisman_info_2026-12-24.txt
  - kb/raw/talismans/fallenelders_talisman_info_2026-12-01.txt
code:
  - src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/049_Talismans.lua
  - src_new/triggers/levi_ataxia/for_levi/leviticus/807_Stocking_Talisman_Award.lua
last_verified: 2026-12-24
---

# Talismans: pieces, levels, sets and the commands

The rules of the system. One talisman is built from pieces; a talisman's own facts (effect, cost, our use) are in
[cards.json](cards.json) and the page of its set ([Fallen Elders](talismans-fallenelders.md), [death](talisman-deathcape.md)).
The tracker that reads these answers is `.claude/projects/talismans/README.md`.

## Facts

All **CONFIRMED (game text)**: HELP TALISMANS (19.24) in `raw/live/talisman_help_pieces_2026-12-14.txt`.

- A talisman has two or more **pieces**, each with a **level** from 1 to 20. Two pieces of one keyword and level
  make one piece a level higher (`TALISMAN COMBINE <keyword> <level>`); `TALISMAN SPLIT <keyword> <level>` is the
  reverse. So one piece of level L is worth 2^(L-1) pieces of level 1.
- Pieces are not items: no give, wield, pack or drop. Everything goes through `TALISMAN`. They come from denizens
  (no way to tell which) and from players (`TALISMAN TRADE PIECE ... TO <adventurer> FOR ...`, the talisman market).
- `TALISMAN COMPLETE <talisman>` completes one, often only in a named room (INFO: "Can be completed at:").
  Shop talismans (Delos, bound credits) take **partial completion** with two or three pieces: `TALISMAN COMPLETE PARTIAL
  <talisman>`, it costs bound credits and binds the talisman. **The tracker never sends it.**
- **Sets** are themed groups; one of each talisman of a set, then `TALISMAN ACTIVATE <set>`. `TALISMAN SET <set>`
  shows one. A wrong set keyword answers `That is not a valid set.`
- `TALISMAN REFINE`: 3 or more promotional level-1 pieces, once in 24 hours; the result has a REFINE source and
  cannot be traded in.

## The answers (our seat, 2026-12-14)

`raw/live/talisman_list_info_2026-12-14.txt` and `talisman_help_pieces_2026-12-14.txt`. Output is paged: the game
prints `[Type MORE if you wish to continue reading. (NN% shown)]` and we send `MORE`. The last page has no footer: the
capture shows `An unseen presence whispers in your ear, "There is no more, friend."` only after the list's last rule, and
**INFERRED** (no raw line shows who sent it) it answers a `MORE` typed after the last page. So an answer ends at its last
table, not at that line. **LIST rows are fixed width**: a name column of 46, then the set (or `x/y`) column of 10, then the keyword.

| Command | Shape |
|---|---|
| `TALISMAN PIECES` | `Num Name Level Set Keyword`; a group line `<talisman>pieces`; each row `B 3   a Black Dragon's claw   1   Dragon   blackdragonclaw` (`B` = bound). One keyword can have rows at several levels. The answer ends with a rule and nothing after it (2026-12-24, `raw/live/2026-12-24_ab-answers_venomlist.txt`); the tracker ends it by a 3 s silence |
| `TALISMAN LIST` | four tables: (1) completed talismans in the inventory, (2) completed talismans, both `Name Set Keyword` (the set is cut to 9 letters: `Historica`, `underworl`); (3) sets `Name Status x/y Keyword`; (4) incomplete talismans `Name Pieces x/4 Keyword` |
| `TALISMAN INFO <keyword>` | `Name:`, `Keyword:`, `Brief:` (may wrap), `Pieces:` then `(N) <name> (<keyword>), level L` per piece, `Set:`, `Can be completed at:` (not always), `Description:` (not always: `aeyr` and `thoth` end with `Set:`, 2026-12-24) |

- **Table 2 can hold a talisman that table 4 holds as well** (UNVERIFIED reading): `a jar of withered brains` and `an iron
  gateway` are in both, the second as `1/4`. We read it as "owned once, pieces held toward another"; the tracker
  shows them as owned. Check: complete one more and watch both tables. The x/y of a set counts table 2.
- The pieces a talisman needs are only in `TALISMAN INFO`. A talisman with no piece held is not in table 4, so its name is
  only known from its keyword (`levi talismans want <keyword>` asks INFO itself).
- Captured INFO: `blackdragon` (7 pieces at level 7, the acid sac at level 3; completed in Ashaxei's Mirror) and
  `khalas` (four level-1 pieces: parchment, ink, compass rose, routes). The four incomplete talismans of our list
  (brainjar, golemgateway, aeyr, thoth) are in `raw/live/talisman_info_2026-12-24.txt`: four level-1 pieces each.

## For our code

- Level-1 equivalents: needing `n` pieces of level `L` with `h[l]` held at each lower level, the pieces of level `l`
  needed are `2 * created[l+1]` and the lack at level 1 is the count of level-1 pieces still to find
  (`ataxiaTalis.plan`, tested with 64 level-1 for one level-7 piece, and 2 level-6).
- A piece of a HIGHER level than required is not counted as held: it must be split (UNVERIFIED that the game
  refuses a higher piece for a lower requirement; the tracker is the cautious reading).
