# RCA: the Bard's song, his shield and his dance in a wade (2026-12-24)

The readiness check of a Bard before the maintainer wades with one (board row q35). Four readers searched the code, the raw records and the decision logs; a
second reader tried to refute each finding with the real files. 27 findings: 25 stood, 2 were refuted. This page holds the HIGH ones. Players had all of this
code; the oldest part is of v4.7.232. No death is proven to come from one of them.

| # | Severity | What was wrong | Why it was missed | What prevents it |
|---|---|---|---|---|
| 1 | HIGH | The 3 s hold of a compose stands above the danger level. Driven at 20% and at 8% health with no way out, the round sent nothing: no shield of the last stand, no wand of reflection. Not seen live: the lowest health of 83 such holds with denizens in the room was 74% (OURS, UNCHECKED) | The hold was written for the race with the attack, and its test asked only whether the attack waits. Nobody drove the round at low health with the hold on | `ataxiaBasher_bardComposeHolds` (basher/001): an escape or a line of the danger level (`ataxiaBasher_bardDanger`) ends it. `test_bard_wade_ready_2026_12_24`, "a song in flight mutes no emergency" |
| 2 | HIGH | The compose sent `queue addclear free` and asked nobody. A step out that waited for balance was deleted | Its author thought of the attack's queue only. `ataxiaBasher_queueOwnedWhy`, the one question for this, came later (2026-12), and this send was not on the list of its askers | The compose asks it. The same test, "the song asks who owns the queue" |
| 3 | HIGH | Only `remove lyre` was in the queue: Mudlet splits a sent line at each `;`. `wield lyre` ran at once with both hands full ("You have no free hands to wield a Lasallian lyre."), so the song failed, and nothing read that answer. In the wades of 2026-12-19 there was no scherzo and no sonata for 38 to 803 s (OURS) | The comment beside it and `bard.md` said "one queued line", and the test compared the text that we send, not what the queue holds. The same fault was known for the bash round (CONFLICTS #53) and fixed there only | One server alias (`lvsong`). The song is owed until a line of the game says that it plays, and it goes again. `test_bard_compose`, 22 cases, with the game's lines through the real trigger patterns |
| 4 | HIGH | With the Hunter's Avatar the lyre stayed in the hand of the shield: the claws' round wielded nothing, and the class round came with a denizen's shield only. The Bard stood in the wade without his Shield of Absorption | The Avatar's round lists the riders of each class that cost nothing, and the wield was left out as "hands". The song's need of that hand was not in the picture | `lycRiders` wields both for a Bard. The same test, "the Hunter's Avatar of a Bard" |
| 5 | HIGH | Under the claws no Songstep dance ever went, so the floor of ripple 25 (Hawkstep, 25% less damage) was gone for the rest of the wade: 827 rounds of the Avatar on 2026-12-19, up to ripple 53, five deaths, none in Hawkstep (OURS, UNCHECKED) | The Avatar's round is asked before the class round, and the dance is asked inside the class round only. The table of the riders said "costs balance" and did not weigh the floor | `ataxiaBasher_lycanRound` asks for Hawkstep. The same test, "Hawkstep goes under the claws from ripple 25 on" |

Nine smaller ones were fixed with them (MEDIUM and one LOW), each with a test that fails when the fix is out: the answer of PERFORMANCE SHOW with seconds, a dance or
a harmless flourish as the hit of a pull, the footwork flourish that our own next round wiped, `nomos` in place of `paean` with Warmarch on a punctuate, two
attacks in one shield round, the boon advisor's points for Name That Tune, the false bonus from the back, the damage of the paean, and the frozen tempo under
the claws.

**The first repair of 1 was too narrow.** It ended the hold at a fixed 50%. A fresh reader drove the round at 51 to 55% with Echo of Nemuritoaure, where the last
stand starts at 55%, and the shield still waited for the song (the same with a saved `escapeAt` or a high `panicHp`). The number was mine, and the danger
level has lines of its own. The hold now asks those lines. The same reader found that a shield behind a queued song would wait for the song's 2.12 s of
equilibrium (MEDIUM, by the queue's order in `kb/mechanics/balance-and-queueing.md`, not seen live): that shield now clears the queue first.

**The second repair had two faults of its own (MEDIUM), found by a third review.** (a) It took the song out of the queue only when a shield went. Under
paralysis, aeon, a web, a stun or a transfixation no round and no shield goes, so the song stayed, and `free` runs at the cure: the song came before the
shield again. The cause was the question "what does the next round clear?"; the right one is "what waits in the game's queue while we can do nothing?".
Now the song leaves the queue on the first prompt in danger, above the binds, and the send wrapper knows whether the song is still there and alone.
(b) It asked whether health is under the last stand's line, and one part of that line is a raw number (3000). A Bard whose full health is lower than that
was "in danger" at 100% in an empty room, and never got a song in the tower. It asks now whether a stand is on or would start. Both came from a line that
was copied without its conditions. The cases are in the same test: "a queued song leaves the queue when danger comes" and "a song needs no danger that
is not there"; 29 break-backs, each caught. Two more readers then drove this third repair (704 sequences and a random walk over a model of the game's queues) and
found LOW points only: a DIAGNOSE behind the song kept the song in the queue, and no test asked for the escape half of the question. Both are repaired.

## What they have in common

- **A hold or a queue line that was written alone.** 1 and 2 are the same omission: the compose is older than the escape's rules, and nobody asked again when
  those rules came. The question for each send that clears a queue is `ataxiaBasher_queueOwnedWhy`, and for each hold above the danger level: what ends it at 20% health?
- **A round that takes the place of another one takes its duties too.** 4 and 5: the Avatar's round replaced the class round, and the duties of that round
  that are no attack (the wield, the dance) were lost.
- **The test compared our text with our text.** 3: what the game's queue holds after Mudlet's split was in no test. The same for the second repair: its test
  looked at the line of the shield, and not at what the queue holds while no line goes.

## Left open

- The game has not run this code. Live checks 970 to 974.
- A Bard's backflip that the game refuses because of a hurt leg gets no answer (LOW): `S.onEscapeLegRefusal`, mnemosyne/009, asks for a leap or a tumble only.
  Not built here, because five other branches change that file.
- Patience of Mind has no point for its 25% bonus psychic damage (LOW): `M._dmgBoostFrom`, mnemosyne/011, reads one damage type.
- The explorer's ordinary step and the song wait in the same queue, and each deletes the other (LOW). Today the song wins: the watch of the step
  (`M._stepPoll`, mnemosyne/008) sends the step again, and a deleted song costs one of its eight tries. Letting the song wait for each step would leave it
  almost no clear room, so it stays.
- A song that gets no answer in rooms full of denizens costs up to 23 s without an attack in one walk: eight tries of 3 s (LOW, accepted: without its song
  the Bard has no healing and no cure from it).
- A Bard with 3000 maximum health or less and the boon Roll Hide gets no song in a clear room of the tower (LOW): `ataxia_escapeOwnsEq` (mnemosyne/009) says
  "at the panic floor" at full health there. Not built here, because other branches change that file.
- In the 0.3 s behind an attack round nobody asks whether the song must go (LOW): the next prompt does. A card draw behind the song keeps the song in the
  queue (LOW), because the card would be lost with it.
- Flee from a named player (no command sets it) and the Bloodshield rounds between 51 and 59% health wait for the 3 s of the hold (LOW, older than this work).
- What Harrying and Wavedance do for a CLAW is not known, so under the claws only Hawkstep goes.
