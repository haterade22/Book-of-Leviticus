# Tabethys (Magi) vs Proficy (Infernal): LOSS, her own Holocaust and two burst rounds

> Source: `kb/raw/logs/2026-12-17_tabethys_magi-vs-infernal_loss_3MTvnMAb.txt` (Tabethys's own log, 3,186 lines, no timestamps; filed 2026-12-17). Confidence: LOG for what the lines show. Every figure is ANOTHER PLAYER's (Tabethys), SINGLE (one log) and UNCHECKED (counted by me, not re-derived by a second reader). Lengths are lines and prompts; seconds UNVERIFIED.
> Her client lines: `You: Magma -> Proficy`, `Earth: Brokenrightleg -> Proficy`, the target row `(|||||||||-----) 4327 45%` (his health and share), tags (`[bur 1.00]`, `[diz ... shy ...]`) and the prompt icons (`tor` = torntendons). Tags and the limb bars `(|--) (||-)` are her trackers' estimates.

## 1. Who, where, how long, result

- **Her class: Magi.** "You are a full member in the Magi class." (286); casts Magma, Bombard, Shalestorm, Dehydrate, Firelash, Emanation Fire, HOLOCAUST, a staff SCINTILLA (`kb/classes/magi.md:31`).
- **Proficy: Infernal.** The WHO row "Proficy Ikari, Collector of Tithes  6  On  Infernal" (267, 989), male Xoran (965). SOURCE for the class. His abilities match: Infestation and Tyranny (1110-1115), a hyena and a dingo "Ruffian, an Infernal dingo", a mounted fighter on the dingo (2755), a warhammer "Geryon" and a bastard sword "Caym", "aura of death" ticks.
- **Setting.** An arena duel: she was queued (308 "Proficy [Q], Belaziel [Q], Arcturus [I], Tabethys [Q]."), then "You have been defeated and are thrown out of the Arena." (3164). The room is outdoors (wilds near Lake Narcisse, 941).
- **Length.** Fight from 958 ("Your target is now: Proficy") to 3158: 536 prompts (UNCHECKED), about 2,200 lines.
- **Result.** "You have been slain by Proficy." (3158). Her max health is 6280 (the first prompt). He reads 9527 at 100 percent (row 1936), so his max is about 9,500 (UNCHECKED); his lowest rows are 3272 (3129) and 3318 (3019), both 34 percent.

## 2. His kill route (Proficy), in order

1. **Opening (1104-1119).** "Proficy attaches a flame-shaped sigil to a cube sigil." (1104), the aura of death tick -470 (1106), INFESTATION (maggots, 1110) and TYRANNY with gravehands (1112-1115). The first -470 is the same tick that returns 7 times (1106, 1358, 1787, 1969, 2487, 2764, 3156; the last is -198 because it fell on her last health).
2. **Warhammer legs (1136-1525).** "Proficy comes around with a terrible swing of Geryon ... toward your right leg." (1136), 5 swings (1136, 1261, 1346, 1419, 1525), each a "24.1% damage" to a leg (SINGLE) with a leech line, "-796 (physical blunt)" at 1138, plus the torntendons icon (`tor`, first prompt 1144). Her cure: APPLY HEALTH TO LEGS ("The burning in your lower legs fades away." ~1150), but `tor` is back on the next sword hits.
3. **Switch to the bastard sword Caym (1947-2898).** 6 "terrible blow" lines (1947, 2118, 2463, 2543, 2807, 2898), each "13.1% damage" (his client's figure, ANOTHER PLAYER, SINGLE) and -925 (physical cutting) at 2898 plus asthma ("A tightening sensation grow in your lungs") and clumsiness ("fine-tuned reflexes disappear"). 2898 is the hit that takes her from 2241 to 1316.
4. **The free channel.** The hyena ("lets loose a wooping cackle ..." or "snarls as she hurls herself", 1152, 1297, 1372 ...; -175 to -227 where a number prints, e.g. 3152) and Ruffian's bites (1219 -55, 1329 -46, 1473 -53), maggots (9 lines, 1239 first, with nausea).
5. **Black lightning burst (2963 and 3106).** "Proficy wreathes his hand in black lightning, delivering a savage backhand to your face ..." -1137 (cold), then "Proficy swings his weapon in a wide arc" -960 (physical cutting): one round -2097 (ANOTHER PLAYER, SINGLE, UNCHECKED). First burst: 3154 -> 1057 (2963); second: 2441 -> 344 (3106).
6. **Finish (3152-3158).** Hyena -215 (3152, with "Your treewatch defence is torn to tatters"), aura of death -198 (3156): 413 -> 198 -> 0. Prompt flags at the end: `cekb- [tor]`, blindness and torntendons listed (3157).

## 3. Her offense (Magi), and the holes in it

- **Conditions she built.** Limb breaks on him: right leg (Magma, 1170-1171), left leg (1673), cracked ribs (1769-1770, 2139-2140), "A sharp crack emanates from the left arm and right leg of Proficy as they violently snap." (2408), left arm and left leg (2632), left arm and right leg (3007). His cures: salve, 31 lines "takes some salve" (UNCHECKED), 8 vial drinks, plumbum 6, aurum 8, potash 5, tree once. So no break lasted.
- **Burn and efreeti.** The efreeti set him alight 11 times ("bursts into flame as a fiery efreeti spins into him", 1119 first, 3060 last); the salve answers each: "The fires consuming Proficy diminish somewhat." (31 salve lines).
- **Conflagrate and Destroy were never completed.** CONFLAGRATE needs two or more ablaze stacks (`.claude/classes/magi.md:113`); the log has one failed cast ("attempting to rouse a conflagration ... but to no avail.", 1508) and one success ("command that he burn.", 3079, row 4613 at 48 percent). DESTROY needs conflagrated and the target at 40 percent or less (`magi.md:123`, WIKI). His health rows crossed 40 percent twice: 3798 (2247, 39 percent; he then "jumps off to the southeast", 2253, and was back at 2392 with a row of 7954 at 2436, 83 percent) and 3272 (3129, 34 percent). At 3129 her tags show only `bur 1.00` (one stack), and she cast Firelash. So the kill was not available by condition; UNVERIFIED whether she could have rebuilt two stacks in time.
- **HOLOCAUST (2720-2878).** "You fashion a holocaust globe out of pure elemental fire, and set the magical timer on it for 15 seconds." (2720; her echo `CAST HOLOCAUST 15` at 2719). It burst at 2877: "The holocaust globe ominously stops pulsing ... explodes into a fiery conflagration that consumes all around it." and "-2444 (fire)" on her (4685 -> 2241). He took a smaller share: his rows fall from 7989 (2857, 83 percent) to 6967 (2892, 73 percent), about 1,000 (UNCHECKED) with burn ticks. He stood up at 2879.

## 4. Why she lost

**Decisive: one self-inflicted -2444, and then no room left for his -2097 round.** Health by line (her prompt):

| Line | Event | Health |
|---|---|---|
| 2720 | Holocaust set (15 s) | 5501 |
| 2873 | before the burst | 4685 |
| 2877 | her globe explodes in her own room | 2241 |
| 2898 | his bastard sword -925, asthma, clumsiness | 1316 |
| 2963 | black lightning backhand -1137 and sweep -960 | 3154 -> 1057 |
| 2986 | potash ("health and mana replenished") | 1332 |
| 3079-3106 | conflagrate, health sip to 2441, then black lightning again | 2441 -> 344 |
| 3152-3156 | hyena -215, aura of death -198 | 413 -> 198 -> 0 |

- **What she could have done (hypotheses, ONE log).** (1) Not leave a 15-second room bomb in the room where an enemy on a mount can return within about 15 lines (Ruffian fades 2740, he arrives 2755, the bomb goes off 2877): the globe cost her 2444 and the same burst hurt him about 1,000. (2) Sit above his burst: the black lightning round is -2097 and the free damage (aura -470, hyena -215, dingo -55) comes on top; health sips (7 `SIP HEALTH`) only reached 2441 and 3154. (3) She cast Firelash at 288 health (3127) and at 1267 (3017) instead of escaping or killing: the log shows no flee attempt before death (the only flee line is after it: "WARNING: No exit to flee found", 3186). (4) Her curing worked all fight: aurum, calamine, ferrum, potash and clot came on balance; the cause of death is damage, not a lock.
- **What she did right.** She broke his legs and arms 6 times and had him at 34 percent twice; her cures took asthma, clumsiness, nausea and torntendons off each time; she re-raised rebounding and the elemental bulwark shield (2731, 2747).

## 5. Lessons

**For our offense (Magi).** (1) A timed room bomb is a trade, not an addition: it hit the caster for 2444 (SINGLE). Keep HOLOCAUST out of our fight routes (it is already listed "not fight routes", `.claude/classes/magi.md:291`). (2) Destroy needed conflagrated AND 40 percent or less; the target salves ablaze and fled at 39 percent. Track both conditions on the same read and do not spend the efreeti on a target who salves the stacks every second round (31 salve lines, UNCHECKED); he also leaves when low, as at 2253, and heals away from her.

**For our DEFENCE vs an Infernal.** (1) The Infernal burst is one round of -2097 (cold backhand -1137 plus sweep -960) with -470 (aura), -215 (hyena) and -55 (dingo) on top: keep health above about 2,500 before his balance, not above a "safe" 30 percent (ANOTHER PLAYER, SINGLE; our Algedonic thresholds are percent-based). (2) The warhammer swing aims at one leg and carries torntendons ("tor"); APPLY HEALTH TO LEGS cures it (`kb/afflictions/cure-channels.md:53`) and the next hit puts it back: keep the legs' balance for the sword.

## Open (UNVERIFIED by this log)

- Seconds of every step; Proficy's real max health (one 100 percent row).
- Whether Destroy was blocked by a starburst (no match for "starburst" in the log: search scope, whole file).
- Whether the black lightning round is one ability or two (backhand and sweep share one line group).
