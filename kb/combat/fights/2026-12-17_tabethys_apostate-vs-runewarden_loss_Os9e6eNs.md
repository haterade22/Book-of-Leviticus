# Tabethys (Apostate) vs Crixos (Runewarden): LOSS, blind from recklessness, then BISECT

> Source: `kb/raw/logs/2026-12-17_tabethys_apostate-vs-runewarden_loss_Os9e6eNs.txt` (Tabethys's own log, 2,054 lines, no timestamps; filed 2026-12-17). A free-for-all with several others in the room, not a duel. Confidence: LOG for what the lines show. Every figure is ANOTHER PLAYER's (Tabethys), SINGLE (one log) and UNCHECKED (counted by me). Lengths are lines and prompts; seconds UNVERIFIED.
> Her client lines: `[DEYES]: <curse> <curse>` (DEADEYES echo), `[Curing]:`, tags (`[rec 0.48 wea 0.48 ...]`) and a row of prompt icons (names are mine, from the game lines).

## 1. Who, where, how long, result

- **Her class: Apostate.** DEADEYES echoes (first 156, 15 in the file, last 1295), "Your baalzadeen syphons your afflictions." (1230, 1663), a mount "phantom jaguar" (141). Her health at the first prompt is 6546; the highest reading is 7032 (from 802).
- **Crixos: Runewarden (INFERRED).** Two "Scimitar of Eagles" (a Dual Cutting set, runeblades: "Cold blue flames wreathe Crixos's runeblade", 1349; "The sleizak rune flashes bright", 1437, and "The inguz rune", 1539), then a "vorpal longsword" and a shield (1932-1936) and a lightning kill stroke. The kill text matches the Runewarden BISECT: "multi damage typed ... lightning damage then cutting damage ... at 20% of their health or lower ... slain outright ... bypasses auras of rebounding" (`kb/classes/runewarden.md:256`). The same stroke killed Sinit in `kb/raw/logs/2026-10-27_shikudo-group-mhaldor.txt:1038-1043`, by Crixos. No WHO row here: label INFERRED.
- **Others.** Akri (a Shaman: "points an imperious finger at you", `.claude/classes/shaman.md:311`; curses on her at 1302, 1323, 1409, 1412, 1473, 1541), Proficy (an Infernal: dingo "Ruffian", falcon), Gavai and Kaden (Kaden is slain by Proficy, 1971). Proficy swings at Kaden (1011-1013, kills him at 1971) and at Akri (about 1555), not at her.
- **Length.** Crixos arrives at 1054 ("Crixos arrives from the in."); she dies at 2048: 282 prompts (UNCHECKED), about 1,000 lines. She had been fighting Kaden and Gavai before (DEYES rounds from 156).
- **Result.** "You have been slain by Crixos." (2048), "You have lost 6562 experience." (2049). 18 afflictions listed at death (2042-2044): anorexia, asthma, blindness, dissonance, dizziness, epilepsy, frozen, impatience, nausea, paralysis, recklessness, sensitivity, shivering, shyness, slickness, stupidity, vertigo, weariness.

## 2. His kill route (Crixos), in order

1. **Scimitars (1054-1932).** "Crixos whips a Scimitar of Eagles through the air in front of you, to no effect." (1094), then 14 weapon lines up to 1544 (counted), each swing "-352 (physical cutting)" where printed (11 lines, 1095-1517). He razes her protections: rebounding (1217, 1575), magic shield (1699). The rune flashes (sleizak 1437, 1659, 1819, 1912; inguz 1539, 1732, 1912) are the runes of the blades; what each does here is UNVERIFIED. Cold flames (1349, 1748, 1806, 1809, 1847, 1850) come with her "frozen" and "shivering".
2. **A turn-away hit (1639).** She tries a wing escape: "You are now wearing storm-grey wings cloaked in lightning." (1631), "You quickly utter 'Duanathar' ..." (1633); "As you turn away from Crixos, he delivers a vicious blow to your back, a jolt of power throwing you off balance." (1639); "You remove storm-grey wings" (1641). The flight did not take her out.
3. **Swap to sword and shield (1932-1936).** "Crixos starts to wield a vorpal longsword in his left hand." (1933), a cavalry shield (1935), "Crixos carefully wipes all the venoms off of a vorpal longsword." (1936).
4. **First lightning stroke (1937-1939).** "Lightning follows the path of a vorpal longsword as Crixos sweeps his weapon at you ..." (1937); paralysis ("A prickly stinging", 1939). She lives.
5. **Second stroke kills (2041-2048).** The same sweep text (2041), then "Your body gives out before the fulminous fury before the blade can even find your flesh." and "You have been slain by Crixos." (2047-2048). The lightning part of the stroke finished her before the cut (by the message): the Bisect kill needs her at 20 percent health or lower (`runewarden.md:256`); her real health is UNVERIFIED (below).

## 3. His team and her state

- **Akri's curses (1541-1542):** "Akri points an imperious finger at you. None may stand in your way! You are invincible!" = recklessness (`kb/afflictions/database.md:169`). From 1544 every prompt reads `7032h, 7321m` (the full values) and no `-352` print again (search scope: lines 1544-2048): the health is hidden, same effect as `kb/afflictions/README.md:153-170` (OURS, one log).
- **Last readable health:** 5297 at 1520 (after the nausea and slickness line "Crixos swings a Scimitar of Eagles ... -352", 1517-1519); lowest readable value 4602 at 1353 (counted from the prompt). Visible hits for this stretch: 11 lines of -352 (1095-1517).
- **No health sip after 1362** (the last `SIP HEALTH`, search scope: whole file): from 1544 to 2037 her curing sent only CLOT (1545, 1757, 1813, 1824, 1829, 1942, 1953, 2037), APPLY HEALTH TO TORSO (1581, 1754, 1766), INSOMNIA (1572, 1657, 1755, 1864, 1870), WAKE (1867), CONCENTRATE (1906). With the prompt reading full, her curing never saw a reason to drink: 680 lines.
- **Cure lock at death:** anorexia, asthma, impatience, slickness, paralysis, stupidity, vertigo, dizziness, epilepsy, nausea plus recklessness (the death list, 2042-2044). Her own offense stops at 1295 (the last DEADEYES): 750 lines with no attack of hers, only cures and the escape try.
- **What the log cannot show:** after 1544 there are 15 lines naming a Crixos weapon (counted) and no damage number on any of them, so her health at the first stroke (1937) and at the second (2041) is UNVERIFIED.

## 4. Why she lost

- **Decisive:** recklessness at 1542 with impatience and anorexia already on. She could not cure it (eat blocked by anorexia, focus blocked by impatience: `database.md:169` gives lobelia or argentum, then FOCUS MIND), so for 500 lines she did not know her health, her system drank nothing, and Bisect then killed on a stroke that bypasses her aura of rebounding. The cause chain is hidden health -> no sip -> low health -> lightning bisect.
- **Contributing:** (a) Akri's curse volley with Crixos on the same target, six curse lines on her in 240 lines (1302-1541); (b) her only escape (1631-1641) was cut by his back blow; (c) she stopped attacking after 1295.
- **What she did right:** until 1544 her health stayed above 4600 against 11 visible hits of -352 (clot, plumbum, aurum, health sips up to 1362, Baalzadeen syphon of voyria at 1230 and 1663).

## 5. Lessons

**For our offense (Runewarden).** (1) The Bisect goes through rebounding and kills at 20 percent of health; our `sr` BISECT already asks for "a fresh health reading of this target" (`.claude/classes/runewarden.md:77`). Here the target's recklessness hid her own health from HER, not from him; a teammate's recklessness curse (Akri, 1541) before the finisher is what the group did (SINGLE). (2) He swapped to the sword and shield and wiped the venoms (1933-1936) only for the stroke: one weapon swap per kill is the cost to model.

**For our DEFENCE vs a Runewarden.** (1) Treat "starts to wield a vorpal longsword ... cavalry shield" (1933-1935) as a Bisect warning: be well above the 20 percent line before the next stroke, and while reckless sip by estimate, because the displayed health is wrong. The estimate rule for hidden health is documented for the basher safeties (`kb/afflictions/README.md:168`, `.claude/projects/basher/05-safety-systems.md`); whether the PvP curing sip uses it is UNVERIFIED (here no sip was sent for 680 lines). (2) The first stroke (1937) did not kill: the time between the two strokes is about 100 lines (UNVERIFIED seconds) in which health could be sipped.

**For our DEFENCE vs an Apostate** (not applicable: the winner is not an Apostate). For our Apostate offense: her last DEADEYES was at 1295 and she died with 18 afflictions listed on her; her own rounds were silent for 750 lines, so the Apostate lost the tempo battle before the Runewarden finished. 

## Open (UNVERIFIED by this log)

- Her real health from 1544 on; seconds of every step.
- Whether Crixos or another source applied the lock afflictions (Akri's curses, the others).
- What the rune flashes do (sleizak, inguz).
- Whether a first-strike Bisect that did not kill is a miss of the 20 percent line (1937).
