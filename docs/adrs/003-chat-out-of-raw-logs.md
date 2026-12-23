# ADR-003: Other players' chat stays out of git and out of `kb/raw`

**Status:** Accepted
**Date:** 2026-12-17
**Decision by:** the maintainer (standing rule, 2026-12-17)

## Context

The fight recorder (`misc_scripts/026_Fight_Log.lua`) keeps every game line of a fight, chat included: party calls, tells, says, city,
clan and market lines. `tools/fightlog_import.py` copied each log into `kb/raw/logs/ours/` unchanged. By 2026-12-17 the 60 filed logs held
12,529 rows that the filter removes (they carry other players' words). `kb/raw/` is evidence and is "never edited" (`AGENTS.md`), and git keeps every
version for ever. The maintainer's rule: other players' words stay out of git and out of `kb/raw`; they may live only in the local
`.chat/` folder beside the worktrees (`tools/chat_import.py`). The Share cleaner (`S.clean` in `053_Fight_Share.lua`) already has the
rules that separate chat from game text for the upload, and it fails closed.

## Decision

1. **One filter, ported once.** `tools/chat_filter.py` is the Python port of the Share cleaner's chat rules: the rows a GMCP `C` mark
   tags, rows that open with `(`, rows with a quote or a word of speech, the words of a quote that goes on, the wrapped speaker, `Name: words`,
   bracket tags. Differences from the Lua, each with its reason: the game's answers to our own configuration (queue, curing, target
   families, `Alias "x" will now ...`, `[System]:` and `[Curing]:` rows) are not chat and stay, because the timing tools read them; a
   `Name:` head opens with a letter (a numbered list is not a speaker); a word of speech alone does not drop a queue echo
   (`say X. was added to your equilibrium queue.`). Tests: `tools/test_chat_filter.py`, with the chat cases of `test_fight_share.lua`.
2. **New logs are filed without chat.** `tools/fightlog_import.py` runs the filter on the copy and writes `# chat rows removed: N`
   into the header: a count, never the words. The Mudlet folder keeps the full log.
3. **A one-time rewrite of the filed logs**, the only exception to "never edit `kb/raw`": `python tools/chat_filter.py --rewrite`
   on 2026-12-17. Every row that is not chat is byte for byte the original; each rewritten log differs from its old self by removed
   rows and one added header line (checked with `git diff --numstat`: 58 files, 58 lines added, the rest removed). The exception, its
   date and reason are recorded in `kb/raw/logs/README.md`.
4. **A gate.** `tools/check_chat_in_raw.py --check` (CI step `chat-in-raw`, with `chat-filter-test`) fails if any `ours/*.log` row is chat by the filter.
5. **Citations follow the rows.** Removing rows moved line numbers. Every `ours/<log>:<line>` citation in the repository was remapped
   with the old-to-new line map (a citation of a removed row was left and listed in the report), the generated pages were rebuilt, and the
   simulator source ledger was re-stamped only where the cited text is the same game rows.

## Consequences

### Positive
- The repository holds no other player's words from our recordings, with a machine check that keeps it so.
- The filter has one definition for the upload and for the archive in two languages, with the same test fixtures.

### Negative
- The history of git still holds the earlier versions of the logs (a history rewrite is a separate decision and is not made here).
- The filter fails closed, so some game rows with a quote or a word like "says" went too (an NPC's line, an ability text). The loss
  was 12,529 rows of 221,759 (the sum of the old line counts of the 60 logs); `kb/mechanics/clocks.*` and the values of `kb/sim/rules.json` did not change, only row numbers.
- A branch that files logs with the older importer fails the gate at the merge (alch-spar, veera-spar at the time of writing).
- Citations to a log row that was itself chat point to the neighbouring row now.

## Alternatives Considered

### Keep the logs and rely on the private repository
- **Pros:** no change; the evidence stays complete.
- **Cons:** the repository was made private on 2026-12-16 but the maintainer's rule is about git and `kb/raw` itself; private is not a promise for ever.
- **Why rejected:** the rule is the maintainer's.

### Replace each chat row with a placeholder
- **Pros:** line numbers would not move.
- **Cons:** a placeholder row still tells the importer's readers a chat row was there, and changes row counts the tools read; the maintainer asked for removal.
- **Why rejected:** the removal is simpler and the citation remap is mechanical.

## References

- `tools/chat_filter.py`, `tools/check_chat_in_raw.py`, `tools/test_chat_filter.py`
- `src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/053_Fight_Share.lua` (`S.clean`), `.claude/projects/fight-log/README.md`
- `kb/raw/logs/README.md`, "The chat exception"
