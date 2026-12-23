# Pairs: a Jester and a Monk beat a Serpent and a two-handed swordsman, 2v2 (both killed in 187 s)

> Source: `kb/raw/logs/2026-12-17_unknown_jester-monk-vs-serpent-knight_win_ZFg8NcfR.txt` (2,098 rows; the maintainer's paste of 2026-12-17, labelled "Pairs", export `pairs_ZFg8NcfR.html`, Mudlet "Achaea profile"; converted by `tools/kb_log_import.py` unchanged). Row numbers are rows of that text. All figures are **ANOTHER PLAYER**'s.
> **This log has a clock**: every prompt starts `HH:MM:SS.cc` (centiseconds; the importer's "0 ms stamps" only means no millisecond stamps; `kb_timing` needs our fight-log format and skips it). A time below is the next prompt's stamp (rule of `kb/raw/logs/README.md`: a margin under 0.5 s is unresolved). The logger's system "Algernon" prints `[Algernon]: ----- Processed aff: X -----`, `RECEIVED THIS AFFLICTION`, `{slic}{wear}...` (his own afflictions) and `KILLED: <name>`.

## 1. Who

- **Logger: a Jester, name not printed** ("I'm jester", 8; profile "Achaea"). Throws a "Deisian stiletto" with a named venom at 0.5 s of balance each (`THROW DAGGER AT AODFIONN KALMIA`, 305-311; `Balance used: 0.5s.`), has a puppet of the target (732, 1258), itchpowder (426) and a jack-in-the-box (1936-2086). Calls the pieces he lands in party chat.
- **Partner: Jarpa, a Tekura Monk** (SINGLE, from "eases himself out of the Scorpion stance" 1146, "whirlwind kick" 757 and the calls "Mind Locking / MIND LOCKED", 37, 49, 1205, 1274; "Impatience on" and "Stupidity on" are the MIND calls the engine credits to a Monk: `012_Group_Lock_Engine.lua`:184).
- **Opponents: Kalys, a Serpent** (CORROBORATED: dirk "pricks", "follows up", "Elentari's Scourge" whip flay, rattlesnake bite 2077, "soft hiss" 2042; the same player the maintainer's earlier logs call a Serpent) **and Aodfionn**, class UNKNOWN: a colossal sword of volcanic materials in both hands, a giant eagle, stances, a tree and kelp/pipe cures (283, 347-348, 388).
- **Result: win**, 187 s from the first row (02:16:26.12) to the party-duel line (02:19:33.20; "your team has WON the party duel!" 2095-2096). Aodfionn slain at 02:18:13.56 (1185), Kalys at 02:19:33.20 (2088).

## 2. How the pair coordinated

| Time | Row | Who | What |
|---|---|---|---|
| 02:16:26 | 1, 8 | Jester | "They should target me first." "I'm jester." (the Jester draws the first blows; Jarpa is the carrier) |
| 02:16:33.9 - 37.9 | 37, 49 | Jarpa | "Mind Locking: Aodfionn." then "MIND LOCKED Aodfionn." (4.0 s; the Monk's lock on Aodfionn first) |
| 02:16:37.9 | 47 | Jester | "West blocked." (blocks the exit, 47, 1146) |
| 02:17:32.97 | 318 | Jester | asthma (kalmia) thrown; Aodfionn eats kelp at once (330) |
| 02:17:33.50 | 338 | Aodfionn | **touches the tree** with 1 piece of ours on him |
| 02:17:39.50 - 43.58 | 481-629 | Jester | asthma 39.50, nausea 39.69, slickness 40.02, anorexia 40.51, impatience 40.51, weariness 42.51, paralysis 43.04 (curare, 604-611), **voyria 43.58** (stiletto "rub some voyria", 622-629): seven pieces in 4.1 s and the eighth after 0.5 s |
| 02:17:46.85 | 650 | Jester | "Ok aodfionn dead." |
| 02:18:13.56 | 1183-1185 | - | Aodfionn convulses and "his back shatters"; "You have slain Aodfionn." **30.0 s after the voyria throw** (43.58 to 13.56; the throw's own row time is the prompt after it, so +/- 0.5 s) |
| 02:18:20.8 | 1203, 1205 | both | "Ok now we chill and deal with kalys." Jarpa "Mind Locking: Kalys." (02:18:20.83), "MIND LOCKED Kalys." (02:18:24.78, 3.95 s) |
| 02:17:48 - 02:18:51 | 691, 766-1565 | Jarpa | "Impatience on Kalys." and "Stupidity on Kalys." 11 times (every 2.3-3.0 s), the Monk's own pair each round; the Jester adds "Kalys: asthma" 995, 1121, 1493; slickness 1026, 1513; anorexia 1047 |
| 02:19:22.15 | 1936-1966 | Jester | `CURING OFF; WIND JACK-IN-THE-BOX FOR KALYS`: starts winding; he cannot do anything else while winding (`kb/classes/jester.md`:155) |
| 02:19:33.20 | 2085-2088 | Jester | the puppet "rips Kalys's head off": **11.05 s** from the wind to the kill, Kalys not locked: his own tracker line shows `{slic}{wear}{para}{dark}{clum}` on the LOGGER (the Serpent's venoms), not on Kalys |

**Who gave the pieces.** On Aodfionn: all from the Jester's stiletto throws (the Jester's own calls), the Monk's contribution being the MIND LOCK 56 s earlier and the exit block. On Kalys: the Monk's impatience and stupidity (mental pieces) plus the Jester's asthma, slickness, anorexia; but the kill was **not a lock**: it was the jack-in-the-box, a timed kill that needs the target to stay in the room, in a fight in which Kalys had 11 s to move. He stayed (the room was blocked: "West blocked", 47).

**The clocks.** The Jester's throws are 0.5 s balance each (`Balance used: 0.5s.`, 311, 622, 633); Jarpa's MIND calls arrive every 2.3-3.0 s; the lock on Aodfionn took 10.6 s from the first asthma (02:17:32.97) to voyria (02:17:43.58) of which 6 s was waiting for Aodfionn's kelp cure; **no cure by Aodfionn after voyria landed** (rows 630-1185 show only itch-scratching, a bleed line and the death: `awk` of lines that start "Aodfionn" after 629).

## 3. Tree, FITNESS and shield timing: the rule check

- **Aodfionn spent the tree at 02:17:33.50, with ONE piece (asthma) on him**, then was truelocked 10 s later with the tree still down (a tree takes about 13.9 s: `kb/mechanics/foundations.md`:92; the Jester's own `TREE UP IN 5` call shows the logger's tracking). This is the "tree too early" case and it **supports the rule**: he spent it at one piece, and died with none left.
- **Kalys touched the tree twice**: 02:18:00.65 (row 903, with Jarpa's impatience + stupidity landing) and 02:18:51.08 (1570). He was not truelocked at either.
- **Jarpa (our side) touched the tree 4 times** (304, 648, 923, 1249) at the moment each ready call came, to cure Kalys's paralysis: the same "every time it is up" habit as the Serpent in `2026-12-17_sprucebruce_apostate-vs-serpent_loss_PmCcQWxy.md`.
- **FITNESS**: the logger's system prints "Now following fitness aff route" (675, 686, 1270, 2090): that is its own routine for a target with FITNESS. No FITNESS line from Kalys or Aodfionn in the log (`grep -i fitness` shows only the logger's echoes). So the "FITNESS if the tree takes weariness" half is not tested here either.
- **Shield and rebounding**: Kalys flays Jarpa (the "protective coating ... ripped away" lines before row 604) and the logger's rebounding goes up again at once (1189, "You feel an aura of rebounding surround you"). 12 times Kalys pricks Jarpa.

## 4. What our group engine would do (COPY / BEAT / AVOID)

`ataxiaGroupLock` (`src_new/.../ataxia/012_Group_Lock_Engine.lua`, `.claude/projects/group-lock/README.md`): the pick order is the missing piece our class gives in `G.PIECES` order (impatience, paralysis, asthma, slickness, anorexia), then a live universal route, then the class blocker, then finisher; voyria is "offered, never picked, until a sip blocker is known" (README:327; `012`:129-136, 465-469).

| Observation | Mark | Against our engine |
|---|---|---|
| The Jester gives 8 pieces at 0.5 s each: five lock pieces in 3.1 s (asthma 39.50 to paralysis 43.04, nausea and weariness between) | BEAT (no Jester spec in `CLASS_GIVES`; we have no Jester offense: `CODE` in `kb_dossiers.py` has none) | `grep -i jester` in `012_Group_Lock_Engine.lua`: no match. Our rate for a class is `period = 2.5` for a Monk |
| The Monk gives impatience and stupidity every 2.3-3.0 s | COPY | engine Monk: impatience, paralysis, `period = 2.5` (`012`:184). Same cadence; stupidity is not a lock piece in our table |
| Voyria is thrown the half second after paralysis lands, with anorexia up, and the target never cures it in 30 s | SUPERSEDED (see the correction below) | engine README:327 never picks voyria without a "sip blocker known". Two ANOTHER PLAYER logs (this and the Apostate-Serpent log: death 31 rows after a re-sent voyria with anorexia + paralysis up) show a kill with no cure attempted. The `sipblock` evidence is `MAINTAINER` (two ACCELERATEs). Candidate rule: count a held anorexia + paralysis as a blocker. UNVERIFIED: no refusal line is captured; a live check owes an Apostate/Monk with anorexia trying to sip immunity |
| Mind-lock the carrier first, then block the exit, then lock | COPY | The engine knows no exit block; ANOTHER PLAYER only, "West blocked" 47 |
| The kill on Kalys was the jack-in-the-box wound for 11.05 s while he stood | COPY | Not in `G.UNIVERSAL`; a timed route that needs a room hold. Not built |
| Tree: let the target waste it at one piece, then lock inside the cooldown | COPY for offense; AVOID for our own defence (keep the tree until the lock stands and paralysis is cured) | `serpent.md`:2345; README "the tree" |
| Call every piece in party chat as it lands | COPY | our `Group` model reads party calls, the Shikudo ally counts "through its party calls" (`012`:181-183) |

## 5. Open

- The logger's name and class spec are not printed; "Pairs" is the maintainer's label. His Jester work has no `.claude/classes/jester.md` kill route filed from this (see the Dossier).
- Aodfionn's class: UNKNOWN.
- Voyria-with-no-sip: the death line "his back shatters" is a voyria death line only by this log's order of events.

**Corrected by the maintainer (2026-12-17):** "Yes voyria is a kill route if truelocked but... at that point so is damage or anything else. People dont use voyria because there are faster ways to kill them after locking them." So this row is NOT a COPY and NOT a conflict with our Serpent doc: a truelocked target dies to anything, and the lesson is to take the class's FASTEST finisher after the lock (a finisher table per class is the build).
