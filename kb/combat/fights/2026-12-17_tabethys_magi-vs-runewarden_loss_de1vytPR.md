# Tabethys (Magi) vs Antoninus (Runewarden, dual blunt): lost to head ASSAULT, then PULP

> Source: `kb/raw/logs/2026-12-17_tabethys_magi-vs-runewarden_loss_de1vytPR.txt` (3,205 lines; the importer's text of the maintainer's HTML export `dwb_de1vytPR.html`, nothing edited). Grade: ANOTHER PLAYER, from the VICTIM's seat: the logger is Tabethys (a Magi: her `You: Magma -> Antoninus`, `Shalestorm`, `Dehydrate` lines), in a Rampage game ("You are OUT of the rampage game!" 3182; "Antoninus stands triumphant, the winner of the Rampage game" 3204). **Date unknown**: the file has no clock and no Deathsight list; `2026-12-17` is only the paste date. His commands and seconds are not in it; durations below are line distances.
> **Class**: the maintainer's tag is "Dual Wield Blunt". The lines agree: two copies of "Matsuhama's morningstar" (wielded in each hand, 6 + 6 "starts to wield" rows), "whips Matsuhama's morningstar toward your left leg / head" (flail doublewhirl, 22 + 21 + 18 + 4), "falls upon you with both of his weapons whirling, viciously assaulting your head" (1771, 3111; `.claude/classes/runewarden.md:191` DWB fire commands), rune lines ("The runic configuration upon Matsuhama's morningstar ... flashes bright!" 5). **A Runewarden in Dual Blunt (DWB).** The killer's name is not a class; no WHO row.

## 1. How he kills (ANOTHER PLAYER)

1. **Prep the legs, then prone** (the tags of her prompt at the first assault, 1769-1771: `🤕 ll2 rl2 ❄ num num pro 😰`: both legs broken (`ll2 rl2`), prone, frozen, both arms numb, head already damaged). Flail hits are "As Antoninus's blow crunches into you, you perceive that he has dealt 13.5% damage" (right leg 16, left leg 4, head 3, left arm 1 of the readable lines).
2. **ASSAULT the head** ("Antoninus falls upon you with both of his weapons whirling, viciously assaulting your head. -1740 (physical blunt)": **two of them, 1771 and 3111**). Each one ends with "Your skull splits and caves in as your head takes serious damage." and her tag `man` (mangled head, 1774 and 3114) plus prone `pro`.
3. **PULP** is the execute: `kb/raw/abadmin/weaponmastery_pulp_2103.txt`: "suitably vulnerable requires they be prone with either a mangled head -or- five or more skull fractures", 3.10 s of balance. The second assault leaves her mangled and prone (3114, `man ... pro`), she tumbles out ("You tumble out of the room", 3143), he follows ("Antoninus arrives from the southwest", 3173) and the death line "Through the haze of disorientation, the last thing you see is the triumphant form of Antoninus standing above you before everything goes black." (3174-3176) arrives 62 lines after the second assault. The death text is NOT in record 2103; that it is the PULP is INFERRED from the conditions (SINGLE). Her health at the last prompt: 3650 of 6280 (58%), so it is not a damage kill.
4. **The fork in `runewarden.md:138-150` ("Head Pulp" mode) matches this log**: legs first (prone), head break, ASSAULT head, PULP; no assault on the torso in 3,205 lines (the readable damage lines name the head, legs and one arm).
5. **Rune support**: "Cold blue flames wreathe Antoninus's runeblade, emanating an icy chill" 12 times with her `❄` (frozen) tag; "The right side of your body loses all feeling as the weapon of Antoninus discharges energy into you" 18 times with `num` (her arms numb); "Antoninus lashes out at you as you turn to flee. -1114 (unblockable)" 5 times (each time she tumbled).

## 2. What delayed him, and what he did badly (OURS seat evidence)

- **She tried to restore the head twice** (queued at 1762 and 3096; "The salve dissolves and quickly disappears" 10 times, e.g. 1246, 1682, 1797, 3141, so the restoration often did not take). The first assault (1771) is 1,400 lines before the second: **the kill took two assaults and about 1,400 lines because she restored the head between them**. The head salve failed again right after the second assault (3141).
- **Her tumble made him pay**: five flee strikes of -1114 (unblockable) show he does not let a tumble go for free; the tumble itself (3143) left her out of range only for 22 lines (3143 to 3173).
- **His health was never low**: her bar of him reads 52 to 100% (370 to 2437); he cured with tree (7), plumbum (12), aurum (11), potash (12), salve (26+), quartz vial (23).
- **Mistakes and openings**: he assaulted the head only when she was prone with both legs broken (twice in 3,205 lines); between the assaults (1,400 lines) he did not re-prone her, so the one defence that worked was keeping the head restored and standing. He attacked into her rebounding six times ("The attack rebounds back onto Antoninus!").

## 3. Evidence check against our data, with marks

| Habit or lesson | Our data | Verdict |
|---|---|---|
| Head ASSAULT then PULP when prone with a mangled head | Record 2103 (above) and our own DWB code (`runewarden.md:138-150`) already do exactly this; cure rate of the head decides it | **COPY** (we already have it; the log confirms the shape on a second player) |
| He waited for prone and both legs broken, and only then went to the head | Matches `runewarden.md:141-146` (prone first); the record says prone is a condition of pulp | **COPY** (no change) |
| Letting her restore the head between assaults (1,400 lines) | Our `rwpulp` builds skull fractures toward 5 (`runewarden.md:144-146`) so a restored head does not reset them; skull fractures also add about 1.35 s to a sip (`kb/mechanics/foundations.md:90`) | **BEAT**: five skull fractures survive a head restoration, so the second assault was avoidable; use the fracture route first |
| Flee strikes of -1114 unblockable | UNVERIFIED which ability; the same strike hits a tumble | **COPY** if it is a rune or flail follow-up we lack; check AB before copying |
| Nothing was done against a target who stands and cures | `kb/afflictions/locks.md` (truelock) gives the way to stop curing; he did not try (no venoms in 3,205 lines: scope: `Antoninus` lines) | **BEAT**: add the lock piece to the prone window |
| He assaulted into prone only twice per 3,200 lines | A resting target that tumbles and re-stands gives a new window each time | **AVOID** copying the slow cadence |

## 4. Lessons for OUR defence against a Runewarden DWB

1. **Keep the head restored and refuse prone**: the kill needs `prone` AND a mangled head or 5 fractures (record 2103). She was prone from the first leg break (`ll2 rl2 pro`); standing needs both legs (1709, 3069: "Both of your legs must be free and unhindered"), so cure the legs before the head or the head is exposed.
2. **Numb arms (`num num`) and frozen (`❄`) stack with the leg breaks**; the cure queue spent the balance on the head restoration while the flail kept hitting the legs.
3. **Do not tumble and expect to be free**: five -1114 hits came with five tumbles; leaving needs a plan other than the tumble.
4. **Health is no signal** (58% at the death). The warning is `man` (mangled head) in the prompt with `pro`.

## 5. Not covered

His commands and seconds; which rune gives which line (read from effects only: UNVERIFIED); the opening 300 lines of the log; any class doc check of AB MORNINGSTAR numbers; the live game.
