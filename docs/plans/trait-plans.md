# Trait plans: the right traits for the class and for what we do

**Asked for by the maintainer, 2026-12-22:** "I want a system that changes my traits based on what I am doing and what class needs what, automatically. We have the artefact
to reset traits." Facts: `kb/mechanics/traits.md`. How it works now: `.claude/projects/traits/README.md`. Task T65.

## What decides the design

1. **The game changes the set with the class.** Each class slot has its own traits, so no reset is needed for a class change. LEVI has to see that each set is filled for that class.
2. **Only the activity needs a reset** (hunting or PvP in the same class), and our grimoire gives one every 2 hours. So a swap is worth it at the start of something long (a wade, a
   raid), never for a short stop. A reset clears all nine slots and fills them again.
3. **Few slots differ.** The minor traits are the same for both. The three major ones decide.

## The plan

| Step | What | State |
|---|---|---|
| 1 | Capture `TRAIT LIST`, `TRAIT INFO` of each major trait, `PROBE 220921`, `CLASS LIST` | done 2026-12-22, `kb/raw/live/2026-12-22_traits.txt` |
| 2 | A set for each class and activity: `traitPlans.SETS` from the maintainer's own aliases, else derived; `traits set` keeps your own in `ataxia.settings.traitPlans.sets` | v4.7.827 |
| 3 | `traits plan`: what we have, what hunting and PvP want, when the grimoire is ready. It changes nothing | v4.7.827 |
| 4 | `traits go`: read the list, stop when it is right; save the old slots (`cfg().pending[class]`); `READ GRIMOIRE`; read again (the same three major traits: look once more after 5 s, then stop); select each trait in the order of the slots; read again, try a missing one once more, then name it | v4.7.827, live check 853 |
| 4b | A reset that is not filled again (lost link, late reset, class change, a trait refused): `pending` stays, the next reading says UNFINISHED, `traits go` fills the empty slots with no reset | v4.7.827 |
| 5 | Automatic, from the first change that was proven: hunting at `gowade` (step `traits`, after the defences, before the walk); PvP within 20 min after a fight with a player, when 60 s passed without a blow | v4.7.827 |
| 6 | The armour profiles send no `trait select` when every major slot is filled | v4.7.827 |

**The first reset is done by hand** (`traits go`), because its lines are not captured. Until it is proven, `auto` only says what it would do, once a session.

## Decisions

- **Leaving the tower does not change to PvP.** One reset in 2 hours: a change at each exit would leave the next wade without Lucky. A fight with a player is the sign that PvP is on.
- **Three major traits decide; the minor ones go back as they were**, by slot (`ataxia.settings.traits.slots`).
- **`pending[class]` is written to the disk before the reset** (a save that raises an error stops the change). One record for each class: the first cut had one for all, and a change in a second class overwrote it.
  It ends when the refill is proven, or when any later reading shows full slots (filled by hand). It never ends by time alone while slots are empty. After NOT RESET a full list is no
  proof for 10 minutes, because the reset can still come; LEVI reads the list again by itself after 1 minute.
- **A class change in the middle stops the change and counts the grimoire as used.** If it was not used, that costs a wait of 2 hours, not nine traits.
- **`T.SETS` is for the maintainer's character** (`ataxia_isMaintainer`). Another player's set comes from the traits they have, with one trait changed, or from `traits set`.
- **The cooldown is 2 hours** (Hasty Adaptation); `traits cooldown <hours>` for the older grimoire (12 hours).
- **Not in Dragon form:** it has its own traits, and no set of ours is known.
- **The list belongs to a class** (`ataxia.settings.traits.class`): after a class change it says nothing until it is read again, 4 s later.

## Open

- What READ GRIMOIRE prints and costs (853). Then a trigger on its line can replace the 2 s waits.
- Sets for the classes that have only the derived rule (Serpent, Infernal, Depthswalker, Apostate, Shaman, Bard, Alchemist, Jester): the speed trait is not checked against their attacks.
