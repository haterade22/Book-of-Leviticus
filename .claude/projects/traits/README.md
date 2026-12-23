# Trait plans: the right traits for the class and for what we do (`traitPlans`, v4.7.827)

The maintainer, 2026-12-22: "I want a system that changes my traits based on what I am doing and what class needs what, automatically. We
have the artefact to reset traits." **Facts about traits:** `kb/mechanics/traits.md`. **Design, decisions, open points:** `docs/plans/trait-plans.md`.
**State:** built and tested against a small fake game. No reset has been done in the live game yet (live check 853).

| File | What |
|---|---|
| `src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/060_Trait_Plans.lua` | the sets, the change, the automatic part, `traits ...` |
| `src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/031_Traits.lua` | reads TRAIT LIST KNOWN (triggers 792, 793, 812): `ataxia_hasTrait`, `ataxia_assessFree`, the login reading |
| `src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/019_Go_Wade.lua` | step `traits` of `gowade`: hunting traits before the walk |
| `src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/026_Fight_Log.lua` | the end of a fight with a player starts the wait for the PvP set |
| `src_new/scripts/levi_ataxia/levi/levi_scripts/gear_system/002_Armour_Paragons.lua` | a swap sends no trait selects while `traitPlans.owns()` |
| `src_new/tests/test_trait_plans_2026_12_22.lua` | a fake game with slots and a grimoire: late, refused, silent, with rows for empty slots, a closed Mudlet, a class change |

## Commands

| Command | What it does |
|---|---|
| `traits` | sends TRAIT LIST KNOWN and reads it |
| `traits plan` | the traits we have, what hunting and PvP want, when the grimoire is ready. It sends nothing |
| `traits go [hunt\|pvp]` | the change. With slots that a reset left empty it only fills them |
| `traits set <hunt\|pvp> <a>, <b>, <c>` | your own three major traits for this class |
| `traits auto on\|off` | the automatic change. It works only after one change that was proven |
| `traits cooldown <hours>` | how often your grimoire resets (2 by default, 12 for the older one) |

## How a change runs

1. `blocked()`: not in the tower, not with the basher on, no blow for 10 s (60 s for the change after a fight), balance and equilibrium up, no fight recorded, not in Dragon or Elemental form,
   the grimoire ready.
2. Read the list. The wanted set is there: stop. A major slot is empty and nothing is saved: stop, the player fills it.
3. **Save the old slots** in `ataxia.settings.traitPlans.pending[class]` and write them to the disk. A save that raises an error stops the change;
   a write that fails without an error is not seen (`saveTable` ignores what `table.save` returns).
4. READ GRIMOIRE, then read the list: the same three major traits = no reset yet; look again after 5 s, then say NOT RESET, and read once more after 60 s.
5. Select each trait in the order of the slots. "You have no free trait slots." at the first one = no reset.
6. Read again: try a missing one once more, then name it (MISSING). All there = DONE, `pending[class]` ends, and the automatic part is on.

A class change in any step stops the change: no select goes to the other class.

## State

| Where | Fields |
|---|---|
| `ataxia.settings.traits` (saved) | `list` (names), `slots` (level -> name), `class`, `at` |
| `ataxia.settings.traitPlans` (saved) | `auto`, `proven`, `resetAt`, `refusedAt`, `resetSecs`, `sets[class][act]`, `pending[class]` = `{slots, act, at, refusedAt}` |
| `ataxiaTemp.traitChange` (session) | the running change; `traitPlans.running()` |

`pending[class]` with fewer filled slots than it names = `short()`: the next reading says UNFINISHED, `traits go`, `gowade` or the end of a fight fill the slots (the last two once
`proven`; the cooldown and a refusal do not count, because no grimoire is needed), and an armour swap stays out. Any reading with full slots ends the record (after a refusal only 10 minutes later).

## Traps

- **A reset destroys nine slots.** Why the record is on the disk, for each class: `docs/reviews/rca-trait-reset-refill-2026-12-22.md`.
- **What an empty slot looks like in the list is not known.** A major trait counts only with a name in `GROUP`; 031 drops "(Empty)" and the like. After live check 853: put the
  real text into the test and into `kb/mechanics/traits.md`.
- **`T.SETS` is for the maintainer's character.** Another player's set comes from their own traits: only Lucky and Health Inspector change places.
- A local helper called `select` hides Lua's own `select`, and then `select(2, ...)` sends a game command. The helper is called `choose`.
