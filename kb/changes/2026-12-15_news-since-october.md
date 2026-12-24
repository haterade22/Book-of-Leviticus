---
topic: news-since-october-2026-12-15
confidence: mixed (tagged per claim)
sources:
  - kb/raw/announcements/classleads_179_2026-12-19.txt
  - kb/raw/announcements/announce_5875_2026-12-19.txt
  - kb/raw/announcements/announce_5876_2026-12-19.txt
  - kb/raw/announcements/announce_5877_2026-12-21.txt
  - kb/raw/announcements/announce_5858_2026-12-01.txt
  - kb/raw/announcements/announce_5861_2026-12-01.txt
  - kb/raw/announcements/announce_5863_2026-12-01.txt
  - kb/raw/announcements/announce_5871_2026-12-11.txt
  - kb/raw/announcements/announce_5872_2026-12-14.txt
  - kb/raw/announcements/announce_5873_2026-12-14.txt
  - kb/raw/announcements/changes_469_2026-12-23.txt
  - kb/raw/announcements/changes_441_2026-10-24.txt
  - kb/raw/announcements/changes_442_2026-10-28.txt
  - kb/raw/announcements/changes_444_2026-11-10.txt
  - kb/raw/announcements/changes_445_2026-11-16.txt
  - kb/raw/announcements/changes_447_2026-11-24.txt
  - kb/raw/announcements/changes_449_2026-11-24.txt
  - kb/raw/announcements/changes_450_2026-11-24.txt
  - kb/raw/announcements/changes_452_2026-11-25.txt
  - kb/raw/announcements/changes_454_2026-11-30.txt
  - kb/raw/announcements/changes_455_2026-12-01.txt
  - kb/raw/announcements/changes_456_2026-12-01.txt
  - kb/raw/announcements/changes_459_2026-12-08.txt
  - kb/raw/announcements/changes_461_2026-12-10.txt
  - kb/raw/announcements/changes_462_2026-12-11.txt
  - kb/raw/announcements/changes_463_2026-12-13.txt
  - kb/raw/announcements/changes_464_2026-12-14.txt
  - kb/raw/announcements/changes_465_2026-12-15.txt
  - kb/raw/announcements/classleads_176_2026-09-16.txt
  - kb/raw/announcements/changes_443_2026-10-30.txt
  - kb/raw/announcements/changes_446_2026-11-17.txt
  - kb/raw/announcements/changes_448_2026-11-24.txt
  - kb/raw/announcements/changes_451_2026-11-25.txt
  - kb/raw/announcements/changes_453_2026-11-29.txt
  - kb/raw/announcements/changes_457_2026-12-03.txt
  - kb/raw/announcements/changes_458_2026-12-03.txt
  - kb/raw/announcements/changes_460_2026-12-09.txt
  - kb/raw/announcements/classleads_177_2026-09-29.txt
  - kb/raw/announcements/classleads_178_2026-10-23.txt
  - kb/raw/live/honours-2026-12-11.txt
  - kb/raw/live/mnemosyne_wade_status_stilled_2026-11-30.txt
  - kb/raw/live/2026-12-10_airborne_leap_death.txt
code:
  - src_new/scripts/levi_ataxia/levi/levi_scripts/gear_system/001_Gear_Audit.lua
  - src_new/triggers/levi_ataxia/for_levi/leviticus/380_Gear_Rage_Threshold.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/007_History.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/004_Parsers.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/008_Explorer.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/009_Swarm_Tactics.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/rift/003_Outrifting_Functions.lua
  - src_new/triggers/levi_ataxia/for_levi/leviticus/additional_information_ndb/
  - src_new/scripts/levi_ataxia/levi/levi_scripts/serpent/002_Serpent_Offense.lua
  - src_new/scripts/levi_ataxia/levi/levi_scripts/bard/001_LeviBard.lua
last_verified: 2026-12-15
---

# What the game's news said since October, and what it means for LEVI (2026-12-15)

The boards Announce (5852-5873), Changes (441-465) and Classleads (176-178) as the public API gives them
(`https://api.achaea.com/news/<section>/<id>.json`, fetched 2026-12-15; `tools/news_watch.py` keeps them current from now on).
**The rule (the maintainer, 2026-12-15): "Every post in changes and classleads will touch our system in some form or fashion. PvP or PvE."** No post of those two boards is skipped and no line is without a verdict; the table at the end has one row for each line. The four verdicts are `code-wrong`, `code-right`, `no-code` (with its search or its reason) and `check-live`. The blocks below explain the verdicts that need more than a row.

Each block: what the game says, the code that it touches (`path:line`, READ on 2026-12-15 in the tree of v4.7.680), and ONE verdict:
**no-code**, **code-right**, **code-wrong**, or **check-live**. A post is **CONFIRMED (announcement)**: it states intent, and
the live game wins where they differ. A verdict is about the CODE, not about whether the change is good. "check-live" names the one thing a
live session must see; the PM session tracks it (`docs/live-checks.md`).

Paths are under `src_new/` unless they start with `tools/` or `kb/`. `...\levi` is `scripts/levi_ataxia/levi`.

## Verdicts that need action

### Gear overhaul (announce 5873, 2026-12-14): **code-wrong**
- **Effect:** `GEAR LIST` no longer shows the verbose name. Its columns are now numerical ID, Effect, Constraint, Slot, Set and Months left; effects
  in short form ("fire resist 3%"); rare pieces purple with "(rare)" in front, remnants gold with "(remnant)"; months as current/maximum ("61/119");
  sort: tag, alphabetical, untagged, junk; `RESTORABLE` and `TRANSFORMABLE` are list filters. `GEAR PROBE` and `GEAR LIST` carry MXP.
  New: `GEAR UNTAG`, `GEAR JUNK`, `GEAR DEDUP`, `GEAR CLEANUP JUNK [CONFIRM]`, `GEAR GIVE <gear> TO <person>`, `GEAR TRANSFORM <gear> INTO <slot>`
  (once per piece, no restoration charge, 1% common to rare, 0.1% rare to remnant), `GEAR REVERT <gear>` (60 s). Rarity has its own value band
  (a rare is at the top of the range, a remnant above it), rarity no longer changes decay time, remnants drop over 10x more often, restoring adds the
  full maximum duration, scrapping gives 33% less ephemera.
- **Confidence:** CONFIRMED (announcement). No capture of the new output exists yet.
- **Code:** the audit reads `GEAR LIST ALL` with the pattern
  `^(\*?)(\d+)\s+(.+?)\s+(common|rare|remnant|artifact|epic|legendary)\s+(\w+)\s+(\w+)\s+(\d+)\s*$` (`...\levi_scripts\gear_system\001_Gear_Audit.lua`:1342):
  ID, NAME, RARITY word, slot, set, months as a bare number. The new rows have no name, no rarity column (rarity is a "(rare)" prefix), an effect and a
  constraint column, and months as `61/119`. The pattern cannot match them, so the listing phase finds no item (`:1350` also reads months as one number).
  The end of the list is read at `You possess N/N arcane ephemera` (:1382), which this post does not mention. The audit's own display
  (:1196, :1722) and the scrap queue `GEAR SCRAP <id> CONFIRM` (:1274) assume the old record.
- **Verdict:** **code-wrong** at `001_Gear_Audit.lua`:1342 and :1350 (another agent fixes it).
- **Check live (after the fix):** (a) `GEAR LIST ALL` still takes `ALL`, and its end line (:1382) is unchanged; (b) the TOTAL BONUSES summary line that
  `triggers/levi_ataxia/for_levi/leviticus/380_Gear_Rage_Threshold.lua`:34 reads (`deal (\d+)% bonus damage so long as you have (\d+) battlerage or more`)
  still prints; (c) `GEAR PROBE <id>` keeps its rows. Until then the rage floor stays what the last read said.

### The Season 3 start: **code-wrong**
- **Effect:** the game's post 5871 (Herald Edra, 2026-12-11): the Mnemosyne rankings reset "shortly after Serenade on December 19th GMT", which is **the
  evening of Friday 2026-12-18 in North America**, together with the new Mnemosyne content. The Season 2 board is kept in its final state; the players
  behind the top 3 runs get an honours line. "Any run still active OR stilled when the reset hits ... will be terminated at whatever floor it's
  currently on."
- **Confidence:** CONFIRMED (announcement). The hour of Serenade in GMT is not in the post: UNKNOWN.
- **Code:** `...\ataxia\mnemosyne\007_History.lua`:65: `SEASON_STARTS = { { season = 3, year = 2026, month = 12, day = 18 } }` counts Season 3 from
  midnight local time on 2026-12-18. The game's Season 2 runs until the evening of that day, so every climb that starts on 2026-12-18 before the reset is
  put in Season 3 by default. `docs/plans/mnemosyne-season-3.md` already says to run `mnem season 2` first on that day (and `mnem season auto` after the reset).
- **Verdict:** **code-wrong** at `007_History.lua`:65 (a date cannot say "evening"); the manual setting is the workaround, with one
  line in the plan. **Fixed in v4.7.682:** the start is a time, 2026-12-19 00:00 GMT, and no setting by hand is needed on the 18th.
- **Run ended by the reset:** `M.onRunEndMaybe` (`004_Parsers.lua`:247) ends the tracked run only after the reward text AND
  `You just received message #N from Achaea.` (:265 `M.onRunEnd`). The text of a run ended by the reset is **UNKNOWN**, and a run that is stilled
  while we are logged out prints nothing. **check-live:** the first reset is the only test. Owner: the PM session; the maintainer should finish or
  leave the last Season 2 climb before the evening of 2026-12-18, so that no climb is open at the reset. Next safe check: the history file after
  the reset (an open climb that nothing closed).

## check-live

### Denizens block movement again (changes 463, 2026-12-13): **check-live**
- **Effect:** "Denizens should be able to block movement properly again." The boon Escape Artist ("Non-boss denizens will no longer block your
  movements", `...\ataxia\mnemosyne\010_Boon_Seed.lua`:131) gets its meaning back.
- **Code:** the explorer and the swarm know the wall block (`008_Explorer.lua`:2934, `009_Swarm_Tactics.lua`:7153: "A wall blocks your way."). No code
  names a denizen's block line: the line is **not captured** (negative search: `A wall blocks`, `blocks your`, `bars your` in `src_new` outside tests,
  `kb/raw/live` and `kb/raw/logs`). A blocked step may be taken for a failed move and re-sent.
- **Verdict:** **check-live:** the next time a denizen stops a step in the tower: file the line in `kb/raw/live/`, then add a handler. Any step of the explorer or the escape (v4.7.680)
  could meet it.

### DOUBLESTAB prefers the wielded weapon (changes 463): **check-live**
- **Effect:** "DOUBLESTAB now prefers envenoming your wielded weapon". The wording does not say what it did before, or whether venoms named in the command
  still win over the venoms on the dirk.
- **Code:** our Serpent sends `dstab <t> <venom1> <venom2>` (`...\levi_scripts\serpent\002_Serpent_Offense.lua`:2683 and :2687 send it; the second venom must differ from the first, :115 states the rule).
- **Verdict:** **check-live:** one spar or wade DSTAB with two named venoms: the lines, and which venoms land (`serpent/001_Doublestab.lua` reads
  `You quickly prick X with your dirk.`). Until then keep the named form.

### Oryxes respect parry (changes 463): **check-live**
- **Effect:** "Oryxes now respect parry instead of using a cheat to bypass it."
- **Code:** the oryx death of 2026-11-24 (v4.7.514) is described as a charge that passed our **shield** (`009_Swarm_Tactics.lua`:916;
  `basher/001_Bashing_Functions.lua`:1929: 1020 + 1207 physical cutting through a shield). A shield is not a parry, so the post may not touch that case.
  The lethal-hit memory (`S._lethalHit`) does not depend on either.
- **Verdict:** **check-live:** the next oryx in the tower: does a parried limb take the charge, does the shield still not stop it. Until then both old rules stay.

### White Heaven's Shattered Star (changes 464): **check-live**
- **Effect:** "White Heaven's Shattered Star is now correctly an offensive boon." Its category in the game changes (to Offence).
- **Code:** the seed has no category for it (`...\mnemosyne\010_Boon_Seed.lua`:390: description and rarity only). The category comes from a CONTEMPLATE and a whole
  contemplate overwrites it (`007_History.lua`:758: `rec[f] = extra[f]`). The advisor note is `014_Boon_Advisor.lua`:361 (blademaster, "strong"). The band
  and score read `rec.category` (`014_Boon_Advisor.lua`:2086 `BAND_CATEGORY`, `bandTag`). So the code is right once the catalogue is refreshed; the stored value is
  whatever the last contemplate said.
- **Verdict:** **check-live:** `mnem boonfill` at a boon screen (BOON CONTEMPLATE works only inside a wade) and read the category. Part of step 3 of `docs/plans/mnemosyne-season-3.md`.

### The afflictions at death (changes 449, 2026-11-24): **check-live** (code-right)
- **Effect:** "Upon death you will now see what afflictions you had. A new config to disable this has been added as well." The line is
  `You were afflicted with anorexia, deafness, selarnia, shyness, and stupidity when you died.` (`kb/raw/live/2026-12-10_airborne_leap_death.txt`:245, :563; CONFIRMED (live)).
- **Code:** the Lua death record takes its afflictions from our own snapshot (`...\mnemosyne\020_Wade_Log.lua`:1303 `aff = snap.aff`), not from the line. The analysis tool reads the
  line: `tools/denizen_deaths.py`:58 (`^You were afflicted with (.+) when you died\.$`), the denizen record and `.claude/projects/mnemosyne/10-wade-log.md` ("The denizens that kill us").
- **Verdict:** **code-right**. **check-live:** the config name is not captured; if the maintainer ever turns the line off, `denizen_deaths.py` shows no list.
  Next check: a death text of the profile that has no such line (the tool says nothing about its absence).

### Server-side curing eats from the rift (changes 442, 2026-10-28): **check-live** (code-right)
- **Effect:** SSC eats from the rift when it can, and from the inventory only under anorexia, addiction, aeon or the retardation vibe, or when it cannot outrift. "You'll likely
  need to look at your existing precaching logic to prevent building up lots of herbs in your inventory."
- **Code:** `ataxia_precacheQueue` (`...\ataxia\rift\003_Outrifting_Functions.lua`:83) tops an herb up to `ataxiaTemp.keepout[h]` only when the held count is below it (:88) and
  never outrifts under aeon (:96). It takes nothing to the target again, so the inventory does not grow without bound: SSC no longer draws it down, so after one top-up
  nothing is sent. The setting `ataxia.settings.precache` (`002_Precaching_functions.lua`:35) now only keeps a stock for the cases above.
- **Verdict:** **code-right** (no build-up). **check-live:** that SSC eats from the rift in a fight (the herb counts in the inventory do not fall) and what the
  stock is worth under aeon, where outrifting stops. Next check: `ii` after a fight.
- **Added doc:** none. Whether to lower the targets to zero is the maintainer's choice (it is a loss of the aeon stock).

### The HONOURS guardian line (changes 462, 2026-12-11): **code-right**, one line **check-live**
- **Effect:** age and birth date on separate lines; Elemental allegiance and Guardians of Moghedu membership; class shown correctly for race classes; a yellow enemy-status line.
- **Code:** read against the capture `kb/raw/live/honours-2026-12-11.txt`: `additional_information_ndb/007_Player_Class.lua`:34 (`is a member of the (.+) class`), `008_Elemental_Allegiance.lua`:34
  (`is sworn to (\w+), with the rank of (.+)`), `009_Enemy_Status.lua`:34 (`is an enemy of your (.+)`), `010_Guardians_of_Moghedu.lua`:34 (`^(He|She|Fae) .*Guardians of Moghedu`),
  written by `002_Close_Capturing.lua`:88-102; the API merge keeps the fields (`ataxia_ndb/003_ataxiaNDB_API.lua`:68). No trigger reads age or birth date (negative search:
  `birth`, `age ` in `ataxia_ndb/` and `additional_information_ndb/`), so splitting those lines changes nothing.
- **Verdict:** **code-right**. **check-live:** the exact Moghedu line is not captured (`010_Guardians_of_Moghedu.lua`:38, `docs/live-checks.md`): the pattern is any HONOURS line with the clan name.

## code-right

### Stilled time (changes 454, 2026-11-30): **code-right**
- **Effect:** `WADE STATUS` shows the stilled time left; a stilled run counts down the hours and minutes until it collapses. A total of 48 hours of stilled time per dungeon, **refreshed on
  reaching every 5th floor (five, ten, fifteen ...)**.
- **Code:** `M.onStilledTime`, `M._parseStilledTime` and the row `Stilled time remaining:  48 hours` (`...\mnemosyne\004_Parsers.lua`:822-913, trigger `mnemosyne/116`; capture
  `kb/raw/live/mnemosyne_wade_status_stilled_2026-11-30.txt`). Shown in `mnem status` (`003_Commands.lua`:76-80), deliberately not wired into a decision.
- **Verdict:** **code-right**. The refresh at every 5th floor was not in our pages: `kb/mechanics/mnemosyne-boons.md` ("A paused climb") now says it (CONFIRMED (announcement); not yet seen live).
  What happens at zero is now stated by post 5871 only for the reset.

### CURING STATUS (changes 463) and CURING PRIORITY LIST (changes 465): **code-right**
- **Effect:** CURING STATUS shows "focus with guilt" and "focus with fulminated"; CURING PRIORITY LIST takes an optional type (EAT, SMOKE, APPLY, RESTORATION, MENDING).
- **Code:** we read only `Sipping:` and `Sip health at:` (`triggers/.../curing/003_Curing_Status_Sip_Line.lua`:36-38, `basher/018_Hidden_Health.lua`:564-569); the new rows are extra
  lines that neither pattern matches. We send the list with no filter (`...\ataxia\ataxia\002_Prio_Management.lua`:581, :632) and read the header
  `^Your affliction curing priorities for the priority set (\S+):` (`716_Curing_Priority_List.lua`:34). A type filter changes none of it.
- **Verdict:** **code-right** for both.

### Hammer and Anvil with Shikudo (changes 463): **code-right**
- **Effect:** "Shikudo combos now ignore shields while the Hammer and Anvil boon is active."
- **Code:** the claim sets `mnemHammerAnvil` and `ataxiaBasher.shielded = false` (`aliases/.../mnemosyne/002_Boon_Claim.lua`:29), and the mob-shield trigger is skipped with it
  (`triggers/.../leviticus/336_Mob_Shielded.lua`:49). The shield branch of the Shikudo dispatcher reads a PLAYER target's shield (`shikudo/006_CC_Shikudo_Dispatch.lua`:1733-1734), not a denizen's.
- **Verdict:** **code-right**.

### Bladedance into rebounding (changes 463): **code-right**
- **Effect:** "Bladedance attacks will now properly do limb damage to their user upon hitting rebounding."
- **Code:** both Bard dispatchers send `blade punctuate` when the target has shield or rebounding (`...\levi_scripts\bard\001_LeviBard.lua`:384-385, :528-529; the kb page says punctuate strips rebounding first,
  `kb/classes/bard.md`:47). The risk is a Bladedance attack sent while `tAffs.rebounding` is wrong (stale). Our `bard.hasRebounding` reads `tAffs.rebounding` (:118-119).
- **Verdict:** **code-right**. A stale rebounding belief now costs one of our limbs; whether any detector catches a stale target rebounding is not checked.

### Shackles and mass (changes 463): **no-code**
- **Effect:** the Skirmishing Scythe skips stripping mass when the player wears a shackle; Mnemosyne defence strips re-apply mass if you wear a shackle.
- **Code:** mass is a defence we keep up through SSC (`aliases/.../configuration_commands/008_Selfishness___Rebounding___Mass___Breathing.lua`:36-44); `shackle` appears only in `010_GALLOP.lua`:15
  and the mapper. The game re-applies mass itself.
- **Verdict:** **no-code**.

## no-code

Every `no-code` row is in the table at the end, with the search that was run (`grep -rIil '<term>' src_new`, `*.lua` and `*.yaml`, outside `tests/`, 2026-12-15; the count is files) or the reason.

**For the wade analysis (not for the code):** from 2026-12-13 the tower's bears, dwarves and servitors attack, mermen do blockable damage, mud elementals show their hits and Tsol crit resistance is gone.
Deaths and hit counts of those denizens before that date are a different population: `tools/denizen_deaths.py` has no date boundary (read: no date compare in it; `wade_stats.py` not read for this). A comparison across 2026-12-13 for any of them is
**UNVERIFIED** until a boundary is stated. Owner: the PM session, next safe check: the first weekly strategy page after 2026-12-20.

## Classlead posts

### Blademaster rework (announce 5863, 2026-12-01): **check-live**
- **Effect:** "Please do not file any blademaster reports this round. We are going to be reworking some mechanics of the class in December then will run a snap classlead round to address any concerns with it in January or February."
- **Code:** the Blademaster offense and basher (`...\levi_scripts\blademaster\005_CC_BM_Ice.lua`, `basher/002_Class_Bashing.lua`:1146-1151, boon `bmShatteredStar`). No change is known: the content of the rework is **UNKNOWN**.
- **Verdict:** **check-live:** the December release notes (watch `changes` and `classleads` by `tools/news_watch.py`), then `AB` of each Blademaster skill. No Blademaster work is to be planned from this post. Owner: the PM session.

### The December classlead round (announce 5861, 5872): **no-code**
- Reports closed at 0 GMT on 2026-12-14; the commenting phase runs two days (to about 2026-12-16): endorsement or censure is the framing of a comment, not a vote; the thread talk is not reviewed; **AI-written classlead comments lose the right to take part**. The rules for a good report are in the post (balance against level 80 with all skills transcended; automation that pushes a class past its design is a nerf candidate).
- **Verdict:** **no-code**. For our own drafts (`kb/classleads/`): they must be the maintainer's words (5872). `tools/kb_classleads.py` stays read-only.

### Bard, Metamorphosis and others (classleads 176, 2026-09-16): **no-code**
- **Effect (already live before October):** Bladedance VIVACE tempo and ENCIRCLE; Composition FINALE in place of a REFRAIN; Sagas and Woe PROLOGUE; dual blunt oppression invests inline.
- **Code:** VIVACE is in `.claude/classes/bard.md` and the offense (v4.7.562); `bladefinale` is tracked (`bard/001_LeviBard.lua`:71, :240-244); ENCIRCLE is a wiki row (`kb/classes/bard.md`:38) that no script sends.
- **Verdict:** **no-code**. The raw text was not filed before: `kb/raw/announcements/classleads_176_2026-09-16.txt`. Note: the existing `classleads_2026-10-23_part2.txt` is post **177** (2026-09-29), not a part of the 2026-10-23 post; `classleads_2026-10-23.txt` is post **178**.

## December in Achaea (announce 5858, 2026-12-01): **no-code**
- Logosmas (festive event, stockings, raffle on January 6th, Fallenelders talismans: the talismans are in `kb/items/talismans-fallenelders.md`); "mid month ... Mnemosyne Season 3 ... an entirely new boon archetype".
  The post fits 5871: mid-month = the reset of 2026-12-18/19. A **new boon archetype** is new to `kb/mechanics/mnemosyne-boons.md` and to the advisor: UNKNOWN until the day (step 4 of the plan).
- **Verdict:** **no-code**.

## Announce posts not filed (ids)

Announce keeps a relevance filter (the maintainer, 2026-12-15: Changes and Classleads are judged line by line; Announce is not). Read on 2026-12-15 and judged not to matter to play or code: 5852 (racial artefacts: already filed, `racial_artefacts_2026-11-24.txt`, `kb/changes/2026-11-24_racial-artefact-bonuses.md`), 5853, 5854, 5855, 5856, 5857, 5859, 5860, 5862, 5864, 5865, 5866, 5867, 5868, 5869, 5870 (city, ship, shop, roleplay, administration and the Congregations system). The Events board (895-898) is story text and is not watched.

**Changes 441-465 and Classleads 176-178: none skipped.** Every post is filed in `kb/raw/announcements/` (classleads 177 and 178 as new verbatim files: the older `classleads_2026-10-23_part2.txt` is post 177 and `classleads_2026-10-23.txt` is post 178, both re-wrapped or edited), and every line has a verdict below.

## Every line, one verdict

The maintainer, 2026-12-15: "Every post in changes and classleads will touch our system in some form or fashion. PvP or PvE." So no post is dropped and no line is skipped. The table is GENERATED from `docs/news-settled.json` and the raw files (`python -B tools/news_watch.py lines-md`; `tools/test_news_watch.py` fails when this page differs). To change a verdict, change the JSON and paste the output between the markers.

<!-- news-lines:begin -->
| Post, line | The line (game text) | Verdict | Why |
|---|---|---|---|
| changes 441 #1 | A black goose has honked angrily at the skies after being buffeted once too many. The clouds, afeared for thei... | no-code | realm weather for levelling areas (PvE). grep 'scorching' 7 files, 'weather' 6 files: none is a weather line parser we wrote about (damage words, Weatherweaving defence names); we send nothing for it. |
| changes 441 #2 | To prevent Seasone from running out of mending ingredients, scorching heat and biting cold will no longer dama... | no-code | heat and cold no longer harm players under level 50; we play above 50. grep 'scorching' as above. |
| changes 442 #1 | CURING SCENARIO now allows conditions to include defence and negative lookups. More details in CURING SCENARIO... | no-code | CURING SCENARIO conditions (defence, negative lookups): we use no scenario. grep 'curing scenario': 0. |
| changes 442 #2 | CURING SCENARIO now allows edits on enabled scenarios, provided they do not go over the allowed number of cond... | no-code | CURING SCENARIO edits on enabled scenarios: same grep, 0. |
| changes 442 #3 | Serverside curing now eats directly from the rift when possible. It will no longer eat herbs/minerals from you... | check-live | SSC eats from the rift, not the inventory (PvP and PvE). Our precache tops herbs up to a target only when below it (rift/003_Outrifting_Functions.lua:83-97), so nothing builds up; block 'Server-side curing eats from the rift'. Live: that inventory counts do not fall in a fight. |
| changes 442 #4 | In addition to the above change, serverside curing has undergone some general optimizations. While this should... | no-code | SSC internal optimisation, 'no outwardly visible effect'; a different behaviour would show only in the fault detectors (tools/wade_faults.py). grep 'curing priority': 28 files are our own priority writes, none an SSC internal. |
| changes 442 #5 | CURING SCENARIO enter/exit actions are now able to change curing priorities. | no-code | CURING SCENARIO enter/exit actions can change priorities: no scenario (grep 'curing scenario': 0); our priorities are written by ataxia_setAffPrio. |
| changes 443 #1 | Marketplace upkeep is now pulled from general coffers. | no-code | city upkeep of the marketplace (economy). grep 'marketplace': 0. |
| changes 443 #2 | Caravan surveys now give more specific information, and have some typos fixed. | no-code | caravan surveys (a PvP raiding economy). grep 'caravan': 4 files: the mapper's walk-with-caravan option (mudlet-mapper/003_mmp.speedwalking.lua:197), its settings (001_Load_settings.lua:176) and the alert trigger misc_alerts/010_Caravan.lua:36; none reads a survey. |
| changes 443 #3 | Caravans now show an area-wide message on LOOK, similar to conquest. This does not mean the area is open PK, t... | no-code | caravan LOOK message: the alert trigger matches '^\([^)]+\): A caravan bearing ' only (010_Caravan.lua:36); grep 'caravan' as in #2: no LOOK parser. |
| changes 443 #4 | Infamy gain around caravan fights should happen less often. | no-code | infamy gain around caravan fights (PvP score). grep 'infamy': 1 file, a legend-deck text. |
| changes 443 #5 | Owning cities will now get an announcement over army channel when their caravans cross over into a new area. T... | no-code | army-channel announcement of caravans: no parser (grep 'caravan' as in #2). |
| changes 443 #6 | Caravan push balance is no longer changed by the nimble trait. | no-code | caravan push balance and the nimble trait: our 'nimble' hits are trait selections for PvE (aliases 098, 099, 100); none reads caravan balance (grep 'caravan': 4 files, see #2). |
| changes 444 #1 | Loyals and mounts should have a better time finding their way out of the Mnemosyne. | no-code | loyals and mounts leave the Mnemosyne better (PvE). grep 'loyal': 25 files of affliction/tracker names, not read one by one; our exit is the GO!/WADE LEAVE commands (019_Go_Wade.lua), which do not involve a loyal or a mount. |
| changes 445 #1 | Earworm 3p is now viewable by those with the bladedance skill, not the... bladefire skill. I genuinely don't k... | no-code | earworm 3p seen by bladedance (a Bard skill we play): who sees the line widens; our earworm entries are tracker names (016_Targeting_Functions.lua:524, 008_Affliction_Colouring.lua:123) and the cure line trigger herbs/016_Cured_Earworm.lua; no pattern depends on who sees it. grep 'earworm': 10 files, names and cure lines. |
| changes 445 #2 | Moldova fortress is now host to some ethereal swordsmen. | no-code | Moldova fortress gets ethereal swordsmen (PvE). grep 'ethereal swordsm': 0. |
| changes 446 #1 | Fortress ogres will now correctly block again as intended. | no-code | fortress ogres block again (PvE movement). grep 'fortress ogre': 0; denizen blocks are not handled by name (see changes 463 #7). |
| changes 447 #1 | Vivisected corpses will no longer appear with a rogue new line at the end of their appearance. | no-code | vivisected corpse text loses a stray line (cosmetic). Our vivisect (aliases/130_VIVISECT.lua) reads no corpse text. |
| changes 447 #2 | Gravehands will now proc at the 'summoner out of room' rate when the summoner is not visible, such as using bl... | no-code | gravehands proc at the 'summoner out of room' rate when the summoner is not visible (blackwind), Apostate: our gravehands aliases send the command (aliases/118_GRAVEHANDS.lua, oppression/001_Gravehands.lua); nothing reads the rate. grep 'blackwind': 0. |
| changes 447 #3 | Some ABADMIN proposal syntax and visual bugs have been improved/fixed. Additionally, ACC members may now appro... | no-code | ABADMIN proposal syntax and ACC approvals: we read the ABADMIN records via kbcapture, not the proposal commands. grep 'abadmin' 44 files are that capture and its tables. |
| changes 447 #4 | Sidhe and Unsidhe denizens in Annwyn will now respawn 33% more often. | no-code | Sidhe denizens in Annwyn respawn more (PvE). grep 'annwyn': 7 files, area names only; none reads respawn. |
| changes 447 #5 | Annwyn (all areas) XP bonus has been increased from 150% to 200%. | no-code | Annwyn XP bonus 150% to 200% (PvE reward): no code uses area XP (grep 'annwyn' as above). |
| changes 447 #6 | New issues created by players will now be able to be viewed after being closed, so long as they are not filed ... | no-code | issues can be viewed and commented on after closing: game admin tool. |
| changes 447 #7 | Canopic can no longer be clasped in the Mnemosyne. | no-code | canopic cannot be clasped in the Mnemosyne. grep 'canopic': 0. |
| changes 447 #8 | IMPORTANT: Multiple defences have been removed as storable in the canopic jar. Some of these defences appear t... | no-code | defences removed as storable in the canopic jar. grep 'canopic': 0; we never jar defences. |
| changes 448 #1 | Player kills will now award experience to all who assist rather than just the killer. Experience is distribute... | no-code | kills give XP to all who assist (PvP groups). grep 'assist': 0. |
| changes 448 #2 | New players will no longer be able to advance beyond level 30 without first confirming they are prepared to tr... | no-code | novices cannot pass level 30 unconfirmed. grep 'novicehood': 0; our tutorial (misc_scripts/041_Tutorial_Wade.lua) teaches wading. |
| changes 448 #3 | WHATNOW has been revamped to help guide new players along their journey! | no-code | WHATNOW revamped for new players. grep 'whatnow': 0. |
| changes 449 #1 | Upon death you will now see what afflictions you had. A new config to disable this has been added as well. | code-right | afflictions at death are printed ('You were afflicted with ... when you died.'): tools/denizen_deaths.py:58 reads it; the Lua record uses its own snapshot (mnemosyne/020_Wade_Log.lua:1303). The name of the config that turns it off is not captured. |
| changes 449 #2 | Several new colour highlights have been added alongside configurations in CONFIG COLOUR. | no-code | new colour highlights in CONFIG COLOUR: our colours are our own echo tags (leviEcho). grep 'config colour': 2 files, chat windows. |
| changes 449 #3 | Ambassador aides may now help city novices via CITY GUIDE TASK[S] | no-code | CITY GUIDE TASK for ambassador aides (city novices). grep 'ambassador': 0. |
| changes 449 #4 | Task 224 will complete via AB ATTAINMENT rather than HELP BATTLERAGE. | no-code | task 224 completes through AB ATTAINMENT (new-player tasks). grep 'task 224': 0. |
| changes 449 #5 | Duality (DWC), Doublewhirl (DWB), and Combination (SNB) are now all learned at the cusp of "Skilled" (was part... | no-code | Duality, Doublewhirl and Combination learned earlier (novices): grep 'doublewhirl' 3 files and 'duality' 1 file send the abilities unconditionally; earlier learning changes nothing for us. |
| changes 449 #6 | QUESTS now gives the same output as QUEST LOG and the same is true for LESSONS and SHOW LESSONS. | no-code | QUESTS and LESSONS output equal QUEST LOG/SHOW LESSONS. grep 'quest log', 'show lessons': 0. |
| changes 449 #7 | The AB file for "Anathema Connection" is now much clearer about needing to find the Eschaton and how to do so ... | no-code | AB text of Anathema Connection (a help clarity change). grep 'anathema' 2 files are class names (Unnamable). |
| changes 449 #8 | Lessons will now be learned faster and lessons can be learned in larger batches. By default, batches of 50 are... | no-code | lesson batches (50, +10 myrrh, +15 owlish plume). grep 'lesson' 26 files include our learning helper (175_Learning.lua) which sends LEARN; it reads no batch size. 'myrrh' hits are herb tables. |
| changes 449 #9 | CANOPICJARS will now show all defences stored in your canopic jar by class (warning: this can get a bit verbos... | no-code | CANOPICJARS and DEFENCE SHOW canopic info. grep 'canopic': 0. |
| changes 449 #10 | The Owlish Plume talisman will now allow a player to teach others continuously via having them TRAIN &lt;skill&gt; W... | no-code | the Owlish Plume talisman teaches continuously. grep 'owlish': 0. |
| changes 449 #11 | Denizen tutors can now teach up to mythical and attempting to learn more than you possibly can will not consum... | no-code | denizen tutors teach up to mythical and do not consume lessons on a refused attempt: grep 'tutor' 11 files (our learning helper); it only sends commands. |
| changes 450 #1 | There is now suitable fanfare when a newbie or group of newbies defeats Pieranotzu. | no-code | fanfare when newbies defeat Pieranotzu. grep 'pieranotzu': 0. |
| changes 450 #2 | Pieranotzu now rewards a unique trinket to all who participate in his defeat. | no-code | Pieranotzu unique trinket: same grep, 0. |
| changes 450 #3 | Defeating Pieranotzu is now in the quest system and awards appropriate quest XP. | no-code | Pieranotzu in the quest system: same grep, 0. |
| changes 450 #4 | Defeating Pieranotzu also now awards a more respectable sum of gold. | no-code | Pieranotzu gold: same grep, 0. |
| changes 450 #5 | Questing experience for quests in areas between levels 40 and 80 has been significantly increased. | no-code | quest XP for levels 40-80 up (PvE levelling). grep 'quest xp': 0. |
| changes 450 #6 | Drop rates for gear in all areas outside of the Mnemosyne has been increased, with a larger increase for gear ... | no-code | gear drop rates outside the Mnemosyne up (more in open-PK areas): more pieces for the gear audit to list; its parser is wrong now (announce 5873); nothing else reads drop rates (grep 'drop rate': 0). |
| changes 451 #1 | Strongholds with irregular troop distribution or more troops than should be possible have been corrected to co... | no-code | strongholds corrected (city army PvP). grep 'stronghold': 0. |
| changes 451 #2 | After successfully assaulting a stronghold, troops will now return to your legions and the stronghold will hav... | no-code | 10-minute grace after a stronghold assault. grep 'stronghold': 0. |
| changes 451 #3 | Mine and stronghold assault/defence messages now include the losses your troops sustained. | no-code | mine and stronghold messages show losses. grep 'stronghold': 0; our army rank trigger reads HONOURS only (additional_information_ndb/003_Army_Rank.lua). |
| changes 451 #4 | Dormant players' soldiers have lost the will to protect strongholds. | no-code | dormant players' soldiers do not defend. grep 'stronghold': 0. |
| changes 452 #1 | You can now UPTURN &lt;container&gt; or TAKE ALL FROM &lt;container&gt; to remove all items from a container. | no-code | UPTURN and TAKE ALL FROM. grep 'upturn': 0. |
| changes 452 #2 | A player tumbling off of a denizen impale will no longer make all Shields of Absorption stop working. (Don't a... | no-code | a tumble off a denizen impale no longer disables all Shields of Absorption: grep 'absorption' 9 files are item/class tables; our tumble handling does not assume the bug (not read line by line). |
| changes 452 #3 | Runewardens who enter an honourable duel with artefact weapons will have the runes and configuration copied ov... | no-code | Runewarden duels copy runes to the training weapons. grep 'honourable': 0; our runeblade empower (gear_system/003_Runeblade_Empower.lua) is not run in an arena. |
| changes 452 #4 | Infernals who enter an honourable duel with artefact weapons or armour will have the profaned status and setti... | no-code | Infernal duels move the profaned status. grep 'honourable': 0; our profane code (basher/001_Bashing_Functions.lua) is PvE. |
| changes 453 #1 | Achaeans will now receive an email on their IRL birthday like other IRE games! | no-code | birthday emails: out of game. |
| changes 453 #2 | Cities are now able to ORGREQ carpentry workshops to allow their citizens to build furniture without needing t... | no-code | ORGREQ carpentry workshops. grep 'orgreq': 0. |
| changes 453 #3 | HELP INNATE RACIAL ABILITIES now exists to detail the built-in artefact racial powers. | no-code | HELP INNATE RACIAL ABILITIES: the racial artefact facts are filed (kb/changes/2026-11-24_racial-artefact-bonuses.md); grep 'innate racial': 0. |
| changes 453 #4 | HELP AUCTIONARTEFACTS now exists. | no-code | HELP AUCTIONARTEFACTS. grep 'auctionartefacts': 0. |
| changes 453 #5 | HELP EXCOMMUNICATION now exists. | no-code | HELP EXCOMMUNICATION. grep 'excommunic': 0. |
| changes 453 #6 | Newbies will now be reminded periodically about the need to DEFY their limitations. | no-code | newbie reminder to DEFY. grep 'defy': 0. |
| changes 453 #7 | Enchanting is no longer allowed in certain special rooms such as strongholds or digsites. | no-code | enchanting not allowed in special rooms: grep 'enchant' 4 files are item tables; we do not enchant by script. |
| changes 453 #8 | The renown shop now permits batch purchases of 20, 50, and 100 room/custom/bound credits. | no-code | renown shop batch purchases. grep 'renown shop': 0. |
| changes 454 #1 | You can now view how much stilled time remains in your Mnemosyne run via WADE STATUS. If your run is stilled, ... | code-right | WADE STATUS shows 'Stilled time remaining': trigger mnemosyne/116, mnemosyne/004_Parsers.lua:822-913; capture kb/raw/live/mnemosyne_wade_status_stilled_2026-11-30.txt. |
| changes 454 #2 | You now have a total of 48 hours of stilled time per dungeon refreshed upon reaching every 5th floor (so floor... | code-right | 48 hours per dungeon, refreshed at every 5th floor: the parser reads whatever the row says (004_Parsers.lua:852); the refresh needs nothing of ours. Filed in kb/mechanics/mnemosyne-boons.md. |
| changes 454 #3 | HELP MNEMOSYNE has been updated with this information. | no-code | HELP MNEMOSYNE text (grep 'help mnemosyne': 0); the facts of #1 and #2 are filed. |
| changes 455 #1 | WOE SIEGE now scales with intelligence and collar (magic_damage artefact). | no-code | WOE SIEGE scales with intelligence and the collar (a Bard ability): our Bard never sends it. grep 'woe siege', 'recite siege': 0. |
| changes 455 #2 | Damage messages in the tutorial now show the correct damage type. | no-code | tutorial damage messages (game tutorial). grep 'tutorial' 10 files are our own tutorial; none reads a damage type. |
| changes 455 #3 | Novicehood is extended to adventurers up to level 30. | no-code | novicehood to level 30. grep 'novicehood': 0. |
| changes 455 #4 | The pygmy trial has a new tip after SIP HEALTH that points to CURING ON and HELP CURING. | no-code | pygmy trial tip. grep 'pygmy': 0. |
| changes 455 #5 | Conquest lines no longer appear inside housing. | no-code | conquest lines not inside housing (city PvP messages). grep 'conquest': 0. |
| changes 455 #6 | Novices who walk into an area during an active conquest are given grace. | no-code | novices get grace in a conquest. grep 'conquest': 0. |
| changes 455 #7 | While graced, you can no longer attune beacons, raise beacons, CARAVAN PUSH or CARAVAN PILLAGE | no-code | graced novices cannot attune or raise beacons, or push or pillage caravans. grep 'beacon': 0. |
| changes 455 #8 | GOLD now works the same as SHOW GOLD | no-code | GOLD works as SHOW GOLD. grep 'show gold': 0; we read gold from GMCP (genrunning/003_Engaged_Disengage.lua:209). |
| changes 455 #9 | The "Equilibrium used" time is now coloured with your balance highlight colour. | no-code | 'Equilibrium used' coloured with the balance highlight: grep 'equilibrium used' 13 files match the text; a colour code does not change a text match in Mudlet; no capture of the coloured line exists (not checked live). |
| changes 456 #1 | Only reports without a result assigned to them now count towards your submission limit. | no-code | report submission limit counts only reports without a result (classlead reports): kb/classleads/ is local; no code. |
| changes 456 #2 | Battlefury speed/precision can now be added inline at the end of a weaponmastery attack (OVERHAND MAKARIOS CUR... | check-live | battlefury SPEED/PRECISION inline at the end of a weaponmastery attack: the basher sends it inline (basher/002_Class_Bashing.lua:2401), but the PvP Runewarden two-handed code still sends a separate 'battlefury focus &lt;f&gt;' before HEW and PULVERISE until docs/live-checks.md rows 13 and 14 are confirmed (levi_scripts/rw_2h/001_RW_2H_Logic.lua:35-36, :241-249). Filed: raw battlefury_inline_2026-12-07.txt. |
| changes 456 #3 | Shields can now be empowered as runicarmour. | check-live | shields can be empowered as runicarmour. Our 'remweap' job sketches GEBU and GEBO on the shield (SHIELD_SKETCHES, gear_system/003_Runeblade_Empower.lua:29, :66-68) and empowers worn armour (:15-25) but never sends EMPOWER for the shield. Live: whether a shield can now be empowered and what it gives, then decide whether `remweap` should empower it. |
| changes 457 #1 | City novice guides will be notified when their city's newbies log in, similar to using WATCHFOR. | no-code | city novice guides notified on newbie logins (guide duty). grep 'watchfor': 0, 'novice': 0. |
| changes 457 #2 | Some additional tips for the novice tour have been added, to STAND after WRITHEing, as well as to look at thei... | no-code | novice tour tips (game tutorial). grep 'novice': 0. |
| changes 457 #3 | Newbies can now emote at the man in the tutorial without issue. | no-code | newbies can emote at the tutorial man. grep 'novice': 0; our tutorial is our own text (041_Tutorial_Wade.lua). |
| changes 457 #4 | Various city tasks will now award entry level gear pieces upon completion including hints to the larger gear s... | no-code | city tasks award entry-level gear: more pieces for the gear audit (announce 5873); grep 'novice': 0, no other reader. |
| changes 457 #5 | There is now a resplendent page of vellum for the Muse Tome available in the renown shop. | no-code | vellum page in the renown shop. grep 'renown shop': 0. |
| changes 457 #6 | There is now a bloodstained enamel shard in the renown shop. | no-code | enamel shard in the renown shop: grep 'enamel' 5 files are item names (item catalog, duplicate items); a shop item. |
| changes 457 #7 | ANGEL PANIC now requires both balance and equilibrium. | no-code | ANGEL PANIC needs balance and equilibrium (a Priest ability): grep 'angel panic': 1 file, algedonic_defense_1.0/001_Anti_Priorities.lua:1549, a comment on hellsight/slickness, no timing. |
| changes 458 #1 | CARAVAN PUSH can now be stopped by BLOCKing in a direction. | no-code | CARAVAN PUSH stopped by BLOCK (caravan PvP). grep 'caravan': see changes 443 #2. |
| changes 458 #2 | CARAVAN PUSH is now stopped by things that would typically prevent movement outright (paralysis, prone, off ba... | no-code | CARAVAN PUSH stopped by paralysis, prone, off balance: same. |
| changes 458 #3 | CARAVAN CRASH has been added, which allows a caravan to be pushed into a wall or blocker and bust through them... | no-code | CARAVAN CRASH added: same. |
| changes 459 #1 | There are now charges available for: scarab(s), tash'la, will-o-wisp, key(s), runestone(s), holocaust globe(s)... | no-code | charges for scarabs, tash'la, will-o-wisps, keys, runestones, holocaust globes (heraldry). grep 'heraldry': 0; 'scarab' 5 files are the Pariah scarab ability. |
| changes 459 #2 | Rejoice, enchanted snowballs will no longer melt away in your hands, over and over again. | no-code | enchanted snowballs no longer melt. grep 'snowball': 0. |
| changes 459 #3 | Adventurers under level 30 will now accumulate renown, though they will not be told when they are rewarded. Th... | no-code | adventurers under 30 accumulate renown (new players). No code reads renown (grep 'renown': 1 file, a legend-deck text). |
| changes 459 #4 | First time quest completions now reward triple renown of further completions and ignore level restrictions. Th... | no-code | first-time quest completions give triple renown (PvE). Same grep. |
| changes 459 #5 | Incomplete or unapproved quests will no longer show in area quest totals, nor will the adventurer's journal re... | no-code | incomplete quests hidden from totals. grep 'quest log': 0. |
| changes 459 #6 | The renown shop wares have been organized into categories alongside more options for credit amounts! | no-code | renown shop categories. grep 'renown shop': 0. |
| changes 459 #7 | Sparkling snow can now be found on the renown shop. | no-code | sparkling snow in the renown shop: grep 'sparkling snow': 1 file, duplicate items (an item name). |
| changes 459 #8 | Bronze giftboxes now have Prosperian Attractors listed as one of their prize options. | no-code | Prosperian Attractors in bronze giftboxes: grep 'giftbox': 1 file (misc_scripts/045_Duplicate_Items.lua), item names. |
| changes 459 #9 | Goggles of Whitesight are now a bronze giftbox prize, not silver. | no-code | Goggles of Whitesight are a bronze giftbox prize: grep 'goggles': 1 file, the item catalog (a row, not the prize tier). |
| changes 460 #1 | Oniar matching shouts can now be ignored via CONFIG ONIARSHOUTS. | no-code | Oniar shouts can be ignored (Oniar is the PvP ranked arena). grep 'oniar': 0. |
| changes 460 #2 | Oniar queue join notifications for ranked combatants will now use distinct wording for pairs vs solo queues. | no-code | Oniar queue wording. grep 'oniar': 0. |
| changes 460 #3 | Oniar matches should see faster pairing assuming sufficient eligible combatants in the queue. | no-code | faster Oniar pairing. grep 'oniar': 0. |
| changes 461 #1 | House and city leaders may now give out two favours or disfavours each Achaean month. | no-code | favours and disfavours for city leaders (politics). grep 'disfavour': 0; 'favour' 2 files are a tracker comment and a boon text. |
| changes 461 #2 | You can now attach a message to a gold deposit made to another player: DEPOSIT &lt;amount&gt; GOLD TO &lt;person&gt; &lt;mess... | no-code | messages on gold deposits. grep 'deposit': 1 file, the item catalog. |
| changes 461 #3 | BIRTHDAYS no longer includes dormant characters unless ALL is specified, and now accepts a date, such as BIRTH... | no-code | BIRTHDAYS filters. grep 'birthdays': 0. |
| changes 461 #4 | Drinking kawhe now eases your tiredness a little, every once in a while. | no-code | kawhe eases tiredness. grep 'kawhe': 1 file, boon seed text. |
| changes 461 #5 | IH DECAY lists everything in the room that decays, along with how long each item has left. | no-code | IH DECAY. grep 'ih decay': 0. |
| changes 461 #6 | SHIPSCAN BRIEF now also lists nearby seamonsters. | no-code | SHIPSCAN BRIEF lists seamonsters. grep 'shipscan': 0. |
| changes 461 #7 | FLEETSENSE no longer shows drydocked ships. Use FLEETSENSE ALL to include them. | no-code | FLEETSENSE hides drydocked ships. grep 'fleetsense': 0. |
| changes 461 #8 | SHIP AMMO STORE with no crate named will now store every ammunition crate you are carrying. | no-code | SHIP AMMO STORE. grep 'ship ammo': 0. |
| changes 461 #9 | A ship's owner being aboard now counts as having a captain or crew chief present, including for docking. | no-code | ship owner aboard counts as captain. Ships: no code. |
| changes 461 #10 | When a ship is sunk by another ship, the logs of both ships now record it. | no-code | sunk ships logged for both. Ships: no code. |
| changes 461 #11 | Ships now always log when someone assumes command, even with captain notifications turned off. | no-code | ships always log a command change. Ships: no code. |
| changes 461 #12 | SEASQUINT now reaches much further outside of fog. | no-code | SEASQUINT reaches further outside fog. grep 'seasquint': 0. |
| changes 462 #1 | Honours will now show age and birth date on separate lines. | no-code | age and birth date on separate lines: grep 'birth' found no HONOURS trigger that reads age or birth (additional_information_ndb/001-010 and ataxia_ndb/ read city, mark, army, class, element, enemy, Moghedu only; capture kb/raw/live/honours-2026-12-11.txt). |
| changes 462 #2 | Honours will now show Elemental allegiance and membership of the Guardians of Moghedu clan. | check-live | Elemental allegiance is read (additional_information_ndb/008_Elemental_Allegiance.lua:34, code-right); the Guardians of Moghedu line is matched by any HONOURS line that names the clan (010_Guardians_of_Moghedu.lua:34); the exact line is not captured (docs/live-checks.md). |
| changes 462 #3 | Honours will now show class correctly when a player has a race-based class such as Dragons and Elemental Lords... | code-right | class shown correctly for race classes: 007_Player_Class.lua:34 reads '(He\|She\|Fae) is a member of the (.+) class'; the capture shows 'He is a member of the Apostate class.'; stored by 002_Close_Capturing.lua:91-94. |
| changes 462 #4 | Honours will now have a line in yellow indicating enemy status for house, city, and/or order. | code-right | yellow enemy line: 009_Enemy_Status.lua:34 reads 'is an enemy of your (.+)', stored as enemyOf (002_Close_Capturing.lua:97-100); the capture of Akri shows 'She is an enemy of your city.' |
| changes 463 #1 | The staring moppet talisman will now display in COOLDOWNS after use. | no-code | the staring moppet shows in COOLDOWNS. grep 'moppet': 0; no parser of the COOLDOWNS command (grep 'cooldowns' hits are the tracker's passive cure cooldowns, Branching_State_Tracker.lua:1297-1338). |
| changes 463 #2 | Corrected an issue with certain Yggdrasil rats dropping exorbitant amounts of gold. | no-code | Yggdrasil rats' gold (PvE). grep 'yggdrasil': 4 files, room and Crown names; none reads rat gold. |
| changes 463 #3 | Quest 624 should no longer appear in journals. | no-code | quest 624 hidden from journals. grep 'quest log': 0. |
| changes 463 #4 | Elemental Lords now inflict appropriate damage types with battlerage attacks (no change for Earth Lord). | no-code | Elemental Lords' battlerage damage types (PvP against Lords: fire, ice and so on): no Lord class script in levi_scripts/; grep 'firelord' hits are class-name tables. Lord resistances then matter against their battlerage; our resistance code is generic. |
| changes 463 #5 | Drunk bar patrons will no longer inexplicably cause multiple afflictions with no attack message. | no-code | drunk bar patrons (PvE). grep 'drunk': 3 files (dizziness and clumsiness scales and a bashing comment): they time our own afflictions from the game's lines, which now come with an attack message. |
| changes 463 #6 | Spirit maintenance messages have been adjusted slightly to (hopefully) be more clear about exactly what is hap... | no-code | spirit maintenance messages (spirit upkeep text). grep 'spirit maintenance': 0. |
| changes 463 #7 | Denizens should be able to block movement properly again. | check-live | denizens block movement again: the explorer knows only the wall block (mnemosyne/008_Explorer.lua:2934, 009_Swarm_Tactics.lua:7153); a denizen's block line is not captured; the boon Escape Artist (010_Boon_Seed.lua:131) matters again. |
| changes 463 #8 | Many, many typos have been fixed. | no-code | typo fixes: nothing to read (no text of ours is matched against the corrected words by grep of the changed commands above). |
| changes 463 #9 | Shikudo combos now ignore shields while the Hammer and Anvil boon is active. | code-right | Shikudo combos ignore shields with Hammer and Anvil: the claim sets mnemHammerAnvil and ataxiaBasher.shielded=false (aliases/.../mnemosyne/002_Boon_Claim.lua:29) and triggers/336_Mob_Shielded.lua:49 skips the shield handling. |
| changes 463 #10 | Macaws can correctly be foozled as parrots. Rejoice. | no-code | macaws can be foozled as parrots. grep 'foozle', 'parrot': 0. |
| changes 463 #11 | Bloodworm damage no longer triggers Deliverance. | code-right | bloodworm damage no longer triggers Deliverance (our Apostate worms, aliases/apostate/006_WORMS.lua). Our Deliverance handling only reacts to the TARGET having it: tdeliverance calls the target off and picks another (ataxia/ataxia/003_Queueing_Related.lua:132-140, bard/002_Bard_Group.lua:168, class_things/006_Alchemist_Group.lua:481-488); worms no longer set it off, and our rule stays the safe one. grep 'deliverance': 39 files. |
| changes 463 #12 | Ruinate Justice now converts at most 4 afflictions. | no-code | Ruinate Justice converts at most 4 afflictions (Occultist card): our Ruinate triggers read the Wheel of Chaos (dangerous_things/002_Ruinate_Wheel.lua:36) and RuinateLovers only (grep 'ruinate': 2 files). |
| changes 463 #13 | Skirmishing Scythe now skips stripping mass if the player is wearing a shackle. | no-code | Skirmishing Scythe skips stripping mass when a shackle is worn (an opponent's strip): mass is kept by SSC (aliases/.../008_Selfishness___Rebounding___Mass___Breathing.lua:36-44). grep 'shackle': GALLOP alias, mapper, item catalog. |
| changes 463 #14 | Defense strips from the Mnemosyne should now re-apply mass if you are wearing a shackle. | no-code | Mnemosyne defence strips re-apply mass when a shackle is worn (PvE): same mass keepup; nothing reads it. |
| changes 463 #15 | DOUBLESTAB now prefers envenoming your wielded weapon | check-live | DOUBLESTAB prefers envenoming the wielded weapon: our Serpent sends 'dstab &lt;t&gt; &lt;v1&gt; &lt;v2&gt;' (serpent/002_Serpent_Offense.lua:2683, :2687; the DSTAB rules at :115); what happens to venoms named in the command is not stated. Live: one DSTAB with two named venoms. |
| changes 463 #16 | Some Metamorphosis attacks should now properly fill vials with venom from the rift when running out. | no-code | Metamorphosis attacks fill vials from the rift (Druid, Sentinel): not our classes; grep 'metamorph': 2 files (a legend-deck row, the Might defence 009_Might_(Metamorph).lua). |
| changes 463 #17 | Bladedance attacks will now properly do limb damage to their user upon hitting rebounding. | code-right | Bladedance attacks hurt their user on rebounding: both Bard dispatchers send 'blade punctuate' when the target has shield or rebounding (bard/001_LeviBard.lua:384-385, :528-529); punctuate strips rebounding first (kb/classes/bard.md:47). A stale rebounding belief now costs a limb. |
| changes 463 #18 | Detaching a suppression sigil should now fully remove its effect. | no-code | detaching a suppression sigil removes its effect (PvP sigils). grep 'suppression sigil': 0. |
| changes 463 #19 | Attacking denizens in the Mnemosyne can no longer change standing with their associated faction. | no-code | attacking denizens in the Mnemosyne no longer changes faction standing (PvE). grep 'faction': 3 files (defence sorting, serpent, hypnosis), none standing. |
| changes 463 #20 | Denizens return to previous expected behavior after an invasion. | no-code | denizens return to expected behaviour after an invasion (PvE). grep 'invasion': 0. |
| changes 463 #21 | The Ethian Saga now properly panics only mounts, plus other non-boss denizens when enhanced by boon, and shoul... | no-code | the Ethian Saga panics only mounts (and non-boss denizens with a boon): grep 'ethian': 3 files (legend deck, boon seed, item catalog), which list it; we send no Saga. |
| changes 463 #22 | Spiritwalkers no longer drown. | no-code | Spiritwalkers no longer drown. grep 'spiritwalker': 0. |
| changes 463 #23 | In digsites, digging through no longer re-blocks the exit from the other side. | no-code | digsite exits are not re-blocked from the other side: grep 'digsite': 2 files of room coordinates (wildwalker/003_Wilderness_Exits.lua:36), no exit logic. |
| changes 463 #24 | Rivers are now much more truthful: they no longer lie that they pushed you away when you were held in place so... | no-code | rivers no longer lie about pushing you: grep 'river': 18 files, area names and mount code; none parses the push message (not read line by line). |
| changes 463 #25 | Unnamables can now keep their tentacles defense up via serverside, similar to Occultists. | no-code | Unnamables keep their tentacles defence via SSC: deffing/004_Defence_Sorting_-_Cleaner.lua:179 maps the name; the keepup is the game's. grep 'tentacles': 4 files. |
| changes 463 #26 | CURING STATUS now shows the settings for "focus with guilt" and "focus with fulminated" settings. | code-right | CURING STATUS shows 'focus with guilt' and 'focus with fulminated': we read only 'Sipping:' and 'Sip health at:' (triggers/curing/003_Curing_Status_Sip_Line.lua:36-38); extra rows are ignored. |
| changes 463 #27 | Interacting with ship auras and libraries are now blocked while phased. | no-code | ship auras and libraries blocked while phased: ships; no code. |
| changes 463 #28 | OWHO no longer counts as movement. | no-code | OWHO no longer counts as movement. grep 'owho': 0. |
| changes 463 #29 | FARSEE now works with the Sphinx investment. | check-live | FARSEE works with the Sphinx investment. Our locate system sends 'farsee &lt;name&gt;' (locate_relay/001_Locate_System.lua:131, 002_Locate_World.lua:132, locate/002_LocateTell2.lua:43, 003_Party_Locate.lua:41) and reads the answer in locate_relay/003_Farsee_Success.lua and mapper achaea/002_Farsee_initial.lua; the output of a Sphinx farsee is not captured. Live: one farsee with the Sphinx investment; our 'scr' alias (aliases/003_FARSEE.lua) is `scry for`, a different ability. |
| changes 463 #30 | The Erato card now makes the target stop following after pulling them into the trees. | no-code | the Erato card makes the target stop following: our legend deck row (legend_deck/002_Legend_Deck_DB.lua:1184-1195) says only 'thrown into the trees'; a description detail, no logic. grep 'erato' (word): the legend deck DB and its function list only. |
| changes 463 #31 | News articles' TO field will now respect multiple words. The clan of Excidium's strangle hold on news consumpt... | no-code | news TO field takes multiple words: no code. |
| changes 463 #32 | GLANCE HARBOUR no longer changes your CONFIG MAPSHOW setting. | code-right | GLANCE HARBOUR no longer changes CONFIG MAPSHOW: we send 'config mapshow off' ourselves (genrunning/003_Engaged_Disengage.lua:216), independent of glance; grep 'glance harbour': 0. |
| changes 463 #33 | Whistling away your mount dismounts you first. Platinum whistles now display customization properly. | no-code | whistling away a mount dismounts you first (mounts are our PvE aid): grep 'whistle' 4 files: item rows and a Runewarden falcon trigger (370_Runewarden_Falcon_Rake_Cooldown.lua:33), not the mount whistle. |
| changes 463 #34 | Oryxes now respect parry instead of using a cheat to bypass it. | check-live | oryxes respect parry: the oryx death note says the charge passed our SHIELD (mnemosyne/009_Swarm_Tactics.lua:916, basher/001_Bashing_Functions.lua:1929), which a parry fix does not touch; live: the next oryx. |
| changes 463 #35 | Unnamables can now see Karma in their custom prompt. | no-code | Unnamables see Karma in their custom prompt. grep 'karma': 2 files (item catalog, a Horror trigger). |
| changes 463 #36 | CREDIT HISTORY names class and clan slot purchases instead of calling them tradeskill licences. | no-code | CREDIT HISTORY wording. grep 'credit history': 0. |
| changes 463 #37 | RUNEBLADESLIST now includes weapons in worn weapon holders. | no-code | RUNEBLADESLIST includes weapons in holders. grep 'runebladeslist': 0; our weapon detect reads the wielded blade (misc_scripts/023_Weapon_Detect.lua). |
| changes 463 #38 | Humble heroes can see their own HONOURS DEEDS. | no-code | humble heroes see their own HONOURS DEEDS: grep 'deeds': 1 file (a coin experience trigger). |
| changes 463 #39 | Mermen no longer deal unblockable damage in the Mnemosyne. | no-code | mermen no longer deal unblockable damage in the Mnemosyne (PvE): grep 'merm': 0; no table by denizen name; deaths to mermen before 2026-12-13 are another population (page note). |
| changes 463 #40 | Errant mud elementals no longer invisibly attack. | no-code | errant mud elementals no longer attack invisibly: grep 'mud elemental': 0; same date boundary. |
| changes 463 #41 | Interacting with many corpses of mixed variety will no longer generalize them. | no-code | mixed corpses are no longer generalised: grep 'corpse' 49 files act by item id (butchering 176_Butchering.lua); no capture of the changed grouping exists (not read line by line). |
| changes 463 #42 | Tzantza should now show the correct person dying. | no-code | tzantza shows the correct person dying: Shaman tzantza triggers (401_Target_Has_Died.lua, 010_Failed_Tzantza.lua) read the death line; a changed text would break one, the post does not say it changes. grep 'tzantza': 7 files. |
| changes 463 #43 | Bears are now properly aggressive in the Mnemosyne. | no-code | bears are aggressive in the Mnemosyne (PvE danger): no denizen-name table in mnemosyne/ or basher/ (grep 'dwarf': 0, 'servitor': 1 file, a Psion line; 'bear': 39 files of ordinary words); deaths and hits before 2026-12-13 are another population (page note). |
| changes 463 #44 | Dwarves are now properly aggressive in the Mnemosyne. | no-code | dwarves are aggressive in the Mnemosyne: grep 'dwarf': 0; same boundary. |
| changes 463 #45 | Being mounted no longer hides avatar description. | no-code | mounted players show the avatar description: cosmetic. |
| changes 463 #46 | TELLSOFF only starts its cooldown when the toggle succeeds. | no-code | TELLSOFF starts its cooldown only on success. grep 'tellsoff': 0. |
| changes 463 #47 | Servitors are now correctly aggressive when in the Mnemosyne. | no-code | servitors are aggressive in the Mnemosyne: grep 'servitor': 1 file (Psion logic); same boundary. |
| changes 463 #48 | Grove screen now wears off when you move your Grove. | no-code | Grove screen wears off when the Grove moves (Druid, Sylvan). grep 'grove screen': 0. |
| changes 463 #49 | Randomised Mnemosyne environments no longer pick Shadowscape. | no-code | randomised Mnemosyne environments do not pick Shadowscape (PvE). grep 'shadowscape': 0. |
| changes 463 #50 | Shin Augment cooldown now shows on COOLDOWNS. | no-code | Shin Augment cooldown on COOLDOWNS: our Blademaster code uses SHIN AUGMENT by its own lines (aliases/configs/021_Shin_Augment.lua, basher/002_Class_Bashing.lua:1192-1202); no COOLDOWNS parser (see #1). |
| changes 463 #51 | HYDRA SNAP will now use your target implicitly, similar the other hydra attacks. | no-code | HYDRA SNAP uses the target implicitly (not our class). grep 'hydra snap': 0. |
| changes 463 #52 | Death Knights are slightly less overtuned when hitting knees in particular. | no-code | Death Knights hit knees slightly less (PvE): our limb handling reads lines, not rates (basher/002_Class_Bashing.lua:4880 notes two Death Knights doing 5145 to us); grep 'death knight': 4 files. |
| changes 463 #53 | Hybrid Tsol warriors and Tsol'teth berserkers are no longer natively crit resistant in the Mnemosyne. | no-code | hybrid Tsol warriors and Tsol'teth berserkers lose native crit resistance in the Mnemosyne: our crits work better against them; grep 'tsol': 11 files hold Tsol'dasi death notes (basher/001_Bashing_Functions.lua:1030), no crit table by denizen. |
| changes 463 #54 | Phaestean Fortitude is now correctly spelled. | code-right | since v4.7.752 our key is the game's new spelling (010_Boon_Seed.lua, 024_Boon_Use.lua), so a claim sends it; M._baseBoonName (mnemosyne/004_Parsers.lua) folds the old spelling into it (test_boon_bands.lua). Still live: the boon needs a drink, and we own none: the advisor scores it inert (live-checks 740) |
| changes 464 #1 | White Heaven's Shattered Star is now correctly an offensive boon. | check-live | Shattered Star is an offensive boon: our catalogue keeps the category of the last contemplate (mnemosyne/007_History.lua:758 overwrites it on a whole contemplate); the seed has none (010_Boon_Seed.lua:390). Live: mnem boonfill at a boon screen, read the category. |
| changes 464 #2 | Pri'alysh moor archetype now has a spawning alert. | no-code | Pri'alysh moor archetype spawning alert (PvE). grep 'pri'alysh': 0. |
| changes 464 #3 | Boxes of parts will now automatically decay and tradein as per all other consumables. | no-code | boxes of parts decay and trade in. grep 'boxes of parts': 0. |
| changes 464 #4 | Promo lanterns that were intended to decay into credits (as per the related announce some years ago), now actu... | no-code | promo lanterns decay into credits: grep 'lantern': 4 files (item names, duplicate items). |
| changes 464 #5 | Stockroom reports will now be mailed to shop owners every serenade. For now shop reports will also remain in t... | no-code | stockroom reports mailed to shop owners. grep 'stockroom': 1 file (a mapper exit cleanup). |
| changes 464 #6 | Mailed stockroom report letters will now include the name of each purchaser instead of prefacing every line wi... | no-code | mailed report letters name purchasers: grep 'stockroom' as in #5. |
| changes 464 #7 | Interior Ministers can now use CITY SHOP TUN RESET &lt;id&gt; to return a tun to the original purchaser. In the even... | no-code | CITY SHOP TUN RESET. grep 'tun reset': 0. |
| changes 464 #8 | Shop owners can now use "NOVICE" as a group for price policies and bin visibility. | no-code | shop owners can use NOVICE as a group. grep 'novice': 0. |
| changes 464 #9 | Corrected several instances where leftover event or other "temporarily big and strong" denizens had their extr... | no-code | leftover event denizens' extra health no longer bleeds into the Mnemosyne: some mobs give less gold and XP; our wade numbers read the game's own lines, not a table. grep 'drop rate': 0. |
| changes 464 #10 | After completing the Great Rock conspiracy, new players will now find that upon greeting their respective deni... | no-code | advice after the Great Rock conspiracy (new players). grep 'great rock': 0. |
| changes 465 #1 | New characters will automatically be inducted into the VIP clan if they select screenreader mode during the in... | no-code | VIP clan for screenreader users. grep 'screenreader': 0. |
| changes 465 #2 | CURING PRIORITY LIST now optionally accepts a curing type to filter the list on. EAT, SMOKE, APPLY, RESTORATIO... | code-right | CURING PRIORITY LIST accepts a type filter: we send it unfiltered (ataxia/ataxia/002_Prio_Management.lua:581, :632) and read the header '^Your affliction curing priorities for the priority set (\S+):' (716_Curing_Priority_List.lua:34); the filter is optional. |
| changes 465 #3 | Classleads can now be commented on via CLASSLEAD &lt;num&gt; COMMENT &lt;text&gt;. Removing an endorsement no longer delet... | no-code | CLASSLEAD &lt;num&gt; COMMENT &lt;text&gt;: classlead comments are the maintainer's own words (announce 5872: no AI-written comments); tools/kb_classleads.py stays read-only. grep 'classlead comment': 0. |
| changes 466 #1 | Players will now automatically INRIFT ALL upon logging out or disconnecting. | no-code | the game now sends INRIFT ALL at logout and disconnect, so our own 'inr all' in leviticus/316_Logout_initiated.lua:38,46 is redundant for the rift but stays (it is sent when the logout prayer starts, before the logout itself; line 38 also takes 50 ink from the maintainer's palette). Nothing reads the new automatic rift. Grep: inr all in src_new |
| changes 466 #2 | AUDIT HEALTH and AUDIT MANA now exist. | code-wrong | gowade sketched a berkana rune that adds no health regen at a level 3 health regen artefact (AUDIT HEALTH 2026-12-16: artefact +3, berkana +1, "Regen Level 3 (1 level unused)"; HELP 5.1.1). Fixed: gowade skip (ataxiaGoWade_berkanaWasted, mnemosyne/019_Go_Wade.lua) and the boon advisor scores Berkana Surround 0 while the rune is known off (024_Boon_Use.lua U.score; the boon works only while the rune is on, 010_Boon_Seed.lua:66). A sketch inside the tower is not built: live checks 232, 233. kb/raw/live/2026-12-16_audit-health-mana.txt |
| changes 466 #3 | Purchasing the renown shop xp bonus while you already have it active will no longer set it to one hour, losing... | no-code | the renown shop xp bonus is bought by hand; no part of LEVI buys it or reads its timer. Grep 'renown shop\|renown.*xp\|xp bonus' in src_new (*.lua, *.yaml): only unrelated legend-deck rows. For our play (PvE wades) it means a purchase while it runs now adds an hour: buy late, not early |
| changes 466 #4 | Nausea is now considered a physical affliction for the purposes of the Occultist Readaura skill. | code-right | 511_Readaura_Get_Affs.lua:36,44-56 keeps only the counts of the line 'suffers from N physical afflictions and M mental afflictions' (readAuraAffs.count = physical count); no list of physical or mental affs exists (grep physical\|mental in 508, 016, 017: no match). Nausea now adds 1 to the physical count, and the code only reads it as zero or not, so it fits as it is |
| changes 467 #1 | Several boons that modified your maximum health, mana, willpower or endurance have been rephrased to better cl... | code-wrong | the advisor read the number of Death's Demise and Gravedigger word for word (mnemosyne/014 BOON_TOP_TIER). Fixed in v4.7.751: M.topNumber takes several wordings and falls back to the text we know. The new texts are not captured: live check 761 |
| changes 467 #2 | The contendersglass talisman now shows the exact resistance of the denizen in question as well as several comm... | code-wrong | trigger 771 read only a word before 'resistance', and a name was considered once ever. Fixed in v4.7.751: exact numbers, a strict reader of the block, samples of new wording (bash resist lines), each name asked once more. The new lines are not captured: live check 760 |
| changes 468 #1 | The Moppet cooldown has been changed from a generic cooldown to separate cooldowns for each separate boss. | no-code | the staring moppet (TURN at a dead foray boss, PUSH to go to that foray's entrance; kb/raw/help/19.24.14_renegades-talismans.txt:28) now has one cooldown for each boss. No part of LEVI uses a moppet (grep moppet in src_new: no match), and our stored item lists show none of ours |
| changes 468 #2 | PROBE hints! This new feature will now help identify how to use an Artefact, Talisman, Promo item or similar w... | no-code | PROBE now ends with the command that explains the item: 'It is an artefact. See ARTSEARCH &lt;NAME&gt; for more information.' (a talisman: TALISMAN INFO &lt;PIECE&gt;). Read 2026-12-22 from our items: kb/raw/live/2026-12-22_artefact_probes.txt. Nothing of ours parses PROBE for it |
| changes 468 #3 | There is now a new rarity for boons granted by shrines in the Mnemosyne. | code-right | the shrine rarity 'divine' is known since v4.7.806 to 809: mnemosyne/007 RARITY_COLOUR, 014 weights and bands, 011, 028 |
| changes 468 #4 | The output of BOON CLAIMED now has each boon coloured based on its rarity. | code-right | trigger mnemosyne/013 reads the rows of BOON CLAIMED by their text, so their colours change nothing |
| changes 468 #5 | ARTSEARCH now works with multiple words. | no-code | ARTSEARCH takes several words: .claude/skills/ask-the-game/SKILL.md says so now |
| changes 469 #1 | Due to a typo fix, all "Windcutter" ships-in-a-bottle inadvertently had their custom names wiped. The ability ... | no-code | the names of the Windcutter ships-in-a-bottle; no part of LEVI names or reads a ship in a bottle (grep windcutter in src_new: no match) |
| changes 469 #2 | There is now an ONIAR landmark for the Oniar Estate spectator location. | no-code | the ONIAR landmark (the spectator place of the Oniar Estate); LEVI holds no list of landmarks |
| changes 469 #3 | Many more promotional items / etc have information regarding their use on PROBE. | no-code | more items name their command on PROBE; nothing of ours parses PROBE. Every item of ours that was in reach already answered with one: kb/raw/live/2026-12-22_artefact_probes.txt |
| changes 469 #4 | When you WADE MNEMOSYNE &lt;mode&gt; you will now be prompted what modes you are about to wade in and will need to a... | code-wrong | gowade sent WADE MNEMOSYNE &lt;mode&gt; without CONFIRM (mnemosyne/019). Fixed in v4.7.829: with a saved mode `confirm` goes with the command, and trigger mnemosyne/169 answers a question of the game. The prompt's text is not captured: live check 855 |
| changes 469 #5 | You can now WADE STILL at any shrine offering, not only boon offerings. | code-wrong | a climb that was stilled at a shrine opens on the shrine's offer, and only a boon screen or GO! told LEVI that we are in, so gowade left curing off. Fixed in v4.7.829: mnemosyne/004 M.onShrineLine counts the offer as the way in |
| classleads 176 #1 | (Bladedance) (265): New tempo: VIVACE. | check-live | the new tempo VIVACE (265). The PvE basher knows it (basher/002_Class_Bashing.lua; grep 'vivace': 5 files) but the PvP Bard dispatcher never selects it: its tempo branches name only Adagio, Moderato and Allegro (levi_scripts/bard/001_LeviBard.lua:536-558), so a Bard on Vivace falls to 'blade flick'. Whether Vivace is worth using in a fight is a combat question (a Bard offence study), not answered here. |
| classleads 176 #2 | (Bladedance) (265): New ability: ENCIRCLE. | no-code | Bladedance ENCIRCLE (265): grep 'encircle': 2 files, Devour trigger patterns (663_Devour_two.lua:38, 664_Devour_start_on_someone_else.lua:38) that match a different line; our Bard never sends ENCIRCLE (kb/classes/bard.md:38). |
| classleads 176 #3 | (Composition) (161): You can now FINALE in place of a REFRAIN. | check-live | FINALE in place of a REFRAIN (161). Our Bard sends 'blade flick &lt;t&gt;;finale &lt;t&gt;' (levi_scripts/bard/001_LeviBard.lua:390) and a bare ';finale &lt;t&gt;' (:562) as separate commands joined by ';', not inline in place of the refrain, and a ';' chain is not one queue entry. `bladefinale` is tracked (:71, :240-244). Live: whether `blade flick &lt;t&gt; finale` works and is better. |
| classleads 176 #4 | (Sagas) (59): New ability: PROLOGUE. | no-code | Sagas PROLOGUE (59): grep 'prologue': 0. |
| classleads 176 #5 | (Woe) (59): New ability: PROLOGUE. | no-code | Woe PROLOGUE (59): grep 'prologue': 0. |
| classleads 176 #6 | (Weaponmastery) (101): (Dual blunt): You can now append oppression invests to the end of relevant blunt attack... | no-code | Weaponmastery dual blunt inline oppression invests (101): the old Infernal script that sent them separately was deleted in v4.7.591 (CONFLICTS #48); the post gives no inline syntax. grep 'oppression invest': 0. |
| classleads 177 #1 | (Groves) (234): LASTHARVEST has been removed from the skill. | no-code | Groves LASTHARVEST removed (234). grep 'lastharvest': 0. |
| classleads 177 #2 | (Groves) (64): VIGOUR and similar shall now only drain sunlight if you have enough to cast the ability. | no-code | VIGOUR and similar drain sunlight only if enough (64): grep 'vigour' 3 files: item catalog, a tireless trigger, the Apostate vigour script (another ability). |
| classleads 177 #3 | (Metamorphosis) (337): WREATHE now adds burning stacks. | no-code | Metamorphosis WREATHE adds burning stacks (337, opponent Druid/Sentinel): grep 'wreathe' 17 files are tracker names; stacking follows the game's lines. |
| classleads 177 #4 | (Metamorphosis) (337): WYVERN FRENZY can now be WREATHED. | no-code | WYVERN FRENZY can be WREATHED (opponent): grep 'wyvern': 2 files (a kill alarm, item catalog). |
| classleads 177 #5 | (Metamorphosis) INCINERATE has had its health kill threshold reduced to 40%, but now scales up with burning st... | code-right | INCINERATE kills below 40%, 50, 55 and 60% at one, two and three stacks of burning (record 396): Algedonic.INCINERATE (algedonic_defense_1.0/003_Kill_Alarms.lua) has the base of 40 since v4.7.687, and the ASSESS hint of a Druid (698_Assess.lua) reads it by the target's stacks. |
| classleads 177 #6 | (Metamorphosis) (337): Summoned FLAME has undergone some changes: | no-code | Summoned FLAME changes (337), heading of #7 and #8: opponent mechanic; grep 'summon flame': 0. |
| classleads 177 #7 | (Metamorphosis) On morphing to a different form, you have thirty seconds of time to summon flame again. If you... | no-code | On morphing you have 30 s to summon flame again (opponent). Same grep. |
| classleads 177 #8 | (Metamorphosis) If you do not summon flame again within said window, you'll take backlash damage and flame wil | no-code | No flame in the window gives backlash damage (opponent). Same grep. |
| classleads 177 #9 | (Oppression) (152): ACCUSATION has been added to the skill. | no-code | Oppression ACCUSATION added (152): the post gives no detail. grep 'accusation': 0. |
| classleads 177 #10 | (Reclamation) (324): EMBRACE no longer requires vines. | code-right | Reclamation EMBRACE no longer requires vines (324): our Embrace response was changed in v4.7.560 (page 2026-10-23_classleads.md, 'Reclamation'). |
| classleads 177 #11 | (Subterfuge) (Admin): The snake pets sileris strip has been altered to be progressive rather than one and done... | code-right | the snake pet's sileris strip is progressive: our Serpent strips sileris with gecko and does not count on the adder; 'order adder kill' is sent only when the adder is here (serpent/002_Serpent_Offense.lua:3123-3138); CONFLICTS #49. |
| classleads 177 #12 | (Subterfuge) Note: my goal here was for this to facilitate the late game scytherus push but in practice it was... | no-code | Subterfuge note (the scytherus push and frat): the reason of #11; no separate behaviour. |
| classleads 178 #1 | (Chivalry) (19): There is now the ability to edit lineages on the admin side. The guild can work with us to ge... | no-code | Chivalry lineage editing (19): admin tool for knights; no combat effect. |
| classleads 178 #2 | (Crystalism) (207): DESTABILISE now requires balance and equilibrium, not just equilibrium. | code-right | Crystalism DESTABILISE needs balance and equilibrium (207): since v4.7.718 the Magi offense sends 'vibe destabilise' (OVERLOAD, mage/004_Magi_Offense.lua:1843, picked at :1908 and :2147). Its round goes out only with both up (dispatch, :2409), waits in the freestand queue, which is Eqbal (kb/raw/help/4.6.1_queueing.txt:71-72), and carries no wield, whose balance cost is not captured (:2348); the simulator spends no balance on any Magi cast, so it is always there (tools/sim/magi/params.json eq_overload). Re-judged 2026-12-17. |
| classleads 178 #3 | (Crystalism) (207): New ability: OVERLOAD. | code-right | Crystalism OVERLOAD (207): the Magi offense sends it after `mm overload on` (ww and xx, mage/004_Magi_Offense.lua:1843-1866: the missing lock piece, asthma, or stupidity against an Alchemist; all five afflictions of ABADMIN 3289); against a Magi with vibrations a lock affliction can come without a spell (CONFLICTS #39). Re-judged 2026-12-17. |
| classleads 178 #4 | (Domination) (216): Summoning entities on the Chaos Plane now has a different message. | no-code | Domination message for summons on the Chaos Plane (216). grep 'chaos plane': 0. |
| classleads 178 #5 | (Elementalism) (208): New ability: PEBBLE. | no-code | Elementalism PEBBLE (208): not sent by us; the 'pebble' hits are the travel artefact (mapper 001_Load_settings.lua:86) and the item catalog (grep 'pebble': 7 files). |
| classleads 178 #6 | (Hypnosis) (admin): SUGGEST while off balance now has a fixed, unmodifiable equilibrium. | code-right | Hypnosis SUGGEST off balance has a fixed equilibrium (admin): since v4.7.563 our Serpent sends SUGGEST, SEAL and SNAP after the attack (serpent/002_Serpent_Offense.lua withStep); CONFLICTS #45. |
| classleads 178 #7 | (Hypnosis) Notes: the attempt to slow down serpent early game while preserving the post snap explosiveness of ... | no-code | Hypnosis note (slow the Serpent early game): the reason of #6; it may be reverted, so watch the boards. |
| classleads 178 #8 | (Hypnosis) (admin): SEAL is now unmodified equilibrium when off balance. | code-right | Hypnosis SEAL off balance is unmodified equilibrium: as #6 (CONFLICTS #45). |
| classleads 178 #9 | (Hypnosis) See above. | no-code | Hypnosis 'See above': refers to #8. |
| classleads 178 #10 | (Physiology) (229): Tempered MELANCHOLIC now caps passive mana regen level. Level two at two stacks, level one... | no-code | Physiology tempered MELANCHOLIC caps mana regeneration (229): tracked on us as an affliction only (ataxia/005_Prompt_Affs.lua:24); nothing models mana regeneration (grep 'mana regen': 2 files, gear audit and item catalog, a gear effect). |
| classleads 178 #11 | (Pranks) (9): SUICIDEMICE that are used now return to the owner at the end of said owner's participation in an... | no-code | Pranks SUICIDEMICE return after an arena match (9). grep 'suicidemice': 0. |
| classleads 178 #12 | (Pranks) (264): MICE now shows each mouse's strapped bomb type. | no-code | Pranks MICE shows the bomb type (264). grep 'mice': 1 file (item catalog). |
| classleads 178 #13 | (Psionics) (236): New ability: PULSE. | no-code | Psionics PULSE (236): not sent by us; the 'pulse' hits are a Monk confusion line and tracker names (telepathy_tekura/002_Confusion.lua:38); grep 'pulse': 30 files, mostly tracker names. |
| classleads 178 #14 | (Spirituality) (53): ANGEL PANIC now gives slickness instead of fear if the target suffers from HELLSIGHT. | no-code | Spirituality ANGEL PANIC gives slickness instead of fear on a hellsighted target (53): an opponent Priest effect; our curing priority comment already assumes it (algedonic_defense_1.0/001_Anti_Priorities.lua:1549); no trigger records fear from it. grep 'angel panic': 1 file. |
| classleads 178 #15 | (Spirituality) (253): Finishing a prayer of at least two verses now forces an additional ablaze tick (does not... | no-code | Spirituality prayers of two verses force an extra ablaze tick (253): opponent Priest; we count no ablaze ticks on targets. grep 'ablaze tick': 0. |
| classleads 178 #16 | (Striking) (270): When a target has a broken head, strike EYES now additionally delivers hallucinations and st... | code-right | Striking: on a broken head STRIKE EYES gives hallucinations and STRIKE TEMPLE dizziness (270): striking/009 checks the head since v4.7.687, striking/008 since v4.7.451. What EYES gives on a whole head: live check 151. |
| classleads 178 #17 | (Subterfuge) (31): HYPERSIGHT now possesses star sigil functionality when active and conditions are met. Condi... | no-code | Subterfuge HYPERSIGHT has star sigil functionality (31, an opponent Serpent effect): grep 'hypersight' 3 files: a defence name (deffing/004_Defence_Sorting_-_Cleaner.lua:252); the 'star sigil' hit is the Apostate alias 010_STAR_SIGIL.lua, another ability. |
| classleads 178 #18 | (Sublimation) (37): HALOPHILIC has had its reagent cost tripled. It now also clears vines in one toss (with dr... | no-code | Sublimation HALOPHILIC reagent cost and vines (37, opponent Alchemist): our vines handling is a fire clear (aliases/083_Firelash.lua:23); grep 'halophilic': 0. |
| classleads 178 #19 | (Telepathy) (115): Locks and lock-based abilities now treat an adjacent room to you as being in the same area ... | no-code | Telepathy locks reach an adjacent room (115): lock loss follows the game's lines (allies_enemies/011_Mind_Lock_Gone.lua), not our room. grep 'adjacent room': 2 files, a totem checker and a legend deck text. |
| classleads 178 #20 | (Weaponmastery) (93): (Dual Blunt): EXPEND now gives a uniform relapse message to the attacker when an afflict... | check-live | Weaponmastery dual blunt EXPEND relapse message (93): the blind 2.5 s timers (leviticus/expend_afflictions/006-012) are gone since v4.7.687; the uniform line is not captured, so no relapse is recorded. Live check 150. |
| classleads 178 #21 | (Weaponmastery) (157): (Two Handed): New ability: RETALIATE. | no-code | Weaponmastery two-handed RETALIATE (157): a new ability; grep 'retaliate': 0 (a 'retaliation' defence key exists, deffing/004_Defence_Sorting_-_Cleaner.lua:103, unrelated until the AB is read). |
| classleads 178 #22 | (Woodlore) (301): New ability: GRAPPLE. | no-code | Woodlore GRAPPLE (301). grep 'grapple': 0. |
| classleads 178 #23 | (Misc) (bug): outfit switching no longer bypasses shackle delayed mass in regards to the shackle artefact. | no-code | Misc: outfit switching no longer bypasses the shackle's delayed mass: grep 'outfit': 2 files of item tables; our armour swaps (gear_system/002_Armour_Paragons.lua) use no outfit. |
| classleads 178 #24 | (Misc) (141): Assessing from an arena's spectator stands now also shows the target's mana. | check-live | assess from an arena's spectator stands now also shows the target's mana (141): 698_Assess.lua keeps the text after the health that names the mana since v4.7.687; the form of the line is not captured. Live check 152. |
| classleads 178 #25 | (Misc) (307): Level one grimoire and gem of reincarnation have had their cooldowns reduced to twelve hours fro... | no-code | Misc: level one grimoire and gem of reincarnation cooldowns 24 h to 12 h (307): artefact facts (docs/artefacts-reference.md); no code reads them. grep 'reincarnation': 0. |
| classleads 178 #26 | (Misc) (232): Third party affliction cures now only show to those who have relevant skill access where appropr | code-right | Misc: third-party affliction cures are shown only to those with relevant skill access (232): each of the 25 leaves the tracker without its line since v4.7.687 (an eat, smoke, focus or salve through V3, or a clock of ataxia_TARGET_AFF_SECONDS, ataxia/017); kb/afflictions/class-cures.md has the table. |
| classleads 178 #27 | (Misc) The full affliction list for this is: bloodfire, coldfate, conflagration, constricted, degenerate, earw... | no-code | Misc: the list of the 25 afflictions (bloodfire, coldfate, ... whisperingmadness): the object of #26; its verdict is #26's. |
| classleads 179 #1 | The following changes to boons and affixes have been implemented in the Mnemosyne: | no-code | the framing sentence of the post; the lines under it carry the verdicts |
| classleads 179 #2 | (System Changes) The experience curve for Mnemosyne denizens has been adjusted: early ripples now reward sligh... | no-code | no part of LEVI computes experience from a ripple; the wade log records what the game prints. For our play: early ripples give a little more, the deepest a little less |
| classleads 179 #3 | (System Changes) Separately, overall experience gain in the Mnemosyne has been reduced by a minor amount. | no-code | as line 2: nothing of ours reads an experience rate |
| classleads 179 #4 | (System Changes) To offset this reduction, Ascension runs now grant additional experience from denizens slain ... | no-code | Ascension experience: nothing of ours reads it, and gowade sends a plain 'wade mnemosyne' (Infinite; mnemosyne/019_Go_Wade.lua:941). Live check 768 |
| classleads 179 #5 | (System Changes) There is now a cap on how many threads can be earned in a single Mnemosyne run of 1000 thread... | no-code | thread cap of 1000: mnemosyne/020_Wade_Log.lua:609 records the number the game prints; no code predicts a total. For our play: nothing to gain in threads past about ripple 100. Live check 768 |
| classleads 179 #6 | (System Changes) Denizens in ripples 40-49 now attack slower. Ripples 50+ are unchanged. | no-code | no package code keys on a ripple number for denizen speed (grep 'ripple &gt;= 4x' in mnemosyne and ataxia: no match); CONFIRMED (OURS, 2026-12-21): one attack in 2.0 s at ripples 40-49 (it was 1.5 s), 1.5 s from ripple 50: `kb/mechanics/denizen-blows.md`. `tools/mob_db.py` leaves the older records of ripples 40-49 out |
| classleads 179 #7 | (System Changes) The renown rewarded for wading through 10 ripples of the Mnemosyne has been increased to 1000 | no-code | renown per 10 ripples: nothing of ours reads the amount (grep renown in mnemosyne: no match) |
| classleads 179 #8 | (System Changes) Fixed an issue with how multiple boons granting resistance to the same damage type stacked. B... | code-right | mnemosyne/011_Bonuses.lua:576-600 combines boon resistances of one type as 1 - prod(1 - r) (v4.7.756) |
| classleads 179 #9 | (System Changes) Fixed an issue where boons granting critical hit chance or critical hit damage did not apply ... | no-code | a game fix to boon critical hits; no code of ours computes our critical hit chance from the fix. The changed boons have their own lines below |
| classleads 179 #10 | (System Changes) The 'potency' defence has been added, which is accessible through certain boons. | check-live | no trigger or defence list of ours names a 'potency' defence (grep potency in src_new: comments and one boon description, mnemosyne/010_Boon_Seed.lua:344; no defence). Capture its gain and loss lines (live check 767) |
| classleads 179 #11 | (System Changes) The 'fortitude' defence has been added, which is accessible through certain boons. | check-live | no trigger or defence list of ours names a 'fortitude' defence. Capture its lines (live check 767) |
| classleads 179 #12 | (System Changes) The 'exhaustion' affliction has been added. | no-code | AFFLICTION SHOW EXHAUSTION is filed (kb/raw/live/affliction_show/exhaustion@2026-12-16.txt, partial; kb/afflictions/database.md): the diagnose, afflicted and cured lines, cure by time (30 s default), up to ten stacks, less critical chance, no curative, random and passive cures mitigate it. ataxia/022_Hidden_Afflictions.lua:187 reads the diagnose text; no trigger in src_new reads the afflicted or cured line, and no code decides on exhaustion |
| classleads 179 #13 | (Affixes) New affixes added: | no-code | a heading of the list; the lines under it carry the verdicts |
| classleads 179 #14 | (Affixes) Volcanic (50+) | check-live | mnemosyne/017_Affix_Registry.lua:137-138 holds the name with floor 50 and effect unknown; no response. Capture the WADE STATUS sentence and a proc line (live check 766) |
| classleads 179 #15 | (Affixes) Feeble Spirit (50+) | check-live | mnemosyne/017_Affix_Registry.lua:137-138 holds the name with floor 50 and effect unknown; no response. Capture the WADE STATUS sentence and a proc line (live check 766) |
| classleads 179 #16 | (Affixes) Suppression (80+) | check-live | mnemosyne/017_Affix_Registry.lua:139 holds the name with floor 80 and effect unknown; no response (live check 766) |
| classleads 179 #17 | (Affixes) Removed affixes: | no-code | a heading of the list; the lines under it carry the verdicts |
| classleads 179 #18 | (Affixes) Splinterbark | code-right | mnemosyne/017_Affix_Registry.lua:84,102 mark Splinterbark removed; trigger 017 and onSplinterbarkSeen stay, idle, for old logs |
| classleads 179 #19 | (Affixes) The health pools for all denizens summoned through affixes has been reduced. | no-code | health pools of affix summons: no number is coded. For our play: the Dreambound and Dreamcursed nightmare is weaker |
| classleads 179 #20 | (Affixes) The 'Venomous' affix no longer reduces poison resistance, but widens the pool of afflictions that lo... | code-right | mnemosyne/017_Affix_Registry.lua:90 no longer says that Venomous lowers poison resistance |
| classleads 179 #21 | (Affixes) The 'Venomous' affix is now mutually exclusive with 'Meldscorned', 'Mindworm', and 'Khentimen's Enmi | no-code | mutual exclusion of affixes: nothing of ours predicts which affixes come together |
| classleads 179 #22 | (Affixes) The 'Bravado' affix now only appears in ripples 65+. | code-right | mnemosyne/017_Affix_Registry.lua:110 Bravado since = 65; its handling keys on the game's line, not on the ripple |
| classleads 179 #23 | (Affixes) The 'Crushing' affix now has an internal cooldown of 4 seconds before it can deliver fractures again | code-right | mnemosyne/017_Affix_Registry.lua:63 says the fractures are 4 s apart; no timer of ours uses it |
| classleads 179 #24 | (Affixes) The 'Ricketts' affix now only breaks 1 limb at a time, rather than 2. | code-right | mnemosyne/017_Affix_Registry.lua:80,132 one limb a proc; the both-arms handler stays, since two procs can still break both |
| classleads 179 #25 | (Affixes) The 'Prey on the Weak' affix now appears in ripples 80+. | code-right | mnemosyne/017_Affix_Registry.lua:142 Prey on the Weak since = 80 (a registry row; no response) |
| classleads 179 #26 | (Affixes) The 'Prey on the Weak' affix now only permits mobs to critically strike for up to double damage, and... | code-right | mnemosyne/017_Affix_Registry.lua:92,142 crits up to double damage, resistance -25%, no permanent sensitivity; the game's line is not captured (live check 766) |
| classleads 179 #27 | (Affixes) The 'Sorcerous' affix now can appear at ripples 90+ instead of 100+ | no-code | no code of ours holds a floor for Sorcerous (grep Sorcer in 017_Affix_Registry.lua: no match); the table in .claude/projects/mnemosyne/03-parsing-triggers.md:427 says 90+ |
| classleads 179 #28 | (Boons) New boons added: | no-code | a heading of the list; the lines under it carry the verdicts |
| classleads 179 #29 | (Boons) Inhibitor | code-right | Inhibitor has its seed row since v4.7.829 (mnemosyne/010_Boon_Seed.lua): uncommon, five echoes, a 5% chance on our attacks to stop a denizen's healing. kb/raw/live/2026-12-23_inhibitor.txt |
| classleads 179 #30 | (Boons) Health Reserves | code-right | Health Reserves has its seed row since v4.7.846 (mnemosyne/010_Boon_Seed.lua): 10% maximum health, rare, 10 echoes, contemplated 2026-12-19; what we really got is 5.4% (014 MAX_HEALTH) |
| classleads 179 #31 | (Boons) Mana Reserves | code-right | Mana Reserves has its seed row since v4.7.846 (mnemosyne/010_Boon_Seed.lua): 10% maximum mana, rare, 10 echoes, contemplated 2026-12-19 |
| classleads 179 #32 | (Boons) Legacy of Estach | code-right | Legacy of Estach has its seed row since v4.7.846 (mnemosyne/010_Boon_Seed.lua): 20% maximum health, legendary, contemplated 2026-12-22; what we really got is 14.5% (014 MAX_HEALTH) |
| classleads 179 #33 | (Boons) Removed boons: | no-code | a heading of the list; the lines under it carry the verdicts |
| classleads 179 #34 | (Boons) Phaestean Fortitude (for now...) | code-right | mnemosyne/010_Boon_Seed.lua:466 lists it as removed, and 014_Boon_Advisor.lua:1196-1199 flags it |
| classleads 179 #35 | (Boons) Pain Procrastinator (at least in this form...) | code-right | mnemosyne/010_Boon_Seed.lua:466 lists it as removed, and 014_Boon_Advisor.lua:1196-1199 flags it |
| classleads 179 #36 | (Boons) The various damage type mastery boons now give 15% resistance to their type instead of 10%. | code-right | all eight damage type mastery rows of mnemosyne/010_Boon_Seed.lua say 15% resistance; Physical, Cold, Electric and Psychic Mastery have their text since v4.7.847, from our library |
| classleads 179 #37 | (Boons) The 'Hawk Eyes' boon is now Rare rather than Uncommon, and only stacks up to 3 times. | code-right | mnemosyne/010_Boon_Seed.lua:171 Hawk Eyes rare, maxEchoes = 3 (the game's own number, 2026-12-20 08:03:59) |
| classleads 179 #38 | (Boons) The 'Lady Luck's Legacy' boon is now Legendary rather than Rare and grants 3% critical strike chance. ... | code-right | mnemosyne/010_Boon_Seed.lua:199 Lady Luck's Legacy legendary, 3%, maxEchoes = 0 |
| classleads 179 #39 | (Boons) The Ogre-themed Combo boon now gives 66% bonus critical strike damage instead of 100%. | code-right | mnemosyne/010_Boon_Seed.lua:781 66%. The tracker's paste of the same day reads 100% (kb/CONFLICTS.md row 118) |
| classleads 179 #40 | (Boons) The 'Singled Minded Focus' boon is now Rare rather than Uncommon now gives 4% critical strike chance r... | code-right | mnemosyne/010_Boon_Seed.lua:304 Single Minded Focus rare, 4% |
| classleads 179 #41 | (Boons) The Alchemist Boon 'Extispicy' no longer echoes. | check-live | no seed row is named Extispicy (mnemosyne/010_Boon_Seed.lua:273 is Rat Catcher, which names the Alchemist's defence); read the boon's text when offered (live check 765) |
| classleads 179 #42 | (Boons) The Druid Combo boon now gives 10% critical strike damage rather than 25%. It still gives its other be | code-wrong | mnemosyne/010_Boon_Seed.lua:970 (Spirit of the Forest, class druid) said 25% bonus critical strike damage; the post says 10%. Fixed in v4.7.800: the seed says 10%. The tracker's paste of the same day still reads 25% (kb/CONFLICTS.md row 118) |
| classleads 179 #43 | (Boons) The Sentinel Combo boon now gives 1% critical strike chance rather than 2%. It still gives its other b | check-live | the name of the Sentinel combo boon is not known to us (the tracker's paste lists Sentinel as Unknown), so no seed row of ours can be matched to it (live check 765) |
| classleads 179 #44 | (Boons) The Scarlatti 'Legacy' boon is now Legendary rather than Rare. Its base chance has been raised to 10%.... | code-right | mnemosyne/010_Boon_Seed.lua:202 Legacy legendary, 10%, echo 15%, maxEchoes = 3 |
| classleads 179 #45 | (Boons) The 'Fae-lapse' boon is now Legendary rather than Rare. Its base chance has been raised to 10%. Each e... | code-right | mnemosyne/010_Boon_Seed.lua:133 Fae-Lapse legendary, 10%, echo 15%, maxEchoes = 3 |
| classleads 179 #46 | (Boons) The 'Siren's Song' boon is now Rare rather than Uncommon. | code-right | mnemosyne/010_Boon_Seed.lua:306 Siren's Song rare |
| classleads 179 #47 | (Boons) The 'Antidexterous' boon is now Rare rather than Uncommon. | code-right | mnemosyne/010_Boon_Seed.lua:52 Antidexterous rare |
| classleads 179 #48 | (Boons) The 'Gravedigger' boon now increases the maximum bonus of a fully-charged death cape to 100% of your h... | code-right | mnemosyne/010_Boon_Seed.lua:165 and 021_Death_Cape.lua:204,538: full cape 100%, and a death keeps the stack with Gravedigger held |
| classleads 179 #49 | (Boons) The 'Death's Demise' boon now gives 33% more health for each echo, but only echoes 3 times rather than | code-right | mnemosyne/010_Boon_Seed.lua:104 +33% an echo, maxEchoes = 3; 014_Boon_Advisor.lua:243 |
| classleads 179 #50 | (Boons) The 'Negotiator' boon no longer grants access to the 'Renegotiate' boon every offering. | code-wrong | the comment of mnemosyne/010_Boon_Seed.lua:239 said the opposite of the post (that Negotiator grants Renegotiate in every offering). Fixed in v4.7.800: the comment is corrected; no logic reads it; kb/mechanics/mnemosyne-boons.md:33 agrees |
| classleads 179 #51 | (Boons) The 'Star of Winter' boon now gives you +3 lives. This can push you beyond the normal life cap. | code-right | mnemosyne/010_Boon_Seed.lua:314 and 014_Boon_Advisor.lua:267: +3 lives past the cap |
| classleads 179 #52 | (Boons) The 'Second Wind' boon no longer can appear if you have 3 or more lives. | no-code | the game's offer rule; our advisor scores only what is offered (mnemosyne/010_Boon_Seed.lua:291 notes it) |
| classleads 179 #53 | (Boons) The 'Inevitable End' boon has been re-enabled. | code-right | mnemosyne/010_Boon_Seed.lua has the row since v4.7.825, the text from our own screen; the advisor calls it a strong pick (mnemosyne/014 STRONG_PICKS) |
| classleads 179 #54 | (Boons) The 'Corrupted Lineage' boon has been re-enabled. | code-right | mnemosyne/010_Boon_Seed.lua:96 has the Corrupted Lineage row |
<!-- news-lines:end -->

## Open

The verdicts "code-wrong" and "check-live" are tracked: the gear parser (another agent), `SEASON_STARTS` and the reset (this page, `docs/plans/mnemosyne-season-3.md`), and the rest as live checks for the PM session.
`tools/news_watch.py` lists any later post that nobody has settled (`kb/README.md`, "Capture tools").
