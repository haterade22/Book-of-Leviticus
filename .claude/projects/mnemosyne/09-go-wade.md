# `gowade`: from anywhere into the tower (v4.7.556)

File: `mnemosyne/019_Go_Wade.lua`. Alias: `mnemosyne/003_Go_Wade.lua`. Tests: `src_new/tests/test_go_wade.lua`.
The game facts behind it: `kb/mechanics/mnemosyne-entry.md`.

| Command | What it does |
|---|---|
| `gowade` (or `go wade`) | Starts. After a stop, start it again: each step reads what is already true |
| `gowade go` | Continues after the run stopped to ask |
| `gowade stop` | Ends the run, stops the mapper, turns curing on |
| `gowade force` | The same, but a supply shortfall does not stop it (stage `supplies`, `.claude/projects/supplies/README.md`) |
| `gowade here` | (2026-12-21) The wade step alone, when we already stand at the shattered statue (68155): curing off, the quiet wait, the command. Elsewhere it refuses with a reason and sends nothing |
| `gowade mode ascension [level]\|off` | (2026-12-21, the level since v4.7.829) The mode added to the wade command, saved in `levi_gowade.lua` (`mode`), shown by `gowade status` and echoed before the send. Off or unset (the default) sends `wade mnemosyne`, the Infinite wade. The game has these two modes only (HELP 14.12, `kb/mechanics/mnemosyne-entry.md`); `normal`, a guess of v4.7.800, now means off |
| `gowade hoard on\|off` | (2026-12-23) The stage `hoard`, saved in `levi_gowade.lua` (`hoardOn`). Never typed: on for the maintainer's character, off for everybody else |
| `gowade status` | The step, an active aggression wait (first refusal epoch, elapsed seconds, tries including the refused send), the coin's hour and its 24 h cooldown, and the two 2 h holds below (v4.7.604) |

## The steps

| Stage | Done when |
|---|---|
| `supplies` | `ELIXSUM` and `IR` were read and each cure lasts one long wade (`mnemosyne/025`, `.claude/projects/supplies/README.md`). Below it the run stops before it leaves |
| `check` | `LOOK ME` was read: which of jera, algiz, berkana we have. Astronomy is `ataxia.defences.astronomy`. After a refusal of the orrery in the last 2 h, astronomy is skipped |
| `check` note | Berkana adds no health regen once the regen levels are at 3 (HELP 5.1.1; AUDIT HEALTH 2026-12-16, `kb/raw/live/2026-12-16_audit-health-mana.txt`), so gowade skips it at a level 3 health regen artefact. Each rune read by LOOK ME or sketched is noted in `ataxiaTemp.runeOn` (`ataxiaGoWade_noteRune`); the advisor scores Berkana Surround 0 while berkana is known off. Live checks 232 (does a pre-wade rune last) and 233 (does a sketch work in the tower) |
| `buff` | Nothing is missing and the GMCP class is the one we started with. The class we are in does its own work first, so a Runewarden or Alchemist saves a switch |
| `hoard` | `DEF` or `HOARD BOONS` shows Draconic fury and Draconic intellect, or the trip did not work (it is said, the wade goes on). See "The dragon hoard" |
| `defup` | `systemDefup(profile)` ran, if the profile is empty (a switch empties it) |
| `coin`, `tavern`, `flip` | The coin was flipped, or it is on its 24 h cooldown, or the game said "too soon" in the last 2 h |
| `portal`, `touch`, `wings`, `west` | Rooms 21722, 1226, 51188, 68155. `west` goes WEST from the clouds (the maintainer, 2026-12-02) |
| `wade` | The boon screen (trigger 004), or `GO!` (006) as a backstop |

A 0.5 s tick (`ataxiaGoWade_tick`) runs the stage function. A stage is finished by the game's STATE (class,
defence, room number). These facts come from a line: a sketched rune (trigger 119) or one that is on us already
(128), the orrery's refusal (127), the coin (120, 122, 129), and the wade (001 start,
118 broken off, 004 and 006 in).

## The maintainer's decisions (2026-12-02)

- The run wades at once at the statue.
- If no tavern takes the coin, the run stops and asks.
- The Brass Lantern Inn is the first tavern. The tavern that worked last goes before it.

Ours, with the same idea: a buff that does not land also stops and asks, but only after we are back in our
own class with the defences going up.

## The maintainer's decisions (2026-12-04)

- "Your city is not focusing upon an astronomical body." means that no empower is possible: skip it and move on. So
  it is no failure, and the run does not stop to ask (trigger 127, `ataxiaGoWade_onNoFocus`).
- "Fate will not be tempted twice so soon, and a faceless coin lies inert in your palm." means that the coin is on its
  cooldown: the run goes on to the portal.

Ours, with the same idea: a refusal that names its cause is no failure. A rune that is on us already ("There is no need
to duplicate runes.", trigger 128) counts as on. The two refusals that do not end by themselves are remembered for 2 h,
because a switch to Alchemist and back, or a walk to a tavern, would only hear them again: no run switches to
Alchemist only for astronomy (`G.NO_FOCUS_HOLD`, also after an empower by hand), and no run walks to a tavern
(`G.COIN_RECHECK`, only when our clock said the coin was ready). Trigger 129 starts the coin's hold, also for a flip
by hand, and a flip ends it. GMCP's `Char.Defences.Add` of astronomy ends the orrery's hold (`ataxiaGoWade_onDefAdd`),
and a run that starts as Alchemist always tries, because it needs no switch.

Known limit (review of v4.7.604, LOW, not fixed): the rune line names no rune. A sketch that the player types during
the run's Runewarden step can mark the run's own rune as on. Only the player can cause it; the next LOOK ME shows
the truth.

## CONFIRM (v4.7.829, Changes 469)

A wade with a mode needs `CONFIRM` behind the command. With a saved mode gowade sends `wade mnemosyne ascension confirm` at once; without one it sends
`wade mnemosyne`. The prompt with a mode (OURS, 2026-12-23 14:19:50): "You are about to wade the Mnemosyne with the following modes: ascension 0." / "Enter
WADE MNEMOSYNE ASCENSION CONFIRM to proceed." Whether a wade without a mode asks is open. Three things make it safe: trigger `mnemosyne/169` (any line with
`CONFIRM` within 5 s of our own wade command, and only then) sends the command again with it and costs no try; with no start line in 5 s the next try uses the
other form, but once the game asked (`r.asked`, v4.7.847) each later try keeps the word; `G.WADE_TRIES` ends it.

**The stop of 2026-12-23 14:20:00.** PROVED from our decision log: 14:19:44.657 with `confirm`, no start; 14:19:49.663 without; 14:19:50.079 the game asked and
got it with `confirm`, no start; 14:19:55.171 without AGAIN (our fault: the form was turned round after the game had named it), 14:19:55.259 asked again, no start;
14:20:00.676 stopped. INFERRED: what refused the three commands with the word was Divine Grace after an embraced death (`ataxiaGoWade_onGrace`, v4.7.833); its line is
in no record of that evening. The 5 s limit was not the fault: the prompt came 0.1 to 0.4 s after the command, and the first wade of that day began 0.06 s after it.

**The record (v4.7.847, `wadeRec` / `wadeRecEnd`).** From the first wade command until the wade begins or the run ends, the game's lines and our commands (`> ...`) go
into the decision log as `# gowade <time> <line>`, at most 40 in one run (`REC_ROWS`), then `# gowade: <how it ended>`. Prompts, blank rows and talk stay out: the talk
test is the fight log's own (`misc_scripts/026`, `ataxiaFight.talkReader`), and without it nothing is kept. A row in which the game repeats a command of ours is kept as the fight log writes it: "tell (text left out)". The rows are written 1 s after the end, so the row's own
stamp is later than the time in its text. Look for them with `grep "# gowade"`.
A climb that was stilled at a shrine opens on the shrine's offer: `M.onShrineLine` (`mnemosyne/004`) then tells gowade that we are in, so curing goes on again.
Live check 855.

## Aggression blocks a switch (2026-12-09)

The maintainer pasted: "You have been aggressive too recently to switch class." The line is **CONFIRMED (live)**;
the game's rule is 8 minutes without a hostile action (HELP 4.4.6, `kb/mechanics/mnemosyne-entry.md`). Trigger 131 matches that exact whole
line (type 3) and calls `ataxiaGoWade_onAggressive`. Outside a pending class switch it returns `false, reason` and
records the reason through `ataxiaWhy` when loaded, without a normal gowade echo.

During a switch, the first refusal starts an aggression wait. The same switch keeps trying every
`G.SWITCH_RETRY = 8` s when balance and equilibrium are up. This wait does not count against the normal
`G.SWITCH_LIMIT = 100` s. `G.AGGRESSIVE_WAIT = 480` s is the game's 8 minutes (it was 300 s of ours until 2026-12-15, so a run could stop
3 minutes too early), and `G.AGGRESSIVE_SLACK = 20` s leaves room for the last tries. Repeated refusals do not
restart it; damage that we see during the wait, by us or to us, does, up to `G.AGGRESSIVE_MAX = 960` s. At the limit, `gowade` stops with the refusal as its reason, whether switching to a buff class or back
to the starting class. A buff arriving during the wait does not replace the pending switch. `gowade stop` ends it.

The notice prints once per wait through `leviEcho`, with the existing untagged prefix:
`gowade: aggressive too recently to switch class -- trying again every 8 s (the game wants 8 min without a hostile action: about 5 min left, from the last damage we saw). gowade stop ends it.`
With no damage seen in the last 8 minutes it says "up to 8 min" instead. The time left is an estimate for the player only.
The run keeps the first refusal time and the time a tick observes the requested GMCP class. It echoes
`switched after <measured seconds> s of aggression wait` once on success. This measures our observed wait,
not the game's full 8 minutes. The measured number is neither saved nor sent anywhere else.
`gowade status` shows the first refusal epoch, elapsed seconds, switch tries since that refusal and the time left.

All wait state is `ataxiaTemp.goWade.aggressiveWait`; stopping discards it. A later refusal gets a fresh wait.
The time left comes from `bashStats.lastDamageAt` (our damage) and `bashStats.lastIncomingAt` (a typed hit on us; not `raw`, our own bleeding), both
`basher/003_Bash_Stats_Functions.lua`. They never start the wait or hold a switch back: whether a hit on a denizen is a "hostile action" is open
(`kb/CONFLICTS.md`, row 100). Only the game's refusal starts it.

Regression tests: `src_new/tests/test_go_wade.lua`, "gowade, aggression blocks a class switch".
Break-back: apply `G.SWITCH_LIMIT` during an active aggression wait. The test that keeps the same switch alive
past that limit must fail. The tests also cover retries, one notice, measured success, both timeout destinations,
manual stop and restart, ignored lines, exact matching, and a recent attack without a refusal.

Validation, 2026-12-09: the tests were written before the handler. The required command
`python tools/run_lua_tests.py src_new/tests/test_go_wade.lua` is **NOT RUN** because `lupa` is missing.
Separately, Python `ctypes` loaded Mudlet's installed `lua51.dll` and ran the repository's `test_runner.lua`
on this test file: **61 passed, 0 failed**. A later replay with the original `HEAD` script loaded in memory
gave **8 failures**, including `Expected buff but got held` in the test that waits past the normal switch limit.
The break-back above, also in memory, gave **5 failures**, including that same assertion.
The source files were not replaced for these comparisons. The execution transcript is `<scratch>/codexfix_gw (scratch log, not kept)`.
`git diff --check`, `python tools/check_wrap.py`, and `python tools/check_style_guide.py` passed.
Live operation and the game's aggression duration remain **UNVERIFIED**; no live run was performed here.

## The dragon hoard (2026-12-23, v4.7.828)

The maintainer: "before wading we should activate the hoard"; "Yes, gowade makes that trip before the inn process"; "we never do endurance or willpower hoard boons as those are a waste".
His order: runes, astronomy, hoard, inn. It stands before `defup`, because a change of form empties the defence profile. Facts: `kb/mechanics/dragon-hoard.md`.

`S.hoard` runs small steps of its own (`r.h.step`):

| Step | Does | When it does not work |
|---|---|---|
| `def` | sends `DEF`, reads the hoard's rows. Both boons there: no trip | no answer: asks once more, and writes nothing down. Then the trip: the list in the lair decides |
| `walk` | to 38724 | no trip |
| `form`, `roar` | `dragonform blue`, `roar` until we stand in 55282 | back to our class, the wade goes on |
| `read` | `hoard boons` | the same |
| `invest` | one `hoard invest` for each wanted boon that is for sale and not active, then `read` again | after 12 s without the line the list is read again. The same boon is **not** sent twice in one run |
| `up`, `lesser` | out of the lair, `lesserform` | the run **stops** and says what to type: it cannot wade as a Dragon |
| `mount` | `vault <our mount>`, only when we rode before; then the mapper's gallop goes back on (a change to Dragon turns it off, `update_stuff/004`) | says so, the wade goes on |

- Each step ends after 60 s (`G.HOARD_LIMIT`), also when balance does not come back. A `gowade` that starts in the lair in our own class goes `up` first.
- It never sends Draconic will, Draconic fortitude or `HOARD ENDOW`. The pool belongs to every blue dragon.
- Not known: whether `DEF` lists the boons in lesser form. `G.data.hoard.defShows` becomes true the first time that it does. Until then a list from the lair counts for one hour (`G.HOARD_FRESH`), so a
  second `gowade` makes no second trip.
- `G.data.hoard.bought` keeps when a boon was bought; when a list no longer shows it, LEVI says how long it lasted (live check 854).
- The class change inside the run does not raise the Dragon's profile (`ataxia_raiseClassProfile` returns while `ataxiaTemp.goWade` is set).
- Triggers: `mnemosyne/167` (the header of the active boons, in `DEF` too) and `168` (the investment). By hand they work the same way.

## Why it waits before the wade

The wade is a 5 s channel, and an action of ours ends it. A Magi defup is a chain: the `simultaneity` line makes
trigger `general/012_Fortify` queue `fortify all` and `bind all`. So the run leaves curing ON until equilibrium
and balance are both up for 4 s without a gap (`G.QUIET`, at most 60 s), then sends `curing off`, then wades after
one more quiet second. If the wade breaks off, it tries again, three times in all.

**Curing always comes back.** `cleanup()` sends `curing on` when the run had paused, and every way out uses it: the
boon screen, `GO!`, a stop, a death, an error, three failed wades, or 20 s without a boon screen. A lost connection
between the pause and the boon screen is covered by the login: `levilogin` (`login/001_Login_Function.lua`) runs
`ataxiaToggle("on")`, which sends `curing on`.

## State

- `ataxiaTemp.goWade` is the run (session only). `ataxiaTemp.goWadeCoinTimers` are the two coin reminders.
- `<profile>/levi_gowade.lua` holds `noFocusAt` (the orrery's last refusal), `coin` (`flippedAt`, `result`, `room`, the raw
  `reply`, `coolSeenAt` (the game's "too soon" to a coin that our clock called ready), and `endsAt` when DEF set the
  clock) and `profiles`, the last
  defence profile of each class. A Monk or a Runewarden has more than one profile, so it needs that memory; with
  none, the run asks.

## The coin's answer

Three triggers read the coin, with or without a run. So a flip by hand also counts, and the next `gowade` then walks
to no tavern.

| Trigger | Row | What it does |
|---|---|---|
| 120 | the flip line | Stamps `flippedAt`, joins the rows up to the full stop, reads the side, highlights, echoes "COIN HEADS: +10% experience for 1 hour." and arms the two reminders |
| 121 | "A sense of destiny settles upon you" | Highlights only |
| 122 | the coin's row in `DEF` | Sets the clock of the hour when ours is more than 2 min off, names a side that we could not read, and turns two different rows into "both". Silent when it agrees |

The side comes from a name: Crown of Yggdrasil is experience, Root of the Underworld is critical hits, "edge" is both.
Only heads is captured. If the words name no side, the script sends `DEF` and trigger 122 decides. A reply WITHOUT the
flip line is the refusal (the next tavern), the cooldown line (go on to the portal), or anything else (stop and ask).
The cooldown line is captured (2026-12-04): "Fate will not be tempted twice so soon, and a faceless coin lies inert in
your palm." The older guess at it (words such as "again") is gone: it also read a bystander's say. The line names no time
left. **The tails line and the edge line are UNCAPTURED.** The
`reply` field keeps the flip line.

## The clouds

GMCP names the room "On the clouds (indoors)". The first live run (v4.7.560) compared that with "on the clouds", stopped
one step before the statue, and the test did not see it: its game model used a room name that nobody had captured.
`onClouds()` now takes room 51188, or a name that begins with "On the clouds". `gowade` typed ON the clouds goes on
only in room 51188, because the clouds over Sapience (3885) have the same name.

## Seen live (2026-12-02, v4.7.560)

LOOK ME, the switch to Alchemist and back, astronomy, the defup, the walk, the flip in the bar of the Brass Lantern Inn
(30417), the portal and duanathar all worked. The walk from 11108 to the bar took 49.1 s, because defence casts held it
("You are recovering equilibrium and cannot move yet."). That is before the flip, so it costs none of the coin's hour.
The walk from the bar to the portal took 24.5 s. The `west` and `wade` steps have not run live yet.
