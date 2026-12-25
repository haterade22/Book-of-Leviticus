# Review: LEVI for a player who is not the maintainer (q29), 2026-12-24

Branch `newplayer`. Tier 1 (`tools/review_scope.py`: the basher's shared round). One reviewer for each checklist, one after the other. All numbers: OURS, mock client.

## Findings

| # | Severity | What was wrong | Found by | Why it was missed | What prevents it |
|---|---|---|---|---|---|
| 1 | HIGH | `config pagelength` was taken out for other players, with the comment "triggers 752 and 756 answer each [Type MORE". Their parent 750 is switched off. So WHO B stopped at the first page, the row "Total:" never came, and `locate` waited for ever with no word; a Depthswalker with short pages lost every ability after page 1. In no release: found before the push | state | The author searched for the text "[Type MORE", found two active triggers and did not read `isActive` of the parent. The test called the end of the wait by hand (`whobFinish()`), so it could not see that the end never came | `ataxia_readPages` answers the pages and ends each wait; the test plays the rows, pages included, through the real end trigger; the lesson (8) in `.claude/AGENTS.md`, "The default install is a different program from ours" |
| 2 | MEDIUM | A falcon that did not answer for 30 s stayed out of the rounds for 300 s, also when a recall had brought it back | state | The author listed what starts the wait and not which line of the game ends it | the whistle line ends it (`ataxiaBasher_petWhistled`), with a test |
| 3 | LOW | The second silence of a pet was not said; a shielded Runewarden round counted a question that it never sent; the login could store another class's profile for this class; the class line of Apostate can come before GMCP; DEAF was called unanswered before the answer could come, and tries while paralysed counted; a harbour counted as the city; a class with no branch in the login raised no profile | state, and the author while fixing | small cases of the new code | each has a test that fails without the fix |

## The second round: a second look at fix 1, the other four checklists, a census

Seven agents, one after the other: 45 findings (6 HIGH, all read again and CONFIRMED by a refuter). The four in shipped code are older than this branch.
They were on the list of nobody, because the first two walks followed what the PLAYER does and not what others can cause.

| # | Severity | What was wrong | Found by | Why it was missed | What prevents it |
|---|---|---|---|---|---|
| 4 | HIGH | The skywatch pull (trigger 280) took allies and strangers of another city out of the air | triggers | The author changed the city in this line and did not ask who else the line names | only the target or a listed enemy, never a friend; test with an ally, a stranger, an enemy |
| 5 | HIGH | Anybody's "Locate X" (locate/002, 003, 005) cleared the player's queue, cost a FARSEE and answered by tell | triggers, census | The walks played login, setup and a hunt; no walk had another player in it | `ataxia_ownOnly()`; the question "who can cause the row" in the checklist `triggers.md` |
| 6 | HIGH | Two party lines with the author's insults went out under the name of every player (illusions/008, dw/001) | triggers, census | The list named the relay as "on by default" and nobody read its texts | a plain text for others; the question "whose words" in the checklist `saved-data.md` |
| 7 | HIGH | Trigger 011 deleted every row of an Ashtan citizen's city channel | census | A gag sends nothing, and the walks read only what goes out | the two channels are deleted for Leviticus only; test |
| 8 | HIGH | The city gate of the new test file passed `'Mhaldor'`, `"Mhaldor" == a`, code behind a `--` in a string, and missing folders | tests | The gate was tried on the one form that the author had just removed | both gates are detectors with their own cases, bad and good, and count the files of each folder |
| 9 | HIGH | The item-id gate excused a file for one mention of the guard, and missed an id in two strings | tests | the same | a list with the count of ids for each file; a new id, a stale row and an id before the question fail |

The 39 others (MEDIUM and LOW) are fixed in the branch, with a test where code changed, or stand in the board file of the session under "seen and left": the Apostate profile stored
for the old class, a Magi's transfix at an ally, six mounts of the author on every player's list, an Undead's targets on the city channel, a Maran
card drawn from a deck that nobody has, a way back that Mudlet cuts, trackers that knew one named weapon.

## The third round: the fixes of the second, and a census of what a second player can set off

The same checklists read the fixes, one agent after the other, and one reader asked of each trigger "who can cause this row". 28 findings: 3 reported HIGH, 8 MEDIUM, 17 LOW. A refuter read the eleven severe ones again: ten confirmed, one unproved (the word "savage" in our own CULL row, not captured), and the two gates and one missing test lowered.

| # | Severity | What was wrong | Found by | Why it was missed | What prevents it |
|---|---|---|---|---|---|
| 10 | HIGH | A stranger who snaps their fingers became our target (005_THIEF), in a hunt too. In shipped code | census | Trigger 005 stands under "leviticus" and reads like an alarm. The checks of the second round read what a row SENDS, and this one sends nothing: it changes who the next round is for | in a hunt the target stays; test with the whole package. Released apart (branch `thieffix`) |
| 11 | MEDIUM | Any party member's "Name: transfixed" made a Magi attack the one named, or the Magi | census | the question "is it a friend" was asked of our calls and not of theirs | only the target or a listed enemy, never "you" |
| 12 | MEDIUM, reported LOW | A class line that names no victim, from a hunter beside us, ended our hunt and walked us home | census; raised by the author's probe | The finding said "the class is wrong". Nobody followed the event to `ataxiaBasher_onAttacked` | in a hunt the line only stores the class, unless the name is a foe; the row is played through the real engine and the real basher |
| 13 | MEDIUM | Our own fixes: one lost LDECK LIST ended the Maran card for the session; two wordings of a wield and one of the cull were not read; a Paladin with the slots set was told each minute to set them | state, triggers | The fix was tried on the wording that the author had in mind. `kb/raw/logs` held the other one | three asks 60 s apart; patterns tried on the captured rows; the slots of the spec |
| 14 | MEDIUM | A battlecry of anybody marked our target as prone; a Blademaster's parry reader knew one sword | census | a pattern with one name is silent, and the walk of a Blademaster has no enemy who parries | every blade, and only the target |
| 15 | MEDIUM (reported HIGH; a gate, no fault in the package) | The two gates of findings 8 and 9 passed other spellings again: `:starts("Mhaldor")`, `[[Mhaldor]]`, `"wield " .. 569815`, an id in a constant; no script was read for ids | tests | The repair added the spellings that the finding named, and so it was a longer list of spellings | both gates COUNT now: each file that names the city, and each number of five or more digits, scripts too, stands on a list |

**The last reader found a HIGH in the repair of 12** (in no release). Five findings, and one of the re-check (20), all fixed, each with a test that fails without the fix:

| # | Severity | What was wrong | Why it was missed | What prevents it |
|---|---|---|---|---|
| 16 | HIGH | A Psion who attacks us did not end the hunt any more: the class rows of a Psion never say "you", and the repair of 12 waited for "the attacker's next line that says you" | The author believed that sentence and did not count the rows of each class in the logs | a blow without a class makes a foe for 30 s; the rows of a Psion and of a Shaman are played through the whole package |
| 17 | MEDIUM | The same for a Shaman: the row holds our name and not "you" | the same | a row with our own name counts |
| 18 | MEDIUM | The repair of 14 asked `isTargeted` of an ally, and a shortened target became that ally: the fault that the same branch had taken out of trigger 280 | the lesson stood in a comment of one file, and the next file was written without a look at it | the ally question comes first; test with `t gro` |
| 19 | LOW | An ally's Lust was still rejected while another name waited in the list; a second damaged start wrote over the first kept copy | each was read alone | the question takes the name; the first copy stays |
| 20 | MEDIUM | A Bard whose only row at us is the prosodion (Eoka, 2026-11-03) and a Serpent whose dirk misses were no foes: no pattern read the two rows | the re-check counted 185 pairs of a log and a name in 159 logs (UNCHECKED, one script); in one no alarm came any more, in one it came later | both rows count as a blow, `032_Someone_Hit_Us` |

**How often 10 happens was passed on before it was checked.** The reviewer and the refuter started the next round by hand, and it went at the player. When the game's row is played through the package, `ataxiaBasher_onAttacked` turns the basher off at that
row, so in the usual hunt no round goes out. One goes out with the class detection off, or for the same player again within 30 s. The release session had the HIGH before it had the probe.
12 is the other direction: read alone it was a wrong word in a table, and played through the package it was the end of a hunt.

## Why each checklist missed this

- **state** found the first HIGH, and asked only about state that the change touches. Findings 4 to 7 are old code beside it.
- **commands** reads each send of the change. The texts and the pull were in files that the change did not open (5, 6, 7), or in the same line (4).
- **triggers** has the question "whom does the row name", and it found 4 to 6 as soon as it was asked of ALL triggers. It did not ask who can cause a row: added.
- **saved-data** has "another player" with a list (item id, name, city, artefact, weapon, path, setting). Words and gags were not on it: "whose words" is added.
- **tests-and-tools** rows 2 and 7 to 9 describe findings 8 and 9 exactly. The author had not read that checklist before writing the gates.
