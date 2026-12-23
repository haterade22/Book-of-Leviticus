# Tabethys (Magi) vs Belaziel (Dragon): eleven rounds of one opener against a target that leaves and heals; the kill is a stormhammer

> Source: `kb/raw/logs/2026-12-17_tabethys_magi-vs-dragon_win_ZRskcmIb.txt` (Tabethys's own Mudlet log, 6,690 lines; filed 2026-12-17). Line numbers are lines of that filed file. Everything is ANOTHER PLAYER's (Tabethys; her artefacts and allies are not known), not ours. **No clock in the file.** Her client rows (`You: Magma -> Belaziel`, `Earth: ...`, the bracket rows, the right-aligned vibe words, `[Curing]:`, the `(1.87)` cast-time mark) are her loggers' output, not game text.

## 1. Who, what, how long, result

- **Logger and winner: Tabethys, a Magi** (6,280 health, mana about 8,500; prompt, line 5). **Target: Belaziel, a Dragon** (a green one). Evidence, no WHO row in the file: the room line "The Green Dragon Belaziel's imposing form looms." (1218, 2619, 3659); `Belaziel: Rend -> You` (55 rows, 30.0% limb damage, e.g. 66, 141); "the draconic curse manifests" (64 lines: paralysis, impatience); the gust "Drawing an enormous breath, Belaziel exhales, expelling a gale of wind ... knocked over" (6 lines, e.g. 69, 144); "viciously swipes ... with his deadly claws" (2313, 3821). These are the Dragon lines of `.claude/classes/dragon.md` (rend, curse, breathgust). **CONFLICT:** `kb/combat/fights/2026-10-11_mystor_shikudo-vs-depthswalker_loss_EveP2TVe.md` calls Belaziel a Depthswalker. Another character or a class change: UNVERIFIED which.
- **Allies of hers and his.** Ilsevar (a Monk) is on his side (enemied at 1137, arrives 6393); a whisper spider outrider fights beside her (3276, 3386: its tattoo hammer smashes Belaziel's shield). The log is one long fight with breaks, not several fights.
- **Result:** win. "You have slain Belaziel." (6690). The two other "slain" lines in the file are other players (1481, 6232).
- **Length.** 6,690 lines and 118 cast-time marks on her prompts, which sum to 220.7 s: a floor of her equilibrium use, not the fight time. UNCHECKED (no clock).

## 2. The kill route: the last round (lines 6415-6690)

| Line | Cast | What her echo and the game show |
|---|---|---|
| 6415-6418 | Magma | `Earth: Brokenleftarm`; "temperance elixir ... burns away" (6417); 69% |
| 6457-6460 | Bombard | `Air: Asthma`, `Earth: Paralysis`; 64% |
| 6480 | Shalestorm (start) | limb ticks (6542, 6673); 61% |
| 6497-6499 | staff Scintilla | combustive spark |
| 6514-6518 | Dehydrate | `Fire: Scalded > Burning`, `Water: Frostbite`; 40% |
| 6555-6560 | Dehydrate | fan line, `Fire: Blistered`, `Water: Stuttering`; 22% |
| 6568 | | "Flames ignite all over the body" (the fanned ignite) |
| 6614-6618 | Mudslide | "protective coating ... sloughs off", `Earth: Crackedribs`, `Water: Anorexia`; 24% |
| 6658-6660 | **Stormhammer** | "hammer of the storm"; the row after reads 3% (358 health) |
| 6689-6690 | | "A blackened metal tank grows warm" then "You have slain Belaziel." The damage line that took the last 3% is not printed (burning and a shalestorm tick, 6672-6673, are the candidates): UNVERIFIED |

- **No conflagration was up in this round** (the last landed "command that he burn" is 4974; it ends at 5060), so the Destroy gate (conflagration + a low target) was shut. She took the other route of `.claude/classes/magi.md` "Kill routes", F6, STORMHAMMER at 24%. That fits our code's rule "HP <= 25% -> STORMHAMMER" (the row at 6618 reads 24%). SINGLE.
- **Every earlier round is the same ladder.** Openers (`Magma`): 514, 1247, 1827, 2774, 3744, 4169, 4629, 5279, 5746, 6415 (the first round opens with Bombard, 110). Each is Magma, Bombard (asthma, paralysis), Shalestorm, Scintilla, Dehydrate (burning then blistered), then Firelash or Emanation Fire (burn counts), then Conflagrate or Freeze/meteorite. Counts of her casts in the file: Magma 11, Bombard 10, Shalestorm 11, Dehydrate 15, Firelash 9, Emanation Fire 6, Freeze 5, Mudslide 3, Fulminate 1 (1628), Emanation Air 1 (692), Emanation Water 2 (943, 3247), pure meteorite 2 (3414, 4372), landed conflagrate 3 (1046, 2130, 4974).

## 3. How the route forks (this is the long part of the log)

- **He leaves and heals.** Each time he is low he is gone: "violently ripped from your location by a magical summoning" at 29% (1091; an ally pulled him), and "leaps majestically" to an exit (1653, 3448, 4225, 4487, 5185, 5585). The rows then jump back: 5% (3304) to 32% (3351) inside 50 lines; 29% (1048) to 83% (1250). His own healing is elixirs (moonstone, onyx, black-walnut vials, 22 + 18 + 24 sips, count in this file), the tree tattoo (16) and herbs. So the log never kills at the first low: it kills when no exit is left and the next round starts at a lower row.
- **She scries and follows.** "You close your eyes momentarily and extend the range of your vision" (1116, 1141, 1155, 3636) gives his room ("A broken bridge in Istarion", 1118, 3638) and she walks.
- **She holds him: water bonds.** `Staffcast Horripilation` then `Glacial` at 3703-3704, 4115-4116 and 4305-4306; then "Belaziel struggles against the watery bonds that bind him, but his efforts are futile." (4289, 4295, 4313, 4389, 4405). The bonds do not stop the leap forever (4487).
- **Shield.** "A nearly invisible magical shield forms around Belaziel." (1574, 3382, 4355, 5090). Broken by the ally's hammer (3386), a pure meteorite (4372-4383), a Shalestorm tick (5101) or a first strip at 1577. One time she casts into it and takes the rebound (4365, "A dizzying beam of energy strikes you...").
- **He cures burning.** 20 "fires ... diminish somewhat" lines (count). She re-lights with the efreeti (19 ignite lines), Scintilla, Firelash, Emanation Fire and Dehydrate's fan. The two echoed Conflagrates at 2243 and 2420 have no landed text; the one at 2130 landed and the conflagration ended at 2504. UNVERIFIED how long it ran.
- **Water ladder, used less.** Freeze at 266 (sensitivity), 350 (healthleech), 406, 2357 (asthma, frostbite), 5167; no "frozen" status line anywhere (negative search, this file: `frozen` only in meteorite lines). The glaciate fork never opens against him.
- **The decisive difference to Ilsevar/Lyrin.** Their Destroy lands because a conflagration is up when the row is under 40% (see the QiEV9NNT, mV9yn4uA pages). Here the target is at 22% (6560) with none up and she uses the stormhammer.

## 4. What he did to her, and her defence

- **His package:** the draconic curse every round (paralysis 3827, impatience 3882; 64 lines in all), Rend to a limb (clumsiness/asthma/prone follow, e.g. 3805, 3920), the gust that throws her off her mount ("You lose purchase on a phantom jaguar", 25 lines; she re-mounts with STAND then `VAULT`, 5 rows), a Monk ally's kicks, and **holocaust globe explosions at -2444 each** (5012, 5642, 6097, 6405: "The holocaust globe ominously stops pulsing ... explodes"; a globe is in the room list at 5638; who placed them: UNVERIFIED).
- **Her low point: 2,582 health** (5646, right after the second globe; 5026 before it). She answers with salve, SIP HEALTH and RIFTEAT POTASH in a few lines (5648-5655: back near the cap). Her other lows: 4,541 (147), 3,343 (5016), 2,971 (5027).
- **Cures, by count in this file:** magnesium 51 (paralysis), aurum 39 (clumsiness/asthma), plumbum 10 (impatience), focus mind 8, tree 8, CLOT 34, SIP HEALTH 11, potash 9, malachite 27 smokes each followed by a rebounding line (27). "Scenario serpent triggered/ended" rows (62) are her curing system's scenario markers, not game text.
- **Shield of Absorption** absorbs 10 hits ("completely absorbs"). She parries a named limb at times (`PARRY ... to your eb queue`, 8 rows; "You will now attempt to parry attacks to your torso", 1099).

## 5. Lessons

1. For our Magi offense: the route is an opener loop; what wins is that the loop restarts at once after each of his departures and that the finisher is picked by what is up: DESTROY with a conflagration, STORMHAMMER at 25% without. Water bonds (Horripilation with the Glacial crystal) are her answer to a target that leaps away. Not in our code: the scry-and-follow and the bonds as a chase tool (`.claude/classes/magi.md` lists the Glacial crystal; UNVERIFIED that any mode casts it for holding). SINGLE.
2. For our defence against a Dragon: the curse (paralysis, impatience) and the gust are every round, so keep magnesium and plumbum ready and expect to lose the mount each gust; a room bomb (holocaust globe) in the room list is a 2,444 fire hit. SINGLE.

Open: who set the holocaust globes; what the imperial cuirass swap rows (28-31, 89-92) change; whether the Depthswalker/Dragon conflict is one player with two classes.
