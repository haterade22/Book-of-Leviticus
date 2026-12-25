# Root cause: a way round over a door that never worked, 2026-12-24

The look through walked doors after a death, and the way round a room that waits (board q46, v4.7.860). Three readers before the push: state, commands with saved data, tests. Every fault here
was found by reading and by probes on the real sources; none reached the player.

| # | Severity | What was wrong in the first cut | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | The new search for a way round (`heldStep` as the filter of `MAP.path` and `MAP.pathKnown`) knew the exits that the server refused, but not the doors that the sweep had given up on (`explore.failed`: a wall that stands, the ice, two timeouts). With no walked way round, `MAP.pathKnown` offered such a door between two known rooms, and the step was tried again without end: 39 times in a probe of 40 ticks, 390 s. The old code went back through the held room, 7.5 s | The filter was built from the one function that the old route used (`condemnedStep`). Its comment says why `failed` is NOT in it (a timeout can stand on a real exit), and I took that for the new search too. All my maps had only doors that work | `roundTo` leaves out every door with the mark. The last search is the old one, so nothing is stranded. Test "a door that the sweep gave up on is no way round" |
| 2 | (old) | The old search had the same hole when the walked map has a gap and the only link is such a door | It needs a dropped edge (dementia, a drag); no record shows it | `noStep`: no search takes a never-walked door with the mark; the sweep then gets its one second chance. Test "no walked way at all". A WALKED door with the mark stays open, see "Open" |
| 3 | MEDIUM | With the goal itself held, the filter blocked its last step, so the search fell back to the shortest way, through ANOTHER held room, and the line said that no other room was free | The two holds were tested one at a time | The goal is no obstacle on the way to itself (`roundTo(goal)`); two tests with two holds |
| 4 | MEDIUM | The walks to a lava door had neither the look nor the way round | They send their own steps, before the patrol's part of the tick. I had searched for `_nextPatrolStep`, not for each `_exploreMove` | `M._walkPrepared` before both, `roundTo` in `lavaFreePath`; four tests |
| 5 | MEDIUM | After the pause the way down is looked at by the restart (023), not by the sweep, so a deadly room below got no word and no row | The test put a stub in the place of the restart's look, with nobody below | The restart notes the room itself; its lines name the sum. The test drives the real restart |
| 6 | MEDIUM | `swarm.leaveRate` 0: the command said OFF, and the looks went on | The new rule asked the switch, not the line | `M._looksAgain` asks both; test |
| 7 | MEDIUM | Senseless Flurry's numb went up at walked doors too, with the equilibrium still down after the look: the numb and the step then run together and the step is refused | The bloodshield's test (`M._newDoor`) is the numb's as well | The numb stays with the doors that we never walked. The same fault at those doors is OLD and open, see below |
| 8 | HIGH (old, since 2026-12-21) | With two lava rooms in a ripple the look into the lava walked to and fro between their doors without end: no patrol, no pause. A lava room was named by its cell, and the map counts its cells from the room that we stand in (`MAP.relayout`), so neither room ever counted as looked at from the other one's door. Not seen live with two rooms; its cause was: on 2026-12-23 12:18:27 the line of one walk to one lava room came at each step | The tests' ripple began in a room of the grid, where the cells stay. A real one begins in the holding room above it. Found by the fourth reader's random grids | The number behind the door names it, else the door (`lavaRoomId`): nothing from the grid. Four tests with a ripple that begins in the holding room; the same reader read the correction, and its point about a map in two parts is in it |

LOW, corrected: the hold of a room stayed when a tumble or a drag brought us in; the wrong words at a room that another door's look holds; no reason in the last pass at a room of our death.

**Why each checklist missed this before:** nothing was pushed; this is what the review is for.

**Lesson.** `.claude/AGENTS.md`, "A filter behind a shortest-path search throws the target away", second part: a search with a new filter finds NEW ways, so ask what is wrong with those.

**The fourth reader** read the corrections and let the old and the new 008 walk through 1,610 random grids (one probe, UNCHECKED). No systematic new way to move without end. In 8 grids the new
version did worse: 6 with doors that failed also when walked (one traced: the open point below), 2 with lava, one room more missed in each (not traced). And two OLD endless loops, in both versions:
row 8, corrected here, and the one below.

**Open (old):** a WALKED door that the sweep gave up on (a wall that stands with `mnem swarm leap off` or after the leap cap, two timeouts) is tried again without end, also when free ground is
reachable: the last search takes it, and nothing ranks it after the rest. It must not close at the first mark: with doors that fail twice and then work, that lost 175 rooms instead of 16 in 80
grids. Ledger T153.

**Open (old):** a Monk with Senseless Flurry at a NEW door: the numb goes 0.1 s after the glance, while its equilibrium is still down, and it does not ask how many the glance showed (its own rule in a
room is: not with a crowd). By our queue rule (`kb/mechanics/balance-and-queueing.md`, "Two entries that wait run at once") the step is then refused, about 8 s each time. No raw record of a Monk in the
tower exists since 2026-12-21, so the cost is not measured.
