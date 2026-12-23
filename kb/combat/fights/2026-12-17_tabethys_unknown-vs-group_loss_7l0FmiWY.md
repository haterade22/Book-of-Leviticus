# Tabethys vs a four-player raid (Dragon, Serpent, Monk-type, Jester): LOSS, a group truelock and an arrow

> Source: `kb/raw/logs/2026-12-17_tabethys_unknown-vs-group_loss_7l0FmiWY.txt` (Tabethys's own log, 402 lines, no clock; filed 2026-12-17). Confidence: LOG for what the lines show. Every figure is ANOTHER PLAYER's (Tabethys), SINGLE (one log) and UNCHECKED (counted by me). Seconds UNVERIFIED. The log opens in mid-session (after a death or a respawn: the first 79 lines are a full re-buff of her defences) and holds no cast of hers: she is under attack the whole file.
> Her client lines: `[Curing]:` (her curing), prompt `5529h, 8426m ekb- [ham]`, icons (asthma, paralysis, anorexia, `pro` prone, `ham` hamstring: names are mine, from the game lines).

## 1. Who, how long, result

- **Her class: UNVERIFIED in this file** (no cast echo). From the same day's other logs it is the Magi `tabethys` (she plays Magi, Apostate and Infernal); here the cures (tree, rift minerals, prismatic ring, TOUCH MINDSEYE) show no class skill. UNVERIFIED which of the three.
- **Attackers (named by their lines).**
  - **Tharonus: Dragon skills.** "Tharonus: Rend -> You" -540 (83, 127, 199), the breath that knocks her down (86, 129), "the draconic curse manifests" with paralysis (90, 170) and impatience (228), a bite -970 (265). Same family as `.claude/classes/dragon.md:88-92`.
  - **Mizik: Serpent (INFERRED).** "Mizik: Doublestab" (183, 235), "fixes his gaze ... hisses a sharp command" plus a bite (309-312, 335-338), a boomslang snake (238, 374), and an arrow kill (394-398). **CONFLICT:** `..._loss_tabethys_unknown_Uez6tOCQ.txt` has a "Mizik" with runeblades (a Runewarden). Same player or not: UNVERIFIED.
  - **Dunn: Monk-type (INFERRED).** A sword "Menacing Rapture", then pressure-point blows: hamstring (78), paralysis "iron fingers ... neck" (101, 146, 177), slickness by an armpit strike (243-244), groin (320), and an arrow shot "by Dunn" (382).
  - **Antoninus: Jester (the WHO row of other logs says so)**: "He wields a living puppet of Tabethys in his left hand" (359-360) after "You mindlessly obey the summoning of Antoninus" (342). `kb/classes/jester.md:161-165` (Puppetry: a link between a puppet and its victim). The same name has Dragon lines in `..._magi_L_vs_antoninus_uwg-Frev.txt` (see that page): CONFLICT, UNVERIFIED.
  - Ante (Watcher, wings of lightning, 151) and Crixos (flies off, 276-278) are in the room and do not hit her here.
- **Length.** 86 prompts (UNCHECKED) from the first (1) to death (398).
- **Result.** "Unable to withstand the arrow piercing your chest, you stumble to the ground as darkness overtakes you." (396) and "You have been slain by Mizik." (398), "You have lost 13125 experience." (399; ANOTHER PLAYER, SINGLE).

## 2. The kill route, in order

1. **Dunn and Tharonus open (76-90).** Pommel -751 (76), hamstring (78, `ham` icon), Rend -540 with asthma (83-84), the breath knocks her prone (86), the curse gives paralysis (90). Health 6280 to 5529 (80) to 4989 (85) to 4238 (103).
2. **Cycle of Rend, breath, curse and a pommel/pressure blow (99-228).** Her health: 4170 (129), 3930 (179), 3179 (212). Cures keep up one piece at a time: magnesium (paralysis), tree (asthma), potash, ENDURE (against paralysis), TOUCH CLOAK. Each Rend needs a stand: the prone icon is on most prompts.
3. **The truelock closes (184-236).** Slickness (184), asthma (185), impatience (228), anorexia (236): with paralysis (90, 170) all five pieces of the group truelock (`.claude/classes/lock_types.md`; `kb/afflictions/locks.md`). "[Curing]: TOUCH MINDSEYE" refused: "Frustratingly, your body won't respond to your call to action" (191, 194; UNVERIFIED what shuts it).
4. **The bite on the prone (265).** "Tharonus snaps his massive jaws ... -970" (265): 3179 to 2209, the lowest true reading. `kb` record 1559: a bite on a prone target is "a much more damaging bite" (`.claude/classes/dragon.md:92`).
5. **Hypnosis and haemophilia (309-338).** Vertigo (310, 336, "cannot leave the ground"), confusion (312), nausea (314), then "a subtle change deep within" (338, haemophilia, `kb/afflictions/database.md:104`). Her flee macro (`keneanung: No exit to flee found, reusing up`, 1 and 341) shows she tried to leave and could not.
6. **Summon and kill (342-398).** "You mindlessly obey the summoning of Antoninus" (342) puts her in his room ("Before two towering mountains"). Lethargy (369), the boomslang toxin (375), "slightly flushed" (379), Dunn's arrow (382), an arrow shot "in" (394), death (398). The prompt reads 6280 from 322 on (a jump seen in all four of her logs; the real health there is UNVERIFIED).

## 3. What she did right, the decisive mistake, the opening

- **Right.** She cured one lock piece per balance (magnesium, tree, potash, ENDURE 164, TOUCH CLOAK 166) and stayed alive for 300 lines against four players; her lowest true reading is 2209 (267).
- **Decisive mistake (hypothesis, one log).** She stayed in a room with four attackers and a Dragon: the breath knocks her prone each round (86, 129, ...), the legs are hit (ham 78) and she cannot leave. Vertigo (310) and a hamstring (78) shut the exit; the flee macro (1, 341) never moved her.
- **The opening.** (a) The first Rend (83) came after the pommel and hamstring (76-78): the hamstring held her until 334 ("tightness in your hamstring subside"). (b) Leave before the second Rend: the file shows two Rends (83, 127) and one bite before any of her own action. (c) Anorexia (236) arrived with nine cures behind: a pre-cured epidermal would have bought the herbs back (same piece as the Sohl log, `2026-12-17_tabethys_magi-vs-serpent_loss_94Frpqxo.md`). (d) The puppet pull (342) puts her in the Jester's room; breaking the link is UNVERIFIED (`kb/classes/jester.md`).

## 4. Lessons

- **AVOID.** Standing in a room where one attacker's breath knocks you down every round and two others hold the legs.
- **AVOID.** Letting anorexia and impatience both land with the cure list long: the group truelock was complete at 236, 160 lines before the death.
- **BEAT (for our DEFENCE vs a Dragon plus Serpent group).** Count the five lock pieces across the whole enemy group, not per attacker: Dragon gives paralysis, impatience, asthma by the curse; Serpent gives slickness and anorexia (`.claude/classes/dragon.md:88`, `serpent.md`). The first piece to protect is the one both cannot swap: anorexia (epidermal) and impatience.
- **BEAT.** A Dragon's bite on a prone target is the damage piece (-970 once, ANOTHER PLAYER, SINGLE): stand before the bite, do not cure a non-lock piece while prone.

## Open (UNVERIFIED by this log)

- Her class; seconds; her real health after 322; whether the arrow kill is a Serpent ability (`kb/raw/abadmin/subterfuge_snipe_1262.txt` and `subterfuge_pinshot_1248.txt` do not name a kill line).
- What the "curiously detached" line (321) does (Dunn's groin strike).
