# Root cause: "no attack on the whole room while he is our guest" did not reach the round that was already queued, 2026-12-24

Three reviewers read the branch before the push (Opus: state and triggers; Opus: commands and saved data; Sonnet: tests). A fourth (Opus) read the fixes as new code, a fifth (Opus) the last eight attacks. Nothing of it reached the player.
The rule: Ironbeard walks into a wave ripple with a present and goes 20 s later; an attack of ours on the whole room hits him too, and he strikes back until he goes (`kb/mechanics/mnemosyne-bosses.md`).

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH (first cut) | The rule was asked when a round is built. The round that waited in the server's queue when he walked in was built without him, and the game ran it (OURS, 2026-12-21: queued 10:07:23.397, he came at .496, it ran at 10:07:24.365) | The test put him in the room first and then built a round. The order "we have built, he comes" was in no test and in no note | His arrival builds the round again at once, after the state is set. A test counts the call and reads the state at the call |
| 2 | MEDIUM (first cut) | The kept hit of a hit and run goes into his room from next door. There the room's list had taken the flag down, so a kept CLAW could become a FRENZY | The flag describes "our room", and this attack is made in one room for another | The trip remembers when it saw him; `ataxiaBasher_refreshHit` asks. A test drives the trip on the real swarm |
| 3 | MEDIUM, three times (first cut) | DEEPFREEZE, the Blademaster's two storms and the execute of BISECT with Thunderclap did not ask | The places were found through the callers of an older rule (`ataxiaBasher_areaHeld` for Haemophiliac), which leaves these out on purpose | Each asks, with a test. The one list of what asks and what does not: `.claude/projects/basher/05-safety-systems.md`, "No attack on the whole room" |
| 4 | MEDIUM (the fix of 2) | A trip that begins with the step out never sees a prompt in his room, so it did not remember him, and the way back in could carry FRENZY | The fix was written at the prompt in the room; the trip has a second way to begin | The trip is born with the moment (`guestAt` in its constructor, `mnemosyne/009`). A test drives the trip that leaves first |
| 5 | MEDIUM (the fix of 3) | TYRANNY and SUMMON HANDS OF THE GRAVE (Army of the Dead) did not ask. Behind it 17 more attacks of eight classes: 9 found by a grep, the last 8 only in the texts of the boon census | Each pass added the attacks that it had been told of. The page said "the area spells of other classes do not ask", which hid the size of the gap | All 29 ask. The test reads the census (`boon-use.json`, `mnemosyne/010`) and fails for a boon that we use, that hits all denizens, and that nobody gated |
| 6 | MEDIUM (the fix of 1) | The round that his arrival deletes had stamped its attack as done when it was picked, and nobody gave the stamp back: a dragon's BREATHSTORM never came again in that room, TRAMPLE and TAILSWEEP 19 s and 9 s late | The test put him in the room before any pick. We looked at what the new round leaves out, not at what the old one had written | `ataxiaBasher_guestCame` gives the stamps back before the new round. A test picks, lets him come, lets him go, and asks again; one that ran before he came stays used |

## Why each checklist missed this

The checklists found it; the author's own pass did not. Three questions for the author, before a review starts:

- **A new hold: what of this kind is already on its way when it begins?** The server's queue, a kept hit, a replayed rider, a chain that holds the dispatcher (`.claude/AGENTS.md`, "A new hold on an attack does not reach what is
  already queued or kept").
- **A new hold: which attacks have this effect?** Search for the effect in a list that is complete (the boon census), not for the callers of the rule that you extend, and let a test read that list.
- **Something that I delete from the queue: what had it written when it was made?** A pick stamps its room or its clock before it runs.
