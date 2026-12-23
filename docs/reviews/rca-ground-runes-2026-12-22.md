# Root cause: a rune noted for the wrong room, in the first cut of v4.7.821, 2026-12-22

The change made LEVI remember the ground runes of each room, from the begin line and from the room's own row. One reviewer (Opus) read it before the
push and found the fault in our own raw records. It reached no player.

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | The row of a room went to `gmcp.Room.Info.num`. In a hit and run's in, hit, out both steps print in one packet, and GMCP is already at the second room. On 2026-12-22 15:45:53.791 the swarm room's uruz was noted for the room next door, and nothing took it off: no uruz there for the rest of the ripple, in the very room that the feature is for. In the four records 24 of 817 rune rows stand under another title than the room of GMCP, glances included (a lower bound: rooms with equal names do not show) | The author checked that the runes of a known room did not disappear, not that a new rune belonged to the room. Each test fired the row with GMCP at the right room | A row counts only under the title of GMCP's room, and it replaces what we knew. Test: "two steps in one packet: the first room's row is not the second room's" |

MEDIUM, corrected too: a sketch took the balance that the bloodshield of the next entry needs (the shield goes first now), and "given up in this
room" lasted the whole ripple (60 s now). Each part of the fixes was taken out once, and a test failed.

## The second review (of the fixes)

Two MEDIUM, both read at the source and corrected: the wait next door held the rune for a bloodshield that nobody raised there (it raises it now),
and a broken limb made the game refuse the sketch twice, which rested the rule for the whole recovery (no sketch with a broken limb now). One LOW:
near the end of a recovery dagaz waited for an uruz that would not come. Open, seen once and without harm: two neighbours with the same name in one
packet.

## For the checklists

A question that would have found it: **which room does this line speak of, and can GMCP be ahead of it?** A row that stores a fact of a room needs
a test with two rooms in one packet.
