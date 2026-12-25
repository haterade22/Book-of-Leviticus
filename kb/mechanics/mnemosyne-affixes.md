---
topic: mnemosyne-affixes
confidence: mixed (tagged per claim)
sources:
  - kb/raw/live/mnemosyne-tashla-prey_2026-11-10.txt
  - kb/raw/logs/2026-11-20_mnemosyne-nightmare-death.txt
  - kb/raw/live/vampire_death_2026-12-03.txt
  - kb/raw/live/affixes_each_ripple_2026-12-03.txt
  - kb/raw/live/mnemosyne-abbadon-thornwall-gravehands_2026-12-03.txt
  - the user's Mnemosyne history file (run 223 affix list, read live through Mudlet MCP, 2026-11-10)
code:
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/009_Swarm_Tactics.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/basher/001_Bashing_Functions.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/007_History.lua
last_verified: 2026-12-03
---

# Mnemosyne affixes that change a fight

**An affix belongs to ONE ripple, not to the wade** (CONFIRMED, OURS: 34 ripples of two wades, 2026-12-03,
`kb/raw/live/affixes_each_ripple_2026-12-03.txt`). Each ripple draws its own list: one affix at the ripples 5 to 9, two at 10 to 14, three from
15 on, and BASE (Changes 398, 409, 434) one more from 100, from 200 and from 300: four, five and six. In one wade Prey came at 13, 20, 21, 24 and 28, and at none between them. WADE STATUS after `GO!` shows the whole list of the
ripple. At the boon screen before it, the list is empty.

This ripple's affixes are in `ataxiaTemp.mnemAffixes` with telemetry on or off (the affix
registry, `mnemosyne/017_Affix_Registry.lua`, v4.7.511). `M.affixesOver` (004) ends them all when the ripple number changes
(v4.7.597). The history file (`M.history.affixes`) holds every affix that the run has seen, with no ripple number, so no decision reads it. `M.runHasAffix(name)` matches a whole name; `M.hasAffix(name)`
(`007_History.lua`) matches a SUBSTRING. What our code does about each affix is in
`M.AFFIX_REGISTRY`; the game's sentence for each of the 46 affixes we have seen is in
`raw/live/2026-11-23_mnemosyne-affix-library.txt`. This page holds the affixes whose effect on a
fight we have seen in a log.

## Season 3 changes (classleads 179 (2026-12-19), BASE)

The game's post of 2026-12-19 (`kb/raw/announcements/classleads_179_2026-12-19.txt`; numbers are BASE, the game's own; a row with no line of ours stays
SINGLE until a WADE STATUS sentence is filed):

| Affix | Season 3 | Season 2 (what the rows below describe) | In our code |
|---|---|---|---|
| Volcanic | NEW, from ripple 50. Captured (OURS, 2026-12-22, ripples 54 and 63): `All rooms are on fire and falling prone will deal damage to you.` The fire prints Blazing's line and burns every 5 s for about 6% of our live maximum health (72 ticks, a Runewarden). What a fall costs is not measured | -- | since v4.7.846 its tick counts as Blazing's does (`mnemosyne/009` `S._infernoTick`: the way back into a room we fled, a tumble that we take back); `tools/mob_db.py` keeps its ticks apart from Blazing's and from the denizens; nothing acts on a fall |
| Feeble Spirit | NEW, from ripple 50. Captured (OURS, 2026-12-21, ripple 51): `You are permanently diminished and you take 40% more physical damage.` | -- | diminished holds no recovery and no cure (below, "Permanent afflictions"); its blows count in the room's damage (below, "What two affixes do to the estimate") |
| Apathetic | `You are plagued with indifference and your apathy reduces your critical hit damage by 33%.` (OURS, 2026-12-21, ripple 50) | "reduces damage dealt by 20%" | the same, for indifference |
| Suppression | NEW, from ripple 80. Sentence and effect NOT FOUND (searched 2026-12-24: `kb/changes/2026-12-24_old-news-for-the-tower.md`, "Affixes without a sentence") | -- | the same, floor 80 |
| Splinterbark | REMOVED | tree tattoo tainted | trigger 017 and `onSplinterbarkSeen` stay, idle; the registry row says removed |
| Venomous | no longer lowers poison resistance; widens the pool of afflictions that loki procs give; mutually exclusive with Meldscorned, Mindworm and Khentimen's Enmity | poison resistance -25% | brief, `tools/mob_db.py` advice |
| Bravado | ripples 65+ | earlier | registry `since = 65` |
| Crushing | 4 s internal cooldown before it delivers fractures again | none | brief only |
| Ricketts | breaks 1 limb at a time | 2 | brief; trigger 344 stays (successive procs can still break both arms) |
| Prey on the Weak | ripples 80+; mobs crit for up to double damage; our resistance to damage -25%; no permanent sensitivity. Its Season 3 sentence is NOT FOUND, and we never met it | crits and a permanent sensitivity, ripples 100+ (`raw/announcements/old_changes_2026.txt:845`): "Denizens are now able to critically strike you and you suffer permanent sensitivity." (SINGLE, `raw/guides/mnemosyne-boons-catalogue_2026-12-24.txt`) | its -25% counts in the room's damage (below, "What two affixes do to the estimate"). It is NOT `Prey` (trackers) |
| Sorcerous | from ripple 90 | 100 | the table in `.claude/projects/mnemosyne/03-parsing-triggers.md` |
| every affix-summoned denizen | its health pool is reduced (no number) | -- | the registry names the spawns ("A kill can call a spawn", below); their health is not coded |

The rows below are Season 2 captures: keep them as the record of what the lines were.

## Facts

### Each effect that gives an affliction has its own line (2026-12-15)

The maintainer, 2026-12-15, on the denizen database: "You need to also account for the wade ongoing effects because they denizens may just be afflicting us
due to those". So before an affliction is called a denizen's, look for the line of the effect in the same block (the rows between two prompts).

| Effect | Its line | What came with it (OURS: 40 death logs and the first raw wade record, 2026-12-15) |
|---|---|---|
| Meldscorned | `Your own shadow betrays you, leaving your thoughts scattered and wan.` | depression, retribution, shadowmadness (257 gains with the line, 0 in the 102 hits without it); also parasite and hypochondria. With 510 of 612 hits |
| Khentimen's Enmity | `You contract a plague most vile.` | flushings, mycalium, pyramides, sandfever, rebbies. With 321 of 322 hits |
| Alchemical | `Your body convulses as your humours are tempered.` | a tempered humour. With 134 of 138 hits |
| Iceblood | `Frost prickles along your flesh.` | shivering, frozen. With 125 of 126 hits |
| Mindworm | `Your mind aches with a new malady.` | a mental affliction (epilepsy, fear, stupidity, anorexia and more). With 125 of 130 hits |
| Venomous | `Your blood seethes as deadly venom infects your system.` | a venom's affliction (paralysis, darkshade, clumsiness and more). With 219 of 220 hits (Season 2; since Season 3 the pool is wider: classleads 179 (2026-12-19), BASE) |
| Claustrophobic | `The earth heaves, violently launching you skyward where your head collides painfully with the ceiling.` | concussion, and a blow of its own (about 320 blunt). With 24 of 161 hits |
| Agoraphobic | `A bolt of incandescent lightning spears down from above, striking you in the chest.` | epilepsy and paralysis, and about 475 electricity. With 17 of 158 hits |
| Blazing | `The roaring inferno engulfs you as you fight to find a way out.` | burning, and the tick below |
| Ricketts | `Your brittle bones crack as your attack connects.` | a broken limb, from OUR attack (Season 3: one limb a proc, was two: classleads 179 (2026-12-19), BASE) |

- **CONFIRMED** for the lines (each stands in the logs of its ripples only). The counts are made new by `tools/mob_db.py` at each run (`.wades/mobs/effects.md`).
- **Tundral has no line of its own and gives no affliction that we can show**: 483 hits of other denizens under it gave no shivering and no freezing. The one that shivered us under it
  is the wave of a lesser water elemental (29 of 33), so that is probably the wave's own. Its ice is below.
- **Deluge changes the blow itself** (MEASURED; the game says for being under water "-20% cold resistance and +30% fire resistance", BASE, Changes 408, 2026-08-06, half of what it was): a denizen's cold blow is x1.4 with it (99.8% interval 1.17 to 1.67, 13 ripples and denizens,
  9 wades), with the denizen, the level and the wade taken out. Every effect was compared for every type of damage that we had in 5 ripples or more; this is the only one
  that passed. A first count also gave fire x0.7: it was made by ticks of Blazing's inferno that the wade log credits to the only denizen in the room. Without the ripples where
  a hazard deals that type (`HAZARD_TYPE`), fire under Deluge is x0.78 (0.60 to 1.01): no change shown. For most effects and types there is not enough data to say.
- **Code:** `tools/mob_db.py` (`EFFECTS`), and the same table in the package (`ataxiaMobs.effects`, basher/020).

### Prey: "All denizens are trackers and will chase should you flee."
- In the 2026-11-10 death, a tash'la warrior and a tash'la interceptor followed our leap. The leap
  landed at 12:47:15.977 and both arrived by 12:47:16.541, about 0.6 s later.
- So a ground retreat (leap, tumble, walk) gains nothing. It costs a balance, and the escape holds
  the attacks while it runs.
- **Confidence:** CONFIRMED for this one pair of denizens (one log).
- **Boons that cancel it (the maintainer, 2026-12-03: "Prey is canceled out by specific boons like roll hide,
  maklak's promise, etc."):** Roll Hide (only when we TUMBLE out; OPEN for a boss: changes 394, 2026-07-02, say "Boons that lose trackers and similar no longer work on bosses." and name no boon; live check 908), Terror of the Skies (any move, not the boss) and
  Maklak's Promise (only behind our own icewall, not the boss). Seen with the boon and WITHOUT Prey only (OURS, raw record of the wade 2026-12-23_125429, ripples 22 and
  23, UNCHECKED): four leaps over our icewall (14:02:46, 14:02:53, 14:04:12, 14:04:19), one denizen left behind each time (a shadowed wraithlord, a tash'la warrior), and none
  came in the 3.4 to 4.6 s until we went back in. That does not prove the boon: the same two kinds did not follow three other exits of ours without it. When stupidity ate
  the wall's order (14:10:11.744), the denizen in there came 0.28 s after our leap: the boon alone holds nobody.
- **Code (v4.7.486):** `S._preyTracks()` (009:574) matches the affix name WHOLE, for this ripple only (until v4.7.597: for the run),
  and returns false with Roll Hide or Terror of the Skies. `S._retreatBlock` then refuses
  every ground retreat, unless Maklak's Promise can wall the door (`S._escapeWall`, v4.7.581). The recovery hover is not a ground retreat and still flies.

### Roll Hide: who comes after a tumble that shed (counted 2026-12-15)

The boon: "Tumbling out of a room will cause you to lose all pursuing denizens." The game's line at each landing:
`Your inelegant departure sends your pursuers reeling in confusion.`

- **What it costs (OURS, 2026-12-22, a Runewarden with Acrobat):** we are out at once, and then "Balance used: 5.5s." (48 of 49 tumbles). A walk out takes no balance, and they can follow it:
  so walk to pull them, tumble to get away (the maintainer, 2026-12-22; `mnemosyne/009` `S._outTumbles`).
- **It holds.** 149 tumbles with that line in our logs (45 death texts and one wade record); in 73 we stood still for 5 s after it. A
  denizen came in twice.
- 2026-12-03 19:41:43.153, 0.83 s after a tumble west: a dream horror from the SOUTHEAST, a room we had not been in. Not a pursuer.
- 2026-12-15 10:06:31.939, 0.40 s after a tumble south: one lesser water elemental from the southeast and the one we had left, from
  the north, in ONE packet. The shed line was there (31.545). The second one hit us in that packet, on its own beat of 2 s.
- **HYPOTHESIS, not proven:** the boon ends the pursuit, not the roaming. Two denizens from two rooms in one packet, one of which never
  saw us, look like the ripple's own movement step, and the room we left was one step away. The same kind, the same rooms, 70 s
  and 6 min later: the one we left did not come in 16 s and in 13 s. So it is not the water, and not the kind.
- What it means for us: a tumble into the next room is no safe place by itself. Live check 173 collects the next ones.
- **Confidence:** the counts CONFIRMED; the cause UNVERIFIED.

### Sanguine Restoration: "Pools of blood shall heal nearby denizens."
- Room prose with a pool: `An ichorous pool of blood sprawls across the ground.`
- The heal, one line per denizen:
  `A tash'la warrior is shrouded by a crimson nimbus as the bloody pool roils with profane intent.`
- In the log the pool healed both denizens twice, 10 s apart (12:47:18.3 and 12:47:28.2). The log
  does not show how much it healed.
- The pool was already there when we leapt into the room. Its source (an earlier kill, or our own
  bleeding) is not known.
- **Confidence:** CONFIRMED lines (one log); the heal amount and the pool's source are UNKNOWN.
- **Code:** only the Monk battlerage reads this affix (Ripplestrike for Inhibit, basher/001). No code
  records pool rooms yet; the user chose not to build that on 2026-11-10.

### Meldscorned: "Denizens cause additional Shadowmancy afflictions on their attacks."
- Each tash'la warrior hit printed `Your own shadow betrays you, leaving your thoughts scattered and
  wan.`, and the next line gave one more affliction: `You feel your strength being leeched away.`,
  `Everything seems so pointless.` (depression), `A terrible sense of unease comes over you.`
  (hypochondria) or `Your sanity begins to escape you.` (`shm` on the prompt). After three of the
  eight hits the prompt also showed stupidity and paralysis (`stu par`).
- Hypochondria, shadowmadness and depression each make more afflictions. In ripple 52 all three stood for 93 seconds (11:51:21 to 11:52:55, OURS, 2026-12-21). They are cured
  right below paralysis since v4.7.787 (the maintainer).
- Stupidity replaced three of our commands with emotes: `You get down on one knee and serenade the
  world.`, `You pick your nose absently.` and `What do you want to eat?`.
- **Confidence:** CONFIRMED (one log).

### Ricketts: "Attacking a denizen causes some of your limbs to break."
- In the live buffer of 2026-11-23 (OURS, Monk, ripple about 43,
  `raw/live/2026-11-23_ricketts-arm-breaks.txt`) a break prints `Your right arm breaks with a loud
  crack.` In that excerpt both arms broke within 0.2 s, each line after a denizen's bite.
- **OUR attack makes the break. CONFIRMED** (2026-12-15, four death logs): `Your brittle bones crack as your attack connects.` came 80 times, in
  ripples with Ricketts only, and 68 of them in a block where nothing hit us.
- With both arms broken the swing is refused: `You cannot do that because both of your arms must
  be whole and unbound.` Trigger 344 handles it, and a kick-and-uppercut round followed 0.4 s
  later with one arm still broken (`ra1` on the prompt).
- **It eats the mending.** 81 applications of mending in one ripple (45), 517 in the 36 ripples of that wade, against about 11 a ripple without it (OURS, 2026-12-21).
  When the mending ran out in ripple 52, both arms were broken for 164 of 423 seconds. Take 3,500 sips for a wade of 100 ripples
  (`.claude/projects/supplies/README.md`, "The use by depth").
- **Confidence:** CONFIRMED lines. **Code:** trigger 344; since v4.7.787 RESTORE goes when no salve mends the limbs (`024`, "Broken limbs").

### A kill can call a spawn: five affixes, about 4 kills in 10 (2026-12-24)

OURS, the raw wade records of 2026-12-21 to -23, counted by one script (UNCHECKED). A spawn is counted by its own line, which each time came within 4 s of a kill; a "normal kill" is
the kill of any denizen that is not such a spawn:

| Affix | The spawn's room name | Its line begins | After normal kills | After the kill of a spawn |
|---|---|---|---|---|
| Dreambound (Dreamcursed INFERRED) | `a manifested nightmare` | `A twisted nightmare forms in the wake` | 39 of 96 | 0 of 39 |
| Deathmarked (Deathbound INFERRED: its sentence names the same assassins, "one or more") | `an elite Quisalis assassin` | `Out of the shadows steps an elite Quisalis assassin` | 35 of 84 | 0 of 36 |
| Heretical | `a corrupted priest` | `Blinding light flashes across your vision, the sacred flames` | 26 of 56 | 0 of 23 |
| Thunderous (ripples 70+) | `an armoured Stormshaper` | `A flash of lightning blinds you as an armoured Stormshaper` | 5 of 12 | 0 of 4 |

- So a normal kill costs a new enemy about 4 times in 10. The "6 of 6" of 2026-12-11 (below, "The manifested nightmare") was a small sample.
- A spawn's threat to us is about 1.2 to 1.9 times a usual denizen's (`denizen-blows.md`, the column of the blow against a usual one).
- An armoured Stormshaper and an elite Quisalis assassin break a magical shield (4 and 2 raw lines): both are in `SHIELD_BREAKERS` (`basher/001`).
- **Our code (v4.7.846):** every spawn above goes before the normal denizens; of two spawns the most wounded one goes first; a normal denizen at 25% health or less is
  finished first. `.claude/projects/basher/README.md`, "The spawn first".
- Iconoclast (ripple 100, it replaces Heretical: `kb/raw/announcements/old_changes_2026.txt:729`, `:745`) also calls priests. Its sentence is not captured.

### The corrupted priest kills at once while our mana is under half (2026-12-24)

Both deaths of the Serpent wade of 2026-12-24 at ripple 60 (15:22:32 and 15:27:57) came at 88% and 84% health, from one blow:
`A terrible flash and an instant of soul searing agony herald the prayer's end. A corrupted priest's body fractures into blazing radiance streaked with something wrong, and you are wiped from Creation.`

OURS, two raw wade records (Runewarden, ripples 65, 71 and 73; Serpent, ripple 60), 229 blows of his, counted by one reader and recounted blind by a second one:

| Our mana just before his blow | Blows that we lived through | Blows that killed |
|---|---|---|
| 44.4% (6,754 of 15,212) and 48.0% (7,315 of 15,224) | 0 | 2 |
| 51.7% (7,875), the lowest one that we lived through | 1 | 0 |
| 55 to 80% | 20 | 0 |
| 80% and more | 206 | 0 |

- **"Low mana" is very likely, "half" is likely.** Any limit between 48.0 and 51.7% fits. What speaks for half: the Priest's ABSOLVE kills when the victim is "on less than half of his maximum mana" (BASE, `kb/raw/abadmin/spirituality_absolve_1039.txt`), and denizens copy
  player abilities. Two kills, one wade, one class: ripple, class and boons are not separated from it.
- It is not our health (84 and 88%), not prone or bound (neither was on us), not how long he had been there (8.7 s and 174 s).
- **His ordinary blow** takes 2,435 health (median of 211; the largest 3,093), 50 to 100 mana, and gives paralysis or stupidity. A blow comes about every 1.5 to 2 s; the first one within 0.3 s of his line.
- **He came along on 8 of 49 exits,** 0.01 to 5.8 s after our arrival (median 1.7 s), and twice he called us back: `You've been summoned by the power of a corrupted priest.`, with a blow 0.08 and 0.23 s later.
- **OPEN:** whether a magical shield stops the killing blow (no blow of his ever met one; a bloodshield did not lower the ordinary ones). Live check 914.

**What takes our mana** (OURS, six raw records of 2026-12-21 to -24, ripples 45 and deeper, falls of 1% or more, one script, UNCHECKED): the server's CLOT 79%, FOCUS 14%, a salve on burned skin 3%, an undead knight's `Your will to keep fighting drains away` 1% (6% of our mana each time).
CLOT costs 40 to 48 mana each. A FOCUS costs 250 BASE, about 166 to us; with the boon **Savant** ("costs 10% of your maximum mana") about 1,690, and then FOCUS is 33 to 56% of all the mana that we lose.
In both deaths a FOCUS of 1,690 took us from over half to under it. One sip of mana gives back 22% (median), a potash 7 to 8%.

**Our code (v4.7.849, `mnemosyne/032`):** while his affix is on, or he was seen in this ripple, the server spends no mana under 56% (65% with Savant), and our own attacks leave the same (two exceptions: a Magi's staffcast with Pure Mana, 5% each, which the boon screen only warns about, and the small costs of 1% or less, such as a Magi's gust and a Monk's mind crush in the hit of a hit and run); mana is sipped first under 60%; the way back in, the end of a recovery and the next room wait for 60%; near half we step out. `.claude/projects/mnemosyne/07-explorer.md`, "The corrupted priest and our mana".

### Suffering of Abbadon: a kill can spawn a thornwall or gravehands
- Sentence: "Slaying a denizen has a chance to evoke a memory of the Suffering God and spawn either a
  thornwall or gravehands in your location."
  (`raw/live/2026-11-21_wade-status_ricketts-splinterbark-abbadon.txt`)
- **Sources, OURS:** the maintainer's paste and the live buffer of 2026-12-03 (Magi, maximum health
  11,946, 16:23 to 16:27 and 16:46 to 17:19, with this affix on the wade status; excerpts in
  `raw/live/mnemosyne-abbadon-thornwall-gravehands_2026-12-03.txt`), and the paste of 2026-11-25.
  The numbers below are counts of that buffer.
- **The spawn line** comes after the lines of a kill: "Crimson miasma boils out of the recently slain
  and suffered, evoking a memory of Apollyon to torment and impede." 33 times in 77 kills. It does not
  say which of the two came. The link to this affix is CONFIRMED.
- **Thornwall.** Both rooms that it stands between show it: "A large wall of thorns stands here, barring
  passage to the southwest." It does NOT stop a move. "The vicious thorns rake you as you push through
  the thornwall." follows the text of the new room, in 34 crossings:
  - 27 cost health: 585, 620 or 624 (physical cutting), about 5% of the maximum. So did the one of
    2026-11-25: 975 of 20,031. The size follows the maximum health (INFERRED from the two).
  - 7 cost nothing: "Your shield completely absorbs the damage."
  - A second crossing soon after the first one also bleeds (`bld(107)` to `bld(166)` on the prompt),
    and our clotting takes care of it.
  - Our tower code needs no answer to it: one crossing is cheap, and a way around costs more time.
- **Gravehands.** The room: "Hands of rotting flesh and white bone push up from the ground." Trying to
  leave can fail: "The hands of the grave grasp at your ankles and throw you off balance.", "Balance
  used: 1.0s." We stay in the room. No line shows a fall or damage.
  - **By chance.** We left a room with hands 39 times, and 28 tries before that failed: about 4 of 10.
    One room held us four times in a row. The exit is good, so the answer is the same step again.
  - They hold us although we are of Mhaldor. The Necromancer's hands leave "those who serve Evil in the
    city of Mhaldor" alone (`classes/apostate.md`, Gravehands).
  - Not known: whether they stop a tumble or a leap less often than a step.
- **Code:**
  - The explorer waits for 90% HP after a cleared room (`M._spawnHold`, v4.7.511).
  - Since v4.7.593 a move that the hands stopped goes out again at once, on the `free` queue, which
    waits for the second of balance (trigger `mnemosyne/125`, `M.onGraveGrab` in `008_Explorer.lua`,
    `S.onGraveGrab` in `009_Swarm_Tactics.lua`). Before, the explorer waited for its 5 s timeout in 32
    of the 34 grabs, and after two grabs it put a good exit on its list of failed ones. It then
    said "grid swept" with rooms left, or took a longer way. The one time that the moves went out at once (the
    explorer was off), two grabs and the way out took 2.1 s.
  - On 2026-11-25 the maintainer had said to record these lines only. The 34 grabs of 2026-12-03 show
    the cost, and the fix is to our own timeout: no tactic changes.

### Famine: "Taking damage has a chance to make you more hungry, and your healing received from elixirs, moss, and potash is reduced by 20%."
- Source: `raw/live/2026-11-23_mnemosyne-affix-library.txt:20`. The drain, OURS (one ripple,
  `raw/live/2026-12-21_famine_python.txt`): "reasonably full" to "weak from hunger" in 111 s, "utterly satiated" to "not hungry" in 40 s.
  The 40 s check below is OUR choice, not a game fact.
- **Proc line (CORROBORATED, 2026-12-16): `Hunger gnaws at your gut.`** Both logs that hold it were ripples with Famine:
  `raw/live/2026-12-15_tenderised_flesh_salve_death.txt:41` (affix list in line 1) and
  `raw/logs/2026-12-07_soldier-osterrych-death.txt:22` and `:142` (`Famine:` at 1518); the maintainer saw it in a wade on
  2026-12-16. It comes in bursts (6 lines in 15 s). Trigger `mnemosyne/152` (exact whole line) counts it per ripple (`gnaw` on the
  ripple row, 020 `R.onAffixLine`; an affix, so no `BOON_LINES` row) and calls `ataxia_hungerGnaw` (`022`): a throttled STAT
  reads the hunger row first, and at "peckish" or worse a hunger episode eats: under Famine at once, also in a fight (v4.7.783); with Famine's flag set, the upkeep also eats on
  "not hungry" and "reasonably full" (three feeds per 300 s at most). Not a latch of `mnemFamine`.
- **Code:**
  - The latch `mnemFamine` is set by trigger `mnemosyne/097` through `M.onFamineSeen` (`004_Parsers.lua`).
  - Hunger is read from the row `| Hunger : <state>` only (`ataxia_hungerSeen`, trigger 374). SCORE and
    STAT show the same row; we ask with STAT (the maintainer's rule: the package may send STAT, the STAT box
    is not gagged; `raw/players/mnemosyne-scaling-boons-2026-10-16.txt`; a SCORE is about 45 rows). Any
    state below "utterly satiated" feeds (`ataxia_hornSatiate`, `misc_scripts/022_Horn_Of_Plenty.lua`).
  - Feeds on a kill (`ataxia_famineTopUp`, trigger 340, on EVERY kill since v4.7.333; the corpse's 45 s
    and the horn's 20 s cooldown and the verify chain keep a room from feeding at each kill). With
    Obligate Carnivore the feed is a corpse only, never the horn (the maintainer, 2026-12-11, v4.7.661), and since 2026-12-07 also during
    the fight: `ataxia_famineHungerCheck` (`022`) sends `stat` on a "Health lost" line (trigger 351 ->
    `ataxia_hiddenHpTyped`, `basher/018_Hidden_Health.lua`) when Famine is up, we are in the tower,
    `hornAuto` is not false, and both the last reading and the last check are 40 s old
    (`FAMINE_CHECK_EVERY`). The first reading after our ask (within 10 s, `ataxiaTemp.famineAskOpen`) in a
    non-emergency state does not start a feed of its own: the next kill feeds. Any later reading, such as the
    post-feed verify STAT, feeds as before. Emergency states (starving, famished, ravenous) feed at once. With `hornAuto` off,
    `basher/018` says so once per ripple.
  - Sips and potash count 0.8 of their measure (`FAMINE_HEAL`, `basher/018`). The TIME waits for one sip
    (`S.HIT_RUN_SIP_CLOCK` 4.4 s in `S._hitRunReady`, `K.SIP_WINDOW` 4.4 s in the kite's `K.landReady`) are
    stretched 1.25 x by `ataxia_famineHealStretch` (`022`) only when NO sip was seen: the sip clock used
    then is 1.25 x as long; a seen sip still counts as one heal. Health-% gates read real health and are not.

### Permanent afflictions: Tenderised Flesh and Outcast
- "You suffer permanent tenderskin and permanent sensitivity." / "You suffer from permanent
  disloyalty." (`raw/live/2026-11-23_mnemosyne-affix-library.txt`)
- **Code (v4.7.511):** `M.runPermanentAffs` (`004_Parsers.lua`) reads this ripple's affix sentences
  as well as the boons, so `ataxia_permanentAff` names the affix and no cure counts them.
  INFERRED that the game never cures them (the word "permanent"); not tested in a log.

### Whole-ripple afflictions in other words: Apathetic, Rimewrought, Feeble Spirit (2026-12-21)

| Affix | Affliction | Evidence (OURS, the raw wade record of 2026-12-21, outside git) |
|---|---|---|
| Apathetic | indifference: no battlerage attack goes (`You feel so indifferent to the rages of battle that you cannot use that ability.`, 17 times) | came with GO! at 11:40:07.581, left with the last kill at 11:46:19.578 (372 s); 23 DIAGNOSEs name it; 3 TREE and 3 FOCUS did not take it; the server's curing sent no cuprum for it. In ripple 36 of the same wade, with no Apathetic, the server ate cuprum and it was cured (10:38:38.900) |
| Rimewrought | icefisted: no tattoo works | 11:50:11.866 to 11:59:51.542 (580 s) with one gain and one loss; 20 DIAGNOSEs name it. AFFLICTION SHOW: 15 seconds, cure "Time", so no cure exists in any ripple |
| Feeble Spirit | diminished | 11:47:44.065 to 11:49:16.498 (92 s), one gain and one loss |

- **CONFIRMED** for that wade, one ripple of each. Not tried: a cuprum or bellwort eaten by hand under Apathetic or Feeble Spirit.
- In the 35 ripple starts of that record these three were the only affixes that gave an affliction with GO!.
- **Not the same:** hypochondria, shadowmadness and depression (Meldscorned) come from hits and a cure takes them; they stay high in the curing.

### What two affixes do to the estimate of a room's damage: Feeble Spirit and Prey on the Weak (2026-12-24)

The estimate (`ataxiaMobs.expect`, `basher/021`; `S._knownRate` compares it with 14.5% of our health a second, "a deadly room") multiplies a denizen's blow by the factor of each affix that is on.

| Affix | Factor | On | Source |
|---|---|---|---|
| Feeble Spirit | 1.4 | physical cutting and blunt | the game's sentence. OURS: x1.33 (95% 1.26 to 1.41; 308 hits of ripple 40 and deeper, 26 lines of attack each against itself without the affix, 2 wades) |
| Prey on the Weak | 1.25 | every type that a resistance lowers, not unblockable | ASSUMED from "resistance -25%"; we never met it. Its critical hits (up to double) are not in the number |

- **It did not make more rooms deadly** (REFUTED, OURS: 12 raw records of 2026-12-21 to 24, 4,732 visits to a room with denizens): 95 visits were over the line before, 85 after. One came in and 11 went
  out: blows that we measured under Feeble Spirit had made the same denizens look too strong in every ripple without it.
- A number that our own wades prove takes the place of the game's, and a measurement that speaks against the game's number takes it out (`tools/mob_db.py`, `STATED`, `refuted`).

**How many affixes a ripple has** (`M.affixCountAt`, `mnemosyne/017`): 1 from ripple 5, 2 from 10, 3 from 15 (OURS: right in 753 of 753 ripples with a written list, to ripple 76); 4 from 100, 5 from 200 and
6 from 300 (BASE, Changes 398, 409 and 434). With another count WADE STATUS says so once in a ripple.

### Tenderised Flesh: every salve hurts (three deaths of 2026-12-15, ripple 52)

- **The line and its cost** (OURS, CONFIRMED, `raw/live/2026-12-15_tenderised_flesh_salve_death.txt`): each salve that SSC
  applied printed "The pain of your burned skin meeting salve makes your head spin." and then "Health lost: 920
  (unblockable)." That is 5.59% of our 16,467 maximum; after the first death it was 914 of 16,369 and 16,371 (5.58%), so it
  is a share of maximum health. Mana fell by 233 (3.0% of 7,788) with each one, which is what AFFLICTION SHOW says
  tenderskin does. The health loss was not in that text on 2026-10-24 ("applying salves to cause mana damage",
  `raw/live/affliction_show/tenderskin.txt`); the record of 2026-12-16 says it ("applying salves to cause health and mana
  damage, more so for restoration applies", SOURCE, `raw/live/affliction_show/tenderskin@2026-12-16.txt`).
- **Its condition is the salve, not burning.** The line came after mending to the body (burning), mending to the legs (a
  broken leg, 11:56:19.908 and 11:58:48.685, no burning held at the first), caloric for the insulation defence that a frost
  hit stripped (11:56:24.455, 11:58:49.712, 12:09:39.052, 12:09:41.828) and caloric for shivering (11:58:58.533). In the raw
  wade record of the same morning (09:40, no Tenderised Flesh, no tenderskin) mending put out burning 68 times and the line
  never came. Not separable here: tenderskin alone, or tenderskin with the permanent sensitivity (live check 213).
- **What it cost.** 14 salves before the three deaths: 7 for burning, 4 for insulation, 2 for a broken leg, 1 for shivering.
  The first death: 7 salves (5 for burning, the leg, insulation) took 6,440 in 14.4 s (11:56:10.041 to 11:56:24.455), about
  a fifth of all we took; at 692 health the eighth (burning again) took 692: "You have slain yourself." (11:56:25.826). The
  second death took 4 (3,656) in 10 s; the third took 2, both insulation, and the whistle that killed us took exactly the
  3,674 that the second one left.
- **A robed dwarf** ("Clapping her hands together, a robed dwarf sends a swirling tempest of flame to engulf you.") gives
  burning (743 to 967 fire) about every 1.5 s while she fights. Burning was also put out with no salve once: "The raging fire
  about your skin goes out." 4 ms after "You tumble out of the room." (11:58:49.691). Whether the tumble or the water did it
  is not known.
- **What burning costs when it is not cured:** `kb/afflictions/README.md`, section 5 (a tick every 10 s, 28 to 133).
- **What our code does** (`mnemosyne/024_Tender_Salve.lua`): `.claude/projects/curing/README.md`, "Burning under a
  permanent tenderskin".
- **The robed dwarf's other attacks** (OURS, ripple 52, denizen levels +405, speed +10): "A robed dwarf gives a piercing
  whistle and the wind roars in response, buffeting you mercilessly." 3,840 to 4,759 unblockable (two more took our last
  2,339 and 3,674) and prone, about every
  3.6 s from one dwarf; "A robed dwarf clenches her fist before you, wracking your flesh with frost." 3,146 to 4,054 cold,
  strips insulation, then gives shivering; "Jagged stones erupt from the earth, filling the air with deadly shrapnel." about
  700 cutting + 850 blunt and a broken limb; "A massive, translucent hammer rises out of a robed dwarf's tattoo and smashes
  your magical shield." Her health: about 95,000 (our 32,755 took 34%; Death Stare's kill hit for 98,100). Our rate on the
  first one: 32,755 in 5.1 s. Four of them in one room (69024, 11:58:57) took 18,553 in 1.98 s.
- **They move and gather** (OURS): "A robed dwarf saunters in from the south." (12:09:38.083). The three we met one to a room
  at the first death (570069, 570044, 569780) stood together with a fourth in 69024 at the second; 69087 held one, then none
  (11:58:47), then two (12:09:41). A room seen empty in this ripple is no promise.

### Bravado and Blazing: our health hidden in a burning tower (ripple 45, 2026-12-04)

- **The game's sentences** (`raw/live/2026-11-23_mnemosyne-affix-library.txt`:9-10): Blazing, "All
  rooms are on fire."; Bravado, "You are perpetually reckless and unable to benefit from shields,
  prismatic barriers, or blood barriers."
- **Bravado hides our health for the whole ripple** (OURS, CONFIRMED,
  `raw/logs/2026-12-04_bravado-blazing-deaths.txt`). The prompt read `[15159] [100]` from GO
  (09:40:36) to death 1 (09:45:43). There was not one `Health lost:` line, and every decision row
  read `hp=100`. Recklessness hides health this way (`kb/afflictions/README.md`, "Recklessness hides
  our health"). We died three times. Death 1 was the inferno at 09:45:43 ("You have been slain by
  misadventure."). Deaths 2 and 3 were Celepharn, High Priest of Life, at 09:47:36 and 09:49:19.
  Death 3 is in the wade's death file `2026-12-04_094920.txt`, which is not filed here.
- **"Perpetually" means it never ends.** Our parser read only "permanent", so until 2026-12-04 the
  swarm waited for recklessness to clear before it left a recovery. Recklessness counts as
  permanent under Bravado now (`M._permanentAffsFrom`, `004_Parsers.lua`). INFERRED from the word;
  no cure line for it was seen in the ripple.
- **The inferno ticks every 5.0 s in every room** under Blazing: "The roaring inferno engulfs you as
  you fight to find a way out." (69 lines in the raw file).
  - **A tick is about 6.5% of max health** (OURS). We measured 1351 and 1360 at about 21,000 max on
    2026-12-03 (`raw/live/vampire_death_2026-12-03.txt`:25, "Health lost: 1360 (fire).").
    Ripple 44 of 2026-12-04 had 72 ticks for 72,305 at 15,195 max (wade log). That is about 1004
    each, the largest 1426.
- **Potash heals about 7.9% of max** (OURS, prompt differences: 997 at 12,561, 1212 and 1213 at
  15,159; INFERRED).
- **Denizen damage per combat second, ripple 44** (OURS, wade log): (169,944 taken - 72,305
  inferno) / 142.03 s of combat = 687 HP/s, about 4.5% of max per second.
- **What our code does** while health is hidden: `.claude/projects/basher/05-safety-systems.md`,
  "Hidden health".

### Blazing: what the fire does to a flyer

- In the air over a burning room the hit is smoke, not the inferno: "You are engulfed in smoke from the inferno below.",
  725 (asphyxiation) at a maximum of 17,179 (4.2%), 5.0 s after the last inferno tick on the ground (1,064 fire, 6.2%).
  OURS, one reading (`kb/raw/live/2026-12-10_airborne_leap_death.txt:472`). An older reading is about 511 each 5 s
  (2026-07, trigger `mnemosyne/049`). A third: 489 at a maximum of 12,057 (4.1%), 17:37:04.125 and 5.02 s later, against 694 fire (5.8%) on the ground
  (OURS, 2026-12-19, a Bard, ripple 5, `<profile>/wades/deaths/2026-12-19_173754.txt`). In those 7.1 s in the air his health went from 4,099 to 10,480: hamstrung he could
  still fly, and nothing but the smoke hit him.
- What our code does with it (the hover goes, the fly-kite does not start): `.claude/projects/mnemosyne/07-explorer.md`, "The hover under Blazing".

### The tash'la pair, for scale
- Warrior: about 2,400-2,800 per hit (physical blunt); the elbow drop breaks a limb.
- Interceptor: about 1,200-2,400 per hit; the spear-butt hit breaks a leg, the chain throw makes us
  prone, the hair whip deals blunt and cutting together.
- One round from each about every 2.5-2.7 s, about 2,000 HP/s together.
- Our healing in the same window (Death's Demise held, so no death-cape life-steal): elixir sips of
  1,600-3,700 and potash of about 1,040, about 1,030 HP/s. The user gags sip lines, so a sip shows
  only as a health jump on the prompt.
- **Confidence:** CONFIRMED (one log), INFERRED for the sip amounts (prompt differences).

### Necromantic: "denizens may revive as mindless thralls"

- **The line:** `The dead rise once more as mindless thralls!` (trigger `mnemosyne/060`). A thrall is a new denizen in a room we had cleared; its bite
  gives haemophilia (`kb/mechanics/denizen-blows.md`), and its grasp disrupts our moves (`denizen_attacks_misc_lines/025`).
- **INFERENCE, no line of the game says it: a thrall does not count for the wave.** In our finished ripples with the affix the last target before
  the boon screen was never a thrall (OURS, two counts of the decision logs of December: 0 of 52 and 0 of 49), while thralls were 41% of the kills there
  (458 of 1,114; UNCHECKED). If they counted, some ripple should have ended on one.
- **UNKNOWN: whether a thrall follows a step out.** No step out beside a living thrall was found in the raw record of 2026-12-21.
- **How to settle both:** `WADE STATUS` prints `Wave progress: N%` (OURS, 2026-12-21 11:48:42.035, 55%): ask before and after a thrall kill
  (`docs/live-checks.md`, row 804). Nothing in the code uses the inference: a thrall is fought like any denizen.

### Haemophiliac: "Defeating a denizen causes you to bleed significantly"
- The full text (live, 2026-12-21, `kb/raw/live/2026-12-21_haemophiliac_death.txt`): "... (unless you are bleeding for more than 25% of your maximum health
  already) and clotting no longer consumes willpower." **Confidence:** CONFIRMED. The older sentence (`raw/live/2026-11-23_mnemosyne-affix-library.txt`: mana and willpower costs +20%) is out of date.
- One kill adds about 4,100 bleeding: median 4,097 of 49 kills, 1,377 to 8,380, about 15% of our maximum of 27,165 (MEASURED, OURS, the raw record of
  2026-12-21). The line: "Blood runs freely from your pores as your attack connects."
- The bleeding hits us every 5.5 s for its whole sum ("Health lost: N (raw)."), through a shield. In that wade: 53 such hits over 300, 124,545 health in all.
- So the danger is several kills in a row with others alive: three kills in 7.3 s brought 19 to 10,431, and we died. The doctrine (the maintainer): at 2,000 to
  3,000 leave and heal, even from one denizen; no area attacks.
- **Code:** `mnemHaemophiliac`; `S._bleedLeave` (009), `ataxiaBasher_areaHeld` (basher/001), the holds in 008.

### The manifested nightmare (a Mnemosyne denizen)

From the death of 2026-11-20 (`kb/raw/logs/2026-11-20_mnemosyne-nightmare-death.txt`; OURS, our max
health about 15,696, one log, CONFIRMED). It has three attack lines, and each one also gives us
venom afflictions ("Your blood seethes as deadly venom infects your system.", "You are confused as to
the effects of the venom."):

| Line | Damage seen (OURS) |
|---|---|
| "Cold radiance flares from deep within a manifested nightmare ... leaving you chilled to the core." | cold: 2221, 3353, 2925, 2755, 2805 |
| "A dozen mouths tear open across a manifested nightmare shifting form and unleash a maelstrom of shrieking voices that crashes into you." | psychic: 3413, and 1659 (the killing hit) |
| "The nightmare convulses and a forest of grasping hands erupts from its body ..." | physical cutting: 1001 |

- **Its hits pass the tattoo shield.** After the shield rose (13:08:48:227), 3413 psychic, 1001
  cutting, three colds and the 1659 psychic all landed, each with a `Health lost:` line and no
  shield-break line. The game's own "Health lost: 2086 (unblockable)" in the same fight is our
  retching, not the nightmare.
- **Rate:** about 1,390 HP/s in against about 920 HP/s healed (elixir sips of about 3,200 every
  about 4.5 s and potash of about 1,255 every about 6 s, from prompt differences; INFERRED).
- **It brings us back** (CONFIRMED, OURS, read 2026-12-14 from `<profile>/wades/deaths/`): `You've been summoned by the power of a manifested
  nightmare.`, 0.15 to 0.86 s after we left its room; or it drifts in after us (`Pale vapour spills across the ground as a manifested
  nightmare drifts silently into view.`). In the two wades without Roll Hide (2026-12-03_103733, 2026-12-10_133835) each of the 10 ways out
  after the first summon ended with it beside us within a second: 6 summons, 4 drifts. In three wades with Roll Hide (2026-12-11_143519,
  2026-12-14_153804, 2026-12-14_154419): 12 ways out, no summon. Code: `mnemosyne/009` `S.onSummoned`.
- We stopped attacking with the nightmare at 37%. The fight began while we were reckless, so our
  health read full (`kb/afflictions/README.md`, section 5).
- UNCONFIRMED: a bite ran at 13:08:46:778 after the stand announced "attacks held until 70%" at
  13:08:45:710. The cause is not found (CHANGELOG v4.7.506).

**Dreambound makes it; three deaths in ripple 48 (2026-12-11).** Source: the death record of our own client,
`<profile>/wades/deaths/2026-12-11_144044.txt` (Leviticus, Serpent, v4.7.657, maximum health 18,086, affixes
Dreambound, Famine, Haemophiliac; not yet filed in `kb/raw/`). OURS.

- **The spawn line** (CONFIRMED, one record): after a kill, `A twisted nightmare forms in the wake of fresh death,
  nebulous dreamflames giving way to a haunting melody.` In this record: 6 kills of normal denizens (3 spectral
  shipmates, 3 ghostly deckhands) and 6 spawn lines; 3 nightmares slain and no spawn line after them. The session
  that analysed the day counted 6 of 6 normal kills and 0 of 8 nightmare kills. So a nightmare's death makes no
  nightmare (INFERRED from 8 kills). The spawn is `a manifested nightmare` in the room list. Dreambound's sentence
  says "a chance" (`raw/live/2026-11-23_mnemosyne-affix-library.txt:16`); Dreamcursed's "one or more nightmarish
  spirits" (`:17`) is taken to be the same denizen (INFERRED).
- A nightmare also walks in from another room: `Pale vapour spills across the ground as a manifested nightmare drifts
  silently into view.` (CONFIRMED, two lines in the record).
- **The form line comes to the killer, also in another room** (CONFIRMED, one record: `<profile>/wades/deaths/
  2026-12-14_154419.txt`, ripple 40, Dreambound, OURS). At 15:44:03.494 a tumble took us from 70035 to 69942; the look at
  04.074 in 69942 lists no denizen. Our damage over time went on in 70035: `Damage dealt: 558 (psychic).` (04.464), `You
  have slain a muscular angelic razer.` (04.470), then the form line (04.473), all while we stood in 69942. No nightmare blow
  came in 69942 for 7 s. Back in 70035 at 11.291: `The corpse of a muscular angelic razer is crumpled on the ground here,
  mangled almost beyond recognition. A towering angelic razer stands motionlessly here. A manifested nightmare drifts here,
  a mass of tormented faces bound within pale ectoplasm.` (the look there at 15:43:59.051 had "2 muscular angelic razers"
  and no nightmare). The nightmare forms where the dead denizen was, it did not follow us, and it killed us at 18.838
  (`You have been slain by a manifested nightmare.`). So the line says only that a nightmare formed, not where.
- **A kill in another room has no corpse in its slain line** (CONFIRMED, the same record): `You have slain a muscular
  angelic razer.` (15:44:04.470, the razer in 70035, we in 69942); a kill in our room reads `You have slain an haruspex
  of Life, retrieving the corpse.` (`2026-12-10_133835.txt` 13:35:44.645). Trigger 340 (Slain) reads only the second;
  `mnemosyne/144` (Slain Away) reads the first. The short form does not always mean another room (that guess of 2026-12-14 is REFUTED): it comes also
  while we fly over the room and he dies on the ground (CONFIRMED, one record, OURS: 2026-12-22 09:57:56.256 `Flying above In Eastern Ithmia.`, the same
  room number as the ground, 09:57:57.737 `You have slain an elite Quisalis assassin.`). In 30 of 32 short lines (OURS, 13 raw records, 2026-12-21 to -24)
  our target was of the dead one's kind. A swing can go on into the body: `You have slain the corpse of a disfigured ghost.`, 0.09 s after the ghost's own line.
- **The slain line has no id; GMCP gives it** (CONFIRMED, OURS, 2026-12-21 to -24): a kill in our room sends a room `Char.Items.Remove` of
  `{"attrib":"mdt","icon":"deadbody","id":"374491","name":"the corpse of a royal guard of Zanzibaar"}`, the living denizen's own id, 0 to 7 ms before
  the line as a rule (2,766 of 2,767 kills; the longest 224 ms, and once 17 ms after it). In 226 of them the dead one was not our target. An id is used again: 455507 was two denizens in 20 minutes.
- A walk-in after a form line can be the new nightmare following us: `2026-12-10_133835.txt` has the form line at
  13:35:44.646 and `Pale vapour spills ...` at 13:35:55.449 in the funnel room we had leapt to (one record, INFERRED that it
  was the same nightmare).
- **The rates** (the analysing session's figures from the record's prompts, INFERRED): one nightmare cost about
  -100 HP/s net (we won); one nightmare and a kill's bleed (Haemophiliac: about 2,400-2,800 bleeding a normal kill,
  and a bleed tick takes the whole bleed, e.g. `Health lost: 2296 (raw).` at 14:39:02.887) about -450 HP/s; two
  nightmares and the bleed about -1,000 HP/s or worse (dead in about 12 s). Deaths 1 and 3 began with a normal kill
  that made a second nightmare; at 14:34:57 one round (a backstab, then a culling blade) killed both shipmates and two nightmares formed
  (14:34:57.567 and .596).
- **Its hits pass the shield again** (CONFIRMED, second record): the stand shielded at 14:39:06.998 and 14:39:09.271,
  and `Health lost: 2040 (cold).` came at 14:39:09.701 with the shield up; our attacks were held 14:39:02.9-09.7
  while the nightmare sat at 62%.
- **Physical is a small share of its damage** (INFERRED from both records: one physical cutting line of 725-1001
  against cold and psychic hits of 1,674-3,413).
- **Our code (v4.7.677):** trigger `mnemosyne/143` reads the form line and the walk-in line (`mnemosyne/009`
  `S.onSpawnFormed`): a nightmare in the room the hit and run waits to go back into is added to its count; one in the room
  we wait in ends that wait and is fought there. `.claude/projects/mnemosyne/07-explorer.md`, "A nightmare forms, or walks in".
- **Our code (v4.7.662; the other spawns since v4.7.846):** under Dreambound or Dreamcursed the basher attacks a manifested nightmare before any normal
  denizen (but one at 25% health or less), explorer on or off (`mnemosyne/017` `M.spawnHere`, `genrunning/002` `search_targets`); a room with a
  manifested nightmare is a shield-pass room from the start: no last stand, no `touch shield` (`basher/001`
  `SHIELD_PASSERS`, `ataxiaBasher_shieldPassHere`). Docs: `.claude/projects/basher/README.md`, "The spawn first";
  `.claude/projects/basher/05-safety-systems.md`, "Known by name".

### The nascent vampire and the vampire guard of Cor Triphyn (Mnemosyne denizens, seen at ripple 41)

From three deaths in one wade, 2026-12-03 (OURS, Magi, max health about 21,000, affix Blazing; excerpt:
`kb/raw/live/vampire_death_2026-12-03.txt`; CONFIRMED for the lines and the numbers):

| Line (its start) | Damage seen (OURS) |
|---|---|
| "Scythe and dagger coalesce in a nascent vampire's hands as he hurls himself forward ..." | psychic: 1673 to 4671 (17 hits) |
| "Shadow and blood entwine about the hand of a nascent vampire ..." | psychic: 1725 to 2285 (15 hits) |
| "Doubling over with frame-wracking spasms, the light of reason abruptly vanishes from a nascent vampire's eyes." | physical blunt: 663 to 784 (7), then an unblockable part of about 1,100 to 1,250 |
| "Grabbing your wrist with unnatural speed, a vampire guard of Cor Triphyn yanks you close ..." | physical cutting: 665 to 881 (16), then an unblockable part of about 1,200 to 1,500 |
| "Freeing two rusty hatchets from their loops, a vampire guard of Cor Triphyn ..." | physical cutting: 1392 to 1748 (5) |
| "A vampire guard of Cor Triphyn rushes you with a weathered and dirty dagger in hand ..." | physical cutting: 672 to 812 (5) |

- Each vampire hit also gives venoms: paralysis, recklessness and afflictions that we do not see. Two vampires took about 37,000
  from us in 6 s, and we had no free moment to leave or to attack.
- **The vampire follows.** "Grinning maliciously as his reddening eyes fall on you, a nascent vampire drags himself from the south.": 1.0 s after our
  jump landed. A step out gains nothing.
- Health about 65,000 (INFERRED: one staff hit of 6,580 took it from 100% to 90%).

### Tundral: "All locations shall labour beneath undying frost."

- **Every room of the ripple is icy, the entry pool excepted.** OURS, the texts of four deaths in three Tundral ripples
  (2026-12-07_132043, 2026-12-14_102918, _153804 and _154419, in `<profile>/wades/deaths/`): 207 of 207 looks and glances
  at a room say "The ground is slick with ice."; the only rooms without it are the entry pool ("Crystalline waters eddy
  in soft ripples ...") and "Wading the Mnemosyne" after a death. No text of another ripple has that sentence (41 death
  texts). **CONFIRMED.**
- The affix is known before the first room: the WADE STATUS block comes about 0.6 s before the first step of the ripple
  (10:24:28.097 against 10:24:28.699; the same gap in each text that holds the start of a ripple).
- What each move does on this ice (the same four texts, OURS):

| Move | Landed | Slipped | Cost of a slip |
|---|---|---|---|
| tumble | 51 of 51 | 0 | none. It lands after about 4 s (8 of them, 2026-12-14_102918); with the boon Acrobat at once (43), for 7.8 s of balance on that day; on 2026-12-21 5.3 s (1), 5.5 s (15) and 6.6 s (2) with Acrobat, and 3.5 s without it (1; median of 29 without it 5.5 s, 3.5 to 6.3 s) (all OURS) |
| leap | 10 | 51 | "Balance used: 0.8s." or 0.9s, and we stay |
| walk (the sweep, from cleared rooms only) | 47 | 129 | no balance: the next try is about 0.14 s later |

- So a walk gets out in about four tries, under a second as a rule (most tries seen for one door: 9), and a leap needs
  about six tries of 0.9 s. **UNCONFIRMED in a fight:** every one of those walks left a cleared room. Our escapes tumble.
- Our code: `S._icyHere` (009) reads the affix; no icewall goes up and each tactical move tumbles, through a wall of ours too.

### Boon: Convocation (the brazier tattoo summons a denizen)

Boon text: "You may now use brazier tattoos on non-boss denizens, but your brazier tattoo incurs a
1 minutes cooldown." Raw lines: `kb/raw/live/2026-11-20_convocation_brazier.txt` (OURS, user paste
2026-11-20, CONFIRMED, one capture):

```
You wave your hand over the brazier tattoo and summon an elderly constable to you.
The colour is leeched from your brazier tattoo as it is greatly taxed.
```

- Command: `touch brazier <keyword>` with a keyword of the denizen; the denizen is pulled to us.
- Cooldown: 60 s (the boon text; not yet timed in a log). Our code starts it on the second line
  (`M.onBrazierTaxed`, 004_Parsers.lua).
- Refusal when the keyword matches a denizen already in our room (OURS, 2026-11-20, one capture,
  `kb/raw/live/2026-11-20_convocation_brazier_already_here.txt`): `That person is already here.`
  The command was `touch brazier halfling`, and the room held only "Ironbeard, the Magnanimous". So a
  denizen keyword can be a word that is NOT in its name (probably its race). UNCONFIRMED that
  Ironbeard was the match. Our pick never sends with a denizen in the room, so it does not expect
  this line; the one-try-per-room gate covers it if the room list is stale.
- Refusal for a keyword the game does not know (OURS, 2026-11-21, one capture,
  `kb/raw/live/2026-11-21_convocation_brazier_unknown_keyword.txt`): `I do not recognise anything
  called that here.` It costs equilibrium: `Equilibrium used: 0.85s.` (OURS; with the Aldar Diadem
  x0.85 that is a 1.00 s BASE, by calculation, not from AB). No taxed line follows, so no cooldown.
  The keyword was `life`, from "an acolyte of Life" and "an haruspex of Life": the last word of a
  name is not always a keyword. Since v4.7.508 our rule takes the head noun (the name cut at its
  first comma and first " of "), and a refused keyword is dropped for the ripple.
- UNCONFIRMED: that the head noun is a keyword for every denizen (seen to work for six names).
- A boss cannot be summoned, even from our own room (OURS, 2026-11-21, Dr. Kortoxian, three tries,
  `kb/raw/live/2026-11-21_convocation_brazier_boss.txt`). The game answers with its ordinary "not
  found" refusal, a different wording each time: `You cannot see that being here.`, `I do not
  recognise anything called that here.`, `You detect nothing here by that name.` Each cost
  `Equilibrium used: 0.85s.` (OURS). These are among the five lines of our shared trigger
  `denizen_attacks_misc_lines/003_Target_Not_Here`, so the v4.7.508 refusal handler sees each of
  them. Since v4.7.509 our keyword rule never learns the ripple boss's name (`M.run.boss`).
- Ready line (OURS, 2026-11-21, five captures, `kb/raw/live/2026-11-21_convocation_brazier_ready.txt`):
  `Power returns to your brazier tattoo in a muted flash.` The cooldown measured 59 to 61 s from the
  taxed line each time (the error is the prompt-timestamp bracket, under 1.2 s), so the boon's
  "1 minutes" holds for us. Our trigger 113 ends the cooldown on this line (v4.7.510). The bracket
  ends of the five give 58.6 to 60.9 s, so our backstop when the line is missed is 62 s, not 60
  (review 2026-12-04: a 60 s count could end before the tattoo was ready).
- The head-noun keyword worked for five more names in the same captures: `archer` (an Arcadian
  archer), `sentry`, `minstrel` (a fairy Minstrel of Sidhe), `knight`, `lady`.
- UNCONFIRMED (no capture): the refusal while on cooldown.
- Our use (since 2026-12-04): sent in an empty room with the explorer on, or with the explorer off and
  the basher on, by the explorer's tick or the basher's room-clear point (the next prompt in an empty
  room); the ready line only ends the cooldown and the room's one try (`M.tryBrazier` and
  `M._brazierPick`, 008_Explorer.lua). One try per room: the taxed line, the ready line, the refusal
  ("I do not recognise anything called that here.", which drops the keyword) and, with the explorer off,
  a new fight end it. With the explorer off, only in a room that cleared around us (denizens seen there
  since we arrived, none now); under the Dementia boon the room key does not change with the explorer off,
  so every room-info message (a look too) ends that until the next fight. Never while we heal,
  kite, escape, retreat or hold a last stand, while a command of ours waits in the queue, while the
  class cure is wanted, within 3 s of a touch with no answer yet, or at a health where the hit and run
  or the Magi kite would not go back in; and, with the explorer off too, never while one of the
  explorer's holds before the next fight applies (the Hot Springs heal, Haemophiliac, Last Word, the
  spawn-on-kill affixes, Death's Demise).
  Never a kind that hit us hard or killed us in this ripple (2026-12-14, two deaths of 2026-12-09).
  See `.claude/projects/mnemosyne/07-explorer.md`, "The Convocation brazier step".

## What the death taught

The swarm's one retreat went into a Prey pursuit and a blood pool. After it, every exit was
refused, and `ataxiaBasher_canShield()` (`can(x)/002`:18) is false while any target-list denizen
is in the room and `noShieldBreak` does not name it, which in the tower is every fight. From 28%
to 15% health the only action left was another attack. **The last stand (v4.7.486,
basher/001:658-817)** shields in that case and holds the attacks until 70% health (85% and cured in a room of shield-safe denizens, v4.7.519) (or until hits pass the shield, v4.7.506, unless the shield blocked another denizen in the room in the last 10 s, v4.7.514). **A shield is per denizen (OURS, the oryx death 2026-11-24, maintainer's quote, not yet filed):** an ochre-necked oryx's charge (physical cutting + unblockable) passed our `touch shield` while a diamond-back rattlesnake in the same room printed "A diamond-back rattlesnake hurls itself against your shield in a futile attempt to harm you." The line shape after `touch shield` is CONFIRMED in `raw/logs/2026-08-19_leviticus_blademaster-vs-sentinel_loss_Sentinel.txt` ("A gossamer butterfly hurls itself against your shield in a futile attempt to harm you."). "Your shield completely absorbs the damage." is a Shield of Absorption line, not this shield (`kb/combat/shikudo.md`). **Some denizens never get through it (OURS, CONFIRMED, `raw/live/mnemosyne-shield-safe-mobs_2026-11-24.txt`):** under Prey, a savage boar (4 lines) and a fearsome lion (3 lines) printed only "hurls itself against your shield in a futile attempt to harm you." for 6 s, with no `Health lost:` line between them; "Your action causes the nearly invisible magical shield around you to fade away." is our own attack dropping it. Since v4.7.519 the basher counts each such line per denizen and keeps it in a saved record, and a room of only such denizens gets the shield instead of a retreat (`.claude/projects/basher/05-safety-systems.md`, "Shield-safe denizens"). See
`.claude/projects/basher/05-safety-systems.md`. **v4.7.490:** the v4.7.486 stand let the next
attack round delete its queued shield (two errant frost elementals, 2026-11-11,
`raw/live/mnemosyne-frost-elemental-laststand_2026-11-11.txt`). A stand now holds every round
from its first `touch shield`, clears the queue first, and gives up after 2 tries. **v4.7.506:** a shield does not stop every denizen (the manifested nightmare, above); two blockable `Health lost` lines while the shield is up end the stand and bar shields in that room. **v4.7.662:** the manifested nightmare is known by name: a room with one bars the stand and the shield from the start.
