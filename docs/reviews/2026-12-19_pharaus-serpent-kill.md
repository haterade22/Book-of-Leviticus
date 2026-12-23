# A Serpent kill from the victim's seat: Pharaus kills Mystor (Shaman), 2026-12-19

Log: `kb/raw/logs/2026-12-19_mystor_shaman-vs-serpent_loss_3f12b882.txt` (ANOTHER PLAYER: Mystor's seat; rows are
`<Central time> <game line>`). First share: Gemini (one run, report kept out of git); Claude checked each claim marked
CONFIRMED at its row or line. The rest is UNVERIFIED until checked.

## The kill (CONFIRMED, rows 3036-3112)

Truelock, then `impulse vertigo voyria` (22.367), a DSTAB that gave recklessness (24.040), then TWO scytherus bites by
impulse (25.781 "You have been afflicted with scytherus."; 27.532 the second bite, scytherus already held: "You scream out
in agony as a vicious venom tears through your body." again), two toxic relapses (28.705, 29.910), and the death at
18:27:29.911, standing: no prone, no execute.

## What our round builder does in the same state (CONFIRMED in `serpent/002_Serpent_Offense.lua`)

- At truelock the strategy is `lock_reinforce` until `serpent.state.voyriaSent`, then `finish` (`002:4408-4414`).
- `finish` sends a DSTAB: the class lock venom, else voyria, plus one more (`002:2154-2166`). It never bites scytherus.
- `lock_reinforce` bites scytherus only `not haveAff("scytherus")` (`002:2944`), so never a second time.
So where Pharaus killed in 7.5 s (ANOTHER PLAYER) after the voyria impulse, we would DSTAB voyria and wait.

## Findings to build (the Serpent fixes, due 2026-12-22)

| # | Finding | Verdict | Evidence |
|---|---|---|---|
| 1 | At truelock with addiction + nausea up, keep biting scytherus (camus) after voyria, also when scytherus is held | CONFIRMED gap | rows 3064-3112; `002:2154-2166`, `002:2944`, `002:4408-4414` |
| 2 | Against a Shaman, selarnia blocks Daina/Purification (`kb/afflictions/class-cures.md:50`); our 002 never sends selarnia | CONFIRMED absent in 002 (grep: no match); that Purification broke the lock at 17.970 is PLAUSIBLE (the cure line, not the ability, is in the log) | rows 2966-2970 |
| 3 | `impulse <mental> slike` as the truelock closer when anorexia is the missing piece | UNVERIFIED | rows 2945-2952 (Gemini) |
| 4 | `impulse stupidity notechis` (notechis by impulse; our weapons never use it) | UNVERIFIED | rows 2792-2797 (Gemini) |
| 5 | Two-word hypnosis chain nausea then hypochondria | UNVERIFIED; the 2026-12-02 model favoured one word (`.claude/classes/serpent.md`, "The chain that rides") | rows 255, 835, 2603 (Gemini) |
| 6 | Outdoors darkshade without a lightwall to pull the target's eats onto ferrum | UNVERIFIED; needs the simulator | rows 2575-2940 (Gemini) |
| 7 | Re-send DISPEL on each re-entry, not once per target | UNVERIFIED | Gemini: 36 dispels |
| 8 | We already flay rebounding before a DSTAB; Pharaus twice swung into it | BEAT, UNVERIFIED | rows 982-986, 1193-1198 (Gemini) |

Each change gets a test that fails without it and, for 5 and 6, a simulator run first (`.claude/skills/outside-team`, phase 6).
