# Review: windows that are built after the login missed their place, 2026-12-22 (v4.7.824, found before the push)

One Opus reviewer read the first cut of the Room window (`mnemosyne/031`) and of the window places for each screen size (`misc_scripts/058`).

| # | Severity | What was wrong | Why the tests passed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | The places were laid out once, 5 s after the load of the profile. The chat and the game map are built at the login, the Room window after them. They kept the place of the last exit (of the other screen), and 30 s later the exit stored that place over the good one | Each test built all windows before the load | Each window is laid out once for each size, when it is there (`L.late`, `L.placed`), and until then its stored place is kept. Test: "a window that is built after the login gets its place then" |
| 2 | MEDIUM | The head line, the most important one, had 104 characters in a window of 74 to 100 columns | The width test left out the first row | The verdict comes first and a part that does not fit is left out. The test reads every row at five widths |
| 3 | MEDIUM | "bloodshield" stood as ready after the cloak had drained (three minutes with no kill) | The test set the flag by hand | `ataxiaBasher_bloodshieldKillsNow`, a pure read with the drain |
| 4 | MEDIUM | Drawing read the runes through a function that starts a new record when the tower flag falls for a moment: the ripple's runes were forgotten | The function was a stub | A pure read, tested with the real code |

The second review (one Opus reviewer) found one more HIGH in the first repair: "laid out" was kept by the window's NAME. A relog builds the chat and the game map anew under the same names, at the place of
the last exit, and they counted as laid out: the exit stored the wrong place. It is kept by the window itself now, and a window that the player moves is stored at once. Test: the relog and the reinstall in the same test.

## For the checklists

1. **A display calls only pure reads.** A getter that repairs, expires or creates state runs at each drawing, at moments its author never thought of.
2. **"After the load" is not "after the login".** A test of a start builds the windows in the order of a real start.
3. **Remember the object, not its name**, when something can be built again under the same name.
4. **A test that skips one row says why.** The row it skipped was the wrong one.
