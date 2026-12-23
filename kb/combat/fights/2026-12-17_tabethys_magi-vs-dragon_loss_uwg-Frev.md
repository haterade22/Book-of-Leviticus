# Tabethys (Magi) vs Antoninus (Dragon skills): LOSS, two own Holocausts and a DEVOUR

> Source: `kb/raw/logs/2026-12-17_tabethys_magi-vs-dragon_loss_uwg-Frev.txt` (Tabethys's own log, 2,177 lines, no clock; filed 2026-12-17). Confidence: LOG for what the lines show. Every figure is ANOTHER PLAYER's (Tabethys), SINGLE (one log) and UNCHECKED (counted by me). Seconds UNVERIFIED.
> Her client lines: `You: Magma -> Antoninus`, the target row `(|||---) 9608 94%`, prompt `5600h, 7629m xkdb- [tags]` (tags `ll2 rl2 ra2 t1` are her limb-damage tracker; `pro` = prone). A "Rampage game" in the Matsuhama Arena (2175), other fighters in the room.

## 1. Who, how long, result

- **Her class: Magi** (Magma, Bombard, Shalestorm, Dehydrate, Emanation, Scintilla, Holocaust).
- **Antoninus: Dragon skills (SOURCE for the abilities).** "Antoninus: Rend -> You" 19 times (591 to 2057), each followed by a breath that "knocked over" (593 and 18 more), and the DEVOUR lines (2143-2151). The room text names "The Golden Dragon Antoninus' imposing form" (53). **CONFLICT on his class:** WHO rows of other Tabethys logs list "Sir Antoninus Nithilar ... Jester" (`kb/raw/logs/2026-12-17_tabethys_magi-vs-infernal_loss_3MTvnMAb.txt:270`) and "... Runewarden" (`..._win_tabethys_magi_W_vs_ulvin_FgrEkMN2.txt:34181`). In this fight his lines are Dragon (same name, class or character UNVERIFIED).
- **Length.** Target 542, slain 2154: 415 prompts (UNCHECKED), about 1,600 lines.
- **Result.** "You have been slain by Antoninus." (2154). Her max health reads 6280; his max about 10,115 (rows 579, 702).

## 2. His kill route, in order

1. **REND on a limb + breath, every round.** "he has dealt 30.0% damage to your right leg" (621, 665, ...; the game's line, ANOTHER PLAYER, SINGLE) with -409 or -318 per hit, torso 1106, 1184, 1254, arm 957, head 1867, left leg 1958. The gale knocks her down each time (`pro`), a curare-type paralysis rides some hits (621-626).
2. **Torso and limbs broken (2013-2060).** "swipes at your right arm and torso" (2013), 15.0% to the arm and to the torso (2014, 2019), left leg broken (1958-1960), right leg broken (2058-2060). Her tags at 2065: `ra2 rl2 t1`.
3. **DEVOUR (2133-2154).** 2133 "A deathly calm descends ... eyes gleaming with murderous intent" (also at 215 before the duel, meaning UNVERIFIED), 2143-2144 "manoeuvres his imposing form to encircle your feet ... jaws open wide", 2151 "strikes downward ... ripping your head from the flesh of your shoulders", 2154 slain. 8 lines and 2 prompts from wind-up to death (UNCHECKED). Health at the last prompt: 5600 (2135), so health was not the cause.
4. **What kb says.** `kb/raw/abadmin/dragoncraft_devour_1561.txt`: DEVOUR takes less time the more restoration-broken limbs the victim has, a damaged torso most; under six seconds in total it cannot be stopped by paralysis or a knock-down. `.claude/classes/dragon.md:88-91` (route "devour by broken limbs": the time per limb is NOT known). This death is a live data point: broken legs and an arm plus a torso rend, 2 prompts.

## 3. What she did right, the decisive mistake, the opening

- **Right.** She cured every break within a round or two (legs 2044, 2136, arms and head), clotted, kept rebounding up (2120), ate magnesium on each paralysis, and took him to 54 and 53 percent (rows 1214, 1372; ANOTHER PLAYER's client reading, SINGLE).
- **Self-inflicted damage (decisive for the run).** HOLOCAUST was cast twice: 791-792 (timer 15) exploded on her at 1022-1026 (-2444 fire, health 5836 to 3392) and 1041-1042 exploded at 1125-1129 (-2444, 5573 to 3129). Same fault as `kb/combat/fights/2026-12-17_tabethys_magi-vs-infernal_loss_3MTvnMAb.md` section 4. (HOLOCAUST is listed "not fight routes", `.claude/classes/magi.md:291`.)
- **Decisive mistake for the death.** She held torso and arms damaged at the end: `ra2` and `t1` stayed on every prompt from 2020 to 2154 while only the legs were restored (2044, 2136). `APPLY RESTORATION TO ARMS` came at 2147, after the devour had started. Nothing in 2020-2133 restores the torso (negative search, those lines).
- **The opening.** (a) Restore torso and arms before legs once a Dragon swipes torso and arm (2013-2019): the record says the torso is the fast piece. (b) Leave while the devour is still long: she tumbled out at 2099 (the macro `STAND|EPITOMISE|TUMBLE`, 2113, 2128-2131), he "leaps in" at 2124 within 25 lines; EPITOMISE was refused ("so soon after", 2130). A tumble every round is not a plan. (c) Kill pressure: he returned to full health by potion and left the room to heal (leaps 774, 1014, 1405) while she cast single-element rounds; HYPOTHESIS: one Destroy window needed conflagrate first (no conflagrate in this file, search: "conflagrat", this file).

## 4. Lessons

- **AVOID.** HOLOCAUST in a fight: 2 casts, 2 hits of -2444 on herself (ANOTHER PLAYER, SINGLE).
- **AVOID.** Restoring only the legs while torso and arms stay broken against a Dragon: the DEVOUR time is the sum of the broken pieces.
- **BEAT (for our DEFENCE vs a Dragon).** Rend 30 percent per hit means two rends break a limb (the game's line, SINGLE). Count broken restoration limbs plus torso; when two or more are down and the Dragon winds up (2143), nothing cures it. Keep torso and arms at restoration priority over legs; do not stay prone (the breath knocks down each round, so stand is free but costs a balance).
- **COPY.** Her cure order on legs (restoration then mending) kept her above half health the whole fight (lowest true reading 4356 at 1873, other than her own Holocaust).

## Open (UNVERIFIED by this log)

- Seconds of the devour (8 lines is not a time); the meaning of "deathly calm" lines (215, 2133).
- Whether this Antoninus is the Jester and Runewarden of the WHO rows.
- Whether restoring the torso first would have lengthened the devour past six seconds.
