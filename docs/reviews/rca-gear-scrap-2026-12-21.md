# Root causes: the first version of `gearaudit scrap go`, 2026-12-21

For the next refresh of the checklists. The change was the branch `feat/gear-scrap` (commit `510d932a3`): scrap all gear but the
best of each set, slot and category. An independent review read it before the push and found two HIGH faults, both in code that destroys
gear for good. Neither reached the game. All findings were confirmed at their source line, and all are fixed in the commit after the review.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | The keep rule kept an unworn piece beside the worn one only when it had MORE points. At equal points it went, whatever its rarity and months. So with 8360 worn (one month left), its twin 5457 (56 of 60 months, the same effect) would go to the scrap | The author wrote a test that asserted it: "an equal and a worse one go". The code had a function for equal points (`gearAudit.tieBreak`) and used it for the order of the unworn pieces, but the comparison with the worn piece was a second, separate one | `getScrapRecommendations` asks `tieBreak` there too; the test holds the real pair 5457 / 8360, and one for the rarity |
| 2 | HIGH | A run that stopped between GEAR JUNK and the CONFIRM left its tags on, and only printed the GEAR UNTAG command. The next run took each tagged piece for the player's own order, with no keep rule: also a piece that had become the best of its group, and also in a scrap of another set | Each safety gate was tested alone, and each test ended at "no CONFIRM". No test ran the command a second time after a stop. The state that a stopped run leaves in the GAME was not on the author's list of states; only our own tables were | First a file with the ids that LEVI tagged (`gearAudit.leviTags`): the wrong design, see "The second review". Now the keep rule judges a tagged piece like any other one. LEVI still sends GEAR UNTAG after a stop, and `scrap <set> go` refuses while junk outside the set exists |

## Why each checklist missed this

The checklists did not run before the review: the author's own tests were the only check until then, and the review found both.

- `state.md` asks about our own state after a reload or a disconnect. It could also ask: what does a run that stops half-way leave behind in
  the GAME (a tag, a queue entry, an open trade), and what does the next run take that for?
- `tests-and-tools.md` could ask: does a test assert a loss that nobody asked for? "An equal one goes" was the author's reading; the maintainer
  asked for the best one to stay.
- A command that cannot be undone needs a test of the second run after each point where the first can stop.

## The second review

It read the fix of the first one. Most of its findings were in the file that remembered who had given a junk tag.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | A worn piece that changed after the audit (GEAR TRANSFORM) held the place of its group with its OLD effect, so the best unworn piece could go | The list was compared with the audit for the pieces that go, not for the one that stays | A worn row that is not the audit's stops the run and asks for a new `gearaudit`. A restore changes only months and stops nothing |
| 2 to 4, 6, 7 | one HIGH, the others lower | The file could be lost, not writable, corrupt or from another character, and it could name a piece whose tag the player had taken off and put on again. In each case a leftover tag counted as the player's order, or the player's order as a leftover | Each fix of the file was a new state to keep in step with the game | The file is gone. No code needs to know who gave a tag |
| 5 | MEDIUM | A list with a filter after the CONFIRM deleted good rows from the saved audit and said ERROR | "Not in this list" was read as "gone" | DONE needs a list with every other row of the list before the CONFIRM; else nothing is saved and the audit no longer counts |
| 8 to 10 | LOW | A stopped run did not look whether its tags came off; equal points of another stat or damage type did not count as unlike; the words for pieces that wait at the cap | - | One look at the list; `unlike` compares the game's sentences; "This run does not scrap them" |

**Why the file was the wrong design.** The question was "may this piece go?", and the file answered another one: "who gave this tag?". That answer lives in the past, so it needed memory, and
a memory can be wrong in as many ways as it can be lost. The game's own list and the keep rule answer the real question at the moment of the CONFIRM, with no memory. The first review's
finding asked for the file, and the author built it without this question. A fix that adds saved state to a safety gate is a sign to look for an invariant that needs none.

**What the checklists could ask:** which one sentence must be true at the moment of the thing that cannot be undone, and does ONE place check it from fresh data directly before? The gates of
the first version were each right and were spread over four functions, and none of them looked at the piece that stays. Now `gearAudit.scrapGate` is that place, and a test with 200 random lists and
events judges each CONFIRM by the game's books, with a score of its own.
