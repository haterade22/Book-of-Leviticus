# The tutorial (`atut`), and what belongs to whom (v4.7.568)

The maintainer, 2026-12-03: "There are quite a few people who also use this system from out github. [...] We should
incorporate a walk through tutorial of all of the main features and key aliases during PvE, PvP and Utility. Pick one
class [...] Spend a lot of time in the PvE autobasher setup and controls and the wading. Then spend a lot of time going
over PvP group combat and single combat for one class that is confirmed flushed out enough to show." And: "players can
opt into the tutorial when they install or on a timer every 20 to 30 days, because we do update quite often."

The class is the **Magi**: its PvE rounds, tower rules, duel routes and group round are the most complete ones, and real
group logs stand behind them (`.claude/classes/magi.md`). Serpent is the other candidate; its keys are the same ones.

## The parts

| Part | What it is |
|---|---|
| `src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/037_Tutorial.lua` | The engine (`ataxiaTutorial`): pages, progress, the offer, the command |
| `039_Tutorial_Start` to `044_Tutorial_Tools` in the same folder | The lessons, as data. One file is one chapter: `setup`, `hunt`, `wade`, `duel`, `group`, `tools` |
| `src_new/aliases/levi_ataxia/for_levi/levi_062424/toggles_settings_etc/022_Tutorial.lua` | The alias: `atut` or `levi tutorial`. `levi setup tutorial` leads there too |
| `tools/tutorial_pages.py` | The gate (`--check`, CI step `tutorial`) and the generator of `docs/tutorial.md` |
| `docs/tutorial.md` | The same lessons as a page for GitHub. **Generated: edit the lesson, then run the tool** |
| `038_Own_Items.lua` in the same folder | "Whose item is this?": see the last section |
| `src_new/tests/test_tutorial.lua`, `test_other_players.lua`, `tools/test_tutorial_pages.py` | The tests |

## Commands

| Command | What it does |
|---|---|
| `atut` | The menu: each chapter with its lessons, read / unread / `!` changed, and where you are |
| `atut start` (`continue`) | The first lesson that is not read |
| `atut next`, `atut back`, `atut again` | Move |
| `atut <chapter> [n]` | One lesson, for example `atut wade 5` |
| `atut sheet [chapter]` | Only the commands |
| `atut later`, `atut never`, `atut remind <20-30\|on\|off>` | The reminder |

**Nothing in the tutorial sends a command to the game.** A click on a command writes it on the command line
(`clearCmdLine`, `appendCmdLine`), and the player presses Enter. `test_tutorial.lua` clicks every link of every lesson and
counts the sends.

## The offer

Three rows, at login or after the settings load, 12 s after the event (the login burst and the version check come first).

- **Once** to a player who was never asked, and once more 30 s after `atinstall` (the install; a player who said "never"
  is not asked).
- Then **every 20 to 30 days** (`s.every`, default 25), and only while a lesson is unread or changed. A player who read
  everything hears nothing until a lesson changes.
- Never while the basher is on, in the tower, or within 60 s of an attack by a player: the timer looks again after 5 minutes.

**"Changed" is a fingerprint** of the commands that a lesson teaches (`ataxiaTutorial.fingerprint`). A corrected sentence
does not make a lesson new. A new, removed or renamed command does. Nobody must remember to raise a number.

**State** is `ataxia.tutorial = { seen = { [lesson id] = fingerprint }, at, offered, every, off }`. It is data only, and it
is not under `ataxia.settings`, because `atinstall` (a step of the tutorial itself) replaces that table.

## How to write a lesson

The form is in `037_Tutorial.lua` above `addChapter`. In the text, `{bash on}` is a command of this package, `{!boon claim}`
is a command of the game, and `{F3}` is a key. A placeholder is `<n>`; it prints as `[n]`, in the game and on the page,
because `cecho` reads `<...>` as a colour. So there is no mark for "can be left out": say it in the text of the row.

The gate fails when a lesson or the setup wizard names a command that no **active** alias takes (an alias with no script and
no command does not count: `ashow prios` was one, deleted in v4.7.806), a word that the dispatcher
of `mnem`, `levi setup`, `slc` and the like does not know, or a key that no active script is on. It fails on a lesson that
is longer than one screen (44 rows) and on an old `docs/tutorial.md`. **It cannot say that a command does what the lesson
says.** So read the code of each command that you teach, with the eyes of a player who is not Leviticus: no wings, no
bracers, no city, no tracker token, an empty target list, no mapper. That reading found every fault in the next section.

**Then let somebody who did not write it check each sentence against the code.** On 2026-12-03 the gate was green and two
fresh readers still found about thirty wrong statements in the 51 lessons: `levidmg` "what each denizen hit you for" (it
is the damage that we deal), a check that is always done, a health call in a form that no trigger reads, "a class without a
route says so" (only `why` does). A [done] mark must be false on a fresh profile, or it says nothing.

A release that adds or renames a command a player types also changes the lesson about it. The `!` in the menu then tells
each player where to look.

## What belongs to the maintainer, and what everybody gets

The package was written on one character. Until v4.7.568 some of that character's things were constants in the code, and for another
player each was a refused command or a walk to a foreign city. `038_Own_Items.lua` now answers each question. The order is
always: what the player has set, then (for Leviticus only) the constant from before, then a word that fits everybody.

| Question | Set with | Nobody set it |
|---|---|---|
| `ataxia_magiHands()`: staff, shield. Also the start of a hunt and the mage tower (trigger 506) | `levi setup weapons set staff\|shield <id>`; `none` leaves that hand alone | the words `staff`, `shield` |
| `ataxia_scythe()`: the Depthswalker's scythe | `dwscythe <id>`, or the weapon slot `scythe` | the word `scythe` |
| `ataxia_bluntWeapons(kind)`: the Dual Blunt Runewarden's round, and what trigger 213 puts back in the hands | the weapon slots `mstar1`, `mstar2`, `flail1`, `flail2` | the words `morningstar`, `flail` |
| `ataxia_goldPack()` | `levi setup basher goldpack <id>` | `pack` |
| `ataxia_goldGrab()`, `ataxia_goldCommand()`: gold outside a round | `aconfig goldgrab <commands>`. The text that every new profile gets there counts as "not set" | `get gold`, then into `ataxia_goldPack()` |
| `ataxia_homeCity()`: the flee from a player, the "citizen here" rule | the game (`gmcp.Char.Status.city`) | none: stay, and say so |
| The skywatch pull (trigger 280): who is taken out of the air. Leviticus: everybody of another city whom the database knows | `t <name>`, the game's enemy list | the target and listed enemies, never a friend (`ataxia_isFriend`) |
| `totemChecker.pattern()`: the runes that `totcheck` sketches | `totcheck runes <slot 1> ... <slot 6>` | it does not start, and says so |
| `ataxiaBasher_holdsMaran()` (`basher/010`): the emergency Maran below 25% health outside the tower | the game (`LDECK LIST`, a line of the card) | the round goes on; the list is asked for, three times at most, then one line says so |
| `ataxia_ownCitizen(name)`: the skywatch pull, the lyre call, INCAPACITATE instead of DISPATCH (Shikudo) | our city, and the city of `name` in the player database | false |
| `ataxia_inHomeCity(area)`: the alert for an enemy of the city (`telepathy/001_Mindnet`) | our city | false |
| `ataxia_myName()`: the name in an illusion or a hallucination | the game | `Someone` |
| `ataxia_dragonHands()`: what a Dragon wields when a hunt starts, all six colours | Leviticus: his dirk and the shield | `wield right shield` |
| `ataxia_loginProfile(name)` (`login/001`): the defence profile at the login. The names in `levilogin` are those of Leviticus's profiles; a class with no branch there asks at the end of the login | a profile with Leviticus's name for the class (`bard`, `serp`, `bm` and so on) if the player has one, else the profile last raised as this class, else the one that was on, unless it is another class's | nothing, and one line that says what to type |
| `ataxia_readPages(name, secs, late)`: the "[Type MORE" rows of an answer to our own question. The page length is the player's | the game (`config pagelength`) | each page gets one `more`; with no last row `late` runs |
| `ataxia_ownOnly(what, instead)`: a command or an answer that is his alone (his items, clans, tutor) | cannot be set | false; a typed command says why |
| `ataxia_wings()`: `sd`, the group danger box | the mapper (`mconfig duanathar on`, `mconfig duanatharan on`) | `sd` says `duanathar`; the box says LEAVE THE ROOM |
| `ataxia_bracers("frost"\|"flame")`: the swarm's icewall | the artefact list (`aconfig artefact scan`) | no wall |

**For Leviticus the two Magi items come before the weapon slots**, because the weapon scan puts the staff with the most damage
in the slot `staff`, and the maintainer's rule is to hold those two always. And for everybody else Leviticus's two ids in
`magi.staff` / `magi.shield` mean "not set": the version before wrote them, and they stay in memory over a SYSUPDATE.

**Without the mapper package** `ataxia_mapperStub()` gives the two things of `mmp` that the basher uses in each step
(`mmp.pause`, `mmp.speedWalkCounter`) and the two that the room window uses at each room change (`mmp.cleanAreaName`,
`mmp.cleanroomname`; v4.7.805), when the settings are loaded and at login. Before, F3 stopped with a Lua error. It
does nothing when a mapper is there (`mmp.startup`).

**Do not write an item ID or a city into a new script. Add a question here.** In a test, every profile is a stranger: a test
file that needs the maintainer's items sets `ataxia_isMaintainer = function() return true end`, and `test_runner.lua` loads
038 again before the next file.

Two things that a player can lack are settings of the swarm (`mnem swarm leap off`, `mnem swarm fly off`), because nothing in
the code can see them: `.claude/projects/mnemosyne/05-commands.md`.

**The Infernal (v4.7.573, v4.7.591).** `ataxia_ownWeapon("longsword")` is the weapon of the alias `gm`: the weapon slot, then Leviticus's, then the
word. The Dual Blunt and two-handed rounds of the Infernal had two more questions of that kind. Nothing called those rounds, so v4.7.591 deleted them
with the old Shikudo scripts. An Infernal with two hammers or a two-handed weapon has no attack of ours.

**The second walk (2026-12-24).** Login, setup, install, the first hunt and each page of `atut` were run with an empty profile in 25 classes and specs
under the mock client. No Lua error in the hunt after both installs, but each login and each hunt still sent things of Leviticus: his defence
profiles, `swarms` for every class, `config pagelength` and `config mapshow`, his dirk after "you need a weapon". Ten triggers
answered a line of the game for him (`ok`, `spin wheel`, 70 lessons from his tutor, his clans), and seventeen typed
commands sent his item ids. `test_new_player_2026_12_24.lua` holds each of them, and two gates in that file fail on a new one: an item id in a
trigger or alias that is not on the list there with its count, and a decision by the name of one city.

**What the walk could not show (the review of the same day).** Rows that other players cause, texts and gags: anybody's "Locate X" was answered with a
FARSEE and a tell; two party lines held the author's insults; the city channel of Ashtan was deleted; the skywatch pull took allies out of the air; an
Undead called each target to the city; a Magi's transfix went at an ally; six mounts of Leviticus stood on every player's list of own
denizens (they leave the save once, `ataxiaBasher.mountNamesOut`); the Dual Blunt and the scythe trackers knew one named weapon. For Leviticus all of
this is as before, except the transfix, which now needs a friend as the caster (as `general/010` did already), and the trackers, which read more names.

**A third reader, the same evening,** went through every trigger that a second player can set off. A snap of the fingers made that player the target; any
party member's "Name: transfixed" made a Magi attack the one named, in a hunt too; an ally's Lust got a REJECT and an ENEMY; a stranger who fought a
denizen in our room ended our hunt ("ATTACKED by ... while bashing"); the parry of a Blademaster's target was read only for one sword, and that of a
Sword and Shield knight's for another. For another player a call or a snap now moves nothing unless the name is the target or a listed enemy.

**What a player has not got is asked for a bounded number of times.** A falcon or hyena that does not answer for 30 s stays out of the rounds for five
minutes (`ataxiaBasher_petAsk`); DEAF or BLIND without the skill goes down to one try in ten minutes after three that nothing held (`deffing/007`); a
player who never dropped a glass lily is not asked again that day (`misc_scripts/024`).

**Known leftovers:** `empower priority set ...` at each login of a Runewarden (the offence is built on that order, and it replaces a player's own);
`avoid physical` and `metabolise` at a login without the skill (refused, no cost seen); the party relay and the limb callouts are
ON by default; the examples in the wizard show real ids of Leviticus.

## Not seen live

No part of this has run in a live game yet: not the click on a command, not the offer at a login, not a hunt on another
character. What is tested is the code under the mock client.
