# Data persistence and the profile backup: the reference that was in CLAUDE.md

> Moved verbatim from `CLAUDE.md` on 2026-11-13 (`docs/adrs/002-knowledge-delivery-tiers.md`). Until then every session loaded this text. It is not yet reconciled with the other documents of this subject: where they disagree, check the code or the game source, then correct the wrong one.

### Data Persistence & Profile Backup

All system state is saved to disk files in `getMudletHomeDir()` via `table.save()`/`table.load()`. Each file has a `.bak`. A third copy goes into the global `_ataxia_backup`, and **it survives a restart only when
the player has ticked that variable in Mudlet's Variables panel** ("The third copy", at the end); without the tick there are two copies.

**Save flow**: Every save rotates a `.bak` (only from a file that loads: see "A FILE THAT EXISTS BUT DOES NOT LOAD"
below), writes to disk, AND copies into `_ataxia_backup` (a file that does not load back leaves its key as it was). `ataxia` is
passed through `sanitizeForSave()` first — it strips **live GUI/runtime objects** (Geyser windows, Mudlet
`db` proxies) so they never hit disk. Detection is `getmetatable`/`rawget` only — **never index
`.hide`/`.show`** (a `db` proxy's `__index` errors "access sheet 'hide'"). This matters because GUI objects
are — as a known TODO — stored under the saved `ataxia` namespace (`ataxia.mnemosyne.map.window`,
`ataxia.data.hunter.window`, vital bars, chat).

**A CLASS OPTION THAT A PLAYER TYPED IS KEPT (v4.7.807).** The options of a class script (`serpent.config`, `magi.offense.config`,
`depthswalker.config` and so on) are not under `ataxia`, and each load of the script sets them again: `srevade off`, `dwscythe 12345`,
`rbhold on` and a dozen more were gone after a restart of Mudlet and after each import, with no word. `misc_scripts/057_Kept_Settings.lua`
keeps them in `ataxia.settings.kept["<path>"]`: the command calls `ataxia_keepSetting(path)`, and `ataxia_applyKept()` puts the values back on
"ataxia system loaded" and on `sysInstallPackage`, and names them in one line ("Kept from before: ..."). Only a value that DIFFERS from the
default is kept, so a better default of a later version reaches everyone who did not choose. A script that keeps its table over
an import (`config = config or {}`) cannot show its default then, so its row names it. The list of the options is `PATHS` in that
script; `tools/check_import.py` proves each row over an import and a restart. Bard's spec, order and song have an older store
(`bard.setting`), `csd off` is in the config of the class detector, and the mutes are `ataxia.settings.muted`. Not kept on purpose: the modes, the debug switches, `sparmates`, `pillage fight off`, and what an old raid
must not leave behind: `tcal` and `pl <name>`.

**Transient state must NOT ride the saved namespace (v4.7.192/193/194).** Because the save is
wholesale and `deepMerge` ends in an unconditional `dst[k] = v`, any flag that is *set true on
use and cleared only by a `tempTimer`* comes back from disk stuck ON -- the timer that would
clear it does not survive a relog or SYSUPDATE. The feature is then permanently disabled,
silently. Four were built this way and are now reload-safe TIMESTAMPS on `ataxiaTemp`: the
emergency wand of reflection (`wandReflectAt`, **1 hour** -- at that length an interrupted
cooldown is the normal case), the Maran barrier (`maranAt`, 65s; since 2026-12-07 also stamped by every
confirmed Maran draw, `basher/010` Confirm), the vulture talon
(`vultureTalonAt`, 300s since 2026-12-07: HELP 19.24.2 says 5 minutes; it was a guess of 180s; the saved
180 moves to 300 at the first read, `ataxia_vultureTalonReady`, because a script's load runs before the
save is merged) and the darkshade auto-prioritise (`darkshadeTimer` /
`darkshadePrioritized`). A missing stamp reads READY, so the failure direction is one early
re-use rather than a lockout. Never serialize a `tempTimer` **id** either -- after a reload it
names whatever timer inherited that integer, and `killTimer` cancels a stranger's. CONFIG
(thresholds, durations, ids) does belong on `ataxia`; only the transient half moves.

**A NAME IN CAPITALS UNDER `ataxia` IS OURS, AND THE SAVE DOES NOT TOUCH IT (v4.7.847).** The settings file also holds a copy of each table and number of
our code that stands on a saved namespace (126 names in the maintainer's file of 2026-12-23: `M.BOON_SEED`, `M.BOON_WEIGHTS`, `S.HIT_RUN_WAIT_MAX`). Until v4.7.847 that
copy won at login: a profile that got the package before its login (an import at the login screen, or a client that stopped before the next save) went back to the
old texts, weights and seconds, and saved them again. Now `oursStays` in `mergeData` (`001_Save_Load_Settings.lua`) keeps what the code has under such a name, and a row that
a release took out stays out. An empty table of the code is the player's place (`M.BOON_CLASS_WEIGHTS`): the save fills it. So: a constant of ours gets a name in
capitals, a setting of the player never does. Test: `test_boon_seed_2026_12_24.lua`, "the settings file and the tables of our code".

**A NAMESPACE UNDER `ataxia` IS PERSISTED WHETHER OR NOT YOU MEANT IT (v4.7.299).**
`ataxia_saveSettings` does `table.save(file, sanitizeForSave(ataxia))` -- WHOLESALE -- and
`sanitizeForSave` strips only FUNCTIONS, METATABLED objects and GUI snapshots. A table of ordinary
scalars goes straight to disk, and `deepMerge` ends in an unconditional `dst[k] = v` for non-tables,
so **the stored value WINS on load**. `ataxia.mnemosyne.run` was built on the belief that it was
"in-memory only" -- its header said so -- and `active`, `ripple`, `publicId`, `lastOffered`, `lives`
and `waveProgress` all came back from the previous session. **The telemetry was the least of it:**
the only thing that clears run state is `_resetRun`, reached through `startRun`/`endRun`, both
BELOW the `_auto()` gate -- so with reporting off (the shipped default) nothing ever cleared it,
while consumers that are NOT gated on reporting read it: `run.boss` makes the Bard pick WAVEDANCE
on an ordinary ripple and the legend deck WITHHOLD Xylthus (a card cannot bind a boss) and the
explorer patrol for a boss that is not there, and `run.ripple` drives the Bard's hawkstep gate and
the swarm's depth-scaled thresholds. `M._clearStaleRun()` fixes it, called from
`ataxia_loadSettings` -- **not** from a second `sysLoadEvent` handler, because ORDERING is the
subtle half: a separate handler's order relative to the loader is undefined, so it could run BEFORE
the merge and be undone by it, whereas inside the loader it is ordered by construction. `active`
and `boss` are cleared there but deliberately NOT folded into `_resetRun` (`startRun` sets `active`
true and then calls `_resetRun`; `boss` is re-learned from each ripple's Objective line), and a
test pins that so a future tidy-up cannot merge them. **Before parking any transient flag under
`ataxia`, decide whether it should be on `ataxiaTemp` instead** -- that is the same v4.7.192-194
rule, and this is the third system caught by it.

**A BIG TABLE UNDER `ataxia` MAKES EVERY SAVE LONG (v4.7.596).** The same wholesale save took `ataxia.mnemosyne.history`,
which has its own file: 6.5 of the 7.4 MB of `ataxia`. One `ataxia_saveSettings` took 1.04 s on the maintainer's data
(outside the game, with Mudlet's own `table.save`), and 0.18 s without that copy. It blocks the client, and it runs with each
settings command, each end of a hunt and each logout. `sanitizeForSave` now leaves the history out (`ownFile`), and
`mergeLoad` drops the copy of an older file. **A store that grows gets its own file, its own `.bak`, and a line beside `ownFile`.**
**And a list that the game prints is ONE save:** each row moves a timer, and the timer saves (`misc_scripts/033`, `031`;
`_historySaveSoon` in mnemosyne/007). One save for each of 75 artefact rows froze Mudlet for minutes.
**And a store that grows WITHOUT END keeps only its open part in the file that is rewritten (v4.7.599).** Its own file was
still the whole history: 7.1 MB, 0.42 s at each boon screen, claim and affix block. The closed climbs now go to
`mnemosyne_archive_s<N>.jsonl`, appended once and never rewritten, and the live file is 186 KB (0.010 s a save). The rows
leave the live file only after the append went through. A backup guard by size then becomes wrong, because the file
shrinks: the guard is now the run number and a count of saves (a lower run, or the same run with fewer saves, is older;
a file from before the count compares the offers of its open climb). The load reads both from the `.bak`, and a file older than its `.bak` (a sync put an older file
back) gives way to the `.bak`, BEFORE anything else moves the run; the file is then written at once, and a closed climb
of the older file that the archive lacks is carried to the archive. And a history that is not
above the archive's highest run goes on above it, so that no run number is used twice
(`.claude/projects/mnemosyne/06-history.md`, "The archive").

**THE FOURTH: THE TRACKER'S OWN HTTP QUEUE (v4.7.336).** `ataxia.mnemosyne._busy` and `_queue` sat
on the same saved namespace, beside the run state v4.7.299 fixed, and nobody looked. One save caught
a POST in flight; the next start restored `_busy = true` with no request on the wire and no watchdog
to clear it, so `_pump` returned early FOREVER and every report after it queued without a sound --
**711 requests, about nine runs**, in the live save, nothing sent, nothing failed, nothing echoed.
Each save wrote the wedge out again, so it survived every restart (and every XML reimport, which
reaches the same loader). Two general rules come out of it: **a busy flag restored without the timer
that clears it is a permanent livelock** -- a flag only a live timer can clear must never be
trusted after a reload -- and **never serialize a timer or event-handler id** (the v4.7.192 rule
again: `_watchdog` came back naming a stranger's timer, and the restored handler ids made the next
reinstall kill the wrong handlers and leave ours registered twice; the same holds for any saved id:
`deepMerge` writes the saved id over the live one, so after the first start the field names an id of an
EARLIER session). v4.7.598 moved `ataxia.bals.handler` and `ataxiaBasher.swarmDevourTimerId` to `ataxiaTemp`;
an old save still holds them, so the load (after the merge) and the scripts' own load CLEAR them and never
kill them. **Since v4.7.831 the loader drops every saved id by its name** (`dropIds`: a number under `_...T`, `_...H`, `_...Timer`, `_...Trig`, `_...Handler`,
at any depth of `ataxia`), because `ataxia.mnemosyne` still brought back `_explRoomH`, `map._roomHandler` and others. `M._resumeQueue` (end of 001 AND
`ataxia_loadSettings` after the merge) clears the flag and REPLAYS the queue in order --
at-least-once, the user's choice over dropping it; the ids moved to `ataxiaTemp.mnemHttp`; `_pump`
refuses a busy flag with no send stamp from this session; and `mnem status` shows the queue, because
the only tell for nine runs was `ripple 0` on an active run.

**A HUNT SAVES WITHOUT THE PLAYER DATABASE, AND ONCE AT ITS END (2026-12-21).** `andb` is more than half of the bytes of a save, and a hunt changes no player record, so the
start and the end of a hunt call `ataxia_saveSettings(false, { keepNdb = true })` (`genrunning/003_Engaged_Disengage.lua`): the file is not opened. A checker's harness on copies of the
live files, outside the game: 0.171 s for a whole save, 0.078 s without the database (UNCHECKED, one harness). The class options (`misc_scripts/057`), LeviBard's and the death cape's own save (`mnemosyne/021`, v4.7.810) pass it too. Every other caller, the logout and the load write all of it. **There is no
"changed" flag on purpose:** the database is written from many places, and one missed mark loses data. The end of a hunt saves 1 s later (`saveAfterHunt`), and a second end in that second
takes the place of the first: a tower death ends the hunt twice, and only after the second has the explorer put the player's `manual`, `areabash` and `autoLearn` back. The price: a
player record changed since the last whole save, or the last second of a hunt, is lost when the client crashes there. **What the player types into the database comes back from no API and no HONOURS**
(notes, `highlight <name> <colour>`, `anhl <city|enemies> <colour>`, `an prio`, `aneh`), so each of those aliases makes a whole save itself; a new alias that writes `ataxiaNDB` does the same. `anhl` alone
(names on or off) and `an remove` do it too since v4.7.802, and the login keeps the choice (`login/001_Login_Function.lua`, the last timer; until then it set it back to on).

**THE PLAYER DATABASE IS SAVED WITHOUT ITS IDS (2026-12-21).** `ataxiaNDB` is written whole too, and it holds one highlight trigger id for each player
(`highlightTriggers`) and two timer ids. The live file held 2,523 trigger ids; nothing cleared them at the load, and the login of the next session killed whatever had those numbers. A saved
`_honoursQueueTimer` was worse in kind: the queue starts its timer only when that field is empty, so it would never run again (read in the code, not seen in a file). `ndbData` (top of
`ataxia_saveSettings`, `001_Save_Load_Settings.lua`) leaves the names in `NDB_SESSION_KEYS` out of the file and drops them from a file or a backup that is read; the live table keeps them,
because a second login of one session must kill its own triggers. The stopwatch `_watcher` is gone: nothing ever read it. **A new id on `ataxiaNDB` goes on `ataxiaTemp`, or into that list:**
check 3 of `tools/check_orphans.py` reads `ataxiaNDB`, bracket indexes and `X = X or createStopWatch()` too.

**THE PROFILE-BACKUP RESTORE IS A MERGE (issue #177; found 2026-09-09, fixed after v4.7.748).** When neither the file
nor its `.bak` loads, the main settings and the basher come from `_ataxia_backup` through the same merge as a file
(`mergeData`: `stripGui`, the cycle-safe `deepMerge`, the live-object guard), on a COPY of the backup (`copyData`). The
Shaman's profile (`shaman.load`, its own file, `_ataxia_backup.shaman`) had the same loop and now calls `ataxia_mergeBackup`. Before, the branch
was `for k, v in pairs(_ataxia_backup.ataxia) do ataxia[k] = v end`: the backup is data only (`sanitizeForSave` drops
functions), so `ataxia.mnemosyne`, `ataxia.armour`, `ataxia.updater`, `ataxia.bars` and `ataxia.defense` had no functions
until a reload. No reload is needed now. Two guards: a saved scalar never takes the place of a live FUNCTION (files too),
and a restore that stops on an error keeps the old backup as `_ataxia_backup.ataxia_unrestored` (the basher: `basher_unrestored`), because
the save at the end of the load writes the backup again from what the session has. **A saved LIST takes the place of the default
list (2026-12-18)**, for a file and for a backup: `replaceList` in `mergeData`. Until then a list merged by index, so the
last entries of a longer default came back at each load (`ataxiaBasher.ldeckRules`; the traits and slots of an armour
profile when its own file `armourconfig` is lost), and a row became a mix of two rules. The rules: an emptied list stays
empty; a saved row of the wrong kind (a number in a list of records, a record in a list of words) is left out, and a list
with no sound row keeps the default; named keys still merge, so a default row taken out of a MAP (`shieldTimers`, the armour
profiles by name) does come back. Two kinds of list still merge by index: the lists of our code
with a lower-case name (`CODE_LISTS`: a row that a release adds must arrive) and a list that holds functions or live objects. A list under a name in
capitals is not merged at all (v4.7.847, above). **A new row in a default list of the player needs a one-shot migration**
(`.claude/AGENTS.md`, "Changing a config DEFAULT needs a one-shot migration"); no release up to v4.7.750 relied on the old
tail merge for one (`controlMobs` has its own flag, `controlMobsSeeded`). The paths, the name database and the
extraction zones are data with no functions: they are still copied whole. Test: `test_settings_damaged_file.lua`, "a
restore from the profile backup keeps the live code" (the real save, armour and history scripts, made-up data).

**Load flow** (`ataxia_loadSettings`, on `sysLoadEvent` **and** `sysInstallPackage`): fault-isolated — the
main-settings load and each sub-load (basher/paths/extraction/NDB/SLC/itemCatalog/ldm) are `pcall`-wrapped
so one corrupt file can't strand the rest; `ataxia.loaded` is set only at the end (an interrupted load
retries); and `deepMerge` is **cycle-safe** (`seen` set) and **GUI-safe** (`stripGui(loaded)` recursively
drops serialized GUI snapshots before merge, and it never merges into a live runtime object). Each file
of `001_Save_Load_Settings.lua` (`ataxia`, `basher`, `basherpaths`, `andb`, `extractLocations`, `slcconfig`)
falls back primary → `.bak` → `_ataxia_backup` when the primary is missing OR does not load.

**A FILE THAT EXISTS BUT DOES NOT LOAD (2026-12-03).** Mudlet's `table.load` (mudlet-lua `Other.lua`) is
`local tables = dofile(sfile); if tables then table.unpickle(tables[1], ...) end`: a cut or garbled file
RAISES, and an empty file loads NOTHING without an error. A client stopped during a save leaves a cut file
(`.claude/AGENTS.md`, "A save in a row trigger"). Until then `findFile` took the primary because it existed,
the session ran on defaults, and the next save copied the bad file over the good `.bak` (and, for an empty
file, the save after that copied the defaults over it): one bad file cost both copies. Now `checkSaveFile`
(top of `001_Save_Load_Settings.lua`) compiles the file with `loadfile`, runs it with no globals, and
wants a table back, and (third pass) that `table.load` would take it: `t[1]` is a table and `table.unpickle(t[1], t, {})` does not raise (an outer `[1]` that is no table, a `{N}` reference to nothing). `loadfile` is the reader of `dofile`, so the check reads as `table.load` does: Lua 5.1
opens the file in TEXT mode, and on Windows a 0x1A byte ends a text-mode read there, while `table.save`'s
`%q` leaves a raw 0x1A in a string. The first version compiled the bytes read `"rb"`, so such a file
passed the check, failed the load, and was again copied over the `.bak` (review of 2026-12-03, second
pass). The save no longer writes such a file (2026-12-04): `saveTable` runs `table.save` and then rewrites
each raw 0x1A as `\026`. `table.save` writes every string with `%q` and every other token in ASCII, so the
byte can only stand inside a string literal, where `\026` is the same byte. Before, a saved 0x1A made the
file "damaged" at every save, so the `.bak` was never brought up to date. Only the six files of
`ataxia_saveSettings` go through it; `ldm.save` and `itemCatalog.save` do not. A file with a long bracket
(`[[` or `[=`) anywhere is not rewritten: an older Mudlet's `table.save` may write strings in long brackets,
where `\026` is four characters. Mudlet 5.1.1 (`mudlet-lua/lua/Other.lua`) writes `%q`. The `"rb"` bytes are kept only for the copies (`.bak`, `.damaged`). The profile backup asks the same
check after each save (`readBack`): an EMPTY file loads with no error and set its key to `{}` before. The loader (`findFile`) takes the `.bak` when the primary fails that check and echoes
the file and the reason; the save (`rotateBackup`) copies a file to `.bak` only when it passes, and keeps a
file that fails as `<name>.damaged`; a later one that differs goes to `<name>.damaged.2`, and the first copy is never overwritten (2026-12-24). `slcconfig` has a `.bak` since
then. Not covered: a load that raises in our own merge code (it still gives defaults).
The check costs one parse of each file per save (about 50 ms for 2.3 MB under Lua 5.1, measured outside
Mudlet). Test: `src_new/tests/test_settings_damaged_file.lua`. The OneDrive conflict copies are a different
case: there the file is MISSING (renamed), and the old fallback already applied. When neither the file nor
its `.bak` gives the main settings, the profile-backup restore (issue #177, above) says which it was:
"Disk save found, but neither it nor its .bak loads" or "Disk save not found".

**Disk Files** (all relative to `getMudletHomeDir()`):

| File | Variable | Data | Save Source |
|------|----------|------|-------------|
| `ataxia` | `ataxia` | Main settings, vitals, curing priorities (not the run history) | `001_Save_Load_Settings.lua` |
| `mnemosyne_history.lua` + `.bak` | `ataxia.mnemosyne.history` | Tower runs: offers, claims, affixes of the open climb (no profile backup) | `mnemosyne/007_History.lua` |
| `mnemosyne_archive_s<N>.jsonl` | none (written, never read by the client) | The closed climbs of season N, appended once each (v4.7.599); read by `tools/wade_db.py` | `mnemosyne/007_History.lua` (`_historyArchive`) |
| `basher` | `ataxiaBasher` | Basher state, targets, shield timers | `001_Save_Load_Settings.lua` |
| `basherpaths` | `ataxiaBasherPaths` | Hunting route paths | `001_Save_Load_Settings.lua` |
| `andb` | `ataxiaNDB` | Player database | `001_Save_Load_Settings.lua` |
| `extractLocations` | `ataxiaExtraction` | Extraction zones | `001_Save_Load_Settings.lua` |
| `slcconfig` | `selfLimbDamage.config` | Self-Limb Tracking config | `001_Save_Load_Settings.lua` |
| `shaman_profile.lua` | `shaman` | Shaman offense config | `shaman_system/002_Save_Load_functions.lua` |
| `legenddeck` | `ldm.deck` | Card charges/timers | `legend_deck/004_Legend_Deck_Save_Load.lua` |
| `legenddeck_config` | `ldm.config/favorites/enabled` | Card config | `legend_deck/004_Legend_Deck_Save_Load.lua` |
| `classDetect_config.lua` | `classDetect.config/curingsetMap` | Class detection settings | `class_detect/001_Class_Detect_Engine.lua` |
| `gearaudit` | `gearAudit.data` | Gear inventory | `gear_system/001_Gear_Audit.lua` |
| `armourconfig` | `ataxia.armour.config` | Armour profiles, paragons, morph state | `gear_system/002_Armour_Paragons.lua` |
| `itemcatalog` | `itemCatalog.items/config` | Cataloged items, user notes, config | `item_catalog/004_Item_Catalog_Save_Load.lua` |
| `ataxia_bars_config.lua` | `ataxia.bars.config` | Vital bar toggles | `build_windows/016_buildVitalBars.lua` |
| `levi_supplies.lua` | `ataxiaSupplies.data.prices` | The cheapest row of the player's own `DIRECTORY <cure>`, per cure (a tun's price is per 200 sips; no profile backup) | `mnemosyne/025_Supplies.lua` |
| `mapper.options.lua` | `mmp.locked/settings` | Mapper options | `mudlet-mapper` (no profile backup) |

**Profile Backup Keys** (in `_ataxia_backup`):
`ataxia`, `basher`, `basherpaths`, `ndb`, `extraction`, `slcconfig`, `shaman`, `legenddeck`, `legenddeck_config`, `classDetect`, `gearaudit`, `armourconfig`, `itemcatalog`, `bars_config`

**Other Storage**: SQLite `exp_db` (hunting stats via Mudlet `db` API), SQLite `mob_damage_db` (per-mob non-crit damage tracking via `db` API; the hits wait in memory and are written every 30 s, so a crash can lose 30 s of them, v4.7.810), `ataxiaNDB/*.json` (temp API downloads).

**Event Hooks**: `sysDisconnectionEvent` → `ataxia_saveSettings()` (once at each disconnect; until 2026-12-21 a one-shot handler, which ran once for each reimport at the first logout and never again: `docs/reviews/rca-logout-save-2026-12-21.md`), `sysLoadEvent` → `ataxia_loadSettings()`, and `sysInstallPackage` → `ataxia_updateApplied()` which calls `ataxia_loadSettings()` when not already loaded (so install/self-update loads settings without needing a reconnect). `ataxia_loadSettings()` is fault-isolated: the main-settings load and each sub-load (basher/paths/extraction/NDB/SLC/itemCatalog/ldm) are `pcall`-wrapped, its `deepMerge` is cycle-safe, and `ataxia.loaded` is set only at the very end.

**The third copy (`_ataxia_backup`) exists only when the player ticks it.** Mudlet writes a Lua variable into the profile save only when it is ticked in the Variables panel (type: table), once
for each profile. No script of ours ticks it or asks whether it is. **The live profile does not have it:** five of its profile saves, from 2026-11-05 to the newest of 2026-12-21, end with an
empty `<VariablePackage>` (OURS, read on 2026-12-21; the log review of that day read all 390 and found the same), so there the branches "restored from profile backup" can never run after a
restart, and each save builds a copy that is thrown away at the exit (about 0.05 s of 0.17 s in a harness outside the game, UNCHECKED). The code stays for the players who did tick it.
Until 2026-12-21 three documents called the step a part of the setup; it is optional.

**Open option, not built (2026-12-21): a copy of the day.** `rotateBackup` could write the same bytes to `<name>.day` when that copy is missing or older than 24 h, and `findFile` could
try it after the `.bak`, with an echo that says how old it is. The gain: a real second generation. Both the file and its `.bak` can hold the same wrong data after two saves in a row, and a
`.day` would hold yesterday's. The cost: about 1.2 MB more in the profile folder, one more write of each file a day, one more place to look, and settings up to a day old can come back.
With it the read-back could go for a profile without the ticked variable: we know no Mudlet function that says whether it is ticked, so a small marker (`_ataxia_backup = { marker = true }`,
looked for at the load before the first save) would have to answer. It needs the maintainer's word.

---
