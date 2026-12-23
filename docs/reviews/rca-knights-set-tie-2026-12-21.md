# Root cause: on the `knights` curing set nausea was cured before paralysis, 2026-12-21

**Found by** the improvement search of 2026-12-21 over our fight logs (finding curing-2; a second reader confirmed it and corrected the count).
Severity HIGH: curing order in a player fight. No death is attributed to it.

**What.** The game's list of our sets (`kb/raw/live/2026-12-16_curingsets-read.txt`, OURS) has paralysis and nausea both at priority 3 on `knights`. In
`kb/raw/logs/ours/2026-12-16_085948_Arcturus.log` (296 s on that set), with both on us and no eaten affliction in the priority slot, the server ate
ferrum (nausea) 13 times, magnesium (paralysis) once and aurum once: 13 of 15. At about 1.6 s of herb balance each that is at most 21 s of
later paralysis cures. UNCHECKED: one reader's count, not repeated. The tie with the kelp afflictions did little harm (magnesium first 10 times,
aurum 3), and on `infernal`, where nausea is at 4, magnesium went first 25 times of 25. The maintainer's rule is "paralysis and nausea first"; it never
asked for nausea BEFORE paralysis.

**Why it was not seen.**
1. The set's values are the player's own and older than our code; the audit of 2026-12-16 compared them with what each class gives and looked for
   values that were too LOW. A tie was not a question it asked, and nobody knew how the server breaks one.
2. The audit's own row for this set (asthma 2, over paralysis at 3) would have put a second affliction before paralysis. It was never
   applied (the last sync row for the set, 2026-12-17: "1 differ from the package, left").
3. A row that waits was named once, as a number, in the scroll of one login. Nothing said it again.

**Fix.** Rows of `ataxia/ataxia/011_Curing_Class_Rows.lua`: `knights` paralysis 2 and asthma 3 (was a pending 2); `waterlord` paralysis 2, because the read
shows the same tie there (paralysis, nausea, addiction and lethargy at 4, under asthma, weariness, clumsiness and stupidity at 3); no Water Lord
fight was measured. **The rows change nothing until the player runs `levi curing sync apply knights` and `levi curing sync apply waterlord`**; the
rule that only the player writes over his values stands. The client now names each waiting row with its two values and the exact
command, and says once in each later session which sets still wait.

**Harm.** Nausea waits one eat longer when paralysis is up too.

**Not covered.** The server's sets as they are today (the last full read is of 2026-12-16). Other sets have the tie or worse and were not
touched, because no fight on them was measured: grep the filed read for the line with `paralysis` before you trust one of them.

**Tests.** `src_new/tests/test_curing_rows_tie_2026_12_21.lua` (the rows over the filed read; what is eaten comes from the game's WHATCURES),
`src_new/tests/test_curing_sync_2026_12_16.lua` (the message, the reminder, the applied old asthma row). Seven break-backs, each failed a test. Live check
820.

**For the checklists.** In a priority table, ask of each important affliction what stands at the SAME number, not only what stands above it.
