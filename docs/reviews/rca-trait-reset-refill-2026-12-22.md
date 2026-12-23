# Root cause: a trait reset could leave nine empty slots and forget what was in them, in the first cut of v4.7.827, 2026-12-22

The change was the branch `trait-plans` (`misc_scripts/060_Trait_Plans.lua`): READ GRIMOIRE clears nine trait slots, then LEVI selects each
trait again. One reviewer (Opus) read it before the push and ran it against a small fake game. It reached no player. That the game behaves
as in rows 1 and 3 is not known: the lines and the time of a reset are not captured (live check 853).

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 1 | HIGH | When the list has a row for an empty slot (CLASS LIST writes "(Empty)"), three "major traits" were there, so LEVI said NOT RESET, stopped, and saved "(empty)" as our traits | The test's fake game printed no row for an empty slot. The code said "what the list looks like is not known" and then relied on one form of it | Only known names are major traits, the reader drops placeholder rows, and "not reset" means the SAME three as before. Test: four placeholder texts |
| 2 | HIGH | The list for the refill lived in a Lua closure. A lost link or a closed Mudlet lost it, and the next reading overwrote the saved slots | The author listed what can go wrong with the game's answer, not with our own process | `pending` is on the disk before the reset; the next reading says UNFINISHED and `traits go` fills with no reset. Test: Mudlet closes after the reset |
| 3 | HIGH (plausible) | A reset later than 2 s: the old list was read, "Your traits are as they were" was said, and the slots cleared afterwards | The wait was a guess, and the text claimed more than was known | A second look after 5 s and one by itself after 60 s, no claim about the traits, and `pending` stays while slots are empty. Tests: 3 s and 40 s late |
| 4 | MEDIUM | A class change in the middle: the selects went to the new class | The same as row 2 | Each step compares the class and stops. Test |
| 5 | MEDIUM | An armour swap could fill the cleared slots with its own traits | `owns()` was written for full slots only | `owns()` is true while a reset is not filled again |
| 6 | MEDIUM | The older grimoire needs 12 hours, not 2 | The maintainer's artefact was taken for everybody's | `traits cooldown <hours>` |

**The second review read the fix and found two HIGH defects in it:**

| # | Severity | What was wrong | Why it was missed | What prevents it now |
|---|---|---|---|---|
| 7 | HIGH | One `pending` for all classes: Runewarden stopped in the middle, then a change as Magi overwrote the record, and the Runewarden's traits were gone. The grimoire counted as ready, because only a finished change stamped it | The test of row 4 went to the other class and straight back. Nothing was done in between | One record for each class, and the stop stamps the grimoire. Test: a change in another class in the meantime |
| 8 | HIGH | After NOT RESET the text named `traits plan`, which reads nothing, and the record lapsed after 1 hour even with nine empty slots | The test sent the command that works, not the one that the text names | LEVI reads the list again by itself; the record has no end in time while slots are empty. The test waits 3 hours and follows the printed words |
| 9 | MEDIUM | A record that was filled by hand stayed for ever: weeks later an automatic change would have put old traits into slots that the player had emptied | Only our own success ended the record | Any reading with full slots ends it |

Four LOW findings were fixed as well: the maintainer's sets applied to every player, one clock for two waits at `gowade`, a cooldown that
started before the reset was proven, and a wrong count in a comment. Each part of the fix was taken out once, and a test failed.

## For the checklists

A sequence that DESTROYS something and then rebuilds it: write what is needed for the rebuild to the disk before the destroying command, and
clear it only when the game shows the rebuild is whole. One record for each thing that can be half built at the same time. Then ask for each step: what if this is the last step that runs?
A message that tells the player what to type is a claim: its test types exactly that.
