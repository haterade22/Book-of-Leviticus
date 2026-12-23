# Mnemosyne Season 3 (2026-12-19 00:00 GMT, the evening of 2026-12-18 in North America)

The maintainer, 2026-12-03: "on the 18th of December Season 3 of the Mnem is coming out so there will be new boons and
boons that change". The game facts and their confidence: `kb/mechanics/mnemosyne-boons.md`, "Seasons".

| Step | What | State |
|---|---|---|
| 1 | The live history file holds only the open climb; closed climbs go to an archive file | Done, v4.7.599 |
| 2 | Each climb records its season; one archive for each season; the wade report scores boons by season | Done, v4.7.599 |
| 3 | A change detector for boons, `mnem season`, marks on the offer screen, `tools/boon_facts.py` | Done, v4.7.599 |
| 3a | The fixes from the review of v4.7.599 (detector a day early, archive guards; `CHANGELOG.md`) | Done, v4.7.602 |
| 3b | Before the day: contemplate every boon, so that the base is the game's Season 2 text | IMPOSSIBLE (2026-12-17): the game answers only for the boons on offer. Replaced by the seed-only rule below |
| 4 | On the day: the game's own text, and each hard-coded Season 2 fact of a changed boon | OPEN. The parts with no wade are planned below ("Step 4 without a wade", 2026-12-18 18:10 Central); the rest needs the live game and a boon screen |

How steps 1 to 3 work: `.claude/projects/mnemosyne/06-history.md` ("The archive", "Seasons and the change detector") and
`.claude/projects/mnemosyne/10-wade-log.md`.

## The reset time (announce 5871, 2026-12-11)

The game's post: the Mnemosyne rankings reset "shortly after Serenade on December 19th GMT", which is the evening of Friday 2026-12-18 in North America,
together with the new Mnemosyne content. The Season 2 board is kept in its final state, the top 3 runs get an honours line, and any run active OR stilled
at the reset is ended at its current floor. So the last Season 2 climb must be finished before that evening; Season 3 starts on 2026-12-18 (NA) / 2026-12-19 (GMT).
Source and verdicts: `kb/changes/2026-12-15_news-since-october.md`.

## Step 3b: before the day (on or before 2026-12-16)

The detector starts at 2026-12-18 00:00 GMT (18:00 of 2026-12-17 in Central): a day early, because the game can change a boon before the
announced time. From then on, the first text of a boon becomes its base. A boon that only the seed describes has the seed's
text as its base, and 93 seed texts were never contemplated (the maintainer's catalogue, 2026-12-03). A seed text that
differs from the game's Season 2 text would then show as a Season 3 change.

**Step 3b cannot be done (2026-12-17).** The maintainer ran `mnem boonfill all` at a boon screen: every contemplate came back "You consider for a time, but no
information comes to you on such a boon." (his paste, 2026-12-17). OURS, read from his profile: 0 boons contemplated in that hour, 121 names marked
unknown. He: "I think we can only fill the boons that show up in boon options." So BOON CONTEMPLATE answers only for the boons on the current offer, and the
refusal means "not on offer now", not "a wrong name". What replaced it (v4.7.731):

- `mnem boonfill` and `mnem boonfill all` ask only for the boons on the open offer screen; elsewhere they send nothing. The refusal marks no name; `boonUnknown`
  and its commands (`unknown`, `retry`) are deleted, and a one-time migration at load empties the 121 names.
- A boon whose stored text is the seed's only (never contemplated, no game text seen) has no Season 2 text to change from. The detector takes its first game text of the
  new season as its base and says "first sighting", not CHANGED (`_seasonCheck`, 007). The 118 never-contemplated boons are caught this way. A boon
  contemplated (or whose text the game printed on a screen after v4.7.731, `gameText`) is compared as before.
- The rest of the catalogue is read when the game offers each boon (`_boonScreenContemplate`), as before.

2. Run `mnem season unseen`. Before the detector starts it says that the detector starts a day before the next season.

## Step 4: the day

Send only commands that ask the game, and none in a fight, in the tower or while the explorer moves (skill `/ask-the-game`).
The exception is BOON CONTEMPLATE (step 3): it works only inside a wade, so it runs at a boon screen, before GO!.

1. Before the first climb of the day, run `mnem season`. It says "season 3 (from the date)" from 2026-12-19 00:00 GMT (18:00 of 2026-12-18 in
   Central); a climb on the day of the 18th is a Season 2 climb, and the reset ends it at its floor.
   Nothing has to be typed before a wade: in the first 24 hours (ASSUMED) after that time a stilled climb still resumes, and the first
   ripple line says whether the game had ended it (`M._climbExpired`, issue #180). Only for the statistics: a NEW climb begun after that
   time and before the game's reset is filed under Season 3; `mnem season 2` before it keeps it in Season 2, and `mnem season auto` after
   the reset goes back to the date. `auto` does not move the open climb: a climb
   that started in Season 2 stays in it, and the next climb takes the date's season. If you forget `auto`, each climb
   start says that the climb is in Season 2 by hand. `mnem season 2` does not stop the detector: it compares from
   its own start in any case.
   If the game starts Season 3 before the announced time, run `mnem season 3` at
   the start; the setting ends by itself at the first climb after the announced time, and until then each climb start says that
   the climb is in Season 3 by hand. It also starts the detector, if that has not started. Until the climb's season comes, an unknown boon is not
   NEW: one line says "is a boon we do not know", and the boon is NEW at its first sighting in the season.
2. Ask the game about the season: `HELP MNEMOSYNE`, and each topic that its index names for seasons and boons.
   File each answer verbatim in `kb/raw/live/` (for example `mnemosyne_season3_help_2026-12-18.txt`).
   If the game gives a different start date, correct `SEASON_STARTS` (a file local) in `mnemosyne/007_History.lua`, and release it.
3. Contemplate the boons that are offered: `mnem boonfill all`, at a boon screen of a wade, before GO! (only the offered boons: the game answers for no other; not outside a wade;
   about 0.6 s for each boon). Each contemplate is a whole record, so the detector
   compares the text, rarity, maximum echoes, recipe and conflicts, and removes a conflict that the game removed.
   `mnem season unseen` lists the boons that no screen or contemplate showed yet in Season 3.
4. Run `python -B tools/boon_facts.py --changed --profile "<Mudlet profile folder>"`. For each boon it prints what changed,
   its seed line, and each code line that names it. Then, for each boon:
   - the seed entry in `mnemosyne/010_Boon_Seed.lua` (text, rarity, maximum echoes, recipe, conflicts): a new install starts with it;
   - the combo recipes (`M.BOON_COMBO_RECIPES`, 010) and `mnemosyne/015_Boon_Combos.lua`;
   - the advisor (`mnemosyne/014`): weights, class weights and notes;
   - each other code line in the list (immunities, swarm tactics, lock breakers, affliction gains);
   - each `kb/` and `.claude/` page that names it (`git grep -n "<boon>" -- kb .claude`).
   - a combo boon (`M.BOON_COMBO_RECIPES`, or a catalogue record with `unlocksFrom`): does its contemplate still show
     "Unlocked By"? The client does not remove a recipe that the game dropped (a whole contemplate removes only a
     conflict), and whether the game ever drops one is not known (review of v4.7.602).
   A common word (Restoration, Grace) gives noise in the list. Read each hit before you change it.
5. A NEW boon: add it to the seed and to the advisor weights; a combo boon also gets its recipe.
6. Replace the "Seasons" list in `kb/mechanics/mnemosyne-boons.md` with the game's facts and their sources.
7. Release the changes as one version, with a `CHANGELOG.md` entry that names each boon.

The wade report (`tools/wade_report.py`) shows boon statistics of the current season only, from 20 finished wades
(`MIN_SEASON_WADES` in `tools/wade_stats.py`). Until then it says how many Season 3 wades it has.

## Step 4 without a wade (planned 2026-12-18 18:10 Central)

What was true at 18:05 Central, 2026-12-18 (5 minutes after the announced reset, 00:00 GMT):

- The news store (`tools/news_watch.py update --out <the .wades news folder> --force`) held Announce to 5874 and Changes to
  467, every line judged. No post about the Season 3 boons yet: 5871 gives the reset time, 5858 promises "an entirely
  new boon archetype". The only boon line of the day is Changes 467 #1 (the rephrased pool boons, live check 761).
- A read-only copy of the profile's boon catalogue, history and Season 2 archive, as saved on 2026-12-17 11:05, with
  checksums: `.wades/season3-snapshot-2026-12-18/` (outside git; the first copy of 12:33 is in the data drive's
  `season2-final-2026-12-18`). In it (OURS): 464 boons, 178 with no `contemplatedAt`, 463 with a description.
- `mnem boonfill all` was run on 2026-12-17 and got no answer (step 3b above). It cannot be the fill.

The steps that need neither a wade nor the client, in order. Each one stops at what only the game can say.

1. **The news, hourly.** `news_watch.py update --out <store>` (one call set an hour), until the Season 3 post appears.
   Give each new line its verdict (`settle`), and for a boon line, the code lines that name the boon (next step).
2. **The website** (`/ask-the-game`, section 2a), when the client is not open: the game's help on Mnemosyne and its
   seasons from achaea.com. File what it says in `kb/raw/` with its URL and date, as WEB confidence: the in-game
   `HELP MNEMOSYNE` (step 4.2) outranks it. A start date other than `SEASON_STARTS` (007: 2026-12-19 00:00 GMT) is
   corrected only on the game's own line.
3. **The rephrased pool boons (Changes 467 #1).** 13 seed lines in `mnemosyne/010_Boon_Seed.lua` say "maximum health",
   "mana", "willpower" or "endurance" (Bodybuilder, Expansive Mind, Mana Powered, Homebound, Hot Springs, Morudai,
   Robust Restoration, Savant, Shattered Glass, Stormcleaver, Seclusion, Vitalising Tincture, and one class boon).
   List the code lines of each with `tools/boon_facts.py` (no `--changed`: the catalogue has no Season 3 text yet).
   A fact read from the boon's text (a number the advisor or the wade report parses) is marked to re-read; the change
   waits for the game's new text (live check 761).
4. **A NEW archetype.** The seed and the advisor (`mnemosyne/014`) know only the archetypes of Season 2. When the post
   names the new archetype, find each place that lists the archetypes or the categories, with
   `git grep -n "Offence" -- src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/`, and say which needs a new row. The
   rows wait for the game's text.
5. **The report.** `tools/wade_report.py` on the data folder must say how many Season 3 wades it has (0 now) and not
   score Season 2 boons as Season 3 (`MIN_SEASON_WADES`, `tools/wade_stats.py`). Run it once after the first Season 3
   climb ends.

Needs the maintainer, the client open, or a boon screen: `mnem season` (step 4.1), `HELP MNEMOSYNE` in the game (4.2), `mnem
boonfill all` at a boon screen (4.3), `boon_facts.py --changed` on the live profile (4.4), and the seed, advisor and
`kb/` rows of each changed boon (4.5 to 4.7).

## Season 4 and later

Add the start to `SEASON_STARTS` (a file local in 007) when it is known, as an epoch in `at` (the game announces GMT). The detector, the archive and the report need no other change.
A season set by hand moves the detector only up to the highest season in that list, so a season that starts before
the release that adds it needs that release first: `mnem season 4` without it puts the climbs in Season 4, but the
detector stays in Season 3.
