---
topic: pariah-combat
confidence: mixed (graded per fact)
sources:
  - kb/raw/logs/2026-11-01_claes_runewarden-vs-pariah_loss_4c_SeyaA.txt
  - kb/raw/logs/2026-11-01_claes_runewarden-vs-pariah_loss_Vr.NkCGD.txt
  - kb/raw/logs/2026-11-01_claes_runewarden-vs-pariah_loss_WKuEakBZ.txt
  - kb/raw/abadmin/memorium_*.txt, kb/raw/abadmin/pestilence_*.txt
  - kb/raw/announcements/old_classleads_2021.txt, _2023.txt, _2024.txt, _2025.txt; old_changes_2021.txt
code:
  - src_new/scripts/levi_ataxia/levi/levi_scripts/pariah/001_Pariah_Logic.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/ataxia/007_Pariah_things.lua
last_verified: 2026-12-17
---

# Pariah, in combat

How a Pariah kills, from the game's records and from the three fights we hold: a Runewarden (Claes) killed by two
Pariahs on 2026-11-01. The logs are ANOTHER PLAYER's: the victim is Claes, the Pariahs are Talo (logs Vr, WKu) and
Reyl (log 4c). Their artefacts are not known, so a timing from them is not ours. The kill routes built on these facts,
the decision model and the simulation are in `.claude/classes/pariah.md`.

Grades: kb/README.md, rule 2. Log timestamps are the prompt after the line, about 0.1 s to 1 s late.

## The three fights

| Log | Pariah | Kill | Time from the first trace | Evidence | Grade |
|---|---|---|---|---|---|
| Vr | Talo | voyria: "your back snaps from the sheer force of the spasms, killing you instantly." | 40.4 s (18:41:40.824 to 18:42:21.230) | `raw/logs/2026-11-01_claes_runewarden-vs-pariah_loss_Vr.NkCGD.txt`:41, 952-953 | SOURCE |
| WKu | Talo | voyria, the same line | 52.4 s (18:28:12.348 to 18:29:04.754) | `raw/logs/2026-11-01_claes_runewarden-vs-pariah_loss_WKuEakBZ.txt`:74, 1271-1272 | SOURCE |
| 4c | Reyl | the swarm kill: "Darkness swallows you in a writhing tide of chittering buzzing bodies ... you asphyxiate on the corpses of your killers." Read as SCOURGE: the victim held thinned blood, pyramides and haemophilia, bleeding 191 just before | 145.0 s (18:43:08.547 to 18:45:33.559) | `raw/logs/2026-11-01_claes_runewarden-vs-pariah_loss_4c_SeyaA.txt`:94, 2928, 2998-3011; AB `raw/abadmin/pestilence_scourge_2894.txt` | SINGLE (the line does not name the ability) |

## The voyria kill (both of Talo's)

1. Talo laid sand first: ENSORCELL, then "Talo kneels upon the ground ... Sand swirls into existence, scattering
   outward." (ACCURSED ETERNITY, AB 2914: 2.50 s of equilibrium), then his first trace 3.06 s and 2.06 s later
   (Vr:1-10, 41; WKu:44-53, 74). SOURCE.
2. "Talo raises his right hand, and imperiously snaps his fingers.", with a SCORPION trace in the same prompt
   (Vr:627-630, WKu:958-961). We read the imperious snap as LATENCY: the plagues and a burrowed swarm were up, and
   what follows is what LATENCY does. INFERRED, CORROBORATED by the two logs (one Pariah).
3. The next trace is SERPENT (the "writhing logograph"), and voyria lands with paralysis: 1.94 s and 2.40 s after the
   imperious snap (Vr:676-683, WKu:1001-1008). SERPENT after SCORPION gave voyria 4 of 4 times in the three logs.
   CORROBORATED.
4. BLOOD ACCELERATE in every moment after the voyria: "Talo fixes his gaze to yours, raising his right hand, before
   sharply snapping his fingers." then "You feel a sudden flush of heat as your heart begins to pound eratically."
   (5 times in each fight: Vr:687, 748, 805, 878, 919; WKu:1015, 1084, 1149, 1180, 1215). After the first two, "Liquid
   fire runs through your veins as the voyria venom floods your system." (Vr:688, 749; WKu:1016, 1085): the voyria
   advancing (AB 2873). INFERRED. Corrected 2026-12-16: this said ACCELERATE twice.
5. Death 9.76 s (Vr) and 9.96 s (WKu) after the voyria line, counted to the last prompt before the death line, so a
   lower bound. Both deaths fall inside 13 s of the imperious snap. CORROBORATED (two fights, one Pariah).
6. **Does LATENCY keep voyria from a passive cure? UNVERIFIED.** Claes's Dagaz fired twice with voyria up and did not
   take it (WKu:1219 took asthma, VOYR kept: WKu:1216-1222; Vr:762 took mycalium). But at those ticks Claes held 3
   afflictions (WKu:1216) and 5 (Vr:755-761): a Dagaz that picks at random misses voyria both times with chance
   2/3 x 4/5 = 53%. The class cure tables say a passive takes voyria first (`afflictions/class-cures.md`:22-24); the
   classlead says LATENCY "still overrides other immunity blockers" (`raw/announcements/old_classleads_2024.txt`:44),
   which is about immunity, not passives. `CONFLICTS.md` #110.
7. Without LATENCY, voyria does not last: Reyl's two voyrias were sipped away 0.57 s and 0.29 s after they landed
   ("[Curing]: SIP IMMUNITY", 4c:558-565 and 4c:2937-2946). CORROBORATED (two readings).
8. Claes broke off before both deaths: "You drop back and ease the engagement." with ENGAGE BROKEN (Vr:948-950, just
   before the death; WKu:537-539, mid-fight). Whether he left the room is not in the lines. SOURCE for the lines.

## Exposure (which trace exposes)

- The rules: tracing EXPOSES "at one instead of two traces while in sandy locations (eternity, desert, etc)"
  (`raw/announcements/old_classleads_2024.txt`:141), and SCORPION no longer gets that exposure (`old_changes_2024.txt`:91).
  The exposure goes to whoever's blood is on the knife (AB 2858). SOURCE.
- The line we read as the exposure: "Your heart gives a shuddering stutter in your chest, a wave of nausea and weakness
  flooding through you." INFERRED (the AB text: "weakened for a short time and vulnerable").
- Talo, on his sand: the line after every trace but SCORPION (15 of 16 in Vr, 20 of 21 in WKu), the first trace
  included (Vr:41-47). MEASURED.
- Reyl, with no sand line in the log (4c): no line after the first trace of each chain and after SCORPION (both of his),
  and a line after every later trace of the chain (43 of 54), for example "scales- bear+ jackal+ serpent+ scales+".
  MEASURED. So off sand, every trace from the SECOND link of a chain exposes. "Two traces" can also be read as "every
  second trace"; Reyl's runs of exposures in a row contradict that reading, unless his room was natural desert
  (then his first traces would expose too). `CONFLICTS.md` #113.
- None of the four SCORPION traces was followed by the line (4c:502, 2867; Vr:630; WKu:961). MEASURED.

## One moment

- A logged moment is "<Pariah> ... snaps his fingers." first, then the trace, in one prompt (for example Vr:494-500,
  535-541, 565-571). The trace needs balance and equilibrium (AB, `Pre checks` of every logograph); the swarm command
  needs equilibrium. SOURCE for the order; the reason is INFERRED.
- With the exposure, Talo stung with every trace about 1.6 s apart (Vr:494-571: four stings in 4.6 s), which a 3.0 s
  equilibrium per sting (AB 2887) could not pay. So the sting rode the exposure. The developers say the same: before
  a 2021 rework, VIRULENCE was "something you can combo with a plague/trace if you hold your expose in reserve"
  (`raw/announcements/old_classleads_2021.txt`:714). CORROBORATED (the logs and the classlead).
- VIRULENCE costs 3.00 s of equilibrium (AB 2883) and since 2021 needs no exposure (`old_classleads_2021.txt`:731).
  That it also spends balance ("consumes balance/equilibrium", :714, written before :731 changed it) is UNVERIFIED.
- The swarm lines (SOURCE for the text, INFERRED for the ability): "A great black cloud of buzzing humming bodies
  descends upon you ... plunge stingers into your flesh." with a plague after it = STING (Vr:536-539); "A tide of
  writhing bodies boils up from the ground, myriad mouths gnawing and biting as they burrow into your flesh." = BURROW
  (Vr:453-455); "Raising his ... hand, X sharply snaps his fingers." then "You feel something shifting and undulating
  beneath your skin, before a black cloud struggles from within your wounds." = EXTRACT (4c:208-210); "decisively
  snaps" = SCOURGE (4c:3004, the kill; 4c:792 and 2922 came with bleeding and no kill).
- The kill came with the "decisively" snap AFTER the BEAR trace in one prompt (4c:2998-3005), where the record says
  SCOURGE needs balance (AB 2894 `Pre checks: balance and equilibrium`). CONFLICT (`CONFLICTS.md` #111).
- Damage: the swarm hits printed "Health lost: N (poison)." 43 times: 463 (3, the BURROWs, Vr:72, 349, 455), 509 (3),
  544 (4), 661 (3), 724 (7), 774 (23). Claes's health was 5775 (Vr:10); a health sip healed 436 to 870, and his sip
  balance read 4.46 s to 4.52 s ("Health (4.4..)" lines). MEASURED, ANOTHER PLAYER (armour and artefacts not known).

## Clocks (ANOTHER PLAYER)

| What | Value | n | Evidence | Grade |
|---|---|---|---|---|
| Trace to the next trace of the same Pariah, under 6 s | median 1.732 s, p10 1.541, p90 2.782, min 0.69, max 5.76 | 79 (Reyl 46, Talo 33) | the three logs, prompt after each trace line | MEASURED |
| Voyria to death, with LATENCY | 9.76 s and 9.96 s (lower bounds) | 2 | Vr:683-952, WKu:1008-1271 | MEASURED |
| Voyria to SIP IMMUNITY, no LATENCY | 0.57 s and 0.29 s | 2 | 4c:558-565, 2937-2946 | MEASURED |
| LATENCY (imperious snap) to voyria | 1.94 s and 2.40 s | 2 | Vr:627-683, WKu:958-1008 | MEASURED |
| ETERNITY to the first trace | 3.06 s and 2.06 s | 2 | Vr:10-41, WKu:53-74 | MEASURED |
| Dagaz (the victim's passive) period | about 15 s | 5 | WKu:31, 220, 861, 1219 | MEASURED; the rule `clock.dagaz` is 15.095 s |

## Bleeding

- BEAR on a victim with no haemophilia: "You bleed 50 health." at the next tick (4c:232; Vr:112, 310, 439, 582, 728;
  WKu:431). CORROBORATED (seven readings, two Pariahs).
- BEAR on a haemophiliac: the bleeding read 205 (4c:524, after the bear at 4c:457), 215 (WKu:446, bear at WKu:440) and
  262 (WKu:1155, bear at WKu:1139). AB 2870: "The bleeding is increased in the case where they already have
  haemophilia". CORROBORATED.
- While the victim can clot (haemophilia cured: "Your blood regains its ability to clot."), the bleeding fell from 205
  (4c:673) through 145, 137 to 125 (4c:868, 940, 1118): about 4 a second. SINGLE (one victim).
- SCOURGE needs 200 bleeding (AB 2894), so one BEAR on a haemophiliac reaches it.

## Facts from the records and the classleads (SOURCE)

- The logograph graph: SCALES, BEAR, NEST and SKEIN transitions changed on 2025-03-15 to give "both of the core hinders
  (clumsy/weary) early" (`raw/announcements/old_classleads_2025.txt`:234-239). Our table (`007_Pariah_things.lua`:128-
  137) matches it, and no edge in the three logs contradicts it (65 edges: scales->bear 17, bear->jackal 18,
  jackal->serpent 15, serpent->scales 12, others 1 each). CORROBORATED.
- The chain times out after 6 s against players (`old_classleads_2024.txt`:32). The speed bonus is "capped at 1.7
  seconds before mods" (`old_classleads_2023.txt`:358); its step is not known.
- TRANSPOSE resets the chain (`old_classleads_2023.txt`:228; AB 2859 "Transpose clears any epitaph"). ENSORCELL wipes
  the epitaph (`old_classleads_2021.txt`:95). FISSURE "does not chain from or to anything" and does not interrupt a
  chain (AB 2863); it can start one and exposes past a length of three (`old_classleads_2023.txt`:229,
  `old_classleads_2021.txt`:446).
- Swarm abilities are hindered by clumsiness, no longer weariness (`old_classleads_2025.txt`:752). The STING and
  INFEST records still say weariness: the classlead is newer.
- LATENCY "no longer can refresh itself" (`old_classleads_2024.txt`:44).
- ACCURSED ETERNITY: 2.50 s of equilibrium, "aggressive (blocked by shield/prismatic)" (AB 2914). The sand lasts
  3 minutes, 4 with the artefact: "ETERNITY has had its duration increased to 3 minutes, 4 with the artefact"
  (classleads 79, 2021-06-19: `raw/announcements/old_classleads_2021.txt`:435). SOURCE. Corrected 2026-12-17: this said
  the duration was not known. WAVE consumes it (AB 2900).
- Rebounding: no Pariah record names it, and none of the three logs shows a trace or a sting rebounded. UNVERIFIED that
  rebounding never stops a Pariah (live check 270).

## Phase 3 facts (2026-12-17)

**Voyria is incurable from the second ACCELERATE.** MAINTAINER (who has played Pariah, 2026-12-17): "Once they
accelerate twice it turns into an incurable voyria." The record says only that voyria "will immediately advance to a
very late stage" (`raw/abadmin/memorium_accelerate_2873.txt`), and since 2021 ACCELERATE "should no longer be able to
reset the progress of the voyria venom" (changes 52 #28, 2021-03-15). The logs agree with "two": the voyria flood line
"Liquid fire runs through your veins as the voyria venom floods your system." came after the FIRST TWO ACCELERATEs only,
of five in each kill (Vr:688, 749; WKu:1016, 1085). So: after the second ACCELERATE no cure takes voyria (immunity, tree,
passives, SHRUGGING); death follows at the logged pace (9.76 s and 9.96 s from the voyria line). Grade MAINTAINER,
CORROBORATED by the two logs (one Pariah). Whether a third ACCELERATE changes the pace is not known (Talo sent five).
Live check 300.

**The kill comes within about 12 s of LATENCY.** MAINTAINER (2026-12-17): "Most used to kill with latency and within 12
seconds". The logs: LATENCY to voyria 1.94 s and 2.40 s, voyria to death 9.76 s and 9.96 s, so 11.7 s and 12.4 s from
LATENCY (the "Clocks" table). CORROBORATED. LATENCY's 13 s (AB 2891) covers the two ACCELERATEs with room to spare.

**The EPITAPH flow list** (SOURCE, the live game 2026-12-17: `raw/live/other/epitaph.txt`): serpent -> nest, scales,
skein; bear -> jackal, scarab; sun -> serpent; nest -> bear, skein; scales -> bear; skein -> scarab, sun; scarab ->
jackal; jackal -> serpent; fissure -> none; scorpion -> serpent. It matches the trace graph of `tools/sim/pariah.lua`
(`P.GRAPH`) and of the solo round (`GRAPH` in `pariah/001`) exactly. `007_Pariah_things.lua`'s `pariah.canGraph` has the
same eight rows and no SCORPION row; no script in `src_new` calls it. This settles `CONFLICTS.md` #112 (SERPENT may follow
SCORPION) and the flow-list half of live check 264.

**BLASPHEMY** (AB 3256; classleads 155, 2025-08-12: "Essentially just a one command way to combo tracing and
pestilence"): `BLASPHEME <target> <logograph> <pestilence attack> <swarm>`. It is in the live `AB MEMORIUM` list
(`raw/live/other/ab_memorium.txt`:11); whether we know it is not captured (live check 302). Our round sends the swarm
command and the trace as two queue entries.

**VIRULENCE rides no exposure.** Classlead 456 (2026-12-17 capture: `raw/classleads/reports/456.txt`) describes it as
"not being an expose-able higher sorcery", with "a long equilibrium cost" and "a cooldown". CORROBORATED with
`old_classleads_2021.txt`:731.

**Darkshade, the "ginseng stack"** (the maintainer's route):
- MAINTAINER (2026-12-17): "darkshade stuck in a target for a certain amount of time, I think 26 seconds, kills the
  person. So people call it a ginseng stack to stick darkshade and go for a lock or kill path because they pressure with
  darkshade."
- The record: cured by ginseng or ferrum; "Stay outside too long and you will surely die."
  (`raw/live/affliction_show/darkshade.txt`). SOURCE. So the kill needs the victim OUTDOORS. Our package reads outdoors
  as a GMCP `Room.Info.details` without "indoors" (`mnemosyne/009_Swarm_Tactics.lua`:265-272).
- The sunlight tick: "Sunlight shines down upon you mercilessly, rippling across your skin like fire." each
  "Health lost: 351 (magical)." (Claes) or 339 (Nikita). Every 2.0 s in a room with a LIGHTWALL (Nikita,
  `raw/logs/2026-11-01_nikita_depthswalker-vs-serpent_win_X8pRorzR.txt`:1181-1456 and 6133-6491, six ticks each, in
  "A grand foyer in the Oniar estate. (indoors)" with a wall, :1034, at night, :2277; Claes,
  `raw/logs/2026-11-01_claes_runewarden-vs-serpent_loss_azbErKcK.txt`:2118-2391, beside the wall Thato hurled at :1626).
  Every 6.0 s by day outdoors with no wall (Claes :3640-3868, "The sun shines brightly overhead", :3434). Indoors with no
  wall it rests: "You feel your allergy to the sun going into temporary remission." (Nikita :2109, 3756, 5124, each on
  entering "Servant quarters. (indoors)"; this was the 12 s with no tick at X8pRorzR:2110-2317). The 7th tick is "The sun
  has rendered you too weak to move a muscle." with paralysis, 14.0 s after the darkshade line (Nikita :1520, :6555).
  CORROBORATED, ANOTHER PLAYER.
- **The 26 s was the lightwall figure** (corrected 2026-12-17). ANOTHER PLAYER (three arena players on Discord, via the
  maintainer, 2026-12-17): about 60 s outdoors by day away from a lightwall, 22 s with one, paralysis from about 14 s.
  Claes's 27.0 s by day with no wall (azbErKcK:3516 to his death at :3916, four ticks 6 s apart, killed by the scytherus
  bomb, not by sunlight) fits it. The one copy in the code: `src_new/scripts/levi_ataxia/levi/ataxia/023_Darkshade_Clock.lua`;
  the facts and grades: `afflictions/locks.md`, the Darkshade row. `CONFLICTS.md` #114 stays OPEN (no death by sunlight
  is logged), live checks 301 and 570-573.
- Pariah's darkshade is VIRULENCE with flushings + rebbies (AB 2883). Its buffer is the other ginseng afflictions:
  thinned blood (SCORPION), haemophilia (BEAR), addiction (SCARAB) and flushings itself; one ginseng eat takes one of the
  held ginseng afflictions at random (`CONFLICTS.md` #107). Flushings also makes each ginseng or ferrum eat bleed
  (AB 2882; how much is not stated).

**Groupmates' hits reach our tracker.** V3 (`haveAff`, `ataxia/017_Affliction_Management.lua`:330) holds afflictions
from three kinds of lines: the third-person affliction lines of the "Third Person" trigger folder (38 triggers; for
example `420_Paralysis.lua`:45, "The body of X locks in paralysis as ...", with `tarAffed` at :63), which match any
attacker; the party calls (`426_Party_Afflictions.lua`:86 and `428_Double_Party_Affs.lua`:48, through `paAff`,
`ataxia/ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua`:295); and the lines on the victim that name no attacker
(`logographs/010_Voyria.lua`). The "3rd Person Shikudo" folder is inactive (`src_new/triggers/_groups.yaml`:637-638). A
groupmate's venom with no affliction line and no party call is not seen.

**Coming (classleads, NOT in the game yet; captured 2026-12-17 in `raw/classleads/reports/`):**
- #456 VIRULENCE, APPROVED ("might get reverted"): its equilibrium cost falls as fewer plagues are on the target (the
  same at 4 and 5, progressively faster at 3 and 2); the cooldown stays.
- #427 Rebbies, APPROVED: TRACE SUN also gives ablaze; on a rebbies target a cure strips deafness, and then gives
  sensitivity.
- #419 Charnel, APPROVED (solution 2, "Bestow"): after a channel sped up by the target's plague count, the Pariah passes
  deathsickness from himself to the target: a true kill that needs a lock.
- #435 Flushings, SUBMITTED (not decided): swap the cures of flushings and rebbies.
- #495 Epitaph, REJECTED.
The plans for our code: `.claude/classes/pariah.md`, "Coming (classleads)".

**Our swarms** (SOURCE, `SWARMS` on 2026-12-17: `raw/live/other/swarms.txt`): five large swarms, each named for
the plague it carries (rebbies, mycalium, pyramides, flushings, sandfever). So our rounds' `swarm sting <plague>`,
`swarm burrow pyramides` and `swarm latency pyramides` name real swarms.
